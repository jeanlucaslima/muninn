#!/bin/sh
# Builds the gate U Muninn.app (D40): a release `swift build` of the menu bar
# app, the Ledger, the helper and the CLI, assembled into a bundle with no Xcode project.
# The bundle is ad-hoc signed only (no Developer ID, no notarization; gate C).
#
#   scripts/build-app.sh [destination-dir]   default: ~/Applications
#
# It never launches the app. It refuses to replace a copy that is running.
set -eu
cd "$(dirname "$0")/.."

dest="${1:-$HOME/Applications}"
app="$dest/Muninn.app"
version=$(sed -n 's/.*productVersion = "\(.*\)".*/\1/p' packages/MuninnCore/Sources/IPCMessage.swift)

if pgrep -f "$app/Contents/" >/dev/null 2>&1; then
    echo "build-app: $app is running; right-click the raven and choose Quit Completely first" >&2
    exit 1
fi

swift build -c release --product muninn-menubar
swift build -c release --product muninn-ledger-app
swift build -c release --product muninnd
swift build -c release --product muninn
bin=$(swift build -c release --show-bin-path)

staging=$(mktemp -d "${TMPDIR:-/tmp}/muninn-app.XXXXXX")
trap 'rm -rf "$staging"' EXIT
macos="$staging/Muninn.app/Contents/MacOS"
mkdir -p "$macos"
cp "$bin/muninn-menubar" "$bin/muninnd" "$bin/muninn" "$macos/"
# The app icon (committed asset, derived from the banner art); Finder,
# Login Items and Gatekeeper dialogs show it.
mkdir -p "$staging/Muninn.app/Contents/Resources"
cp apps/muninn-menubar/Resources/AppIcon.icns "$staging/Muninn.app/Contents/Resources/"

cat > "$staging/Muninn.app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>com.muninn.Muninn</string>
    <key>CFBundleName</key>
    <string>Muninn</string>
    <key>CFBundleDisplayName</key>
    <string>Muninn</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleExecutable</key>
    <string>muninn-menubar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$version</string>
    <key>CFBundleVersion</key>
    <string>$version</string>
    <key>LSMinimumSystemVersion</key>
    <string>27.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# The Ledger is an app of its own inside Muninn.app, so that quitting it ends
# its process and leaves the keeper alone (D43). It shows as "Muninn" in the Dock.
ledger="$staging/Muninn.app/Contents/Applications/Muninn Ledger.app/Contents"
mkdir -p "$ledger/MacOS" "$ledger/Resources"
cp "$bin/muninn-ledger-app" "$ledger/MacOS/"
cp apps/muninn-menubar/Resources/AppIcon.icns "$ledger/Resources/"
cp "$staging/Muninn.app/Contents/Info.plist" "$ledger/Info.plist"
plutil -replace CFBundleIdentifier -string com.muninn.Muninn.ledger "$ledger/Info.plist"
plutil -replace CFBundleExecutable -string muninn-ledger-app "$ledger/Info.plist"
plutil -remove LSUIElement "$ledger/Info.plist"

# Inner binaries and the inner app first, then the bundle.
codesign --force --sign - "${ledger%/Contents}"
for exe in muninnd muninn muninn-menubar; do
    codesign --force --sign - "$macos/$exe"
done
codesign --force --sign - "$staging/Muninn.app"

mkdir -p "$dest"
rm -rf "$app"
mv "$staging/Muninn.app" "$app"
echo "build-app: built $app ($version)"
