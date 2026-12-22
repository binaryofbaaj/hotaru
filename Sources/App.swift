import Foundation

typealias RGB = (Double, Double, Double)

// ---------------------------------------------------------------- the riverbank, in pixels (two per cell)

struct Firefly {
    var item: Waiting
    var home: (Double, Double)   // where it likes to hover, in 0…1 of the view
    var seed: Int
    var shown: Double = 0        // fades in when it arrives, out when it's done
    var leaving = false
}

private func ago(_ t: Double, now: Double) -> String {
    let s = now - t
    switch s {
    case ..<3600: return "\(max(1, Int(s / 60))) min"
    case ..<86400: return "\(Int(s / 3600)) h"
    default: return "\(Int(s / 86400)) d"
    }
}

private func compose(w: Int, h: Int, flies: [Firefly], selected: Int?, now: Double, wall: Double, live: Bool, demo: Bool) -> Canvas {
    let listRows = min(8, max(1, flies.filter { !$0.leaving }.count)) + 3
    let rows = max(8, h - listRows), pw = w, ph = rows * 2
    var px = [RGB](repeating: (0, 0, 0), count: pw * ph)
    let river = Double(ph) * 0.64, bank = Double(ph) * 0.86

    // sky, far hills, near trees, the river and its banks
    for y in 0..<ph { for x in 0..<pw {
        let fx = Double(x), fy = Double(y)
        var col: RGB = mix3((4, 6, 16), (18, 22, 44), pow(fy / river, 1.6))
        let hill = river - 10 - fbm(fx / 40, 0, 3, octaves: 3) * 18
        let trees = river - 2 - fbm(fx / 9, 1, 8, octaves: 3) * 14 * (0.5 + 0.5 * sin(fx / 37))
        if fy > hill { col = mix3((16, 22, 40), (11, 15, 28), (fy - hill) / 20) }
        if fy > trees { col = (6, 9, 14) }
        if fy >= river && fy < bank { // water: the sky above, mirrored and darkened, with slow ripples
            let mirror = 2 * river - fy + sin(fx / 3 + now * 0.8 + fy) * 0.6
            col = mix3((5, 8, 18), (16, 22, 40), max(0, pow(mirror / river, 1.6)))
            if hash(x / 3, y, Int(now * 0.7)) > 0.985 { col = (34, 44, 70) } // glints
        }
        if fy >= bank { col = mix3((8, 12, 10), (3, 5, 4), (fy - bank) / (Double(ph) - bank)) }
        px[y * pw + x] = col
    }}
    // a few stars
    for k in 0..<(pw / 6) {
        let x = Int(hash(k, 1, 31) * Double(pw)), y = Int(hash(k, 2, 31) * river * 0.6)
        let tw = 0.5 + 0.5 * sin(now * (0.5 + hash(k, 3, 31)) + Double(k))
        px[y * pw + x] = mix3(px[y * pw + x], (170, 178, 210), 0.15 + 0.3 * tw)
    }
    // reeds along the near bank, swaying
    for x in 0..<pw where hash(x, 0, 12) > 0.55 && fbm(Double(x) / 14, 0, 13) > 0.42 {
        let tall = (3 + hash(x, 1, 12) * Double(ph) * 0.2) * fbm(Double(x) / 10, 1, 14)
        let lean = (hash(x, 2, 12) - 0.5) * 3 + sin(now * 0.5 + Double(x) * 0.13) * 0.8
        for k in 0..<Int(tall) {
            let f = Double(k) / max(1, tall)
            let y = Int(bank) + 3 - k, xx = x + Int((lean * f * f).rounded())
            if y >= 0, y < ph, xx >= 0, xx < pw { px[y * pw + xx] = mix3((10, 18, 12), (20, 34, 22), f) }
        }
        if hash(x, 3, 12) > 0.75 && tall > 6 { // a cattail head
            let y = Int(bank) + 3 - Int(tall), xx = x + Int(lean.rounded())
            for dy in 0..<2 where y + dy >= 0 && y + dy < ph && xx >= 0 && xx < pw { px[(y + dy) * pw + xx] = (30, 22, 14) }
        }
    }

    // the fireflies: a soft green-gold glow that slowly pulses, each to its own rhythm
    for (i, f) in flies.enumerated() where f.shown > 0.01 {
        let s = Double(f.seed)
        let x = (f.home.0 + 0.05 * sin(now * 0.21 + s) + 0.03 * fbm(now * 0.15, s, 5)) * Double(pw)
        let y = (f.home.1 + 0.05 * sin(now * 0.17 + s * 1.7)) * river
        // a Genji firefly flashes about every two to four seconds; older things glow brighter
        let period = 2.2 + hash(f.seed, 1, 9) * 1.8
        let flash = pow(max(0, sin((now / period + s) * .pi)), 3)
        let age = max(0, min(1, (wall - f.item.since) / (86400 * 5)))
        let isSelected = selected == i
        let bright = f.shown * (0.25 + 0.75 * flash) * (0.7 + 0.3 * age) * (isSelected ? 1.4 : 1)
        let glow: RGB = isSelected ? (255, 236, 140) : (190, 255, 110)
        let sigma = 2.6 + age * 1.6 + (isSelected ? 1.4 : 0), radius = sigma * 3
        func light(_ cx: Double, _ cy: Double, _ b: Double, _ stretch: Double) {
            for yy in Int(cy - radius)...Int(cy + radius) { for xx in Int(cx - radius * stretch)...Int(cx + radius * stretch) {
                guard xx >= 0, yy >= 0, xx < pw, yy < ph else { continue }
                let d2 = pow((Double(xx) + 0.5 - cx) / stretch, 2) + pow(Double(yy) + 0.5 - cy, 2)
                // a small bright heart and a wide faint halo
                let a = b * (exp(-d2 / 1.4) * 0.9 + exp(-d2 / (2 * sigma * sigma)) * 0.32)
                guard a > 0.01 else { continue }
                let p = px[yy * pw + xx]
                px[yy * pw + xx] = (min(255, p.0 + glow.0 * a), min(255, p.1 + glow.1 * a), min(255, p.2 + glow.2 * a))
            }}
        }
        light(x, y, bright, 1)
        // its reflection, smeared on the water
        let ry = 2 * river - y + (river - y) * 0.3
        if ry < bank { light(x, ry, bright * 0.5, 2.4) }
    }

    var c = Canvas(w, h)
    for y in 0..<rows { for x in 0..<w {
        let top = px[(y * 2) * pw + x], bottom = px[(y * 2 + 1) * pw + x]
        c.sky(x, y, bottom)
        c.put(x, y, "▀", r: top.0, g: top.1, b: top.2, fallback: xterm(top, x, y * 2))
    }}

    // ---------------------------------------------------------------- the list
    let present = flies.enumerated().filter { !$0.element.leaving }
    var y = rows + 1
    if present.isEmpty {
        c.text(2, y, "no fireflies tonight. nothing is waiting for you.", 108)
    } else {
        for (n, (i, f)) in present.prefix(listRows - 3).enumerated() {
            let sel = selected == i
            let mark: String
            switch f.item.kind { case .repo: mark = "◇"; case .todo(let k): mark = "\(k)" }
            var line = "\(sel ? "✦" : "·") \(mark)  \(f.item.title)"
            let tail = "\(f.item.detail.isEmpty ? "" : f.item.detail + " · ")\(ago(f.item.since, now: wall))"
            let room = w - 6 - tail.count
            if Canvas.width(line) > room { line = String(line.prefix(max(4, room - 1))) + "…" }
            c.text(2, y + n, line, sel ? 229 : 151)
            if room > 10 { c.text(w - tail.count - 2, y + n, tail, sel ? 187 : 242) }
        }
        if present.count > listRows - 3 { c.text(2, h - 2, "  … and \(present.count - (listRows - 3)) more", 242) }
    }
    let count = present.count
    let header = "蛍 hotaru · \(count == 0 ? "a quiet night" : "\(count) firefl\(count == 1 ? "y" : "ies")")"
    c.text(2, h - 1, header, 245)
    if live {
        let keys = "↑↓ choose · d done · q quit"
        if Canvas.width(header) + keys.count + 6 < w { c.text(w - keys.count - 2, h - 1, keys, 239) }
    }
    _ = demo
    return c
}

