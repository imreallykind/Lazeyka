//go:build !windows

package main

import (
	"errors"
	"time"
)

// Stubs so the package builds (and `invoke` works) on the dev machine.

var errWindowsOnly = errors.New("windows only")

func bootTime() time.Time { return time.Time{} }

func protect(data []byte) ([]byte, error) { return data, nil }

func unprotect(data []byte) ([]byte, error) { return data, nil }

func runService() error { return errWindowsOnly }

func runDebug() error { return errWindowsOnly }

func installService() error { return errWindowsOnly }

func uninstallService() error { return errWindowsOnly }
