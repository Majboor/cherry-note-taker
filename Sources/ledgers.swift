import SwiftUI
import AppKit

// Ledgers (lp 1.0.7+): shared notebooks for people and their agents. Everything goes through
// `logicpacks ledger | note | comment | inbox --json`; the app keeps no copy of its own.
// The main ledger is the local notes folder (NOTES_DIR) and keeps using the Cherry note store;
// comments on it are files under <notes>/comments/<note>/, read here for display only.

// MARK: - Models

struct LPLedger: Identifiable, Hashable {
    let id: String
    var title: String
    var role: String          // owner | write | comment | read | "" (local)
    var group: String         // own | shared | public | "" (local only)
    var local: Bool
    var path: String
    var remoteNotes: Int
    var removed: Bool
    var owner: String { String(id.split(separator: "/").first ?? "") }
    var slug: String { String(id.split(separator: "/").last ?? "") }
    var isCore: Bool { id == "logicpacks/core" }
    var canWrite: Bool { local || ["owner", "write"].contains(role) }
    var canComment: Bool { canWrite || role == "comment" }
}

struct LNote: Identifiable, Hashable {
    var id: String { note }
    let note: String
    let title: String
    let category: String
    let tags: String
    let author: String
    let mtime: Double
    var comments: Int
}

struct LCategory: Identifiable, Hashable { var id: String { key }; let key: String; let name: String; let count: Int }

struct LComment: Identifiable, Hashable {
    let id: String
    let author: String
    let kind: String          // comment | issue | fix | run
    let created: String
    let body: String
    let env: [String: String]
    let refs: [String]
}

struct LNoteDetail: Hashable {
    let ledger: String
    let note: String
    let title: String
    let category: String
    let text: String
    let comments: [LComment]
    var author: String { frontmatterValue(text, "author") }
    var links: String { frontmatterValue(text, "links") }
    var body: String { stripFrontmatter(text) }
}

struct LInboxItem: Identifiable, Hashable {
    let id: Int
    let kind: String
    let ledger: String
    let ref: String
    let actor: String
    let text: String
    let created: Double
    let read: Bool
}

struct LPref: Identifiable, Hashable {
    let id: String
    let text: String
    let by: String
    let date: String
    let status: String        // confirmed | proposed
    let section: String
    let why: [String]
}

let PREF_SECTIONS: [(String, String)] = [
    ("approvals", "Approval rules"), ("donts", "Don'ts"), ("work", "How I work"), ("level", "Technical level"),
    ("style", "Writing style"), ("budget", "Budget and free-first"), ("tools", "Tools I use"), ("other", "Other"),
]

func frontmatterValue(_ text: String, _ key: String) -> String {
    guard text.hasPrefix("---") else { return "" }
    for raw in text.split(separator: "\n").dropFirst() {
        let line = String(raw)
        if line.hasPrefix("---") { break }
        let kv = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        if kv.count == 2, kv[0] == key { return kv[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"'")) }
    }
    return ""
}

/// "2026-12-04T11:08:54" (lp, local time) or epoch seconds → "5m ago" style text.
func agoText(_ t: Double) -> String {
    guard t > 0 else { return "" }
    if abs(Date().timeIntervalSince1970 - t) < 60 { return "just now" }
    let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
    return f.localizedString(for: Date(timeIntervalSince1970: t), relativeTo: Date())
}
func isoSeconds(_ s: String) -> Double {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    return f.date(from: String(s.prefix(19)))?.timeIntervalSince1970 ?? 0
}
/// "agent:claude@haroon" → "claude (agent of @haroon)", "@waleed" → "@waleed".
func authorLabel(_ a: String) -> String {
    if a.hasPrefix("agent:") {
        let rest = a.dropFirst(6)
        let parts = rest.split(separator: "@", maxSplits: 1).map(String.init)
        return parts.count == 2 ? "\(parts[0]) · agent of @\(parts[1])" : String(rest)
    }
    return a.isEmpty ? "unknown" : (a.hasPrefix("@") ? a : "@" + a)
}
func isAgentAuthor(_ a: String) -> Bool { a.hasPrefix("agent:") }

// MARK: - Store

@MainActor
final class LedgerStore: ObservableObject {
    static let shared = LedgerStore()

    @Published var ledgers: [LPLedger] = []
    @Published var ledgersError: String? = nil
    @Published var currentID: String = UserDefaults.standard.string(forKey: "lpLedger") ?? "" {
        didSet {
            UserDefaults.standard.set(currentID, forKey: "lpLedger")
            if oldValue != currentID { notes = []; categories = []; selected = nil; detail = nil; category = nil; filter = ""; loadNotes() }
        }
    }
    @Published var notes: [LNote] = []
    @Published var categories: [LCategory] = []
    @Published var category: String? = nil
    @Published var filter = ""
    @Published var notesLoading = false
    @Published var notesError: String? = nil
    @Published var selected: String? = nil
    @Published var detail: LNoteDetail? = nil
    @Published var detailLoading = false

    @Published var inbox: [LInboxItem] = []
    @Published var inboxInvites: [LPInvite] = []
    @Published var unread = 0
    @Published var inboxError: String? = nil
    @Published var showRead = false { didSet { refreshInbox() } }

    @Published var prefsAvailable = false
    @Published var prefs: [LPref] = []
    @Published var prefsFile = ""
    @Published var prefsError: String? = nil

    @Published var busy: Set<String> = []
    /// Bumped after every comment posted from the app (threads reload on it).
    @Published var commentsVersion = 0
    /// Dev builds (UI tests): open the share sheet of the current ledger.
    @Published var requestShare = false
    /// Called whenever the inbox count or the ledger list changes (the popover mirrors both).
    var onChange: (() -> Void)? = nil
    private var timer: Timer? = nil

    var handle: String? { LPStore.shared.handle }
    var inboxCount: Int { unread + inboxInvites.count }

    // MARK: which ledger

