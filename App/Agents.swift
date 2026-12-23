// Sesiones, permisos y preguntas de Claude Code, Codex y Gemini.
import AppKit
import SwiftUI

struct Step: Identifiable { let id = UUID(); var icon: String, text: String, plus = 0, minus = 0, change: UUID? = nil, call = "" }

struct AgentSession: Identifiable {
    enum State { case idle, thinking, working, waiting, done, error }
    let id: String
    var agent: String, project: String, cwd: String
    var state = State.idle
    var steps: [Step] = []
    var changes: [Change] = []
    var place = TermPlace()
    var live = false            // hay alguien delante: no es un script
    var hidden = false          // la has quitado de la lista; vuelve cuando le escribas
    var prompt = "", last = ""
    var plus = 0, minus = 0
    var updated = Date()
    var quiet = false           // su agente no avisa al acabar un turno
    var color: Color {
        switch state {
        case .idle: return hex(0x8B8C94)
        case .thinking, .working: return hex(0x5B95FF)
        case .waiting: return hex(0xFFB02E)
        case .done: return hex(0x4CC38A)
        case .error: return hex(0xFF6B6B)
        }
    }
    var label: String {
        switch state {
        case .idle: return L("En espera")
        case .thinking: return L("Pensando")
        case .working: return L("Trabajando")
        case .waiting: return L("Te necesita")
        case .done: return L("Terminado")
        case .error: return L("Error")
        }
    }
}

struct Question: Identifiable {
    let id: String
    var options: [(label: String, detail: String)], multi: Bool
}

struct Ask: Identifiable {
    enum Kind { case permission, plan, question }
    let id = UUID()
    let session: String, project: String, kind: Kind
    var title: String, code = "", removed = "", added = ""
    var extra = ""                      // opciones de la petición que no se ven en el comando
    var rule: String?                    // lo que se guardaría con "Siempre"
    var questions: [Question] = []
    let link: Link
    var height: CGFloat {
        switch kind {
        case .permission: return (removed.isEmpty && added.isEmpty ? 196 : 270) + (rule.map { $0.count > 70 ? 46 : 20 } ?? 0) + (extra.isEmpty ? 0 : 20)
        case .plan: return 330
        case .question:
            let rows = questions.reduce(0) { $0 + 1 + ($1.options.count + 1) / 2 }
            return min(400, CGFloat(110 + rows * 44))
        }
    }
}

/// Conexión abierta de un hook que espera respuesta.
final class Link: @unchecked Sendable {
    private let fd: Int32
    private let lock = NSLock()
    private var isOpen = true
    init(_ fd: Int32) { self.fd = fd }
    @discardableResult func reply(_ obj: [String: Any]) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard isOpen, var d = try? JSONSerialization.data(withJSONObject: obj) else { return false }
        d.append(10)
        let ok = d.withUnsafeBytes { write(fd, $0.baseAddress!, $0.count) } == d.count
        isOpen = false; shutdown(fd, SHUT_RDWR); return ok
    }
    /// Se bloquea hasta que el otro lado cuelga o se responde. Luego cierra.
    func waitForEnd() {
        var b = [UInt8](repeating: 0, count: 64)
        while read(fd, &b, 64) > 0 {}
        lock.lock(); isOpen = false; close(fd); lock.unlock()
    }
}

/// Socket local. Solo acepta procesos del mismo usuario.
final class HookServer: @unchecked Sendable {
    private var fd: Int32 = -1
    let path = Store.home.appendingPathComponent("nox.sock").path

    func start(_ deliver: @escaping @Sendable (Data, Link) -> Void, ended: @escaping @Sendable (Link) -> Void) -> Bool {
        signal(SIGPIPE, SIG_IGN)
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard fd >= 0, bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { return false }
        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: bytes) }
        unlink(path)
        let ok = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard ok == 0, chmod(path, 0o600) == 0, listen(fd, 32) == 0 else { return false }
        let server = fd
        Thread.detachNewThread {
            while true {
                let c = accept(server, nil, nil)
                // Solo se rinde si el enchufe ya no existe; cualquier otro tropiezo se reintenta.
                if c < 0 { if errno == EBADF || errno == EINVAL { return }; if errno != EINTR { usleep(50_000) }; continue }
                var uid: uid_t = 0, gid: gid_t = 0
                guard getpeereid(c, &uid, &gid) == 0, uid == getuid() else { close(c); continue }
                Thread.detachNewThread {
                    var limit = timeval(tv_sec: 5, tv_usec: 0)
                    setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
                    var data = Data(), buf = [UInt8](repeating: 0, count: 65536)
                    while data.last != 10, data.count < 16_000_000 {
                        let n = read(c, &buf, buf.count)
                        if n <= 0 { break }
                        data.append(contentsOf: buf[0..<n])
                    }
                    guard data.last == 10 else { close(c); return }
                    limit = timeval(tv_sec: 0, tv_usec: 0)
                    setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
                    let link = Link(c)
                    deliver(data, link)
                    link.waitForEnd()
                    ended(link)
                }
            }
        }
        return true
    }
    func stop() { if fd >= 0 { close(fd); unlink(path) } }
}

@MainActor
final class Agents: ObservableObject {
    static let shared = Agents()
    @Published var sessions: [AgentSession] = [] { didSet { NoxApp.shared.objectWillChange.send() } }
    @Published var asks: [Ask] = [] { didSet { NoxApp.shared.objectWillChange.send() } }
    @Published var picks: [String: Set<String>] = [:]
    @Published var serverOK = false
    @Published var picked: UUID?            // cambio elegido a mano; sin elegir, se sigue el último
    @Published var pinned = false { didSet { NoxApp.shared.objectWillChange.send() } }
    @Published var tally: (plus: Int, minus: Int)?   // lo recién guardado, un momento en el notch cerrado
    private var tallyID = 0
    // Lo que escribes a cada sesión.
    @Published private(set) var ears: [String: (link: Link, since: Double)] = [:]   // sesiones paradas que escuchan
    @Published var drafts: [String: String] = [:]
    @Published private(set) var queued: [String: String] = [:]                      // lo que espera a que acabe
    @Published var replying: String?

