import SwiftUI
import AppKit

// The LogicPacks window: a section rail (My spaces · Shared with me · Public · Invites · Keys ·
// Notes) next to the content. Notes is the Cherry notes UI, unchanged.

// MARK: - small building blocks

struct GlassButton: View {
    let title: String
    var icon: String? = nil
    var tint: Color = .white.opacity(0.12)
    var busy = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if busy { ProgressView().controlSize(.small).scaleEffect(0.7) }
                else if let icon { Image(systemName: icon).font(.system(size: 11, weight: .semibold)) }
                Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12).frame(height: 30)
            .lg(Capsule(), tint: tint, interactive: true)
        }.buttonStyle(.plain).disabled(busy)
    }
}

struct Chip: View {
    let text: String
    var color: Color = .white.opacity(0.6)
    var body: some View {
        Text(text).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(color)
            .padding(.horizontal, 8).frame(height: 20)
            .background(Capsule().fill(color.opacity(0.14)))
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.18))
    }
}

struct EmptyState: View {
    let icon: String; let title: String; var detail: String = ""
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 34)).foregroundStyle(.white.opacity(0.3))
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
            if !detail.isEmpty {
                Text(detail).font(.system(size: 12)).foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center).frame(maxWidth: 380).textSelection(.enabled)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }
}

func visColor(_ v: String) -> Color {
    switch v {
    case "public-approved", "public": return .green
    case "team": return .cyan
    default: return .white.opacity(0.6)
    }
}

// MARK: - root

struct AppRootView: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var lp: LPStore
    @ObservedObject var ls = LedgerStore.shared
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear
            HStack(spacing: 14) {
                Rail().frame(width: 228).fixedSize(horizontal: true, vertical: false).layoutPriority(2)
                content
            }
            .padding(16).padding(.top, 12)
            if let t = lp.toast {
                Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .lg(Capsule(), tint: .black.opacity(0.4))
                    .padding(.bottom, 26).transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: lp.toast)
        .frame(minWidth: 1180, minHeight: 680)
        .preferredColorScheme(.dark)
        .tint(.white)
        .onAppear { lp.refresh(); ls.refresh(); SkillStore.shared.refresh() }
    }

    @ViewBuilder var content: some View {
        switch lp.section {
        case .notes:
            if ls.isMain {
                HStack(spacing: 14) {
                    Sidebar(embedded: true).frame(width: 300)
                    EditorPane()
                }
            } else {
                LedgerNotesSection()
            }
        case .skills: SkillsView()
        case .inbox: InboxView()
        case .preferences: PreferencesView()
        case .mySpaces: SpacesBrowser(spaces: lp.mySpaces, mode: .mine)
        case .shared: SpacesBrowser(spaces: lp.allShared, mode: .shared)
        case .publicSpaces: SpacesBrowser(spaces: publicList, mode: .publicList)
        case .invites: InvitesView()
        case .keys: KeysView()
        case .search: SearchView()
        }
    }

    // Registry listing when it answers; otherwise the local spaces that ask to be listed (clearly marked).
    var publicList: [LPSpace] {
        let listed = Set(lp.publicSpaces.map { $0.id })
        let candidates = lp.spaces.filter { !listed.contains($0.id) && ($0.visibility == "public-approved" || $0.publicCandidate) }
        return lp.publicSpaces + candidates
    }
}

// MARK: - rail

