#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app="Instagram References.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/module-cache
swiftc -swift-version 6 -target "$(uname -m)-apple-macosx14.0" -module-cache-path .build/module-cache \
    InstagramReferences.swift ReferenceDownload.swift -o "$app/Contents/MacOS/InstagramReferences"

cp Assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>InstagramReferences</string>
    <key>CFBundleIdentifier</key><string>dev.boricuacoder.instagram-references</string>
    <key>CFBundleName</key><string>Instagram References</string>
    <key>CFBundleIconFile</key><string>AppIcon.icns</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>3</string>
    <key>CFBundleShortVersionString</key><string>1.1.1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
touch "$app"
