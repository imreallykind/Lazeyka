package main

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/xtls/xray-core/core"
	"github.com/xtls/xray-core/features/stats"
	_ "github.com/xtls/xray-core/main/distro/all"
)

const (
	stateConnecting   = "connecting"
	stateConnected    = "connected"
	stateDisconnected = "disconnected"
	stateError        = "error"
	// Kill switch: a core with every route to blackhole keeps the TUN and its WFP filters up.
	stateBlocked = "blocked"
)

// KS-4: attempts with growing pauses before giving up.
var retryDelays = []time.Duration{0, time.Second, 2 * time.Second, 4 * time.Second, 8 * time.Second}

type session struct {
	Config     string `json:"config"`
	KillSwitch bool   `json:"killSwitch"`
}

type status struct {
	State string `json:"state"`
	Since int64  `json:"since"`
	Error string `json:"error,omitempty"`
}

type controller struct {
	mu         sync.Mutex
	status     status
	generation int
}

func newController() *controller {
	return &controller{status: status{State: stateDisconnected, Since: nowMs()}}
}

func dataDir() string {
	dir := filepath.Join(os.Getenv("ProgramData"), "Lazeyka")
	_ = os.MkdirAll(dir, 0o755)
	return dir
}

func sessionPath() string { return filepath.Join(dataDir(), "session.json") }

func nowMs() int64 { return time.Now().UnixMilli() }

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

// connect saves the session (so a crash restart can resume it) and starts it in the background.
func (c *controller) connect(raw []byte) error {
	var s session
	if err := json.Unmarshal(raw, &s); err != nil || s.Config == "" {
		return errors.New("invalid session")
	}
	if sealed, err := protect(raw); err == nil {
		_ = os.WriteFile(sessionPath(), sealed, 0o600)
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
	_ = os.Remove(sessionPath())
	stopCore()
	c.set(stateDisconnected, "")
}

func (c *controller) current(gen int) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.generation == gen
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
			note = "попытка " + strconv.Itoa(attempt+1)
		}
		c.set(stateConnecting, note)
		stopCore()
		if lastErr = runCore(s.Config); lastErr == nil {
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
	if s.KillSwitch {
		if blocking, err := blockingConfig(s.Config); err == nil && runCore(blocking) == nil {
			c.set(stateBlocked, msg)
			return
		}
	}
	c.set(stateError, msg)
}

// resume restarts a saved session after a service crash, but not after a reboot:
// MVP-TZ B6 says no auto-connect when the OS starts.
func (c *controller) resume() {
	info, err := os.Stat(sessionPath())
	if err != nil {
		return
	}
	if info.ModTime().Before(bootTime()) {
		_ = os.Remove(sessionPath())
		return
	}
	sealed, err := os.ReadFile(sessionPath())
	if err != nil {
		return
	}
	if raw, err := unprotect(sealed); err == nil {
		_ = c.connect(raw)
	}
}

// The core runs in this process (not through libXray.Invoke) so its traffic
// counters can be read for the UI speed display.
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

// withStats turns on per-outbound traffic counters.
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

type traffic struct {
	Rx int64 `json:"rx"`
	Tx int64 `json:"tx"`
}

// coreTraffic: bytes through the proxy and direct outbounds since the core started,
// like the per-app counters on Android.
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
	// "Авто" has a balancer over proxy-0, proxy-1, … (app/lib/core/xray_config.dart).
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

// blockingConfig keeps the inbound (TUN, routes, WFP filters) and sends everything to blackhole.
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
