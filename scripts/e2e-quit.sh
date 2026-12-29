#!/bin/sh
# What quitting does (D43, D45, issue #16), checked on a built Muninn.app with a
# temporary home, so nothing touches ~/Library/Application Support/Muninn/.
#
#   scripts/e2e-quit.sh <path/to/Muninn.app>
#
# Sends real quit requests, like the ones the Dock and ⌘Tab+Q send, to the
# Ledger and to the keeper; kills the Ledger; opens it again; and stops
# everything the way the Ledger's "Quit Completely" does. The Ledger window
# shows a few times. It doesn't change the clipboard and sends no keys.
set -u

app=$(cd "${1:?usage: e2e-quit.sh <path/to/Muninn.app>}" && pwd -P)
repo=$(cd "$(dirname "$0")/.." && pwd -P)
macos="$app/Contents/MacOS"
home=$(mktemp -d /tmp/muninn-quit.XXXX)
export CFFIXED_USER_HOME="$home"
keeper=
fails=0

ledger_pid() { pgrep -f "Muninn Ledger.app/Contents/MacOS/muninn-ledger-app" | while read -r p; do
    ps eww -p "$p" | grep -qF "CFFIXED_USER_HOME=$home" && echo "$p"; done | head -1; }
cleanup() {
    [ -n "$keeper" ] && kill "$keeper" 2>/dev/null
    l=$(ledger_pid); [ -n "$l" ] && kill "$l" 2>/dev/null
    rm -rf "$home"
}
trap cleanup EXIT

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
running() { osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($1).$2"; }
# Sends the quit request and reports how long macOS still counts the app as running.
quit_and_time() { osascript -l JavaScript -e "
ObjC.import('AppKit');
const a = \$.NSRunningApplication.runningApplicationWithProcessIdentifier($1), t = Date.now();
a.terminate;
while (!a.terminated && Date.now() - t < 5000) \$.NSRunLoop.currentRunLoop.runUntilDate(\$.NSDate.dateWithTimeIntervalSinceNow(0.01));
a.terminated ? 'gone after ' + (Date.now() - t) + ' ms' : 'still running after 5 s'"; }
# The Ledger's own request, sent by a test process to the copy at a path.
quit_completely() { (cd "$repo" && MUNINN_E2E_KEEPER="$1" swift test --filter QuitCompletelyEndToEndTests 2>&1) | grep "e2e-quit:"; }
policy_is() { [ "$(running "$1" activationPolicy 2>/dev/null)" = "$2" ]; }   # 0 Dock app, 1 menu bar only
helper_answers() { "$macos/muninn" status >/dev/null 2>&1; }
has_ledger() { [ -n "$(ledger_pid)" ]; }
alive() { kill -0 "$1" 2>/dev/null; }
gone() { ! alive "$1"; }
keeper_untouched() { alive "$keeper" && alive "$helper" && helper_answers; }
# --env: if this ever started a new copy, it would still use the temporary home.
open_again() { open --env "CFFIXED_USER_HOME=$home" "$app" 2>/dev/null; }

echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
echo "app: $app"

step "launch"
"$macos/muninn-menubar" >"$home/keeper.log" 2>&1 &
keeper=$!
check "helper answers within 10 s" wait_for 10 helper_answers
helper=$(pgrep -P "$keeper" -x muninnd)
check "the Ledger opened, on the temporary home" wait_for 10 has_ledger
ledger=$(ledger_pid)
[ -n "$ledger" ] || { cat "$home/keeper.log"; exit 1; }
check "the Ledger is a Dock app" wait_for 5 policy_is "$ledger" 0
check "the keeper is in the menu bar only" policy_is "$keeper" 1
echo "keeper pid $keeper, helper pid $helper, Ledger pid $ledger, shown as '$(running "$ledger" localizedName.js)'"
sleep 2

step "a quit request to the Ledger, as the Dock and ⌘Tab+Q send it"
echo "Ledger $(quit_and_time "$ledger")"
check "the Ledger's process ended" wait_for 2 gone "$ledger"
check "the keeper and the same helper are untouched" keeper_untouched

step "a quit request to the keeper"
echo "request sent: $(running "$keeper" terminate)"
sleep 2
check "the keeper and the same helper are untouched" keeper_untouched

step "opening Muninn again"
open_again
check "the Ledger is back" wait_for 10 has_ledger
ledger=$(ledger_pid)
check "it is a Dock app" wait_for 5 policy_is "$ledger" 0
sleep 1
open_again
sleep 2
check "opening it twice keeps one Ledger" test "$(ledger_pid)" = "$ledger"

step "kill -9 the Ledger"
kill -9 "$ledger"
sleep 1
check "the keeper and the same helper are untouched" keeper_untouched

step "Quit Completely from the Ledger"
open_again
check "the Ledger is back" wait_for 10 has_ledger
ledger=$(ledger_pid)
sleep 2
quit_completely "/somewhere/else/Muninn.app"
sleep 1
check "a request meant for another copy is ignored" keeper_untouched
quit_completely "$app"
check "the keeper stopped" wait_for 5 gone "$keeper"
check "the helper stopped" wait_for 5 gone "$helper"
check "the Ledger ended" wait_for 5 gone "$ledger"

step "the raven's Quit Completely, carried out in a test process"
out=$(cd "$repo" && MUNINN_E2E_QUIT=1 swift test --filter QuitEndToEndTests 2>&1)
printf '%s\n' "$out" | grep "e2e-quit:"
check "terminate alone is refused" sh -c 'printf "%s" "$1" | grep -q "terminate alone was refused"' _ "$out"
check "Quit Completely stops Muninn" sh -c 'printf "%s" "$1" | grep -q "Quit Completely is stopping Muninn" && ! printf "%s" "$1" | grep -q "still running after"' _ "$out"

step "result: $fails failure(s)"
[ "$fails" -eq 0 ]
