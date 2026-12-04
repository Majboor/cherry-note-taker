import Cocoa

// LogicPacks: every pack/space/key/invite action goes through the `lp` command line tool with
// `--json`. The app holds no secrets of its own: key values live in lp's vault (keyd), the app only
// ever sees masked hints. Reading plain files inside a pack folder (SPEC.md, code, CHANGELOG.md,
// outcome/results.json, outcome/reviews/) is display only.

let IS_DEV_BUILD: Bool = (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev")
let APP_NAME: String = IS_DEV_BUILD ? "LogicPacks Dev" : "LogicPacks"
let APP_VERSION: String = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "dev"

/// Where the app keeps its own small cache (last JSON from lp, so the window opens instantly).
let LP_CACHE_DIR: String = {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        .appendingPathComponent(IS_DEV_BUILD ? "LogicPacks Dev" : "LogicPacks").appendingPathComponent("cache").path
    try? FileManager.default.createDirectory(atPath: base, withIntermediateDirectories: true)
    return base
}()

// MARK: - Locating lp

struct LPCommand {
    let exe: String
    let prefix: [String]
    let env: [String: String]
    let label: String
}

enum LPLocator {
    static let home = NSHomeDirectory()

    /// A python3 that will not pop the "install developer tools" dialog on a clean Mac.
    static func python() -> String? {
        var c = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3", home + "/.logicpacks/python/bin/python3"]
        if clt() { c.append("/usr/bin/python3") }
        return c.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
    static func clt() -> Bool {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/xcode-select"); p.arguments = ["-p"]
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit(); return p.terminationStatus == 0 } catch { return false }
    }

    /// Order: Settings "lpPath" → ~/.logicpacks/bin/logicpacks or lp (what lp.sh installs) → a source checkout set in
    /// Settings "lpSource" (python3 -m lp). Never a bare `lp` from PATH: on macOS that is the printer command.
    static func locate() -> LPCommand? {
        let d = UserDefaults.standard
        let env = baseEnv()
        if let p = d.string(forKey: "lpPath"), !p.isEmpty {
            let x = (p as NSString).expandingTildeInPath
            if FileManager.default.isExecutableFile(atPath: x) { return LPCommand(exe: x, prefix: [], env: env, label: x) }
        }
        // `logicpacks` is the same program as `lp` under a name that can't clash with /usr/bin/lp.
        for name in ["logicpacks", "lp"] {
            let installed = home + "/.logicpacks/bin/" + name
            if FileManager.default.isExecutableFile(atPath: installed) {
                return LPCommand(exe: installed, prefix: [], env: env, label: "~/.logicpacks/bin/" + name)
            }
        }
        if let src = d.string(forKey: "lpSource"), !src.isEmpty {
            let s = (src as NSString).expandingTildeInPath
            if FileManager.default.fileExists(atPath: s + "/lp/__main__.py"), let py = python() {
                var e = env
                e["PYTHONPATH"] = s + (e["PYTHONPATH"].map { ":" + $0 } ?? "")
                return LPCommand(exe: py, prefix: ["-m", "lp"], env: e, label: "python3 -m lp (" + (s as NSString).abbreviatingWithTildeInPath + ")")
            }
        }
        return nil
    }

    static func baseEnv() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        // GUI apps start with a bare PATH; lp shells out to git, cloudflared, node, python...
        let extra = [home + "/.logicpacks/bin", "/opt/homebrew/bin", "/usr/local/bin", home + "/.opencode/bin"]
        env["PATH"] = (extra + [env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"]).joined(separator: ":")
        env["NO_COLOR"] = "1"
        env["PYTHONIOENCODING"] = "utf-8"
        if let sp = UserDefaults.standard.string(forKey: "lpSpacesPath"), !sp.isEmpty {
            let s = sp.split(separator: ":").map { (String($0) as NSString).expandingTildeInPath }.joined(separator: ":")
            env["LP_SPACES_PATH"] = s + (env["LP_SPACES_PATH"].map { ":" + $0 } ?? "")
        }
        return env
    }
}

// MARK: - Running lp

struct LPRun {
    let status: Int32
    let out: String
    let err: String
    var ok: Bool { status == 0 }
    /// stdout as JSON (tolerates a stray line before the JSON body).
    var json: Any? {
        let t = out.trimmingCharacters(in: .whitespacesAndNewlines)
        if let d = t.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) { return j }
        if let i = t.firstIndex(where: { $0 == "{" || $0 == "[" }),
           let d = String(t[i...]).data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) { return j }
        return nil
    }
    /// The one line worth showing a person when something failed.
    var message: String {
        let e = err.trimmingCharacters(in: .whitespacesAndNewlines)
        let o = out.trimmingCharacters(in: .whitespacesAndNewlines)
        let pick = !e.isEmpty ? e : o
        return pick.split(separator: "\n").suffix(3).joined(separator: "\n")
    }
}

