// Hablar con Claude Code desde el notch: responder a una sesión y preparar una tarea nueva.
// Nada sale de aquí hasta que pulsas Intro.
import AppKit
import SwiftUI

struct Project: Identifiable, Hashable {
    let path: String
    var id: String { path }
    var name: String { (path as NSString).lastPathComponent }
}

/// Un repositorio tuyo de GitHub y, si ya lo tienes en este Mac, dónde.
struct Repo: Identifiable, Hashable {
    let full: String            // «dueño/nombre»
    var local: String? = nil
    var id: String { full }
    var name: String { String(full.split(separator: "/").last ?? "") }
    var key: String { full.lowercased() }       // GitHub no distingue mayúsculas
    static func valid(_ s: String) -> Bool { !s.isEmpty && !s.hasPrefix(".") && !s.hasPrefix("-") && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) } }
    /// «dueño/nombre», en minúsculas, a partir de la dirección de un remoto: https://github.com/a/b.git o git@github.com:a/b.git
    static func slug(_ remote: String) -> String? {
        let t = remote.trimmingCharacters(in: .whitespaces)
        guard let r = t.range(of: "github.com", options: .caseInsensitive) else { return nil }
        var rest = String(t[r.upperBound...].drop { $0 == ":" || $0 == "/" })
        while rest.hasSuffix("/") { rest.removeLast() }
        if rest.hasSuffix(".git") { rest.removeLast(4) }
        let parts = rest.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        return parts.count == 2 && parts.allSatisfy(valid) ? rest.lowercased() : nil
    }
    /// De qué repo de GitHub es una carpeta, según el remoto «origin» de su .git/config.
    static func origin(of dir: String) -> String? {
        guard let cfg = try? String(contentsOfFile: dir + "/.git/config", encoding: .utf8) else { return nil }
        var mine = false
        for line in cfg.split(whereSeparator: \.isNewline) {
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("[") { mine = l.replacingOccurrences(of: " ", with: "") == "[remote\"origin\"]" }
            else if mine, l.hasPrefix("url"), let eq = l.firstIndex(of: "=") { return slug(String(l[l.index(after: eq)...])) }
        }
        return nil
    }
    /// Lo que devuelve «gh repo list --json nameWithOwner,pushedAt», con lo tocado más recientemente primero.
    static func parse(_ d: Data) -> [Repo] {
        let rows = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]] ?? []
        return rows.compactMap { r -> (String, String)? in
            guard let full = r["nameWithOwner"] as? String, slug("github.com/" + full) != nil else { return nil }
            return (full, r["pushedAt"] as? String ?? "")
        }.sorted { $0.1 > $1.1 }.map { Repo(full: $0.0) }
    }
    /// Dónde se baja: «base/nombre»; si ya hay otra cosa con ese nombre, «base/dueño-nombre».
    static func place(_ r: Repo, in base: String) -> String {
        let plain = base + "/" + r.name
        return FileManager.default.fileExists(atPath: plain) ? base + "/" + r.full.replacingOccurrences(of: "/", with: "-") : plain
    }
}

