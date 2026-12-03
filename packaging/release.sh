#!/bin/bash
# Build a signed (and, when possible, notarized) LogicPacks.dmg (universal: Apple silicon + Intel).
#
#   packaging/release.sh 2.0.0
#   DEV=1 packaging/release.sh 2.0.0-dev     # "LogicPacks Dev.app", bundle id io.logicpacks.app.dev,
#                                            # no nasnote:// scheme, no clipboard watcher, no hotkeys
#
# Needs (from the environment, never committed):
#   SIGN_ID          "Developer ID Application: NAME (TEAMID)"
#   NOTARY_KEY       path to an App Store Connect API key (.p8)
#   NOTARY_KEY_ID    its Key ID
#   NOTARY_ISSUER    its Issuer ID
#   NOTARY_VIA       optional user@host to reach Apple through (packaging/notarize-via-ssh.sh)
# Without SIGN_ID it builds an ad-hoc signed DMG and skips notarization.
# If notarization is refused (for example an expired Apple Developer agreement) the build still
# finishes as a signed, NOT notarized DMG, and says so: set REQUIRE_NOTARY=1 to fail instead.
# Output: dist/<Name>-<version>.dmg, dist/<Name>.dmg (same bytes) and their .sha256 files.
set -euo pipefail
VERSION="${1:?usage: packaging/release.sh <version>}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
if [ -n "${DEV:-}" ]; then
  NAME="LogicPacks Dev"; BUNDLE_ID="io.logicpacks.app.dev"; SCHEMES="<string>logicpacks-dev</string>"
else
  NAME="LogicPacks"; BUNDLE_ID="io.logicpacks.app"; SCHEMES="<string>logicpacks</string><string>nasnote</string>"
fi
FILE="${NAME// /}"   # LogicPacks / LogicPacksDev
DIST="$HERE/dist"; WORK="$DIST/work"; APP="$WORK/$NAME.app"
rm -rf "$WORK"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$DIST"

echo "› compiling (arm64 + x86_64)"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" -o "$WORK/LogicPacks-$arch" "$HERE"/Sources/*.swift
done
lipo -create -output "$APP/Contents/MacOS/LogicPacks" "$WORK/LogicPacks-arm64" "$WORK/LogicPacks-x86_64"

cp "$HERE/packaging/LogicPacks.icns" "$APP/Contents/Resources/"
cp "$HERE/Scripts/rebuild.sh" "$HERE/Scripts/make-launchers.sh" "$HERE/examples/welcome.md" "$APP/Contents/Resources/"
chmod +x "$APP/Contents/Resources/"*.sh

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>LogicPacks</string>
  <key>CFBundleIconFile</key><string>LogicPacks</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License. Formerly Cherry Note Taker.</string>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>$BUNDLE_ID.url</string>
    <key>CFBundleURLSchemes</key><array>$SCHEMES</array>
  </dict></array>
</dict></plist>
EOF

NOTARIZED=no
notarize() {   # $1 = file to submit; returns non-zero when Apple refuses
  [ -n "${SIGN_ID:-}" ] && [ -n "${NOTARY_KEY:-}" ] || { echo "› skipping notarization (no key)"; return 1; }
  local log; log="$(mktemp)"
  if [ -n "${NOTARY_VIA:-}" ]; then   # this network can't reach Apple: go through user@host (key stays here)
    "$HERE/packaging/notarize-via-ssh.sh" "$1" > "$log" 2>&1 || true
  else
    xcrun notarytool submit "$1" --key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER" \
         --wait --timeout 45m > "$log" 2>&1 || true
  fi
  cat "$log"
  if grep -q "status: Accepted" "$log"; then rm -f "$log"; return 0; fi
  echo "› notarization FAILED:"; sed -n '1,40p' "$log"; rm -f "$log"
  [ -n "${REQUIRE_NOTARY:-}" ] && exit 1
  return 1
}

if [ -n "${SIGN_ID:-}" ]; then
  echo "› signing app with $SIGN_ID"
  codesign --force --timestamp --options runtime -s "$SIGN_ID" "$APP"
else
  codesign --force -s - "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

if [ -n "${SIGN_ID:-}" ] && [ -n "${NOTARY_KEY:-}" ]; then
  echo "› notarizing app"
  ditto -c -k --keepParent "$APP" "$WORK/LogicPacks.zip"
  if notarize "$WORK/LogicPacks.zip"; then xcrun stapler staple "$APP"; NOTARIZED=app; fi
fi

echo "› building dmg"
DMG="$DIST/$FILE-$VERSION.dmg"; STAGE="$WORK/dmg"
rm -rf "$STAGE" "$DMG"; mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"; ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "$NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"
if [ -n "${SIGN_ID:-}" ]; then
  codesign --force --timestamp -s "$SIGN_ID" "$DMG"
  if [ "$NOTARIZED" = app ]; then
    echo "› notarizing dmg"
    if notarize "$DMG"; then xcrun stapler staple "$DMG"; NOTARIZED=yes; fi
  fi
fi
cp "$DMG" "$DIST/$FILE.dmg"
(cd "$DIST" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256" \
            && shasum -a 256 "$FILE.dmg" > "$FILE.dmg.sha256")
echo "✓ $DMG"; cat "$DMG.sha256"
case "$NOTARIZED" in
  yes) echo "✓ signed + notarized + stapled" ;;
  *)   if [ -n "${SIGN_ID:-}" ]; then echo "! signed with Developer ID but NOT notarized (Gatekeeper will warn on first open)"; else echo "! ad-hoc signed only"; fi ;;
esac
