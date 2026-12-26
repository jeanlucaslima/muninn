#!/bin/sh
# Launch the Keeper's Ledger prototype (apps/muninn-ledger) on a safe, read-only
# COPY of real history, so the chronological spine can be felt on your own data
# without the prototype ever touching the live store (AGENTS.md rule 1).
#
#   scripts/ledger.sh            # a copy of the real store (~/…/Muninn)
#   scripts/ledger.sh dev        # a copy of the dev store  (~/…/Muninn-Dev)
#   scripts/ledger.sh synthetic  # built-in synthetic data, no copy
#   scripts/ledger.sh <file.db>  # a copy of a specific database
#
# The copy is made with `sqlite3 -readonly ".backup"` (the online backup API),
# which is consistent even while the helper is writing, and the source is opened
# read-only. The copy lives in a temp dir and is removed when the window closes.
set -eu
cd "$(dirname "$0")/.."

mode="${1:-real}"
support="$HOME/Library/Application Support"

case "$mode" in
    synthetic)
        exec swift run muninn-ledger
        ;;
    real) src="$support/Muninn/muninn.db" ;;
    dev)  src="$support/Muninn-Dev/muninn.db" ;;
    *)    src="$mode" ;;   # a path to a specific database
esac

if [ ! -f "$src" ]; then
    echo "ledger: no database at $src" >&2
    echo "        try: scripts/ledger.sh synthetic" >&2
    exit 1
fi

tmp=$(mktemp -d /tmp/muninn-ledger.XXXX)
copy="$tmp/muninn.db"
trap 'rm -rf "$tmp"' EXIT

# Consistent, read-only snapshot — never opens the live store for writing.
/usr/bin/sqlite3 -readonly "$src" ".backup '$copy'"
echo "ledger: reading a copy of $src ($(du -h "$copy" | cut -f1))"

MUNINN_LEDGER_DB="$copy" swift run muninn-ledger