/// Carpetas donde has usado Claude Code hace poco. De su historial solo se lee la ruta de la carpeta.
enum Projects {
    static var root: URL {
        let env = ProcessInfo.processInfo.environment
        if let p = env["NOX_PROJECTS"] { return URL(fileURLWithPath: p) }
        if env["NOX_HOME"] != nil { return Store.home.appendingPathComponent("proyectos-prueba") }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")
    }
    static func recent(_ max: Int = 12) -> [Project] {
        let fm = FileManager.default, keys: [URLResourceKey] = [.contentModificationDateKey]
        func newest(_ u: URL) -> [URL] {
            ((try? fm.contentsOfDirectory(at: u, includingPropertiesForKeys: keys)) ?? [])
                .map { ($0, (try? $0.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast) }.sorted { $0.1 > $1.1 }.map(\.0)
        }
        var out: [Project] = []
        for dir in newest(root).prefix(80) where out.count < max {
            guard let f = newest(dir).first(where: { $0.pathExtension == "jsonl" }), let h = try? FileHandle(forReadingFrom: f) else { continue }
            defer { try? h.close() }
            let head = String(decoding: (try? h.read(upToCount: 131_072)) ?? Data(), as: UTF8.self)
            guard let r = head.range(of: #""cwd":"(?:[^"\\]|\\.)*""#, options: .regularExpression),
                  let o = try? JSONSerialization.jsonObject(with: Data("{\(head[r])}".utf8)) as? [String: String], let p = clean(o["cwd"] ?? "") else { continue }
            if !out.contains(where: { $0.path == p }) { out.append(Project(path: p)) }
        }
        return out
    }
    /// Cómo llamar a una carpeta en una lista.
    static func name(_ raw: String) -> String {
        var p = raw
        if let r = p.range(of: "/.claude/worktrees/") { p = String(p[..<r.lowerBound]) }
        if p.isEmpty || p.contains("/scratch-workspaces/") { return "Sin carpeta" }
        return p == NSHomeDirectory() ? "Tu carpeta personal" : (p as NSString).lastPathComponent
    }
    /// Deja fuera carpetas de usar y tirar, y cuenta un worktree como su proyecto.
    static func clean(_ raw: String) -> String? {
        var p = raw
        if let r = p.range(of: "/.claude/worktrees/") { p = String(p[..<r.lowerBound]) }
        if ["", "/", NSHomeDirectory()].contains(p) || p.contains("/scratch-workspaces/") { return nil }
        if ["/tmp/", "/private/tmp/", "/var/folders/", "/private/var/"].contains(where: { p.hasPrefix($0) }) { return nil }
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: p, isDirectory: &dir) && dir.boolValue ? p : nil
    }
}

@MainActor
final class NewTask: ObservableObject {
    static let shared = NewTask()
    @Published var list: [Project] = []
    @Published var project: Project?
    @Published var draft = ""
    @Published var open = false
    @Published var files: [String] = []
    private var picked = false          // la carpeta la elegiste tú
    @Published var repos: [Repo] = []
    @Published var cloning: String?     // el repo que se está bajando
    @Published var note = ""            // lo que haya fallado al bajarlo
    // En pruebas se cambian, para no tocar la red ni abrir ventanas.
    var tool: (String, [String]) async throws -> Data = { try await runTool($0, $1, limit: 600) }
    var gh = GitHub.path
    var askFolder: () -> String? = {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.prompt = L("Elegir"); p.message = L("Elige la carpeta donde guardar los repos que clones desde Nox")
        NSApp.activate(ignoringOtherApps: true)
        let ok = p.runModal() == .OK
        NoxApp.shared.show(.agents)
        return ok ? p.url?.path : nil
    }
    var launch: (URL) -> Bool = { NSWorkspace.shared.open($0) }     // en pruebas se cambia, para no abrir nada
    static let limit = 5000

