#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "Building..."
swift build -c release

APP="/Applications/Breakout.app"
BINARY=".build/arm64-apple-macosx/release/BreakoutMetal"

mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BINARY"      "$APP/Contents/MacOS/Breakout"
cp AppIcon.icns   "$APP/Contents/Resources/AppIcon.icns"

BUNDLE=".build/arm64-apple-macosx/release/BreakoutMetal_BreakoutMetal.bundle/Resources"
[ -d "$BUNDLE" ] && cp -r "$BUNDLE/." "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Breakout</string>
    <key>CFBundleDisplayName</key><string>Breakout</string>
    <key>CFBundleIdentifier</key><string>com.local.breakout</string>
    <key>CFBundleVersion</key><string>1.0</string>
    <key>CFBundleExecutable</key><string>Breakout</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

touch "$APP"
killall Dock 2>/dev/null || true

echo "Done — Breakout.app installed in /Applications."