enum LP {
    static let queue = DispatchQueue(label: "io.logicpacks.lp", qos: .userInitiated, attributes: .concurrent)

    /// Run `lp <args>` synchronously (call off the main thread).
    /// `human`: the person clicked this in the app, so lp should record them (@handle), not an agent.
    /// lp tells people from agents by the terminal, so the command runs under a pseudo-terminal
    /// (/usr/bin/script). Only for commands that never prompt (bodies are always passed as flags).
    static func runSync(_ args: [String], timeout: Double = 60, stdin: String? = nil, human: Bool = false) -> LPRun {
        guard let c = LPLocator.locate() else {
            return LPRun(status: 127, out: "", err: "lp is not installed. Install it: curl -fsSL https://logicpacks.io/lp.sh | sh")
        }
        let p = Process()
        if human && FileManager.default.isExecutableFile(atPath: "/usr/bin/script") {
            p.executableURL = URL(fileURLWithPath: "/usr/bin/script")
            p.arguments = ["-q", "/dev/null", c.exe] + c.prefix + args
            var env = c.env
            env["LP_NO_NOTICES"] = "1"; env["LP_NO_UPDATE_CHECK"] = "1"; env["EDITOR"] = "/usr/bin/true"
            p.environment = env
        } else {
            p.executableURL = URL(fileURLWithPath: c.exe)
            p.arguments = c.prefix + args
            p.environment = c.env
        }
        p.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory())
        let o = Pipe(), e = Pipe(), i = Pipe()
        p.standardOutput = o; p.standardError = e; p.standardInput = i
        var outData = Data(), errData = Data()
        let g = DispatchGroup()
        g.enter(); DispatchQueue.global().async { outData = o.fileHandleForReading.readDataToEndOfFile(); g.leave() }
        g.enter(); DispatchQueue.global().async { errData = e.fileHandleForReading.readDataToEndOfFile(); g.leave() }
        do { try p.run() } catch {
            return LPRun(status: 126, out: "", err: "could not start lp: \(error.localizedDescription)")
        }
        if let s = stdin { i.fileHandleForWriting.write(Data(s.utf8)) }
        try? i.fileHandleForWriting.close()
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        p.waitUntilExit()
        killer.cancel()
        g.wait()
        var out = String(decoding: outData, as: UTF8.self)
        if human {   // a pty echoes ^D and uses CRLF; stderr arrives on the same stream
            out = out.replacingOccurrences(of: "^D\u{8}\u{8}", with: "").replacingOccurrences(of: "\r", with: "")
            let lines = out.split(separator: "\n", omittingEmptySubsequences: false)
            let isNotice: (Substring) -> Bool = { $0.hasPrefix("lp: ") || $0.hasPrefix("logicpacks: ") }
            if p.terminationStatus == 0 { out = lines.filter { !isNotice($0) }.joined(separator: "\n") }
            else { return LPRun(status: p.terminationStatus, out: "", err: out) }
        }
        return LPRun(status: p.terminationStatus, out: out, err: String(decoding: errData, as: UTF8.self))
    }

    static func run(_ args: [String], timeout: Double = 60, human: Bool = false, _ done: @escaping (LPRun) -> Void) {
        queue.async {
            let r = runSync(args, timeout: timeout, human: human)
            DispatchQueue.main.async { done(r) }
        }
    }
}

// MARK: - Models

struct LPSpace: Identifiable, Hashable {
    let id: String
    var title: String
    var category: String
    var categoryTitle: String
    var visibility: String
    var owner: String
    var description: String
    var path: String?
    var lintOK: Bool?
    var lintErrors: Int
    var secrets: Int
    var dirty: Int
    var ahead: Int
    var behind: Int
    var publicCandidate: Bool
    var source: String            // local | registry
    var role: String = ""         // for shared spaces: read / write
    var registryPacks: [String] = []
}