    func show() {
        open = true
        Task {
            let found = await Task.detached { Projects.recent() }.value
            // Lo elegido a mano se conserva aunque no salga en el historial.
            list = found + (project.map { p in found.contains(p) ? [] : [p] } ?? [])
            if project == nil { project = list.first }
            loadRepos()
        }
    }
    /// Tus repos de GitHub, con tu propia sesión de gh. Solo si tienes GitHub conectado en Nox.
    func loadRepos() {
        guard NoxApp.shared.save.github, !demoData, let gh else { return }
        Task {
            guard let d = try? await tool(gh, ["repo", "list", "--limit", "40", "--json", "nameWithOwner,pushedAt"]) else { return }
            let have = locals()
            repos = Repo.parse(d).map { var r = $0; r.local = have[r.key]; return r }
        }
    }
    /// Los que ya están en el Mac: las carpetas recientes cuyo remoto es de GitHub y los que haya bajado Nox.
    func locals() -> [String: String] {
        var out: [String: String] = [:]
        for (full, path) in NoxApp.shared.save.clones where Repo.origin(of: path) == full.lowercased() { out[full.lowercased()] = path }
        for p in list { if let s = Repo.origin(of: p.path) { out[s] = p.path } }
        return out
    }
    private func use(_ path: String, for r: Repo) {
        let p = Project(path: path)
        if !list.contains(p) { list.insert(p, at: 0) }
        if let i = repos.firstIndex(where: { $0.key == r.key }) { repos[i].local = path }
        choose(p)
    }
    /// Elegir un repo: si ya lo tienes, se usa su carpeta; si no, se clona primero donde digas.
    func pick(_ r: Repo) {
        note = ""
        if let p = r.local ?? locals()[r.key] { use(p, for: r); return }
        guard cloning == nil, let gh else { return }
        let app = NoxApp.shared
        var dir: ObjCBool = false
        if app.save.cloneDir.isEmpty || !FileManager.default.fileExists(atPath: app.save.cloneDir, isDirectory: &dir) || !dir.boolValue {
            guard let base = askFolder() else { return }
            app.save.cloneDir = base
        }
        let dest = Repo.place(r, in: app.save.cloneDir), plain = app.save.cloneDir + "/" + r.name
        // Puede que ya esté ahí de otra vez.
        for old in [plain, dest] where Repo.origin(of: old) == r.key { app.save.clones[r.full] = old; use(old, for: r); return }
        guard !FileManager.default.fileExists(atPath: dest) else { note = L("Ya hay otra carpeta llamada \((dest as NSString).lastPathComponent) ahí. Elígela a mano con el clip."); return }
        cloning = r.full
        Task {
            defer { cloning = nil }
            do {
                _ = try await tool(gh, ["repo", "clone", r.full, dest])
                app.save.clones[r.full] = dest
                use(dest, for: r)
            } catch { note = L("No pude clonar \(r.full): \(String(error.localizedDescription.prefix(120)))") }
        }
    }
    func browse() {
        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = true; p.allowsMultipleSelection = true
        p.prompt = "Elegir"; p.message = "Elige archivos sueltos o una carpeta entera"
        NSApp.activate(ignoringOtherApps: true)
        if p.runModal() == .OK { take(p.urls) }
        NoxApp.shared.show(.agents)
    }
    /// Una carpeta pasa a ser el proyecto. Con archivos sueltos, se trabaja en el proyecto al que pertenecen.
    func take(_ urls: [URL]) {
        var dirs: [String] = [], loose: [String] = []
        for u in urls {
            let v = try? u.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if v?.isDirectory == true, v?.isPackage != true { dirs.append(u.path) } else { loose.append(u.path) }
        }
        for f in loose where !files.contains(f) { files.append(f) }
        if let d = dirs.first { choose(Project(path: d)) }
        else if let f = loose.first, !picked, project.map({ Self.inside(f, $0.path) }) != true { project = Project(path: Self.home(of: f)) }
        if let project, !list.contains(project) { list.insert(project, at: 0) }
        open = true
        if list.count < 2 { show() }
    }
    func choose(_ p: Project) { project = p; picked = true }
    /// Deja de dar por elegida a mano la carpeta: la siguiente que llegue con un archivo vuelve a mandar.
    func release() { picked = false }
    private static func inside(_ f: String, _ dir: String) -> Bool { f.hasPrefix(dir.hasSuffix("/") ? dir : dir + "/") }
    /// La raíz del repositorio que contiene el archivo o, si no hay, su carpeta.
    static func home(of f: String) -> String {
        let own = (f as NSString).deletingLastPathComponent
        var d = own
        while d.count > 1, d != NSHomeDirectory() {
            if FileManager.default.fileExists(atPath: d + "/.git") { return d }
            d = (d as NSString).deletingLastPathComponent
        }
        return own
    }
    /// Tu texto y, debajo, qué archivos son. Los del proyecto, con ruta corta.
    static func message(_ text: String, _ files: [String], in p: Project) -> String {
        guard !files.isEmpty else { return text }
        let rows = files.map { "- " + (inside($0, p.path) ? String($0.dropFirst(p.path.hasSuffix("/") ? p.path.count : p.path.count + 1)) : $0) }
        return text + "\n\n" + (files.count == 1 ? "Archivo:" : "Archivos:") + "\n" + rows.joined(separator: "\n")
    }

