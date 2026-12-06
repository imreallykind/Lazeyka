// lazeyka-core: macOS VPN core binary for Lazeyka.
//
// Modes:
//
//	lazeyka-core invoke
//	    libXray Invoke: request JSON on stdin, response JSON on stdout (pings & link parsing).
//
//	lazeyka-core serve --mode <proxy|tun> --token-file <path> [--listen 127.0.0.1:47392]
//	    Runs the local HTTP control API for the Flutter UI:
//	      POST /connect     body: session JSON {"config": "<xray json>", "killSwitch": bool}
//	      POST /disconnect
//	      GET  /state       -> {"state": "...", "since": <unix ms>, "error": "..."}
//	      GET  /traffic     -> {"rx": <bytes>, "tx": <bytes>}
//	      POST /shutdown
package main

import (
	"context"
	"crypto/subtle"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	libXray "github.com/xtls/libxray"
	"github.com/xtls/xray-core/core"
	"github.com/xtls/xray-core/features/stats"
	_ "github.com/xtls/xray-core/main/distro/all"
)

const (
	stateConnecting   = "connecting"
	stateConnected    = "connected"
	stateDisconnected = "disconnected"
	stateError        = "error"
	stateBlocked      = "blocked"
)

var retryDelays = []time.Duration{0, time.Second, 2 * time.Second, 4 * time.Second}

type session struct {
	Config     string `json:"config"`
	KillSwitch bool   `json:"killSwitch"`
}

type status struct {
	State string `json:"state"`
	Since int64  `json:"since"`
	Error string `json:"error,omitempty"`
}

type traffic struct {
	Rx int64 `json:"rx"`
	Tx int64 `json:"tx"`
}

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "usage: lazeyka-core <invoke|serve>")
		os.Exit(1)
	}
	var err error
	switch os.Args[1] {
	case "invoke":
		err = invoke()
	case "ping-stream":
		err = pingStream()
	case "serve":
		err = serve(os.Args[2:])
	default:
		err = fmt.Errorf("unknown command %q", os.Args[1])
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func invoke() error {
	out := os.Stdout
	os.Stdout = os.Stderr
	request, err := io.ReadAll(os.Stdin)
	if err != nil {
		return err
	}
	if resp, handled := tryWarmPingBatch(request); handled {
		_, err = io.WriteString(out, resp)
		return err
	}
	_, err = io.WriteString(out, libXray.Invoke(string(request)))
	return err
}

func serve(args []string) error {
	fs := flag.NewFlagSet("serve", flag.ContinueOnError)
	mode := fs.String("mode", "proxy", "proxy or tun")
	tokenFile := fs.String("token-file", "", "path to auth token file")
	listen := fs.String("listen", "127.0.0.1:47392", "listen address")
	if err := fs.Parse(args); err != nil {
		return err
	}
	if *tokenFile == "" {
		return errors.New("--token-file is required")
	}
	rawToken, err := os.ReadFile(*tokenFile)
	if err != nil {
		return fmt.Errorf("read token: %w", err)
	}
	token := strings.TrimSpace(string(rawToken))
	if token == "" {
		return errors.New("empty token")
	}

	ctrl := &controller{
		status:    status{State: stateDisconnected, Since: nowMs()},
		proxyMode: *mode == "proxy",
	}

	var srv *http.Server
	shutdownCh := make(chan struct{}, 1)

	auth := func(next http.HandlerFunc) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			got := r.Header.Get("X-Lazeyka-Token")
			if subtle.ConstantTimeCompare([]byte(got), []byte(token)) != 1 {
				http.Error(w, "unauthorized", http.StatusUnauthorized)
				return
			}
			next(w, r)
		}
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /state", auth(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, ctrl.get())
	}))
	mux.HandleFunc("GET /traffic", auth(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, coreTraffic())
	}))
	mux.HandleFunc("POST /connect", auth(func(w http.ResponseWriter, r *http.Request) {
		body, err := io.ReadAll(io.LimitReader(r.Body, 4<<20))
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		if err := ctrl.connect(body); err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		writeJSON(w, ctrl.get())
	}))
	mux.HandleFunc("POST /disconnect", auth(func(w http.ResponseWriter, r *http.Request) {
		ctrl.disconnect()
		writeJSON(w, ctrl.get())
	}))
	mux.HandleFunc("POST /shutdown", auth(func(w http.ResponseWriter, r *http.Request) {
		ctrl.disconnect()
		writeJSON(w, map[string]bool{"ok": true})
		select {
		case shutdownCh <- struct{}{}:
		default:
		}
	}))

	srv = &http.Server{
		Addr:              *listen,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}

	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)

	go func() {
		select {
		case <-sigCh:
		case <-shutdownCh:
		}
		ctrl.disconnect()
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		_ = srv.Shutdown(ctx)
	}()

	err = srv.ListenAndServe()
	if errors.Is(err, http.ErrServerClosed) {
		return nil
	}
	return err
}

