import SwiftUI
import AppKit

// Skills (lp 1.0.11+): personal skills written from the main ledger (`<notes>/skills/<name>/SKILL.md`), proposed by
// agents or drafted from a note, confirmed by the person, then installed into every agent (`logicpacks skill sync`).
// Everything goes through `logicpacks skill ... --json`; confirm / rm / edit run as the person (LP_AS_USER=1).

struct LSkill: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let description: String
    let status: String        // confirmed | proposed
    let source: String
    let by: String
    let updated: String
    let scripts: [String]
    let installed: [String]
    var proposed: Bool { status != "confirmed" }
}

struct LSkillSync: Identifiable, Hashable {
    var id: String { agent + "/" + skill }
    let agent: String
    let skill: String
    let path: String
    let result: String
}

let BUILTIN_SKILL = "logicpacks"

@MainActor
final class SkillStore: ObservableObject {
    static let shared = SkillStore()

    @Published var available = false
    @Published var skills: [LSkill] = []
    @Published var suggestions: [String] = []
    @Published var base = ""
    @Published var builtinEnabled = true
    @Published var error: String? = nil
    @Published var selected: String? = nil
    @Published var md = ""
    @Published var original = ""
    @Published var path = ""
    @Published var loading = false
    @Published var busy: Set<String> = []
    @Published var syncResults: [LSkillSync]? = nil

    var dirty: Bool { md != original }
    var proposedCount: Int { skills.filter { $0.proposed }.count }
    var badge: Int { proposedCount + suggestions.count }
    func skill(_ n: String?) -> LSkill? { skills.first { $0.name == n } }

    func refresh() {
        guard LPLocator.locate() != nil else { return }
        LP.run(["skill", "ls", "--json"], timeout: 30) { [weak self] r in
            guard let self else { return }
            guard let j = r.json as? [String: Any], j["skills"] != nil else {
                self.available = false
                if r.err.contains("invalid choice") && LPStore.shared.section == .skills { LPStore.shared.section = .notes }
                else if !r.ok { self.error = r.message }
                return
            }
            self.available = true
            self.error = nil
            self.base = str(j["base"])
            self.suggestions = strs(j["suggestions"])
            self.skills = (j["skills"] as? [[String: Any]] ?? []).map(Self.skill).sorted {
                $0.proposed != $1.proposed ? $0.proposed : $0.name < $1.name
            }
            if let s = self.selected, s != BUILTIN_SKILL, self.skill(s) == nil { self.selected = nil; self.md = ""; self.original = "" }
        }
        LP.run(["skill", "show", BUILTIN_SKILL, "--json"], timeout: 30) { [weak self] r in
            if let j = r.json as? [String: Any] { self?.builtinEnabled = (j["enabled"] as? Bool) ?? true }
        }
    }

    func open(_ name: String) {
        selected = name
        loading = true
        LP.run(["skill", "show", name, "--json"], timeout: 30) { [weak self] r in
            guard let self, self.selected == name else { return }
            self.loading = false
            if let j = r.json as? [String: Any] {
                self.md = str(j["skill_md"]); self.original = self.md; self.path = str(j["path"])
            } else {
                self.md = ""; self.original = ""; self.path = ""
                LPStore.shared.flash("Could not open \(name): \(r.message)")
            }
        }
    }

    private func act(_ label: String, _ args: [String], ok: String, timeout: Double = 90, then: ((LPRun) -> Void)? = nil) {
        busy.insert(label)
        LP.run(args, timeout: timeout, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove(label)
            LPStore.shared.flash(r.ok ? ok : "\(label.capitalized) failed: \(r.message)")
            then?(r)
            self.refresh()
        }
    }