struct Rail: View {
    @EnvironmentObject var lp: LPStore
    @EnvironmentObject var notes: NotesStore
    @ObservedObject var ls = LedgerStore.shared
    @ObservedObject var ss = SkillStore.shared
    @State private var showDoctor = false
    @State private var showSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(white: 0.1)).frame(width: 22, height: 22)
                    Circle().fill(Color(white: 0.92)).frame(width: 7, height: 7)
                }
                Text(APP_NAME).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Spacer()
            }
            .padding(.top, 26)

            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                TextField("", text: $lp.query, prompt: Text("Search notes + packs").foregroundStyle(.white.opacity(0.45)))
                    .textFieldStyle(.plain).font(.system(size: 13)).foregroundStyle(.white)
                    .onSubmit { lp.section = .search }
                    .onChange(of: lp.query) { _, q in
                        if !q.trimmingCharacters(in: .whitespaces).isEmpty { lp.section = .search }
                    }
            }
            .padding(.horizontal, 12).frame(height: 34)
            .lg(Capsule(), tint: .black.opacity(0.12))

            VStack(spacing: 3) {
                row(.mySpaces, count: lp.mySpaces.count)
                row(.shared, count: lp.allShared.count)
                row(.publicSpaces, count: lp.publicSpaces.count, dim: lp.publicError != nil)
                row(.invites, count: lp.incomingInvites.count, badge: !lp.incomingInvites.isEmpty)
                row(.keys, count: lp.keys.count)
                Divider().overlay(.white.opacity(0.1)).padding(.vertical, 6)
                row(.notes, count: ls.isMain ? notes.notes.count : ls.notes.count)
                if ss.available { row(.skills, count: ss.badge > 0 ? ss.badge : ss.skills.count, badge: ss.badge > 0) }
                row(.inbox, count: ls.inboxCount, badge: ls.inboxCount > 0)
                if ls.prefsAvailable {
                    row(.preferences, count: ls.prefs.filter { $0.status != "confirmed" }.count,
                        badge: ls.prefs.contains { $0.status != "confirmed" })
                }
            }
            Spacer(minLength: 0)

            // status
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(lp.lpMissing ? .red : (lp.registryError == nil && lp.publicError == nil ? .green : .orange))
                        .frame(width: 7, height: 7)
                    Text(lp.handle.map { "@" + $0 } ?? "not signed in")
                        .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    if lp.loading { ProgressView().controlSize(.small).scaleEffect(0.6) }
                }
                Text(lp.lpMissing ? "lp is not installed" : lp.lpLabel)
                    .font(.system(size: 10)).foregroundStyle(.white.opacity(0.45)).lineLimit(1).truncationMode(.middle)
                if lp.publicError != nil || lp.registryError != nil {
                    Text("registry offline, local spaces only").font(.system(size: 10)).foregroundStyle(.orange.opacity(0.8))
                }
                HStack(spacing: 6) {
                    iconButton("arrow.clockwise", "Refresh") { lp.refresh(); ls.refresh(); ss.refresh() }
                    iconButton("stethoscope", "lp doctor") { showDoctor = true }
                    iconButton("gearshape", "Settings") { showSettings = true }
                    Spacer()
                    Text("v" + APP_VERSION).font(.system(size: 9.5)).foregroundStyle(.white.opacity(0.35))
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.05)))
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .lg(RoundedRectangle(cornerRadius: 26, style: .continuous), tint: .black.opacity(0.2))
        .sheet(isPresented: $showDoctor) { DoctorSheet().environmentObject(lp) }
        .sheet(isPresented: $showSettings) { SettingsSheet().environmentObject(lp) }
    }

    func iconButton(_ icon: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                .frame(width: 26, height: 24).lg(Capsule(), tint: .white.opacity(0.08), interactive: true)
        }.buttonStyle(.plain).help(help)
    }

    func row(_ s: LPSection, count: Int, badge: Bool = false, dim: Bool = false) -> some View {
        let active = lp.section == s
        return Button { lp.section = s } label: {
            HStack(spacing: 10) {
                Image(systemName: s.icon).font(.system(size: 12.5, weight: .semibold)).frame(width: 18)
                Text(s.title).font(.system(size: 13, weight: .semibold)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 6)
                if badge {
                    Text("\(count)").font(.system(size: 10.5, weight: .bold)).foregroundStyle(.black)
                        .padding(.horizontal, 6).frame(height: 17).background(Capsule().fill(.orange))
                } else if count > 0 {
                    Text("\(count)").font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(active ? Color.black.opacity(0.5) : .white.opacity(dim ? 0.3 : 0.5))
                }
            }
            .foregroundStyle(active ? .black : .white.opacity(0.9))
            .padding(.horizontal, 10).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(active ? Color.white.opacity(0.9) : .clear))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

// MARK: - spaces + packs

enum BrowseMode { case mine, shared, publicList }

struct SpacesBrowser: View {
    @EnvironmentObject var lp: LPStore
    let spaces: [LPSpace]
    let mode: BrowseMode
    // Expand/collapse state is remembered per list: every row follows `defaultOpen`, except the ids in `flipped`.
    @State private var defaultOpen = true
    @State private var flipped: Set<String> = []
    @State private var loadedState = false
    @State private var filter = ""

    var stateKey: String { "lpRows." + String(describing: mode) }
    var filtering: Bool { !filter.trimmingCharacters(in: .whitespaces).isEmpty }
    func isOpen(_ id: String) -> Bool { filtering || (defaultOpen != flipped.contains(id)) }
    func saveState() {
        UserDefaults.standard.set(["defaultOpen": defaultOpen, "flipped": Array(flipped)], forKey: stateKey)
    }
    func setAll(_ open: Bool) { defaultOpen = open; flipped = []; saveState() }
    func toggle(_ id: String, all: Bool) {
        if all { setAll(!isOpen(id)); return }
        if flipped.contains(id) { flipped.remove(id) } else { flipped.insert(id) }
        saveState()
    }
    var anyOpen: Bool { defaultOpen ? true : !flipped.isEmpty }

    var grouped: [(String, [LPSpace])] {
        let f = filter.trimmingCharacters(in: .whitespaces).lowercased()
        let list = spaces.filter { s in
            f.isEmpty || s.title.lowercased().contains(f) || s.id.contains(f) || s.categoryTitle.lowercased().contains(f)
                || lp.packs(in: s.id).contains { $0.name.contains(f) || $0.summary.lowercased().contains(f) }
        }
        let byCat = Dictionary(grouping: list) { $0.categoryTitle }
        return byCat.keys.sorted().map { ($0, byCat[$0]!.sorted { $0.title.lowercased() < $1.title.lowercased() }) }
    }

    var body: some View {
        HStack(spacing: 14) {
            Panel {
                VStack(alignment: .leading, spacing: 10) {
                    header
                    HStack(spacing: 7) {
                        Image(systemName: "line.3.horizontal.decrease").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                        TextField("", text: $filter, prompt: Text("Filter spaces and packs").foregroundStyle(.white.opacity(0.4)))
                            .textFieldStyle(.plain).font(.system(size: 12.5))
                    }
                    .padding(.horizontal, 11).frame(height: 30)
                    .background(Capsule().fill(.white.opacity(0.06)))
                    .overlay(alignment: .trailing) {
                        Button { setAll(!anyOpen) } label: {
                            Image(systemName: anyOpen ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.75))
                                .frame(width: 30, height: 30).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).disabled(filtering)
                        .help(anyOpen ? "Collapse all  (\u{2325}\u{2318}\u{2190})" : "Expand all  (\u{2325}\u{2318}\u{2192})")
                    }
                    .background {
                        Button("") { setAll(true) }.keyboardShortcut(.rightArrow, modifiers: [.option, .command]).opacity(0).frame(width: 0, height: 0)
                        Button("") { setAll(false) }.keyboardShortcut(.leftArrow, modifiers: [.option, .command]).opacity(0).frame(width: 0, height: 0)
                    }
                    ScrollViewReader { proxy in
                        ScrollView(showsIndicators: false) {
                            LazyVStack(alignment: .leading, spacing: 2, pinnedViews: []) {
                                if spaces.isEmpty { emptyList }
                                ForEach(grouped, id: \.0) { cat, list in
                                    Text(cat.uppercased()).font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
                                        .padding(.top, 10).padding(.leading, 6)
                                    ForEach(list) { s in spaceRow(s).id(s.id) }
                                }
                            }
                        }
                        .onAppear {
                            if !loadedState, let d = UserDefaults.standard.dictionary(forKey: stateKey) {
                                defaultOpen = d["defaultOpen"] as? Bool ?? true
                                flipped = Set(d["flipped"] as? [String] ?? [])
                            }
                            loadedState = true
                            if let s = lp.selectedSpace { DispatchQueue.main.async { proxy.scrollTo(s, anchor: .top) } }
                        }
                        .onChange(of: lp.selectedSpace) { _, s in if let s { withAnimation { proxy.scrollTo(s, anchor: .top) } } }
                    }
                }.padding(14)
            }.frame(width: 330)
            detail
        }
    }

    @ViewBuilder var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.white.opacity(0.5)).lineLimit(2)
            }
            Spacer()
        }
        if mode == .publicList {
            let pending = spaces.filter { $0.source == "local" }.count
            if let e = lp.publicError {
                Text("Registry not reachable (\(e)). Showing only your local spaces that ask for a public listing.")
                    .font(.system(size: 11)).foregroundStyle(.orange.opacity(0.9))
                    .padding(9).background(RoundedRectangle(cornerRadius: 10).fill(.orange.opacity(0.1)))
            } else if pending > 0 {
                Text("\(lp.publicSpaces.count) listed by the registry. \(pending) of your spaces ask to be listed (marked \u{201C}asks for public listing\u{201D}); they go public only after review.")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    .padding(9).background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.05)))
            }
        }
    }

    var title: String { mode == .mine ? "My spaces" : (mode == .shared ? "Shared with me" : "Public") }
    var subtitle: String {
        let n = spaces.reduce(0) { $0 + max(lp.packs(in: $1.id).count, $1.registryPacks.count) }
        switch mode {
        case .mine: return "\(spaces.count) spaces · \(n) packs on this Mac"
        case .shared: return "\(spaces.count) spaces people shared with you"
        case .publicList: return "\(spaces.count) spaces by category · \(n) packs"
        }
    }

    @ViewBuilder var emptyList: some View {
        switch mode {
        case .mine:
            Text(lp.lpMissing ? "Install lp to see your spaces." : "No local spaces yet. Clone one with lp space clone <id>, or add a spaces folder in Settings.")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)).padding(.top, 20)
        case .shared:
            Text(lp.handle == nil ? "Sign in (Invites) to see spaces people share with you." : "Nothing shared with you yet. Accepted invites show up here.")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)).padding(.top, 20)
        case .publicList:
            Text("No public spaces to show.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)).padding(.top, 20)
        }
    }

    func spaceRow(_ s: LPSpace) -> some View {
        let packs = lp.packs(in: s.id)
        let names = packs.isEmpty ? s.registryPacks : packs.map { $0.name }
        let open = isOpen(s.id)
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) {
                Image(systemName: open ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5)).frame(width: 12)
                    .frame(height: 24).contentShape(Rectangle())
                    .onTapGesture { toggle(s.id, all: NSEvent.modifierFlags.contains(.option)) }
                    .help("Click to toggle, Option-click to toggle all")
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    HStack(spacing: 5) {
                        Text(s.id).font(.system(size: 10)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                        if mode == .shared && !s.owner.isEmpty { Text("from @\(s.owner)").font(.system(size: 10)).foregroundStyle(.cyan.opacity(0.8)) }
                        if mode == .publicList && s.source == "local" { Text("asks for public listing").font(.system(size: 10)).foregroundStyle(.green.opacity(0.8)) }
                    }
                }
                Spacer(minLength: 4)
                if s.secrets > 0 { Image(systemName: "exclamationmark.shield.fill").foregroundStyle(.red).font(.system(size: 11)).help("lp scan found \(s.secrets) secret(s)") }
                if s.lintOK == false { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.system(size: 10)).help("\(s.lintErrors) lint error(s)") }
                if s.dirty > 0 { Circle().fill(.yellow).frame(width: 6, height: 6).help("\(s.dirty) uncommitted change(s)") }
                Text("\(names.count)").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.white.opacity(0.45))
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 10).fill(lp.selectedSpace == s.id && lp.selectedPack == nil ? .white.opacity(0.14) : .clear))
            .contentShape(Rectangle())
            .onTapGesture { lp.selectedSpace = s.id; lp.selectedPack = nil }
            if open {
                ForEach(names, id: \.self) { n in
                    let pid = s.id + "/" + n
                    let sel = lp.selectedPack == pid
                    HStack(spacing: 8) {
                        Image(systemName: "shippingbox").font(.system(size: 10)).foregroundStyle(sel ? Color.black.opacity(0.6) : .white.opacity(0.5))
                        Text(n).font(.system(size: 12, weight: sel ? .semibold : .regular)).foregroundStyle(sel ? Color.black : .white.opacity(0.88)).lineLimit(1)
                        Spacer()
                        if let p = lp.pack(pid), !p.version.isEmpty { Text(p.version).font(.system(size: 9.5)).foregroundStyle(sel ? Color.black.opacity(0.5) : .white.opacity(0.35)) }
                    }
                    .padding(.leading, 30).padding(.trailing, 8).frame(height: 26)
                    .background(RoundedRectangle(cornerRadius: 8).fill(sel ? Color.white.opacity(0.9) : .clear))
                    .contentShape(Rectangle())
                    .onTapGesture { lp.selectedSpace = s.id; lp.selectedPack = pid }
                }
            }
        }
    }

    @ViewBuilder var detail: some View {
        if let pid = lp.selectedPack, spaces.contains(where: { pid.hasPrefix($0.id + "/") }) {
            let p = lp.pack(pid) ?? LPPack(space: String(pid.split(separator: "/").first ?? ""),
                                          name: String(pid.split(separator: "/").last ?? ""), category: "", summary: "",
                                          version: "", env: [], tools: [], path: nil, source: "registry")
            PackDetailView(pack: p).id(pid)
        } else if let sid = lp.selectedSpace, let s = spaces.first(where: { $0.id == sid }) {
            SpaceOverview(space: s)
        } else {
            Panel { EmptyState(icon: "shippingbox", title: "Pick a space or a pack",
                               detail: "A pack is one job an agent can finish and prove: a spec, reusable code and outcome checks.") }
        }
    }
}

