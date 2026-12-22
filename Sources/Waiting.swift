import Foundation

// The things that are waiting for you: repos with work not yet committed or pushed, and notes you've left yourself.

struct Todo: Codable { var text: String, added: Double }

struct Settings: Codable {
    var roots: [String]?      // where to look for repos; nil means the usual places
    var todos: [Todo] = []

    static var homePath: String { ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory() }
    private static var home: String { homePath }
    static var file: URL { URL(fileURLWithPath: home).appendingPathComponent(".config/hotaru/settings.json") }
    static let usual = ["Projects", "Developer", "code", "src", "dev", "repos", "work", "Desktop", "Documents/GitHub"]

    static func load() -> Settings {
        guard let data = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Settings.self, from: data) else { return Settings() }
        return s
    }

    func save() throws {
        try FileManager.default.createDirectory(at: Settings.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Settings.file)
    }

    var searchRoots: [String] {
        (roots ?? Settings.usual.map { Settings.home + "/" + $0 }).filter { FileManager.default.fileExists(atPath: $0) }
    }

    static func pretty(_ path: String) -> String {
        path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }
}

struct Waiting: Equatable {
    enum Kind: Equatable { case repo(changed: Int, ahead: Int), todo(Int) }
    var kind: Kind
    var title: String
    var since: Double          // how long it's been waiting
    var key: String            // stays the same while it waits, so its firefly does too

    var detail: String {
        switch kind {
        case .repo(let changed, let ahead):
            var parts: [String] = []
            if changed > 0 { parts.append("\(changed) changed file\(changed == 1 ? "" : "s")") }
            if ahead > 0 { parts.append("\(ahead) commit\(ahead == 1 ? "" : "s") not pushed") }
            return parts.joined(separator: ", ")
        case .todo: return "note"
        }
    }
}

enum Look {
    private static let gitPath = Console.find("git")
    private static func run(_ args: [String], in dir: String) -> String? {
        let p = Process()
        guard let git = gitPath else { return nil }
        p.executableURL = URL(fileURLWithPath: git)
        p.arguments = ["-C", dir] + args
        let out = Pipe()
        p.standardOutput = out; p.standardError = FileHandle.nullDevice
        #if os(Windows)
        var env = ProcessInfo.processInfo.environment; env["GIT_OPTIONAL_LOCKS"] = "0"
        p.environment = env
        #else
        p.environment = ["GIT_OPTIONAL_LOCKS": "0", "HOME": ProcessInfo.processInfo.environment["HOME"] ?? "", "PATH": "/usr/bin:/bin"]
        #endif
        guard (try? p.run()) != nil else { return nil }
        // Some repos answer slowly (huge ones, or files still in the cloud): give each a few seconds, then move on.
        var data = Data()
        let done = DispatchSemaphore(value: 0)
        DispatchQueue.global().async { data = out.fileHandleForReading.readDataToEndOfFile(); done.signal() }
        if done.wait(timeout: .now() + 3) == .timedOut {
            p.terminate()
            #if !os(Windows)
            kill(p.processIdentifier, SIGKILL)
            #endif
            _ = done.wait(timeout: .now() + 1)
            return nil
        }
        p.waitUntilExit()
        return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }

    // Repos up to three folders deep under each root (not inside other repos, not in hidden or dependency folders).
    static func repos(under roots: [String]) -> [String] {
        let fm = FileManager.default
        var found: [String] = []
        func walk(_ dir: String, depth: Int) {
            if fm.fileExists(atPath: dir + "/.git") { found.append(dir); return }
            guard depth < 3, let items = try? fm.contentsOfDirectory(atPath: dir) else { return }
            for item in items where !item.hasPrefix(".") && !["node_modules", "Library", "build", "dist", "target", "vendor", "Pods"].contains(item) {
                var isDir: ObjCBool = false
                let path = dir + "/" + item
                if fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue { walk(path, depth: depth + 1) }
            }
        }
        for r in roots { walk(r, depth: 0) }
        return Array(Set(found)).sorted()
    }

    // Repos that didn't answer in time are left alone for a while, so every look stays quick.
    private static var slowFile: URL {
        Console.cacheDirectory("hotaru").appendingPathComponent("slow.json")
    }
    static func slowRepos() -> [String: Double] {
        (try? JSONDecoder().decode([String: Double].self, from: Data(contentsOf: slowFile))) ?? [:]
    }
    static func slowRepos(under roots: [String]) -> [String] {
        slowRepos().keys.filter { r in roots.contains { r.hasPrefix($0 + "/") || r == $0 } }.sorted()
    }

    static func everything(_ settings: Settings) -> [Waiting] {
        let fm = FileManager.default
        let now = Date().timeIntervalSince1970
        var slow = slowRepos().filter { now - $0.value < 6 * 3600 }
        let all = repos(under: settings.searchRoots).filter { slow[$0] == nil }
        var statuses = [String?](repeating: nil, count: all.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: all.count) { i in
            let s = run(["status", "--porcelain=v1", "--branch"], in: all[i])
            lock.lock(); statuses[i] = s; lock.unlock()
        }
        for (i, repo) in all.enumerated() where statuses[i] == nil { slow[repo] = now }
        try? fm.createDirectory(at: slowFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(slow).write(to: slowFile)

        var out: [Waiting] = []
        for (i, repo) in all.enumerated() {
            guard let status = statuses[i] else { continue }
            let lines = status.split(separator: "\n")
            let changed = lines.filter { !$0.hasPrefix("##") }.count
            var ahead = 0
            if let head = lines.first(where: { $0.hasPrefix("##") }), let r = head.range(of: "ahead ") {
                ahead = Int(head[r.upperBound...].prefix { $0.isNumber }) ?? 0
            }
            guard changed > 0 || ahead > 0 else { continue }
            // waiting since: the oldest change it has, roughly, or the last commit if only unpushed
            var since = Date().timeIntervalSince1970
            if let attrs = try? fm.attributesOfItem(atPath: repo + "/.git/index"), let m = attrs[.modificationDate] as? Date { since = m.timeIntervalSince1970 }
            out.append(Waiting(kind: .repo(changed: changed, ahead: ahead), title: (repo as NSString).lastPathComponent, since: since, key: repo))
        }
        for (i, t) in settings.todos.enumerated() {
            out.append(Waiting(kind: .todo(i + 1), title: t.text, since: t.added, key: "todo:" + t.text))
        }
        return out
    }

    // For pictures: a made-up evening's worth of loose ends.
    static func demo() -> [Waiting] {
        let now = Date().timeIntervalSince1970
        return [Waiting(kind: .repo(changed: 4, ahead: 0), title: "garden-planner", since: now - 3600 * 5, key: "a"),
                Waiting(kind: .repo(changed: 0, ahead: 2), title: "dotfiles", since: now - 86400 * 2, key: "b"),
                Waiting(kind: .repo(changed: 12, ahead: 1), title: "recipe-box", since: now - 86400 * 6, key: "c"),
                Waiting(kind: .todo(1), title: "reply to Aiko about the weekend", since: now - 3600 * 20, key: "d"),
                Waiting(kind: .todo(2), title: "water the basil", since: now - 3600 * 2, key: "e"),
                Waiting(kind: .todo(3), title: "return the library books", since: now - 86400 * 4, key: "f")]
    }
}