    var mainID: String {
        if let m = ledgers.first(where: { $0.local && $0.slug == "main" && (handle == nil || $0.owner == handle) }) { return m.id }
        return (handle ?? "me") + "/main"
    }
    var mainLedger: LPLedger? { ledgers.first { $0.id == mainID } }
    /// The main ledger in lp is this app's notes folder (so comments land next to the notes).
    var mainLinked: Bool {
        guard let m = mainLedger else { return false }
        return (m.path as NSString).standardizingPath == (NOTES_DIR as NSString).standardizingPath
    }
    var isMain: Bool { currentID.isEmpty || currentID == mainID || currentID == "main" }
    var current: LPLedger? { isMain ? mainLedger : ledgers.first { $0.id == currentID } }
    var mine: [LPLedger] { ledgers.filter { $0.id != mainID && ($0.group == "own" || ($0.group.isEmpty && $0.owner == handle)) && !$0.isCore } }
    var shared: [LPLedger] { ledgers.filter { ($0.group == "shared" || ($0.group.isEmpty && $0.owner != handle && !$0.local)) && !$0.isCore } }
    var core: [LPLedger] { ledgers.filter { $0.isCore } }

    func name(_ l: LPLedger?) -> String {
        guard let l else { return "My notes" }
        if l.id == mainID { return "My notes" }
        if l.isCore { return "Core" }
        return (!l.title.isEmpty && l.title != l.id) ? l.title : l.slug
    }
    var currentName: String { isMain ? "My notes" : name(current ?? LPLedger(id: currentID, title: "", role: "", group: "", local: false, path: "", remoteNotes: 0, removed: false)) }

    func switchTo(_ id: String) {
        currentID = (id == mainID || id == "main") ? "" : id
        if !isMain && notes.isEmpty { loadNotes() }
    }

    // MARK: refresh

    func start() {
        guard timer == nil else { return }
        refresh()
        // The inbox is cheap (one registry call): keep the popover badge current.
        timer = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { _ in
            Task { @MainActor in LedgerStore.shared.refreshInbox() }
        }
    }

    func refresh() {
        guard LPLocator.locate() != nil else { return }
        LP.run(["ledger", "ls", "--json"], timeout: 30) { [weak self] r in
            guard let self else { return }
            if let j = r.json as? [String: Any] {
                self.ledgersError = nil
                self.ledgers = (j["ledgers"] as? [[String: Any]] ?? []).map(Self.ledger)
                if !self.isMain && self.notes.isEmpty { self.loadNotes() }
            } else if r.err.contains("invalid choice") {
                self.ledgersError = "This lp has no ledgers yet. Update it: logicpacks self-update"
            } else {
                self.ledgersError = r.message
            }
            self.onChange?()
        }
        refreshInbox()
        refreshPrefs()
        SkillStore.shared.refresh()
    }

    func refreshInbox() {
        guard LPLocator.locate() != nil else { return }
        LP.run(["inbox", "--json"] + (showRead ? ["--all"] : []), timeout: 30) { [weak self] r in
            guard let self else { return }
            if let j = r.json as? [String: Any] {
                self.inboxError = nil
                self.inbox = (j["notifications"] as? [[String: Any]] ?? []).map(Self.inboxItem)
                self.unread = (j["unread"] as? Int) ?? self.inbox.filter { !$0.read }.count
                self.inboxInvites = (j["invites"] as? [[String: Any]] ?? []).map { LPStore.invite($0, incoming: true) }
            } else {
                self.inboxError = r.message.isEmpty ? "lp inbox gave no answer" : r.message
            }
            self.onChange?()
        }
    }

    // MARK: notes of a shared / core ledger

    func loadNotes() {
        guard !isMain else { return }
        let lid = currentID
        let lpath = current?.path ?? ""
        notesLoading = true; notesError = nil
        // Show the local copy first, then sync with the registry and show it again.
        LP.queue.async {
            let first = LP.runSync(["note", "ls", "--ledger", lid, "--limit", "1000", "--json"], timeout: 60)
            let p1 = Self.parseNotes(first, ledgerPath: lpath)
            DispatchQueue.main.async {
                guard LedgerStore.shared.currentID == lid else { return }
                if let p1 { LedgerStore.shared.apply(p1) }
            }
            let sync = LP.runSync(["ledger", "sync", lid, "--json"], timeout: 120)
            let second = LP.runSync(["note", "ls", "--ledger", lid, "--limit", "1000", "--json"], timeout: 60)
            let p2 = Self.parseNotes(second, ledgerPath: lpath)
            DispatchQueue.main.async {
                let s = LedgerStore.shared
                guard s.currentID == lid else { return }
                s.notesLoading = false
                if let p2 { s.apply(p2) } else if p1 == nil { s.notesError = second.message.isEmpty ? first.message : second.message }
                if !sync.ok && s.notesError == nil && !sync.message.isEmpty { s.notesError = "Sync: " + sync.message }
                if let sel = s.selected { s.open(sel, quiet: true) }
            }
        }
    }

    private func apply(_ p: ([LNote], [LCategory])) { notes = p.0; categories = p.1 }

    nonisolated static func parseNotes(_ r: LPRun, ledgerPath: String) -> ([LNote], [LCategory])? {
        guard let j = r.json as? [String: Any], j["notes"] != nil else { return nil }
        let cats = (j["categories"] as? [[String: Any]] ?? []).map {
            LCategory(key: str($0["key"]), name: str($0["name"]), count: ($0["notes"] as? Int) ?? 0)
        }
        let notes = (j["notes"] as? [[String: Any]] ?? []).map { d -> LNote in
            let n = str(d["note"])
            return LNote(note: n, title: str(d["title"]).isEmpty ? n : str(d["title"]), category: str(d["category"]),
                         tags: str(d["tags"]), author: str(d["author"]), mtime: (d["mtime"] as? Double) ?? 0,
                         comments: commentFiles(ledgerPath, n).count)
        }
        return (notes, cats)
    }

    nonisolated static func commentFiles(_ ledgerPath: String, _ note: String) -> [String] {
        guard !ledgerPath.isEmpty else { return [] }
        let d = ledgerPath + "/comments/" + note.replacingOccurrences(of: "/", with: "--")
        return ((try? FileManager.default.contentsOfDirectory(atPath: d)) ?? []).filter { $0.hasSuffix(".md") }.sorted().map { d + "/" + $0 }
    }

    /// Comments of a note in the main ledger, straight from the files (display only).
    nonisolated static func mainComments(_ note: String) -> [LComment] {
        commentFiles(NOTES_DIR, note).compactMap { p in
            guard let t = try? String(contentsOfFile: p, encoding: .utf8) else { return nil }
            var fm: [String: Any] = [:]
            for k in ["author", "kind", "created", "env", "refs", "id"] { fm[k] = frontmatterValue(t, k) }
            fm["body"] = stripFrontmatter(t).trimmingCharacters(in: .whitespacesAndNewlines)
            if str(fm["id"]).isEmpty { fm["id"] = (p as NSString).lastPathComponent }
            return comment(fm)
        }
    }

