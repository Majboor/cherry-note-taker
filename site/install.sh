#!/bin/bash
# Install LogicPacks for Mac (formerly Cherry): https://cherry.waleeds.world
#   curl -fsSL https://cherry.waleeds.world/install.sh | bash
# Downloads the signed DMG, checks its SHA-256 and Apple's Gatekeeper verdict, copies LogicPacks.app
# into /Applications (or ~/Applications if that isn't writable), quits a running Cherry, and opens it.
# Cherry.app is left in place (to go back: quit LogicPacks, open Cherry).
# Optional: LOGICPACKS_NO_OPEN=1 to not open the app afterwards.
set -euo pipefail
BASE="${CHERRY_BASE:-https://cherry.waleeds.world}"
say(){ printf '\033[1m›\033[0m %s\n' "$*"; }
die(){ printf 'logicpacks install: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || die "LogicPacks for Mac runs on macOS only. For lp on Linux/Windows see https://logicpacks.io/setup.md"
major="$(sw_vers -productVersion | cut -d. -f1)"
[ "$major" -ge 14 ] || die "LogicPacks needs macOS 14 (Sonoma) or newer; this Mac has $(sw_vers -productVersion)."

tmp="$(mktemp -d)"; mnt="$tmp/mnt"
cleanup(){ hdiutil detach -quiet "$mnt" >/dev/null 2>&1 || true; rm -rf "$tmp"; }
trap cleanup EXIT

say "Downloading LogicPacks"
curl -fsSL "$BASE/LogicPacks.dmg" -o "$tmp/LogicPacks.dmg"
want="$(curl -fsSL "$BASE/LogicPacks.dmg.sha256" | awk '{print $1}')"
got="$(shasum -a 256 "$tmp/LogicPacks.dmg" | awk '{print $1}')"
[ -n "$want" ] && [ "$want" = "$got" ] || die "checksum mismatch (expected $want, got $got). Nothing was installed."
say "Checksum OK"

hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mnt" "$tmp/LogicPacks.dmg"
[ -d "$mnt/LogicPacks.app" ] || die "the disk image has no LogicPacks.app. Nothing was installed."
id="$(defaults read "$mnt/LogicPacks.app/Contents/Info" CFBundleIdentifier 2>/dev/null || true)"
[ "$id" = io.logicpacks.app ] || die "unexpected app in the disk image ($id). Nothing was installed."
codesign --verify --deep --strict "$mnt/LogicPacks.app" 2>/dev/null || die "the app's signature is not valid. Nothing was installed."
if ! spctl --assess --type execute "$mnt/LogicPacks.app" 2>/dev/null; then
  die "Apple's Gatekeeper did not accept this build (it is signed but not notarized yet). Nothing was installed. Download $BASE/LogicPacks.dmg and open it yourself, or wait for the notarized build."
fi
say "Signed and accepted by Gatekeeper"

dest=/Applications
# The older LogicPacks workspace app (io.logicpacks.desktop) also calls itself LogicPacks.app: never replace it.
if [ -d /Applications/LogicPacks.app ] && [ "$(defaults read /Applications/LogicPacks.app/Contents/Info CFBundleIdentifier 2>/dev/null)" != io.logicpacks.app ]; then
  dest="$HOME/Applications"
elif [ ! -w /Applications ] || [ -d "$HOME/Applications/LogicPacks.app" ]; then
  dest="$HOME/Applications"
fi
mkdir -p "$dest"
osascript -e 'tell application id "io.logicpacks.app" to quit' >/dev/null 2>&1 || true
pkill -x Cherry 2>/dev/null || true   # LogicPacks replaces it; Cherry.app stays installed
rm -rf "$dest/LogicPacks.app"
ditto "$mnt/LogicPacks.app" "$dest/LogicPacks.app"
[ -n "${LOGICPACKS_NO_OPEN:-}" ] || open "$dest/LogicPacks.app"

say "Installed $dest/LogicPacks.app"
echo "  LogicPacks is in your menu bar. Control-Option-Command-C: quick notes. Control-Option-Command-N: spaces, packs, keys."
echo "  It reads packs through the lp tool. Don't have lp yet? curl -fsSL https://logicpacks.io/lp.sh | sh"
