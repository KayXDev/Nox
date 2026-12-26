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
    /// Por dónde va la instalación: bajando el archivo, poniéndolo en su sitio o ya lista. Mientras dura, la isla lo enseña.
    enum Phase { case idle, download, install, done }
    @Published var phase = Phase.idle
    @Published var progress = 0.0          // de 0 a 1, lo bajado
    @Published var got: Int64 = 0
    @Published var all: Int64 = 0
    @Published var coming = ""             // la versión que se está instalando
    private var run = 0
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
        // La isla enseña cómo va: se quita lo que haya delante para que se vea.
        app.toast = nil; if app.open { app.close() }
        run += 1; let mine = run, began = Date()
        coming = rel.version; progress = 0; got = 0; all = 0; phase = .download
        let target = Bundle.main.bundleURL, home = Store.home, current = Self.current
        Task {
            let fail = await Task.detached(priority: .utility) {
                await Self.fetch(rel, into: target, home: home, current: current) { part, got, all in
                    Task { @MainActor in
                        let u = Updater.shared
                        guard u.run == mine, u.phase != .idle else { return }
                        if part < 0 { u.progress = 1; u.phase = .install; u.note = "Instalando la versión \(rel.version)…" }
                        else { u.progress = max(u.progress, min(1, part)); u.got = got; u.all = all }
                    }
                }
            }.value
            self.busy = false
            if let fail {
                self.phase = .idle
                self.note = fail
                app.say(Toast(title: "No pude instalarla sola", text: fail, mood: .sad, button: "Abrir la página", action: { NSWorkspace.shared.open(rel.page) }, seconds: 14))
                done?(false); return
            }
            self.note = "Instalada la \(rel.version)."; self.found = nil
            done?(true)
            // Aunque baje en un suspiro, la escena se deja ver entera: la barra llena, el visto y entonces el reinicio.
            let short = max(0, 1.5 - Date().timeIntervalSince(began))
            if short > 0, relaunch { self.progress = 1; try? await Task.sleep(for: .milliseconds(Int(short * 1000))) }
            self.progress = 1; self.phase = .done
            if relaunch { Sound.play(.level) }
            try? await Task.sleep(for: .milliseconds(relaunch ? 1500 : 50))
            guard relaunch else { if self.run == mine { self.phase = .idle }; return }
            // Se abre de nuevo cuando esta ya se ha cerrado.
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", target.path]
            try? p.run(); NSApp.terminate(nil)
        }
    }

    /// Baja un archivo contando por dónde va. El temporal desaparece al volver, así que se mueve a su sitio antes.
    nonisolated static func pull(_ url: URL, to dest: URL, tell: @escaping @Sendable (Double, Int64, Int64) -> Void) async throws -> URLResponse {
        final class Watch: @unchecked Sendable { var seen: NSKeyValueObservation? }
        let watch = Watch()
        return try await withCheckedThrowingContinuation { (c: CheckedContinuation<URLResponse, Error>) in
            let task = URLSession.shared.downloadTask(with: url) { tmp, response, error in
                watch.seen = nil
                guard let tmp, let response else { c.resume(throwing: error ?? URLError(.unknown)); return }
                do { try FileManager.default.moveItem(at: tmp, to: dest); c.resume(returning: response) } catch { c.resume(throwing: error) }
            }
            watch.seen = task.observe(\.countOfBytesReceived) { t, _ in
                let all = t.countOfBytesExpectedToReceive
                if all > 0 { tell(Double(t.countOfBytesReceived) / Double(all), t.countOfBytesReceived, all) }
            }
            task.resume()
        }
    }

    /// Devuelve el motivo si algo falla; nil si la app nueva ya está en su sitio.
    /// `tell` va contando lo bajado (de 0 a 1, con los bytes) y avisa con −1 cuando empieza a instalar.
    nonisolated static func fetch(_ rel: Release, into target: URL, home: URL, current: String, tell: @escaping @Sendable (Double, Int64, Int64) -> Void = { _, _, _ in }) async -> String? {
        let fm = FileManager.default
        let work = home.appendingPathComponent("actualizacion"), dmg = work.appendingPathComponent("Nox.dmg"), mount = work.appendingPathComponent("disco")
        try? fm.removeItem(at: work)
        do { try fm.createDirectory(at: mount, withIntermediateDirectories: true) } catch { return "No pude preparar la descarga." }
        defer { try? fm.removeItem(at: work) }
        do {
            if rel.dmg.isFileURL { try fm.copyItem(at: rel.dmg, to: dmg); tell(1, 0, 0) } else {
                let response = try await pull(rel.dmg, to: dmg, tell: tell)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { return "GitHub no me dio el archivo." }
            }
        } catch { return "No pude bajar el archivo." }
        tell(-1, 0, 0)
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

extension Updater {
    /// La escena entera con una descarga de mentira, para verla sin que haya versión nueva (Ajustes → Momentos → Probar).
    func rehearse(_ version: String = "9.9.9", size: Int64 = 18_400_000) {
        guard phase == .idle, !busy else { return }
        let app = NoxApp.shared
        app.toast = nil; if app.open { app.close() }
        run += 1; let mine = run
        coming = version; progress = 0; got = 0; all = size; phase = .download
        Task {
            // Como una descarga de verdad: arranca despacio, coge ritmo y da algún tirón.
            let steps = 70
            for i in 1...steps where run == mine {
                let x = Double(i) / Double(steps), eased = x * x * (3 - 2 * x)
                progress = eased; got = Int64(Double(size) * eased)
                try? await Task.sleep(for: .milliseconds(i % 17 == 0 ? 160 : 40))
            }
            guard run == mine else { return }
            phase = .install; try? await Task.sleep(for: .milliseconds(1700))
            guard run == mine else { return }
            phase = .done; Sound.play(.level); try? await Task.sleep(for: .milliseconds(1700))
            if run == mine { phase = .idle }
        }
    }
    var title: String {
        let name = NoxApp.shared.save.name
        switch phase {
        case .done: return L("\(name) \(coming) está lista")
        case .install: return L("Instalando \(name) \(coming)")
        default: return L("Bajando \(name) \(coming)")
        }
    }
    var detail: String {
        switch phase {
        case .done: return L("Me cierro y vuelvo a abrirme")
        case .install: return L("Comprobando la firma y poniéndola en su sitio")
        default:
            guard all > 0 else { return L("Conectando con GitHub…") }
            let f = ByteCountFormatter(); f.countStyle = .file; f.allowedUnits = [.useMB]; f.zeroPadsFractionDigits = true
            return "\(f.string(fromByteCount: got)) / \(f.string(fromByteCount: all))"
        }
    }
}

/// La isla mientras se instala una versión: Nox se la come, la barra se llena con lo bajado y al final sale el visto.
struct UpdateView: View {
    @ObservedObject var up = Updater.shared
    @ObservedObject var app = NoxApp.shared
    static let violet = hex(0x9B8CFF), mint = hex(0x7CF5C0), green = hex(0x30E57E)
    var body: some View {
        let done = up.phase == .done
        HStack(spacing: 12) {
            Hero(mood: done ? .happy : up.phase == .install ? .think : .eat, width: 58, height: 53)
            VStack(alignment: .leading, spacing: 5) {
                Text(up.title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1).contentTransition(.opacity)
                UpdateBar(progress: up.progress, phase: up.phase).frame(height: 6)
                Text(up.detail).font(.system(size: 11)).monospacedDigit().foregroundStyle(soft).lineLimit(1).contentTransition(.numericText())
            }
            .animation(Ease.smooth, value: up.phase)
            UpdateDial(progress: up.progress, phase: up.phase).frame(width: 40, height: 40)
        }
        .padding(.horizontal, 18).padding(.top, app.notch.height - 1).frame(maxHeight: .infinity)
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(up.title + ". " + up.detail))
    }
}