    func open(_ note: String, quiet: Bool = false) {
        guard !isMain else { return }
        selected = note
        if !quiet { detailLoading = true }
        let lid = currentID
        LP.run(["note", "read", note, "--ledger", lid, "--json"], timeout: 90) { [weak self] r in
            guard let self, self.currentID == lid, self.selected == note else { return }
            self.detailLoading = false
            if let j = r.json as? [String: Any] {
                self.detail = LNoteDetail(ledger: lid, note: str(j["note"]), title: str(j["title"]), category: str(j["category"]),
                                          text: str(j["text"]), comments: (j["comments"] as? [[String: Any]] ?? []).map(Self.comment))
                if let i = self.notes.firstIndex(where: { $0.note == note }) { self.notes[i].comments = self.detail?.comments.count ?? 0 }
            } else if !quiet {
                self.detail = nil
                LPStore.shared.flash("Could not open the note: \(r.message)")
            }
        }
    }

    // MARK: actions (as the person: LP_AS_USER=1 from the signed app, so lp records @handle, not an agent)

    func addComment(ledger: String, note: String, kind: String, body: String, done: @escaping (Bool) -> Void) {
        let b = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard b.count >= 3 else { LPStore.shared.flash("Write a little more (3 characters at least)"); done(false); return }
        busy.insert("comment")
        LP.run(["comment", "add", note, "--body", b, "--kind", kind, "--ledger", ledger, "--json"], timeout: 90, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove("comment")
            if r.ok {
                self.commentsVersion += 1
                LPStore.shared.flash(kind == "comment" ? "Comment added" : "\(kind.capitalized) added")
                if !self.isMain && ledger == self.currentID { self.open(note, quiet: true) }
            } else {
                LPStore.shared.flash("Comment failed: \(r.message)")
            }
            done(r.ok)
        }
    }

    func addNote(title: String, body: String, category: String, done: @escaping (Bool) -> Void) {
        let lid = currentID
        var args = ["note", "add", title, "--body", body, "--ledger", lid, "--json"]
        if !category.trimmingCharacters(in: .whitespaces).isEmpty { args += ["--category", category] }
        busy.insert("note")
        LP.run(args, timeout: 90, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove("note")
            if r.ok, let j = r.json as? [String: Any] {
                LPStore.shared.flash("Note added to \(self.currentName)")
                self.loadNotes()
                self.open(str(j["note"]))
                done(true)
            } else {
                LPStore.shared.flash("Add failed: \(r.message)"); done(false)
            }
        }
    }

    func newLedger(slug: String, title: String, done: @escaping (Bool) -> Void) {
        var args = ["ledger", "new", slug, "--json"]
        if !title.isEmpty { args += ["--title", title] }
        busy.insert("new")
        LP.run(args, timeout: 90) { [weak self] r in
            guard let self else { return }
            self.busy.remove("new")
            if r.ok, let j = r.json as? [String: Any] {
                LPStore.shared.flash("Ledger \(str(j["id"])) created")
                self.refresh()
                self.currentID = str(j["id"])
                done(true)
            } else { LPStore.shared.flash("New ledger failed: \(r.message)"); done(false) }
        }
    }

    func linkMain() {
        LP.run(["ledger", "new", "main", "--path", NOTES_DIR, "--local", "--json"], timeout: 60) { [weak self] r in
            LPStore.shared.flash(r.ok ? "Your notes folder is now your main ledger" : "Could not link: \(r.message)")
            self?.refresh()
        }
    }

    func share(_ lid: String, to h: String, role: String, done: @escaping (Bool, String) -> Void) {
        let who = h.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        guard !who.isEmpty else { done(false, "Type a @handle"); return }
        busy.insert("share")
        LP.run(["ledger", "share", lid, "--to", "@" + who, "--role", role, "--json"], timeout: 120) { [weak self] r in
            self?.busy.remove("share")
            done(r.ok, r.ok ? "Invited @\(who) (\(role)). Nothing is shared until they accept." : r.message)
        }
    }

    func unshare(_ lid: String, from h: String, done: @escaping (Bool, String) -> Void) {
        let who = h.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        guard !who.isEmpty else { done(false, "Type a @handle"); return }
        busy.insert("share")
        LP.run(["ledger", "unshare", lid, "--from", "@" + who, "--json"], timeout: 60) { [weak self] r in
            self?.busy.remove("share")
            done(r.ok, r.ok ? "Removed @\(who) from \(lid)" : r.message)
        }
    }

    func answer(_ i: LPInvite, accept: Bool) {
        let verb = accept ? "accept" : "reject"
        let args = i.kind == "ledger" ? ["ledger", verb, i.id, "--json"] : ["invite", verb, i.id]
        busy.insert(i.id)
        LP.run(args, timeout: 120) { [weak self] r in
            guard let self else { return }
            self.busy.remove(i.id)
            LPStore.shared.flash(r.ok ? (accept ? "Joined \(i.target)" : "Rejected \(i.target)") : "\(verb.capitalized) failed: \(r.message)")
            self.refresh()
            LPStore.shared.refresh()
        }
    }

    func markAllRead() {
        busy.insert("read")
        LP.run(["inbox", "--read", "--json"], timeout: 30) { [weak self] r in
            self?.busy.remove("read")
            if !r.ok { LPStore.shared.flash("Mark read failed: \(r.message)") }
            self?.refreshInbox()
        }
    }

    /// Open the note an inbox line is about.
    func reveal(_ item: LInboxItem) {
        let g = GlassWindowController.shared
        LPStore.shared.section = .notes
        if item.ledger.isEmpty { return }
        if item.ledger == mainID {
            currentID = ""
            if !item.ref.isEmpty { g.store.openNamed(item.ref) }
        } else {
            switchTo(item.ledger)
            if !item.ref.isEmpty { open(item.ref) }
        }
    }

    // MARK: preferences (`logicpacks me`, when this lp has it)

