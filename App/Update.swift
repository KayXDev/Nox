// Avisa cuando hay una versión nueva y la instala con un clic.
import AppKit
import Security
import SwiftUI

@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()
    struct Release: Equatable { var version: String, dmg: URL, page: URL }
    @Published var found: Release?
    @Published var busy = false
    @Published var note = ""
    private var timer: Timer?

    nonisolated static var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }
    /// En pruebas se puede apuntar a otro sitio; fuera de ellas, siempre a las versiones publicadas en GitHub.
    nonisolated static var testing: Bool { ProcessInfo.processInfo.environment["NOX_HOME"] != nil }
    nonisolated static var source: URL {
        if testing, let u = ProcessInfo.processInfo.environment["NOX_UPDATE_URL"].flatMap(URL.init(string:)) { return u }
        return URL(string: "https://api.github.com/repos/KayXDev/Nox/releases/latest")!
    }

    /// Compara versiones por números: 0.10.0 es más nueva que 0.9.4.
    nonisolated static func newer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int] { s.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 } }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
    /// Lee la respuesta de GitHub. Solo vale un Nox.dmg servido por GitHub desde este repositorio.
    nonisolated static func parse(_ data: Data, local: Bool = false) -> Release? {
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], o["draft"] as? Bool != true, o["prerelease"] as? Bool != true,
              // El nombre de la versión: «v1.2.3», y también «1.2.3» o «v.1.2.3», que es fácil que se escape al publicarla a mano.
              let tag = o["tag_name"] as? String, tag.range(of: #"^[vV]?\.?[0-9]+(\.[0-9]+){1,3}$"#, options: .regularExpression) != nil,
              let assets = o["assets"] as? [[String: Any]], let a = assets.first(where: { $0["name"] as? String == "Nox.dmg" }),
              let link = (a["browser_download_url"] as? String).flatMap(URL.init(string:)) else { return nil }
        let page = (o["html_url"] as? String).flatMap(URL.init(string:)) ?? URL(string: "https://github.com/KayXDev/Nox/releases/latest")!
        let fine = link.scheme == "https" && link.host == "github.com" && link.path.hasPrefix("/KayXDev/Nox/releases/download/")
        guard fine || (local && link.isFileURL) else { return nil }
        return Release(version: String(tag.drop { !$0.isNumber }), dmg: link, page: page.scheme == "https" && page.host == "github.com" ? page : URL(string: "https://github.com/KayXDev/Nox/releases/latest")!)
    }
    /// La app nueva tiene que estar firmada con el mismo certificado que esta; si no, no se instala sola.
    nonisolated static func sameSigner(_ app: URL) -> Bool {
        var me: SecCode?, mine: SecStaticCode?, rule: SecRequirement?, other: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &mine) == errSecSuccess, let mine,
              SecCodeCopyDesignatedRequirement(mine, [], &rule) == errSecSuccess, let rule,
              SecStaticCodeCreateWithPath(app as CFURL, [], &other) == errSecSuccess, let other else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(other, flags, rule) == errSecSuccess
    }

    func start() {
        guard !Self.testing else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { MainActor.assumeIsolated { self.tick() } }
        timer = Timer.scheduledTimer(withTimeInterval: 3 * 3600, repeats: true) { _ in MainActor.assumeIsolated { self.tick() } }
    }
    /// Una consulta al día como mucho.
    private func tick() {
        let app = NoxApp.shared
        guard app.save.updates, !busy, app.save.updateAsked.map({ Date().timeIntervalSince($0) > 20 * 3600 }) ?? true else { return }
        Task { await check() }
    }
    /// Pregunta a GitHub cuál es la última versión. No envía nada más que la propia consulta.
    @discardableResult func check(manual: Bool = false) async -> Bool {
        let app = NoxApp.shared
        app.save.updateAsked = Date()
        var r = URLRequest(url: Self.source, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept"); r.setValue("Nox", forHTTPHeaderField: "User-Agent")
        // Cada fallo dice lo que ha pasado de verdad: sin conexión, GitHub pidiendo calma o una versión que no se entiende.
        guard let (data, response) = try? await URLSession.shared.data(for: r) else {
            if manual { note = "No pude conectar con GitHub. Revisa tu conexión y prueba otra vez." }
            return false
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 200
        guard code == 200 else {
            if manual { note = code == 403 || code == 429 ? "GitHub pide esperar un rato antes de volver a preguntar." : code == 404 ? "Todavía no hay ninguna versión publicada." : "GitHub respondió con un error \(code). Prueba más tarde." }
            return false
        }
        guard let rel = Self.parse(data, local: Self.testing) else {
            if manual { note = "No entiendo la última versión publicada. Mírala en la página de versiones." }
            return false
        }
        guard Self.newer(rel.version, than: Self.current) else {
            found = nil; if manual { note = "Tienes la última versión (\(Self.current))." }
            return false
        }
        let fresh = found != rel
        found = rel; note = "Hay una versión nueva: \(rel.version)."
        if manual || (fresh && app.save.updateSeen != rel.version) {
            app.save.updateSeen = rel.version
            app.say(Toast(title: "\(app.save.name) \(rel.version) ya está", text: "Tienes la \(Self.current). Se instala y se vuelve a abrir.", mood: .happy, button: "Instalar", action: { Updater.shared.install() }, seconds: 14))
        }
        return true
    }

    /// Baja la versión, comprueba que es de quien dice ser, la pone en el sitio de esta y vuelve a abrir.
    func install(relaunch: Bool = true, done: (@MainActor (Bool) -> Void)? = nil) {
        guard let rel = found, !busy else { done?(false); return }
        busy = true; note = "Bajando la versión \(rel.version)…"
        let app = NoxApp.shared
        app.say(Toast(title: "Bajando \(app.save.name) \(rel.version)", text: "En cuanto esté, se cierra y se vuelve a abrir.", mood: .think, seconds: 8))
        let target = Bundle.main.bundleURL, home = Store.home, current = Self.current
        Task {
            let fail = await Task.detached(priority: .utility) { await Self.fetch(rel, into: target, home: home, current: current) }.value
            self.busy = false
            if let fail {
                self.note = fail
                app.say(Toast(title: "No pude instalarla sola", text: fail, mood: .sad, button: "Abrir la página", action: { NSWorkspace.shared.open(rel.page) }, seconds: 14))
                done?(false); return
            }
            self.note = "Instalada la \(rel.version)."; self.found = nil
            done?(true)
            guard relaunch else { return }
            // Se abre de nuevo cuando esta ya se ha cerrado.
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", target.path]
            try? p.run(); NSApp.terminate(nil)
        }
    }

    /// Devuelve el motivo si algo falla; nil si la app nueva ya está en su sitio.
    nonisolated static func fetch(_ rel: Release, into target: URL, home: URL, current: String) async -> String? {
        let fm = FileManager.default
        let work = home.appendingPathComponent("actualizacion"), dmg = work.appendingPathComponent("Nox.dmg"), mount = work.appendingPathComponent("disco")
        try? fm.removeItem(at: work)
        do { try fm.createDirectory(at: mount, withIntermediateDirectories: true) } catch { return "No pude preparar la descarga." }
        defer { try? fm.removeItem(at: work) }
        do {
            if rel.dmg.isFileURL { try fm.copyItem(at: rel.dmg, to: dmg) } else {
                let (tmp, response) = try await URLSession.shared.download(from: rel.dmg)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { return "GitHub no me dio el archivo." }
                try fm.moveItem(at: tmp, to: dmg)
            }
        } catch { return "No pude bajar el archivo." }
        guard (try? await runTool("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path, dmg.path], limit: 120)) != nil,
              fm.fileExists(atPath: mount.appendingPathComponent("Nox.app/Contents/Info.plist").path) else { return "El archivo descargado no se abre." }
        defer { _ = Process.launch("/usr/bin/hdiutil", ["detach", "-force", mount.path]) }
        let fresh = mount.appendingPathComponent("Nox.app")
        let info = NSDictionary(contentsOf: fresh.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier, let v = info?["CFBundleShortVersionString"] as? String, newer(v, than: current) else { return "Lo descargado no es una versión más nueva de Nox." }
        guard sameSigner(fresh) else { return "No está firmada como esta copia. Instálala a mano desde la página." }
        // Se copia al lado y se cambia de golpe, para no quedarse nunca sin app.
        let dir = target.deletingLastPathComponent(), side = dir.appendingPathComponent(".Nox-nueva-\(ProcessInfo.processInfo.processIdentifier).app")
        guard target.pathExtension == "app", fm.isWritableFile(atPath: dir.path), !target.path.contains("/AppTranslocation/") else { return "No puedo escribir donde está instalada. Instálala a mano desde la página." }
        try? fm.removeItem(at: side)
        do {
            try fm.copyItem(at: fresh, to: side)
            guard sameSigner(side) else { try? fm.removeItem(at: side); return "La copia no quedó bien. Instálala a mano desde la página." }
            _ = try fm.replaceItemAt(target, withItemAt: side)
        } catch { try? fm.removeItem(at: side); return "No pude poner la versión nueva en su sitio." }
        return nil
    }
}

extension Process {
    /// Lanza un programa y espera a que acabe, sin leer lo que escribe.
    @discardableResult static func launch(_ path: String, _ args: [String]) -> Int32 {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return -1 }
        p.waitUntilExit(); return p.terminationStatus
    }
}

extension Dev {
    /// Instala de verdad una versión de prueba sobre esta copia (--updatetest, con NOX_HOME y NOX_UPDATE_URL).
    static func updatetest() {
        guard Updater.testing else { print("Falta NOX_HOME"); exit(2) }
        NoxApp.shared.save.sound = false
        Task { @MainActor in
            let had = await Updater.shared.check(manual: true)
            print("versión de esta copia: \(Updater.current); hay nueva: \(had ? Updater.shared.found?.version ?? "?" : "no")")
            guard had else { exit(3) }
            Updater.shared.install(relaunch: false) { ok in print(ok ? "instalada" : "rechazada: \(Updater.shared.note)"); exit(ok ? 0 : 1) }
        }
        RunLoop.main.run(until: Date().addingTimeInterval(120)); exit(4)
    }
}