    func save() {
        guard let n = selected, n != BUILTIN_SKILL else { return }
        let text = md
        act("save", ["skill", "edit", n, "--body", text], ok: "Saved \(n)") { [weak self] r in
            if r.ok { self?.original = text }
        }
    }
    func confirm(_ n: String) {
        let save = dirty && selected == n
        if save {   // confirming what is on screen: save the edits first
            let text = md
            act("save", ["skill", "edit", n, "--body", text], ok: "Saved \(n)") { [weak self] r in
                if r.ok { self?.original = text; self?.act("confirm", ["skill", "confirm", n], ok: "Confirmed \(n). Sync it to your agents when ready.") }
            }
        } else {
            act("confirm", ["skill", "confirm", n], ok: "Confirmed \(n). Sync it to your agents when ready.")
        }
    }
    func delete(_ n: String) {
        act("delete", ["skill", "rm", n], ok: "Deleted \(n) (and from your agents)") { [weak self] r in
            if r.ok, self?.selected == n { self?.selected = nil; self?.md = ""; self?.original = "" }
        }
    }
    func setBuiltin(_ on: Bool) {
        act("builtin", on ? ["skill", "sync", "--builtin", "--json"] : ["skill", "rm", BUILTIN_SKILL],
            ok: on ? "The logicpacks skill is back in your agents" : "The logicpacks skill is off in your agents")
    }
    func sync() {
        busy.insert("sync")
        LP.run(["skill", "sync", "--json"], timeout: 120, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove("sync")
            if let a = r.json as? [[String: Any]] {
                self.syncResults = a.map { LSkillSync(agent: str($0["agent"]), skill: str($0["skill"]), path: str($0["path"]), result: str($0["result"])) }
            } else {
                LPStore.shared.flash("Sync failed: \(r.message)")
            }
            self.refresh()
        }
    }
    /// "Make a skill from this note" (main ledger notes) or from a preferences section.
    func draft(note: String? = nil, section: String? = nil) {
        var args = ["skill", "draft", "--json"]
        if let note { args += ["--note", note] }
        if let section { args += ["--section", section] }
        busy.insert("draft")
        LP.run(args, timeout: 90, human: true) { [weak self] r in
            guard let self else { return }
            self.busy.remove("draft")
            if r.ok, let j = r.json as? [String: Any] {
                let n = str(j["name"])
                LPStore.shared.flash("Drafted skill \(n): review it, then Confirm")
                LPStore.shared.section = .skills
                self.refresh()
                if !n.isEmpty { self.open(n) }
            } else {
                LPStore.shared.flash("Could not make a skill: \(r.message)")
            }
        }
    }

    nonisolated static func skill(_ d: [String: Any]) -> LSkill {
        LSkill(name: str(d["name"]), description: str(d["description"]), status: str(d["status"]).isEmpty ? "confirmed" : str(d["status"]),
               source: str(d["source"]), by: str(d["by"]), updated: str(d["updated"]), scripts: strs(d["scripts"]), installed: strs(d["installed"]))
    }
}

/// "draft --section style" from a suggestion line ("3 new Writing style preferences -> logicpacks skill draft --section style").
func suggestionSection(_ s: String) -> String? {
    guard let r = s.range(of: "--section ") else { return nil }
    return String(s[r.upperBound...]).split(separator: " ").first.map(String.init)
}

// MARK: - Skills section

struct SkillsView: View {
    @ObservedObject var ss = SkillStore.shared
    @State private var deleting: String? = nil

    var body: some View {
        HStack(spacing: 14) {
            list.frame(width: 300)
            editor
        }
        .onAppear { ss.refresh(); if let s = ss.selected { ss.open(s) } }
        .confirmationDialog("Delete \(deleting ?? "")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Delete from the ledger and every agent", role: .destructive) { if let n = deleting { ss.delete(n) }; deleting = nil }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: { Text("The skill's folder is removed from your main ledger and from the agents it was synced to.") }
        .sheet(item: Binding(get: { ss.syncResults.map { SyncBox(rows: $0) } }, set: { if $0 == nil { ss.syncResults = nil } })) { b in
            SyncResultsSheet(rows: b.rows)
        }
    }