    func refreshPrefs() {
        LP.run(["me", "--json"], timeout: 30) { [weak self] r in
            guard let self else { return }
            guard let j = r.json as? [String: Any], let secs = j["sections"] as? [String: Any] else {
                self.prefsAvailable = false
                if LPStore.shared.section == .preferences && r.err.contains("invalid choice") { LPStore.shared.section = .notes }
                return
            }
            self.prefsAvailable = true
            self.prefsError = nil
            self.prefsFile = str(j["file"])
            var out: [LPref] = []
            let known = PREF_SECTIONS.map { $0.0 }
            for k in known + secs.keys.filter({ !known.contains($0) }).sorted() {
                for e in secs[k] as? [[String: Any]] ?? [] {
                    let why = (e["why"] as? [Any])?.map { str($0) } ?? (str(e["why"]).isEmpty ? [] : [str(e["why"])])
                    out.append(LPref(id: str(e["id"]), text: str(e["text"]), by: str(e["by"]), date: str(e["date"]),
                                     status: str(e["status"]).isEmpty ? "confirmed" : str(e["status"]), section: k, why: why))
                }
            }
            self.prefs = out
        }
    }

    func pref(_ act: String, _ p: LPref, text: String? = nil) {
        var args = ["me", act, p.id]
        if let text { args.append(text) }
        busy.insert(p.id)
        LP.run(args, timeout: 60, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove(p.id)
            LPStore.shared.flash(r.ok ? (r.message.isEmpty ? "Done" : r.message) : "Failed: \(r.message)")
            self.refreshPrefs()
        }
    }

    // MARK: JSON → models

    nonisolated static func ledger(_ d: [String: Any]) -> LPLedger {
        LPLedger(id: str(d["id"]), title: str(d["title"]), role: str(d["role"]), group: str(d["group"]),
                 local: (d["local"] as? Bool) ?? false, path: str(d["path"]), remoteNotes: (d["remote_notes"] as? Int) ?? 0,
                 removed: (d["removed"] as? Bool) ?? false)
    }
    nonisolated static func comment(_ d: [String: Any]) -> LComment {
        var env: [String: String] = [:]
        if let e = d["env"] as? [String: Any] { for (k, v) in e { env[k] = str(v) } }
        else if let s = d["env"] as? String, let data = s.data(using: .utf8),
                let e = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { for (k, v) in e { env[k] = str(v) } }
        var refs: [String] = strs(d["refs"])
        if refs.isEmpty, let s = d["refs"] as? String, let data = s.data(using: .utf8),
           let a = try? JSONSerialization.jsonObject(with: data) as? [Any] { refs = a.map { str($0) } }
        return LComment(id: str(d["id"]).isEmpty ? str(d["file"]) : str(d["id"]), author: str(d["author"]),
                        kind: str(d["kind"]).isEmpty ? "comment" : str(d["kind"]), created: str(d["created"]),
                        body: str(d["body"]), env: env, refs: refs)
    }
    nonisolated static func inboxItem(_ d: [String: Any]) -> LInboxItem {
        LInboxItem(id: (d["id"] as? Int) ?? 0, kind: str(d["kind"]), ledger: str(d["ledger"]), ref: str(d["ref"]),
                   actor: str(d["actor"]), text: str(d["text"]),
                   created: (d["created"] as? Double) ?? Double((d["created"] as? Int) ?? 0),
                   read: ((d["read"] as? Int) ?? 0) != 0 || ((d["read"] as? Bool) ?? false))
    }

    /// The popover's ledger switcher: main first, then own, shared, core.
    var popoverList: [[String: Any]] {
        var out: [[String: Any]] = [["id": mainID, "name": "My notes", "owner": "", "current": true]]
        for l in mine { out.append(["id": l.id, "name": name(l), "owner": "", "current": false, "count": l.remoteNotes]) }
        for l in shared { out.append(["id": l.id, "name": name(l), "owner": "@" + l.owner, "current": false, "shared": true, "count": l.remoteNotes]) }
        for l in core { out.append(["id": l.id, "name": "Core", "owner": "", "current": false, "core": true, "count": l.remoteNotes]) }
        return out
    }
}

// MARK: - Look

func kindColor(_ k: String) -> Color {
    switch k {
    case "issue": return .orange
    case "fix": return .green
    case "run": return .cyan
    case "note": return Color(white: 0.85)
    case "invite": return .yellow
    default: return Color(hue: 0.6, saturation: 0.35, brightness: 0.95)
    }
}
func kindIcon(_ k: String) -> String {
    switch k {
    case "issue": return "exclamationmark.triangle.fill"
    case "fix": return "checkmark.seal.fill"
    case "run": return "play.circle.fill"
    case "note": return "doc.text.fill"
    case "invite": return "envelope.fill"
    default: return "bubble.left.fill"
    }
}

struct IconCircle: View {
    let icon: String; let help: String
    var active = false
    var disabled = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? .black : .white.opacity(disabled ? 0.35 : 1))
                .frame(width: 30, height: 30)
                .lg(Circle(), tint: active ? .white.opacity(0.9) : .white.opacity(0.14), interactive: true)
        }.buttonStyle(.plain).help(help).disabled(disabled)
    }
}

// MARK: - Switcher (top of the Notes column, for every ledger)

struct LedgerSwitcher: View {
    @ObservedObject var ls = LedgerStore.shared
    @State private var open = false
    @State private var showNew = false

    var body: some View {
        Button { open.toggle(); if open { ls.refresh() } } label: {
            HStack(spacing: 8) {
                avatar(ls.currentName, core: !ls.isMain && (ls.current?.isCore ?? false))
                Text(ls.currentName).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .lineLimit(1).truncationMode(.tail)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).help("Switch ledger")
        .popover(isPresented: $open, arrowEdge: .bottom) { menu.frame(width: 280) }
        .sheet(isPresented: $showNew) { NewLedgerSheet() }
    }

    func avatar(_ name: String, core: Bool) -> some View {
        Text(core ? "◆" : String(name.prefix(1)).uppercased())
            .font(.system(size: 11, weight: .bold)).foregroundStyle(.black)
            .frame(width: 22, height: 22)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(core ? Color.cyan : catColor(name)))
    }

