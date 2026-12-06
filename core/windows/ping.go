package main

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"

	xnet "github.com/xtls/xray-core/common/net"
	"github.com/xtls/xray-core/core"
)

type invokeRequest struct {
	APIVersion int             `json:"apiVersion"`
	Method     string          `json:"method"`
	Payload    json.RawMessage `json:"payload"`
}

type pingBatchPayload struct {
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

// pingStream reads a pingBatchPayload from stdin, pings every outbound
// concurrently (bounded by Concurrency, default 20), and writes one NDJSON
// line to stdout as each outbound finishes.
func pingStream() error {
	out := os.Stdout
	os.Stdout = os.Stderr
	raw, err := io.ReadAll(os.Stdin)
	if err != nil {
		return err
	}
	var p pingBatchPayload
	if err := json.Unmarshal(raw, &p); err != nil {
		return err
	}
	timeout := time.Duration(p.Timeout) * time.Second
	if timeout <= 0 {
		timeout = 4 * time.Second
	}
	targetURL := p.URL
	if targetURL == "" {
		targetURL = "http://www.gstatic.com/generate_204"
	}
	concurrency := p.Concurrency
	if concurrency <= 0 {
		concurrency = 20
	}

	sem := make(chan struct{}, concurrency)
	var outMu sync.Mutex
	var wg sync.WaitGroup
	for i, item := range p.Configs {
		wg.Add(1)
		go func(idx int, cfgJSON string) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			delay, err := warmPingOne(cfgJSON, targetURL, timeout)
			line := pingStreamLine{Index: idx}
			if err != nil {
				line.Error = err.Error()
			} else {
				line.Success = true
				line.Delay = delay
			}
			b, _ := json.Marshal(line)
			b = append(b, '\n')
			outMu.Lock()
			_, _ = out.Write(b)
			outMu.Unlock()
		}(i, item.XrayJSON)
	}
	wg.Wait()
	return nil
}

type pingItemResult struct {
	Success bool   `json:"success"`
	Delay   int64  `json:"delay,omitempty"`
	Error   string `json:"error,omitempty"`
}

// tryWarmPingBatch intercepts libXray's `pingBatch` method and runs a parallel
// warm HTTP URL-test: 1st request warms up the tunnel & keep-alive connection,
// 2nd request measures the real 1-RTT latency through the proxy.
func tryWarmPingBatch(raw []byte) (string, bool) {
	var req invokeRequest
	if err := json.Unmarshal(raw, &req); err != nil || req.Method != "pingBatch" {
		return "", false
	}
	var p pingBatchPayload
	if err := json.Unmarshal(req.Payload, &p); err != nil {
		return "", false
	}
	timeout := time.Duration(p.Timeout) * time.Second
	if timeout <= 0 {
		timeout = 5 * time.Second
	}
	targetURL := p.URL
	if targetURL == "" {
		targetURL = "http://www.gstatic.com/generate_204"
	}

	results := make([]pingItemResult, len(p.Configs))
	var wg sync.WaitGroup
	for i, item := range p.Configs {
		wg.Add(1)
		go func(idx int, cfgJSON string) {
			defer wg.Done()
			delay, err := warmPingOne(cfgJSON, targetURL, timeout)
			if err != nil {
				results[idx] = pingItemResult{Success: false, Error: err.Error()}
			} else {
				results[idx] = pingItemResult{Success: true, Delay: delay}
			}
		}(i, item.XrayJSON)
	}
	wg.Wait()

	resp, _ := json.Marshal(map[string]any{
		"success": true,
		"data": map[string]any{
			"results": results,
		},
		"error": "",
	})
	return string(resp), true
}

func warmPingOne(cfgJSON, targetURL string, timeout time.Duration) (int64, error) {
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

	// 1st request: warm up the proxy tunnel (TCP + TLS/Reality/AWG + keep-alive).
	if err := doProbe(client, targetURL); err != nil {
		return 0, err
	}

	// 2nd request: measure real RTT over the warmed connection.
	start := time.Now()
	if err := doProbe(client, targetURL); err != nil {
		return 0, err
	}
	ms := time.Since(start).Milliseconds()
	if ms < 1 {
		ms = 1
	}
	return ms, nil
}

func doProbe(client *http.Client, targetURL string) error {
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