    /// Lo que enseña el panel de código: lo elegido o, si no, el cambio más reciente de todas las sesiones.
    var watching: (session: AgentSession, change: Change)? {
        if let picked { for s in shown { if let c = s.changes.first(where: { $0.id == picked }) { return (s, c) } } }
        return shown.compactMap { s in s.changes.last.map { (s, $0) } }.max { $0.1.date < $1.1.date }
    }
    let server = HookServer()

    /// Las que se ven: todas menos las que hayas quitado.
    var shown: [AgentSession] { sessions.filter { !$0.hidden } }
    /// Quita una sesión de la lista. Los permisos que pida siguen saliendo.
    func dismiss(_ ids: [String]) {
        for id in ids {
            guard let i = sessions.firstIndex(where: { $0.id == id }) else { continue }
            if let q = queued.removeValue(forKey: id) { lost(id, q) }
            drafts[id] = nil; if replying == id { replying = nil }
            if let picked, sessions[i].changes.contains(where: { $0.id == picked }) { self.picked = nil }
            sessions[i].hidden = true
        }
        if watching == nil { pinned = false }
    }
    var over: [String] { shown.filter { [.done, .idle, .error].contains($0.state) }.map(\.id) }

    var busy: Bool { shown.contains { $0.state == .working || $0.state == .thinking } }

    /// Copias de proyectos de sesiones que se cerraron sin avisar hace más de un día.
    nonisolated static func sweep() {
        let base = Store.home.appendingPathComponent("espejo"), old = Date().addingTimeInterval(-86400)
        for u in (try? FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let d = try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, d < old { try? FileManager.default.removeItem(at: u) }
        }
    }
    func start() {
        DispatchQueue.global(qos: .utility).async { Self.sweep() }
        serverOK = server.start({ data, link in
            DispatchQueue.main.async { MainActor.assumeIsolated { Agents.shared.receive(data, link) } }
        }, ended: { link in
            // Respondido en la terminal o cancelado: la tarjeta se retira sola.
            DispatchQueue.main.async { MainActor.assumeIsolated { Agents.shared.drop(link) } }
        })
    }

    func receive(_ data: Data, _ link: Link) {
        guard let e = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let name = e["hook_event_name"] as? String else { link.reply(["decision": "ask"]); return }
        // Gemini llama de otra forma a lo mismo.
        let event = ["BeforeAgent": "UserPromptSubmit", "AfterAgent": "Stop", "BeforeTool": "PreToolUse", "AfterTool": "PostToolUse"][name] ?? name
        let waits = e["nox_waits"] as? Bool ?? false
        let id = e["session_id"] as? String ?? "sesión"
        let cwd = e["cwd"] as? String ?? ""
        if e["nox_listen"] as? Bool == true { attach(id, link, since: e["nox_since"] as? Double ?? 0, event: e); return }
        let call = e["tool_use_id"] as? String ?? ""
        /// Los cambios ya apuntados de esta misma llamada (por su número o, si no lo trae, por el archivo).
        func mine(_ s: AgentSession, _ planned: [Change]) -> [Int] {
            let paths = Set(planned.map(\.path))
            return s.changes.indices.filter { call.isEmpty ? s.changes[$0].state == .running && paths.contains(s.changes[$0].path) : s.changes[$0].call == call }
        }
        let raw = e["tool_name"] as? String ?? "", tool = Self.gemini[raw] ?? raw, input = e["tool_input"] as? [String: Any] ?? [:]

        if event == "SessionEnd" { forget(id); sessions.removeAll { $0.id == id }; if watching == nil { pinned = false }; link.reply([:]); return }
        var s = sessions.first { $0.id == id } ?? AgentSession(
            id: id, agent: Self.agentName(e["nox_agent"] as? String ?? "claude"),
            project: cwd.isEmpty ? "Sesión" : (cwd as NSString).lastPathComponent, cwd: cwd)
        s.updated = Date()
        if s.agent == "Codex" { CodexPlan.shared.refresh() }
        if let t = e["nox_term"] as? [String: Any] { s.place = TermPlace(t) }
        s.live = e["nox_live"] as? Bool ?? false
        s.quiet = e["nox_quiet"] as? Bool ?? false
        func announce() {
            var st = Self.step(tool, input); st.call = call
            let new = Diff.changes(tool, input, call: call)
            if let c = new.first {
                st.change = c.id; st.plus = new.reduce(0) { $0 + $1.plus }; st.minus = new.reduce(0) { $0 + $1.minus }
                if new.count == 1, tool == "apply_patch" { st.text = "Edita \(c.name)" }
                s.changes = (s.changes + new).suffix(60)
            }
            s.steps.append(st); s.steps = s.steps.suffix(30)
        }

        switch event {
        case "SessionStart": s.state = .idle
        case "UserPromptSubmit":
            let p = e["prompt"] as? String ?? ""
            // Hay agentes que avisan en cada vuelta del modelo: si es el mismo mensaje, el turno sigue.
            if e["nox_repeat"] as? Bool == true, p == s.prompt, s.state == .thinking || s.state == .working { break }
            hush(id); s.hidden = false
            s.state = .thinking; s.prompt = p; s.steps = []; s.changes = []; s.last = ""; s.plus = 0; s.minus = 0
        case "PreToolUse":
            s.state = .working; announce()
        case "PostToolUse":
            s.state = .thinking
            // Los que solo avisan después: el paso se apunta ahora.
            if e["nox_late"] as? Bool == true { announce() }
            let planned = Diff.changes(tool, input, call: call)
            if !planned.isEmpty {
                if mine(s, planned).isEmpty { s.changes = (s.changes + planned).suffix(60) }
                let at = mine(s, planned)
                var p = 0, m = 0
                for i in at {
                    // Con el parche de verdad salen los números de línea y solo lo que ha cambiado.
                    if at.count == 1, let hunks = e["nox_patch"] as? [[String: Any]] {
                        let real = Change(call: call, path: s.changes[i].path, raw: Diff.patch(hunks))
                        s.changes[i].lines = real.lines; s.changes[i].plus = real.plus; s.changes[i].minus = real.minus
                    }
                    s.changes[i].state = .done; p += s.changes[i].plus; m += s.changes[i].minus
                }
                s.plus += p; s.minus += m
                if let i = s.steps.lastIndex(where: { st in at.contains { s.changes[$0].id == st.change } }) { s.steps[i].plus = p; s.steps[i].minus = m }
                if !s.hidden { show(p, m) }
            }
        case "PostToolUseFailure":
            s.state = .thinking
            for i in mine(s, Diff.changes(tool, input, call: call)) { s.changes[i].state = .failed }
        case "Notification":
            if ["permission_prompt", "ToolPermission"].contains(e["notification_type"] as? String ?? "") {
                if s.state != .waiting, !waits { Telegram.shared.tell(s, "Te espera en su ventana.") }
                s.state = .waiting
            }
        case "Stop":
            let was = s.state
            // Lo que se anunció y no llegó a guardarse: lo rechazaste o se cortó.
            for i in s.changes.indices where s.changes[i].state == .running { s.changes[i].state = .failed }
            s.state = .done; s.last = (e["last_assistant_message"] ?? e["prompt_response"]) as? String ?? ""
            if was != .idle, was != .done { finished(s) }
        case "StopFailure":
            s.state = .error; s.last = e["last_assistant_message"] as? String ?? "Algo falló"
            if !s.hidden { Telegram.shared.tell(s, "Se ha parado con un error."); notify(s, title: "\(s.project): error", text: s.last, mood: .sad) }
        default: break
        }

        // Lo que ha cambiado un comando de terminal, ya guardado.
        let found = (e["nox_files"] as? [[String: Any]] ?? []).compactMap { f -> Change? in
            guard let p = f["path"] as? String, let h = f["hunks"] as? [[String: Any]] else { return nil }
            var c = Change(call: call, path: p, raw: Diff.patch(h)); c.state = .done; return c
        }
        if let c = found.last {
            let p = found.reduce(0) { $0 + $1.plus }, m = found.reduce(0) { $0 + $1.minus }, more = e["nox_more"] as? Int ?? 0
            s.changes = (s.changes + found).suffix(60); s.plus += p; s.minus += m
            if let i = s.steps.lastIndex(where: { !call.isEmpty && $0.call == call }) ?? s.steps.indices.last {
                s.steps[i].change = c.id; s.steps[i].plus = p; s.steps[i].minus = m
                if more > 0 { s.steps[i].text += " (y \(more) archivos más)" }
            }
            if !s.hidden { show(p, m) }
        }

        if waits, let ask = Self.ask(event: event, tool: tool, input: input, raw: e, session: s, link: link) {
            s.state = .waiting
            asks.append(ask)
            Telegram.shared.tell(s, ask.kind == .question ? "Te pregunta algo." : "Necesita tu permiso para seguir.")
            NoxApp.shared.toast = nil; NoxApp.shared.open = true
            Sound.play(.alert)
        } else { link.reply(["decision": "ask"]) }

        if let i = sessions.firstIndex(where: { $0.id == id }) { sessions[i] = s } else { sessions.insert(s, at: 0) }
        if event == "Stop" { settle(id) }
    }