    var menu: some View {
        VStack(alignment: .leading, spacing: 2) {
            item(id: ls.mainID, name: "My notes", sub: "this Mac only", current: ls.isMain, count: nil)
            ForEach(ls.mine) { l in item(id: l.id, name: ls.name(l), sub: l.local ? "local" : "yours", current: l.id == ls.currentID, count: l.remoteNotes) }
            header("SHARED WITH YOU")
            if ls.shared.isEmpty {
                Text("Nothing yet. Invites show up in Inbox.").font(.system(size: 11.5)).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.vertical, 4)
            }
            ForEach(ls.shared) { l in
                item(id: l.id, name: ls.name(l), sub: l.removed ? "removed: local copy" : "@\(l.owner) · \(l.role)", current: l.id == ls.currentID, count: l.remoteNotes)
            }
            if !ls.core.isEmpty {
                header("COMMONS")
                ForEach(ls.core) { l in item(id: l.id, name: "Core", sub: "public · \(l.role.isEmpty ? "read" : l.role)", current: l.id == ls.currentID, count: l.remoteNotes) }
            }
            Divider().padding(.vertical, 4)
            Button { open = false; showNew = true } label: {
                Label("New shared ledger…", systemImage: "plus").font(.system(size: 12.5, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).frame(height: 28).contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(ls.handle == nil)
            if let e = ls.ledgersError { Text(e).font(.system(size: 10.5)).foregroundStyle(.orange).padding(.horizontal, 10).fixedSize(horizontal: false, vertical: true) }
        }.padding(8)
    }

    func header(_ t: String) -> some View {
        Text(t).font(.system(size: 9.5, weight: .bold)).foregroundStyle(.secondary).padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 2)
    }

    func item(id: String, name: String, sub: String, current: Bool, count: Int?) -> some View {
        Button { open = false; ls.switchTo(id) } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).opacity(current ? 1 : 0).frame(width: 12)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                    Text(sub).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if let count, count > 0 { Text("\(count)").font(.system(size: 10.5, weight: .medium)).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 10).frame(height: 38).contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 8).fill(current ? Color.white.opacity(0.08) : .clear))
        }.buttonStyle(.plain)
    }
}

// MARK: - Notes section for a shared / core ledger

struct LedgerNotesSection: View {
    @ObservedObject var ls = LedgerStore.shared
    var body: some View {
        HStack(spacing: 14) {
            LedgerNoteList().frame(width: 300)
            LedgerNoteView()
        }
        .onAppear { if ls.notes.isEmpty { ls.loadNotes() } }
    }
}

struct LedgerNoteList: View {
    @ObservedObject var ls = LedgerStore.shared
    @State private var showShare = false
    @State private var showNew = false

    var list: [LNote] {
        let f = ls.filter.trimmingCharacters(in: .whitespaces).lowercased()
        return ls.notes.filter { n in
            (ls.category == nil || n.category.lowercased().replacingOccurrences(of: " ", with: "-") == ls.category)
            && (f.isEmpty || n.title.lowercased().contains(f) || n.note.contains(f) || n.tags.lowercased().contains(f) || n.category.lowercased().contains(f))
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                LedgerSwitcher().layoutPriority(1)
                Spacer(minLength: 4)
                if ls.current?.role == "owner" {
                    IconCircle(icon: "person.badge.plus", help: "Share with @handle") { showShare = true }
                }
                IconCircle(icon: "square.and.pencil", help: (ls.current?.canWrite ?? false) ? "New note" : "You can't add notes here (\(ls.current?.role ?? "read"))",
                           disabled: !(ls.current?.canWrite ?? false)) { showNew = true }
            }
            .padding(.leading, 2).padding(.top, 26)

            HStack(spacing: 6) {
                if let l = ls.current {
                    Chip(text: l.isCore ? "public commons" : (l.owner == ls.handle ? "yours" : "@\(l.owner)"), color: l.isCore ? .cyan : .white.opacity(0.7))
                    Chip(text: l.role.isEmpty ? "local" : l.role, color: l.canWrite ? .green : (l.canComment ? .yellow : .white.opacity(0.6)))
                    if l.removed { Chip(text: "removed", color: .red) }
                }
                Spacer()
                Text("\(ls.notes.count) notes").font(.system(size: 11)).foregroundStyle(.white.opacity(0.45))
                Button { ls.loadNotes() } label: {
                    if ls.notesLoading { ProgressView().controlSize(.small).scaleEffect(0.55).frame(width: 14, height: 14) }
                    else { Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.6)) }
                }.buttonStyle(.plain).help("Sync with the registry")
            }

            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                TextField("", text: $ls.filter, prompt: Text("Search \(ls.currentName)…").foregroundStyle(.white.opacity(0.45)))
                    .textFieldStyle(.plain).font(.system(size: 13)).foregroundStyle(.white)
            }
            .padding(.horizontal, 12).frame(height: 34)
            .lg(Capsule(), tint: .black.opacity(0.12))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    catChip(nil, "All", ls.notes.count, .white)
                    ForEach(ls.categories) { c in catChip(c.key, c.name, c.count, catColor(c.name)) }
                }
            }.frame(height: 30)

            if let e = ls.notesError {
                Text(e).font(.system(size: 11)).foregroundStyle(.orange).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(list) { n in row(n) }
                    if list.isEmpty && !ls.notesLoading {
                        Text(ls.notes.isEmpty ? "No notes yet." : "No notes match.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.45)).padding(.top, 24)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.2))
        .sheet(isPresented: $showShare) { if let l = ls.current { ShareLedgerSheet(ledger: l) } }
        .onChange(of: ls.requestShare) { _, v in if v { showShare = true; ls.requestShare = false } }
        .onAppear { if ls.requestShare { showShare = true; ls.requestShare = false } }
        .sheet(isPresented: $showNew) { NewLedgerNoteSheet() }
    }

    func catChip(_ key: String?, _ name: String, _ count: Int, _ color: Color) -> some View {
        let on = ls.category == key
        return Button { ls.category = key } label: {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(name).font(.system(size: 11.5, weight: .semibold))
                Text("\(count)").font(.system(size: 10.5)).foregroundStyle(on ? .black.opacity(0.5) : .white.opacity(0.45))
            }
            .foregroundStyle(on ? .black : .white)
            .padding(.horizontal, 10).frame(height: 28)
            .background(Capsule().fill(on ? Color.white.opacity(0.9) : Color.white.opacity(0.07)))
        }.buttonStyle(.plain)
    }

    func row(_ n: LNote) -> some View {
        let sel = ls.selected == n.note
        return Button { ls.open(n.note) } label: {
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(catColor(n.category.isEmpty ? "General" : n.category)).frame(width: 3, height: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text(n.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    HStack(spacing: 6) {
                        if isAgentAuthor(n.author) { Image(systemName: "sparkles").font(.system(size: 9)) }
                        Text(authorLabel(n.author)).lineLimit(1)
                        Text("·")
                        Text(agoText(n.mtime))
                    }.font(.system(size: 10.5)).foregroundStyle(sel ? .black.opacity(0.55) : .white.opacity(0.5))
                }
                Spacer(minLength: 4)
                if n.comments > 0 {
                    HStack(spacing: 3) { Image(systemName: "bubble.left"); Text("\(n.comments)") }
                        .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(sel ? .black.opacity(0.6) : .white.opacity(0.6))
                }
            }
            .foregroundStyle(sel ? .black : .white)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(sel ? Color.white.opacity(0.9) : Color.white.opacity(0.04)))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct LedgerNoteView: View {
    @ObservedObject var ls = LedgerStore.shared
    var body: some View {
        VStack(spacing: 0) {
            if let d = ls.detail, d.note == ls.selected {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        if !d.category.isEmpty { Chip(text: d.category, color: catColor(d.category)) }
                        Text("by " + authorLabel(d.author)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
                        if !d.links.isEmpty { Chip(text: d.links, color: .cyan) }
                        Spacer()
                        Text(ls.currentName + ":" + d.note).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.white.opacity(0.4)).textSelection(.enabled)
                    }
                }
                .frame(height: 30)
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 12)
                Divider().overlay(.white.opacity(0.12))
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        MarkdownView(text: d.body, onOpenNote: { ls.open($0) })
                        ThreadView(comments: d.comments)
                    }.padding(22)
                }
                if ls.current?.canComment ?? false {
                    Composer(ledger: ls.currentID, note: d.note)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.black.opacity(0.18)))
                        .padding(12)
                } else {
                    Text("Read only: you can read this ledger but not comment.").font(.system(size: 11)).foregroundStyle(.white.opacity(0.45)).padding(12)
                }
            } else if ls.detailLoading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                EmptyState(icon: "text.book.closed", title: "Pick a note",
                           detail: "\(ls.currentName) is shared by people and their agents. Notes, comments, issues and fixes all live here.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.18))
    }
}