struct SpaceOverview: View {
    @EnvironmentObject var lp: LPStore
    let space: LPSpace
    var body: some View {
        Panel {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(space.title).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Spacer()
                        if let p = space.path {
                            GlassButton(title: "Open in agent", icon: "terminal") { LPOpen.agent("opencode", in: p) }
                            GlassButton(title: "Reveal", icon: "folder") { NSWorkspace.shared.selectFile(p + "/space.yaml", inFileViewerRootedAtPath: p) }
                        }
                    }
                    HStack(spacing: 6) {
                        Chip(text: space.visibility, color: visColor(space.visibility))
                        Chip(text: space.categoryTitle)
                        if !space.owner.isEmpty { Chip(text: "@" + space.owner, color: .cyan) }
                        if space.publicCandidate && space.visibility != "public-approved" { Chip(text: "asks for public listing", color: .green) }
                        if let ok = space.lintOK { Chip(text: ok ? "lint ok" : "\(space.lintErrors) lint errors", color: ok ? .green : .orange) }
                        if space.secrets > 0 { Chip(text: "\(space.secrets) secrets found", color: .red) }
                        if space.ahead > 0 { Chip(text: "\(space.ahead) to push", color: .yellow) }
                        if space.behind > 0 { Chip(text: "\(space.behind) to pull", color: .yellow) }
                    }
                    if !space.description.isEmpty {
                        Text(space.description).font(.system(size: 13)).foregroundStyle(.white.opacity(0.75)).textSelection(.enabled)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], spacing: 10) {
                        ForEach(lp.packs(in: space.id)) { p in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack { Image(systemName: "shippingbox.fill").foregroundStyle(catColor(p.category)); Text(p.name).font(.system(size: 13, weight: .semibold)); Spacer(); Text(p.version).font(.system(size: 10)).foregroundStyle(.white.opacity(0.4)) }
                                Text(p.summary).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.6)).lineLimit(3)
                                if !p.env.isEmpty { Text("keys: " + p.env.joined(separator: ", ")).font(.system(size: 10)).foregroundStyle(.white.opacity(0.4)).lineLimit(1) }
                            }
                            .padding(12).frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.06)))
                            .contentShape(Rectangle())
                            .onTapGesture { lp.selectedPack = p.id }
                        }
                    }
                    if lp.packs(in: space.id).isEmpty && !space.registryPacks.isEmpty {
                        Text("Packs: " + space.registryPacks.joined(separator: ", ")).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
                    }
                }.padding(22)
            }
        }
    }
}