struct LPPack: Identifiable, Hashable {
    var id: String { space + "/" + name }
    let space: String
    let name: String
    var category: String
    var summary: String
    var version: String
    var env: [String]
    var tools: [String]
    var path: String?
    var source: String
}

struct LPKey: Identifiable, Hashable {
    var id: String { name + "|" + via }
    let name: String
    let masked: String
    let via: String
    let usable: Bool
    let hosts: [String]
    let packs: [String]
    let status: String
    let provider: String
    let grants: Int
}

struct LPInvite: Identifiable, Hashable {
    let id: String
    let who: String       // sender (incoming) or recipient (outgoing)
    let kind: String
    let target: String
    let role: String
    let status: String
    let created: Double
    let incoming: Bool
}

struct LPDoctorLine: Identifiable, Hashable {
    var id: String { check }
    let check: String
    let ok: Bool
    let detail: String
}

enum LPSection: String, CaseIterable, Identifiable {
    case mySpaces, shared, publicSpaces, invites, keys, notes, inbox, preferences, search
    var id: String { rawValue }
    var title: String {
        switch self {
        case .mySpaces: return "My spaces"
        case .shared: return "Shared with me"
        case .publicSpaces: return "Public"
        case .invites: return "Invites"
        case .keys: return "Keys"
        case .notes: return "Notes"
        case .inbox: return "Inbox"
        case .preferences: return "Preferences"
        case .search: return "Search"
        }
    }
    var icon: String {
        switch self {
        case .mySpaces: return "square.stack.3d.up"
        case .shared: return "person.2"
        case .publicSpaces: return "globe"
        case .invites: return "envelope"
        case .keys: return "key"
        case .notes: return "note.text"
        case .inbox: return "tray"
        case .preferences: return "person.text.rectangle"
        case .search: return "magnifyingglass"
        }
    }
}

// Flat "key: value" lines of a small YAML file (space.yaml / review yaml). Display only.
func flatYAML(_ path: String) -> [String: String] {
    guard let s = try? String(contentsOfFile: path, encoding: .utf8) else { return [:] }
    var out: [String: String] = [:]
    for raw in s.split(separator: "\n", omittingEmptySubsequences: false) {
        guard let first = raw.first, first != " ", first != "-", first != "#" else { continue }
        let parts = raw.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { continue }
        var v = parts[1].trimmingCharacters(in: .whitespaces)
        if v.hasPrefix("\"") && v.hasSuffix("\"") && v.count >= 2 { v = String(v.dropFirst().dropLast()) }
        out[parts[0].trimmingCharacters(in: .whitespaces)] = v
    }
    return out
}

func str(_ a: Any?) -> String {
    if let s = a as? String { return s }
    if let n = a as? NSNumber { return n.stringValue }
    return ""
}
func strs(_ a: Any?) -> [String] { (a as? [Any])?.map { str($0) }.filter { !$0.isEmpty } ?? [] }

// MARK: - Store

struct LPParsed {
    var run: LPRun
    var json: Any?
    var spaces: [LPSpace]? = nil
    var packs: [LPPack]? = nil
}


@MainActor
final class LPStore: ObservableObject {
    static let shared = LPStore()

    @Published var section: LPSection = {
        LPSection(rawValue: UserDefaults.standard.string(forKey: "lpSection") ?? "") ?? .mySpaces
    }() { didSet { UserDefaults.standard.set(section.rawValue, forKey: "lpSection") } }
    @Published var query = ""

    @Published var lpLabel = ""
    @Published var lpMissing = false
    @Published var handle: String? = nil
    @Published var registry = ""
    @Published var doctor: [LPDoctorLine] = []

    @Published var spaces: [LPSpace] = []
    @Published var packs: [LPPack] = []
    @Published var sharedSpaces: [LPSpace] = []
    @Published var publicSpaces: [LPSpace] = []
    @Published var publicError: String? = nil
    @Published var registryError: String? = nil
    @Published var invites: [LPInvite] = []
    @Published var invitesError: String? = nil
    @Published var keys: [LPKey] = []
    @Published var keysError: String? = nil

