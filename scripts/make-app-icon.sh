#!/bin/sh
# Regenerates apps/muninn-menubar/Resources/AppIcon.icns from the keeper
# raven drawn in the design gallery (D · Keeper, docs/brand.md). Run it after
# changing the icon art; scripts/build-app.sh copies the result into the bundle.
# Interim: gate C replaces this with an Icon Composer .icon (docs/brand.md).
set -eu
cd "$(dirname "$0")/.."

work=$(mktemp -d "${TMPDIR:-/tmp}/muninn-icon.XXXXXX")
trap 'rm -rf "$work"' EXIT
swift run -q muninn-gallery --export-app-icon "$work/AppIcon.iconset"
mkdir -p apps/muninn-menubar/Resources
iconutil -c icns -o apps/muninn-menubar/Resources/AppIcon.icns "$work/AppIcon.iconset"
echo "make-app-icon: wrote apps/muninn-menubar/Resources/AppIcon.icns"
