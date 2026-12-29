#!/bin/sh
# Gate U end-to-end run (D40) of a built Muninn.app, against the real system
# pasteboard but a temporary data directory: CFFIXED_USER_HOME points the
# unmodified release binaries at a throwaway home, so nothing touches
# ~/Library/Application Support/Muninn/ (AGENTS.md rule 1).
#
#   scripts/e2e-gate-u.sh <path/to/Muninn.app>
#
# The home lives under /tmp because a Unix socket path must fit in 104 bytes.
# It overwrites the clipboard while it runs, and restores plain text after.
set -u

app="${1:?usage: e2e-gate-u.sh <path/to/Muninn.app>}"
macos="$app/Contents/MacOS"
home=$(mktemp -d /tmp/muninn-e2e.XXXX)
export CFFIXED_USER_HOME="$home"
data="$home/Library/Application Support/Muninn"
fails=0

cli() { "$macos/muninn" "$@"; }
step() { printf '\n== %s\n' "$*"; }
check() { # check <description> <command...>
    desc=$1; shift
    if "$@"; then echo "PASS $desc"; else echo "FAIL $desc"; fails=$((fails + 1)); fi
}
helper_pid() { pgrep -f "^$macos/muninnd" | head -1; }
wait_for() { # wait_for <seconds> <command...>
    n=$(( $1 * 10 )); shift
    while [ $n -gt 0 ]; do "$@" && return 0; sleep 0.1; n=$((n - 1)); done
    return 1
}
helper_answers() { cli status >/dev/null 2>&1; }
count() { cli list --json | /usr/bin/python3 -I -c 'import json,sys; print(json.load(sys.stdin)["total"])'; }
item_with() { # item_with <kind> -> id of the newest item of that kind
    cli list --json | /usr/bin/python3 -I -c '
import json,sys
items=[i for i in json.load(sys.stdin)["items"] if i["kind"]==sys.argv[1]]
print(items[0]["id"] if items else "")' "$1"
}

saved_clipboard=$(pbpaste 2>/dev/null || true)
echo "macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion)), $(uname -m)"
echo "app: $app"
echo "temporary home: $home"
cli --version

step "launch the menu bar app; it starts the helper"
"$macos/muninn-menubar" >/dev/null 2>&1 &
app_pid=$!
check "helper answers within 10 s" wait_for 10 helper_answers
pid1=$(helper_pid)
echo "menu bar pid $app_pid, helper pid $pid1"
check "data directory is the temporary one" test -f "$data/muninn.db"
check "fresh history is empty" test "$(count)" = 0
check "only the helper links SQLite" sh -c "otool -L '$macos/muninnd' | grep -q sqlite && ! otool -L '$macos/muninn-menubar' | grep -q sqlite && ! otool -L '$app/Contents/Applications/Muninn Ledger.app/Contents/MacOS/muninn-ledger-app' | grep -q sqlite"
# The Ledger, an app of its own (D43), is open by now and reading; it must do
# so through the helper.
sleep 3
ledger_pid=$(for p in $(pgrep -x muninn-ledger-app); do ps eww -p "$p" | grep -qF "CFFIXED_USER_HOME=$home" && echo "$p"; done | head -1)
check "the Ledger is open" test -n "$ledger_pid"
check "the Ledger has no database file open" sh -c "! /usr/sbin/lsof -p '$ledger_pid' | grep -q 'muninn\.db'"
check "the app has no database file open" sh -c "/usr/sbin/lsof -p $pid1 | grep -q 'muninn\.db' && ! /usr/sbin/lsof -p $app_pid | grep -q 'muninn\.db'"

step "capture text, rich text, an image and a file reference"
printf 'muninn e2e plain text %s' "$$" | pbcopy
check "text captured" wait_for 5 sh -c "[ -n \"\$($macos/muninn search 'e2e plain text' --json | grep '\"id\"')\" ]"
printf '{\\rtf1\\ansi muninn e2e {\\b rich} text}' | pbcopy -Prefer rtf
check "rich text captured" wait_for 5 sh -c "[ -n \"\$($macos/muninn search --type rich_text --json | grep '\"id\"')\" ]"
png="$home/e2e.png"
/usr/bin/python3 -I - "$png" <<'PY'
import struct, sys, zlib
w, h = 4, 4
raw = b"".join(b"\x00" + bytes([255, 0, 0]) * w for _ in range(h))
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
PY
osascript -e "set the clipboard to (read (POSIX file \"$png\") as «class PNGf»)"
check "image captured" wait_for 5 sh -c "[ -n \"\$($macos/muninn search --type image --json | grep '\"id\"')\" ]"
echo "e2e file" > "$home/e2e-file.txt"
osascript -e "set the clipboard to (POSIX file \"$home/e2e-file.txt\")"
check "file reference captured" wait_for 5 sh -c "[ -n \"\$($macos/muninn search --type file --json | grep '\"id\"')\" ]"
cli list