    @Published var loading = false
    @Published var lastRefresh: Date? = nil
    @Published var selectedSpace: String? = nil
    @Published var selectedPack: String? = nil
    @Published var toast: String? = nil
    @Published var busy: Set<String> = []
    /// Set from a logicpacks:// link (?tab=checks); the pack view consumes it.
    @Published var requestedTab: String? = nil
    /// Dev builds only (screenshots / UI tests): ?run=checks presses Run checks once.
    @Published var requestedRunChecks = false

    private var refreshing = false
    private var lastStatus: Date? = nil

    init() {
        // Cached answers from the last run, parsed off the main thread (reading space.yaml files can
        // block, e.g. on a privacy prompt for ~/Desktop), then shown while fresh ones load.
        LP.queue.async {
            var parsed: [(String, LPParsed)] = []
            for n in ["find", "status", "public", "doctor"] {
                guard let t = try? String(contentsOfFile: LP_CACHE_DIR + "/" + n + ".json", encoding: .utf8) else { continue }
                parsed.append((n, LPStore.parse(n, LPRun(status: 0, out: t, err: ""))))
            }
            DispatchQueue.main.async { for (n, p) in parsed { LPStore.shared.apply(n, p, cache: false) } }
        }
    }

    var mySpaces: [LPSpace] {
        spaces.filter { s in handle == nil || s.owner.isEmpty || s.owner == handle || s.owner == "@" + (handle ?? "") }
    }
    var localSharedSpaces: [LPSpace] {
        guard let h = handle else { return [] }
        return spaces.filter { !$0.owner.isEmpty && $0.owner != h && $0.owner != "@" + h }
    }
    var allShared: [LPSpace] {
        var seen = Set<String>(); var out: [LPSpace] = []
        for s in sharedSpaces + localSharedSpaces where !seen.contains(s.id) { seen.insert(s.id); out.append(s) }
        return out
    }
    func packs(in space: String) -> [LPPack] { packs.filter { $0.space == space }.sorted { $0.name < $1.name } }
    func pack(_ id: String?) -> LPPack? { guard let id else { return nil }; return packs.first { $0.id == id } }
    var incomingInvites: [LPInvite] { invites.filter { $0.incoming } }