// MARK: - Thread + composer (shared ledgers and the main ledger)

struct ThreadView: View {
    let comments: [LComment]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("THREAD").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
                if !comments.isEmpty { Text("\(comments.count)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)) }
                let open = comments.filter { $0.kind == "issue" }.count, fixed = comments.filter { $0.kind == "fix" }.count
                if open > 0 { Chip(text: "\(open) issue\(open == 1 ? "" : "s")", color: .orange) }
                if fixed > 0 { Chip(text: "\(fixed) fix\(fixed == 1 ? "" : "es")", color: .green) }
            }
            if comments.isEmpty {
                Text("No comments yet. People and agents can comment, report an issue (with their setup attached) or post a fix.")
                    .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.45))
            }
            ForEach(comments) { c in CommentRow(c: c) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
    }
}

struct CommentRow: View {
    let c: LComment
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isAgentAuthor(c.author) ? "sparkles" : "person.crop.circle.fill")
                .font(.system(size: 14)).foregroundStyle(isAgentAuthor(c.author) ? .purple : .white.opacity(0.7))
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(authorLabel(c.author)).font(.system(size: 12, weight: .semibold))
                    if c.kind != "comment" {
                        HStack(spacing: 3) { Image(systemName: kindIcon(c.kind)); Text(c.kind) }
                            .font(.system(size: 10, weight: .bold)).foregroundStyle(kindColor(c.kind))
                            .padding(.horizontal, 7).frame(height: 18).background(Capsule().fill(kindColor(c.kind).opacity(0.15)))
                    }
                    Text(agoText(isoSeconds(c.created))).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.4))
                }
                Text(c.body).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.9)).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if !c.env.isEmpty || !c.refs.isEmpty {
                    HStack(spacing: 6) {
                        if !c.env.isEmpty {
                            let e = ["os", "arch", "lp"].compactMap { k in c.env[k].map { k == "lp" ? "lp " + $0 : $0 } } + (c.env["python"].map { ["py " + $0] } ?? [])
                            HStack(spacing: 4) { Image(systemName: "desktopcomputer"); Text(e.joined(separator: " · ")) }
                                .font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
                                .padding(.horizontal, 7).frame(height: 18).background(Capsule().fill(.white.opacity(0.07)))
                                .help("Setup of the machine that posted this")
                        }
                        ForEach(c.refs, id: \.self) { r in
                            HStack(spacing: 3) { Image(systemName: r.hasPrefix("run:") ? "play.circle" : "shippingbox"); Text(r) }
                                .font(.system(size: 10, design: .monospaced)).foregroundStyle(.cyan)
                                .padding(.horizontal, 7).frame(height: 18).background(Capsule().fill(.cyan.opacity(0.1)))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(c.kind == "issue" ? Color.orange.opacity(0.07) : (c.kind == "fix" ? Color.green.opacity(0.07) : Color.white.opacity(0.05))))
    }
}

struct Composer: View {
    @ObservedObject var ls = LedgerStore.shared
    let ledger: String
    let note: String
    var onPosted: () -> Void = {}
    @State private var text = ""
    @State private var kind = "comment"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(["comment", "issue", "fix"], id: \.self) { k in
                    Button { kind = k } label: {
                        HStack(spacing: 4) { Image(systemName: kindIcon(k)); Text(k.capitalized) }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(kind == k ? .black : kindColor(k))
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Capsule().fill(kind == k ? kindColor(k) : kindColor(k).opacity(0.12)))
                    }.buttonStyle(.plain)
                }
                Spacer()
                if kind != "comment" {
                    Text("adds this Mac's setup (os, arch, lp)").font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45))
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(kind == "issue" ? "What breaks, and the error…" : (kind == "fix" ? "What you fixed, and where…" : "Write a comment…"))
                            .font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.35)).padding(.horizontal, 5).padding(.vertical, 8)
                    }
                    TextEditor(text: $text).font(.system(size: 12.5)).scrollContentBackground(.hidden)
                        .frame(height: 54)
                }
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.07)))
                GlassButton(title: "Post", icon: "paperplane.fill", tint: kindColor(kind).opacity(0.35), busy: ls.busy.contains("comment")) {
                    ls.addComment(ledger: ledger, note: note, kind: kind, body: text) { ok in
                        if ok { text = ""; kind = "comment"; onPosted() }
                    }
                }.keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(14)
    }
}

