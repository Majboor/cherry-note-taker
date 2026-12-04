<div align="center">

# LogicPacks for Mac (formerly Cherry Note Taker)

**Your LogicPacks spaces, packs, invites and keys in a native macOS app, plus Cherry's menu-bar notes
and clipboard history.**

![version](https://img.shields.io/badge/version-2.0.4-2563eb)
![platform](https://img.shields.io/badge/macOS-14%2B-lightgrey?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5-f05138?logo=swift&logoColor=white)
![license](https://img.shields.io/badge/license-MIT-22c55e)
![deps](https://img.shields.io/badge/dependencies-none-8b5cf6)

<img src="docs/img/lp-pack.png" width="640" alt="A pack's outcome checks in LogicPacks for Mac">

</div>

---

## LogicPacks

A **space** is a Git repo of **packs**; a pack is one job an agent can finish and prove (spec, reusable
code, outcome checks). The window (Control-Option-Command-N) has a sidebar:

- **My spaces · Shared with me · Public** (by category) · **Invites** (accept / reject) ·
  **Keys** (masked; revoke or kill) · **Notes** (the Cherry notes, read and edit as before).
- **Pack view:** the SPEC.md rendered, the code files, the outcome checks with their last result and the
  route used (free routes first), versions/changelog and reviews.
- **Buttons:** Run checks · Edit · Push · Share with @handle · Open in agent (OpenCode, Claude Code or
  Codex in the pack's folder).
- **Search** across notes and packs.

Everything goes through the [`lp`](https://logicpacks.io/setup.md) command line tool with `--json`, so the
app holds no secrets of its own: key values stay in lp's local vault, the app only sees masked hints.
It looks for lp at `~/.logicpacks/bin/lp` (`curl -fsSL https://logicpacks.io/lp.sh | sh`), never the
`/usr/bin/lp` printer command. Settings (gear icon): another lp program, an lp source checkout, and extra
spaces folders (`LP_SPACES_PATH`).

<div align="center">
<table><tr>
<td align="center"><img src="docs/img/lp-invites.png" width="380"><br><sub><b>Invites</b></sub></td>
<td align="center"><img src="docs/img/lp-keys.png" width="380"><br><sub><b>Keys (masked)</b></sub></td>
</tr></table>
</div>

### Coming from Cherry
- Homebrew: `brew upgrade` moves the `cherry` cask to `logicpacks`. Or run the install script below.
- On first launch the app copies Cherry's settings (domain `com.hico.nasnotes`) into its own
  (`io.logicpacks.app`), quits a running Cherry, and takes over Launch at Login. Cherry's settings and
  Cherry.app are left untouched, so going back is: quit LogicPacks, open Cherry 1.9.
- The notes folder, `rebuild.sh`, the Spotlight launchers and `nasnote://` links keep working.
- `logicpacks://pack/<space>/<pack>`, `logicpacks://invites`, `logicpacks://keys`, `logicpacks://search?q=...`
  open the window at that place.

## Cherry notes and clipboard


- 🗂️ **Menu-bar notes** — an **All Notes** list; open any note to read rendered Markdown.
- ✍️ **Add / edit / delete in-app** — write Markdown, hit **Save**, it's a plain `.md` file.
- 🖼️ **Embed images & PDFs** — paste or 📎-attach; images render inline, PDFs get an in-note viewer.
- 🔗 **Wiki-links & backlinks** — `[[Note Title]]` jumps between notes; a **Linked from** section shows what points here.
- 📌 **Pinned notes, recency sort & drafts that survive** — close the popover mid-edit and pick up where you left off.
- 🔎 **Spotlight launchers** — every note gets its own app; ⌘-Space → type its name → jump straight to it. Or hit **⌃⌥⌘C** anywhere.
- ⚙️ **Run logs, kept apart** — notes agents write as `*-run-<timestamp>` stay out of your list and Spotlight; a **Runs** chip pages them in per agent, 40 at a time.
- ⚡ **Instant at any size** — the folder is indexed once and watched for changes; bodies, run logs, clipboard and screen lists load only when you open them.
- 📋 **Clipboard history** — everything you copy, auto-sorted by **type** and **date**, with search & favourites; file clips get **Copy Path / Copy File / Open / Reveal**.
- 🖼 **Screen tab** — screenshots & screen recordings land here automatically; click one to **write a note** on it, **Reveal in Finder**, Open, or Copy File. Cherry never moves the file.
- 🔊 **Adaptive capture sound** — a soft pop on copy that fades when you re-copy the same thing and resets for new content.
- 🌳 **CherryTree export**, one-click **Copy**, and **Export as PDF**.
- 🪶 **No lock-in, no dependencies** — notes are just files in a folder you choose; pure AppKit + WebKit.

<br>

<div align="center">
<table>
  <tr>
    <td align="center"><img src="docs/img/home.png" width="250"><br><sub><b>All Notes</b></sub></td>
    <td align="center"><img src="docs/img/note.png" width="250"><br><sub><b>Read a note</b></sub></td>
    <td align="center"><img src="docs/img/clips.png" width="250"><br><sub><b>Clipboard history</b></sub></td>
  </tr>
</table>
</div>

---

## 📋 The clipboard manager

Everything you copy is captured into a local history and **auto-classified** — no tagging, no setup.

<div align="center">
<table>
  <tr>
    <td align="center"><img src="docs/img/search.png" width="270"><br><sub><b>Search + filter chips</b></sub></td>
    <td align="center"><img src="docs/img/toast.png" width="270"><br><sub><b>Click to copy back · in-app toast</b></sub></td>
  </tr>
</table>
</div>

| | |
|---|---|
| 🔗 **Links** · ✉️ **Emails** · 📞 **Phones** | detected from plain strings |
| 🎨 **Colors** (with a live swatch) · 🌐 **IPs** | `#3b82f6`, `192.168.1.24`, … |
| 💻 **Code** — *auto-labeled by language* | swift · python · js · bash · json · sql · html · … |
| 🐞 **Errors & stack traces** | `TypeError:`, `file.js:42`, tracebacks → their own category |
| 📁 **Paths** · 🖼️ **Images** · 🎞️ **Videos** · 📄 **Files** | thumbnails for images; name + path for files |

Plus:
- 🔁 **Copy the same thing twice?** It doesn't duplicate — the card shows a **×2 / ×3** counter and jumps to the top.
- 🔍 **Search** across preview text, filename, path, language and type.
- ⭐ **Favourites** — star the clips you reuse; they're kept even past the history cap.
- 🔒 **Privacy-aware** — password-manager clips (concealed/transient) are **ignored**; history is capped and local
  (`~/Library/Application Support/NASNotes/clips`). **Clear** anytime.

---

## 🚀 Install

Website: **https://cherry.waleeds.world**. Requires macOS 14 (Sonoma) or newer, Apple silicon or Intel.

```bash
brew install --cask majboor/tap/logicpacks                # Homebrew
curl -fsSL https://cherry.waleeds.world/install.sh | bash  # or the install script
```

Or download [LogicPacks.dmg](https://github.com/Majboor/cherry-note-taker/releases/latest/download/LogicPacks.dmg).
AI agents: point yours at [AGENTS.md](https://cherry.waleeds.world/AGENTS.md), or at
https://logicpacks.io/setup.md to set up lp, keyd and this app together.

### Build from source

Requirements: Xcode command-line tools (`swiftc`). CherryTree optional (`brew install cherrytree`).

```bash
git clone https://github.com/Majboor/cherry-note-taker.git
cd cherry-note-taker
./Scripts/dev.sh                  # "LogicPacks Dev.app" (io.logicpacks.app.dev): runs next to an installed
                                  # copy, no clipboard watcher, no hotkeys, no nasnote:// scheme
packaging/release.sh 2.0.0        # the real LogicPacks.app + DMG (see the script for signing/notarizing)
```

---

## 🎯 Usage

| Action | How |
|--------|-----|
| Browse notes | Click the menu-bar item → **All Notes** |
| New note | **+** (top-right) |
| Edit / delete | Open a note → **Edit** → **Save** / **Delete note** |
| Copy a note | Note view → **Copy** |
| Open in CherryTree | Note view → **CherryTree** |
| Open the clipboard | **📋 Clipboard** (top-left of All Notes) |
| Copy an item back | Click it (a toast confirms) |
| Jump to a note from anywhere | ⌘-Space → type `"<Note> Handover"` |

Adding/removing notes auto-runs `Scripts/rebuild.sh` to refresh the CherryTree doc and Spotlight launchers.

---

## 🗄️ Notes store

Notes are `.md` files in the directory set by `NAS_NOTES_DIR` (default `~/.rpidrive/notes`). The first
`# Heading` line becomes the note's title. Back them up, grep them, or sync them however you like.

Adding notes programmatically (e.g. from a script or an AI agent) is just writing a `.md` file —
see **[docs/ADDING-NOTES.md](docs/ADDING-NOTES.md)** for the full handover.

## 🧱 Project layout

```
Sources/main.swift        # menu-bar app, popover, settings migration, nasnote:// + logicpacks:// schemes
Sources/lp.swift          # runs `lp ... --json`, models, pack loader (no secrets in the app)
Sources/lpviews.swift     # the LogicPacks window: rail, spaces/packs, pack view, invites, keys, search
Sources/glass.swift       # the notes window UI (now the Notes section)
Sources/html.swift        # the UI (HTML/CSS/JS) + Markdown renderer, as one inline template
Sources/clipboard.swift   # pasteboard watcher, classifier, on-disk clip store
Scripts/dev.sh            # dev build (separate bundle id)
packaging/release.sh      # signed (+ notarized when Apple accepts) universal DMG
Scripts/install-login-item.sh
Scripts/make-launchers.sh # build/prune the per-note Spotlight apps
Scripts/rebuild.sh        # regenerate CherryTree doc + launchers
```

## 🗺️ Roadmap

See [ROADMAP.md](ROADMAP.md) — standalone editor window, note search, git-backed sync, global hotkey.
Work happens on `feature/*` branches. Changes are logged in [CHANGELOG.md](CHANGELOG.md).

## 📄 License

MIT — see [LICENSE](LICENSE).