// MARK: - pack detail

enum PackTab: String, CaseIterable { case spec = "Spec", code = "Code", checks = "Checks", versions = "Versions", reviews = "Reviews" }

struct PackDetailView: View {
    @EnvironmentObject var lp: LPStore
    let pack: LPPack
    @State private var d: LPPackDetail? = nil
    @State private var tab: PackTab = .spec
    @State private var file: String? = nil
    @State private var fileText = ""
    @State private var running = false
    @State private var shareOpen = false
    @State private var shareHandle = ""
    @State private var shareRole = "read"
    @State private var confirmPush = false

    var ref: String { d?.path.isEmpty == false ? d!.path : (pack.path ?? pack.id) }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 12)
                Divider().overlay(.white.opacity(0.1))
                if let d {
                    if let e = d.error, d.spec.isEmpty {
                        EmptyState(icon: "exclamationmark.triangle", title: "lp could not open this pack", detail: e)
                    } else {
                        tabBody(d)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onAppear {
            load()
            consumeRequests()
        }
        .onChange(of: lp.requestedTab) { _, _ in consumeRequests() }
        .onChange(of: lp.requestedRunChecks) { _, _ in consumeRequests() }
        .sheet(isPresented: $shareOpen) { shareSheet }
        .confirmationDialog("Push \(pack.name)?", isPresented: $confirmPush) {
            Button("Run checks and push") { push() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("lp push runs the outcome checks, then pushes the pack to its space (scan for secrets included).") }
    }

    func consumeRequests() {
        if let t = lp.requestedTab, let pt = PackTab.allCases.first(where: { $0.rawValue.lowercased() == t.lowercased() }) {
            tab = pt; lp.requestedTab = nil
        }
        if lp.requestedRunChecks { lp.requestedRunChecks = false; runChecks() }
    }

    func load() {
        let p = pack
        LP.queue.async {
            let det = LPPackLoader.load(p)
            DispatchQueue.main.async { d = det }
        }
    }

    @ViewBuilder var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(pack.name).font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    if let v = d?.meta["version"], !v.isEmpty { Chip(text: "v" + v) } else if !pack.version.isEmpty { Chip(text: "v" + pack.version) }
                    if let s = d?.meta["status"], !s.isEmpty { Chip(text: s, color: s == "tested" ? .green : .yellow) }
                    if let r = d?.lastResult { checkChip(r) }
                }
                Text(pack.space + (pack.category.isEmpty ? "" : " · " + pack.category))
                    .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.5))
                Text(d?.meta["summary"].flatMap { $0.isEmpty ? nil : $0 } ?? pack.summary)
                    .font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.75)).lineLimit(3).textSelection(.enabled)
                    .padding(.top, 2)
            }
            Spacer(minLength: 12)
        }
        HStack(spacing: 8) {
            GlassButton(title: "Run checks", icon: "checkmark.seal", tint: .green.opacity(0.35), busy: running) { runChecks() }
            GlassButton(title: "Edit", icon: "pencil") { edit() }
            GlassButton(title: "Push", icon: "arrow.up.circle", busy: lp.busy.contains("Push \(pack.name)")) { confirmPush = true }
            GlassButton(title: "Share", icon: "person.badge.plus") { shareOpen = true }
            GlassButton(title: "Export as Super Skill", icon: "wand.and.stars", busy: lp.busy.contains("Super Skill \(pack.name)")) { exportSuperSkill() }
                .help("Write this pack as a standard Agent Skill (SKILL.md + scripts/run.sh) for Claude Code, Codex, Cursor, OpenCode")
            Menu {
                Button("OpenCode") { openAgent("opencode") }
                Button("Claude Code") { openAgent("claude") }
                Button("Codex") { openAgent("codex") }
            } label: {
                HStack(spacing: 6) { Image(systemName: "terminal"); Text("Open in agent") }
                    .font(.system(size: 12, weight: .semibold))
            }
            .menuStyle(.borderlessButton).fixedSize()
            .padding(.horizontal, 12).frame(height: 30).lg(Capsule(), tint: .white.opacity(0.12), interactive: true)
            Spacer(minLength: 0)
        }.padding(.top, 10)
        Picker("", selection: $tab) { ForEach(PackTab.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
            .pickerStyle(.segmented).labelsHidden().frame(width: 380).padding(.top, 10)
    }

    func checkChip(_ r: [String: Any]) -> some View {
        let ok = (r["ok"] as? Bool) ?? false
        let passed = (r["passed"] as? Int) ?? 0, total = (r["total"] as? Int) ?? 0
        return Chip(text: "\(passed)/\(total) checks", color: ok ? .green : .red)
    }

    @ViewBuilder func tabBody(_ d: LPPackDetail) -> some View {
        switch tab {
        case .spec:
            ScrollView { MarkdownView(text: stripFrontmatter(d.spec)).padding(22) }
        case .code:
            HStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        if d.files.isEmpty { Text("No code/ folder").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)).padding() }
                        ForEach(d.files, id: \.self) { f in
                            Text(f).font(.system(size: 11.5, design: .monospaced)).lineLimit(1).truncationMode(.middle)
                                .foregroundStyle(file == f ? .black : .white.opacity(0.85))
                                .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 7).fill(file == f ? Color.white.opacity(0.9) : .clear))
                                .contentShape(Rectangle())
                                .onTapGesture { openFile(f, d) }
                        }
                    }.padding(10)
                }.frame(width: 250)
                Divider().overlay(.white.opacity(0.1))
                ScrollView([.vertical, .horizontal]) {
                    Text(fileText.isEmpty ? "Pick a file" : fileText)
                        .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.white.opacity(0.88))
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(16)
                }
            }
            .onAppear { if file == nil, let f = d.files.first(where: { $0.hasSuffix(".html") || $0.hasSuffix(".py") || $0.hasSuffix(".sh") || $0.hasSuffix(".js") }) ?? d.files.first { openFile(f, d) } }
        case .checks:
            ScrollView { checksTab(d).padding(22) }
        case .versions:
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Chip(text: "current v" + (d.meta["version"] ?? pack.version))
                        if !d.testedWith.isEmpty { Chip(text: "tested with " + d.testedWith.joined(separator: ", "), color: .cyan) }
                        if let l = d.meta["license"], !l.isEmpty { Chip(text: l) }
                    }
                    if let r = d.meta["rights"], !r.isEmpty { Text(r).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.55)) }
                    if d.changelog.isEmpty { Text("No CHANGELOG.md yet (lp pack bump adds one).").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5)) }
                    else { MarkdownView(text: d.changelog) }
                }.padding(22)
            }
        case .reviews:
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if d.reviews.isEmpty {
                        Text("No reviews yet. A person verifies a version with:").font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.6))
                        Text("lp review \(pack.id)@\(d.meta["version"] ?? pack.version) --verdict approve --notes \"...\"")
                            .font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.white.opacity(0.8)).textSelection(.enabled)
                    }
                    ForEach(d.reviews) { r in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Chip(text: r.verdict.isEmpty ? "review" : r.verdict, color: r.verdict == "approve" ? .green : (r.verdict == "reject" ? .red : .yellow))
                                Text("v\(r.version)").font(.system(size: 11, weight: .semibold))
                                if !r.reviewer.isEmpty { Text("@" + r.reviewer).font(.system(size: 11)).foregroundStyle(.cyan) }
                                Spacer()
                                Text(r.date).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.4))
                            }
                            if !r.notes.isEmpty { Text(r.notes).font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)).textSelection(.enabled) }
                        }
                        .padding(12).background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06)))
                    }
                }.padding(22)
            }
        }
    }

    @ViewBuilder func checksTab(_ d: LPPackDetail) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // last recorded result for this version
            if let r = d.lastResult {
                let ok = (r["ok"] as? Bool) ?? false
                HStack(spacing: 10) {
                    Image(systemName: ok ? "checkmark.seal.fill" : "xmark.seal.fill").font(.system(size: 22)).foregroundStyle(ok ? .green : .red)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Last result v\(d.lastVersion): \((r["passed"] as? Int) ?? 0) of \((r["total"] as? Int) ?? 0) passed")
                            .font(.system(size: 13.5, weight: .semibold))
                        Text("route \(str(r["route"]).isEmpty ? "-" : str(r["route"])) · \(str(r["at"])) · run \(str(r["run"]))")
                            .font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
                    }
                }
            } else {
                Text("No recorded result for this version yet. Run checks to record one.").font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.6))
            }
            Text("CHECKS").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
            let failed = Set(strs(d.lastResult?["failed"]))
            ForEach(d.checks) { c in
                let live = d.runResults.first { $0.name == c.name }
                let ok: Bool? = live.map { $0.ok } ?? (d.lastResult == nil ? nil : !failed.contains(c.name))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: ok == nil ? "circle.dashed" : (ok! ? "checkmark.circle.fill" : "xmark.circle.fill"))
                            .foregroundStyle(ok == nil ? .white.opacity(0.4) : (ok! ? .green : .red))
                        Text(c.name).font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                        if let l = live { Text(String(format: "%.1fs", l.secs)).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45)) }
                    }
                    if !c.description.isEmpty { Text(c.description).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.6)) }
                    Text(c.run).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.white.opacity(0.5)).lineLimit(2).textSelection(.enabled)
                    if let l = live, !l.ok {
                        Text((l.why.isEmpty ? "" : l.why + "\n") + l.tail).font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.red.opacity(0.85)).textSelection(.enabled).lineLimit(8)
                    }
                }
                .padding(12).background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.05)))
            }
            if !d.routes.isEmpty {
                Text("ROUTES (FREE FIRST)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.top, 4)
                ForEach(d.routes) { r in
                    HStack(spacing: 8) {
                        Image(systemName: r.ready ? "circle.fill" : "circle").font(.system(size: 8)).foregroundStyle(r.ready ? .green : .white.opacity(0.4))
                        Text(r.id).font(.system(size: 12, weight: r.id == d.chosenRoute ? .bold : .regular))
                        Chip(text: r.cost)
                        if r.id == d.chosenRoute { Chip(text: "used", color: .green) }
                        if !r.missing.isEmpty { Text("missing: " + r.missing.joined(separator: ", ")).font(.system(size: 10.5)).foregroundStyle(.orange.opacity(0.85)) }
                        Spacer()
                    }
                }
                if !d.routeSummary.isEmpty { Text(d.routeSummary).font(.system(size: 11)).foregroundStyle(.white.opacity(0.5)) }
            }
            if !d.envReady.isEmpty {
                Text("KEYS IT NEEDS (NAMES ONLY)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.top, 4)
                ForEach(d.envReady, id: \.0) { k, v in
                    HStack { Image(systemName: "key").font(.system(size: 10)); Text(k).font(.system(size: 12, design: .monospaced)); Spacer(); Text(v).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55)) }
                }
            }
        }
    }

    func openFile(_ f: String, _ d: LPPackDetail) {
        file = f
        let p = d.path + "/code/" + f
        let size = ((try? FileManager.default.attributesOfItem(atPath: p))?[.size] as? Int) ?? 0
        if size > 400_000 { fileText = "(\(size / 1024) KB, too big to preview)"; return }
        if let data = FileManager.default.contents(atPath: p) {
            if let s = String(data: data, encoding: .utf8) { fileText = s } else { fileText = "(binary file, \(size / 1024) KB)" }
        }
    }

    func exportSuperSkill() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.canCreateDirectories = true
        panel.prompt = "Export here"; panel.message = "Folder for the \(pack.name) Super Skill (e.g. ~/.claude/skills)"
        panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory() + "/.claude/skills")
        guard panel.runModal() == .OK, let dir = panel.url?.path else { return }
        lp.run("Super Skill \(pack.name)", ["superskill", "export", pack.id, "--to", dir, "--json"], refreshAfter: false) { r in
            if r.ok, let j = r.json as? [String: Any] {
                let p = str(j["path"])
                lp.flash("Super Skill written: " + (p as NSString).abbreviatingWithTildeInPath)
                if !p.isEmpty { NSWorkspace.shared.selectFile(p + "/SKILL.md", inFileViewerRootedAtPath: p) }
            } else { lp.flash("Export failed: \(r.message)") }
        }
    }

    // MARK: actions (all through lp)

    func runChecks() {
        running = true
        tab = .checks
        LP.run(["pack", "check", ref, "--json"], timeout: 1800) { r in
            running = false
            if let j = r.json as? [String: Any] {
                let res = (j["results"] as? [[String: Any]] ?? []).map {
                    LPCheckResult(name: str($0["name"]), ok: ($0["ok"] as? Bool) ?? false, why: str($0["why"]),
                                  tail: str($0["stdout_tail"]) + str($0["stderr_tail"]), secs: ($0["secs"] as? Double) ?? 0)
                }
                let passed = res.filter { $0.ok }.count
                lp.flash("\(pack.name): \(passed) of \(res.count) checks passed")
                let p = pack
                LP.queue.async {
                    var det = LPPackLoader.load(p)
                    det.runResults = res
                    DispatchQueue.main.async { d = det }
                }
            } else {
                lp.flash("Run checks failed: \(r.message)")
            }
        }
    }

    func edit() {
        LP.run(["edit", pack.id], timeout: 300) { r in
            let path = r.out.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .last { $0.hasPrefix("/") } ?? (d?.path ?? "")
            if r.ok || !path.isEmpty, !path.isEmpty, FileManager.default.fileExists(atPath: path) {
                LPOpen.editor(path)
                lp.flash("Opened \(pack.name) for editing")
            } else { lp.flash("Edit failed: \(r.message)") }
        }
    }

    func push() {
        guard let path = d?.path, !path.isEmpty else { lp.flash("This pack is not on this Mac yet: Edit gets it first"); return }
        lp.run("Push \(pack.name)", ["push", path, "--json"], timeout: 1800) { r in
            if let j = r.json as? [String: Any] {
                if (j["unchanged"] as? Bool) == true { lp.flash("\(pack.name): nothing changed, nothing pushed") }
                else {
                    let ok = ((j["checks"] as? [String: Any])?["ok"] as? Bool) ?? r.ok
                    let line = str(j["line"])
                    lp.flash(!line.isEmpty ? line : (ok ? "Pushed \(pack.name) \(str(j["version"]))" : "Not pushed: checks failed"))
                }
            } else { lp.flash(r.ok ? "Pushed \(pack.name)" : "Push failed: \(r.message)") }
        }
    }

    func openAgent(_ a: String) {
        let dir = d?.path.isEmpty == false ? d!.path : (pack.path ?? "")
        guard !dir.isEmpty else { lp.flash("Edit the pack first to get it on this Mac"); return }
        LPOpen.agent(a, in: dir)
    }

    var shareSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Share \(pack.name)").font(.system(size: 16, weight: .bold))
            Text("They get an invite; nothing is shared until they accept. Keys are never copied: teammates use them through your keyd.")
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TextField("@handle", text: $shareHandle).textFieldStyle(.roundedBorder)
            Picker("Access", selection: $shareRole) { Text("Read").tag("read"); Text("Write").tag("write") }.pickerStyle(.segmented)
            HStack {
                Spacer()
                Button("Cancel") { shareOpen = false }
                Button("Send invite") {
                    let h = shareHandle.trimmingCharacters(in: .whitespaces)
                    guard !h.isEmpty else { return }
                    shareOpen = false
                    lp.run("Share \(pack.name)", ["share", pack.id, h.hasPrefix("@") ? h : "@" + h, "--role", shareRole]) { r in
                        lp.flash(r.ok ? "Invite sent to \(h.hasPrefix("@") ? h : "@" + h)" : "Share failed: \(r.message)")
                    }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width: 400)
    }
}