func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(v)
}

func nowMs() int64 { return time.Now().UnixMilli() }

type controller struct {
	mu         sync.Mutex
	status     status
	generation int
	proxyMode  bool
}

func (c *controller) get() status {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.status
}

func (c *controller) set(state, errText string) {
	c.mu.Lock()
	c.status = status{State: state, Since: nowMs(), Error: errText}
	c.mu.Unlock()
}

func (c *controller) current(gen int) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.generation == gen
}

func (c *controller) connect(raw []byte) error {
	var s session
	if err := json.Unmarshal(raw, &s); err != nil || s.Config == "" {
		return errors.New("invalid session")
	}
	c.mu.Lock()
	c.generation++
	gen := c.generation
	c.mu.Unlock()
	go c.run(s, gen)
	return nil
}

func (c *controller) disconnect() {
	c.mu.Lock()
	c.generation++
	c.mu.Unlock()
	if c.proxyMode {
		disableSystemProxy()
	}
	stopCore()
	c.set(stateDisconnected, "")
}

func (c *controller) run(s session, gen int) {
	var lastErr error
	for attempt, delay := range retryDelays {
		time.Sleep(delay)
		if !c.current(gen) {
			return
		}
		note := ""
		if attempt > 0 {
			note = "attempt " + strconv.Itoa(attempt+1)
		}
		c.set(stateConnecting, note)
		stopCore()
		if lastErr = runCore(s.Config); lastErr == nil {
			if c.proxyMode {
				_ = enableSystemProxy("127.0.0.1", 10809, 10808)
			}
			if c.current(gen) {
				c.set(stateConnected, "")
			}
			return
		}
	}
	if !c.current(gen) {
		return
	}
	msg := lastErr.Error()
	if s.KillSwitch && !c.proxyMode {
		if blocking, err := blockingConfig(s.Config); err == nil && runCore(blocking) == nil {
			c.set(stateBlocked, msg)
			return
		}
	}
	c.set(stateError, msg)
}

var (
	coreMu sync.Mutex
	inst   *core.Instance
)

func runCore(config string) error {
	config, err := withStats(config)
	if err != nil {
		return err
	}
	cfg, err := core.LoadConfig("json", strings.NewReader(config))
	if err != nil {
		return err
	}
	server, err := core.New(cfg)
	if err != nil {
		return err
	}
	if err := server.Start(); err != nil {
		_ = server.Close()
		return err
	}
	coreMu.Lock()
	inst = server
	coreMu.Unlock()
	return nil
}

func stopCore() {
	coreMu.Lock()
	defer coreMu.Unlock()
	if inst != nil {
		_ = inst.Close()
		inst = nil
	}
}

func withStats(config string) (string, error) {
	var c map[string]any
	if err := json.Unmarshal([]byte(config), &c); err != nil {
		return "", err
	}
	c["stats"] = map[string]any{}
	policy, _ := c["policy"].(map[string]any)
	if policy == nil {
		policy = map[string]any{}
	}
	system, _ := policy["system"].(map[string]any)
	if system == nil {
		system = map[string]any{}
	}
	system["statsOutboundUplink"] = true
	system["statsOutboundDownlink"] = true
	policy["system"] = system
	c["policy"] = policy
	out, err := json.Marshal(c)
	return string(out), err
}

func coreTraffic() traffic {
	coreMu.Lock()
	defer coreMu.Unlock()
	var t traffic
	if inst == nil {
		return t
	}
	manager, ok := inst.GetFeature(stats.ManagerType()).(stats.Manager)
	if !ok {
		return t
	}
	value := func(name string) int64 {
		if counter := manager.GetCounter(name); counter != nil {
			return counter.Value()
		}
		return 0
	}
	tags := []string{"proxy", "direct"}
	for i := 0; i < 16; i++ {
		tags = append(tags, "proxy-"+strconv.Itoa(i))
	}
	for _, tag := range tags {
		t.Rx += value("outbound>>>" + tag + ">>>traffic>>>downlink")
		t.Tx += value("outbound>>>" + tag + ">>>traffic>>>uplink")
	}
	return t
}

func blockingConfig(config string) (string, error) {
	var c map[string]any
	if err := json.Unmarshal([]byte(config), &c); err != nil {
		return "", err
	}
	c["outbounds"] = []any{map[string]any{"tag": "block", "protocol": "blackhole"}}
	c["routing"] = map[string]any{
		"rules": []any{map[string]any{"type": "field", "network": "tcp,udp", "outboundTag": "block"}},
	}
	out, err := json.Marshal(c)
	return string(out), err
}
