# Changelog

All notable changes to this project are documented here.
The format is loosely based on [Keep a Changelog](https://keepachangelog.com/).

## [2.0.4] - 2026-12-04
### Fixed
- The window could end up as a narrow strip with the sidebar clipped on the left ("icPacks", "ared with me") or
  squeezed (labels cut, counts hidden, traffic lights over the content). A saved or outside-resized frame below the
  minimum was accepted and the fixed-width panels were drawn clipped. The window is now always at least 1180x680
  (restored frames are corrected, off-screen frames are pulled back, outside resizes are clamped), the hosting view
  no longer drives the window size, and the sidebar is fixed at 228 pt with labels that never truncate.
### Added
- Expand all / Collapse all for the space rows in My spaces, Shared with me and Public: one button in the filter
  field, Option+Command+Right / Left, and Option-click on a row's chevron toggles all. The state is remembered per
  list, and filtering expands the matches.

## [2.0.3] - 2026-12-04
### Added
- Skills section (needs lp 1.0.11+): skills written for you from your notes and preferences, proposed ones first
  (with a badge), confirmed ones with the agents they're installed in. Each opens as an editable SKILL.md with
  Confirm (saves your edits too), Save, Delete and Reveal. "Sync to my agents" installs confirmed skills into
  Claude Code, Codex, OpenCode, Cursor and Gemini and shows what it did. Suggestions from new preferences have a
  Draft button. The built-in logicpacks skill can be switched off and on.
- "Make a skill from this note" (wand icon) on every note in your notes: drafts a proposed skill (code blocks
  become scripts/) and opens it for review.
- "Export as Super Skill" on every pack: writes the pack as a standard Agent Skill (SKILL.md + scripts/run.sh).
- Preferences now shows with lp 1.0.11 (`logicpacks me`).
- `logicpacks://skills[/<name>]`.
### Changed
- Authorship: the app runs lp directly with LP_AS_USER=1; lp checks the app's signature and records your
  notes, comments, preferences and skills as you and lets you confirm and delete. The pseudo-terminal workaround
  from 2.0.2 is gone.

## [2.0.2] - 2026-12-04
### Added
- Ledgers (needs lp 1.0.7+). The Notes column header is now a ledger switcher: My notes (your local notes
  folder, never uploaded), ledgers you own, ledgers shared with you (owner and role shown) and the public Core
  ledger. New shared ledger from the switcher.
- Shared and Core ledgers: categories, search, notes with author (people and agents told apart), comment counts;
  synced with the registry when opened. Note view with its thread: comments, issues and fixes, the poster's
  setup (os, arch, lp version) and pack/run references. Post a comment, issue or fix; add a note (write access).
- Comments on your own notes too, once the notes folder is your main ledger (one-click link if it isn't).
- Share a ledger with @handle (read, comment or write) and remove people; lp refuses while secrets remain.
- Inbox section: new notes, comments, issues and fixes from people and their agents, plus invites with
  Accept/Reject; Mark all read; Show read. Click a line to open that note. The popover's Inbox button opens it,
  and its badge counts unread items and invites (refreshed every 2 minutes).
- Preferences section (appears when lp has `logicpacks me`): your preferences for agents by section; ones your
  agents proposed come first with Confirm, and every entry has Edit and Delete.
- `logicpacks://inbox`, `logicpacks://preferences`, `logicpacks://ledger/<owner>/<slug>[/<note>]`.
### Changed
- Actions you take in the app (comments, notes, preferences) are recorded as you (@handle), not as an agent.
- The popover's ledger menu shows owners; picking another ledger opens it in the window.

## [2.0.1] - 2026-12-04
### Changed
- Popover redesign: ledger switcher and a full-width search (focused on open) at the top; one row of the six
  most recently used categories plus More (all categories, with counts); categories that differ only in case or
  dashes are merged (How-to = How-To); a quiet recent-notes list (category dot, title, one-line snippet, time,
  pinned first) that you can move through with the arrow keys and Enter; footer with Inbox (badge), Runs and
  New note; Clipboard and Screen as icons. Folder and Quit moved to the ... menu.
- `logicpacks://popover` opens the popover.

## [2.0.0] - 2026-12-04
Cherry is now **LogicPacks for Mac**. Same repo, MIT, new name and bundle id (`io.logicpacks.app`).
### Added
- LogicPacks window (Control-Option-Command-N) with a sidebar: My spaces, Shared with me, Public (by
  category), Invites (accept/reject), Keys (masked, revoke/kill) and Notes (the Cherry notes UI).
- Pack view: SPEC.md rendered, code files, outcome checks with the last result and the route used,
  routes (free first), key names the pack needs, versions/changelog, reviews.
  Buttons: Run checks, Edit, Push, Share with @handle, Open in agent (OpenCode, Claude Code, Codex).
- Search across notes and packs.
- Everything goes through `lp ... --json` (found at `~/.logicpacks/bin/lp`, or a configured program or
  source checkout, never `/usr/bin/lp`). The app stores no secrets; it caches lp's last JSON answers so the
  window opens instantly. Slow answers (`lp status` lints every space) never hold up the rest.
- `logicpacks://` links (pack, space, invites, keys, public, shared, notes, search).
- Ordered lists in the Markdown preview.
- `Scripts/dev.sh`: "LogicPacks Dev.app" (`io.logicpacks.app.dev`) to test next to an installed copy.
### Changed
- Settings migrate from Cherry (`com.hico.nasnotes`) on first launch, copy only. A running Cherry is quit
  and LogicPacks takes over Launch at Login once; Cherry.app and its settings stay for rollback.
- Notes folder order unchanged (NAS_NOTES_DIR, notesDir setting, ~/.rpidrive/notes, ~/Documents/Cherry);
  new installs without either use `~/Documents/LogicPacks/notes`. `rebuild.sh`, launchers and
  `nasnote://` keep working.
- `packaging/release.sh` builds LogicPacks.dmg; when Apple refuses notarization it still ships a signed
  build and says so (REQUIRE_NOTARY=1 to fail instead). New icon (`packaging/make-lp-icon.swift`).
- Homebrew cask renamed `cherry` -> `logicpacks` (tap `cask_renames.json`).

## [1.9.0]
### Added
- Signed and notarized download (Cherry.dmg, Apple silicon + Intel) and a Homebrew cask:
  `brew install --cask majboor/tap/cherry`. Built by `packaging/release.sh`.
- App icon (`packaging/Cherry.icns`, drawn by `packaging/make-icon.swift`).
- First launch sets itself up: creates the notes folder, seeds a welcome note, and installs the
  helper scripts next to the notes.
### Changed
- Notes folder for new installs is `~/Documents/Cherry` (existing `~/.rpidrive/notes` keeps working;
  override with `NAS_NOTES_DIR` or `defaults write com.hico.nasnotes notesDir <path>`).
- The CherryTree export step is skipped on Macs without the developer tools instead of
  prompting to install them. CherryTree is found in `/usr/local/bin` too.
- Requires macOS 14 (Sonoma) or newer.

## [1.8.0]

### Changed
- **Near-instant popover, however many notes you have.** The notes folder is now indexed
  once and kept in memory; a folder watcher re-reads only files that changed. Clicking the
  menu-bar icon no longer re-reads every `.md` file, nor rebuilds the whole page — the page is
  loaded once and just switches view. The index sent to the page carries titles, categories,
  tags and a one-line preview only; a note's **body is fetched when you open it**, full-text
  search runs in the app (title/tag/preview matches still show instantly), and backlinks are
  computed app-side. Per open, the page went from ~4 MB of inline data to ~30 KB.
- **Clipboard and Screen lists load on demand.** They're fetched when their tab opens, and
  thumbnails stream through `cherry://cthumb/` and `cherry://sthumb/` instead of riding
  inline as base64 (~2.7 MB every click before).
- **Saves no longer thrash the disk.** `make-launchers.sh` leaves launchers that already
  exist alone instead of deleting, rebuilding and re-signing every one on every save; run
  logs are skipped before any per-file work; `rebuild.sh` serialises concurrent rebuilds.

### Added
- **⚙️ Runs — automation run logs, kept apart.** Notes named `*-run-<timestamp>` (the ones
  scheduled agents write, thousands of them) no longer appear in the notes list, the category
  counts, the full-screen window or Spotlight. A **Runs** chip opens them in their own view:
  per-agent filter chips with counts, search, newest first, paged in 40 at a time with
  **Show more**. Open one to read/edit it like any note.
- Live updates: a note created or changed by another tool shows up in the open popover (and
  the full-screen window, when you're not mid-edit) without reopening it.

## [1.7.0]

### Added
- **Screen tab — a home for your screenshots & recordings.** A new **🖼 Screen** tab sits
  beside Clipboard in the quick-note popover. Cherry watches the macOS screen-capture folder
  (the Screenshot.app "Save to" location, Desktop by default) and every new screenshot
  (⌘⇧4) or screen recording (⌘⇧5) lands here automatically, detected by the
  `kMDItemIsScreenCapture` marker macOS stamps on captures. Captures are filed by day, with
  **Screenshots / Recordings** filter chips and search over name + note.
- **Annotate a capture.** Click any capture to open a full preview (streamed via a sandboxed
  `cherry://screen/` handler) with a **Note** field — jot what it's for, ⌘S to save. Notes
  show as a preview line back in the list.
- **Reveal in Finder / Open / Copy File.** Each capture (in the list and the detail view)
  can be revealed in Finder with the file selected, opened, or copied as a real file to paste
  anywhere. Cherry never moves or deletes the underlying file — "remove" just forgets it from
  the list. Also reachable from the menu-bar right-click menu → **Screen Captures**.

## [1.6.0]

### Added
- **Embed images and PDFs in notes.** Attach via the 📎 toolbar button, or just paste an
  image/copied file straight into the editor — it's copied into `notes/assets/` and rendered
  inline (images as figures, PDFs in an inline viewer with **Open · Reveal · Path** actions).
  Served to the WebView through a sandboxed `cherry://asset/` scheme handler.
- **Wiki-links between notes.** `[[Note Title]]` renders as a clickable chip; clicking a link
  to a note that doesn't exist offers to create it. A **Linked from** (backlinks) section
  appears under any note other notes point at. New `[[ ]]` toolbar button.
- **Copy Path / Copy File on clips.** File-ish clipboard items (images, videos, PDFs, files)
  get **Copy Path**, **Copy File** (the real document — paste it in Finder/Mail), **Open**
  and **Reveal** actions. PDFs are now their own clip category with a filter chip.
- **Satisfying, adaptive capture sound.** Copying plays a soft "Pop"; re-copying the *same*
  thing gets dimmer and dimmer, and something new resets to full volume. Toggle it from the
  menu-bar right-click menu; pick another sound with
  `defaults write com.hico.nasnotes captureSoundName Tink`. System notification banners
  (and their alert sound) are gone — feedback is the in-app toast.
- **Drafts survive.** Closing the popover (or the app) mid-edit no longer loses anything —
  the editor state is snapshotted and restored on the next open.
- **Pinned notes.** Pin/Unpin from the note footer (stored as `pinned: true` frontmatter);
  pinned notes sort first with a 📌.
- **Recency sort + timestamps.** Unpinned notes sort by last-edited; each row shows a
  relative time (2m / 3h / 5d).
- **Global hotkey ⌃⌥⌘C** toggles Cherry from anywhere. In-app: **⌘N** new note, **⌘F** search,
  **⌘S** save, **Esc** back.
- **Right-click menu on the 🍒** — New Note, Clipboard History, Capture Sound toggle,
  **Launch at Login** (macOS 13+), Quit.
- **Export note as PDF** from the note footer (full content, not just the visible part).
- **Word & character count** live in the editor's hint bar.

### Changed
- **Deleting a note moves it to the macOS Trash** (recoverable) instead of removing it outright.

### Fixed
- **Overlapping capture sounds.** Apps that write the pasteboard more than once per ⌘C
  (plain + rich flavors) triggered stacked sounds; plays are now coalesced within a short
  window and a new sound stops the previous one instead of overlapping its tail.

## [1.5.0]

### Added
- **Name your note when you create it.** The new-note editor now opens with a dedicated
  **Name** field (focused first) instead of guessing the filename from the first heading.
- **Markdown formatting toolbar.** Buttons for Heading, **Bold**, *Italic*, bulleted list,
  quote, inline code and links — so you can format without knowing Markdown. `⌘B` / `⌘I` also work.

### Fixed
- **Couldn't paste into a note (⌘V did nothing).** A menu-bar (accessory) app has no menu bar,
  so the standard editing shortcuts never reached the editor. Added a proper **Edit** menu
  (Cut/Copy/Paste/Select All/Undo/Redo).
- JS `confirm()` / `alert()` / `prompt()` now show native panels via a `WKUIDelegate` — the
  delete-note confirmation previously failed silently.

## [1.4.0]

### Changed
- **Rebranded to Cherry Note Taker.** The menu-bar item is now **🍒 Cherry**, the app bundle is
  `Cherry.app`, and the repository is `cherry-note-taker`. Internal identifiers
  (`com.hico.nasnotes`, the `nasnote://` scheme, `NAS_NOTES_DIR`) are unchanged for compatibility.
- Screenshots + demo GIF regenerated with the new branding.

## [1.3.0]

### Added
- Clipboard **de-duplication**: re-copying the same content no longer stacks — the existing card gains a
  **×N** counter and moves to the top (images de-duped by content hash).
- A rich README with **real UI screenshots** and a demo **GIF**, plus `Scripts/snapshot.swift` +
  `Scripts/screenshots.sh` to regenerate them from the actual UI.

## [1.2.0]

### Added
- Clipboard: more data types — **emails, errors/stack traces, colors (with swatch), IP addresses,
  phone numbers** — on top of links/code/paths/images/videos/files/text.
- Clipboard **search** field (matches preview, filename, path, language, type).
- Clipboard **favourites**: ★ any clip; a Favourites filter; favourites are protected from the history cap.
- **In-app toast** on copy-back ("Now copied · <type> · <preview>") in the app's own theme.
- Existing string clips are **re-classified on launch**, so items captured before a detector existed
  (e.g. emails, errors) get re-sorted into the right category.

## [1.1.0]

### Added
- **Clipboard history** — a background pasteboard watcher captures everything you copy into an
  on-disk store (`~/Library/Application Support/NASNotes/clips`). A new **Clipboard** view shows
  entries **grouped by date** and filterable by type: **Links, Code, Paths, Images, Videos, Files, Text**.
  - Code is **auto-classified by language** (swift, python, javascript, bash, json, sql, html, …).
  - File **paths are auto-detected** and labeled.
  - Images/photos are thumbnailed inline; files/videos show name + path.
  - Click an entry to **copy it back**; per-item delete and **Clear all**.
  - Password-manager clips marked concealed/transient are **ignored**; history is capped at 300 items.

## [1.0.0]
First public release.

### Added
- Menu-bar status-item app (`LSUIElement`) with a `WKWebView` popover.
- **All Notes** home screen listing every `.md` note with a title + preview.
- Read view with Markdown rendering (headings, code fences, lists, blockquotes, links, inline code).
- **Add / Edit / Delete** notes in-app; edits are written back to the Markdown files atomically.
- `nasnote://<name>` URL scheme; **per-note Spotlight launcher apps** built by `Scripts/make-launchers.sh`.
- **CherryTree** export (`.ctd`) and one-click **Copy** of a whole note.
- `Scripts/rebuild.sh` regenerates the CherryTree doc and prunes/rebuilds launchers after any change.
- Configurable notes store via `NAS_NOTES_DIR` (default `~/.rpidrive/notes`).
- Native macOS look with automatic light/dark support.

[1.0.0]: https://github.com/Majboor/cherry-note-taker/releases/tag/v1.0.0