    // left: list
    var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("Skills").font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                GlassButton(title: "Sync to my agents", icon: "arrow.triangle.2.circlepath", busy: ss.busy.contains("sync")) { ss.sync() }
                    .help("Install every confirmed skill into Claude Code, Codex, OpenCode, Cursor and Gemini")
            }
            .padding(.leading, 2).padding(.top, 26)
            Text("Written for you from your notes and preferences. Agents propose them; you confirm what they may use.")
                .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
            if let e = ss.error { Text(e).font(.system(size: 11)).foregroundStyle(.orange).textSelection(.enabled) }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(ss.suggestions, id: \.self) { s in
                        HStack(spacing: 8) {
                            Image(systemName: "lightbulb.fill").foregroundStyle(.yellow).font(.system(size: 11))
                            Text(s.components(separatedBy: " -> ").first ?? s).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.8)).lineLimit(2)
                            Spacer(minLength: 4)
                            if let sec = suggestionSection(s) {
                                Button("Draft") { ss.draft(section: sec) }.buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.yellow).disabled(ss.busy.contains("draft"))
                            }
                        }
                        .padding(10).background(RoundedRectangle(cornerRadius: 12).fill(.yellow.opacity(0.07)))
                    }
                    let prop = ss.skills.filter { $0.proposed }, conf = ss.skills.filter { !$0.proposed }
                    if !prop.isEmpty { header("TO REVIEW"); ForEach(prop) { row($0) } }
                    if !conf.isEmpty { header("CONFIRMED"); ForEach(conf) { row($0) } }
                    if ss.skills.isEmpty {
                        Text("No skills yet. Open a how-to note and press the wand (Make a skill from this note), or ask your agent to propose one.")
                            .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.45)).padding(.vertical, 8)
                    }
                    header("BUILT IN")
                    builtinRow
                }
            }
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.2))
    }

    func header(_ t: String) -> some View {
        Text(t).font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.top, 10).padding(.bottom, 2)
    }

    func row(_ s: LSkill) -> some View {
        let sel = ss.selected == s.name
        return Button { ss.open(s.name) } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: s.proposed ? "sparkles" : "checkmark.seal.fill")
                    .foregroundStyle(sel ? .black : (s.proposed ? .purple : .green)).font(.system(size: 13)).frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.name).font(.system(size: 12.5, weight: .semibold, design: .monospaced)).lineLimit(1)
                    Text(s.description).font(.system(size: 10.5)).foregroundStyle(sel ? .black.opacity(0.6) : .white.opacity(0.5)).lineLimit(2)
                    if !s.installed.isEmpty {
                        Text("in " + s.installed.joined(separator: ", ")).font(.system(size: 10)).foregroundStyle(sel ? .black.opacity(0.5) : .green.opacity(0.75))
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(sel ? .black : .white)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(sel ? Color.white.opacity(0.9) : Color.white.opacity(0.04)))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    var builtinRow: some View {
        let sel = ss.selected == BUILTIN_SKILL
        return HStack(spacing: 10) {
            Button { ss.open(BUILTIN_SKILL) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "shippingbox.fill").foregroundStyle(sel ? .black : .cyan).frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(BUILTIN_SKILL).font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        Text("Teaches every agent to use packs, ledgers and keys").font(.system(size: 10.5))
                            .foregroundStyle(sel ? .black.opacity(0.6) : .white.opacity(0.5)).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Toggle("", isOn: Binding(get: { ss.builtinEnabled }, set: { ss.setBuiltin($0) }))
                .toggleStyle(.switch).controlSize(.mini).labelsHidden().disabled(ss.busy.contains("builtin"))
                .help(ss.builtinEnabled ? "On in your agents. Turn off to remove it." : "Off. Turn on to install it again.")
        }
        .foregroundStyle(sel ? .black : .white)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(sel ? Color.white.opacity(0.9) : Color.white.opacity(0.04)))
    }

    // right: SKILL.md editor
    @ViewBuilder var editor: some View {
        VStack(spacing: 0) {
            if let n = ss.selected {
                let s = ss.skill(n)
                let builtin = n == BUILTIN_SKILL
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(n).font(.system(size: 15, weight: .bold, design: .monospaced))
                        HStack(spacing: 6) {
                            if builtin { Chip(text: ss.builtinEnabled ? "built in · on" : "built in · off", color: .cyan) }
                            if let s {
                                Chip(text: s.proposed ? "proposed" : "confirmed", color: s.proposed ? .purple : .green)
                                if !s.by.isEmpty { Text("by " + authorLabel(s.by)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.5)) }
                                if !s.source.isEmpty { Text("from " + s.source).font(.system(size: 11)).foregroundStyle(.white.opacity(0.45)).lineLimit(1) }
                            }
                        }
                    }
                    Spacer()
                    if !builtin, let s {
                        Button("Delete") { deleting = n }.buttonStyle(.plain).font(.system(size: 12, weight: .semibold)).foregroundStyle(.red.opacity(0.85))
                            .padding(.horizontal, 8).disabled(ss.busy.contains("delete"))
                        GlassButton(title: "Save", icon: "square.and.arrow.down", tint: ss.dirty ? .blue.opacity(0.5) : .white.opacity(0.1),
                                    busy: ss.busy.contains("save")) { ss.save() }
                            .disabled(!ss.dirty).keyboardShortcut("s", modifiers: .command)
                        if s.proposed {
                            GlassButton(title: "Confirm", icon: "checkmark", tint: .green.opacity(0.4), busy: ss.busy.contains("confirm")) { ss.confirm(n) }
                        }
                    }
                }
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 12)
                if let s, !s.scripts.isEmpty || !s.installed.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(s.scripts, id: \.self) { f in
                            HStack(spacing: 3) { Image(systemName: "doc.text"); Text("scripts/" + f) }
                                .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.cyan)
                                .padding(.horizontal, 7).frame(height: 20).background(Capsule().fill(.cyan.opacity(0.1)))
                        }
                        Spacer()
                        if !s.installed.isEmpty {
                            Text("installed in " + s.installed.joined(separator: ", ")).font(.system(size: 10.5)).foregroundStyle(.green.opacity(0.8))
                        } else if !s.proposed {
                            Text("not in your agents yet: Sync").font(.system(size: 10.5)).foregroundStyle(.orange.opacity(0.85))
                        }
                    }.padding(.horizontal, 22).padding(.bottom, 10)
                }
                Divider().overlay(.white.opacity(0.12))
                if ss.loading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if builtin {
                    ScrollView { MarkdownView(text: stripFrontmatter(ss.md)).padding(22) }
                } else {
                    TextEditor(text: $ss.md).font(.system(size: 12.5, design: .monospaced)).scrollContentBackground(.hidden)
                        .padding(.horizontal, 16).padding(.vertical, 12)
                    HStack {
                        Text(s?.proposed ?? false ? "Proposed: agents don't get it until you confirm. Edit freely; Confirm saves your edits too."
                                                  : "Edits by you keep it confirmed. Run Sync to update your agents.")
                            .font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45))
                        Spacer()
                        if !ss.path.isEmpty {
                            Button("Reveal") { NSWorkspace.shared.selectFile(ss.path, inFileViewerRootedAtPath: "") }
                                .buttonStyle(.plain).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                        }
                    }.padding(.horizontal, 22).padding(.bottom, 12)
                }
            } else {
                EmptyState(icon: "wand.and.stars", title: "Pick a skill",
                           detail: "A skill is a SKILL.md your agents load when the task fits: how you write, how you deploy, your stack. Confirmed skills go to every agent with Sync to my agents.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.18))
    }
}

struct SyncBox: Identifiable { let id = UUID(); let rows: [LSkillSync] }

struct SyncResultsSheet: View {
    @Environment(\.dismiss) var dismiss
    let rows: [LSkillSync]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Synced to your agents").font(.system(size: 17, weight: .bold))
            if rows.isEmpty {
                Text("Nothing to install: confirm a skill first.").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(rows) { r in
                        HStack(spacing: 8) {
                            Text(r.agent).font(.system(size: 12, weight: .semibold)).frame(width: 80, alignment: .leading)
                            Text(r.skill).font(.system(size: 12, design: .monospaced)).frame(width: 190, alignment: .leading).lineLimit(1)
                            Text(r.result).font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(r.result == "removed" ? .orange : (r.result.hasPrefix("install") || r.result == "unchanged" ? .green : .secondary))
                                .frame(width: 80, alignment: .leading)
                            Text((r.path as NSString).abbreviatingWithTildeInPath).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                    }
                }
            }.frame(maxHeight: 320)
            HStack { Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(22).frame(width: 640)
    }
}
