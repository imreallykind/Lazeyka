//go:build darwin

package main

import (
	"os/exec"
	"strconv"
	"strings"
	"sync"
)

var (
	proxyMu       sync.Mutex
	proxyServices []string
)

func listActiveNetworkServices() []string {
	out, err := exec.Command("/usr/sbin/networksetup", "-listallnetworkservices").Output()
	if err != nil {
		return nil
	}
	var services []string
	for _, line := range strings.Split(string(out), "\n") {
		s := strings.TrimSpace(line)
		if s == "" || strings.HasPrefix(s, "An asterisk") || strings.HasPrefix(s, "*") {
			continue
		}
		services = append(services, s)
	}
	return services
}

func enableSystemProxy(host string, httpPort, socksPort int) error {
	proxyMu.Lock()
	defer proxyMu.Unlock()
	services := listActiveNetworkServices()
	httpStr := strconv.Itoa(httpPort)
	socksStr := strconv.Itoa(socksPort)
	for _, svc := range services {
		_ = exec.Command("/usr/sbin/networksetup", "-setwebproxy", svc, host, httpStr).Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsecurewebproxy", svc, host, httpStr).Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsocksfirewallproxy", svc, host, socksStr).Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setwebproxystate", svc, "on").Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsecurewebproxystate", svc, "on").Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsocksfirewallproxystate", svc, "on").Run()
	}
	proxyServices = services
	return nil
}

func disableSystemProxy() {
	proxyMu.Lock()
	defer proxyMu.Unlock()
	services := proxyServices
	if len(services) == 0 {
		services = listActiveNetworkServices()
	}
	for _, svc := range services {
		_ = exec.Command("/usr/sbin/networksetup", "-setwebproxystate", svc, "off").Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsecurewebproxystate", svc, "off").Run()
		_ = exec.Command("/usr/sbin/networksetup", "-setsocksfirewallproxystate", svc, "off").Run()
	}
	proxyServices = nil
}
