#!/bin/sh
# Builds and tests with the module dependency rules enforced (design §4.1):
# a target may import only what Package.swift declares as its dependencies.
# Uses its own build directory, so every file it compiles is checked.
set -eu
cd "$(dirname "$0")/.."

# Clients never link the store or search, directly or through another target.
swift package describe --type json | /usr/bin/python3 -I -c '
import json, sys
deps = {t["name"]: t.get("target_dependencies", []) for t in json.load(sys.stdin)["targets"]}
def reach(name, seen):
    for dep in deps[name]:
        if dep not in seen:
            seen.add(dep)
            reach(dep, seen)
    return seen
bad = [(c, sorted(reach(c, set()) & {"MuninnStore", "MuninnSearch", "CSQLite"})) for c in ("muninn-menubar", "muninn-ledger-app", "muninn-cli")]
for client, found in bad:
    if found: print(f"check: {client} depends on {found}; only the helper opens the store", file=sys.stderr)
sys.exit(any(found for _, found in bad))
'

swift build --build-tests --scratch-path .build/check --explicit-target-dependency-import-check error
swift test --skip-build --scratch-path .build/check
