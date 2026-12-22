// Qué archivos cambia un comando de terminal. Antes de cada comando se guarda cómo está el proyecto
// (en APFS, copias que no ocupan) y al acabar se compara. Todo se queda en este Mac y se borra al cerrar la sesión.
import Foundation

struct Mirror {
    struct Stamp { var t: Int64, size: Int64, copy: Int }
    static let maxFiles = 4000, maxFolders = 3000, maxSize: Int64 = 300_000, shown = 12
    static let skipFolders: Set<String> = ["node_modules", "bower_components", "build", "dist", "out", "target", "vendor", "Pods", "Carthage", "DerivedData", "venv", "env", "__pycache__", "coverage", "tmp", "Library", "site-packages"]
    static let skipFiles: Set<String> = ["package-lock.json", "pnpm-lock.yaml", "id_rsa", "id_ed25519"]
    static let skipKinds: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "heic", "ico", "icns", "tiff", "bmp", "psd", "pdf", "zip", "gz", "tgz", "tar", "xz", "7z", "rar", "dmg", "pkg", "iso", "mp3", "mp4", "mov", "m4a", "wav", "ogg", "webm",
        "ttf", "otf", "woff", "woff2", "o", "a", "so", "dylib", "class", "jar", "pyc", "wasm", "exe", "bin", "dat", "db", "sqlite", "sqlite3", "log", "lock", "map", "pem", "key", "p12", "keystore", "docx", "xlsx", "pptx"]

    let dir: String
    private var index: String { dir + "/indice" }
    private var running: String { dir + "/en-marcha" }

    init(home: String, session: String) {
        dir = home + "/espejo/" + String(session.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }.prefix(80))
    }
    /// La carpeta del proyecto. Nunca toda tu carpeta personal ni el disco entero.
    static func root(_ cwd: String) -> String? {
        let env = ProcessInfo.processInfo.environment["CLAUDE_PROJECT_DIR"] ?? ""
        let r = !env.isEmpty && (cwd == env || cwd.hasPrefix(env + "/")) ? env : cwd
        guard r.hasPrefix("/"), r.split(separator: "/").count > 1, r != NSHomeDirectory(), !NSHomeDirectory().hasPrefix(r + "/") else { return nil }
        return r
    }

    // MARK: Lo que se llama desde fuera

    /// Justo antes del comando.
    func before(_ call: String, cwd: String) {
        guard let root = Self.root(cwd) else { return }
        if !FileManager.default.fileExists(atPath: dir) { Self.sweep((dir as NSString).deletingLastPathComponent) }
        locked(create: true) {
            let busy = calls(), old = load()
            // Con otro comando a medias no se toca: sus cambios se perderían.
            if busy.isEmpty || old == nil || old!.root != root {
                if let old, old.root != root { for s in old.files.values { unlink(copy(s.copy)) } }
                _ = update(root, old?.root == root ? old : nil, report: false)
            }
            try? (busy + [call]).joined(separator: "\n").write(toFile: running, atomically: true, encoding: .utf8)
        }
    }
    /// Al acabar: los archivos que han cambiado, con sus líneas.
    func after(_ call: String) -> (files: [[String: Any]], more: Int) {
        var out: (files: [[String: Any]], more: Int) = ([], 0)
        locked(create: false) {
            guard let old = load() else { return }
            out = update(old.root, old, report: true)
            var left = calls(); if let i = left.firstIndex(of: call) { left.remove(at: i) }
            try? left.joined(separator: "\n").write(toFile: running, atomically: true, encoding: .utf8)
        }
        return out
    }
    /// Lo que edita con sus propias herramientas ya se enseña aparte: solo se pone al día la copia.
    func absorb(_ path: String) {
        locked(create: false) {
            guard var all = load(), path.hasPrefix(all.root + "/") else { return }
            let rel = String(path.dropFirst(all.root.count + 1)); var st = stat()
            guard lstat(path, &st) == 0, Self.wanted(rel, st) else { return }
            let n = all.files[rel]?.copy ?? all.next; if n == all.next { all.next += 1 }
            clone(path, n); all.files[rel] = Stamp(t: Self.time(st.st_mtimespec), size: Int64(st.st_size), copy: n); save(all)
        }
    }
    /// Un mensaje tuyo: lo que quedara a medias se cortó.
    func calm() { unlink(running) }
    func remove() { try? FileManager.default.removeItem(atPath: dir) }
    /// Copias de sesiones que se cerraron sin avisar.
    static func sweep(_ base: String) {
        for n in (try? FileManager.default.contentsOfDirectory(atPath: base)) ?? [] {
            var st = stat(); let p = base + "/" + n
            if lstat(p, &st) == 0, time(st.st_mtimespec) < Int64((Date().timeIntervalSince1970 - 86400) * 1e9) { try? FileManager.default.removeItem(atPath: p) }
        }
    }

    // MARK: Por dentro

    private struct All { var root: String, at: Int64, next: Int, files: [String: Stamp] }
    private static func time(_ t: timespec) -> Int64 { Int64(t.tv_sec) * 1_000_000_000 + Int64(t.tv_nsec) }
    private func copy(_ n: Int) -> String { dir + "/\(n)" }
    private func calls() -> [String] { ((try? String(contentsOfFile: running, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }

    private func locked(create: Bool, _ work: () -> Void) {
        if create { try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]) }
        let fd = open(dir + "/candado", O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { return }
        flock(fd, LOCK_EX); work(); flock(fd, LOCK_UN); close(fd)
    }
    private func load() -> All? {
        guard let text = try? String(contentsOfFile: index, encoding: .utf8) else { return nil }
        let l = text.split(separator: "\n"); guard l.count >= 1 else { return nil }
        let h = l[0].split(separator: "\t", maxSplits: 2); guard h.count == 3, let at = Int64(h[0]), let next = Int(h[1]) else { return nil }
        var f: [String: Stamp] = [:]; f.reserveCapacity(l.count)
        for x in l.dropFirst() { let p = x.split(separator: "\t", maxSplits: 3); if p.count == 4, let n = Int(p[0]), let t = Int64(p[1]), let s = Int64(p[2]) { f[String(p[3])] = Stamp(t: t, size: s, copy: n) } }
        return All(root: String(h[2]), at: at, next: next, files: f)
    }
    private func save(_ a: All) {
        var s = "\(a.at)\t\(a.next)\t\(a.root)\n"
        for (k, v) in a.files { s += "\(v.copy)\t\(v.t)\t\(v.size)\t\(k)\n" }
        try? s.write(toFile: index, atomically: true, encoding: .utf8)
    }
    private func clone(_ from: String, _ n: Int) {
        unlink(copy(n)); copyfile(from, copy(n), nil, copyfile_flags_t(COPYFILE_CLONE)); chmod(copy(n), 0o600)
    }
    private static func wanted(_ rel: String, _ st: stat) -> Bool {
        let name = (rel as NSString).lastPathComponent
        return st.st_mode & S_IFMT == S_IFREG && Int64(st.st_size) <= maxSize && !name.hasPrefix(".") && !skipFiles.contains(name) && !skipKinds.contains((name as NSString).pathExtension.lowercased())
            && !name.hasSuffix(".min.js") && !rel.contains("\t") && !rel.contains("\n")
    }
    /// Carpeta a carpeta, de fuera adentro: si el proyecto es enorme, se queda con lo de más arriba.
    private func scan(_ root: String) -> [String: (st: stat, t: Int64)] {
        var out: [String: (st: stat, t: Int64)] = [:], queue = [""], i = 0
        let stop = Date().addingTimeInterval(1)
        while i < queue.count, i < Self.maxFolders, out.count < Self.maxFiles, Date() < stop {
            let rel = queue[i]; i += 1
            guard let d = opendir(rel.isEmpty ? root : root + "/" + rel) else { continue }
            while let e = readdir(d) {
                let name = withUnsafePointer(to: &e.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(e.pointee.d_namlen) + 1) { String(cString: $0) } }
                if name.hasPrefix(".") { continue }
                let r = rel.isEmpty ? name : rel + "/" + name
                if e.pointee.d_type == DT_DIR {
                    if !Self.skipFolders.contains(name), !["app", "xcodeproj", "xcworkspace", "photoslibrary", "framework"].contains((name as NSString).pathExtension) { queue.append(r) }
                } else if e.pointee.d_type == DT_REG {
                    var st = stat()
                    if fstatat(dirfd(d), name, &st, AT_SYMLINK_NOFOLLOW) == 0, Self.wanted(r, st) { out[r] = (st, Self.time(st.st_mtimespec)) }
                }
            }
            closedir(d)
        }
        return out
    }
    private func text(_ path: String) -> String? {
        guard let d = FileManager.default.contents(atPath: path), !d.prefix(8000).contains(0) else { return nil }
        return String(data: d, encoding: .utf8)
    }
    private func update(_ root: String, _ old: All?, report: Bool) -> (files: [[String: Any]], more: Int) {
        var now = timespec(); clock_gettime(CLOCK_REALTIME, &now)
        let found = scan(root)
        var all = old ?? All(root: root, at: 0, next: 1, files: [:]), changed: [(rel: String, t: Int64, was: Stamp?)] = [], gone: [(rel: String, was: Stamp)] = []
        var folders: [String: Bool] = ["": true]
        if report { for k in all.files.keys { folders[(k as NSString).deletingLastPathComponent] = true } }
        /// Un archivo nuevo de verdad, no uno que antes no cabía en la lista.
        func isNew(_ rel: String, _ st: stat) -> Bool {
            guard Self.time(st.st_birthtimespec) >= all.at else { return false }
            let f = (rel as NSString).deletingLastPathComponent
            if let k = folders[f] { return k }
            var s = stat(); let k = lstat(root + "/" + f, &s) == 0 && Self.time(s.st_birthtimespec) >= all.at
            folders[f] = k; return k
        }
        for (rel, f) in found {
            let was = all.files[rel]
            if let was { if was.t != f.t || was.size != Int64(f.st.st_size) { changed.append((rel, f.t, was)) } }
            else if !report || isNew(rel, f.st) { changed.append((rel, f.t, nil)) }
            else { changed.append((rel, -1, nil)) }
        }
        for (rel, was) in all.files where found[rel] == nil && access(root + "/" + rel, F_OK) != 0 { gone.append((rel, was)) }
        changed.sort { ($0.t, $0.rel) < ($1.t, $1.rel) }
        var files: [[String: Any]] = [], more = 0
        if report {
            let real = changed.filter { $0.t >= 0 }, room = max(0, Self.shown - min(gone.count, 3))
            for g in gone.suffix(3) { if let a = text(copy(g.was.copy)), let h = Self.hunks(a, "") { files.append(["path": root + "/" + g.rel, "hunks": h, "gone": true]) } }
            for c in real.suffix(room) {
                guard let b = text(root + "/" + c.rel) else { continue }
                if let h = Self.hunks(c.was.flatMap { text(copy($0.copy)) } ?? "", b) { files.append(["path": root + "/" + c.rel, "hunks": h, "new": c.was == nil]) }
            }
            more = max(0, real.count - room) + max(0, gone.count - 3)
        }
        for c in changed {
            let n = c.was?.copy ?? all.next; if c.was == nil { all.next += 1 }
            clone(root + "/" + c.rel, n)
            let f = found[c.rel]!; all.files[c.rel] = Stamp(t: f.t, size: Int64(f.st.st_size), copy: n)
        }
        for g in gone { unlink(copy(g.was.copy)); all.files[g.rel] = nil }
        all.at = Self.time(now); save(all)
        return (files, more)
    }

    // MARK: Diferencias

    static func split(_ t: String) -> [String] {
        guard !t.isEmpty else { return [] }
        var l = t.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if l.count > 1, l.last == "" { l.removeLast() }
        return l
    }
    /// En el mismo formato que da Claude Code: trozos con tres líneas alrededor. Nada si no cambia ninguna línea.
    static func hunks(_ old: String, _ new: String) -> [[String: Any]]? {
        let a = split(old), b = split(new)
        var head = 0, tail = 0
        while head < min(a.count, b.count), a[head] == b[head] { head += 1 }
        while tail < min(a.count, b.count) - head, a[a.count - 1 - tail] == b[b.count - 1 - tail] { tail += 1 }
        let x = Array(a[head..<(a.count - tail)]), y = Array(b[head..<(b.count - tail)])
        if x.isEmpty, y.isEmpty { return nil }
        var ops: [(k: Character, t: String)] = []
        if x.count + y.count > 2000 { ops = x.map { ("-", $0) } + y.map { ("+", $0) } } else {
            var out = Set<Int>(), into = Set<Int>()
            for c in y.difference(from: x) { switch c { case .remove(let o, _, _): out.insert(o); case .insert(let o, _, _): into.insert(o) } }
            var i = 0, j = 0
            while i < x.count || j < y.count {
                if i < x.count, out.contains(i) { ops.append(("-", x[i])); i += 1 }
                else if j < y.count, into.contains(j) { ops.append(("+", y[j])); j += 1 }
                else { ops.append((" ", y[j])); i += 1; j += 1 }
            }
        }
        let lead = min(3, head), trail = min(3, tail)
        ops = a[(head - lead)..<head].map { (" ", $0) } + ops + a[(a.count - tail)..<(a.count - tail + trail)].map { (" ", $0) }
        var keep = [Bool](repeating: false, count: ops.count)
        for (i, o) in ops.enumerated() where o.k != " " { for k in max(0, i - 3)...min(ops.count - 1, i + 3) { keep[k] = true } }
        var list: [[String: Any]] = [], lines: [String] = [], o = head - lead + 1, n = o, so = o, sn = n, sent = 0
        func close() { if !lines.isEmpty { list.append(["oldStart": so, "newStart": sn, "lines": lines]); lines = [] } }
        for (i, op) in ops.enumerated() {
            if keep[i], sent < 5000 { if lines.isEmpty { so = o; sn = n }; lines.append(String(op.k) + op.t.prefix(500)); sent += 1 } else { close() }
            if op.k != "+" { o += 1 }; if op.k != "-" { n += 1 }
        }
        close(); return list
    }
}