/// Bottom of a note in the main ledger (the Cherry notes): its comment thread, read from disk.
struct MainNoteThread: View {
    @ObservedObject var ls = LedgerStore.shared
    let note: String
    @State private var comments: [LComment] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if ls.mainLinked {
                ThreadView(comments: comments)
                Composer(ledger: "main", note: note)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.04)))
            } else if ls.handle != nil && ls.ledgersError == nil && !ls.ledgers.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "bubble.left.and.bubble.right").foregroundStyle(.white.opacity(0.5))
                    Text("Comments need this notes folder as your main ledger (it stays on this Mac).")
                        .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    GlassButton(title: "Use as main ledger", icon: "link") { ls.linkMain() }
                }
                .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.05)))
            }
        }
        .onAppear(perform: load)
        .onChange(of: note) { _, _ in load() }
        .onChange(of: ls.commentsVersion) { _, _ in load() }
    }

    func load() {
        let n = note
        DispatchQueue.global(qos: .userInitiated).async {
            let cs = LedgerStore.mainComments(n)
            DispatchQueue.main.async { if n == note { comments = cs } }
        }
    }
}

// MARK: - Sheets

struct ShareLedgerSheet: View {
    @ObservedObject var ls = LedgerStore.shared
    @Environment(\.dismiss) var dismiss
    let ledger: LPLedger
    @State private var who = ""
    @State private var role = "write"
    @State private var removeWho = ""
    @State private var result: (Bool, String)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Share \(ls.name(ledger))").font(.system(size: 17, weight: .bold))
            Text("They and their agents get the access you pick once they accept. Sharing is refused while the ledger holds secret-looking values; move those to the vault first.")
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                TextField("@handle", text: $who).textFieldStyle(.roundedBorder).frame(width: 200)
                Picker("", selection: $role) {
                    Text("Read").tag("read"); Text("Comment").tag("comment"); Text("Write").tag("write")
                }.pickerStyle(.segmented).frame(width: 230)
            }
            Text(role == "read" ? "Can read notes and threads." : (role == "comment" ? "Can read, comment, report issues and post fixes." : "Can also add and edit notes."))
                .font(.system(size: 11)).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Send invite") { ls.share(ledger.id, to: who, role: role) { ok, msg in result = (ok, msg); if ok { who = "" } } }
                    .keyboardShortcut(.defaultAction).disabled(who.trimmingCharacters(in: .whitespaces).isEmpty || ls.busy.contains("share"))
            }
            Divider()
            Text("Remove someone").font(.system(size: 12.5, weight: .semibold))
            HStack {
                TextField("@handle", text: $removeWho).textFieldStyle(.roundedBorder).frame(width: 200)
                Button("Remove access") { ls.unshare(ledger.id, from: removeWho) { ok, msg in result = (ok, msg); if ok { removeWho = "" } } }
                    .disabled(removeWho.trimmingCharacters(in: .whitespaces).isEmpty || ls.busy.contains("share"))
                Spacer()
            }
            if let r = result {
                Text(r.1).font(.system(size: 11.5)).foregroundStyle(r.0 ? .green : .orange).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
            HStack { Spacer(); Button("Done") { dismiss() } }
        }.padding(22).frame(width: 520)
    }
}

struct NewLedgerSheet: View {
    @ObservedObject var ls = LedgerStore.shared
    @Environment(\.dismiss) var dismiss
    @State private var slug = ""
    @State private var title = ""
    var valid: Bool { slug.range(of: "^[a-z0-9][a-z0-9-]{0,39}$", options: .regularExpression) != nil && slug != "main" }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New shared ledger").font(.system(size: 17, weight: .bold))
            Text("A notebook you can share with people and their agents. Private until you invite someone. Your main notes stay on this Mac.")
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            LabeledContent("Name") { TextField("team-notes", text: $slug).textFieldStyle(.roundedBorder) }
            LabeledContent("Title") { TextField("Team notes", text: $title).textFieldStyle(.roundedBorder) }
            if !slug.isEmpty && !valid { Text("a-z, 0-9 and -, up to 40 characters").font(.system(size: 11)).foregroundStyle(.orange) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Create") { ls.newLedger(slug: slug, title: title) { ok in if ok { dismiss() } } }
                    .keyboardShortcut(.defaultAction).disabled(!valid || ls.busy.contains("new"))
            }
        }.padding(22).frame(width: 460)
    }
}

struct NewLedgerNoteSheet: View {
    @ObservedObject var ls = LedgerStore.shared
    @Environment(\.dismiss) var dismiss
    @State private var title = ""
    @State private var category = ""
    @State private var text = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New note in \(ls.currentName)").font(.system(size: 17, weight: .bold))
            TextField("Title", text: $title).textFieldStyle(.roundedBorder)
            HStack {
                TextField("Category (empty = Inbox)", text: $category).textFieldStyle(.roundedBorder)
                Menu("Pick") { ForEach(ls.categories) { c in Button(c.name) { category = c.name } } }.frame(width: 70)
            }
            TextEditor(text: $text).font(.system(size: 12.5, design: .monospaced)).frame(height: 200)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.15)))
            Text("Markdown. No secrets: key values are refused; write {{key:NAME}} instead.").font(.system(size: 11)).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Add note") { ls.addNote(title: title, body: text, category: category) { ok in if ok { dismiss() } } }
                    .keyboardShortcut(.defaultAction).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || ls.busy.contains("note"))
            }
        }.padding(22).frame(width: 560)
    }
}

// MARK: - Inbox

