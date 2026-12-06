//go:build android

package libXray

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"

	xnet "github.com/xtls/xray-core/common/net"
	"github.com/xtls/xray-core/core"
	_ "github.com/xtls/xray-core/main/distro/all"
)

// PingCallback receives one JSON line per completed outbound:
// {"index": 0, "success": true, "delay": 64}
type PingCallback interface {
	OnResult(line string)
}

type pingStreamPayload struct {
	Configs []struct {
		XrayJSON string `json:"xrayJson"`
	} `json:"configs"`
	Timeout     int    `json:"timeout"`
	URL         string `json:"url"`
	Concurrency int    `json:"concurrency"`
}

type pingStreamLine struct {
	Index   int    `json:"index"`
	Success bool   `json:"success"`
	Delay   int64  `json:"delay,omitempty"`
	Error   string `json:"error,omitempty"`
}

// PingStream pings every outbound concurrently using a warm HTTP URL-test
// (1st request opens the tunnel & keep-alive connection, 2nd measures real RTT)
// and invokes cb.OnResult immediately as each outbound finishes.
func PingStream(requestJSON string, cb PingCallback) error {
	if cb == nil {
		return errors.New("ping callback is nil")
	}
	var p pingStreamPayload
	if err := json.Unmarshal([]byte(requestJSON), &p); err != nil {
		return err
	}
	timeout := time.Duration(p.Timeout) * time.Second
	if timeout <= 0 {
		timeout = 3 * time.Second
	}
	targetURL := p.URL
	if targetURL == "" {
		targetURL = "http://www.gstatic.com/generate_204"
	}
	concurrency := p.Concurrency
	if concurrency <= 0 {
		concurrency = 16
	}

	sem := make(chan struct{}, concurrency)
	var cbMu sync.Mutex
	var wg sync.WaitGroup
	for i, item := range p.Configs {
		wg.Add(1)
		go func(idx int, cfgJSON string) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			delay, err := warmPingOneAndroid(cfgJSON, targetURL, timeout)
			line := pingStreamLine{Index: idx}
			if err != nil {
				line.Error = err.Error()
			} else {
				line.Success = true
				line.Delay = delay
			}
			b, _ := json.Marshal(line)
			cbMu.Lock()
			cb.OnResult(string(b))
			cbMu.Unlock()
		}(i, item.XrayJSON)
	}
	wg.Wait()
	return nil
}

func warmPingOneAndroid(cfgJSON, targetURL string, timeout time.Duration) (int64, error) {
	cfg, err := core.LoadConfig("json", strings.NewReader(cfgJSON))
	if err != nil {
		return 0, err
	}
	inst, err := core.New(cfg)
	if err != nil {
		return 0, err
	}
	if err := inst.Start(); err != nil {
		_ = inst.Close()
		return 0, err
	}
	defer func() { _ = inst.Close() }()

	transport := &http.Transport{
		DisableKeepAlives: false,
		MaxIdleConns:      2,
		DialContext: func(ctx context.Context, network, addr string) (net.Conn, error) {
			dest, err := xnet.ParseDestination(network + ":" + addr)
			if err != nil {
				return nil, err
			}
			return core.Dial(ctx, inst, dest)
		},
	}
	defer transport.CloseIdleConnections()

	client := &http.Client{
		Transport: transport,
		Timeout:   timeout,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}

	if err := doProbeAndroid(client, targetURL); err != nil {
		return 0, err
	}

	start := time.Now()
	if err := doProbeAndroid(client, targetURL); err != nil {
		return 0, err
	}
	ms := time.Since(start).Milliseconds()
	if ms < 1 {
		ms = 1
	}
	return ms, nil
}

func doProbeAndroid(client *http.Client, targetURL string) error {
	req, err := http.NewRequest(http.MethodGet, targetURL, nil)
	if err != nil {
		return err
	}
	req.Header.Set("Connection", "keep-alive")
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	_, _ = io.Copy(io.Discard, resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 400 {
		return fmt.Errorf("http %d", resp.StatusCode)
	}
	return nil
}