/// La barra: se llena con un degradado y le cruza un brillo; instalando, el brillo va y viene por toda ella.
struct UpdateBar: View {
    var progress: Double
    var phase: Updater.Phase
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: phase == .done || Ease.calm)) { time in
            Fill(progress: progress, t: time.date.timeIntervalSinceReferenceDate, phase: phase)
        }
        .animation(.smooth(duration: 0.45), value: progress)
    }
    /// El relleno se anima solo entre un dato y el siguiente, así la barra no da saltos aunque la descarga los dé.
    private struct Fill: View, Animatable {
        var progress: Double
        var t: Double
        var phase: Updater.Phase
        var animatableData: Double { get { progress } set { progress = newValue } }
        var body: some View {
            Canvas { g, s in
                let r = s.height / 2, track = Path(roundedRect: CGRect(origin: .zero, size: s), cornerRadius: r)
                g.fill(track, with: .color(.white.opacity(0.13)))
                let done = phase == .done, w = max(s.height, s.width * (phase == .download ? min(1, max(0, progress)) : 1))
                let bar = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: s.height), cornerRadius: r)
                let colors = done ? [UpdateView.green, UpdateView.mint] : [UpdateView.violet, UpdateView.mint]
                g.fill(bar, with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: max(w, 1), y: 0)))
                guard !done else { return }
                // El brillo: una banda clara que cruza lo ya lleno; instalando, rebota de lado a lado.
                let band = max(26, w * 0.28)
                let x: Double = phase == .install ? (0.5 - 0.5 * cos(t * 3.2)) * (w - band) : (t * 0.9).truncatingRemainder(dividingBy: 1) * (w + band) - band
                var shine = g; shine.clip(to: bar)
                shine.fill(Path(CGRect(x: x, y: 0, width: band, height: s.height)), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.75), .white.opacity(0)]), startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + band, y: 0)))
            }
        }
    }
}