// MARK: - invites

struct InvitesView: View {
    @EnvironmentObject var lp: LPStore
    @State private var handle = ""
    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                Text("Invites").font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Spaces, packs and keys people want to share with you. Nothing is shared until you accept.")
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.55))
                if lp.handle == nil {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sign in to get invites").font(.system(size: 14, weight: .semibold))
                        Text("Pick a @handle. lp registers this Mac's key with the registry; no password, no email.")
                            .font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
                        HStack {
                            TextField("", text: $handle, prompt: Text("@handle").foregroundStyle(.white.opacity(0.4)))
                                .textFieldStyle(.plain).padding(.horizontal, 12).frame(width: 220, height: 32)
                                .background(Capsule().fill(.white.opacity(0.08)))
                            GlassButton(title: "Sign in", icon: "person.crop.circle.badge.checkmark", busy: lp.busy.contains("Sign in")) { lp.login(handle: handle) }
                        }
                        if let e = lp.invitesError { Text(e).font(.system(size: 11)).foregroundStyle(.orange.opacity(0.9)).textSelection(.enabled) }
                    }
                    .padding(16).background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.06)))
                } else if let e = lp.invitesError {
                    Text("Could not load invites: \(e)").font(.system(size: 12)).foregroundStyle(.orange)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        let inc = lp.invites.filter { $0.incoming }
                        let out = lp.invites.filter { !$0.incoming && $0.status == "pending" }
                        if lp.handle != nil && inc.isEmpty && lp.invitesError == nil {
                            Text("No pending invites.").font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.5))
                        }
                        ForEach(inc) { i in inviteRow(i) }
                        if !out.isEmpty {
                            Text("SENT, WAITING").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.top, 10)
                            ForEach(out) { i in inviteRow(i) }
                        }
                    }
                }
            }.padding(22)
        }
    }

    func inviteLine(_ i: LPInvite) -> String {
        var parts: [String] = [(i.incoming ? "from @" : "to @") + i.who, i.kind]
        if !i.role.isEmpty { parts.append(i.role) }
        if i.created > 0 { parts.append(Date(timeIntervalSince1970: i.created).formatted(date: .abbreviated, time: .shortened)) }
        return parts.joined(separator: " · ")
    }

    func inviteRow(_ i: LPInvite) -> some View {
        HStack(spacing: 10) {
            Image(systemName: i.kind == "key" ? "key.fill" : (i.kind == "pack" ? "shippingbox.fill" : "square.stack.3d.up.fill"))
                .foregroundStyle(i.kind == "key" ? .yellow : .cyan)
            VStack(alignment: .leading, spacing: 2) {
                Text(i.target).font(.system(size: 13, weight: .semibold))
                Text(inviteLine(i)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            if i.incoming {
                GlassButton(title: "Reject", tint: .red.opacity(0.25)) { lp.rejectInvite(i) }
                GlassButton(title: "Accept", icon: "checkmark", tint: .green.opacity(0.4)) { lp.acceptInvite(i) }
            } else {
                GlassButton(title: "Cancel", tint: .white.opacity(0.1)) { lp.cancelInvite(i) }
            }
        }
        .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.06)))
    }
}

