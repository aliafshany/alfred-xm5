#!/bin/bash
# Builds the helper app and the panel into workflow/. A rebuilt helper has a
# new signature, so macOS asks for Bluetooth again.
set -euo pipefail
cd "$(dirname "$0")"
app="workflow/xm5.alfredui/XM5 Helper.app/Contents"
mkdir -p "$app/MacOS"
cat > "$app/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.ali.xm5.helper</string>
<key>CFBundleName</key><string>XM5 Helper</string>
<key>CFBundleExecutable</key><string>xm5</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSBluetoothAlwaysUsageDescription</key><string>Reads and changes the settings of your WH-1000XM5 from Alfred.</string>
</dict></plist>
P
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13.0" xm5.swift -o "$tmp/$arch"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$app/MacOS/xm5"
codesign --force --sign - "workflow/xm5.alfredui/XM5 Helper.app"
/usr/bin/python3 build.py
mkdir -p dist
rm -f dist/XM5.alfredworkflow
(cd workflow && zip -q -X -r ../dist/XM5.alfredworkflow . -x "*/.DS_Store" ".DS_Store")
