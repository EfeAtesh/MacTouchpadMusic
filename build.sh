#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=build/Tını.app
mkdir -p "$app/Contents/MacOS"
swiftc -O -module-cache-path "$PWD/build/cache" main.swift MIDI.swift Trackpad.swift -o "$app/Contents/MacOS/Tini"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.MacTouchpadMusic.Tini</string>
<key>CFBundleName</key><string>Tını</string>
<key>CFBundleExecutable</key><string>Tini</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