    enum Place { case app, terminal }
    /// La app de Claude si está; si no, el enlace que registra Claude Code en la terminal.
    static var place: Place? {
        let w = NSWorkspace.shared
        if w.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") != nil { return .app }
        return w.urlForApplication(toOpen: URL(string: "claude-cli://open")!) != nil ? .terminal : nil
    }
    static func link(_ where_: Place, _ p: Project, _ text: String) -> URL? {
        // Se codifica todo menos lo básico: un «+» o un «&» sin codificar cambiaría el mensaje.
        let ok = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let dir = p.path.addingPercentEncoding(withAllowedCharacters: ok), let q = text.addingPercentEncoding(withAllowedCharacters: ok) else { return nil }
        return URL(string: where_ == .app ? "claude://code/new?folder=\(dir)&q=\(q)" : "claude-cli://open?cwd=\(dir)&q=\(q)")
    }
    /// Abre la sesión con la carpeta y el texto puestos. El último Intro lo das tú allí.
    func start() {
        if Dictation.shared.phase != .off { Dictation.shared.cancel() }
        let typed = draft.trimmingCharacters(in: .whitespacesAndNewlines), app = NoxApp.shared
        guard cloning == nil else { note = L("Espera a que termine de clonarse."); return }
        guard !typed.isEmpty, let project else { return }
        let text = Self.message(typed, files, in: project)
        guard text.count <= Self.limit else { app.say(Toast(title: "Es demasiado largo", text: "Caben \(Self.limit) letras y llevas \(text.count).", mood: .alert)); return }
        guard let place = Self.place, let url = Self.link(place, project, text), launch(url) else {
            app.say(Toast(title: "No pude abrir Claude Code", text: "Instala la app de Claude o usa Claude Code una vez en la terminal.", mood: .sad)); return
        }
        draft = ""; files = []; picked = false; open = false; app.close()
        app.say(Toast(title: "\(project.name): todo listo", text: "Revisa el texto y pulsa Intro en \(place == .app ? "Claude" : "la terminal") para empezar.", mood: .happy, seconds: 7))
    }
}

/// Campo con micrófono y botón de enviar. Intro envía.
struct SayField: View {
    let hint: String, target: Dictation.Target, action: String
    @Binding var text: String
    var tall = false
    let send: () -> Void
    @ObservedObject private var voice = Dictation.shared
    @FocusState private var focused: Bool
    private var on: Bool { voice.phase != .off && voice.target == target }
    var body: some View {
        let ready = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        HStack(alignment: tall ? .bottom : .center, spacing: 4) {
            TextField(L(hint), text: $text, axis: tall ? .vertical : .horizontal).lineLimit(tall ? 4 : 1, reservesSpace: tall)
                .textFieldStyle(.plain).font(.system(size: 12.5)).focused($focused).onSubmit(send).padding(.vertical, tall ? 6 : 0)
            IconButton(icon: on ? "waveform" : "mic.fill", label: on ? "Dejar de escuchar" : "Dictar", on: on, size: 12) { voice.toggle(target) }
            Button(action: send) {
                Image(systemName: "arrow.up").font(.system(size: 11, weight: .bold)).foregroundStyle(.black).frame(width: 22, height: 22).background(Circle().fill(.white.opacity(ready ? 1 : 0.35)))
            }.buttonStyle(Press()).disabled(!ready).accessibilityLabel(L(action)).help(L(action))
        }
        .padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 15).fill(hex(0x212228)))
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { focused = true } }
    }
}

