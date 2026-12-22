// nox-hook: lleva los eventos de Claude Code, Codex y Gemini a Nox por un socket local.
// Si Nox no está abierto termina sin decidir nada, y el agente sigue como siempre.
import Foundation

let args = CommandLine.arguments
let agent = args.firstIndex(of: "--agent").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? "claude"

let listening = args.contains("--listen")

func quit() -> Never {
    // Gemini espera siempre un JSON; vacío significa «sin opinión».
    if agent == "gemini" { FileHandle.standardOutput.write(Data("{}".utf8)) }
    exit(0)
}

let env = ProcessInfo.processInfo.environment
if env["NOX_IGNORE"] != nil { quit() }
signal(SIGPIPE, SIG_IGN)

let input = FileHandle.standardInput.readDataToEndOfFile()
guard var event = (try? JSONSerialization.jsonObject(with: input)) as? [String: Any],
      let name = event["hook_event_name"] as? String else { quit() }

let tool = event["tool_name"] as? String ?? ""
let original = event["tool_input"] as? [String: Any] ?? [:]
let isQuestion = name == "PreToolUse" && tool == "AskUserQuestion"
let isPermission = name == "PermissionRequest"
if isPermission && tool == "AskUserQuestion" { quit() }

/// Desde qué app y qué pestaña corre el agente: se mira subiendo por los procesos que lo lanzaron.
func place() -> [String: Any] {
    var pid = getppid(), tty = "", app = ""
    for _ in 0..<20 where pid > 1 {
        var k = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride, mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &k, &size, nil, 0) == 0, size > 0 else { break }
        let dev = k.kp_eproc.e_tdev
        if tty.isEmpty, dev != -1, let n = devname(dev, S_IFCHR) { tty = String(cString: n) }
        var b = [CChar](repeating: 0, count: 4096)
        if proc_pidpath(pid, &b, UInt32(b.count)) > 0 {
            let p = String(cString: b)
            // La más alta es la ventana de verdad; las de en medio son ayudantes o el propio agente.
            if let r = p.range(of: ".app/"), let id = Bundle(path: String(p[..<r.lowerBound]) + ".app")?.bundleIdentifier { app = id }
        }
        pid = k.kp_eproc.e_ppid
    }
    if app.isEmpty || app == "com.anthropic.claude-code" { app = env["__CFBundleIdentifier"] ?? app }
    // La app de Claude dice a sus sesiones cuál son: con eso se puede volver a la ventana exacta.
    return ["tty": tty, "app": app, "dir": env["CLAUDE_PROJECT_DIR"] ?? event["cwd"] as? String ?? "", "host": env["CLAUDE_CODE_HOST_SESSION_ID"] ?? ""]
}
event["nox_term"] = place()
event["nox_agent"] = agent
event["nox_waits"] = isQuestion || isPermission
// De la respuesta solo viaja el parche (qué líneas cambiaron), nunca el archivo entero.
if name == "PostToolUse", let r = event["tool_response"] as? [String: Any], let p = r["structuredPatch"] as? [[String: Any]], !(p.isEmpty && r["type"] as? String == "create") {
    event["nox_patch"] = Array(p.prefix(200))
}
event["tool_response"] = nil
for k in ["last_assistant_message", "prompt_response"] { if let last = event[k] as? String { event[k] = String(last.prefix(4000)) } }

let home = env["NOX_HOME"] ?? NSHomeDirectory() + "/Library/Application Support/Nox"
let path = home + "/nox.sock"

/// Conecta con Nox y le manda una línea. Devuelve la conexión abierta, o nada si Nox no está.
func dial(_ line: Data) -> Int32? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8)
    guard bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { close(fd); return nil }
    withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: bytes) }
    let connected = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
    }
    guard connected == 0 else { close(fd); return nil }
    var send = timeval(tv_sec: 2, tv_usec: 0)
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &send, socklen_t(MemoryLayout<timeval>.size))
    let sent = line.withUnsafeBytes { raw -> Bool in
        var offset = 0
        while offset < raw.count {
            let n = write(fd, raw.baseAddress! + offset, raw.count - offset)
            if n <= 0 { return false }
            offset += n
        }
        return true
    }
    if !sent { close(fd); return nil }
    return fd
}

