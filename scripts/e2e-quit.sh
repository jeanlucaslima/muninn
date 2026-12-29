#!/bin/sh
# What may stop the keeper (D45, issue #16), checked on a built Muninn.app with
# a temporary home, so nothing touches ~/Library/Application Support/Muninn/.
#
#   scripts/e2e-quit.sh <path/to/Muninn.app>
#
# It sends the running app the quit request the Dock and ⌘Tab+Q send, then has a
# test process carry out the menus' "Quit Completely" item. The Ledger window
# shows for a few seconds. It doesn't change the clipboard and sends no keys.
set -u

app="${1:?usage: e2e-quit.sh <path/to/Muninn.app>}"
macos="$app/Contents/MacOS"
home=$(mktemp -d /tmp/muninn-quit.XXXX)
export CFFIXED_USER_HOME="$home"
app_pid=
trap '[ -n "$app_pid" ] && kill "$app_pid" 2>/dev/null; rm -rf "$home"' EXIT
fails=0

step() { printf '\n== %s\n' "$*"; }
check() { # check <description> <command...>
    desc=$1; shift
    if "$@"; then echo "PASS $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}
wait_for() { # wait_for <seconds> <command...>
    n=$(( $1 * 10 )); shift
    while [ $n -gt 0 ]; do "$@" && return 0; sleep 0.1; n=$((n - 1)); done
    return 1
}
running() { osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($app_pid).$1"; }
policy_is() { [ "$(running activationPolicy 2>/dev/null)" = "$1" ]; }   # 0 Dock app, 1 menu bar only
helper_answers() { "$macos/muninn" status >/dev/null 2>&1; }
helper_pid() { pgrep -P "$app_pid" -x muninnd; }
alive() { kill -0 "$1" 2>/dev/null; }
gone() { ! alive "$1"; }
launch() {
    "$macos/muninn-menubar" >/dev/null 2>&1 &
    app_pid=$!
    check "helper answers within 10 s" wait_for 10 helper_answers
    check "the Ledger is open (a Dock app)" wait_for 5 policy_is 0
    helper=$(helper_pid)
    echo "app pid $app_pid, helper pid $helper"
}

echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "app: $app"

step "a quit request, as the Dock and ⌘Tab+Q send it"
launch
echo "request sent: $(running terminate)"
sleep 3
check "the app is still running" alive "$app_pid"
check "the same helper is still running" alive "$helper"
check "the helper still answers" helper_answers
check "the Ledger closed (menu bar only)" policy_is 1

step "a second request, with no window open"
echo "request sent: $(running terminate)"
sleep 2
check "the app is still running" alive "$app_pid"
check "the helper still answers" helper_answers
kill "$app_pid" 2>/dev/null
wait "$app_pid" 2>/dev/null
wait_for 5 gone "$helper"
app_pid=

step "the menus' Quit Completely, carried out in a test process"
out=$(cd "$(dirname "$0")/.." && MUNINN_E2E_QUIT=1 swift test --filter QuitEndToEndTests 2>&1)
printf '%s\n' "$out" | grep "e2e-quit:"
check "terminate alone is refused" sh -c 'printf "%s" "$1" | grep -q "terminate alone was refused"' _ "$out"
check "Quit Completely stops Muninn" sh -c 'printf "%s" "$1" | grep -q "Quit Completely is stopping Muninn" && ! printf "%s" "$1" | grep -q "still running after"' _ "$out"

step "result: $fails failure(s)"
[ "$fails" -eq 0 ]