struct ReplyField: View {
    let session: AgentSession
    @ObservedObject var agents = Agents.shared
    var body: some View {
        let busy = session.state == .working || session.state == .thinking
        VStack(alignment: .leading, spacing: 5) {
            if let q = agents.queued[session.id] {
                HStack(spacing: 6) {
                    Image(systemName: "clock").font(.system(size: 11))
                    Text(q).lineLimit(1).font(.system(size: 12)); Spacer(minLength: 0)
                    IconButton(icon: "pencil", label: "Cambiarlo antes de que se envíe", size: 11) { agents.unqueue(session.id) }
                }.foregroundStyle(soft).padding(.leading, 12).help("Se lo digo en cuanto acabe").transition(.soft(y: 6, scale: 1))
            }
            SayField(hint: busy ? "Para cuando acabe…" : "Responder…", target: .reply(session.id), action: busy ? "Enviar cuando acabe" : "Enviar",
                     text: Binding(get: { agents.drafts[session.id] ?? "" }, set: { agents.drafts[session.id] = $0 })) { agents.say(session.id) }
        }.animation(Ease.smooth, value: agents.queued[session.id])
    }
}

struct TaskView: View {
    @ObservedObject var task = NewTask.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text("Tarea nueva en").font(.system(size: 14, weight: .semibold))
                    Menu {
                        ForEach(task.list) { p in Button(L(p.name)) { task.choose(p) } }
                        // Tus repos de GitHub: los que ya tienes en el Mac se abren tal cual; los demás se clonan al elegirlos.
                        if !task.repos.isEmpty {
                            Divider()
                            Menu("GitHub") { ForEach(task.repos) { r in Button { task.pick(r) } label: { Label(r.full, systemImage: r.local != nil ? "folder" : "arrow.down.circle") } } }
                        } else if GitHub.path != nil, !app.save.github {
                            Divider(); Button("Ver mis repos de GitHub") { GitHub.shared.connect(); task.loadRepos() }
                        }
                        Divider(); Button("Elegir archivos o carpeta…") { task.browse() }
                    } label: { Text(L(task.project?.name ?? "elige una carpeta")).font(.system(size: 13, weight: .medium)) }.menuStyle(.borderlessButton).fixedSize().help(L(task.project?.path ?? ""))
                    Spacer()
                    IconButton(icon: "paperclip", label: "Elegir archivos o carpeta", size: 13) { task.browse() }
                    IconButton(icon: "xmark", label: "Volver a las sesiones", size: 11) { task.open = false }
                }
                HStack(alignment: .bottom, spacing: 12) {
                    Hero(width: 76, height: 70)
                    SayField(hint: "¿Qué quieres que haga?", target: .task, action: "Preparar la sesión", text: $task.draft, tall: true) { task.start() }
                }
                if !task.files.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) { ForEach(task.files, id: \.self) { f in
                            Button { task.files.removeAll { $0 == f } } label: { Label(L((f as NSString).lastPathComponent), systemImage: "xmark.circle.fill").font(.system(size: 11)).lineLimit(1) }
                                .buttonStyle(Pill()).help(L(f)).accessibilityLabel("Quitar \((f as NSString).lastPathComponent)")
                        } }
                    }.transition(.soft(y: 6, scale: 1))
                }
                if let repo = task.cloning {
                    HStack(spacing: 6) { ProgressView().controlSize(.mini); Text("Clonando \(repo)…").font(.system(size: 11.5)).foregroundStyle(soft) }
                } else if !task.note.isEmpty {
                    Text(verbatim: task.note).font(.system(size: 11.5)).foregroundStyle(hex(0xFFB4AB)).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(L(NewTask.place == .terminal ? "Se abre una terminal con todo escrito. Pulsa Intro allí para empezar." : "Se abre la app de Claude con todo escrito. Pulsa Intro allí para empezar.")).font(.system(size: 11.5)).foregroundStyle(soft)
                }
                Spacer(minLength: 0)
            }.animation(Ease.smooth, value: task.files)
        }
    }
}
