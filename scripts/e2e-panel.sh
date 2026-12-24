#!/bin/sh
# Drives the real panel window with key and mouse events against a real helper
# (debug builds) on a temporary home, so no real history is touched. It shows
# the panel for a few seconds and overwrites the clipboard, restoring plain
# text after. Needs no Accessibility permission.
set -eu
cd "$(dirname "$0")/.."
swift build --build-tests --scratch-path .build/check --explicit-target-dependency-import-check error
bin=$(swift build --scratch-path .build/check --show-bin-path)
home=$(mktemp -d /tmp/muninn-p.XXXX)
saved=$(pbpaste 2>/dev/null || true)
trap 'printf "%s" "$saved" | pbcopy; rm -rf "$home"' EXIT
CFFIXED_USER_HOME="$home" MUNINN_PANEL_E2E="$bin/muninnd" \
    swift test --skip-build --scratch-path .build/check --filter PanelEndToEndTests 2>&1 | tee "$home/log"
# An exit status of 0 isn't enough: the process can quit before the test ends.
grep -q "Test run with .* passed" "$home/log" || { echo "e2e-panel: the test didn't pass" >&2; exit 1; }
