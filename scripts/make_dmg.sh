#!/bin/bash
# Builds, signs and packs Burrow into dist/Burrow-<version>.dmg with a styled install window.
# Signing identity: $SIGN_IDENTITY, else the first Developer ID, else the first Apple Development
# certificate, else ad-hoc. Only a Developer ID plus notarization passes Gatekeeper on other Macs.
# To notarize: store credentials once with
#   xcrun notarytool store-credentials burrow-notary --apple-id <id> --team-id <TEAM> --password <app-specific password>
# then run:  NOTARY_PROFILE=burrow-notary scripts/make_dmg.sh
# The window layout is set through Finder, so macOS may ask to let Terminal control Finder.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="0.2.0"
VOL="Burrow"
scripts/bundle.sh >/dev/null
[ -f Assets/dmg-background.png ] || swift scripts/make_dmg_background.swift

pick() { security find-identity -v -p codesigning | grep "$1" | head -1 | sed -E 's/^ *[0-9]+\) ([0-9A-F]+) .*/\1/' || true; }
IDENTITY="${SIGN_IDENTITY:-$(pick 'Developer ID Application')}"
IDENTITY="${IDENTITY:-$(pick 'Apple Development')}"
IDENTITY="${IDENTITY:--}"
echo "Signing with: $IDENTITY"

APP="Burrow.app"
codesign --force --deep --options runtime --timestamp --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"

mkdir -p dist
DMG="dist/Burrow-$VERSION.dmg"
RW="$(mktemp -d)/rw.dmg"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir "$STAGE/.background"
cp Assets/dmg-background.png "$STAGE/.background/background.png"

[ -d "/Volumes/$VOL" ] && hdiutil detach "/Volumes/$VOL" >/dev/null 2>&1 || true
hdiutil create -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW -size 64m "$RW" >/dev/null
hdiutil attach "$RW" -noverify -noautoopen >/dev/null
cp Assets/AppIcon.icns "/Volumes/$VOL/.VolumeIcon.icns"
SetFile -a C "/Volumes/$VOL" 2>/dev/null || true

osascript <<EOF
tell application "Finder"
  tell disk "$VOL"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {100, 100, 760, 528}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set text size of opts to 13
    set background picture of opts to file ".background:background.png"
    set position of item "Burrow.app" of container window to {180, 200}
    set position of item "Applications" of container window to {480, 200}
    close
    open
    update without registering applications
    delay 2
    close
  end tell
end tell
EOF

sync
hdiutil detach "/Volumes/$VOL" >/dev/null
rm -f "$DMG"
hdiutil convert "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -rf "$STAGE" "$(dirname "$RW")"
codesign --force --sign "$IDENTITY" --timestamp "$DMG"
hdiutil verify "$DMG" | tail -1

if security find-identity -v -p codesigning | grep "$IDENTITY" | grep -q "Developer ID Application"; then
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "Notarizing (usually a few minutes)..."
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    spctl -a -t open --context context:primary-signature -v "$DMG"
  else
    echo "Signed with Developer ID but not notarized: set NOTARY_PROFILE to finish." >&2
  fi
else
  echo "Not a Developer ID signature: other Macs will block this build. See the notes in this script." >&2
fi
echo "Built $DMG ($(du -h "$DMG" | cut -f1))"
