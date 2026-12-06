// lazeyka-svc: Windows service that runs the Xray core for the Lazeyka UI.
//
// The UI runs without admin rights; this service (LocalSystem) owns the TUN:
// Xray's own `tun` inbound creates the Wintun adapter (wintun.dll next to this
// exe), adds system routes (autoSystemRoutingTable) and WFP leak filters.
//
// Control API on 127.0.0.1:47391, every request carries the token from
// %ProgramData%\Lazeyka\token in the X-Lazeyka-Token header:
//
//	POST /connect     body: session JSON {"config": "<xray json>", "killSwitch": bool}
//	POST /disconnect
//	GET  /state       -> {"state": "...", "since": <unix ms>, "error": "..."}
//
// Other modes:
//
//	lazeyka-svc invoke     libXray Invoke: request JSON on stdin, response on stdout
//	                       (pings and link parsing, run by the UI in its own process)
//	lazeyka-svc install    register and start the service (installer, elevated)
//	lazeyka-svc uninstall  stop and remove the service
//	lazeyka-svc debug      run the service loop in the console
package main

import (
	"fmt"
	"io"
	"os"

	libXray "github.com/xtls/libxray"
)

const (
	serviceName = "Lazeyka"
	displayName = "Lazeyka VPN"
	listenAddr  = "127.0.0.1:47391"
)

func main() {
	if len(os.Args) > 1 {
		var err error
		switch os.Args[1] {
		case "invoke":
			err = invoke()
		case "ping-stream":
			err = pingStream()
		case "install":
			err = installService()
		case "uninstall":
			err = uninstallService()
		case "debug":
			err = runDebug()
		default:
			err = fmt.Errorf("unknown command %q", os.Args[1])
		}
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	if err := runService(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func invoke() error {
	// Xray logs (e.g. "WebSocket is deprecated" while parsing links) go to
	// os.Stdout; keep stdout for the response JSON only.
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