/// El proceso del agente: el primero hacia arriba que no es un intérprete de órdenes.
func owner() -> pid_t {
    var pid = getppid()
    for _ in 0..<5 {
        var b = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &b, UInt32(b.count)) > 0, ["sh", "bash", "zsh", "dash"].contains((String(cString: b) as NSString).lastPathComponent) else { break }
        var k = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride, mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &k, &size, nil, 0) == 0, size > 0 else { break }
        pid = k.kp_eproc.e_ppid
    }
    return pid
}
/// ¿Le han cerrado la entrada? Entonces la sesión se está yendo, y Claude Code esperaría a esta escucha para salir.
func leaving(_ pid: pid_t) -> Bool {
    if getppid() == 1 || kill(pid, 0) != 0 { return true }
    var s = socket_fdinfo(); let ss = Int32(MemoryLayout<socket_fdinfo>.size)
    if proc_pidfdinfo(pid, 0, PROC_PIDFDSOCKETINFO, &s, ss) == ss { return Int32(s.psi.soi_state) & 0x20 != 0 }      // SOI_S_CANTRCVMORE
    var p = pipe_fdinfo(); let ps = Int32(MemoryLayout<pipe_fdinfo>.size)
    if proc_pidfdinfo(pid, 0, PROC_PIDFDPIPEINFO, &p, ps) == ps { return p.pipeinfo.pipe_status & 0xA080 != 0 }     // EOF, DRAIN o DEAD
    return false
}
/// Se queda a la espera de lo que escribas en Nox para esta sesión. Salir con 2 despierta a Claude con ese texto.
func listen(_ line: Data) -> Never {
    let claude = owner()
    var lost: Date?, met = false
    while !leaving(claude) {
        guard let fd = dial(line) else {
            // Si Nox no estaba, no hay nada que esperar. Si se ha reiniciado, se le da un rato para volver.
            if !met { exit(0) }
            if lost == nil { lost = Date() }
            if Date().timeIntervalSince(lost!) > 90 { exit(0) }
            sleep(3); continue
        }
        met = true; lost = nil
        var reply = Data(), chunk = [UInt8](repeating: 0, count: 4096)
        while !reply.contains(10) {
            var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let r = poll(&p, 1, 2000)
            if r == 0 { if leaving(claude) { exit(0) }; continue }
            if r < 0 { if errno == EINTR { continue }; break }
            let n = read(fd, &chunk, chunk.count)
            if n <= 0 { break }
            reply.append(contentsOf: chunk[0..<n])
        }
        close(fd)
        guard reply.contains(10) else { sleep(1); continue }
        if let o = (try? JSONSerialization.jsonObject(with: reply)) as? [String: Any], o["decision"] as? String == "say", let text = o["text"] as? String, !text.isEmpty {
            FileHandle.standardError.write(Data("El usuario te ha escrito este mensaje desde Nox, la app de su notch. Atiéndelo como cualquier otro mensaje suyo:\n\n\(text)\n".utf8))
            exit(2)
        }
        exit(0)
    }
    exit(0)
}

let live = ["cli", "claude-desktop", "claude-vscode"].contains(env["CLAUDE_CODE_ENTRYPOINT"] ?? "")
event["nox_live"] = live
if listening {
    // Un `claude -p` de un script esperaría a que esto acabase: ahí no se escucha nunca.
    guard live, agent == "claude" else { quit() }
    event["nox_listen"] = true; event["nox_since"] = Date().timeIntervalSince1970
}
// Un comando de terminal también cambia código: se mira qué ha tocado.
let shell = ["Bash", "run_shell_command", "shell", "exec_command"].contains(tool), call = event["tool_use_id"] as? String ?? ""
let mirror = Mirror(home: home, session: event["session_id"] as? String ?? "sesion")
switch name {
case "PostToolUse", "PostToolUseFailure", "AfterTool":
    // Sin Nox abierto no hay a quién enseñárselo.
    guard let fd = dial(Data()) else { quit() }
    close(fd)
    if shell { let r = mirror.after(call); if !r.files.isEmpty { event["nox_files"] = r.files; event["nox_more"] = r.more } }
    else if let p = original["file_path"] as? String { mirror.absorb(p) }
case "UserPromptSubmit", "BeforeAgent": mirror.calm()
case "SessionEnd": mirror.remove()
default: break
}
guard var line = try? JSONSerialization.data(withJSONObject: event) else { quit() }
line.append(10)
if listening { listen(line) }
guard let fd = dial(line) else { quit() }
if shell, name == "PreToolUse" || name == "BeforeTool" { mirror.before(call, cwd: event["cwd"] as? String ?? "") }
guard isQuestion || isPermission else { quit() }

// Espera la decisión. El límite queda por debajo del tiempo que da Claude Code (300 s).
var wait = timeval(tv_sec: 285, tv_usec: 0)
setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
var reply = Data()
var chunk = [UInt8](repeating: 0, count: 4096)
while !reply.contains(10) {
    let n = read(fd, &chunk, chunk.count)
    if n <= 0 { quit() }
    reply.append(contentsOf: chunk[0..<n])
}
guard let answer = (try? JSONSerialization.jsonObject(with: reply)) as? [String: Any],
      let decision = answer["decision"] as? String else { quit() }

var output: [String: Any] = ["hookEventName": name]
if isQuestion {
    guard decision == "allow", let answers = answer["answers"] as? [String: String] else { quit() }
    var updated = original
    updated["answers"] = answers
    output["permissionDecision"] = "allow"
    output["updatedInput"] = updated
} else {
    switch decision {
    case "allow", "always":
        var body: [String: Any] = ["behavior": "allow"]
        if tool == "ExitPlanMode" { body["updatedInput"] = original }
        if decision == "always" {
            // Solo las reglas que propuso Claude Code y que Nox enseñó en la tarjeta.
            let rules = (event["permission_suggestions"] as? [[String: Any]] ?? []).filter {
                $0["type"] as? String == "addRules" && $0["behavior"] as? String == "allow"
            }
            if !rules.isEmpty { body["updatedPermissions"] = rules }
        }
        output["decision"] = body
    case "deny":
        output["decision"] = ["behavior": "deny", "message": "El usuario lo rechazó desde Nox."]
    default:
        quit()
    }
}
if let data = try? JSONSerialization.data(withJSONObject: ["hookSpecificOutput": output]) {
    FileHandle.standardOutput.write(data)
}