    func flash(_ s: String) {
        toast = s
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in if self?.toast == s { self?.toast = nil } }
    }

    // MARK: refresh (all lp calls run concurrently, off the main thread)

    func refresh() {
        guard !refreshing else { return }
        refreshing = true; loading = true
        let cmd = LPLocator.locate()
        lpMissing = cmd == nil
        lpLabel = cmd?.label ?? "lp not installed"
        if cmd == nil { refreshing = false; loading = false; return }
        // Each answer is applied as soon as it lands: a slow registry never holds up local spaces.
        let calls: [(String, [String], Double)] = [
            ("find", ["pack", "find", "--json"], 60),
            ("whoami", ["whoami"], 20),
            ("keys", ["keys", "--json"], 30),
            ("packs", ["packs", "--json"], 30),
            ("public", ["spaces", "search", "--json"], 30),
            ("invites", ["invites", "--json"], 30),
            ("doctor", ["doctor", "--json"], 60),
        ]
        // `lp status` lints and scans every space (minutes with many spaces): at most every 10 min.
        if lastStatus == nil || Date().timeIntervalSince(lastStatus!) > 600 {
            lastStatus = Date()
            LP.queue.async {
                let r = LP.runSync(["status", "--json", "--no-fetch"], timeout: 900)
                let p = LPStore.parse("status", r)
                DispatchQueue.main.async { [weak self] in self?.apply("status", p) }
            }
        }
        var left = calls.count
        for (name, args, t) in calls {
            LP.queue.async {
                let r = LP.runSync(args, timeout: t)
                let p = LPStore.parse(name, r)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.apply(name, p)
                    left -= 1
                    if left == 0 { self.refreshing = false; self.loading = false; self.lastRefresh = Date() }
                }
            }
        }
    }

    /// Background half of applying an answer: JSON parsing and any file reads.
    nonisolated static func parse(_ name: String, _ r: LPRun) -> LPParsed {
        var p = LPParsed(run: r, json: r.json)
        guard let j = p.json as? [String: Any] else { return p }
        if name == "status" {
            p.spaces = (j["spaces"] as? [[String: Any]] ?? []).map { space(fromStatus: $0) }
        }
        if name == "find" {
            let packs = (j["packs"] as? [[String: Any]] ?? []).map(pack)
            p.packs = packs
            var seen = Set<String>(); var quick: [LPSpace] = []
            for pk in packs where pk.source == "local" && !seen.contains(pk.space) {
                seen.insert(pk.space)
                if let root = spaceRoot(of: pk.path) { quick.append(space(fromStatus: ["space": pk.space, "path": root])) }
            }
            p.spaces = quick
        }
        return p
    }

    fileprivate func apply(_ name: String, _ p: LPParsed, cache doCache: Bool = true) {
        let r = p.run
        switch name {
        case "whoami":
            guard r.ok else { return }
            for line in r.out.split(separator: "\n") {
                let kv = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard kv.count == 2 else { continue }
                if kv[0] == "handle" { handle = (kv[1] == "-" || kv[1].isEmpty) ? nil : kv[1] }
                if kv[0] == "registry" { registry = kv[1] }
            }
        case "status":
            // lint/scan/git state for every local space; replaces the quick entries from `lp pack find`.
            guard let full = p.spaces else { return }
            var byID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            for f in full { byID[f.id] = f }
            spaces = byID.values.sorted { $0.title.lowercased() < $1.title.lowercased() }
            if doCache { cache("status", r.out) }
        case "find":
            guard let pk = p.packs else { return }
            packs = pk
            if doCache { cache("find", r.out) }
            // Quick space list from the packs' folders, so the window fills in about a second.
            var byID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            for q in p.spaces ?? [] where byID[q.id] == nil { byID[q.id] = q }
            spaces = byID.values.sorted { $0.title.lowercased() < $1.title.lowercased() }
        case "packs":
            if let j = p.json as? [String: Any] {
                registryError = (j["registry_error"] as? String)
                sharedSpaces = (j["shared"] as? [[String: Any]] ?? []).map { Self.space(fromRegistry: $0) }
            } else { registryError = r.message }
        case "public":
            if let j = p.json as? [String: Any] {
                // `lp spaces search` also lists local spaces (source: local); Public = what the registry
                // lists publicly (public-approved after review).
                publicSpaces = (j["spaces"] as? [[String: Any]] ?? [])
                    .filter { str($0["source"]) != "local" || str($0["visibility"]) == "public-approved" }
                    .map { Self.space(fromRegistry: $0) }
                publicError = j["registry_error"] as? String
                if doCache { cache("public", r.out) }
            } else { publicError = r.message }
        case "invites":
            if let j = p.json as? [String: Any] {
                invitesError = nil
                let inc = (j["incoming"] as? [[String: Any]] ?? []).map { Self.invite($0, incoming: true) }
                let out = (j["outgoing"] as? [[String: Any]] ?? []).map { Self.invite($0, incoming: false) }
                invites = inc + out
            } else { invites = []; invitesError = r.message }
        case "keys":
            if let j = p.json as? [String: Any] {
                keysError = nil
                keys = (j["keys"] as? [[String: Any]] ?? []).map(Self.key)
            } else { keysError = r.message }
        case "doctor":
            if let j = p.json as? [String: Any] {
                doctor = (j["checks"] as? [[String: Any]] ?? []).map {
                    LPDoctorLine(check: str($0["check"]), ok: ($0["ok"] as? Bool) ?? false, detail: str($0["detail"]))
                }
                if doCache { cache("doctor", r.out) }
            }
        default: break
        }
    }

    // MARK: JSON → models

    nonisolated static func space(fromStatus d: [String: Any]) -> LPSpace {
        let path = str(d["path"])
        let y = flatYAML(path + "/space.yaml")
        let lint = d["lint"] as? [String: Any]
        let id = !str(d["space"]).isEmpty ? str(d["space"]) : (y["id"] ?? (path as NSString).lastPathComponent)
        let cat = y["category"] ?? "other"
        return LPSpace(id: id, title: y["title"] ?? id, category: cat, categoryTitle: y["category_title"] ?? cat.capitalized,
                       visibility: y["visibility"] ?? "private", owner: (y["owner"] ?? "").replacingOccurrences(of: "@", with: ""),
                       description: y["description"] ?? "", path: path,
                       lintOK: lint?["ok"] as? Bool, lintErrors: (lint?["errors"] as? Int) ?? 0,
                       secrets: (d["secrets"] as? Int) ?? 0,
                       dirty: ((d["dirty_packs"] as? [Any])?.count ?? 0) + ((d["dirty_other"] as? [Any])?.count ?? 0),
                       ahead: (d["ahead"] as? Int) ?? 0, behind: (d["behind"] as? Int) ?? 0,
                       publicCandidate: ["true", "yes"].contains((y["public_candidate"] ?? "").lowercased()),
                       source: "local")
    }
    nonisolated static func spaceRoot(of packPath: String?) -> String? {
        guard var dir = packPath else { return nil }
        for _ in 0..<6 {
            dir = (dir as NSString).deletingLastPathComponent
            if dir.count <= 1 { return nil }
            if FileManager.default.fileExists(atPath: dir + "/space.yaml") { return dir }
        }
        return nil
    }
    nonisolated static func space(fromRegistry d: [String: Any]) -> LPSpace {
        let id = !str(d["space"]).isEmpty ? str(d["space"]) : str(d["id"])
        let cat = str(d["category"]).isEmpty ? "other" : str(d["category"])
        let packsList: [String] = (d["packs"] as? [Any])?.map { p in
            if let s = p as? String { return s }
            if let m = p as? [String: Any] { return str(m["name"]) }
            return ""
        }.filter { !$0.isEmpty } ?? []
        return LPSpace(id: id, title: str(d["title"]).isEmpty ? id : str(d["title"]), category: cat,
                       categoryTitle: str(d["category_title"]).isEmpty ? cat.capitalized : str(d["category_title"]),
                       visibility: str(d["visibility"]).isEmpty ? "public-approved" : str(d["visibility"]),
                       owner: str(d["owner"]), description: str(d["description"]), path: nil,
                       lintOK: nil, lintErrors: 0, secrets: 0, dirty: 0, ahead: 0, behind: 0, publicCandidate: false,
                       source: "registry", role: str(d["role"]), registryPacks: packsList)
    }
    nonisolated static func pack(_ d: [String: Any]) -> LPPack {
        LPPack(space: str(d["space"]), name: str(d["name"]), category: str(d["category"]), summary: str(d["summary"]),
               version: str(d["version"]), env: strs(d["env"]), tools: strs(d["tools"]),
               path: (d["path"] as? String).flatMap { $0.isEmpty ? nil : $0 }, source: str(d["source"]))
    }
    nonisolated static func key(_ d: [String: Any]) -> LPKey {
        LPKey(name: str(d["name"]), masked: str(d["masked"]), via: str(d["via"]).isEmpty ? "own" : str(d["via"]),
              usable: (d["usable"] as? Bool) ?? false, hosts: strs(d["hosts"]), packs: strs(d["packs"]),
              status: str(d["status"]), provider: str(d["provider"]), grants: (d["grants"] as? Int) ?? 0)
    }
    nonisolated static func invite(_ d: [String: Any], incoming: Bool) -> LPInvite {
        LPInvite(id: str(d["id"]), who: incoming ? str(d["sender"]) : str(d["recipient"]), kind: str(d["kind"]),
                 target: str(d["target"]), role: str(d["role"]), status: str(d["status"]).isEmpty ? "pending" : str(d["status"]),
                 created: (d["created"] as? Double) ?? Double((d["created"] as? Int) ?? 0), incoming: incoming)
    }

    // MARK: cache (instant window on launch; refreshed right after)

    private func cache(_ name: String, _ text: String) {
        try? text.write(toFile: LP_CACHE_DIR + "/" + name + ".json", atomically: true, encoding: .utf8)
    }
    // MARK: actions

    func run(_ label: String, _ args: [String], timeout: Double = 120, refreshAfter: Bool = true,
             _ done: ((LPRun) -> Void)? = nil) {
        busy.insert(label)
        LP.run(args, timeout: timeout) { [weak self] r in
            guard let self else { return }
            self.busy.remove(label)
            if let done { done(r) } else { self.flash(r.ok ? "Done: \(label)" : "\(label) failed: \(r.message)") }
            if refreshAfter { self.refresh() }
        }
    }

    func acceptInvite(_ i: LPInvite) { run("Accept \(i.target)", ["invite", "accept", i.id]) { [weak self] r in self?.flash(r.ok ? r.message : "Accept failed: \(r.message)") } }
    func rejectInvite(_ i: LPInvite) { run("Reject \(i.target)", ["invite", "reject", i.id]) }
    func cancelInvite(_ i: LPInvite) { run("Cancel \(i.target)", ["invite", "cancel", i.id]) }
    func revokeKey(_ k: LPKey) { run("Revoke \(k.name)", ["revoke", k.name]) }
    func killKey(_ k: LPKey) { run("Kill \(k.name)", ["key", "kill", k.name]) }
    func login(handle h: String) {
        let clean = h.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        guard !clean.isEmpty else { return }
        run("Sign in", ["login", "--handle", clean], timeout: 60) { [weak self] r in
            self?.flash(r.ok ? "Signed in as @\(clean)" : "Sign in failed: \(r.message)")
        }
    }
}