// ---------------------------------------------------------------- keeping the fireflies in step with what's waiting

private func settle(_ flies: inout [Firefly], with items: [Waiting]) {
    for i in flies.indices { flies[i].leaving = !items.contains { $0.key == flies[i].item.key } }
    for item in items {
        if let i = flies.firstIndex(where: { $0.item.key == item.key }) { flies[i].item = item; flies[i].leaving = false; continue }
        var seed = 0
        for b in item.key.utf8 { seed = (seed &* 31 &+ Int(b)) & 0xFFFFFF }
        let home = (0.06 + 0.88 * hash(seed, 1, 3), 0.18 + 0.68 * hash(seed, 2, 3))
        flies.append(Firefly(item: item, home: home, seed: seed))
    }
}

@main struct Hotaru {
    static let usage = """
    hotaru: fireflies over a night river, one for each thing waiting for you.

      hotaru                     Watch them (↑↓ choose, d done for a note, q quit)
      hotaru add "water the basil"
      hotaru done 2              Let note 2 fly off
      hotaru list                Everything that's waiting, as text
      hotaru --line              One line: ✦ 5 fireflies (3 repos, 2 notes)
      hotaru watch ~/code        Look for repos here (instead of ~/Projects, ~/Developer, ~/code, …)
      hotaru watch --usual       Go back to the usual places
      hotaru --once              Print once and exit

    A repo is waiting when it has changes not committed, or commits not pushed.
    """

