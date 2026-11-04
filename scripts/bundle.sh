#!/bin/bash
# Builds a release Burrow.app next to the package. Usage: scripts/bundle.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product BurrowApp
swift build -c release --product burrow
BIN="$(swift build -c release --show-bin-path)"

APP="Burrow.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/BurrowApp" "$APP/Contents/MacOS/Burrow"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Burrow</string>
  <key>CFBundleDisplayName</key><string>Burrow</string>
  <key>CFBundleIdentifier</key><string>dev.sameer.burrow</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>Burrow</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built $APP and CLI at $BIN/burrow"