// MARK: - Pack detail (loaded when a pack is opened)

struct LPCheckDef: Identifiable, Hashable { var id: String { name }; let name: String; let run: String; let description: String }
struct LPCheckResult: Identifiable, Hashable { var id: String { name }; let name: String; let ok: Bool; let why: String; let tail: String; let secs: Double }
struct LPReview: Identifiable, Hashable { var id: String { file }; let file: String; let version: String; let reviewer: String; let verdict: String; let notes: String; let date: String }
struct LPRoute: Identifiable, Hashable { let id: String; let cost: String; let ready: Bool; let missing: [String]; let run: String }

struct LPPackDetail {
    var path: String = ""
    var spec: String = ""
    var meta: [String: String] = [:]
    var routes: [LPRoute] = []
    var chosenRoute: String = ""
    var routeSummary: String = ""
    var envReady: [(String, String)] = []
    var files: [String] = []
    var checks: [LPCheckDef] = []
    var lastResult: [String: Any]? = nil
    var lastVersion: String = ""
    var runResults: [LPCheckResult] = []
    var changelog: String = ""
    var reviews: [LPReview] = []
    var testedWith: [String] = []
    var error: String? = nil
}

enum LPPackLoader {
    static func load(_ pack: LPPack) -> LPPackDetail {
        var d = LPPackDetail()
        let use = LP.runSync(["pack", "use", pack.path ?? pack.id, "--json"], timeout: 60)
        if let j = use.json as? [String: Any] {
            d.path = str(j["path"])
            d.spec = str(j["spec"])
            if let p = j["pack"] as? [String: Any] {
                for k in ["version", "category", "summary", "license", "rights", "status"] { d.meta[k] = str(p[k]) }
                d.testedWith = strs(p["tested_with"])
            }
            d.routes = (j["routes"] as? [[String: Any]] ?? []).map {
                LPRoute(id: str($0["id"]), cost: str($0["cost"]), ready: ($0["ready"] as? Bool) ?? false,
                        missing: strs($0["missing"]), run: str($0["run"]))
            }
            d.chosenRoute = str(j["route"])
            d.routeSummary = str(j["route_summary"])
            if let env = j["env"] as? [String: Any] {
                d.envReady = env.keys.sorted().map { k in
                    let v = env[k]
                    if let m = v as? [String: Any] { return (k, str(m["status"]).isEmpty ? str(m["state"]) : str(m["status"])) }
                    return (k, str(v))
                }
            }
        } else {
            d.error = use.message.isEmpty ? "lp pack use gave no output" : use.message
        }
        if d.path.isEmpty, let p = pack.path { d.path = p }
        guard !d.path.isEmpty else { return d }
        let fm = FileManager.default
        if d.spec.isEmpty { d.spec = (try? String(contentsOfFile: d.path + "/spec/SPEC.md", encoding: .utf8)) ?? "" }
        // code files (relative paths), small trees only
        if let en = fm.enumerator(atPath: d.path + "/code") {
            var files: [String] = []
            while let f = en.nextObject() as? String {
                if f.hasPrefix(".") || f.contains("/.") || f.contains("node_modules") || f.contains("_shots") { continue }
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: d.path + "/code/" + f, isDirectory: &isDir), !isDir.boolValue { files.append(f) }
                if files.count >= 300 { break }
            }
            d.files = files.sorted()
        }
        d.checks = parseChecks(d.path + "/outcome/checks.yaml")
        if let data = fm.contents(atPath: d.path + "/outcome/results.json"),
           let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let v = d.meta["version"] ?? pack.version
            if let r = j[v] as? [String: Any] { d.lastResult = r; d.lastVersion = v }
            else if let k = j.keys.sorted(by: { vcmp($0, $1) }).last, let r = j[k] as? [String: Any] { d.lastResult = r; d.lastVersion = k }
        }
        d.changelog = (try? String(contentsOfFile: d.path + "/CHANGELOG.md", encoding: .utf8)) ?? ""
        if let rv = try? fm.contentsOfDirectory(atPath: d.path + "/outcome/reviews") {
            d.reviews = rv.filter { $0.hasSuffix(".yaml") || $0.hasSuffix(".yml") }.sorted().reversed().map { f in
                let y = flatYAML(d.path + "/outcome/reviews/" + f)
                return LPReview(file: f, version: y["version"] ?? "", reviewer: y["reviewer"] ?? y["by"] ?? "",
                                verdict: y["verdict"] ?? "", notes: y["notes"] ?? "", date: y["date"] ?? y["at"] ?? "")
            }
        }
        return d
    }

    static func vcmp(_ a: String, _ b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x < y }
        }
        return false
    }

    /// checks.yaml → names, commands, descriptions (display only; lp runs them).
    static func parseChecks(_ path: String) -> [LPCheckDef] {
        guard let s = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
        var out: [LPCheckDef] = []
        var cur: [String: String]? = nil
        var inChecks = false
        func flush() { if let c = cur, let n = c["name"] { out.append(LPCheckDef(name: n, run: c["run"] ?? "", description: c["description"] ?? "")) }; cur = nil }
        for raw in s.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(raw)
            if !line.hasPrefix(" ") && !line.hasPrefix("-") && line.contains(":") {
                flush(); inChecks = line.hasPrefix("checks:"); continue
            }
            guard inChecks else { continue }
            let t = line.trimmingCharacters(in: .whitespaces)
            var body = t
            if t.hasPrefix("- ") { flush(); cur = [:]; body = String(t.dropFirst(2)) }
            let kv = body.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if kv.count == 2, cur != nil, ["name", "run", "description"].contains(kv[0]) {
                var v = kv[1]
                if v.count >= 2, v.hasPrefix("\""), v.hasSuffix("\"") { v = String(v.dropFirst().dropLast()).replacingOccurrences(of: "\\\"", with: "\"") }
                else if v.count >= 2, v.hasPrefix("'"), v.hasSuffix("'") { v = String(v.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'") }
                cur?[kv[0]] = v
            }
        }
        flush()
        return out
    }
}

