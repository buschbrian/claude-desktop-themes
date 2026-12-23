#!/bin/sh
# Builds the moving desktop on this Mac and puts it in your own Applications folder.
#     sh install.sh [folder]
set -eu
cd "$(dirname "$0")"
app="${1:-$HOME/Applications}/Quiet West.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O live-desktop.swift -o "$app/Contents/MacOS/quiet-west"
cp ../live/quiet-west.html "$app/Contents/Resources/"
sips -z 512 512 -s format icns ../quiet-west/.claude-plugin/icon.png --out "$app/Contents/Resources/icon.icns" >/dev/null
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>quiet-west</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundleIdentifier</key><string>io.github.buschbrian.quiet-west</string>
<key>CFBundleName</key><string>Quiet West</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "Built $app"