/// El círculo de la derecha: el anillo se cierra con lo bajado y dentro cae una flecha; instalando gira, y al acabar se dibuja el visto.
struct UpdateDial: View {
    var progress: Double
    var phase: Updater.Phase
    var body: some View {
        let done = phase == .done
        ZStack {
            Circle().stroke(.white.opacity(0.13), lineWidth: 3.5)
            if phase == .install {
                TimelineView(.animation(minimumInterval: 1 / 60, paused: Ease.calm)) { time in
                    Circle().trim(from: 0, to: 0.3).stroke(UpdateView.mint, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(time.date.timeIntervalSinceReferenceDate * 300))
                }.transition(.opacity)
            } else {
                Circle().trim(from: 0, to: done ? 1 : max(0.02, progress))
                    .stroke(AngularGradient(colors: done ? [UpdateView.green, UpdateView.mint, UpdateView.green] : [UpdateView.violet, UpdateView.mint, UpdateView.violet], center: .center), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90)).animation(.smooth(duration: 0.45), value: progress).transition(.opacity)
            }
            if done {
                Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(UpdateView.green)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            } else if phase == .install {
                Image(systemName: "shippingbox.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.9)).transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                // La flecha cae una y otra vez por dentro del anillo.
                TimelineView(.animation(minimumInterval: 1 / 60, paused: Ease.calm)) { time in
                    let x = (time.date.timeIntervalSinceReferenceDate * 1.15).truncatingRemainder(dividingBy: 1)
                    Image(systemName: "arrow.down").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                        .offset(y: Ease.calm ? 0 : -9 + 18 * x * x).opacity(Ease.calm ? 1 : sin(.pi * x))
                }.frame(width: 26, height: 26).clipShape(Circle()).transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.62), value: phase)
        .shadow(color: (done ? UpdateView.green : UpdateView.mint).opacity(done ? 0.55 : 0.25), radius: done ? 9 : 5)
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
    /// Baja un archivo de una dirección de prueba y va diciendo por dónde va (--pulltest <dirección> <destino>, con NOX_HOME).
    static func pulltest(_ from: String, _ to: String) {
        guard Updater.testing, let u = URL(string: from) else { print("Falta NOX_HOME o la dirección"); exit(2) }
        Task {
            do {
                let r = try await Updater.pull(u, to: URL(fileURLWithPath: to)) { part, got, all in print(String(format: "va %.3f %lld %lld", part, got, all)) }
                print("código \((r as? HTTPURLResponse)?.statusCode ?? 0)"); exit(0)
            } catch { print("fallo: \(error.localizedDescription)"); exit(1) }
        }
        RunLoop.main.run(until: Date().addingTimeInterval(60)); exit(4)
    }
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
