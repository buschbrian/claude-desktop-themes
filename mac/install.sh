#!/bin/sh
# Builds the moving desktop on this Mac and puts it in your own Applications folder.
#     sh install.sh [folder]
# If it is running from there, it starts again with the new one.
set -eu
xcode-select -p >/dev/null 2>&1 || { echo "This needs Apple's command line tools. Run: xcode-select --install" >&2; exit 1; }
folder="${1:-$HOME/Applications}"
mkdir -p "$folder"
target="$(cd "$folder" && pwd -P)/Quiet West.app"
cd "$(dirname "$0")"
# Built to one side, so a failure leaves the old one alone.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Quiet West.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O desktop/*.swift -o "$app/Contents/MacOS/quiet-west"
cp -R ../live/quiet-west.html desktop/*.metal desktop/layers.js desktop/relief "$app/Contents/Resources/"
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
<key>CFBundleShortVersionString</key><string>0.7.0</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
pattern=$(printf '%s' "$target" | sed 's/[][\.*^$+?(){}|]/\\&/g')
running=$(pgrep -f "^$pattern/Contents/MacOS/quiet-west\$" || true)
[ -z "$running" ] || kill $running
rm -rf "$target"
mv "$app" "$target"
echo "Built $target"
if [ -n "$running" ]; then
  while kill -0 $running 2>/dev/null; do sleep 0.2; done
  # macOS can take a moment to notice that the old one is gone.
  for wait in 1 2 4; do sleep $wait; open "$target" 2>/dev/null && break; done
fi