// MARK: - keys

struct KeysView: View {
    @EnvironmentObject var lp: LPStore
    @State private var filter = ""
    @State private var killing: LPKey? = nil
    var list: [LPKey] {
        let f = filter.lowercased()
        return lp.keys.filter { f.isEmpty || $0.name.lowercased().contains(f) || $0.hosts.joined().contains(f) }
    }
    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Keys").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("\(lp.keys.count) in your vault, masked").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5))
                    Spacer()
                    TextField("", text: $filter, prompt: Text("Filter").foregroundStyle(.white.opacity(0.4)))
                        .textFieldStyle(.plain).padding(.horizontal, 12).frame(width: 200, height: 30)
                        .background(Capsule().fill(.white.opacity(0.07)))
                }
                Text("Values never reach this app: lp shows a masked hint, agents get sealed placeholders that keyd swaps on the way out. Add a key in Terminal with lp key add NAME (the value is typed into lp, not here).")
                    .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
                if let e = lp.keysError { Text(e).font(.system(size: 12)).foregroundStyle(.orange) }
                HStack {
                    Text("NAME").frame(width: 250, alignment: .leading)
                    Text("HINT").frame(width: 90, alignment: .leading)
                    Text("STATUS").frame(width: 90, alignment: .leading)
                    Text("HOSTS")
                    Spacer()
                }.font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4)).padding(.horizontal, 12)
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(list) { k in
                            HStack(spacing: 0) {
                                Text(k.name).font(.system(size: 12, design: .monospaced)).lineLimit(1).frame(width: 250, alignment: .leading)
                                Text(k.masked).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(.white.opacity(0.7)).frame(width: 90, alignment: .leading)
                                Chip(text: k.status.isEmpty ? (k.usable ? "active" : "-") : k.status,
                                     color: k.status == "active" ? .green : (k.status == "revoked" ? .red : .orange)).frame(width: 90, alignment: .leading)
                                Text(k.hosts.isEmpty ? "no hosts set" : k.hosts.joined(separator: ", ")).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
                                Spacer(minLength: 8)
                                if k.via != "own" { Chip(text: "via " + k.via, color: .cyan) }
                                Button("Revoke") { lp.revokeKey(k) }.buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.orange).padding(.horizontal, 8).help("Revoke every grant of this key (teammates lose access now)")
                                if k.via == "own" {
                                    Button("Kill") { killing = k }.buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(.red).padding(.horizontal, 8).help("Delete from the vault and revoke everything")
                                }
                            }
                            .padding(.horizontal, 12).frame(height: 34)
                            .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.04)))
                        }
                    }
                }
            }.padding(22)
        }
        .confirmationDialog("Kill \(killing?.name ?? "")?", isPresented: Binding(get: { killing != nil }, set: { if !$0 { killing = nil } })) {
            Button("Delete and revoke everything", role: .destructive) { if let k = killing { lp.killKey(k) }; killing = nil }
            Button("Cancel", role: .cancel) { killing = nil }
        } message: { Text("lp key kill deletes the value from your vault and revokes every grant. This cannot be undone.") }
    }
}

