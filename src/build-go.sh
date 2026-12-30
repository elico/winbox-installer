#!/bin/sh

set -e

cd "$(dirname "$0")"

export CGO_ENABLED=0 GOOS=windows GOARCH=amd64 GOTOOLCHAIN=local

# -H=windowsgui: no console window flashing up when a link is clicked
go build -trimpath -ldflags "-H=windowsgui -s -w" -o connect-to-mt-64-go.exe connect-to-mt.go