    static func main() {
        var args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--help") || args.contains("-h") { print(usage); return }
        var settings = Settings.load()
        let now0 = Date().timeIntervalSince1970

        switch args.first {
        case "add":
            let text = args.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { fail("What should the firefly carry? hotaru add \"water the basil\"") }
            settings.todos.append(Todo(text: text, added: now0))
            save(settings); print("✦ a new firefly: \(text)"); return
        case "done":
            guard args.count == 2, let n = Int(args[1]), n >= 1, n <= settings.todos.count else {
                fail(settings.todos.isEmpty ? "There are no notes." : "Use hotaru done N, with N from 1 to \(settings.todos.count) (see hotaru list).")
            }
            let t = settings.todos.remove(at: n - 1)
            save(settings); print("the firefly for \"\(t.text)\" drifts off into the dark"); return
        case "watch":
            let rest = Array(args.dropFirst())
            if rest == ["--usual"] { settings.roots = nil; save(settings); print("Looking in the usual places again."); return }
            guard !rest.isEmpty else { fail("hotaru watch DIR [DIR…]") }
            let dirs = rest.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath).standardizedFileURL.path }
            for d in dirs where !FileManager.default.fileExists(atPath: d) { fail("No such folder: \(d)") }
            settings.roots = dirs; save(settings)
            print("Looking for repos in " + dirs.map(Settings.pretty).joined(separator: ", ")); return
        case "list":
            let items = Look.everything(settings)
            let slow = Look.slowRepos(under: settings.searchRoots)
            defer {
                if !slow.isEmpty {
                    let names = slow.prefix(5).map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
                    print("\n(\(slow.count) repo\(slow.count == 1 ? "" : "s") didn't answer in time and will be looked at again in a few hours: "
                          + names + (slow.count > 5 ? ", …" : "") + ")")
                }
            }
            if items.isEmpty { print("Nothing is waiting. A quiet night."); return }
            for i in items {
                switch i.kind {
                case .repo: print("◇  \(i.title)  ·  \(i.detail)  ·  \(Settings.pretty(i.key))")
                case .todo(let k): print("\(k)  \(i.title)  ·  \(ago(i.since, now: now0))")
                }
            }
            return
        default: break
        }
        let demo = args.contains("--demo"), once = args.contains("--once"), line = args.contains("--line")
        args.removeAll { $0 == "--demo" || $0 == "--once" || $0 == "--line" }
        guard args.isEmpty else { fail(usage) }

        let gather = { demo ? Look.demo() : Look.everything(Settings.load()) }
        let env = ProcessInfo.processInfo.environment
        let tty = isatty(STDOUT_FILENO) == 1
        let watching = !once && !line && tty && isatty(STDIN_FILENO) == 1
        var items = watching && !demo ? [] : gather() // the live view opens at once and looks in the background
        if line {
            let repos = items.filter { if case .repo = $0.kind { true } else { false } }.count, notes = items.count - repos
            print(items.isEmpty ? "✦ no fireflies" : "✦ \(items.count) firefl\(items.count == 1 ? "y" : "ies") (\(repos) repo\(repos == 1 ? "" : "s"), \(notes) note\(notes == 1 ? "" : "s"))")
            return
        }
        var flies: [Firefly] = []
        settle(&flies, with: items)
        for i in flies.indices { flies[i].shown = 1 }

        let color = env["NO_COLOR"] == nil && (tty || env["FORCE_COLOR"] != nil)
        if !watching {
            var (w, h) = tty ? terminalSize() : (100, 30)
            if let c = env["COLUMNS"].flatMap(Int.init), let l = env["LINES"].flatMap(Int.init) { (w, h) = (c, l) }
            // a moment when most of them are lit
            let t = env["HOTARU_T"].flatMap(Double.init) ?? 1000.6
            print(compose(w: w, h: h - 1, flies: flies, selected: nil, now: t, wall: now0, live: false, demo: demo).render(color: color))
            return
        }
        signal(SIGINT) { _ in quitFlag = 1 }
        signal(SIGTERM) { _ in quitFlag = 1 }
        signal(SIGHUP) { _ in quitFlag = 1 }
        let terminal = Terminal()
        terminal.open()
        defer { terminal.close() }
        var size = (0, 0), selected: Int? = nil, last = Date().timeIntervalSince1970
        var fresh: [Waiting]? = nil
        let lock = NSLock()
        let looker = Thread { // look again every 30 seconds, off the drawing thread
            while quitFlag == 0 {
                let found = gather()
                lock.lock(); fresh = found; lock.unlock()
                for _ in 0..<300 where quitFlag == 0 { usleep(100_000) }
            }
        }
        looker.start()
        while quitFlag == 0 {
            let now = Date().timeIntervalSince1970, dt = now - last
            last = now
            let present = flies.indices.filter { !flies[$0].leaving }
            for key in terminal.keys() {
                switch key {
                case 113, 81, 3: quitFlag = 1
                case 107, 60: // up (↑, k or ←)
                    if let s = selected, let k = present.firstIndex(of: s), k > 0 { selected = present[k - 1] } else { selected = present.last }
                case 106, 62: // down (↓, j or →)
                    if let s = selected, let k = present.firstIndex(of: s), k + 1 < present.count { selected = present[k + 1] } else { selected = present.first }
                case 100, 68: // done: only notes can be let go from here
                    if !demo, let s = selected, case .todo(let n) = flies[s].item.kind {
                        var st = Settings.load()
                        if n - 1 < st.todos.count, st.todos[n - 1].text == flies[s].item.title { st.todos.remove(at: n - 1); save(st) }
                        items = gather(); settle(&flies, with: items); selected = nil
                    }
                default: break
                }
            }
            lock.lock()
            if let f = fresh { items = f; fresh = nil; settle(&flies, with: items) }
            lock.unlock()
            for i in flies.indices { flies[i].shown = max(0, min(1, flies[i].shown + (flies[i].leaving ? -dt * 0.4 : dt * 0.5))) }
            let before = flies.count
            flies.removeAll { $0.leaving && $0.shown <= 0 }
            if flies.count != before { selected = nil }
            let s = terminalSize()
            let clear = s != size ? "\u{1b}[2J" : ""
            size = s
            write(clear + "\u{1b}[H" + compose(w: s.0, h: s.1, flies: flies, selected: selected, now: now, wall: now, live: true, demo: demo).render(color: color))
            usleep(70_000)
        }
    }

    static func save(_ s: Settings) {
        do { try s.save() } catch { fail("Couldn't save to \(Settings.pretty(Settings.file.path)): \(error.localizedDescription)") }
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("hotaru: \(message)\n".utf8))
        exit(1)
    }
}
