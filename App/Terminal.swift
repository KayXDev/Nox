// Dónde corre cada sesión y cómo llegar hasta ahí.
import AppKit

struct TermPlace: Equatable {
    var app = "", tty = "", dir = ""
    /// La sesión dentro de la app de Claude, si corre ahí.
    var host = ""
    init() {}
    init(_ o: [String: Any]) {
        app = o["app"] as? String ?? ""; dir = o["dir"] as? String ?? ""
        // El nombre de la terminal acaba dentro de un guion de AppleScript: solo se acepta con su forma exacta.
        let t = o["tty"] as? String ?? ""
        if t.range(of: #"^ttys[0-9]{1,6}$"#, options: .regularExpression) != nil { tty = "/dev/" + t }
        // Acaba dentro de un enlace: igual, solo con su forma exacta.
        let h = o["host"] as? String ?? ""
        if h.range(of: #"^local_[A-Za-z0-9-]{1,64}$"#, options: .regularExpression) != nil { host = h }
    }
    @MainActor var name: String {
        guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else { return "la terminal" }
        return FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: "")
    }
}

@MainActor
enum Jump {
    static let editors: Set<String> = ["com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.todesktop.230313mzl4w4u92", "com.exafunction.windsurf", "com.vscodium", "dev.zed.Zed"]
    /// Lo de siempre, por si no se sabe desde dónde corre la sesión.
    private static let guess = ["com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable", "com.apple.Terminal", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "com.anthropic.claudefordesktop"]

    static func terminal(_ tty: String) -> String { """
        tell application id "com.apple.Terminal"
            repeat with w in windows
                try
                    repeat with t in tabs of w
                        if tty of t is "\(tty)" then
                            set miniaturized of w to false
                            set selected of t to true
                            set index of w to 1
                            activate
                            return "sí"
                        end if
                    end repeat
                end try
            end repeat
        end tell
        return "no"
        """ }
    static func iterm(_ tty: String) -> String { """
        tell application id "com.googlecode.iterm2"
            repeat with w in windows
                repeat with t in tabs of w
                    repeat with s in sessions of t
                        if tty of s is "\(tty)" then
                            select w
                            tell t to select
                            tell s to select
                            activate
                            return "sí"
                        end if
                    end repeat
                end repeat
            end repeat
        end tell
        return "no"
        """ }

    static let claudeApp = "com.anthropic.claudefordesktop"
    /// El enlace que abre una sesión concreta en la app de Claude: trae su ventana, o la abre en la principal.
    static func link(_ p: TermPlace) -> URL? {
        p.app == claudeApp && !p.host.isEmpty ? URL(string: "claude://code/continue?session=\(p.host)") : nil
    }

    static func go(_ p: TermPlace, done: (@MainActor @Sendable (Bool) -> Void)? = nil) {
        // En la app de Claude no basta con traerla delante: puede tener varias ventanas y muchas sesiones.
        if let u = link(p), let a = NSWorkspace.shared.urlForApplication(withBundleIdentifier: claudeApp) {
            let c = NSWorkspace.OpenConfiguration(); c.activates = true
            NSWorkspace.shared.open([u], withApplicationAt: a, configuration: c) { _, e in
                let ok = e == nil
                Task { @MainActor in if !ok { front(claudeApp) }; done?(ok) }
            }
            return
        }
        if !p.tty.isEmpty, p.app == "com.apple.Terminal" || p.app == "com.googlecode.iterm2" {
            let app = p.app, name = p.name
            Script.run(app == "com.apple.Terminal" ? terminal(p.tty) : iterm(p.tty)) { r in
                if r != "sí" { front(app) }
                if r == nil {
                    NoxApp.shared.say(Toast(title: "No pude ir a la pestaña", text: "Permite que Nox controle \(name) en Automatización.", mood: .sad, button: "Abrir", action: {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                    }, seconds: 10))
                }
                done?(r == "sí")
            }
            return
        }
        // Los editores llevan delante la ventana que ya tenga abierta esa carpeta.
        var isDir: ObjCBool = false
        if editors.contains(p.app), !p.dir.isEmpty, FileManager.default.fileExists(atPath: p.dir, isDirectory: &isDir), isDir.boolValue,
           let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: p.app) {
            NSWorkspace.shared.open([URL(fileURLWithPath: p.dir)], withApplicationAt: u, configuration: NSWorkspace.OpenConfiguration()); return
        }
        if !p.app.isEmpty, front(p.app) { return }
        for id in guess where front(id) { return }
    }
    /// Trae delante una app que ya esté abierta; nunca abre una que no lo esté.
    @discardableResult private static func front(_ id: String) -> Bool {
        guard let a = NSRunningApplication.runningApplications(withBundleIdentifier: id).first, let u = a.bundleURL else { return false }
        let c = NSWorkspace.OpenConfiguration(); c.activates = true
        NSWorkspace.shared.openApplication(at: u, configuration: c); return true
    }
}