// MARK: - Opening things outside the app

enum LPOpen {
    /// Open a Terminal window in `dir` running `cmd` (OpenCode / Claude Code / Codex). Uses a
    /// .command file so no Automation permission is needed.
    static func agent(_ agent: String, in dir: String) {
        let bins: [String: [String]] = [
            "opencode": ["opencode"], "claude": ["claude"], "codex": ["codex"],
        ]
        let cmd = bins[agent]?.first ?? agent
        let script = """
        #!/bin/zsh -l
        cd \(shq(dir)) || exit 1
        export PATH="$HOME/.logicpacks/bin:$HOME/.opencode/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
        if ! command -v \(cmd) >/dev/null 2>&1; then
          echo "\(cmd) is not installed."
          case "\(cmd)" in
            opencode) echo "Install it: curl -fsSL https://opencode.ai/install | bash" ;;
            claude) echo "Install it: npm install -g @anthropic-ai/claude-code" ;;
            codex) echo "Install it: npm install -g @openai/codex" ;;
          esac
          exec zsh -l
        fi
        echo "LogicPacks: \(cmd) in $(pwd)"
        \(cmd)
        exec zsh -l
        """
        let f = NSTemporaryDirectory() + "logicpacks-\(agent)-\(Int(Date().timeIntervalSince1970)).command"
        try? script.write(toFile: f, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: f)
        NSWorkspace.shared.open(URL(fileURLWithPath: f))
    }

    /// Open a folder in the person's editor: VS Code / Cursor / Zed when installed, else Finder.
    static func editor(_ dir: String) {
        let ids = (UserDefaults.standard.string(forKey: "editorBundleID").map { [$0] } ?? []) +
            ["com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed", "com.sublimetext.4"]
        for id in ids {
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                let cfg = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.open([URL(fileURLWithPath: dir)], withApplicationAt: app, configuration: cfg)
                return
            }
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: dir))
    }

    static func shq(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
}