// MARK: - search across notes + packs

struct SearchView: View {
    @EnvironmentObject var lp: LPStore
    @EnvironmentObject var notes: NotesStore
    @State private var bodyHits: [String] = []

    var q: String { lp.query.trimmingCharacters(in: .whitespaces).lowercased() }
    var packHits: [LPPack] {
        guard !q.isEmpty else { return [] }
        return lp.packs.filter { p in
            p.name.lowercased().contains(q) || p.summary.lowercased().contains(q) || p.space.lowercased().contains(q)
                || p.category.lowercased().contains(q) || p.tools.contains { $0.lowercased().contains(q) } || p.env.contains { $0.lowercased().contains(q) }
        }.prefix(80).map { $0 }
    }
    var noteHits: [Note] {
        guard !q.isEmpty else { return [] }
        let byTitle = notes.notes.filter { $0.title.lowercased().contains(q) || $0.name.contains(q) || $0.tags.contains { $0.lowercased().contains(q) } }
        let names = Set(byTitle.map { $0.name })
        let rest = bodyHits.compactMap { n in names.contains(n) ? nil : notes.notes.first { $0.name == n } }
        return Array((byTitle + rest).prefix(80))
    }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(q.isEmpty ? "Search" : "Results for \u{201C}\(lp.query)\u{201D}").font(.system(size: 20, weight: .bold, design: .rounded))
                    Spacer()
                    Text("\(packHits.count) packs · \(noteHits.count) notes").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5))
                }
                if q.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: "Type in the search box", detail: "Searches pack names, summaries, tools and key names, plus note titles, tags and text.")
                } else {
                    ScrollView {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("PACKS").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
                                ForEach(packHits) { p in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack { Image(systemName: "shippingbox").font(.system(size: 10)); Text(p.name).font(.system(size: 12.5, weight: .semibold)); Text(p.space).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.45)) }
                                        Text(p.summary).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).lineLimit(2)
                                    }
                                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.05)))
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        lp.selectedSpace = p.space; lp.selectedPack = p.id
                                        lp.section = lp.mySpaces.contains { $0.id == p.space } ? .mySpaces : (lp.allShared.contains { $0.id == p.space } ? .shared : .publicSpaces)
                                        lp.query = ""
                                    }
                                }
                                if packHits.isEmpty { Text("No packs match").font(.system(size: 12)).foregroundStyle(.white.opacity(0.4)) }
                            }.frame(maxWidth: .infinity)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("NOTES").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.4))
                                ForEach(noteHits, id: \.name) { n in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack { RoundedRectangle(cornerRadius: 2).fill(catColor(n.category)).frame(width: 3, height: 14); Text(n.title).font(.system(size: 12.5, weight: .semibold)).lineLimit(1) }
                                        Text(previewText(n.body)).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
                                    }
                                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.05)))
                                    .contentShape(Rectangle())
                                    .onTapGesture { lp.section = .notes; lp.query = ""; notes.openNamed(n.name) }
                                }
                                if noteHits.isEmpty { Text("No notes match").font(.system(size: 12)).foregroundStyle(.white.opacity(0.4)) }
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }
            }.padding(22)
        }
        .onAppear(perform: searchBodies)
        .onChange(of: lp.query) { _, _ in searchBodies() }
    }

    func searchBodies() {
        let query = lp.query
        DispatchQueue.global(qos: .userInitiated).async {
            let names = NoteStore.shared.search(query)
            DispatchQueue.main.async { if lp.query == query { bodyHits = names } }
        }
    }
}

