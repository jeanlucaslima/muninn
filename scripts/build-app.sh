#!/bin/sh
# Builds the gate U Muninn.app (D40): a release `swift build` of the menu bar
# app, the helper and the CLI, assembled into a bundle with no Xcode project.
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

if pgrep -f "$app/Contents/MacOS/" >/dev/null 2>&1; then
    echo "build-app: $app is running; quit Muninn first" >&2
    exit 1
fi

swift build -c release --product muninn-menubar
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

# Inner binaries first, then the bundle.
for exe in muninnd muninn muninn-menubar; do
    codesign --force --sign - "$macos/$exe"
done
codesign --force --sign - "$staging/Muninn.app"

mkdir -p "$dest"
rm -rf "$app"
mv "$staging/Muninn.app" "$app"
echo "build-app: built $app ($version)"