struct InboxView: View {
    @ObservedObject var ls = LedgerStore.shared
    @EnvironmentObject var lp: LPStore

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Inbox").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(ls.unread == 0 ? "all caught up" : "\(ls.unread) new").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    Toggle("Show read", isOn: $ls.showRead).toggleStyle(.switch).controlSize(.small).font(.system(size: 11.5))
                    GlassButton(title: "Mark all read", icon: "checkmark.circle", busy: ls.busy.contains("read")) { ls.markAllRead() }
                        .disabled(ls.unread == 0)
                }
                Text("New notes, comments, issues and fixes in your ledgers, from people and their agents. Invites wait here until you answer.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.55))
                if lp.handle == nil {
                    Text("Sign in (Invites) to get an inbox.").font(.system(size: 12)).foregroundStyle(.orange)
                } else if let e = ls.inboxError {
                    Text("Could not load the inbox: \(e)").font(.system(size: 12)).foregroundStyle(.orange).textSelection(.enabled)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if !ls.inboxInvites.isEmpty {
                            Text("INVITES").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
                            ForEach(ls.inboxInvites) { i in inviteRow(i) }
                            Text("ACTIVITY").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.top, 10)
                        }
                        if ls.inbox.isEmpty && ls.inboxError == nil && lp.handle != nil {
                            EmptyState(icon: "tray", title: ls.showRead ? "Nothing yet" : "Nothing new",
                                       detail: "When someone or their agent adds a note, comments, reports an issue or posts a fix in a ledger you're in, it shows up here.")
                                .frame(height: 260)
                        }
                        ForEach(ls.inbox) { n in row(n) }
                    }
                }
            }.padding(22)
        }
        .onAppear { ls.refreshInbox() }
    }

    func inviteRow(_ i: LPInvite) -> some View {
        HStack(spacing: 12) {
            Image(systemName: i.kind == "ledger" ? "text.book.closed.fill" : (i.kind == "key" ? "key.fill" : "square.stack.3d.up.fill"))
                .font(.system(size: 15)).foregroundStyle(.yellow).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text("@\(i.who) invites you to \(i.kind) \(i.target)").font(.system(size: 13, weight: .semibold))
                Text(i.role.isEmpty ? agoText(i.created) : "\(i.role) access · \(agoText(i.created))").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            GlassButton(title: "Reject", tint: .red.opacity(0.25), busy: false) { ls.answer(i, accept: false) }
            GlassButton(title: "Accept", icon: "checkmark", tint: .green.opacity(0.4), busy: ls.busy.contains(i.id)) { ls.answer(i, accept: true) }
        }
        .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.yellow.opacity(0.06)))
    }

    func row(_ n: LInboxItem) -> some View {
        Button { ls.reveal(n) } label: {
            HStack(spacing: 12) {
                Circle().fill(n.read ? Color.clear : Color.orange).frame(width: 7, height: 7)
                Image(systemName: kindIcon(n.kind)).font(.system(size: 13)).foregroundStyle(kindColor(n.kind)).frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("@" + n.actor).font(.system(size: 12.5, weight: .semibold))
                        Text(n.kind).font(.system(size: 10, weight: .bold)).foregroundStyle(kindColor(n.kind))
                            .padding(.horizontal, 6).frame(height: 16).background(Capsule().fill(kindColor(n.kind).opacity(0.14)))
                    }
                    Text(n.text).font(.system(size: 12)).foregroundStyle(.white.opacity(n.read ? 0.55 : 0.85)).lineLimit(2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(agoText(n.created)).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45))
                    if !n.ledger.isEmpty {
                        Text(n.ledger == ls.mainID ? "My notes" : n.ledger).font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.4)).lineLimit(1)
                    }
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(n.read ? 0.03 : 0.07)))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).help(n.ref.isEmpty ? "" : "Open \(n.ref)")
    }
}

// MARK: - Preferences (`logicpacks me`)

struct PreferencesView: View {
    @ObservedObject var ls = LedgerStore.shared
    @State private var editing: LPref? = nil
    @State private var editText = ""
    @State private var deleting: LPref? = nil

    var proposed: [LPref] { ls.prefs.filter { $0.status != "confirmed" } }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Preferences").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("\(ls.prefs.count) entries · \(proposed.count) to review").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    if !ls.prefsFile.isEmpty {
                        GlassButton(title: "Open file", icon: "doc.text") { NSWorkspace.shared.open(URL(fileURLWithPath: ls.prefsFile)) }
                    }
                }
                Text("How you work, for every agent: they read this first (logicpacks me). Agents add what they learn as proposed; you confirm, edit or delete it.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !proposed.isEmpty {
                            group("PROPOSED BY YOUR AGENTS", proposed, highlight: true)
                        }
                        ForEach(PREF_SECTIONS, id: \.0) { k, t in
                            let es = ls.prefs.filter { $0.section == k && $0.status == "confirmed" }
                            if !es.isEmpty { group(t.uppercased(), es, highlight: false) }
                        }
                        if ls.prefs.isEmpty {
                            EmptyState(icon: "person.text.rectangle", title: "No preferences yet",
                                       detail: "Tell your agent how you work; it saves it with logicpacks me learn, and it shows up here to confirm.").frame(height: 260)
                        }
                    }
                }
            }.padding(22)
        }
        .onAppear { ls.refreshPrefs() }
        .sheet(item: $editing) { p in
            VStack(alignment: .leading, spacing: 12) {
                Text("Edit preference").font(.system(size: 17, weight: .bold))
                TextEditor(text: $editText).font(.system(size: 13)).frame(height: 110)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.15)))
                Text("Saving also confirms it.").font(.system(size: 11)).foregroundStyle(.secondary)
                HStack { Spacer(); Button("Cancel") { editing = nil }
                    Button("Save") { ls.pref("edit", p, text: editText.trimmingCharacters(in: .whitespacesAndNewlines)); editing = nil }
                        .keyboardShortcut(.defaultAction).disabled(editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }.padding(22).frame(width: 480)
        }
        .confirmationDialog("Delete this preference?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Delete", role: .destructive) { if let p = deleting { ls.pref("rm", p) }; deleting = nil }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { Text(deleting?.text ?? "") }
    }

    func group(_ title: String, _ es: [LPref], highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 10, weight: .bold)).foregroundStyle(highlight ? .purple : .white.opacity(0.4))
            ForEach(es) { p in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: p.status == "confirmed" ? "checkmark.circle.fill" : "sparkles")
                        .foregroundStyle(p.status == "confirmed" ? .green : .purple).frame(width: 18)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.text).font(.system(size: 12.5)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Text(authorLabel(p.by))
                            if !p.date.isEmpty { Text("· " + p.date) }
                            if highlight { Text("· " + (PREF_SECTIONS.first { $0.0 == p.section }?.1 ?? p.section)) }
                        }.font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45))
                        if !p.why.isEmpty {
                            Text("Why: " + p.why.joined(separator: "; ")).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.5)).lineLimit(2)
                        }
                    }
                    Spacer()
                    if p.status != "confirmed" {
                        GlassButton(title: "Confirm", icon: "checkmark", tint: .green.opacity(0.35), busy: ls.busy.contains(p.id)) { ls.pref("confirm", p) }
                    }
                    Button("Edit") { editText = p.text; editing = p }.buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8)).padding(.horizontal, 6).frame(height: 30)
                    Button("Delete") { deleting = p }.buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.red.opacity(0.85)).padding(.horizontal, 6).frame(height: 30)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(highlight ? Color.purple.opacity(0.08) : Color.white.opacity(0.05)))
            }
        }
    }
}
