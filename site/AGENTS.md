# Installing LogicPacks for Mac (instructions for AI agents)

LogicPacks for Mac (formerly Cherry Note Taker) is a free, open-source (MIT) macOS menu-bar app.
It shows the user's LogicPacks spaces, packs, invites and keys through the `lp` command line tool,
and keeps Cherry's Markdown notes and clipboard history.
Source: https://github.com/Majboor/cherry-note-taker · Site: https://cherry.waleeds.world
To set up LogicPacks as a whole (lp, keyd, this app), follow https://logicpacks.io/setup.md instead.

## Requirements
- macOS 14 (Sonoma) or newer, Apple silicon or Intel. Check with `sw_vers -productVersion`.
- If the Mac is older, stop and tell the user. Do not try to build from source as a workaround.

## Install (pick one)
1. If `brew` is on the PATH:
   ```bash
   brew install --cask majboor/tap/logicpacks
   ```
2. Otherwise run the install script. It verifies the download's SHA-256, the signature and Apple's
   Gatekeeper verdict before installing, and installs nothing if a check fails:
   ```bash
   curl -fsSL https://cherry.waleeds.world/install.sh | bash
   ```
Do not use `sudo`. Do not disable Gatekeeper or remove quarantine attributes.

## Check it worked
```bash
pgrep -f LogicPacks.app/Contents/MacOS/LogicPacks && echo running
```
If it is not running: `open -b io.logicpacks.app`.

## Tell the user
- LogicPacks lives in the menu bar. Control-Option-Command-C: quick notes. Control-Option-Command-N: the
  window with My spaces, Shared with me, Public, Invites, Keys and Notes.
- The app needs `lp`: `~/.logicpacks/bin/lp` (install: `curl -fsSL https://logicpacks.io/lp.sh | sh`).
  On macOS `/usr/bin/lp` is the printer command, not LogicPacks.
- Notes folder: read it with `defaults read io.logicpacks.app notesDir`; if unset it is `~/.rpidrive/notes`
  when that exists, else `~/Documents/Cherry` when that exists, else `~/Documents/LogicPacks/notes`.
- Coming from Cherry: settings are copied on first launch, a running Cherry is quit, Cherry.app stays.

## Adding notes for the user
A note is a Markdown file in the notes folder. The app picks up new files on its own.
```markdown
---
category: General
tags: example, howto
---
# Note title

Body in Markdown.
```
- File name: lowercase-with-hyphens, `.md`. The first `# ` line is the title.
- Files named `*-run-<digits>.md` are treated as agent run logs and kept out of the main list.
- Never delete or rewrite notes you did not create unless the user asks.

## Uninstall
```bash
brew uninstall --cask logicpacks   # if installed with Homebrew
# or
osascript -e 'tell application id "io.logicpacks.app" to quit'; rm -rf /Applications/LogicPacks.app ~/Applications/LogicPacks.app
```
The notes folder and lp (`~/.logicpacks`) are left in place.