step "search, get, history"
cli search e2e
text_id=$(cli search 'e2e plain text' --json | /usr/bin/python3 -I -c 'import json,sys; print(json.load(sys.stdin)["items"][0]["id"])')
image_id=$(item_with image)
file_id=$(item_with file)
cli get "$text_id"; echo
cli history "$text_id"
cli get "$image_id"
check "get of an image exits 0" sh -c "$macos/muninn get $image_id >/dev/null"
check "history of the text item exits 0" sh -c "$macos/muninn history $text_id >/dev/null"

step "paste writes stored bytes to stdout"
check "paste returns the text" test "$(cli paste "$text_id")" = "muninn e2e plain text $$"
cli paste "$image_id" > "$home/pasted.png"
check "paste returns the exact image bytes" cmp -s "$png" "$home/pasted.png"

step "copy back to the clipboard"
printf 'something else' | pbcopy
sleep 1
cli copy "$text_id"
check "clipboard holds the copied text" test "$(pbpaste)" = "muninn e2e plain text $$"
sleep 1
check "copy-back recorded once, not as a new item" test "$(cli search 'e2e plain text' --json | grep -c '"id"')" = 1

step "pin, unpin"
cli pin "$text_id"
check "pinned filter finds it" sh -c "$macos/muninn search --pinned --json | grep -q '\"id\" *: *$text_id'"
cli unpin "$text_id"

step "pause, resume"
cli pause
printf 'muninn e2e while paused %s' "$$" | pbcopy
sleep 1.5
check "nothing captured while paused" test -z "$(cli search 'while paused' --json | grep '"id"')"
cli resume
printf 'muninn e2e after resume %s' "$$" | pbcopy
check "captured after resume" wait_for 5 sh -c "[ -n \"\$($macos/muninn search 'after resume' --json | grep '\"id\"')\" ]"

step "delete"
cli delete "$file_id"
check "deleted item is gone" sh -c "! $macos/muninn get $file_id >/dev/null 2>&1"

step "status and doctor"
cli status
cli doctor
before=$(count)
echo "items before the crash: $before"

step "kill -9 the helper; the menu bar app restarts it"
kill -9 "$pid1"
check "a new helper answers within 10 s" wait_for 10 sh -c "[ -n \"\$(pgrep -f '^$macos/muninnd')\" ] && [ \"\$(pgrep -f '^$macos/muninnd' | head -1)\" != $pid1 ] && $macos/muninn status >/dev/null 2>&1"
pid2=$(helper_pid)
echo "helper pid after restart: $pid2"
check "history intact after restart" test "$(count)" = "$before"
check "image bytes intact after restart" sh -c "$macos/muninn paste $image_id | cmp -s '$png' -"
printf 'muninn e2e after restart %s' "$$" | pbcopy
check "capture works after restart" wait_for 5 sh -c "[ -n \"\$($macos/muninn search 'after restart' --json | grep '\"id\"')\" ]"

step "pause survives a helper restart"
cli pause
kill -9 "$pid2"
check "a new helper answers within 10 s" wait_for 10 sh -c "[ -n \"\$(pgrep -f '^$macos/muninnd')\" ] && [ \"\$(pgrep -f '^$macos/muninnd' | head -1)\" != $pid2 ] && $macos/muninn status >/dev/null 2>&1"
check "still paused" sh -c "$macos/muninn status --json | grep -q '\"isPaused\" *: *true'"
printf 'muninn e2e paused restart %s' "$$" | pbcopy
sleep 1.5
check "nothing captured while still paused" test -z "$(cli search 'paused restart' --json | grep '"id"')"
cli resume

step "a command interrupted mid-reply doesn't take the helper down"
pid3=$(helper_pid)
/usr/bin/python3 -I - "$data/muninn.sock" <<'PY'
import socket, sys
for _ in range(20):
    s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1])
    s.sendall(b'{"version":2,"method":"diagnostics","params":{}}\n'); s.close()
PY
sleep 1
check "same helper still answers" sh -c "[ \"\$(pgrep -f '^$macos/muninnd' | head -1)\" = $pid3 ] && $macos/muninn status >/dev/null"

step "quit the menu bar app; it stops the helper"
kill -TERM "$app_pid"
check "helper stopped within 5 s" wait_for 5 sh -c "[ -z \"\$(pgrep -f '^$macos/muninnd')\" ]"

[ -n "$ledger_pid" ] && kill "$ledger_pid"

printf '%s' "$saved_clipboard" | pbcopy
rm -rf "$home"
step "result: $fails failure(s)"
[ "$fails" -eq 0 ]