// MARK: - doctor + settings

struct DoctorSheet: View {
    @EnvironmentObject var lp: LPStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("lp doctor").font(.system(size: 17, weight: .bold))
            if lp.lpMissing {
                Text("lp is not installed on this Mac. Install it (no account, no licence):").font(.system(size: 12.5))
                Text("curl -fsSL https://logicpacks.io/lp.sh | sh").font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                Button("Install in Terminal") { LPOpen.agentCommand("curl -fsSL https://logicpacks.io/lp.sh | sh && ~/.logicpacks/bin/lp doctor") }
            } else {
                Text(lp.lpLabel).font(.system(size: 11)).foregroundStyle(.secondary)
                ForEach(lp.doctor) { l in
                    HStack(alignment: .top) {
                        Text(l.ok ? "ok" : "--").font(.system(size: 12, design: .monospaced)).foregroundStyle(l.ok ? .green : .orange).frame(width: 26, alignment: .leading)
                        Text(l.check).font(.system(size: 12, weight: .semibold)).frame(width: 90, alignment: .leading)
                        Text(l.detail).font(.system(size: 11.5)).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }
            HStack { Spacer(); Button("Refresh") { lp.refresh() }; Button("Close") { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(22).frame(width: 560)
    }
}

struct SettingsSheet: View {
    @EnvironmentObject var lp: LPStore
    @Environment(\.dismiss) var dismiss
    @AppStorage("lpPath") var lpPath = ""
    @AppStorage("lpSource") var lpSource = ""
    @AppStorage("lpSpacesPath") var spacesPath = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Settings").font(.system(size: 17, weight: .bold))
            Text("Notes folder: \((NOTES_DIR as NSString).abbreviatingWithTildeInPath)").font(.system(size: 12))
            Text("Change it with: defaults write \(Bundle.main.bundleIdentifier ?? "io.logicpacks.app") notesDir <path>, or NAS_NOTES_DIR.")
                .font(.system(size: 11)).foregroundStyle(.secondary).textSelection(.enabled)
            Divider()
            LabeledContent("lp program") { TextField("~/.logicpacks/bin/lp (default)", text: $lpPath).textFieldStyle(.roundedBorder) }
            LabeledContent("lp source checkout") { TextField("optional: folder with lp/__main__.py", text: $lpSource).textFieldStyle(.roundedBorder) }
            LabeledContent("Extra spaces folders") { TextField("folders, separated by :", text: $spacesPath).textFieldStyle(.roundedBorder) }
            Text("Spaces are found in ~/.logicpacks/spaces (lp space clone) plus these folders (LP_SPACES_PATH).")
                .font(.system(size: 11)).foregroundStyle(.secondary)
            HStack { Spacer(); Button("Done") { dismiss(); lp.refresh() }.keyboardShortcut(.defaultAction) }
        }.padding(22).frame(width: 560)
    }
}

extension LPOpen {
    /// Run a shell command in a new Terminal window (used for installing lp).
    static func agentCommand(_ cmd: String) {
        let f = NSTemporaryDirectory() + "logicpacks-cmd-\(Int(Date().timeIntervalSince1970)).command"
        try? "#!/bin/zsh -l\n\(cmd)\nexec zsh -l\n".write(toFile: f, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: f)
        NSWorkspace.shared.open(URL(fileURLWithPath: f))
    }
}
