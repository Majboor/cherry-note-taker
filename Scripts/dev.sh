#!/bin/bash
# The Dev app shows "DEV" in orange in the menu bar. Quit it when you are done testing:
#   osascript -e 'tell application id "io.logicpacks.app.dev" to quit'
# Fast local dev build: "LogicPacks Dev.app" (bundle id io.logicpacks.app.dev) in ~/Applications.
# Runs next to a live Cherry/LogicPacks without touching it: no nasnote:// scheme, no clipboard or
# screenshot watcher, no global hotkeys. Settings migrate from Cherry on first launch (copy only).
#   Scripts/dev.sh            build + (re)launch
#   Scripts/dev.sh --no-open  build only
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
APP="$HOME/Applications/LogicPacks Dev.app"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
osascript -e 'tell application id "io.logicpacks.app.dev" to quit' >/dev/null 2>&1 || true
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/LogicPacks" "$HERE"/Sources/*.swift
cp "$HERE/packaging/LogicPacks.icns" "$APP/Contents/Resources/"
cp "$HERE/Scripts/rebuild.sh" "$HERE/Scripts/make-launchers.sh" "$HERE/examples/welcome.md" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>LogicPacks Dev</string>
  <key>CFBundleIdentifier</key><string>io.logicpacks.app.dev</string>
  <key>CFBundleVersion</key><string>2.0.0-dev</string>
  <key>CFBundleShortVersionString</key><string>2.0.0-dev</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleExecutable</key><string>LogicPacks</string>
  <key>CFBundleIconFile</key><string>LogicPacks</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>io.logicpacks.app.dev.url</string>
    <key>CFBundleURLSchemes</key><array><string>logicpacks-dev</string></array>
  </dict></array>
</dict></plist>
PL
# Sign with the Developer ID when it is in the keychain: a stable signature keeps macOS privacy
# grants (e.g. access to a spaces folder on the Desktop) across rebuilds. Ad-hoc otherwise.
SIGN_ID="${SIGN_ID:-$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)}"
codesign --force --options runtime --timestamp=none -s "${SIGN_ID:--}" "$APP" >/dev/null 2>&1 || codesign --force -s - "$APP"
"$LSREG" -f "$APP" >/dev/null 2>&1 || true
echo "✓ built $APP"
[ "${1:-}" = "--no-open" ] || open "$APP"