    // MARK: Responder

    /// Una sesión que ha terminado su turno se queda escuchando.
    func attach(_ id: String, _ link: Link, since: Double, event e: [String: Any] = [:]) {
        if let old = ears[id] {
            if old.since > since { link.reply(["decision": "bye"]); return }
            old.link.reply(["decision": "bye"])
        }
        ears[id] = (link, since)
        // Si Nox se ha reiniciado, la sesión vuelve a la lista por aquí.
        if !sessions.contains(where: { $0.id == id }) {
            let cwd = e["cwd"] as? String ?? ""
            var s = AgentSession(id: id, agent: "Claude Code", project: cwd.isEmpty ? "Sesión" : (cwd as NSString).lastPathComponent, cwd: cwd, state: .done)
            s.last = e["last_assistant_message"] as? String ?? ""; s.live = true
            if let t = e["nox_term"] as? [String: Any] { s.place = TermPlace(t) }
            sessions.append(s)
        }
        settle(id)
    }
    /// Deja de esperar mensajes para esa sesión, sin decirle nada.
    private func hush(_ id: String) { ears.removeValue(forKey: id)?.link.reply(["decision": "bye"]) }
    private func forget(_ id: String) {
        hush(id)
        if let q = queued.removeValue(forKey: id) { lost(id, q) }
        drafts[id] = nil; if replying == id { replying = nil }
    }
    private func idle(_ id: String) -> Bool { sessions.first { $0.id == id }.map { [.done, .idle, .error].contains($0.state) } ?? false }
    func canReply(_ s: AgentSession) -> Bool {
        guard s.agent == "Claude Code", s.live, s.state != .waiting else { return false }
        return ears[s.id] != nil || (SettingsModel.shared.replies && (s.state == .working || s.state == .thinking))
    }
    /// Envía lo escrito. Si está trabajando, espera a que acabe.
    func say(_ id: String) {
        if Dictation.shared.phase != .off { Dictation.shared.cancel() }
        let text = (drafts[id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        queued[id] = queued[id].map { $0 + "\n" + text } ?? text; drafts[id] = ""
        Sound.play(.pop); flush(id)
    }
    func unqueue(_ id: String) {
        guard let q = queued.removeValue(forKey: id) else { return }
        let now = drafts[id] ?? ""; drafts[id] = now.isEmpty ? q : q + " " + now
    }
    private func flush(_ id: String) {
        guard let text = queued[id], let ear = ears[id], idle(id), let i = sessions.firstIndex(where: { $0.id == id }) else { return }
        ears[id] = nil
        guard ear.link.reply(["decision": "say", "text": text]) else { settle(id); return }
        queued[id] = nil
        sessions[i].state = .thinking; sessions[i].prompt = text; sessions[i].steps = []; sessions[i].changes = []; sessions[i].last = ""
        sessions[i].plus = 0; sessions[i].minus = 0; sessions[i].updated = Date()
        NoxApp.shared.gain(1, count: "mensajes")
    }
    /// Al acabar un turno llegan a la vez el aviso y la escucha: se deja un momento antes de entregar.
    private func settle(_ id: String) {
        guard queued[id] != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { MainActor.assumeIsolated { self.flush(id) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { MainActor.assumeIsolated {
            guard self.ears[id] == nil, self.idle(id), let q = self.queued[id] else { return }
            self.unqueue(id); self.lost(id, q)
        } }
    }
    private func lost(_ id: String, _ text: String) {
        let name = sessions.first { $0.id == id }?.project ?? "la sesión"
        NoxApp.shared.say(Toast(title: "\(name) no recibió tu mensaje", text: String(text.prefix(100)), mood: .sad, button: "Copiar", action: {
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
        }, seconds: 12))
    }
    /// Hay algo a medio escribir: el panel no se cierra solo.
    var writing: Bool { sessions.contains { !(drafts[$0.id] ?? "").isEmpty } }

    private func show(_ p: Int, _ m: Int) {
        guard p + m > 0 else { return }
        tally = (p, m); tallyID += 1; let id = tallyID
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { MainActor.assumeIsolated { if self.tallyID == id { self.tally = nil } } }
    }
    private func finished(_ s: AgentSession) {
        NoxApp.shared.gain(4, habit: "maker", count: "tareas")
        if NoxApp.shared.save.fruit < 20 { NoxApp.shared.save.fruit += 1 }
        // Con un mensaje tuyo en cola aún no ha terminado: sigue enseguida.
        guard queued[s.id] == nil, !s.hidden else { return }
        Telegram.shared.tell(s, "Ha terminado.")
        // Con sitio, lo celebra con la escena; si no, el aviso de siempre.
        if NoxApp.shared.save.cheer, Charge.shared.free {
            Charge.shared.cheer(project: s.project, agent: s.agent, line: s.last, plus: s.plus, minus: s.minus, sound: true)
            NoxApp.shared.feel(.happy, Charge.length("hecho") + 2); return
        }
        Sound.play(.done)
        notify(s, title: "\(s.project): terminado", text: s.last.isEmpty ? "\(s.agent) ha acabado." : s.last, mood: .happy)
    }
    private func notify(_ s: AgentSession, title: String, text: String, mood: Mood) {
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        NoxApp.shared.say(Toast(title: title, text: String(line.prefix(120)), mood: mood, button: "Ver", action: { NoxApp.shared.show(.agents) }))
    }

    func answer(_ ask: Ask, _ decision: String) {
        var reply: [String: Any] = ["decision": decision]
        if ask.kind == .question, decision == "allow" {
            reply["answers"] = Dictionary(ask.questions.map { q in
                (q.id, q.options.map(\.label).filter { picks[key(ask, q), default: []].contains($0) }.joined(separator: ", "))
            }, uniquingKeysWith: { a, _ in a })
        }
        ask.link.reply(reply)
        remove(ask, state: decision == "ask" ? .waiting : .working)
        if decision == "allow" || decision == "always" { NoxApp.shared.feel(.happy, 1.5); NoxApp.shared.gain(1, count: "permisos") }
        Sound.play(.pop)
    }
    func pick(_ ask: Ask, _ q: Question, _ option: String) {
        if q.multi { picks[key(ask, q), default: []].formSymmetricDifference([option]) } else { picks[key(ask, q)] = [option] }
        if ask.questions.count == 1, !q.multi { answer(ask, "allow") }
    }
    func ready(_ ask: Ask) -> Bool { ask.questions.allSatisfy { !(picks[key(ask, $0)] ?? []).isEmpty } }
    /// Cada tarjeta lleva sus propias respuestas, aunque dos agentes pregunten lo mismo.
    func key(_ ask: Ask, _ q: Question) -> String { "\(ask.id)|\(q.id)" }

    private func drop(_ link: Link) {
        if let id = ears.first(where: { $0.value.link === link })?.key { ears[id] = nil; return }
        if let a = asks.first(where: { $0.link === link }) { remove(a, state: .working) }
    }
    private func remove(_ ask: Ask, state: AgentSession.State) {
        asks.removeAll { $0.id == ask.id }
        ask.questions.forEach { picks[key(ask, $0)] = nil }
        if let i = sessions.firstIndex(where: { $0.id == ask.session }), !asks.contains(where: { $0.session == ask.session }) { sessions[i].state = state }
    }
    func prune() {
        // Un agente que no avisa al acabar: si lleva un rato callado, se da el turno por terminado, sin ruido.
        let calm = Date().addingTimeInterval(-90)
        for i in sessions.indices where sessions[i].quiet && sessions[i].updated < calm && [.thinking, .working].contains(sessions[i].state) { sessions[i].state = .done }
        let old = Date().addingTimeInterval(-1800)
        // Las que aún escuchan se quedan: puedes querer contestarles.
        let gone = sessions.filter { $0.updated < old && $0.state != .waiting && ears[$0.id] == nil }.map(\.id)
        if !gone.isEmpty { gone.forEach { drafts[$0] = nil; queued[$0] = nil }; sessions.removeAll { gone.contains($0.id) } }
    }
    /// Te lleva a la terminal de la sesión. Si ya había terminado, además la quita de la lista: ya la tienes delante, y vuelve sola cuando le escribas.
    func openTerminal(_ s: AgentSession, go: ((TermPlace) -> Void)? = nil) {
        if !pinned { NoxApp.shared.close() }
        if let go { go(s.place) } else { Jump.go(s.place) }
        if let now = sessions.first(where: { $0.id == s.id }), [.done, .idle, .error].contains(now.state) { dismiss([s.id]) }
    }
    /// «En la terminal»: deja la decisión allí y te lleva hasta ella.
    func hand(_ ask: Ask) {
        let s = sessions.first { $0.id == ask.session }
        answer(ask, "ask")
        if let s, asks.isEmpty { openTerminal(s) }
    }

    // MARK: Traducción de eventos

    private static let gemini = ["run_shell_command": "Bash", "read_file": "Read", "write_file": "Write", "replace": "Edit", "glob": "Glob", "search_file_content": "Grep", "grep_search": "Grep", "web_fetch": "WebFetch", "google_web_search": "WebSearch"]
    static func agentName(_ raw: String) -> String {
        ["claude": "Claude Code", "codex": "Codex", "gemini": "Gemini", "cursor": "Cursor", "copilot": "Copilot", "antigravity": "Antigravity", "hermes": "Hermes", "muse": "Muse Code", "opencode": "OpenCode", "amp": "Amp"][raw] ?? raw.capitalized
    }
    static func file(_ i: [String: Any]) -> String { ((i["file_path"] ?? i["notebook_path"] ?? i["path"]) as? String).map { ($0 as NSString).lastPathComponent } ?? "" }
    static func step(_ tool: String, _ i: [String: Any]) -> Step {
        func s(_ k: String) -> String { i[k] as? String ?? "" }
        switch tool {
        case "Bash": return Step(icon: "terminal", text: s("description").isEmpty ? s("command") : s("description"))
        case "Read": return Step(icon: "doc.text", text: "Lee \(file(i))")
        case "Edit", "MultiEdit", "NotebookEdit": return Step(icon: "pencil", text: "Edita \(file(i))")
        case "Write": return Step(icon: "square.and.pencil", text: "Escribe \(file(i))")
        case "apply_patch": return Step(icon: "pencil", text: "Edita archivos")
        case "Glob", "Grep": return Step(icon: "magnifyingglass", text: "Busca \(s("pattern"))")
        case "WebFetch", "WebSearch": return Step(icon: "globe", text: "Consulta \(s("query").isEmpty ? s("url") : s("query"))")
        case "Agent", "Task": return Step(icon: "person.2", text: s("description").isEmpty ? "Lanza un agente" : s("description"))
        case "AskUserQuestion": return Step(icon: "questionmark.bubble", text: "Te pregunta algo")
        case "ExitPlanMode": return Step(icon: "list.bullet", text: "Presenta su plan")
        default: return Step(icon: "wrench", text: tool.replacingOccurrences(of: "mcp__", with: "").replacingOccurrences(of: "__", with: " · "))
        }
    }
    static func ask(event: String, tool: String, input: [String: Any], raw: [String: Any], session: AgentSession, link: Link) -> Ask? {
        func make(_ k: Ask.Kind, _ t: String) -> Ask { Ask(session: session.id, project: session.project, kind: k, title: t, link: link) }
        if event == "PreToolUse" {
            var seen = Set<String>()
            let qs = (input["questions"] as? [[String: Any]] ?? []).compactMap { q -> Question? in
                guard let text = q["question"] as? String, let opts = q["options"] as? [[String: Any]] else { return nil }
                return Question(id: text, options: opts.map { ($0["label"] as? String ?? "", $0["description"] as? String ?? "") }, multi: q["multiSelect"] as? Bool ?? false)
            }.filter { seen.insert($0.id).inserted }
            guard !qs.isEmpty else { return nil }
            var a = make(.question, "\(session.agent) te pregunta"); a.questions = qs
            return a
        }
        if tool == "ExitPlanMode" {
            var a = make(.plan, "\(session.agent) propone un plan"); a.code = input["plan"] as? String ?? ""
            return a
        }
        var a: Ask
        // Lo que acompaña a la orden y cambia lo que apruebas (sin aislamiento, en segundo plano, reemplazar todo…).
        func rest(_ shown: Set<String>) -> String {
            input.filter { !shown.contains($0.key) }.sorted { $0.key < $1.key }.compactMap { k, v -> String? in
                if let n = v as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue ? k : nil }
                return "\(k): \(String(describing: v).prefix(40))"
            }.joined(separator: ", ")
        }
        switch tool {
        case "Bash": a = make(.permission, "\(session.agent) quiere ejecutar un comando"); a.code = input["command"] as? String ?? ""; a.extra = rest(["command", "description"])
        case "apply_patch": a = make(.permission, "\(session.agent) quiere cambiar archivos"); a.code = input["command"] as? String ?? ""; a.extra = rest(["command"])
        case "Edit":
            a = make(.permission, "\(session.agent) quiere editar \(file(input))")
            a.code = input["file_path"] as? String ?? ""
            a.removed = input["old_string"] as? String ?? ""; a.added = input["new_string"] as? String ?? ""; a.extra = rest(["file_path", "old_string", "new_string"])
        case "Write":
            a = make(.permission, "\(session.agent) quiere escribir \(file(input))")
            a.code = input["file_path"] as? String ?? ""; a.added = input["content"] as? String ?? ""; a.extra = rest(["file_path", "content"])
        default:
            a = make(.permission, "\(session.agent) quiere usar \(tool.replacingOccurrences(of: "mcp__", with: "").replacingOccurrences(of: "__", with: " · "))")
            let d = try? JSONSerialization.data(withJSONObject: input, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            a.code = d.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        }
        let adds = (raw["permission_suggestions"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "addRules" && $0["behavior"] as? String == "allow" }
        let rules = adds.flatMap { $0["rules"] as? [[String: Any]] ?? [] }
            .map { r in (r["toolName"] as? String ?? "") + ((r["ruleContent"] as? String).map { "(\($0))" } ?? "") }
        // También dónde se guarda: no es lo mismo este proyecto que todos.
        let places = Set(adds.compactMap { $0["destination"] as? String }).map { ["localSettings": "solo en este proyecto", "projectSettings": "en los ajustes compartidos del proyecto", "userSettings": "en todos tus proyectos", "session": "solo en esta sesión"][$0] ?? $0 }.sorted()
        if !rules.isEmpty { a.rule = rules.joined(separator: ", ") + (places.isEmpty ? "" : " · " + places.joined(separator: ", ")) }
        return a
    }
}

/// Un agente de terminal y dónde guarda sus avisos.
struct HookTarget: Identifiable {
    /// Cómo quiere cada agente que se le apunten los avisos.
    enum Shape { case groups, flat, bash, named, yaml, plugin }
    let id: String, name: String, file: String
    let events: [String], waits: Set<String>   // los que esperan tu respuesta
    var unit = 1                               // segundos; Gemini cuenta en milisegundos
    var note = "Empieza una sesión nueva para verla en el notch."
    var shape = Shape.groups
    var top: [String: Int] = [:]               // lo que su archivo necesita además de los avisos
    var probe: [String] = []                   // lo que delata que está instalado, si no es la carpeta del archivo

    static let claude = HookTarget(id: "claude", name: "Claude Code", file: ".claude/settings.json",
        events: ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "PermissionRequest", "Notification", "Stop", "StopFailure", "SessionEnd"], waits: ["PermissionRequest", "PreToolUse"])
    static let codex = HookTarget(id: "codex", name: "Codex", file: ".codex/hooks.json",
        events: ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest", "Stop", "SessionEnd"], waits: ["PermissionRequest"],
        note: "Falta un paso: abre Codex, escribe /hooks y marca los de Nox como de confianza.")
    static let gemini = HookTarget(id: "gemini", name: "Gemini", file: ".gemini/settings.json",
        events: ["SessionStart", "BeforeAgent", "BeforeTool", "AfterTool", "AfterAgent", "Notification", "SessionEnd"], waits: [], unit: 1000)
    // De aquí abajo Nox solo mira: no se apunta a ningún aviso con el que pudiera decidir un permiso.
    static let cursor = HookTarget(id: "cursor", name: "Cursor", file: ".cursor/hooks.json",
        events: ["sessionStart", "beforeSubmitPrompt", "postToolUse", "afterFileEdit", "stop", "sessionEnd"], waits: [],
        note: "Reinicia Cursor para que lo cargue.", shape: .flat, top: ["version": 1])
    static let copilot = HookTarget(id: "copilot", name: "Copilot CLI", file: ".copilot/hooks/nox.json",
        events: ["sessionStart", "userPromptSubmitted", "preToolUse", "postToolUse", "postToolUseFailure", "notification", "agentStop", "sessionEnd"], waits: [],
        note: "Copilot lo lee al arrancar: abre una sesión nueva.", shape: .bash, top: ["version": 1], probe: [".copilot"])
    static let antigravity = HookTarget(id: "antigravity", name: "Antigravity", file: ".gemini/config/hooks.json",
        events: ["SessionStart", "PreInvocation", "PostToolUse", "Stop"], waits: [], shape: .named, probe: [".gemini/antigravity*", ".antigravity", "/Applications/Antigravity.app"])
    static let hermes = HookTarget(id: "hermes", name: "Hermes", file: ".hermes/config.yaml",
        events: ["on_session_start", "pre_llm_call", "pre_tool_call", "post_tool_call", "on_session_end"], waits: [],
        note: "Hermes te pedirá permiso la primera vez que use cada aviso.", shape: .yaml)
    static let muse = HookTarget(id: "muse", name: "Muse Code", file: ".config/muse/settings.json",
        events: ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "Notification", "Stop", "StopFailure", "SessionEnd"], waits: [], top: ["schema_version": 1])
    static let opencode = HookTarget(id: "opencode", name: "OpenCode", file: ".config/opencode/plugins/nox.js",
        events: ["session.created", "session.execution.started", "execute.before", "execute.after", "permission.asked", "session.idle"], waits: [],
        note: "OpenCode lo carga solo. Es experimental: está hecho con su documentación y no he podido probarlo con el programa.", shape: .plugin, probe: [".config/opencode"])
    static let amp = HookTarget(id: "amp", name: "Amp", file: ".config/amp/plugins/nox.js",
        events: ["session.start", "agent.start", "tool.result", "agent.end"], waits: [],
        note: "En Amp, pide «reload configuration» o ábrelo de nuevo. Es experimental: está hecho con su documentación y no he podido probarlo con el programa.", shape: .plugin, probe: [".config/amp"])
    static let all = [claude, codex, gemini, cursor, copilot, antigravity, hermes, muse, opencode, amp]

    var settings: URL {
        let env = ProcessInfo.processInfo.environment
        if id == "claude", let p = env["NOX_CLAUDE_SETTINGS"] { return URL(fileURLWithPath: p) }
        // En pruebas nunca se tocan los ajustes de verdad.
        if env["NOX_HOME"] != nil { return Store.home.appendingPathComponent("prueba-\(id).json") }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(file).resolvingSymlinksInPath()
    }
    var present: Bool {
        let fm = FileManager.default, home = fm.homeDirectoryForCurrentUser
        return (probe.isEmpty ? [(file as NSString).deletingLastPathComponent] : probe).contains { p in
            if p.hasPrefix("/") { return fm.fileExists(atPath: p) }
            guard p.hasSuffix("*") else { return fm.fileExists(atPath: home.appendingPathComponent(p).path) }
            let full = home.appendingPathComponent(String(p.dropLast())), start = full.lastPathComponent
            return ((try? fm.contentsOfDirectory(atPath: full.deletingLastPathComponent().path)) ?? []).contains { $0.hasPrefix(start) }
        }
    }
    /// Si de este agente Nox solo enseña la sesión, sin contestar permisos.
    var watchOnly: Bool { waits.isEmpty && id != "gemini" }
    func timeout(_ e: String) -> Int { (waits.contains(e) ? 300 : e.lowercased().replacingOccurrences(of: "_", with: "").hasSuffix("sessionend") ? 3 : 10) * unit }
}

/// Añade y quita los hooks de Nox en la configuración de cada agente. Siempre con copia previa.
enum HookInstaller {
    static var relay: URL { Store.home.appendingPathComponent("bin/nox-hook") }

    struct Problem: LocalizedError { let errorDescription: String? }

    private static func read(_ t: HookTarget) throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: t.settings.path) else { return [:] }
        guard let o = (try? JSONSerialization.jsonObject(with: Data(contentsOf: t.settings))) as? [String: Any] else {
            throw Problem(errorDescription: "No entiendo el archivo de ajustes de \(t.name), así que no lo he tocado.")
        }
        return o
    }
    /// Un aviso es de Nox si llama a su auxiliar, lo apunte el agente como lo apunte.
    private static func isOurs(_ d: [String: Any]) -> Bool {
        [d["command"], d["bash"]].contains { ($0 as? String ?? "").contains(relay.path) } || (d["hooks"] as? [[String: Any]] ?? []).contains(where: isOurs)
    }
    private static let mark = ("# >>> nox", "# <<< nox")
    private static func text(_ t: HookTarget) -> String { (try? String(contentsOf: t.settings, encoding: .utf8)) ?? "" }
    static func installed(_ t: HookTarget) -> Bool {
        if t.shape == .yaml { return text(t).contains(mark.0) }
        if t.shape == .plugin { return text(t).contains(relay.path) }
        let hooks = (try? read(t))?[t.shape == .named ? "nox" : "hooks"] as? [String: Any] ?? [:]
        return hooks.values.contains { ($0 as? [[String: Any]] ?? []).contains(where: isOurs) }
    }
    /// Las conexiones hechas con una versión anterior no tienen la escucha que hace falta para responder.
    static var replies: Bool {
        let hooks = (try? read(.claude))?["hooks"] as? [String: Any]
        return (hooks?["Stop"] as? [[String: Any]] ?? []).filter(isOurs).contains { ($0["hooks"] as? [[String: Any]] ?? []).contains { ($0["command"] as? String ?? "").hasSuffix("--listen") } }
    }
    static var connected: Set<String> { Set(HookTarget.all.filter(installed).map(\.id)) }
    /// Copia el auxiliar a una ruta fija para que los hooks sigan valiendo si mueves la app.
    static func refreshRelay() throws {
        guard let src = Bundle.main.url(forAuxiliaryExecutable: "nox-hook") else { throw Problem(errorDescription: "Falta nox-hook dentro de la app.") }
        let fm = FileManager.default
        try fm.createDirectory(at: relay.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tmp = relay.appendingPathExtension("nuevo")
        try? fm.removeItem(at: tmp)
        try fm.copyItem(at: src, to: tmp)
        guard rename(tmp.path, relay.path) == 0 else { throw Problem(errorDescription: "No pude copiar nox-hook.") }
    }
    static func install(_ t: HookTarget) throws { try refreshRelay(); try change(t, add: true) }
    static func remove(_ t: HookTarget) throws { try change(t, add: false) }

    private static var quoted: String { "'" + relay.path.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    /// Un aviso, escrito como lo espera cada agente.
    private static func entry(_ t: HookTarget, _ e: String) -> [String: Any] {
        let cmd = quoted + " --agent \(t.id)", time = t.timeout(e)
        switch t.shape {
        case .flat: return ["command": cmd, "timeout": time]
        case .bash: return ["type": "command", "bash": cmd + " --event \(e)", "timeoutSec": time]
        case .named where e.contains("Tool"): return ["matcher": "*", "hooks": [["type": "command", "command": cmd, "timeout": time]]]
        case .named: return ["type": "command", "command": cmd, "timeout": time]
        default:
            var ours: [[String: Any]] = [["type": "command", "command": cmd, "timeout": time]]
            if t.id == "claude", e == "Stop" { ours.append(["type": "command", "command": quoted + " --agent claude --listen", "asyncRewake": true, "timeout": 14400]) }
            return ["hooks": ours]
        }
    }
    /// Guarda una copia de los ajustes antes de tocarlos, o prepara su carpeta si aún no existen.
    private static func keep(_ t: HookTarget) throws {
        let fm = FileManager.default, settings = t.settings
        guard fm.fileExists(atPath: settings.path) else { try fm.createDirectory(at: settings.deletingLastPathComponent(), withIntermediateDirectories: true); return }
        let dir = Store.home.appendingPathComponent("copias")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd-HHmmss-SSS"
        // Si ya hay una copia con ese nombre no se pisa ni se falla: se numera.
        let name = "\(t.id)-\(f.string(from: Date()))", ext = t.shape == .yaml ? ".yaml" : t.shape == .plugin ? ".js" : ".json"
        var to = dir.appendingPathComponent(name + ext), n = 2
        while fm.fileExists(atPath: to.path) { to = dir.appendingPathComponent("\(name)-\(n)\(ext)"); n += 1 }
        try fm.copyItem(at: settings, to: to)
    }

    private static func change(_ t: HookTarget, add: Bool) throws {
        if t.shape == .yaml { try yaml(t, add: add); return }
        if t.shape == .plugin { try plugin(t, add: add); return }
        let settings = t.settings, key = t.shape == .named ? "nox" : "hooks"
        var root = try read(t)
        guard root[key] == nil || root[key] is [String: Any] else { throw Problem(errorDescription: "Los hooks de \(t.name) tienen un formato que no conozco.") }
        var hooks = root[key] as? [String: Any] ?? [:]
        for e in Set(t.events).union(hooks.keys) {
            guard hooks[e] == nil || hooks[e] is [[String: Any]] else { continue }
            var groups = (hooks[e] as? [[String: Any]] ?? []).filter { !isOurs($0) }
            if add, t.events.contains(e) { groups.append(entry(t, e)) }
            hooks[e] = groups.isEmpty ? nil : groups
        }
        root[key] = hooks.isEmpty ? nil : hooks
        if add { for (k, v) in t.top where root[k] == nil { root[k] = v } }
        if !add, !FileManager.default.fileExists(atPath: settings.path) { return }
        try keep(t)
        // El archivo de Copilot lo creó Nox: si ya no le queda nada dentro, se va (su copia queda guardada).
        if !add, t.shape == .bash, hooks.isEmpty, Set(root.keys).isSubset(of: Set(t.top.keys)) { try FileManager.default.removeItem(at: settings); return }
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: settings, options: .atomic)
    }

    /// Hermes guarda sus ajustes en YAML: Nox añade un bloque marcado al final y, al desconectar, quita ese bloque y nada más.
    private static func yaml(_ t: HookTarget, add: Bool) throws {
        let fm = FileManager.default, settings = t.settings, exists = fm.fileExists(atPath: settings.path)
        guard !exists || (try? String(contentsOf: settings, encoding: .utf8)) != nil else { throw Problem(errorDescription: "No pude leer los ajustes de \(t.name), así que no los he tocado.") }
        var text = text(t)
        if let a = text.range(of: mark.0), let b = text.range(of: mark.1, range: a.upperBound..<text.endIndex) {
            var end = b.upperBound
            if end < text.endIndex, text[end] == "\n" { end = text.index(after: end) }
            text.removeSubrange(a.lowerBound..<end)
        } else if !add { return }
        if add {
            guard text.range(of: #"(?m)^hooks\s*:"#, options: .regularExpression) == nil else {
                throw Problem(errorDescription: "\(t.name) ya tiene avisos propios en su config.yaml y no sé mezclarlos sin riesgo, así que no lo he tocado.")
            }
            let cmd = (quoted + " --agent \(t.id)").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            if !text.isEmpty, !text.hasSuffix("\n") { text += "\n" }
            text += mark.0 + " (lo pone y lo quita Nox: no lo edites a mano)\nhooks:\n"
            for e in t.events { text += "  \(e):\n    - command: \"\(cmd)\"\n      timeout: \(t.timeout(e))\n" }
            text += mark.1 + "\n"
        }
        try keep(t)
        try Data(text.utf8).write(to: settings, options: .atomic)
    }

    /// OpenCode y Amp no llaman a un programa: cargan un archivo de código. Nox deja el suyo, que solo mira y reenvía.
    private static func plugin(_ t: HookTarget, add: Bool) throws {
        let fm = FileManager.default, settings = t.settings, exists = fm.fileExists(atPath: settings.path)
        // Solo se pisa o se borra un archivo que puso Nox.
        guard !exists || text(t).hasPrefix("// Nox:") else { throw Problem(errorDescription: "Ya hay un archivo \(settings.lastPathComponent) de \(t.name) que no es de Nox, así que no lo he tocado.") }
        if !add { if exists { try keep(t); try fm.removeItem(at: settings) }; return }
        let hook = String(data: (try? JSONSerialization.data(withJSONObject: [relay.path], options: [.withoutEscapingSlashes])) ?? Data(), encoding: .utf8)!.dropFirst().dropLast()
        try keep(t)
        try Data((t.id == "amp" ? Self.amp : Self.opencode).replacingOccurrences(of: "\"HOOK\"", with: String(hook)).utf8).write(to: settings, options: .atomic)
    }
    private static let sender = """
    import { spawn } from "node:child_process"
    const HOOK = "HOOK"
    // Manda un evento al auxiliar de Nox. Si algo falla, no pasa nada: el agente sigue igual.
    function send(agent, o) {
      try {
        const p = spawn(HOOK, ["--agent", agent], { stdio: ["pipe", "ignore", "ignore"] })
        p.on("error", () => {}); p.stdin.on("error", () => {}); p.stdin.end(JSON.stringify(o))
      } catch {}
    }

    """
    private static let amp = "// Nox: enseña tus sesiones de Amp en el notch. Solo mira: no decide nada ni cambia lo que hace Amp.\n" + sender + """
    export default function (amp) {
      const cwd = () => { try { const r = amp.system.workspaceRoot; return r ? amp.helpers.filePathFromURI(r) : "" } catch { return "" } }
      const on = (name, fn) => { try { amp.on(name, (event) => { try { fn(event) } catch {} }) } catch {} }
      const base = (e, name) => ({ hook_event_name: name, session_id: e.thread.id, cwd: cwd() })
      on("session.start", (e) => send("amp", base(e, "SessionStart")))
      on("agent.start", (e) => send("amp", { ...base(e, "UserPromptSubmit"), prompt: String(e.message ?? "").slice(0, 4000) }))
      on("tool.result", (e) => {
        const input = { ...(e.input && typeof e.input === "object" ? e.input : {}) }
        try { const c = amp.helpers.shellCommandFromToolCall(e); if (c) input.command = c.command } catch {}
        try { const f = amp.helpers.filesModifiedByToolCall(e); if (f && f[0]) input.file_path = amp.helpers.filePathFromURI(f[0]) } catch {}
        send("amp", { ...base(e, e.status === "error" ? "PostToolUseFailure" : "PostToolUse"), tool_name: e.tool, tool_input: input, tool_use_id: e.toolUseID })
      })
      on("agent.end", (e) => send("amp", base(e, "Stop")))
    }

    """
    private static let opencode = "// Nox: enseña tus sesiones de OpenCode en el notch. Solo mira: no decide nada ni cambia lo que hace OpenCode.\nimport { Plugin } from \"@opencode/plugin\"\n" + sender + """
    export default Plugin.define({
      id: "nox",
      async setup(ctx) {
        const cwd = () => { try { return ctx.location.directory || "" } catch { return "" } }
        const base = (id, name) => ({ hook_event_name: name, session_id: id, cwd: cwd() })
        const tool = (e, name) => send("opencode", { ...base(e.sessionID, name), tool_name: e.tool, tool_input: e.input && typeof e.input === "object" ? e.input : {}, tool_use_id: e.id })
        try { ctx.tool.hook("execute.before", (e) => { try { tool(e, "PreToolUse") } catch {} }) } catch {}
        try {
          ctx.tool.hook("execute.after", (e) => {
            try { const s = typeof e.status === "string" ? e.status : e.status?.type ?? e.status?.status; tool(e, s === "error" ? "PostToolUseFailure" : "PostToolUse") } catch {}
          })
        } catch {}
        const names = {
          "session.created": "SessionStart", "session.execution.started": "UserPromptSubmit", "session.idle": "Stop", "session.execution.failed": "StopFailure",
          "permission.asked": "Notification", "session.deleted": "SessionEnd", "session.archived": "SessionEnd",
        }
        const stop = new AbortController()
        void (async () => {
          try {
            for await (const ev of ctx.event.subscribe({ signal: stop.signal })) {
              try {
                const id = ev.data?.sessionID, name = names[ev.type]
                if (!id || !name) continue
                send("opencode", { ...base(id, name), ...(ev.type === "permission.asked" ? { notification_type: "permission_prompt" } : {}), ...(name === "UserPromptSubmit" ? { nox_repeat: true } : {}) })
              } catch {}
            }
          } catch {}
        })()
        return () => stop.abort()
      },
    })

    """
}
