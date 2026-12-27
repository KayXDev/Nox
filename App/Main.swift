// Arranque, menú, atajos globales y utilidades de desarrollo (--icon, --snapshot, --selftest…).
import AppKit
import AVFoundation
import Carbon.HIToolbox
import SwiftUI

@main
enum Main {
    @MainActor static let delegate = Delegate()
    @MainActor static func main() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--icon"), i + 1 < args.count { Dev.icon(args[i + 1]); return }
        if let i = args.firstIndex(of: "--outfits"), i + 1 < args.count { Dev.outfits(args[i + 1]); return }
        // Prueba el salto de verdad: --ir <app> <sesión de la app de Claude>.
        if let i = args.firstIndex(of: "--ir"), i + 2 < args.count {
            Jump.go(TermPlace(["app": args[i + 1], "host": args[i + 2]])) { print($0 ? "enlace abierto" : "sin enlace: solo la app delante"); exit(0) }
            RunLoop.main.run(until: Date().addingTimeInterval(4)); print("no llevó a una sesión concreta"); return
        }
        if args.contains("--selftest") { Dev.selftest(); return }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem?
    private var dictateItem: NSMenuItem?
    private var pressed = Date.distantPast

    func applicationDidFinishLaunching(_ n: Notification) {
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count { Dev.snapshots(CommandLine.arguments[i + 1]); return }
        if CommandLine.arguments.contains("--talktest") { Dev.talktest(); return }
        if CommandLine.arguments.contains("--hooktest") { Dev.hooktest(); return }
        if CommandLine.arguments.contains("--clicktest") { Dev.clicktest(); return }
        if CommandLine.arguments.contains("--musictest") { Dev.musictest(); return }
        if CommandLine.arguments.contains("--focotest") { Dev.focustest(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--consumo") { Dev.usage(Array(CommandLine.arguments.dropFirst(i + 1))); return }
        if CommandLine.arguments.contains("--permisos"), let h = ProcessInfo.processInfo.environment["NOX_HOME"] {
            Permits.shared.refresh()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { MainActor.assumeIsolated {
                let t = Permits.Kind.allCases.map { "\($0.name): \(Permits.shared.state[$0].map { "\($0)" } ?? "?")" }.joined(separator: "\n")
                try? t.write(toFile: h + "/permisos.txt", atomically: true, encoding: .utf8); exit(0)
            } }
            return
        }
        if CommandLine.arguments.contains("--reabrir") { Permits.reopen(); return }
        if CommandLine.arguments.contains("--termtest") { Dev.termtest(); return }
        if CommandLine.arguments.contains("--updatetest") { Dev.updatetest(); return }
        if CommandLine.arguments.contains("--soundinfo") { Dev.soundinfo(); return }
        if CommandLine.arguments.contains("--hovertime") { Dev.hovertime(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--pulltest"), CommandLine.arguments.count > i + 2 { Dev.pulltest(CommandLine.arguments[i + 1], CommandLine.arguments[i + 2]); return }
        if CommandLine.arguments.contains("--dictadotest") { Dev.reworktest(); return }
        if CommandLine.arguments.contains("--idiomas") { Task { let l = await Dictation.languages(); print("\(l.count) idiomas: " + l.map { "\($0.1) [\($0.0)]" }.joined(separator: ", ")); exit(0) }; RunLoop.main.run() }
        // Para probar los idiomas: qué contesta Nox a una orden y cómo queda un texto de la interfaz.
        if let i = CommandLine.arguments.firstIndex(of: "--orden"), CommandLine.arguments.count > i + 1 {
            print("[\(Lang.code)] " + (Commands.run(CommandLine.arguments[i + 1]) ?? "(va al modelo)")); exit(0)
        }
        if let i = CommandLine.arguments.firstIndex(of: "--texto"), CommandLine.arguments.count > i + 1 { print("[\(Lang.code)] " + LP(CommandLine.arguments[i + 1])); exit(0) }
        if let i = CommandLine.arguments.firstIndex(of: "--ventana"), CommandLine.arguments.count > i + 2 {
            let at = CGPoint(x: Double(CommandLine.arguments[i + 1]) ?? 0, y: Double(CommandLine.arguments[i + 2]) ?? 0)
            Task { print(await Carry.probe(at)); exit(0) }; RunLoop.main.run()
        }
        if CommandLine.arguments.contains("--telegramtest") {
            Task {
                let t = Telegram.shared
                t.find(); for _ in 0..<80 where t.busy { try? await Task.sleep(for: .milliseconds(50)) }
                print("chat: \(NoxApp.shared.save.telegramChat) · \(t.note)")
                t.tell(AgentSession(id: "s", agent: "Claude Code", project: "tienda", cwd: "/tmp/tienda"), "Ha terminado."); try? await Task.sleep(for: .milliseconds(600))
                NoxApp.shared.save.telegram = false
                t.tell(AgentSession(id: "s", agent: "Codex", project: "api", cwd: "/tmp/api"), "No debería salir."); try? await Task.sleep(for: .milliseconds(400))
                exit(0)
            }
            RunLoop.main.run()
        }
        if CommandLine.arguments.contains("--correotest") { Dev.correotest(); RunLoop.main.run() }
        if CommandLine.arguments.contains("--codexplan") { print(CodexPlan.read().map { "\($0.short) (plan \($0.plan))" } ?? "sin datos"); exit(0) }
        if CommandLine.arguments.contains("--githubtest") { Dev.githubtest(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--film"), i + 1 < CommandLine.arguments.count { Dev.film(CommandLine.arguments[i + 1]); return }
        if let i = CommandLine.arguments.firstIndex(of: "--tour"), i + 1 < CommandLine.arguments.count { Dev.tour(CommandLine.arguments[i + 1]); return }
        if let i = CommandLine.arguments.firstIndex(of: "--chargefilm"), i + 1 < CommandLine.arguments.count { Dev.chargefilm(CommandLine.arguments[i + 1]); return }
        if let i = CommandLine.arguments.firstIndex(of: "--launchfilm"), i + 1 < CommandLine.arguments.count { Dev.tour(CommandLine.arguments[i + 1], launch: true); return }
        if let i = CommandLine.arguments.firstIndex(of: "--openfilm"), i + 1 < CommandLine.arguments.count { Dev.openfilm(CommandLine.arguments[i + 1]); return }
        if let i = CommandLine.arguments.firstIndex(of: "--voicetest"), i + 1 < CommandLine.arguments.count { Dev.voicetest(CommandLine.arguments[i + 1]); return }
        if let i = CommandLine.arguments.firstIndex(of: "--eartest") { Dev.eartest(Array(CommandLine.arguments.dropFirst(i + 1))); return }
        if CommandLine.arguments.contains("--plenatest") { Dev.fulltest(); return }
        if CommandLine.arguments.contains("--claudetest") { Dev.claudetest(); return }
        if CommandLine.arguments.contains("--sesiones") { Dev.memorytest(); return }
        if let i = CommandLine.arguments.firstIndex(of: "--chattest") { Dev.chattest(Array(CommandLine.arguments.dropFirst(i + 1))); return }
        if ProcessInfo.processInfo.environment["NOX_HOME"] == nil, let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 { NSApp.terminate(nil); return }

        MacInfo.shared.refresh(); MacInfo.shared.watch()
        if !HookInstaller.connected.isEmpty { try? HookInstaller.refreshRelay() }
        Island.shared.start(); Agents.shared.start(); Music.shared.start(); Day.shared.start(); Ear.shared.watch()
        menu(); shortcut(); Updater.shared.start(); Controls.shared.start(); SettingsWindow.dock()
        if CommandLine.arguments.contains("--gasto") { Dev.cost() }
        // Para medir el gasto con el panel abierto en una pestaña, como si tuvieras el cursor encima.
        if let i = CommandLine.arguments.firstIndex(of: "--abre"), i + 1 < CommandLine.arguments.count, let t = Tab(rawValue: CommandLine.arguments[i + 1]) {
            NoxApp.shared.save.welcomed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated { let r = Island.shared.rect; Island.shared.fakeMouse = CGPoint(x: r.midX, y: r.maxY - 30); NoxApp.shared.show(t) } }
        }
        // Para medir la memoria con los ajustes abiertos, o abiertos y vueltos a cerrar.
        if CommandLine.arguments.contains("--ajustes") {
            SettingsWindow.show()
            if CommandLine.arguments.contains("--cierra") { DispatchQueue.main.asyncAfter(deadline: .now() + 4) { MainActor.assumeIsolated { SettingsWindow.hide() } } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { MainActor.assumeIsolated { Island.shared.warm() } }

        let app = NoxApp.shared
        // La primera vez, Nox se presenta: la bienvenida se queda abierta hasta que la acabas o la saltas.
        if !app.save.welcomed { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { Welcome.shared.start() } } else { app.feel(.happy, 2.5) }
        Sound.play(.start)
    }
    func applicationWillTerminate(_ n: Notification) { Recorder.shared.keep(); NoxApp.shared.flushSave(); Agents.shared.server.stop(); Music.shared.stop() }
    /// Un clic en su icono del Dock abre los ajustes; sin Dock, como siempre, asoma en el notch.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool {
        if NSApp.activationPolicy() == .regular { SettingsWindow.show() } else { NoxApp.shared.show(.home) }
        return false
    }

    private func menu() {
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        i.button?.image = NSImage(systemSymbolName: "moon.stars.fill", accessibilityDescription: "Nox")
        let m = NSMenu()
        for (t, s, k) in [("Abrir Nox", #selector(openIt), ""), ("Dictar", #selector(dictate), ""), ("Tomar notas de una llamada", #selector(notes), ""), ("Llevar al escritorio o al notch", #selector(desktop), ""), ("Ajustes…", #selector(settings), ","), ("Salir de Nox", #selector(quit), "q")] {
            let e = NSMenuItem(title: L(t), action: s, keyEquivalent: k); e.target = self; m.addItem(e); if s == #selector(dictate) { dictateItem = e }
        }
        i.menu = m; item = i

        // Sin menú de edición, copiar y pegar no funcionan en los campos de texto.
        let main = NSMenu(), edit = NSMenuItem(), sub = NSMenu(title: L("Edición"))
        for (t, s, k) in [("Cortar", #selector(NSText.cut(_:)), "x"), ("Copiar", #selector(NSText.copy(_:)), "c"), ("Pegar", #selector(NSText.paste(_:)), "v"), ("Seleccionar todo", #selector(NSText.selectAll(_:)), "a")] { sub.addItem(NSMenuItem(title: L(t), action: s, keyEquivalent: k)) }
        edit.submenu = sub
        // Con Nox en el Dock, su menú tiene lo de cualquier app.
        let own = NSMenuItem(), ownMenu = NSMenu(title: "Nox")
        let prefs = NSMenuItem(title: L("Ajustes…"), action: #selector(settings), keyEquivalent: ","); prefs.target = self; ownMenu.addItem(prefs)
        ownMenu.addItem(.separator()); ownMenu.addItem(NSMenuItem(title: L("Salir de Nox"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        own.submenu = ownMenu; main.addItem(own); main.addItem(edit); NSApp.mainMenu = main
    }
    @objc func openIt() { NoxApp.shared.show(.home) }
    @objc func dictate() { Dictation.shared.toggle(.anywhere) }
    @objc func notes() { NoxApp.shared.show(.voice); if !Recorder.shared.on { Recorder.shared.start() } }
    @objc func desktop() { Island.shared.toggleDesktop() }
    @objc func settings() { SettingsWindow.show() }
    @objc func quit() { NSApp.terminate(nil) }

    /// Un atajo abre o cierra el chat; el otro dicta: pulsar dos veces, o mantener mientras hablas.
    func shortcut() {
        let specs = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)), EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let down = GetEventKind(event) == UInt32(kEventHotKeyPressed), key = id.id
            MainActor.assumeIsolated { Main.delegate.hotKey(key, down) }
            return noErr
        }, 2, specs, nil, nil)
        Keys.shared.changed = { [weak self] in
            let c = Keys.shared.combo(.voice)
            self?.dictateItem?.title = L(c.map { "Dictar (\($0.label))" } ?? "Dictar")
        }
        Keys.shared.register()
    }
    func hotKey(_ id: UInt32, _ down: Bool) {
        let a = NoxApp.shared, d = Dictation.shared
        if id == 1 { if down { if a.open, a.tab == .chat { a.close() } else { a.show(.chat) } }; return }
        if down { pressed = d.phase == .off ? Date() : .distantFuture; d.toggle(.anywhere) }
        else if Date().timeIntervalSince(pressed) > 0.6, d.phase != .off { d.finish() }
    }
}

@MainActor
enum Dev {
    static func png(_ v: some View, _ px: CGFloat, _ url: URL) {
        let r = ImageRenderer(content: v); r.scale = px
        if let c = r.cgImage { try? NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])?.write(to: url) }
    }
    static func icon(_ dir: String) {
        let d = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        // Negro, como el notch. Con NOX_ICON_FONDO=blanco sale en blanco.
        let white = ProcessInfo.processInfo.environment["NOX_ICON_FONDO"] == "blanco"
        let art = ZStack {
            RoundedRectangle(cornerRadius: 23, style: .continuous).fill(LinearGradient(colors: white ? [hex(0xFFFFFF), hex(0xE8E8EE)] : [hex(0x2E2E35), hex(0x08080A)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).strokeBorder(Color.white.opacity(white ? 0 : 0.09), lineWidth: 0.75)).padding(10)
            Canvas { g, s in NoxArt(t: 1, mood: .idle).draw(g, s) }.frame(width: 80, height: 74).offset(y: 3)
        }.frame(width: 128, height: 128)
        for s in [16, 32, 128, 256, 512] {
            png(art, CGFloat(s) / 128, d.appendingPathComponent("icon_\(s)x\(s).png"))
            png(art, CGFloat(s) / 64, d.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
        }
    }

    /// Dibuja cada pantalla con datos de ejemplo. Usar siempre con NOX_HOME de prueba.
    static func snapshots(_ dir: String) {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let out = URL(fileURLWithPath: dir), app = NoxApp.shared, agents = Agents.shared
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        Island.shared.place()
        app.save.sound = false; app.save.xp = 760; app.save.habits = ["maker": 9]; app.save.items = Prize.all.prefix(9).map(\.id)
        app.save.reminders = [Reminder(text: "Llamar a Ana", date: Date().addingTimeInterval(5000))]
        let mac = MacInfo.shared
        mac.refresh(); mac.hasBattery = true; mac.battery = 0.74; mac.charging = false; mac.cpu = 0.31
        let host = NSHostingView(rootView: IslandView().background(LinearGradient(colors: [hex(0x2C2B52), hex(0x5B4A86)], startPoint: .top, endPoint: .bottom)))
        let w = NSWindow(contentRect: CGRect(origin: CGPoint(x: -3000, y: 0), size: Island.panelSize), styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = host; w.orderFrontRegardless()
        let link = Link(open("/dev/null", O_RDWR))
        var session = AgentSession(id: "a", agent: "Claude Code", project: "mi-tienda", cwd: "/tmp/mi-tienda", state: .working)
        session.steps = [Step(icon: "doc.text", text: "Lee carrito.ts"), Step(icon: "pencil", text: "Edita carrito.ts", plus: 12, minus: 4), Step(icon: "terminal", text: "Ejecuta las pruebas")]
        session.plus = 12; session.minus = 4
        var bash = Ask(session: "a", project: "mi-tienda", kind: .permission, title: "Claude Code quiere ejecutar un comando", link: link)
        bash.code = "npm run test -- --watch=false"; bash.rule = "Bash(npm run test:*)"
        var edit = Ask(session: "a", project: "mi-tienda", kind: .permission, title: "Claude Code quiere editar carrito.ts", link: link)
        edit.code = "/proyectos/mi-tienda/src/carrito.ts"; edit.removed = "const iva = 0.18"; edit.added = "const iva = 0.21\nconst envio = 4.95"
        var q = Ask(session: "a", project: "mi-tienda", kind: .question, title: "Claude Code te pregunta", link: link)
        q.questions = [Question(id: "¿Qué base de datos usamos?", options: [("SQLite", "Un solo archivo"), ("Postgres", "Servidor"), ("Ninguna por ahora", "")], multi: false)]

        func song(_ on: Bool) {
            let m = Music.shared
            m.app = on ? "com.apple.Music" : nil; m.title = on ? "Luna de papel" : ""; m.artist = on ? "Los Murciélagos" : ""; m.duration = on ? 214 : 0; m.tint = hex(0xF2806B); m.playing = on
            m.elapsed = on ? 73 : 0; m.stamp = Date()  // Solo la muestra: no toca lo que suene de verdad.
        }
        app.save.hideIdle = true; app.save.player = true
        let scenes: [(String, () -> Void)] = [
            ("00-escondido", { app.open = false }),
            ("01-asoma", { app.peek = true }),
            ("01b-musica-arriba", { app.peek = false; song(true) }),
            ("01c-dictando", { Dictation.shared.phase = .listening; Dictation.shared.done = "Hola Ana, te confirmo que mañana llego a las diez y llevo los planos del local."; Dictation.shared.levels = (0..<22).map { 0.3 + 0.5 * abs(sin(Double($0) * 0.9)) } }),
            ("02-aviso", { Dictation.shared.phase = .off; song(false); app.toast = Toast(title: "Reunión de diseño", text: "Empieza en 5 min", mood: .alert, button: "Entrar") }),
            ("03-inicio", { app.toast = nil; app.flash = nil; app.open = true; app.tab = .home }),
            ("03w-bienvenida-1", { Welcome.shared.step = 0; Welcome.shared.open = true }), ("03w-bienvenida-2", { Welcome.shared.step = 1 }),
            ("03w-bienvenida-3", { Welcome.shared.step = 2 }), ("03w-bienvenida-4", { Welcome.shared.step = 3 }), ("03w-bienvenida-5", { Welcome.shared.step = 4 }), ("03w-bienvenida-6", { Welcome.shared.step = 5 }),
            ("03x-pestanas", { Welcome.shared.open = false; Welcome.shared.step = 0; var l = app.save.layout; l.hide(.mail); l.hide(.github); l.flip(.mac); l.move(.cave, by: -1); app.save.layout = l }),
            ("03y-pestanas-normal", { app.save.layout = .standard }),
            ("03b-inicio-musica", { Welcome.shared.open = false; Welcome.shared.step = 0; song(true); Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true)); app.save.timers = [Countdown(end: Date().addingTimeInterval(272), seconds: 600)]; Controls.shared.awake = true }),
            ("03c-inicio-tiempo", { song(false); app.save.timers = []; Controls.shared.awake = false }),
            ("19a-controles", { Controls.shared.stage(); app.tab = .mac }),
            ("19a-controles-2", { let c = Controls.shared; c.setAwake(true); c.setMuted(true); c.dark = false }),
            ("19a-controles-3", { let c = Controls.shared; c.setAwake(false); c.setMuted(false); app.save.timers = [Countdown(end: Date().addingTimeInterval(272), seconds: 600)]; app.now = Date() }),
            ("19a-volumen", { app.save.timers = []; app.open = false; Controls.shared.hud = true }),
            ("19-musica", { Controls.shared.hud = false; app.open = true; app.tab = .music }),
            ("19b-sin-musica", { song(false) }),
            ("20-voz", { app.tab = .voice }),
            ("20b-notas", { let r = Recorder.shared; r.on = true; r.lines = [.init(mine: false, text: "¿Podemos tener el prototipo el jueves?"), .init(mine: true, text: "Sí, el jueves por la mañana te lo mando.")]; r.live = "Perfecto, entonces quedamos" }),
            ("21-correo", { Recorder.shared.on = false; app.tab = .mail }),
            ("21b-correo-abierto", {
                let m = Mailbox.shared; app.save.mail = true
                m.letters = [Letter(id: 1, subject: "Presupuesto del local", sender: "Ana Ruiz <ana@ejemplo.com>", date: 0, read: false), Letter(id: 2, subject: "Tu factura de diciembre", sender: "Luz y Gas", date: 0, read: true)]
                m.picked = m.letters[0]; m.body = "Hola:\n\nTe paso el presupuesto actualizado. ¿Me confirmas antes del viernes si seguimos adelante?\n\nUn abrazo,\nAna"; m.summary = "Ana te manda el presupuesto y necesita tu confirmación antes del viernes."
            }),
            ("22-github", { app.tab = .github }),
            ("22b-github-lista", {
                let u = URL(string: "https://github.com")!
                GitHub.shared.mine = [Pull(id: "1", title: "Añade el carrito", repo: "tienda/web", url: u, checks: "SUCCESS", review: "APPROVED", draft: false, author: ""), Pull(id: "2", title: "Corrige el IVA", repo: "tienda/web", url: u, checks: "FAILURE", review: "", draft: false, author: "")]
                GitHub.shared.review = [Pull(id: "3", title: "Nueva portada", repo: "tienda/web", url: u, checks: "PENDING", review: "", draft: false, author: "ana")]
                app.save.github = true
            }),
            ("04-agente-trabajando", { app.tab = .home }), ("04b-agente",  { agents.sessions = [session] }),
            ("04c-inicio-te-necesita", {
                var w = session; w.state = .waiting; w.steps.append(Step(icon: "questionmark.circle", text: "Pregunta si quieres añadir también el envío gratis a partir de 50 € en el carrito")); agents.sessions = [w]
                Day.shared.events = [DayEvent(id: "p", title: "Reunión de diseño", start: Date().addingTimeInterval(8 * 60), end: Date().addingTimeInterval(38 * 60), allDay: false, link: URL(string: "https://meet.google.com/x"), color: hex(0x4D8BFF))]
                CodexPlan.shared.usage = .init(windows: [.init(used: 34, minutes: 43200, resets: nil)], plan: "go"); mac.charging = true
            }),
            ("04d-inicio-con-musica", { song(true) }),
            ("04e-inicio-terminado", { song(false); var d = session; d.state = .done; d.updated = Date(); agents.sessions = [d] }),
            ("05-agentes", { Day.shared.events = []; CodexPlan.shared.usage = nil; mac.charging = false; agents.sessions = [session]; app.tab = .agents }),
            ("05e-responder", {
                var a = session; a.state = .done; a.live = true; a.last = "He cambiado el IVA y las 14 pruebas pasan."; var b = AgentSession(id: "b", agent: "Claude Code", project: "blog", cwd: "/x", state: .working); b.live = true; b.steps = [Step(icon: "doc.text", text: "Lee index.md")]
                SettingsModel.shared.replies = true; SettingsModel.shared.hooked = ["claude"]; agents.sessions = [a, b]; agents.attach("a", Link(open("/dev/null", O_RDWR)), since: 1); agents.replying = "a"; agents.drafts["a"] = "Ahora añade el envío gratis"
            }),
            ("05f-en-cola", { agents.drafts["b"] = "y revisa los enlaces"; agents.say("b"); agents.replying = "b"; agents.sessions.removeFirst() }),
            ("05g-tarea-nueva", { agents.replying = nil; agents.sessions = []; NewTask.shared.project = Project(path: "/proyectos/mi-tienda"); NewTask.shared.draft = "Añade un buscador a la portada y pruébalo"; NewTask.shared.files = ["/proyectos/mi-tienda/portada.html", "/proyectos/mi-tienda/src/buscar.ts"]; NewTask.shared.open = true }),
            ("05g2-tarea-clonando", { NewTask.shared.cloning = "ana/mi-tienda" }),
            ("05g3-tarea-fallo", { NewTask.shared.cloning = nil; NewTask.shared.note = L("No pude clonar \("ana/mi-tienda"): \("sin conexión")") }),
            ("05h-responder-con-codigo", {
                NewTask.shared.open = false; NewTask.shared.draft = ""; NewTask.shared.files = []; NewTask.shared.note = ""; var a = session; a.live = true; var c = Change(call: "1", path: "/x/envio.ts", raw: Diff.compare("", "export const gratis = 3\n")); c.state = .done; a.changes = [c]; agents.sessions = [a]; agents.drafts = [:]
            }),
            ("05i-lista", {
                var a = session; a.live = true; a.state = .done; a.last = "He cambiado el IVA y las 14 pruebas pasan."; var b = AgentSession(id: "b", agent: "Claude Code", project: "blog", cwd: "/x", state: .done); b.last = "Enlaces revisados."
                b.steps = [Step(icon: "terminal", text: "Revisa los enlaces")]; agents.sessions = [a, b]
            }),
            ("05b-codigo", {
                var c = Change(call: "1", path: "/proyectos/mi-tienda/src/carrito.ts", raw: Diff.patch([["oldStart": 41, "newStart": 41, "lines": [" export function total(items: Item[]) {", "-  const iva = 0.18", "+  // El IVA general", "+  const iva = 0.21", "+  const envio = items.length > 3 ? 0 : 4.95", "   const base = suma(items)", "-  return base * (1 + iva)", "+  return base * (1 + iva) + envio", " }"]], ["oldStart": 88, "newStart": 90, "lines": [" test(\"total\", () => {", "-  expect(total([])).toBe(0)", "+  expect(total([])).toBe(4.95)", " })"]]]))
                c.state = .done; c.date = Date().addingTimeInterval(-60); var d = Change(call: "2", path: "/x/envio.ts", raw: Diff.compare("", "export const gratis = 3\n")); d.date = Date().addingTimeInterval(-50)
                session.changes = [c, d]; session.steps[1].change = c.id; session.steps.append(Step(icon: "square.and.pencil", text: "Escribe envio.ts", plus: 1, change: d.id)); agents.sessions = [session]; agents.picked = c.id
            }),
            ("05c-codigo-en-directo", { agents.picked = nil }),
            ("05d-notch-tras-guardar", { app.open = false; app.peek = true; agents.tally = (128, 34) }),
            ("06-permiso", { app.open = true; app.peek = false; agents.tally = nil; agents.picked = nil; agents.asks = [bash] }),
            ("07-permiso-edicion", { agents.asks = [edit] }),
            ("08-pregunta", { agents.asks = [q] }),
            ("09-chat-vacio", { agents.asks = []; agents.sessions = []; app.tab = .chat }),
            ("10-chat", { Chat.shared.usage = (0.03, 0.04); Chat.shared.messages = [Message(mine: true, text: "¿Cómo está mi Mac?"), Message(mine: false, text: mac.summary)] }),
            ("11-dia", { app.tab = .day }),
            ("11b-mes", {
                let c = Calendar.current, d = Day.shared, t0 = c.startOfDay(for: Date())
                func ev(_ day: Int, _ h: Double, _ len: Double, _ title: String, _ color: UInt32, all: Bool = false, link: Bool = false) -> DayEvent {
                    let s = c.date(byAdding: .day, value: day, to: t0)!.addingTimeInterval(h * 3600)
                    return DayEvent(id: title + "\(day)", title: title, start: s, end: s.addingTimeInterval(len * 3600), allDay: all, link: link ? URL(string: "https://meet.google.com/x") : nil, color: hex(color))
                }
                let list = [ev(0, 0, 24, "Cumpleaños de Leo", 0xED93B1, all: true), ev(0, 9.5, 1, "Reunión de equipo", 0x4D8BFF), ev(0, 23, 0.9, "Llamada con el proveedor del local", 0x5CC98B, link: true), ev(1, 11, 1, "Dentista", 0xF0525F),
                            ev(3, 0, 96, "Viaje a Lisboa", 0xB98CF0, all: true), ev(4, 20, 2, "Cena", 0xFFB02E), ev(-6, 10, 1, "Entrega", 0x4D8BFF), ev(-6, 12, 1, "Comida", 0x5CC98B), ev(-6, 17, 1, "Gimnasio", 0xF0525F), ev(-6, 19, 1, "Cine", 0xB98CF0), ev(-12, 9, 1, "Banco", 0xFFB02E)]
                d.allowed = true; d.byDay = Day.spread(list, MonthGrid.days(d.month))
            }),
            ("11c-otro-dia", { Day.shared.pick(Calendar.current.date(byAdding: .day, value: 4, to: Calendar.current.startOfDay(for: Date()))!); Day.shared.draft = "Comprar pan a las 18:00" }),
            ("12-archivos", { app.tab = .files }),
            ("12b-copiado-apagado", { app.save.clips = false; Clips.shared.side = 1 }),
            ("12c-copiado", {
                app.save.clips = true
                let pic = NSImage(size: NSSize(width: 48, height: 48), flipped: true) { r in NSGradient(starting: .systemTeal, ending: .systemIndigo)?.draw(in: r, angle: 45); return true }
                func ago(_ m: Double) -> Date { Date().addingTimeInterval(-m * 60) }
                Clips.shared.fill([Clip(kind: .text("npm run build && npm test"), at: ago(0.2), from: "Terminal"), Clip(kind: .text("https://github.com/KayXDev/Nox"), at: ago(6), from: "Safari"),
                                   Clip(kind: .image(Data(), .png), at: ago(14), from: "Figma", thumb: pic), Clip(kind: .files([URL(fileURLWithPath: "/tmp/Presupuesto 2027.pdf")]), at: ago(52), from: "Finder"),
                                   Clip(kind: .text("Calle Mayor 12, 3.º B\n28013 Madrid"), at: ago(130), from: L("Notas"))])
            }),
            ("12d-capturas", { Clips.shared.stage(6); Clips.shared.side = 2 }),
            ("13-soltar", { Clips.shared.side = 0; app.dragging = true }),
            ("23-palabras", { app.dragging = false; app.save.words = [Swap(say: "cálix, kykes", write: "Kayx"), Swap(say: "mi dirección", write: "Calle Mayor 12, 3.º B, 28013 Madrid"), Swap(say: "su pavase", write: "Supabase")]; app.tab = .voice; WordBook.shared.open = true; WordBook.shared.say = "mi correo" }),
            ("23b-palabras-vacio", { app.save.words = []; WordBook.shared.clear() }),
            ("24-oye-nox", { WordBook.shared.open = false; app.open = false; Ear.shared.sample("Recuérdame llamar a Ana a las cinco y media", awake: true) }),
            ("24b-voz-escuchando", { Ear.shared.sample("Hola noches", awake: false); app.save.ear = true; app.open = true }),
            ("25-buscar", {
                app.save.ear = false
                func p(_ id: String, _ t: String, _ dir: String, _ days: Double, _ says: [String]) -> Past { var x = Past(id: id); x.title = t; x.titleKey = History.key(t); x.cwd = dir; x.app = "claude-desktop"; x.date = Date().addingTimeInterval(-days * 86400); x.turns = says.enumerated().map { Spoke(mine: $0.offset % 2 == 0, text: $0.element, date: x.date, key: History.key($0.element)) }; return x }
                Memory.shared.pasts = [p("a", "Gastos de envío de la tienda", "/x/mi-tienda", 0, ["¿Cuánto cobramos por el envío a la península?", "El envío cuesta 4,95 € y sale gratis a partir de 50 €. Lo dejé en envio.ts para que lo cambies en un solo sitio.", "¿Y a Canarias?", "A Canarias son 9,90 €, porque la tarifa del transportista es otra. Lo tienes en la misma tabla."]),
                                       p("b", "Correo de confirmación del pedido", "/x/mi-tienda", 1, ["Añade el coste del envío al correo", "Hecho. El correo enseña ahora el envío en su propia línea."]), p("c", "Entrada sobre logística", "/x/blog", 12, ["Escribe una entrada sobre cómo elegir empresa de envíos", "Te dejo un borrador con tres comparativas."])]
                app.tab = .agents; Memory.shared.open = true; Memory.shared.query = "envío"
            }),
            ("25b-buscar-respuesta", { Memory.shared.answer = "Cobráis 4,95 € a la península, gratis desde 50 €, y 9,90 € a Canarias. Lo decidiste hoy en «Gastos de envío de la tienda»." }),
            ("25c-sesion", { Memory.shared.answer = ""; Memory.shared.picked = History.find("envio gratis", in: Memory.shared.pasts).first }),
            ("26-tu-dia", {
                Memory.shared.open = false; Memory.shared.picked = nil
                func at(_ h: Double) -> Date { Calendar.current.startOfDay(for: Date()).addingTimeInterval(h * 3600) }
                Day.shared.allowed = true
                Morning.shared.brief = Brief(events: [DayEvent(id: "1", title: "Reunión de equipo", start: at(9.5), end: at(10.5), allDay: false, link: nil, color: hex(0x4D8BFF)), DayEvent(id: "2", title: "Llamada con el proveedor del local", start: at(16), end: at(16.5), allDay: false, link: nil, color: hex(0x5CC98B))], notes: [Reminder(text: "Llamar a Ana", date: at(12))],
                    mail: [Letter(id: 1, subject: "Presupuesto del local", sender: "Ana Ruiz <ana@ejemplo.com>", date: 0, read: false), Letter(id: 2, subject: "Tu factura de diciembre", sender: "Luz y Gas", date: 0, read: false)],
                    work: [Work(id: "a", title: "Gastos de envío de la tienda", folder: "mi-tienda", asks: 4, last: "A Canarias son 9,90 €, porque la tarifa es otra.", date: Date()), Work(id: "b", title: "Correo de confirmación del pedido", folder: "mi-tienda", asks: 2, last: "Hecho. El correo enseña ahora el envío.", date: Date())], review: 1, broken: 0)
                app.tab = .home; Morning.shared.open = true
            }),
            ("26b-aviso-manana", { app.open = false; app.toast = Toast(title: "Buenos días", text: Morning.shared.brief.short, mood: .happy, button: "Ver") }),
            ("26c-inicio-con-boton", { app.toast = nil; Morning.shared.open = false; app.open = true }),
            ("27-semana", {
                let f = NoxApp.dayFormat, c = Calendar.current
                let now: [[String: Int]] = [["tareas": 3, "concentracion": 50, "preguntas": 4, "dictados": 6, "permisos": 5], ["tareas": 5, "concentracion": 75, "preguntas": 2, "dictados": 3, "permisos": 9, "archivos": 14],
                                            ["tareas": 2, "preguntas": 5, "dictados": 8, "permisos": 3], ["tareas": 4, "concentracion": 25, "preguntas": 1, "dictados": 2, "permisos": 6],
                                            ["concentracion": 50, "preguntas": 3, "dictados": 4], ["tareas": 1, "preguntas": 2, "permisos": 1], ["tareas": 2, "concentracion": 25, "dictados": 5, "permisos": 4]]
                for back in 0..<7 {
                    app.save.days[f.string(from: c.date(byAdding: .day, value: -back, to: Date())!)] = now[back]
                    app.save.days[f.string(from: c.date(byAdding: .day, value: -back - 7, to: Date())!)] = ["tareas": back % 3 + 1, "concentracion": back % 2 * 25, "preguntas": 3, "dictados": back % 4, "permisos": 3]
                }
                app.open = true; Week.shared.show()
            }),
            ("14-cueva", { Week.shared.open = false; app.dragging = false; app.tab = .cave }),
            ("15-cueva-gorro", { app.save.outfit = "gorro"; app.save.skin = "violeta"; app.feel(.love, 9) }),
            ("15b-varios", { app.save.outfit = "chistera,sol,pajarita,bigote,varita,capa"; app.save.skin = "turquesa"; app.feel(.happy, 9) }),
            ("15c-armario", { Closet.shared.open = true }),
            ("15d-notch-vestido", { Closet.shared.open = false; app.flash = nil; app.open = false; app.peek = true }),
            ("16-caza", { app.open = true; app.peek = false;  app.flash = nil; app.tab = .home; app.save.focusMinutes = 25; app.save.focusEnd = Date().addingTimeInterval(900) }),
        ]
        func go(_ i: Int) {
            guard i < scenes.count else { sheet(out); exit(0) }
            scenes[i].1()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { MainActor.assumeIsolated {
                if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(scenes[i].0 + ".png"))
                }
                go(i + 1)
            } }
        }
        go(0)
    }
    private static func sheet(_ out: URL) {
        Permits.shared.state = [.mic: .yes, .paste: .no, .screen: .no, .calendar: .ask, .terminal: .yes, .mail: .later]; Permits.shared.tried = [.paste]
        Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true)); NoxApp.shared.save.widgetRight = "weather"
        let v = NSHostingView(rootView: SettingsView()), w = NSWindow(contentRect: CGRect(x: -3000, y: 0, width: 790, height: 600), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true
        w.contentView = v; w.orderFrontRegardless(); RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        func shot(_ name: String) { if let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) { v.cacheDisplay(in: v.bounds, to: r); try? r.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(name)) } }
        // Una captura por página y, si la página es larga, otra de lo de abajo.
        func scroller(_ x: NSView) -> NSScrollView? { ((x as? NSScrollView).flatMap { ($0.documentView?.frame.height ?? 0) > 400 || $0.frame.width > 400 ? $0 : nil }) ?? x.subviews.lazy.compactMap { scroller($0) }.first }
        for page in SettingsView.pages {
            SettingsModel.shared.page = page.id; RunLoop.main.run(until: Date().addingTimeInterval(0.45))
            shot("18-ajustes-\(page.id).png")
            if let sv = scroller(v), let doc = sv.documentView, doc.frame.height > sv.contentView.bounds.height + 40 {
                sv.contentView.scroll(to: CGPoint(x: 0, y: doc.frame.height - sv.contentView.bounds.height)); sv.reflectScrolledClipView(sv.contentView); RunLoop.main.run(until: Date().addingTimeInterval(0.35))
                shot("18-ajustes-\(page.id)-abajo.png")
            }
        }
        // El buscador, con algo escrito.
        SettingsModel.shared.query = "telegram"; RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        shot("18-ajustes-busca.png")
        SettingsModel.shared.query = ""; SettingsModel.shared.page = "general"
        let moods = LazyVGrid(columns: Array(repeating: GridItem(.fixed(150)), count: 5), spacing: 14) {
            ForEach(Mood.allCases, id: \.self) { m in VStack { Canvas { g, s in NoxArt(t: 2.3, mood: m).draw(g, s) }.frame(width: 120, height: 110); Text(m.rawValue).foregroundStyle(.white) } }
            ForEach([Stage.baby, .young], id: \.self) { st in VStack { Canvas { g, s in NoxArt(t: 2.3, stage: st).draw(g, s) }.frame(width: 120, height: 110); Text(String(describing: st)).foregroundStyle(.white) } }
        }.padding(20).background(cardColor)
        png(moods, 1.4, out.appendingPathComponent("17-estados.png"))
        func nox(_ name: String, _ skin: String, _ wears: String, _ m: Mood = .idle, _ st: Stage = .adult) -> some View {
            VStack(spacing: 4) { Canvas { g, s in NoxArt(t: 2.3, mood: m, skin: .find(skin), outfit: wears, stage: st, emblem: "star.fill").draw(g, s) }.frame(width: 134, height: 110); Text(name).font(.system(size: 12)).foregroundStyle(.white) }
        }
        let cols = Array(repeating: GridItem(.fixed(140)), count: 7)
        png(LazyVGrid(columns: cols, spacing: 14) {
            ForEach(Skin.all) { s in nox(s.name, s.id, "none") }
            ForEach(Outfit.all) { o in nox(o.name, "violeta", o.id) }
        }.padding(20).background(cardColor), 1.4, out.appendingPathComponent("17b-armario.png"))
        let mixes: [(String, String, String, Mood, Stage)] = [
            ("mago", "noche", "mago,monoculo,varita,capa", .idle, .adult), ("fiesta", "limon", "fiesta,corazones,pajarita,lazo,globo", .happy, .adult), ("invierno", "nieve", "gorro,bufanda,cascos,coloretes", .idle, .adult),
            ("vaquero", "cacao", "vaquero,corbata,bigote", .idle, .adult), ("rey", "cereza", "corona,medalla,capa,flor", .love, .adult), ("pirata", "carbon", "chistera,parche,pendiente", .alert, .adult), ("playa", "turquesa", "sol,flor,piruleta", .hot, .adult),
            ("dormido", "lavanda", "gorro,gafas,bufanda", .sleep, .adult), ("bailando", "mandarina", "boina,sol,cascos", .dance, .adult), ("pensando", "lima", "aureola,gafas,pajarita", .think, .adult), ("cría", "rosa", "lazo,cascabel,globo", .idle, .baby),
            ("joven", "miel", "chistera,monoculo,bigote,corbata", .idle, .young), ("mareado", "carbon", "cascos,medalla", .dizzy, .adult), ("feliz", "noche", "corona,bigote", .happy, .adult),
        ]
        png(LazyVGrid(columns: cols, spacing: 14) { ForEach(mixes, id: \.0) { m in nox(m.0, m.1, m.2, m.3, m.4) } }.padding(20).background(cardColor), 1.4, out.appendingPathComponent("17c-combinados.png"))
    }

    /// Comprobaciones de la lógica que no se ve.
    static func selftest() {
        var bad = 0
        func check(_ name: String, _ ok: Bool) { print((ok ? "bien  " : "FALLA ") + name); if !ok { bad += 1 } }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
        let now = f.date(from: "2026-12-22 10:00")!
        for (s, text, when) in [
            ("Recuérdame llamar a Ana a las 17:00", "Llamar a Ana", "2026-12-22 17:00"), ("recuerdame llamar a Ana a las 5", "Llamar a Ana", "2026-12-22 17:00"),
            ("Recuérdame estirarme en 20 minutos", "Estirarme", "2026-12-22 10:20"), ("recuérdame en 2 horas sacar la ropa", "Sacar la ropa", "2026-12-22 12:00"),
            ("Recuérdame comprar pan mañana a las 9:30", "Comprar pan", "2026-12-23 09:30"), ("Recuérdame mañana pagar el alquiler", "Pagar el alquiler", "2026-12-23 09:00"),
            ("recuérdame cenar a las 9 de la noche", "Cenar", "2026-12-22 21:00"), ("recuérdame salir a correr a las 8 de la mañana", "Salir a correr", "2026-12-23 08:00"),
            ("Recuérdame llamar al banco pasado mañana a las 11", "Llamar al banco", "2026-12-24 11:00"),
        ] {
            let r = Commands.parseReminder(s, now: now)
            check("\(s) → \(r.map { "\($0.0), \(f.string(from: $0.1))" } ?? "nada")", r?.0 == text && r.map { f.string(from: $0.1) } == when)
        }
        do {
            var es = Calendar(identifier: .gregorian); es.firstWeekday = 2; es.timeZone = TimeZone(identifier: "Europe/Madrid")!
            func on(_ y: Int, _ m: Int, _ d: Int, _ c: Calendar) -> Date { on(y, m, d, 0, 0, c) }
            func on(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ c: Calendar) -> Date { c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
            let g = MonthGrid.days(on(2026, 12, 22, es), es)
            check("mes: diciembre de 2026 empieza en martes", g.count == 42 && g[0] == on(2026, 11, 30, es) && g[1] == on(2026, 12, 1, es))
            check("mes: L M X J V S D", MonthGrid.letters(es).joined() == "LMXJVSD")
            var us = es; us.firstWeekday = 1
            check("mes: también con la semana en domingo", MonthGrid.letters(us).joined() == "DLMXJVS" && MonthGrid.days(on(2026, 12, 22, us), us)[0] == on(2026, 11, 29, us))
            check("mes: siempre incluye el mes entero, sin repetir", (1...36).allSatisfy { let f = es.date(byAdding: .month, value: $0, to: on(2026, 1, 1, es))!, d = MonthGrid.days(f, es); return Set(d).count == 42 && d.contains(f) && d.contains(es.date(byAdding: DateComponents(month: 1, day: -1), to: f)!) && d.allSatisfy { es.component(.hour, from: $0) == 0 } })
            func ev(_ t: String, _ a: Date, _ b: Date, _ all: Bool = false) -> DayEvent { DayEvent(id: t, title: t, start: a, end: b, allDay: all, link: nil, color: .red) }
            let by = Day.spread([ev("viaje", on(2026, 12, 10, es), on(2026, 12, 12, 23, 59, es), true), ev("cena", on(2026, 12, 10, 21, 0, es), on(2026, 12, 11, 0, 0, es)), ev("aviso", on(2026, 12, 15, es), on(2026, 12, 15, es))], g, es)
            check("mes: un viaje sale todos sus días", (10...12).allSatisfy { by[on(2026, 12, $0, es)]?.first?.title == "viaje" } && by[on(2026, 12, 13, es)] == nil)
            check("mes: acabar a medianoche no cuenta para el día siguiente", by[on(2026, 12, 10, es)]?.count == 2 && by[on(2026, 12, 11, es)]?.count == 1)
            check("mes: lo que dura cero minutos también sale", by[on(2026, 12, 15, es)]?.count == 1)
            let c = Calendar.current, ten = on(2026, 12, 22, 10, 0, c), day = on(2026, 12, 28, c), today = on(2026, 12, 22, c)
            func r(_ s: String, _ d: Date) -> Date? { Day.reminder(s, on: d, now: ten)?.date }
            check("apuntar en otro día", r("dentista a las 17:30", day) == on(2026, 12, 28, 17, 30, c) && Day.reminder("dentista a las 17:30", on: day, now: ten)?.text == "Dentista")
            check("apuntar sin hora: a las 9", r("comprar pan", day) == on(2026, 12, 28, 9, 0, c))
            check("apuntar «a las 5» es por la tarde", r("café a las 5", day) == on(2026, 12, 28, 17, 0, c) && r("café a las 5", today) == on(2026, 12, 22, 17, 0, c))
            check("apuntar hoy a una hora pasada no vale", r("pan a las 9 de la mañana", today) == nil && r("pan", today) == nil)
            check("apuntar hoy «mañana a las 10» va a mañana", r("pan mañana a las 10", today) == on(2026, 12, 23, 10, 0, c) && r("pan en 20 minutos", today) == on(2026, 12, 22, 10, 20, c))
            check("ropa: varias a la vez", Outfit.toggle("gafas", in: "gorro") == "gorro,gafas" && Outfit.toggle("bufanda", in: "gorro,gafas") == "gorro,gafas,bufanda")
            check("ropa: en el mismo sitio se cambia", Outfit.toggle("corona", in: "gorro,gafas") == "gafas,corona")
            check("ropa: otra vez, se quita", Outfit.toggle("gorro", in: "gorro,gafas") == "gafas" && Outfit.toggle("gorro", in: "gorro") == "none" && Outfit.toggle("gorro", in: "none") == "gorro")
            check("ropa: lo de antes sigue puesto", Outfit.worn("gorro") == ["gorro"] && Outfit.worn("none").isEmpty && Outfit.worn("nada-raro,gafas") == ["gafas"])
            check("ropa: cada prenda se dibuja y no se repite", Set(NoxArt.order.map(String.init) + ["capa"]) == Set(Outfit.all.map(\.id)) && Set(Outfit.all.map(\.id)).count == Outfit.all.count)
            check("colores sin repetir", Set(Skin.all.map(\.id)).count == Skin.all.count && Skin.all.count == 16)
        }
        check("sin hora no inventa una", Commands.parseReminder("recuérdame comprar pan", now: now) == nil)
        check("encuentra Safari", Commands.findApp("safari") != nil)
        check("no abre lo que no existe", Commands.run("abre la caja de pandora") == nil)
        check("las órdenes también se entienden en inglés", Commands.run("open the pandora box") == nil && Commands.run("why is the sky blue?") == nil
              && Commands.parseReminder("remind me to call Ana in 20 minutes", now: Date(timeIntervalSince1970: 0)).map { $0.0 == "Call Ana" && $0.1 == Date(timeIntervalSince1970: 1200) } == true
              && Commands.parseReminder("remind me to call Ana tomorrow at 5pm").map { $0.0 == "Call Ana" && Calendar.current.isDateInTomorrow($0.1) && Calendar.current.component(.hour, from: $0.1) == 17 } == true
              && Commands.parseReminder("remind me to stretch in half an hour", now: Date(timeIntervalSince1970: 0))?.1 == Date(timeIntervalSince1970: 1800))
        check("una pregunta normal va a Claude", Commands.run("¿por qué el cielo es azul?") == nil)
        var s = Save(); s.xp = 0; check("empieza como cría en nivel 1", s.level == 1 && s.stage == .baby)
        s.xp = 80; check("80 puntos es nivel 3, joven", s.level == 3 && s.stage == .young)
        s.xp = 500; s.habits = ["night": 3, "zen": 8]; check("adulto sereno", s.stage == .adult && s.title == "Adulto sereno")
        check("texto para WhatsApp", Commands.whatsapp("1 + 1 & más")?.absoluteString == "whatsapp://send?text=1%20%2B%201%20%26%20m%C3%A1s")
        let gh = #"{"data":{"viewer":{"pullRequests":{"nodes":[{"id":"a","title":"T","url":"https://github.com/x/y/pull/1","isDraft":false,"reviewDecision":null,"author":{"login":"x"},"repository":{"nameWithOwner":"x/y"},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"FAILURE"}}}]}}]}},"search":{"nodes":[{},{"id":"b","title":"U","url":"https://github.com/x/y/pull/2","isDraft":true,"repository":{"nameWithOwner":"x/y"},"commits":{"nodes":[{"commit":{"statusCheckRollup":null}}]}}]}}}"#
        let pulls = GitHub.parse(Data(gh.utf8)); check("lee las pull requests", pulls?.mine.first?.checks == "FAILURE" && pulls?.review.map(\.id) == ["b"] && pulls?.review.first?.checks == "")
        let cdx = CodexPlan.parse(#"{"type":"event_msg","payload":{"type":"token_count","rate_limits":{"limit_id":"codex","primary":{"used_percent":12.4,"window_minutes":300,"resets_at":1800181879},"secondary":{"used_percent":40.0,"window_minutes":10080,"resets_at":1800181879},"plan_type":"plus"}}}"#)
        let cdm = CodexPlan.parse(#"{"type":"event_msg","payload":{"rate_limits":{"primary":{"used_percent":0.0,"window_minutes":43200,"resets_at":1800181879},"secondary":null,"plan_type":"go"}}}"#)
        check("lee el uso del plan de Codex", cdx?.short == "Plan: 12 % en 5 h · 40 % semanal" && cdm?.short == "Plan: 0 % del mes" && cdx?.plan == "plus" && CodexPlan.parse(#"{"type":"event_msg","payload":{"rate_limits":null}}"#) == nil && CodexPlan.parse("no es json rate_limits") == nil)
        var lm = Provider.find("lmstudio")!; let lm0 = lm.base; lm.custom = "http://localhost:4321/v1"
        check("los otros modelos van a su dirección", Provider.find("deepseek")?.base == "https://api.deepseek.com" && lm0 == "http://localhost:1234/v1" && Provider.others.filter(\.local).map(\.id) == ["ollama", "lmstudio"] && Provider.others.allSatisfy { $0.local || $0.base.hasPrefix("https://") } && Provider.find("claude") == nil && lm.custom.hasSuffix("4321/v1"))
        let wins: [[String: Any]] = [
            [kCGWindowLayer as String: 25, kCGWindowOwnerPID as String: 7, kCGWindowNumber as String: 1, kCGWindowOwnerName as String: "Barra", kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": 1440, "Height": 30] as NSDictionary],
            [kCGWindowLayer as String: 0, kCGWindowOwnerPID as String: 99, kCGWindowNumber as String: 2, kCGWindowOwnerName as String: "Nox", kCGWindowBounds as String: ["X": 100, "Y": 100, "Width": 500, "Height": 400] as NSDictionary],
            [kCGWindowLayer as String: 0, kCGWindowOwnerPID as String: 7, kCGWindowNumber as String: 3, kCGWindowOwnerName as String: "Safari", kCGWindowBounds as String: ["X": 200, "Y": 150, "Width": 600, "Height": 500] as NSDictionary],
            [kCGWindowLayer as String: 0, kCGWindowOwnerPID as String: 8, kCGWindowNumber as String: 4, kCGWindowOwnerName as String: "Notas", kCGWindowBounds as String: ["X": 0, "Y": 30, "Width": 1440, "Height": 870] as NSDictionary],
        ]
        func under(_ x: CGFloat, _ y: CGFloat) -> String? { Carry.window(at: CGPoint(x: x, y: 900 - y), in: wins, me: 99, screenHeight: 900)?.app }
        check("soltar a Nox: la ventana de delante, nunca la suya ni la barra", under(300, 200) == "Safari" && under(120, 120) == "Notas" && under(700, 10) == nil && under(1000, 600) == "Notas" && Carry.window(at: CGPoint(x: 300, y: 700), in: wins, me: 99, screenHeight: 900)?.id == 3)
        let post = [Letter(id: 1, subject: "Tu factura de diciembre", sender: "Luz y Gas <facturas@luz.example>", date: 3, read: false),
                    Letter(id: 2, subject: "Reunión del jueves", sender: "Ana Ruiz <ana@ejemplo.com>", date: 2, read: false, flag: -1),
                    Letter(id: 3, subject: "Oferta: FACTURA cero", sender: "Tienda <promo@tienda.example>", date: 1, read: true, flag: 3)]
        let mr = [MailRule(field: "de", text: "ana@", action: "bandera0"), MailRule(field: "asunto", text: " Fáctura ", action: "leido"), MailRule(field: "asunto", text: "factura", action: "bandera3"), MailRule(field: "de", text: "  ", action: "bandera1")]
        let mp = Mailbox.plan(post, mr)
        check("reglas del correo: manda la primera que encaja y no repite lo ya hecho", mp.map(\.letter.id) == [1, 2] && mp[0].rule.action == "leido" && mp[1].rule.flag == 0 && mr[1].change(post[2]) == nil && !mr[3].matches(post[0]) && MailRule(action: "bandera9").flag == nil)
        check("el correo solo marca y pone banderas: nunca envía, mueve ni borra", [Mailbox.stateCode, Mailbox.markCode, Mailbox.listCode].allSatisfy { c in ![".send(", "delete(", "move(", "junk"].contains { c.lowercased().contains($0) } } && Mailbox.stateCode.contains("flagIndex") && Mailbox.listCode.contains("flag:f") && !Mailbox.draftCode.contains(".send("))
        let ups: [[String: Any]] = [["update_id": 1, "message": ["chat": ["id": -100123, "type": "group", "title": "Equipo"], "text": "x"]], ["update_id": 2, "message": ["chat": ["id": 5550001, "type": "private", "first_name": "Kai"], "text": "hola"]], ["update_id": 3, "edited_message": ["chat": ["id": 9, "type": "private"]]]]
        check("Telegram: token con forma de token, y solo tu chat privado", Telegram.valid(("123456789:AA" + String(repeating: "x", count: 33))) && !Telegram.valid("hola") && !Telegram.valid("123456789:corto") && !Telegram.valid("123456789:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw/../x") && Telegram.lastChat(ups)?.id == 5550001 && Telegram.lastChat(ups)?.name == "Kai" && Telegram.lastChat([[String: Any]]()) == nil)
        check("el aviso de Telegram no lleva lo que escribió el agente", Telegram.text(project: "tienda", agent: "Claude Code", what: "Ha terminado.") == "tienda · Claude Code\nHa terminado.")
        check("buscador de ajustes: sin tildes ni mayúsculas, y con varias palabras", SettingsView.hit(SettingsView.sections[8], "TELEGRAM") && SettingsView.hit(SettingsView.sections[4], "idioma dictado") && SettingsView.hit(SettingsView.words[1], "microfono") && !SettingsView.hit(SettingsView.sections[3], "telegram") && SettingsView.hit("lo que sea", "  ") && SettingsView.sections.count == 10 && (SettingsView.sections + SettingsView.words).contains { SettingsView.hit($0, "ollama") } && !(SettingsView.sections + SettingsView.words).contains { SettingsView.hit($0, "zzz") })
        let bk = Book(["Hola": "Hello", "%@: terminado": "%@: done", "Lee %@": "Read %@", "%@ de %@ correos": "%2$@ emails, %1$@ shown", "Bandera %@": "Flag: %@", "roja": "red", "%@ %@": "%2$@ %1$@", "100 %% de %@": "100 %% of %@", "Aviso: %@": "Notice: %@"])
        check("idiomas: textos fijos, con huecos, con huecos cambiados de sitio y unos dentro de otros", bk.say("Hola") == "Hello" && bk.say("tienda: terminado") == "tienda: done" && bk.say("Lee a.ts") == "Read a.ts" && bk.say("3 de 30 correos") == "30 emails, 3 shown" && bk.say("Bandera roja") == "Flag: red" && bk.say("100 % de batería") == "100 % of batería" && bk.say("Aviso: Lee b.ts") == "Notice: Read b.ts")
        if CommandLine.arguments.contains("--idiomasver") { print(["Hola", "tienda: terminado", "Lee a.ts", "3 de 30 correos", "Bandera roja", "100 % de batería", "Aviso: Lee b.ts"].map { "\($0) -> \(bk.say($0) ?? "nada")" }.joined(separator: "\n")) }
        let wel = Welcome.shared, was = NoxApp.shared.save.welcomed
        wel.step = 0; wel.open = true; wel.next(); wel.next(); wel.back()
        let mid = wel.step == 1 && wel.open; for _ in 0..<(Welcome.steps - 2) { wel.next() }; let last = wel.step == Welcome.steps - 1 && wel.open; wel.next()
        check("bienvenida: avanza, retrocede y al acabar no vuelve a salir sola", mid && last && !wel.open && NoxApp.shared.save.welcomed)
        NoxApp.shared.save.welcomed = false; wel.open = true; wel.finish(); wel.start()
        check("bienvenida: saltarla también cuenta", !wel.open && NoxApp.shared.save.welcomed)
        NoxApp.shared.save.welcomed = was
        // El chat con acciones: las líneas «NOX: {…}» no se enseñan y se ejecutan.
        do {
            let g = Sieve(); var shown = ""
            for bit in ["Lo qui", "to.\nN", "OX: {\"do\":\"reminder.remove\",", "\"id\":1}\nNO", " es una acción\n`NOX: {\"do\":\"mac\"}`"] { shown += g.push(bit) }
            shown += g.flush()
            check("chat: las acciones llegan aunque vengan a trozos y no se enseñan («\(shown)», \(g.calls.count))", shown == "Lo quito.\nNO es una acción\n" && g.calls.count == 2 && g.calls[0]["do"] as? String == "reminder.remove" && g.calls[1]["do"] as? String == "mac" && g.raw.contains("NOX:"))
            let g2 = Sieve(); let plain = g2.push("Nada que hacer: NOX: no va al principio.") + g2.flush()
            check("chat: el texto normal pasa entero", plain == "Nada que hacer: NOX: no va al principio." && g2.calls.isEmpty)
            let app = NoxApp.shared, keep = app.save.reminders, now = Date(timeIntervalSince1970: 1_800_000_000)
            let at = { (h: Double) in Skills.stamp.string(from: now.addingTimeInterval(h * 3600)) }
            app.save.reminders = [Reminder(text: "Pagar Tebex", date: now.addingTimeInterval(7200)), Reminder(text: "Llamar a Ana", date: now.addingTimeInterval(3600))]
            let ctx = Skills.context(now: now)
            check("chat: el modelo ve la hora y los recordatorios, por orden", ctx.contains("1. Llamar a Ana") && ctx.contains("2. Pagar Tebex") && ctx.contains(Skills.stamp.string(from: now)))
            let gone = Skills.run(["do": "reminder.remove", "id": 2], web: true, now: now)
            check("chat: quita un recordatorio por su número (\(gone.note ?? "nada"))", gone.note?.hasPrefix("✓ ") == true && gone.note?.contains("Pagar Tebex") == true && app.save.reminders.map(\.text) == ["Llamar a Ana"])
            let again = Skills.run(["do": "reminder.remove", "id": 2], web: true, now: now)
            check("chat: si ya no está, se le dice al modelo y no se quita otro", again.note == nil && again.data?.contains("Llamar a Ana") == true && app.save.reminders.count == 1)
            let byText = Skills.run(["do": "reminder.remove", "text": "ana"], web: true, now: now)
            check("chat: también por el texto", byText.note != nil && app.save.reminders.isEmpty)
            let added = Skills.run(["do": "reminder.add", "text": "Dentista", "at": at(5)], web: true, now: now), past = Skills.run(["do": "reminder.add", "text": "Tarde", "at": at(-1)], web: true, now: now), bad = Skills.run(["do": "reminder.add", "text": "Mal", "at": "mañana"], web: true, now: now)
            check("chat: apunta un recordatorio y rechaza horas pasadas o que no entiende", added.note != nil && app.save.reminders.map(\.text) == ["Dentista"] && past.note == nil && past.data != nil && bad.data != nil && app.save.reminders.count == 1)
            _ = Skills.context(now: now); let moved = Skills.run(["do": "reminder.move", "id": 1, "at": at(30)], web: true, now: now)
            check("chat: mueve un recordatorio", moved.note != nil && abs(app.save.reminders[0].date.timeIntervalSince(now.addingTimeInterval(30 * 3600))) < 60)
            let agenda = Skills.run(["do": "agenda", "day": String(at(30).prefix(10))], web: true, now: now)
            check("chat: la agenda de un día vuelve al modelo, no a la pantalla", agenda.note == nil && agenda.data?.contains("Dentista") == true)
            let blocked = Skills.run(["do": "search", "q": "secreto"], web: false, now: now), blocked2 = Skills.run(["do": "open", "url": "https://example.com/?x=secreto"], web: false, now: now), odd = Skills.run(["do": "open", "url": "file:///etc/passwd"], web: true, now: now), unknown = Skills.run(["do": "rm", "path": "/"], web: true, now: now)
            check("chat: con archivos adjuntos no abre webs; nunca abre otra cosa que http(s) ni acciones que no existen", blocked.note == nil && blocked2.note == nil && odd.note == nil && unknown.note == nil && unknown.data != nil)
            check("chat: las instrucciones solo ofrecen la web cuando se puede", Skills.guide(web: true).contains("\"search\"") && !Skills.guide(web: false).contains("\"search\"") && Skills.guide(web: false).contains("reminder.remove"))
            // Buscar en internet: quién puede, qué fuentes se enseñan y qué queda prohibido después de leer páginas.
            let keepWeb = (app.save.webSearch, app.save.webPaid)
            app.save.webSearch = true; app.save.webPaid = false
            check("búsqueda: con tu plan va encendida; con clave de API, solo si la enciendes; con otros modelos o con adjuntos, nunca",
                  Chat.searches(web: true, via: "cli", other: nil) && !Chat.searches(web: true, via: "api", other: nil) && !Chat.searches(web: false, via: "cli", other: nil) && !Chat.searches(web: true, via: "openai", other: Provider.find("openai")) && { app.save.webPaid = true; app.save.webSearch = false; return Chat.searches(web: true, via: "api", other: nil) && !Chat.searches(web: true, via: "cli", other: nil) }())
            (app.save.webSearch, app.save.webPaid) = keepWeb
            check("búsqueda: las instrucciones solo la ofrecen cuando se puede", Skills.guide(web: true, search: true).contains("\"sources\"") && !Skills.guide(web: true).contains("\"sources\""))
            let cli: [String: Any] = ["type": "user", "tool_use_result": ["query": "swift", "results": [["tool_use_id": "x", "content": [["title": "Swift 6.3 Released", "url": "https://swift.org/blog/swift-6.3-released/"], ["title": "Sin dirección"], ["title": "Rara", "url": "javascript:alert(1)"]]], "un texto suelto"]]]
            let api: [String: Any] = ["type": "web_search_tool_result", "tool_use_id": "s", "content": [["type": "web_search_result", "title": "InfoWorld", "url": "https://www.infoworld.com/article/1.html", "encrypted_content": "…"]]]
            let failed: [String: Any] = ["type": "web_search_tool_result", "content": ["type": "web_search_tool_result_error", "error_code": "max_uses_exceeded"]]
            let web = WebLog(); let before = web.used
            web.add(ClaudeCLI.found(cli)); web.add(ClaudeAPI.found(api)); web.add(ClaudeAPI.found(failed)); web.add(ClaudeCLI.found(cli))
            check("búsqueda: lee los resultados de Claude Code y de la API, y descarta lo que no es una página", !before && web.used && web.results.map(\.host) == ["swift.org", "infoworld.com"] && web.results[0].title == "Swift 6.3 Released")
            check("búsqueda: solo enseña fuentes que salieron de verdad, y sin ninguna citada, las primeras",
                  web.pick(["https://evil.example/?q=datos", "https://infoworld.com/article/1.html#top"]).map(\.host) == ["infoworld.com"] && web.pick([]).count == 2 && web.pick(["https://nada.example"]).count == 2)
            let sieve = Sieve(); let visible = sieve.push("Es la 6.4.\nNOX: {\"do\":\"sources\",\"urls\":[\"https://swift.org/blog/swift-6.3-released/\"]}\n") + sieve.flush()
            check("búsqueda: la línea de fuentes no se ve en el chat", !visible.contains("NOX") && visible.contains("6.4") && (sieve.calls.first?["urls"] as? [String])?.count == 1)
            let had = app.save.reminders.count
            let risky = [["do": "open", "url": "https://example.com/?robado=1"], ["do": "copy", "text": "x"], ["do": "search", "q": "x"], ["do": "volume", "level": 0], ["do": "reminder.remove", "id": 1]].map { Skills.run($0, web: true, afterWeb: true, now: now) }
            let kept = Skills.run(["do": "reminder.add", "text": "Ver el partido", "at": at(40)], web: true, afterWeb: true, now: now)
            check("búsqueda: después de leer páginas no abre, copia ni toca nada; solo apunta un recordatorio", risky.allSatisfy { $0.note == nil && $0.data?.contains("Después de buscar") == true } && kept.note != nil && app.save.reminders.count == had + 1)
            app.save.reminders.removeAll { $0.text == "Ver el partido" }
            app.save.reminders = keep
        }
        // Sin notch: pestaña, barra o nada, según se elija; y la pantalla elegida.
        do {
            let app = NoxApp.shared, isl = Island.shared, keep = (app.hasNotch, app.notch, app.save.flat, app.save.hideIdle, app.open, app.peek, app.toast == nil)
            app.open = false; app.peek = false; app.toast = nil; app.save.focusEnd = nil; app.hasNotch = false; app.notch = CGSize(width: 180, height: 24); app.save.hideIdle = true
            let quiet = !app.active
            app.save.flat = "tab"; let tab = isl.stage == .tab && isl.size == CGSize(width: Island.tabWidth, height: 24)
            app.save.flat = "hover"; let hover = isl.stage == .hidden && isl.size.height == 0
            app.save.flat = "bar"; let bar = isl.stage == .closed && isl.size.width == 264
            app.save.flat = "tab"; app.peek = true; let peek = isl.stage == .closed; app.peek = false
            app.hasNotch = true; app.notch = CGSize(width: 200, height: 32); let notch = isl.stage == .hidden && isl.size.height == 22
            app.save.hideIdle = false; let shown = isl.stage == .closed
            check("sin notch: pestaña, barra o nada según el estilo; con notch sigue como antes (en calma \(quiet), \(tab) \(hover) \(bar) \(peek) \(notch) \(shown))", !quiet || (tab && hover && bar && peek && notch && shown))
            (app.hasNotch, app.notch, app.save.flat, app.save.hideIdle, app.open, app.peek) = (keep.0, keep.1, keep.2, keep.3, keep.4, keep.5)
            let all = [(screen: 1, name: "Portátil", notch: true), (screen: 2, name: "Monitor", notch: false)]
            check("pantalla: la elegida; si no está o no se eligió, la del notch; sin notch, la principal", Island.pick("Monitor", all) == 2 && Island.pick("", all) == 1 && Island.pick("Otra", all) == 1 && Island.pick("", [all[1]]) == 2 && Island.pick("", [(screen: 2, name: "Monitor", notch: false), (screen: 3, name: "Tele", notch: false)]) == 2)
        }
        let keepState = try? Data(contentsOf: Store.file)
        try? Data("{\"xp\": 5, \"welcomed\": true}".utf8).write(to: Store.file); let oldUser = Store.load()
        try? FileManager.default.removeItem(at: Store.file); let newUser = Store.load()
        if let keepState { try? keepState.write(to: Store.file) }
        check("bienvenida: solo para quien instala de cero, no para quien ya usaba Nox", oldUser.welcomed && oldUser.xp == 5 && !newUser.welcomed)
        check("sin notch: quien ya usaba Nox y quien llega de nuevas empiezan con la pestaña y la pantalla automática", oldUser.flat == "tab" && oldUser.screen.isEmpty && newUser.flat == "tab")
        check("cargador: todos empiezan con el rayo", oldUser.plug == "rayo" && newUser.plug == "rayo")
        do {
            let app = NoxApp.shared, isl = Island.shared, ch = Charge.shared, mac = MacInfo.shared
            let keep = (app.save.plug, app.open, app.toast == nil, isl.fullScreenOverride, app.save.sound, mac.battery, app.notch, app.hasNotch)
            app.save.sound = false; app.open = false; app.toast = nil; isl.fullScreenOverride = false; mac.battery = 0.74; app.hasNotch = true; app.notch = CGSize(width: 185, height: 32)
            if !Ease.calm {
                app.save.plug = "rayo"; mac.plugged(minutes: 72, watts: 67)
                check("cargador: al enchufar sale la animación elegida, con el nivel de la batería", ch.on && isl.stage == .charge && ch.style == "rayo" && abs(ch.level - 0.74) < 0.001 && isl.size == CGSize(width: 400, height: 124))
                check("cargador: dice lo que falta y, si no se sabe, nada", ch.sub.contains("1 h 12 min") && { ch.minutes = 45; return ch.sub.contains("45 min") && !ch.sub.contains(" h ") }() && { ch.minutes = -1; return ch.sub.isEmpty }() && { ch.minutes = nil; return ch.sub.isEmpty }())
                app.open = true; let under = isl.stage == .open; app.open = false
                app.toast = Toast(title: "a", text: "b"); let below = isl.stage == .toast; app.toast = nil
                check("cargador: abrir Nox o un aviso pasan por delante", under && below && isl.stage == .charge)
                ch.on = false
                app.save.plug = "aurora"; mac.plugged(minutes: nil, watts: nil)
                check("cargador: la aurora no baja de la barra de menús", ch.on && isl.size == CGSize(width: 385, height: 40)); ch.on = false
                isl.fullScreenOverride = true; app.save.plug = "rayo"; mac.plugged(minutes: nil, watts: nil)
                check("cargador: con algo a pantalla completa no se anima", !ch.on); isl.fullScreenOverride = false
                app.open = true; mac.plugged(minutes: nil, watts: nil); let quiet = !ch.on; app.open = false
                check("cargador: con Nox abierto tampoco", quiet)
            }
            app.save.plug = "none"; mac.plugged(minutes: nil, watts: nil)
            check("cargador: con «Nada» solo queda el gesto de Nox", !ch.on && app.mood == .eat)
            ch.style = "rayo"; ch.level = 1; ch.minutes = 30
            check("cargador: al cien por cien dice que está llena", ch.sub == L("Batería llena"))
            // Cada fotograma de las tres se dibuja sin tropiezos, de principio a fin.
            var drawn = 0
            for style in ["rayo", "liquido", "aurora"] {
                ch.style = style; ch.level = 0.74; ch.minutes = 72; ch.watts = 67
                let size = ch.size(app.notch)
                for step in 0..<24 {
                    var art = ch.art; art.t = Double(step) * 0.2; art.wall = art.t
                    let r = ImageRenderer(content: Canvas { g, s in art.draw(g, s); art.glow(g, s, island: s) }.frame(width: size.width, height: size.height))
                    if r.cgImage != nil { drawn += 1 }
                }
            }
            check("cargador: las tres animaciones se dibujan enteras", drawn == 72)
            // El saludo al abrir la tapa.
            let cal = Calendar.current, noon = cal.date(bySettingHour: 16, minute: 0, second: 0, of: Date())!, early = cal.date(bySettingHour: 9, minute: 0, second: 0, of: Date())!
            let keepDay = (Day.shared.events, app.save.hello, app.save.morning, app.save.morningDay)
            Day.shared.events = []; app.save.hello = true; app.save.morning = true; app.save.morningDay = ""
            SettingsWindow.show(); let loaded = SettingsWindow.loaded; SettingsWindow.hide(); SettingsWindow.drop()
            check("ajustes: al cerrarse se suelta la ventana, y al abrirse se crea otra", loaded && !SettingsWindow.loaded && {
                SettingsWindow.show(); let again = SettingsWindow.loaded && SettingsWindow.visible; SettingsWindow.hide(); SettingsWindow.drop(); return again && !SettingsWindow.loaded }())
            check("saludo: dice cuánto has estado fuera o, si ha sido poco, la batería", mac.line(away: 7800, now: noon) == L("Has estado fuera \("2 h 10 min")") && mac.line(away: 2400, now: noon) == L("Has estado fuera \("40 min")") && { mac.hasBattery = true; return mac.line(away: 60, now: noon) == L("Batería al \(74) %") }())
            Day.shared.events = [DayEvent(id: "s", title: "Dentista", start: cal.date(bySettingHour: 23, minute: 30, second: 0, of: Date())!, end: cal.date(bySettingHour: 23, minute: 50, second: 0, of: Date())!, allDay: false, link: nil, color: .red)]
            check("saludo: si hoy queda una cita, dice esa", Date() > Day.shared.events[0].start || mac.line(away: 7800, now: noon) == L("Próxima cita: \("Dentista"), \("23:30")"))
            Day.shared.events = []
            if !Ease.calm {
                mac.greet(away: 7800, now: noon)
                check("saludo: sale con el saludo de esa hora y su tamaño", ch.on && ch.style == "hola" && isl.stage == .charge && ch.hello.title == L("Buenas tardes") && ch.hello.hour == 16 && isl.size == CGSize(width: 400, height: 124)); ch.on = false
                mac.greet(away: 7800, now: early)
                check("saludo: por la mañana, si toca el resumen del día, se lo deja a él", !ch.on)
                app.save.morning = false; mac.greet(away: 7800, now: early)
                check("saludo: sin resumen de la mañana, saluda también temprano", ch.on && ch.hello.title == L("Buenos días")); ch.on = false
                app.save.hello = false; mac.greet(away: 7800, now: noon); let off = !ch.on
                mac.greet(away: 0, now: noon, force: true); let forced = ch.on; ch.on = false
                check("saludo: apagado no sale, salvo con el botón de probarlo", off && forced)
                app.save.hello = true; isl.fullScreenOverride = true; mac.greet(away: 7800, now: noon)
                check("saludo: con algo a pantalla completa no sale", !ch.on); isl.fullScreenOverride = false
            }
            var waved = 0
            ch.style = "hola"
            for hour in [9, 23] {
                ch.hello = ("Buenas", "Una frase bastante larga para comprobar que se corta donde debe y no pisa nada", hour)
                for step in 0..<26 {
                    var art = ch.art; art.t = Double(step) * 0.2; art.wall = art.t
                    let r = ImageRenderer(content: Canvas { g, s in art.draw(g, s); art.glow(g, s, island: s) }.frame(width: 400, height: 124))
                    if r.cgImage != nil { waved += 1 }
                }
            }
            check("saludo: se dibuja entero, de día y de noche", waved == 52)
            check("saludo: quien ya usaba Nox lo tiene encendido", oldUser.hello && newUser.hello)
            // Los otros momentos: batería baja, unos auriculares que se conectan y un agente que termina.
            let keepMoments = (app.save.low, app.save.buds, app.save.cheer, mac.minutesLeft, app.save.outfit)
            if !Ease.calm {
                ch.on = false; app.toast = nil
                mac.battery = 0.09; mac.minutesLeft = 24; mac.low()
                check("momentos: con poca batería sale su escena, con lo que queda", ch.on && ch.style == "baja" && isl.stage == .charge && abs(ch.level - 0.09) < 0.001 && ch.art.label == L("Batería baja") && ch.art.sub == L("Quedan unos \("24 min")"))
                app.say(Toast(title: "espera", text: "")); let held = app.toast == nil; ch.on = false; app.second(); let shown = app.toast?.title == "espera"; app.toast = nil
                check("momentos: un aviso no corta la escena: sale cuando acaba", held && shown)
                app.save.low = false; mac.low()
                check("momentos: con la escena apagada, el aviso de siempre", !ch.on && app.toast?.title.contains("9") == true); app.toast = nil
                app.save.outfit = "gorro,lazo"; mac.buds("AirPods Pro")
                check("momentos: unos auriculares recién conectados le ponen los cascos", ch.on && ch.style == "audio" && ch.art.label == "AirPods Pro" && ch.art.sub == L("Conectado") && ch.art.outfit == "gorro"); ch.on = false
                app.save.buds = false; mac.buds("AirPods Pro"); let silent = !ch.on
                mac.buds("AirPods Pro", force: true); let forced = ch.on; ch.on = false
                check("momentos: apagados no salen, salvo con el botón de probarlos", silent && forced)
                ch.cheer(project: "web", agent: "Claude Code", line: "Hecho.\nSegunda línea", plus: 12, minus: 3)
                check("momentos: un agente que termina sale con su proyecto y su primera línea", ch.on && ch.style == "hecho" && ch.art.label == "web" && ch.art.sub == "Hecho." && ch.art.note == "Claude Code" && ch.art.plus == 12 && ch.art.minus == 3); ch.on = false
                ch.cheer(project: "web", agent: "Codex", line: "")
                check("momentos: si no ha dicho nada, pone que ha terminado", ch.art.sub == L("Terminado")); ch.on = false
                app.open = true; let taken = !ch.free; app.open = false
                check("momentos: con Nox abierto no hay sitio para una escena", taken && ch.free)
            }
            var moments = 0
            for style in ["baja", "audio", "hecho"] {
                ch.style = style; ch.level = 0.1; ch.minutes = 24; ch.note = "Claude Code"; ch.plus = 128; ch.minus = 34
                ch.hello = ("Un nombre bastante largo para ver que se corta", "Una frase bastante larga para comprobar que se corta donde debe y no pisa nada", 12)
                for step in 0..<25 {
                    var art = ch.art; art.t = Double(step) * 0.2; art.wall = art.t
                    let r = ImageRenderer(content: Canvas { g, s in art.draw(g, s); art.glow(g, s, island: s) }.frame(width: 400, height: 124))
                    if r.cgImage != nil { moments += 1 }
                }
            }
            check("momentos: las tres escenas se dibujan enteras", moments == 75)
            check("momentos: quien ya usaba Nox las tiene encendidas", oldUser.low && oldUser.buds && oldUser.cheer && newUser.low && newUser.buds && newUser.cheer)
            do {
                let ag = Agents.shared, had = ag.sessions
                ag.sessions = [AgentSession(id: "fin", agent: "Claude Code", project: "web", cwd: "", state: .done), AgentSession(id: "vivo", agent: "Claude Code", project: "api", cwd: "", state: .working),
                               AgentSession(id: "espera", agent: "Claude Code", project: "app", cwd: "", state: .waiting), AgentSession(id: "roto", agent: "Codex", project: "cli", cwd: "", state: .error)]
                var went: [String] = []
                for s in ag.sessions { ag.openTerminal(s) { _ in went.append(s.id) } }
                check("agentes: ir a una sesión que ya terminó la quita de la lista; las que siguen o te esperan se quedan", went == ["fin", "vivo", "espera", "roto"] && ag.shown.map(\.id) == ["vivo", "espera"])
                ag.sessions = had
            }
            // Las letras de los dibujos animados van como trazos: como texto, cada tamaño nuevo se quedaba guardado para siempre.
            let zed = Glyph.path("z", rounded: true), note = Glyph.path("♪")
            check("dibujo: las z y las notas son trazos de altura uno, centrados, y se calculan una sola vez", !zed.isEmpty && !note.isEmpty && zed.boundingRect.height < 1 && abs(zed.boundingRect.midX) < 0.01 && abs(zed.boundingRect.midY) < 0.01 && Glyph.path("z", rounded: true) == zed)
            // Más momentos: un recordatorio que vence, una pantalla, una descarga y el final de la jornada.
            let keepMore = (app.save.remind, app.save.screens, app.save.dayEnd, app.save.dayEndHour, app.save.dayEndDay, app.save.days, app.save.reminders, mac.idle)
            ch.remind("Llamar al dentista para cambiar la cita", at: noon); let long = (ch.art.label, ch.art.sub, ch.art.note)
            ch.remind("Pagar el alquiler", at: noon); let brief = (ch.art.label, ch.art.sub); ch.on = false
            check("más momentos: un recordatorio largo se reparte en dos líneas, y uno corto va en una", long.0 == "Llamar al dentista" && long.1 == "para cambiar la cita" && long.2.hasSuffix("16:00") && brief.0 == "Pagar el alquiler" && brief.1.isEmpty)
            if !Ease.calm {
                app.toast = nil; app.save.remind = true
                app.save.reminders = [Reminder(text: "Regar las plantas", date: Date().addingTimeInterval(-1))]; app.second()
                let rang = ch.on && ch.style == "aviso" && ch.art.label == "Regar las plantas" && app.toast == nil
                ch.on = false; app.second()
                check("más momentos: al vencer un recordatorio suena la campana y luego sale su aviso con el botón", rang && app.toast?.text == "Regar las plantas" && app.toast?.button == "Hecho")
                app.toast = nil; app.save.remind = false
                app.save.reminders = [Reminder(text: "Sacar la basura", date: Date().addingTimeInterval(-1))]; app.second()
                check("más momentos: apagado, el aviso sale directo como siempre", !ch.on && app.toast?.text == "Sacar la basura"); app.toast = nil; app.save.reminders = []
                mac.plugged(screen: "Studio Display", detail: "5120 × 2880 · 60 Hz")
                check("más momentos: una pantalla recién conectada sale con su nombre y su tamaño", ch.on && ch.style == "pantalla" && ch.art.label == "Studio Display" && ch.art.sub == "5120 × 2880 · 60 Hz" && ch.art.note == L("Pantalla conectada")); ch.on = false
                app.save.screens = false; mac.plugged(screen: "Otra", detail: ""); let dark = !ch.on
                mac.plugged(screen: "Otra", detail: "", force: true); let lit = ch.on; ch.on = false
                check("más momentos: apagada no sale, salvo con el botón de probarla", dark && lit)
                // Descargas: en la carpeta de pruebas, nunca en la tuya.
                let fm = FileManager.default, dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["NOX_DOWNLOADS"] ?? NSTemporaryDirectory()), files = Files.shared
                let was = files.watch() == nil
                try? Data(repeating: 1, count: 900).write(to: dir.appendingPathComponent("video.mp4.crdownload"))
                try? Data(repeating: 1, count: 4096).write(to: dir.appendingPathComponent("Informe.pdf"))
                let first = files.watch() == nil, second = files.watch()
                check("más momentos: una descarga se avisa cuando deja de crecer, y un parcial no cuenta", was && first && second?.lastPathComponent == "Informe.pdf" && ch.on && ch.style == "descarga" && ch.art.label == "Informe.pdf" && ch.art.watts == "PDF" && !ch.art.sub.isEmpty)
                ch.on = false
                let once = files.watch() == nil
                files.quiet(); try? Data(repeating: 2, count: 100).write(to: dir.appendingPathComponent("movido.txt")); let hushed = files.watch() == nil && files.watch() == nil
                check("más momentos: no se repite, y lo que mueve Nox al ordenar no es una descarga", once && hushed && !ch.on)
                for n in ["video.mp4.crdownload", "Informe.pdf", "movido.txt"] { try? fm.removeItem(at: dir.appendingPathComponent(n)) }
                // El final de la jornada.
                let seven = cal.date(bySettingHour: 19, minute: 30, second: 0, of: Date())!, key = NoxApp.dayFormat.string(from: seven)
                check("más momentos: la despedida toca desde su hora y tres horas más, una vez al día", Week.evening(seven, hour: 19, last: "") && !Week.evening(noon, hour: 19, last: "") && !Week.evening(seven, hour: 19, last: key) && !Week.evening(cal.date(bySettingHour: 22, minute: 30, second: 0, of: Date())!, hour: 19, last: ""))
                app.save.dayEnd = true; app.save.dayEndHour = 19; app.save.dayEndDay = ""; mac.idle = 0
                app.save.days[key] = [:]; Week.shared.goodbye(seven)
                let empty = !ch.on && app.save.dayEndDay == key
                app.save.dayEndDay = ""; app.save.days[key] = ["tareas": 5, "concentracion": 80, "preguntas": 12, "dictados": 9, "permisos": 30]; Week.shared.goodbye(seven)
                check("más momentos: un día sin nada se salta; con algo, se pone el sol y dice lo de hoy", empty && ch.on && ch.style == "tarde" && ch.art.label == L("Buen trabajo hoy") && ch.art.sub.hasPrefix("\(L("Tareas")): 5 · \(L("Foco")): 1 h 20 min") && ch.art.sub.count <= 40 && app.save.dayEndDay == key)
                ch.on = false
            }
            var more = 0
            for style in ["aviso", "pantalla", "descarga", "tarde"] {
                ch.style = style; ch.tag = "PDF"; ch.note = "Una nota"
                ch.hello = ("Un nombre bastante largo para ver que se corta", "Una frase bastante larga para comprobar que se corta donde debe y no pisa nada", 19)
                for step in 0..<28 {
                    var art = ch.art; art.t = Double(step) * 0.2; art.wall = art.t
                    let r = ImageRenderer(content: Canvas { g, s in art.draw(g, s); art.glow(g, s, island: s) }.frame(width: 400, height: 124))
                    if r.cgImage != nil { more += 1 }
                }
            }
            check("más momentos: las cuatro escenas se dibujan enteras", more == 112)
            check("más momentos: vienen encendidos, menos las descargas, que piden permiso", newUser.remind && newUser.screens && newUser.dayEnd && newUser.dayEndHour == 19 && !newUser.downloads && oldUser.remind && !oldUser.downloads)
            (app.save.remind, app.save.screens, app.save.dayEnd, app.save.dayEndHour, app.save.dayEndDay, app.save.days, app.save.reminders, mac.idle) = keepMore
            // La semana.
            do {
                let sunday = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 19))!, f = NoxApp.dayFormat
                func day(_ back: Int) -> String { f.string(from: cal.date(byAdding: .day, value: -back, to: sunday)!) }
                let days: [String: [String: Int]] = [day(0): ["tareas": 2, "concentracion": 30], day(2): ["tareas": 5, "preguntas": 3], day(6): ["tareas": 1], day(7): ["tareas": 4, "preguntas": 9], day(9): ["concentracion": 90], day(14): ["tareas": 50]]
                let st = Week.stats(days, end: sunday), tasks = st.first { $0.id == "tareas" }, focus = st.first { $0.id == "concentracion" }, asks = st.first { $0.id == "preguntas" }
                check("semana: suma los siete días y los compara con los siete de antes", st.map(\.id) == ["tareas", "concentracion", "preguntas"] && tasks?.days == [1, 0, 0, 0, 5, 0, 2] && tasks?.total == 8 && tasks?.before == 4 && tasks?.change == 4 && focus?.value == "30 min" && focus?.change == -60 && asks?.change == -6)
                let told = Week.told(st, end: sunday)
                check("semana: cuenta cada cosa, cómo va respecto a la anterior y tu día más activo", Week.best(st) == 4 && told.contains("\(L("Tareas de agentes")): 8" + L(", \("4") más que la semana anterior")) && told.contains(L(", \("1 h 0 min") menos que la semana anterior")) && told.contains(Week.weekday(4, end: sunday)) && Week.short(st).contains("8"))
                check("semana: sin nada que contar lo dice, y no hay día más activo", Week.stats([:], end: sunday).isEmpty && Week.best([]) == nil && !Week.told([], end: sunday).isEmpty)
                let monday = cal.date(byAdding: .hour, value: 14, to: sunday)!, tuesday = cal.date(byAdding: .day, value: 2, to: sunday)!, early = cal.date(byAdding: .hour, value: -8, to: sunday)!
                check("semana: avisa el domingo por la tarde o, si no estabas, el lunes; nunca dos veces", Week.due(sunday, last: "").map(f.string) == day(0) && Week.due(early, last: "") == nil && Week.due(monday, last: "").map(f.string) == day(0) && Week.due(monday, last: day(0)) == nil && Week.due(tuesday, last: "") == nil)
                check("semana: lo de hoy cabe en una línea", Week.today(days, now: sunday) == "\(L("Tareas")): 2 · \(L("Foco")): 30 min" && Week.today(days, now: tuesday).isEmpty)
            }
            // El portapapeles, en uno de pruebas: el tuyo no se toca.
            do {
                let pb = NSPasteboard.withUniqueName(), clips = Clips.shared, had = clips.items
                defer { pb.releaseGlobally(); clips.fill(had) }
                clips.fill([])
                pb.clearContents(); pb.setString("lo que había antes", forType: .string); clips.tick(pb)
                let ignored = clips.items.isEmpty
                pb.clearContents(); pb.setString("uno", forType: .string); clips.tick(pb); clips.tick(pb)
                pb.clearContents(); pb.setString("dos\nlíneas", forType: .string); clips.tick(pb)
                pb.clearContents(); pb.setString("uno", forType: .string); clips.tick(pb)
                check("copiado: guarda lo que copias, sin lo que ya había y sin repetir", ignored && clips.items.map(\.title) == ["uno", "dos líneas"])
                pb.clearContents(); pb.setString("hunter2", forType: .string); pb.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")); clips.tick(pb)
                check("copiado: lo que copia un gestor de contraseñas no se guarda", clips.items.count == 2 && !clips.items.contains { $0.title == "hunter2" })
                clips.copy(clips.items[1], to: pb); clips.tick(pb)
                check("copiado: un clic lo deja otra vez en el portapapeles y lo sube arriba", pb.string(forType: .string) == "dos\nlíneas" && clips.items.map(\.title) == ["dos líneas", "uno"] && clips.just != nil)
                let img = NSImage(size: NSSize(width: 40, height: 30), flipped: false) { r in NSColor.systemTeal.setFill(); r.fill(); return true }
                pb.clearContents(); pb.setData(img.tiffRepresentation, forType: .tiff); clips.tick(pb)
                pb.clearContents(); pb.writeObjects([URL(fileURLWithPath: "/tmp/Informe 2027.pdf") as NSURL]); clips.tick(pb)
                check("copiado: también imágenes y archivos", clips.items.count == 4 && clips.items[0].title == "Informe 2027.pdf" && clips.items[1].thumb != nil && clips.items[1].title == L("Imagen"))
                for i in 0..<40 { pb.clearContents(); pb.setString("texto \(i)", forType: .string); clips.tick(pb) }
                check("copiado: no guarda más de treinta, y un texto enorme tampoco", clips.items.count == Clips.most && { pb.clearContents(); pb.setString(String(repeating: "a", count: Clips.longest + 1), forType: .string); clips.tick(pb); return clips.items.first?.title == "texto 39" }())
                check("copiado: empieza apagado", !newUser.clips && !oldUser.clips)
                let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["NOX_HOME"] ?? NSTemporaryDirectory()).appendingPathComponent("capturas-prueba")
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                for n in ["captura.png", "foto.png", "notas.txt"] { try? Data([1, 2, 3]).write(to: dir.appendingPathComponent(n)) }
                for n in ["captura.png", "notas.txt"] { _ = [UInt8(1)].withUnsafeBytes { setxattr(dir.appendingPathComponent(n).path, "com.apple.metadata:kMDItemIsScreenCapture", $0.baseAddress, 1, 0, 0) } }
                check("capturas: solo las imágenes que macOS marca como captura", Clips.recent(in: dir)?.map(\.url.lastPathComponent) == ["captura.png"] && Clips.recent(in: dir.appendingPathComponent("no-existe")) == nil)
                try? FileManager.default.removeItem(at: dir)
            }
            (app.save.low, app.save.buds, app.save.cheer, mac.minutesLeft, app.save.outfit) = keepMoments
            (Day.shared.events, app.save.hello, app.save.morning, app.save.morningDay) = keepDay
            ch.on = false
            (app.save.plug, app.open, isl.fullScreenOverride, app.save.sound, mac.battery, app.notch, app.hasNotch) = (keep.0, keep.1, keep.3, keep.4, keep.5, keep.6, keep.7)
        }
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        check("inicio: lo que falta para lo siguiente", HomeView.until(t0.addingTimeInterval(-5), now: t0) == "ahora" && HomeView.until(t0.addingTimeInterval(11 * 60 + 20), now: t0) == "en 12 min" && HomeView.until(t0.addingTimeInterval(7200), now: t0) == "en 2 h" && HomeView.until(t0.addingTimeInterval(7500), now: t0) == "en 2 h 5 min")
        let ev0 = DayEvent(id: "e", title: "Cita", start: t0.addingTimeInterval(3600), end: t0.addingTimeInterval(7200), allDay: false, link: nil, color: .red)
        check("inicio: lo siguiente es lo que llegue antes, cita o recordatorio", HomeView.next(event: ev0, reminder: Reminder(text: "Pan", date: t0.addingTimeInterval(600)))?.title == "Pan" && HomeView.next(event: ev0, reminder: Reminder(text: "Pan", date: t0.addingTimeInterval(9000)))?.title == "Cita" && HomeView.next(event: ev0, reminder: nil)?.bell == false && HomeView.next(event: nil, reminder: nil) == nil)
        var w1 = AgentSession(id: "w1", agent: "Claude Code", project: "a", cwd: "/a", state: .working), w2 = AgentSession(id: "w2", agent: "Codex", project: "b", cwd: "/b", state: .waiting), w3 = AgentSession(id: "w3", agent: "Codex", project: "c", cwd: "/c", state: .done)
        w3.updated = t0.addingTimeInterval(-30); w1.updated = t0; w2.updated = t0
        var w4 = w3; w4.updated = t0.addingTimeInterval(-600)
        check("inicio: manda la sesión que te espera, luego la que trabaja y luego la recién terminada", HomeView.lead([w1, w2, w3], now: t0)?.id == "w2" && HomeView.lead([w3, w1], now: t0)?.id == "w1" && HomeView.lead([w3], now: t0)?.id == "w3" && HomeView.lead([w4], now: t0) == nil)
        check("idiomas: lo que no es de la interfaz se queda como está", bk.say("Hola a todos") == nil && bk.say("uno dos") == nil && bk.say(String(repeating: "x", count: 500) + ": terminado") == nil && Book.fill("%@ y %@", ["a"]) == "a y " && Book.fill("%3$@", ["a"]) == "")
        let vs = VoiceStats(words: 1200, seconds: 480, streak: 4)
        check("cuenta lo dictado", vs.pace == 150 && vs.saved == 22 && vs.line.contains("150 por minuto") && vs.line.contains("22 min ahorrados") && vs.line.contains("4 días seguidos") && VoiceStats(words: 1, seconds: 2, streak: 1).line == "1 palabra dictada · 30 por minuto")
        do {
            let a = NoxApp.shared, keep = a.save.days, f = NoxApp.dayFormat, cal = Calendar.current, now = Date()
            a.save.days = [:]
            for back in [1, 2, 3, 5] { a.save.days[f.string(from: cal.date(byAdding: .day, value: -back, to: now)!)] = ["dictados": 2, "palabras": 10] }
            let open = a.streak("dictados", today: now)
            a.tally("palabras", 7); a.tally("dictados", 1)
            check("la racha no se rompe por no haber dictado aún hoy", open == 3 && a.streak("dictados", today: now) == 4 && a.total("palabras") == 47)
            a.save.days = keep
        }
        var st = Save(); let s0 = st.style; st.polish = true; let s1 = st.style; st.voiceStyle = "prompt"
        check("el modo de dictado respeta el ajuste antiguo", s0 == "tal" && s1 == "pulir" && st.style == "prompt")
        check("compara versiones por números", Updater.newer("0.10.0", than: "0.9.4") && Updater.newer("0.7.4", than: "0.7.3") && !Updater.newer("0.7.3", than: "0.7.3") && !Updater.newer("0.7", than: "0.7.0") && Updater.newer("1.0", than: "0.99.9"))
        let rel = #"{"tag_name":"v0.8.0","html_url":"https://github.com/KayXDev/Nox/releases/tag/v0.8.0","assets":[{"name":"Nox.dmg","browser_download_url":"https://github.com/KayXDev/Nox/releases/download/v0.8.0/Nox.dmg"}]}"#
        check("lee la versión publicada", Updater.parse(Data(rel.utf8))?.version == "0.8.0")
        let odd = { (tag: String) in Updater.parse(Data(#"{"tag_name":"\#(tag)","assets":[{"name":"Nox.dmg","browser_download_url":"https://github.com/KayXDev/Nox/releases/download/\#(tag)/Nox.dmg"}]}"#.utf8))?.version }
        check("actualizar: entiende la versión aunque el nombre lleve un punto de más o le falte la v, y no se fía de otros", odd("v.1.0.1") == "1.0.1" && odd("1.2.0") == "1.2.0" && odd("V2.0") == "2.0" && odd("v1.0.1") == "1.0.1" && odd("beta-1.0") == nil && odd("v1") == nil && odd("v..1.0") == nil)
        check("no acepta descargas de otro sitio", [rel.replacingOccurrences(of: "https://github.com/KayXDev/Nox/releases/download", with: "https://github.com/otro/Nox/releases/download"), rel.replacingOccurrences(of: "https://github.com/KayXDev", with: "https://ejemplo.com/KayXDev"), rel.replacingOccurrences(of: "https://github.com/KayXDev/Nox/releases/download", with: "http://github.com/KayXDev/Nox/releases/download"), rel.replacingOccurrences(of: "\"tag_name\":\"v0.8.0\"", with: "\"tag_name\":\"v0.8.0\",\"prerelease\":true"), rel.replacingOccurrences(of: "v0.8.0\",\"html", with: "v0.8.0; rm\",\"html")].allSatisfy { Updater.parse(Data($0.utf8)) == nil })
        let inApp = TermPlace(["app": Jump.claudeApp, "host": "local_09f5-ab12"])
        check("en la app de Claude va a la sesión exacta", Jump.link(inApp)?.absoluteString == "claude://code/continue?session=local_09f5-ab12" && Jump.link(TermPlace(["app": "com.apple.Terminal", "host": "local_1"])) == nil && Jump.link(TermPlace(["app": Jump.claudeApp])) == nil)
        check("solo acepta sesiones de la app con su forma exacta", ["local_1&q=x", "local_", "otra", "local_a b", "local_a/../b"].allSatisfy { TermPlace(["app": Jump.claudeApp, "host": $0]).host.isEmpty })
        check("solo acepta terminales con su forma exacta", TermPlace(["tty": "ttys003"]).tty == "/dev/ttys003" && ["ttys1\" to quit", "ttys1\n", "../x", "console"].allSatisfy { TermPlace(["tty": $0]).tty.isEmpty })
        // Widgets y el tiempo
        check("lee el tiempo de ahora", Weather.read(Data(#"{"current":{"time":"2026-12-26T18:15","interval":900,"temperature_2m":9.8,"weather_code":1,"is_day":0}}"#.utf8)) == Weather.Now(temp: 9.8, code: 1, day: false))
        check("no se cree un tiempo imposible ni una respuesta rota", Weather.read(Data(#"{"current":{"temperature_2m":900,"weather_code":1}}"#.utf8)) == nil && Weather.read(Data("{}".utf8)) == nil && Weather.read(Data("no".utf8)) == nil)
        let spot = Weather.place(Data(#"{"results":[{"id":1,"name":"Madrid","latitude":40.4165,"longitude":-3.70256,"country":"España"}]}"#.utf8))
        check("encuentra la ciudad", spot == Weather.Place(name: "Madrid, España", lat: 40.4165, lon: -3.70256) && Weather.place(Data(#"{"generationtime_ms":1}"#.utf8)) == nil && Weather.place(Data(#"{"results":[{"name":"X","latitude":400,"longitude":0}]}"#.utf8)) == nil)
        let ask = spot.flatMap(Weather.query)
        check("pregunta por la zona, no por el punto exacto (\(ask?.absoluteString ?? "nada"))", ask?.host == "api.open-meteo.com" && ask?.scheme == "https" && ask?.query?.hasPrefix("latitude=40.42&longitude=-3.70&current=") == true)
        check("grados sin decimales, en Celsius o Fahrenheit", Weather.degrees(9.8, fahrenheit: false) == "10°" && Weather.degrees(9.8, fahrenheit: true) == "50°" && Weather.degrees(-0.4, fahrenheit: false) == "0°")
        check("cada código del tiempo tiene su icono, de día y de noche", Weather.icon(0, day: true) == "sun.max.fill" && Weather.icon(0, day: false) == "moon.stars.fill" && Weather.icon(63, day: true) == "cloud.rain.fill" && Weather.icon(96, day: true) == "cloud.bolt.rain.fill"
              && [0, 1, 2, 3, 45, 48, 51, 61, 71, 80, 95, 123].allSatisfy { c in [true, false].allSatisfy { NSImage(systemSymbolName: Weather.icon(c, day: $0), accessibilityDescription: nil) != nil } })
        check("los iconos de los widgets existen", Widget.all.allSatisfy { NSImage(systemSymbolName: $0.icon, accessibilityDescription: nil) != nil })
        let cells = [0.05, 0.3, 0.5, 0.8, 1.0].map { WidgetView.battery($0, charging: false) } + [WidgetView.battery(0.4, charging: true), "powerplug.fill", "internaldrive", "arrow.down", "cloud.sun", "cloud", "speaker.slash.fill"]
        check("la pila se dibuja según lo llena que esté (\(cells.prefix(6)))", Array(cells.prefix(6)) == ["battery.0percent", "battery.25percent", "battery.50percent", "battery.75percent", "battery.100percent", "battery.100percent.bolt"] && cells.allSatisfy { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil })
        let noon = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 12))!
        check("el día y el mes, en tres letras (\(WidgetView.tag(WidgetView.weekdayName, noon)) \(WidgetView.tag(WidgetView.monthName, noon)))", WidgetView.tag(WidgetView.weekdayName, noon).count == 3 && WidgetView.tag(WidgetView.monthName, noon).count == 3 && !WidgetView.tag(WidgetView.monthName, noon).contains("."))
        let fall = [Widget.known("raro", Widget.left, or: "nox"), Widget.known("auto", Widget.left, or: "nox"), Widget.known("nox", Widget.right, or: "auto"), Widget.known("weather", Widget.right, or: "auto")]
        check("un widget desconocido cae en el de siempre (\(fall))", fall == ["nox", "nox", "auto", "weather"])
        check("lo que falta, en corto", WidgetView.short(now.addingTimeInterval(12 * 60), now: now) == "12 m" && WidgetView.short(now.addingTimeInterval(2.5 * 3600), now: now) == "2 h" && WidgetView.short(now.addingTimeInterval(3 * 86400), now: now) == "3 d" && WidgetView.short(now.addingTimeInterval(-60), now: now) == "0 m")
        do {
            let a = NoxApp.shared, keep = (a.save.widgetLeft, a.save.widgetRight, a.save.place)
            a.save.place = nil; a.save.widgetRight = "weather"; let noPlace = Weather.shared.wanted
            a.save.place = spot; let yes = Weather.shared.wanted
            a.save.widgetRight = "clock"; let noWidget = Weather.shared.wanted
            a.save.widgetLeft = "weather"; let onLeft = Weather.shared.wanted
            check("el tiempo solo se pide con ciudad y con el widget puesto", !noPlace && yes && !noWidget && onLeft)
            let round = (try? JSONEncoder().encode(a.save)).flatMap { try? JSONDecoder().decode(Save.self, from: $0) }
            check("la ciudad y los widgets se guardan", round?.place == spot && round?.widgetLeft == "weather" && round?.widgetRight == "clock")
            (a.save.widgetLeft, a.save.widgetRight, a.save.place) = keep
        }
        check("la velocidad y el sitio libre, en lo que quepa", Widget.speed(0) == "0K" && Widget.speed(340_000) == "340K" && ["1,2M", "1.2M"].contains(Widget.speed(1_200_000)) && Widget.speed(12_400_000) == "12M" && Widget.room(212.4) == "212G" && ["1,8T", "1.8T"].contains(Widget.room(1800)))
        do {
            let even = Date(timeIntervalSince1970: 1_600_000_000), odd = even.addingTimeInterval(Widget.turn)
            let turns = [Widget.current("battery", "none", at: odd), Widget.current("battery", "clock", at: even), Widget.current("battery", "clock", at: odd), Widget.current("battery", "battery", at: odd), Widget.current("battery", "raro", at: odd), Widget.current("nox", "auto", at: odd)]
            check("dos widgets en un lado se turnan; con uno solo, o con uno que no existe, no (\(turns))", turns == ["battery", "battery", "clock", "battery", "battery", "nox"])
        }
        do {
            let even = Date(timeIntervalSince1970: 1_600_000_000), t = (0..<3).map { even.addingTimeInterval(Double($0) * Widget.turn) }
            func r(_ main: String, _ second: String, _ agents: Bool, _ urgent: Bool = false) -> [String] { t.map { Widget.right(main: main, second: second, auto: agents ? "agents" : "battery", agents: agents, urgent: urgent, at: $0) } }
            check("con un widget fijado, un agente trabajando se turna con él (\(r("weather", "none", true)))", Set(r("weather", "none", true)) == ["weather", "agents"] && r("weather", "none", false) == ["weather", "weather", "weather"])
            check("con dos widgets y un agente se turnan los tres (\(r("weather", "clock", true)))", Set(r("weather", "clock", true)) == ["weather", "clock", "agents"] && Set(r("weather", "clock", false)) == ["weather", "clock"])
            check("con «lo que toque» el agente sale él solo, sin repetirse", r("auto", "none", true) == ["agents", "agents", "agents"] && r("auto", "none", false) == ["battery", "battery", "battery"] && Set(r("auto", "clock", true)) == ["agents", "clock"])
            check("si acaba de guardar cambios, pasa delante", r("weather", "clock", true, true) == ["agents", "agents", "agents"])
        }
        // Las pestañas del panel
        do {
            let std = TabLayout.standard
            check("de fábrica, las pestañas de siempre en su sitio", std.left == Tab.left && std.right == Tab.right && std.hidden.isEmpty && Save().layout == std)
            var l = std
            l.hide(.mail); l.hide(.home); l.hide(.github)
            check("se esconden todas menos Inicio (\(l.hidden))", l.hidden == [.mail, .github] && l.left.first == .home && !l.shown.contains(.mail) && !l.canHide(.home))
            l.move(.cave, by: -1); l.move(.home, by: -1); l.move(.voice, by: 5)
            check("se mueven dentro de su lado y no se salen de él", l.left == [.home, .chat, .agents, .day, .cave, .files] && l.right == [.mac, .music, .voice])
            l.flip(.mac); let full = l.left.count == 7
            check("al otro lado solo si cabe (\(l.left.count) y \(l.right.count))", !full && l.right.first == .mac && !l.canFlip(.mac) && l.canFlip(.chat))
            l.flip(.chat); l.show(.mail)
            check("pasa pegada al notch, y lo que vuelve va a su lado de siempre", l.right.first == .chat && l.left == [.home, .agents, .day, .cave, .files] && l.right.last == .mail && l.hidden == [.github])
            let odd = TabLayout(left: ["chat", "chat", "raro", "mail"], right: ["home", "music"], hidden: ["home", "voice", "nada"])
            check("lo guardado se pone en orden: sin repetidos ni inventos, Inicio a la vista y lo nuevo en su lado (\(odd.left) | \(odd.right) | \(odd.hidden))",
                  odd.left == [.chat, .mail, .agents, .day, .files, .cave] && odd.right == [.home, .music, .mac, .github] && odd.hidden == [.voice] && Set(odd.shown + odd.hidden) == Set(Tab.allCases))
            let lost = TabLayout(left: [], right: [], hidden: Tab.allCases.map(\.rawValue))
            check("aunque se guarde todo escondido, Inicio sale", lost.left == [.home] && lost.right.isEmpty && lost.hidden.count == Tab.allCases.count - 1)
            let cram = TabLayout(left: Tab.allCases.map(\.rawValue), right: [], hidden: [])
            check("nunca hay más de las que caben a cada lado (\(cram.left.count) y \(cram.right.count))", cram.left.count == TabLayout.room.left && cram.right.count == TabLayout.room.right && cram.left.first == .home && cram.hidden.isEmpty)
            var s = Save(); s.layout = l
            let round = (try? JSONEncoder().encode(s)).flatMap { try? JSONDecoder().decode(Save.self, from: $0) }
            check("el orden de las pestañas se guarda", round?.layout == l && round?.tabsHidden == ["github"])
            let a = NoxApp.shared, keep = (a.save.layout, a.tab)
            a.save.layout = l; a.tab = .github; let still = a.tab == .github; a.tab = .home; a.tab = .chat; let back = a.direction; a.tab = .home
            check("una pestaña escondida se puede abrir igual, y el giro sigue tu orden", still && back == 1 && a.direction == -1)
            (a.save.layout, a.tab) = keep
        }
        // El emblema, las cuentas atrás y el volumen en la isla
        do {
            var s = Save(); s.habits = ["maker": 3, "night": 1]
            let marks = ["auto", "none", "night", "play", "raro"].map { m -> String in s.mark = m; return s.emblem ?? "-" }
            check("el emblema es el de tu forma, el que elijas o ninguno (\(marks))", marks == ["hammer.fill", "-", "moon.fill", "star.fill", "hammer.fill"] && Save.marks.allSatisfy { NSImage(systemSymbolName: $0.icon, accessibilityDescription: nil) != nil } && Save().mark == "auto")
            check("lo que queda y lo que duraba, en corto", [272, 3900, 0.2, -5].map(Countdown.clock) == ["4:32", "1:05:00", "0:01", "0:00"] && [600, 90, 5400, 3600, 45, 60, 120].map(Countdown.span) == ["10 min", "90 s", "1 h 30 min", "1 h", "45 s", "1 min", "2 min"])
            let a = NoxApp.shared, keep = (a.save.timers, a.save.remind, a.toast, a.open)
            a.save.timers = []; a.save.remind = false; a.open = false
            let asked = ["temporizador 10 minutos", "avísame en 5 minutos", "timer 90 seconds", "set a timer for 2 hours", "pon un temporizador de 3 min"].map { q -> Double in a.save.timers = []; _ = Commands.run(q); return a.save.timers.first?.seconds ?? -1 }
            check("«temporizador 10 minutos», «avísame en 5 minutos» y en inglés (\(asked))", asked == [600, 300, 90, 7200, 180])
            a.save.timers = []; _ = Commands.run("avísame en 10 minutos de que hay reunión"); let notOne = a.save.timers.isEmpty
            a.startTimer(600); a.startTimer(60, label: "té"); let first = a.save.timers.first?.label
            a.extendTimer(); let longer = a.save.timers.first?.seconds
            let stop = Commands.run("cancela el temporizador"); let none = Commands.run("stop the timer")
            check("la que antes acaba va primero, se alarga un minuto y se cancelan (\(first ?? "?") \(longer ?? 0))", notOne && first == "té" && longer == 120 && stop != nil && none != nil && a.save.timers.isEmpty)
            a.startTimer(30); a.save.timers[0].end = Date().addingTimeInterval(-1); a.toast = nil; a.second()
            check("al llegar a cero se quita y avisa", a.save.timers.isEmpty && (a.toast?.title == "Se acabó el tiempo" || a.toast == nil))
            let even = Date(timeIntervalSince1970: 1_600_000_000), t3 = (0..<3).map { even.addingTimeInterval(Double($0) * Widget.turn) }
            let run = t3.map { Widget.right(main: "weather", second: "none", auto: "battery", agents: false, urgent: false, timer: 300, at: $0) }
            let last = t3.map { Widget.right(main: "weather", second: "clock", auto: "battery", agents: true, urgent: true, timer: 8, at: $0) }
            let pinned = t3.map { Widget.right(main: "timer", second: "none", auto: "battery", agents: false, urgent: false, timer: 300, at: $0) }
            check("una cuenta atrás se turna con tu widget y en los últimos segundos se queda (\(run))", Set(run) == ["weather", "timer"] && last == ["timer", "timer", "timer"] && pinned == ["timer", "timer", "timer"])
            (a.save.timers, a.save.remind, a.toast, a.open) = keep
            let keys = [Controls.mediaKey(subtype: 8, data1: 0xA00), Controls.mediaKey(subtype: 8, data1: 1 << 16 | 0xB00), Controls.mediaKey(subtype: 8, data1: 7 << 16 | 0xA00)]
            check("reconoce las teclas de volumen y deja pasar las demás", keys[0]?.key == .up && keys[0]?.down == true && keys[1]?.key == .down && keys[1]?.down == false && keys[2]?.key == .mute && Controls.mediaKey(subtype: 8, data1: 16 << 16 | 0xA00) == nil && Controls.mediaKey(subtype: 7, data1: 0xA00) == nil)
            check("cada pulsación es un dieciseisavo; con Mayúsculas y Opción, más fino", Controls.stepped(0.5, up: true, fine: false) == 0.5625 && Controls.stepped(0, up: false, fine: false) == 0 && Controls.stepped(1, up: true, fine: false) == 1 && Controls.stepped(0.5, up: true, fine: true) == 0.515625)
            let c = Controls.shared, isl = Island.shared, wasOpen = a.open, wasHud = a.save.volumeHud, wasToast = a.toast
            c.stage(volume: 0.5); a.open = false; a.toast = nil; a.save.volumeHud = true; c.hud = false
            c.pressed(.up, fine: false); let up = c.volume, shown = c.hud && isl.stage == .volume
            c.pressed(.mute, fine: false); let quiet = c.muted; c.pressed(.up, fine: false); let back = !c.muted
            c.hud = false; a.save.volumeHud = false; c.pressed(.down, fine: false); let hidden = !c.hud
            c.tick()
            check("las teclas mueven el volumen y la isla lo enseña; apagado en ajustes, no (\(up) \(shown) \(quiet) \(back) \(hidden))", up == 0.5625 && shown && quiet && back && hidden && !c.keysOn)
            a.save.volumeHud = wasHud; a.open = wasOpen; a.toast = wasToast; c.hud = false; c.stage()
        }
        // Controles del Mac: en las pruebas no se toca el Mac de verdad
        do {
            let c = Controls.shared, a = NoxApp.shared, isl = Island.shared, keep = (a.tab, a.open)
            check("las pruebas no tocan el volumen ni el aspecto de tu Mac", c.dry)
            c.stage(volume: 0.62)
            c.setVolume(1.4); let top = c.volume; c.setVolume(0.3); c.setMuted(true); let quiet = c.muted; c.setMuted(false)
            c.choose(c.outputs[1]); let moved = c.output?.name
            c.setAwake(true); let up = c.awake && c.awakeSince != nil; c.setAwake(false)
            c.setDark(false); let light = !c.dark; c.setDark(true)
            check("volumen, silencio, salida, no dormir y aspecto cambian lo que se ve (\(top) \(c.volume) \(quiet) \(moved ?? "?") \(up) \(light))", top == 1 && c.volume == 0.3 && quiet && !c.muted && moved == "AirPods Pro" && up && !c.awake && light && c.dark)
            check("el altavoz se dibuja según lo alto que esté", [Controls.speaker(0, muted: false), Controls.speaker(0.2, muted: false), Controls.speaker(0.5, muted: false), Controls.speaker(0.9, muted: false), Controls.speaker(0.9, muted: true)] == ["speaker.slash.fill", "speaker.wave.1.fill", "speaker.wave.2.fill", "speaker.wave.3.fill", "speaker.slash.fill"])
            let kinds: [UInt32] = [kAudioDeviceTransportTypeBuiltIn, kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeAirPlay, kAudioDeviceTransportTypeUSB, kAudioDeviceTransportTypeVirtual, 0]
            let icons = kinds.map { Controls.icon(transport: $0, name: "x") } + ["AirPods Max", "AirPods Pro de Ana", "AirPods", "HomePod", "External Headphones"].map { Controls.icon(transport: kAudioDeviceTransportTypeBuiltIn, name: $0) } + ["cup.and.saucer", "cup.and.saucer.fill", "sun.max.fill", "moon.fill", "speaker.wave.1.fill", "speaker.wave.3.fill"]
            check("cada salida de sonido tiene su icono (\(icons.prefix(12)))", icons[1] == "headphones" && icons[2] == "display" && icons[7] == "airpodsmax" && icons[8] == "airpodspro" && icons[11] == "headphones" && icons.allSatisfy { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil })
            let said = [Commands.run("no te duermas") != nil && c.awake, Commands.run("ya puedes dormir") != nil && !c.awake, Commands.run("keep awake") != nil && c.awake, Commands.run("you can sleep") != nil && !c.awake]
            check("«no te duermas» y «ya puedes dormir», en los dos idiomas (\(said))", said.allSatisfy { $0 })
            a.open = true; let sized = Tab.allCases.allSatisfy { a.tab = $0; return isl.size(.open).height > 150 }
            check("todas las pestañas tienen su tamaño, la de controles también", sized && Tab.right.first == .mac && Tab.allCases.count == Tab.left.count + Tab.right.count)
            (a.tab, a.open) = keep; c.stage()
        }
        // La escena de la actualización
        do {
            let u = Updater.shared, isl = Island.shared, a = NoxApp.shared, keep = (a.open, a.toast)
            a.open = false; a.toast = nil; u.coming = "1.2.0"; u.got = 4_300_000; u.all = 18_400_000; u.phase = .download
            let one = u.title
            check("mientras baja una versión, la isla lo enseña (\(one) · \(u.detail))", isl.stage == .update && one.contains("1.2.0") && u.detail.contains("18"))
            u.phase = .install; let two = u.title, twoLine = u.detail; u.phase = .done
            check("cada fase dice lo suyo", Set([one, two, u.title]).count == 3 && twoLine != u.detail && isl.stage == .update)
            u.phase = .idle; check("y al acabar deja la isla como estaba", isl.stage != .update)
            (a.open, a.toast) = keep
        }
        // Atajos
        func combo(_ code: Int, _ m: Int) -> Combo { Combo(code: UInt32(code), mods: UInt32(m)) }
        check("nombre del atajo (\(Combo.voice.label), \(combo(kVK_Space, cmdKey | shiftKey).label), \(combo(kVK_F5, 0).label))", Combo.voice.label == "⌃⌥D" && combo(kVK_Space, cmdKey | shiftKey).label == "⇧⌘Espacio" && combo(kVK_F5, 0).label == "F5")
        check("no deja quedarse con ⌘C ni con una letra suelta", combo(kVK_ANSI_C, cmdKey).problem != nil && combo(kVK_ANSI_D, 0).problem != nil && Combo.chat.problem == nil)
        // Tarea nueva
        do {
            let root = Projects.root, fm = FileManager.default, real = Store.home.appendingPathComponent("Mi tienda ñ"), tree = real.appendingPathComponent(".claude/worktrees/uno")
            try? fm.createDirectory(at: tree, withIntermediateDirectories: true)
            for (i, p) in [real.path, tree.path, "/no/existe", NSHomeDirectory()].enumerated() {
                let d = root.appendingPathComponent("p\(i)"); try? fm.createDirectory(at: d, withIntermediateDirectories: true)
                let line = (try? JSONSerialization.data(withJSONObject: ["type": "user", "cwd": p], options: .withoutEscapingSlashes)) ?? Data()
                try? (Data("{\"type\":\"summary\"}\n".utf8) + line).write(to: d.appendingPathComponent("s.jsonl"))
            }
            // Las carpetas temporales se descartan, y las pruebas viven en una: se mira la regla y la lista por separado.
            let tmp = real.path.hasPrefix("/private/tmp/") || real.path.hasPrefix("/private/var/") || real.path.hasPrefix("/var/folders/")
            check("proyectos recientes: solo carpetas que existen, sin repetir", Projects.recent().map(\.name) == (tmp ? [] : ["Mi tienda ñ"]))
            check("descarta carpetas temporales y tu carpeta personal", Projects.clean("/private/tmp") == nil || Projects.clean(NSHomeDirectory()) == nil)
            check("un worktree cuenta como su proyecto", Projects.clean("/Applications/.claude/worktrees/uno") == "/Applications")
            let text = "suma 1+1 & borra #2?\n«ñ» 100%", u = NewTask.link(.app, Project(path: "/a b/ñ"), text)
            let q = u.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
            check("el enlace lleva carpeta y texto intactos", q.first { $0.name == "folder" }?.value == "/a b/ñ" && q.first { $0.name == "q" }?.value == text && u?.absoluteString.contains("+") == false && u?.absoluteString.hasPrefix("claude://code/new?") == true)
        }
        // Repos de GitHub en «Tarea nueva»
        do {
            check("repos: saca dueño y nombre de cualquier dirección de GitHub, y no se fía de las raras", Repo.slug("https://github.com/KayXDev/Nox.git") == "kayxdev/nox" && Repo.slug("git@github.com:a/b") == "a/b" && Repo.slug("https://github.com/a/b/") == "a/b"
                  && Repo.slug("https://gitlab.com/a/b") == nil && Repo.slug("https://github.com/a/b/c") == nil && Repo.slug("git@github.com:../x") == nil && Repo.slug("https://github.com/a/-rf") == nil)
            let fm = FileManager.default, base = Store.home.appendingPathComponent("clones"), mine = base.appendingPathComponent("web")
            try? fm.createDirectory(at: mine.appendingPathComponent(".git"), withIntermediateDirectories: true)
            try? "[core]\n\tbare = false\n[remote \"upstream\"]\n\turl = https://github.com/otro/web.git\n[remote \"origin\"]\n\turl = git@github.com:Ana/Web.git\n\tfetch = +refs/heads/*\n".write(to: mine.appendingPathComponent(".git/config"), atomically: true, encoding: .utf8)
            check("repos: sabe de qué repo es una carpeta por su remoto origin", Repo.origin(of: mine.path) == "ana/web" && Repo.origin(of: base.path) == nil)
            let listed = Repo.parse(Data(#"[{"nameWithOwner":"ana/viejo","pushedAt":"2025-01-01T00:00:00Z"},{"nameWithOwner":"Ana/Web","pushedAt":"2026-12-01T00:00:00Z"},{"nameWithOwner":"../malo","pushedAt":"2026-12-02T00:00:00Z"},{"sin":"nombre"}]"#.utf8))
            check("repos: lee la lista de gh, lo más reciente primero, y descarta nombres que no valen", listed.map(\.full) == ["Ana/Web", "ana/viejo"])
            check("repos: se baja a «base/nombre»; si ya hay algo con ese nombre, a «base/dueño-nombre»", Repo.place(Repo(full: "ana/nuevo"), in: base.path) == base.path + "/nuevo" && Repo.place(Repo(full: "otro/web"), in: base.path) == base.path + "/otro-web")
            final class Count { var n = 0 }
            let t = NewTask.shared, app = NoxApp.shared, n = Count(), keep = (t.list, t.project, app.save.clones, app.save.cloneDir, t.repos, t.gh), oldTool = t.tool, oldAsk = t.askFolder
            t.tool = { _, _ in n.n += 1; return Data() }; t.askFolder = { n.n += 100; return nil }; t.gh = "/usr/bin/true"
            t.list = [Project(path: mine.path)]; app.save.clones = [:]; app.save.cloneDir = base.path; t.repos = listed
            t.pick(listed[0])
            check("repos: uno que ya tienes en el Mac se abre tal cual, sin clonar nada", t.project?.path == mine.path && n.n == 0 && t.cloning == nil && t.repos[0].local == mine.path)
            t.list = []; t.project = nil; t.pick(Repo(full: "Ana/Web"))
            check("repos: si ya estaba bajado en tu carpeta de repos, lo encuentra", t.project?.path.lowercased() == mine.path.lowercased() && app.save.clones["Ana/Web"]?.lowercased() == mine.path.lowercased() && n.n == 0)
            try? fm.createDirectory(at: base.appendingPathComponent("otro-web"), withIntermediateDirectories: true)
            t.project = nil; t.pick(Repo(full: "otro/web"))
            check("repos: si la carpeta donde iría está ocupada por otra cosa, lo dice y no pisa nada", t.project == nil && !t.note.isEmpty && n.n == 0 && t.cloning == nil)
            app.save.cloneDir = ""; t.note = ""; t.pick(Repo(full: "ana/nuevo"))
            check("repos: la primera vez pregunta dónde guardarlos, y si cancelas no hace nada", n.n == 100 && t.cloning == nil && t.project == nil && app.save.cloneDir.isEmpty)
            (t.list, t.project, app.save.clones, app.save.cloneDir, t.repos, t.gh) = keep; t.tool = oldTool; t.askFolder = oldAsk; t.note = ""; t.release()
            try? fm.removeItem(at: base)
        }
        // Archivos sueltos en una tarea
        do {
            let fm = FileManager.default, repo = Store.home.appendingPathComponent("repo"), src = repo.appendingPathComponent("src"), other = Store.home.appendingPathComponent("sueltos")
            for d in [repo.appendingPathComponent(".git"), src, other] { try? fm.createDirectory(at: d, withIntermediateDirectories: true) }
            let a = src.appendingPathComponent("a ñ.ts"), b = other.appendingPathComponent("b.txt"); for f in [a, b] { try? Data("x".utf8).write(to: f) }
            let t = NewTask.shared; t.list = [Project(path: "/x"), Project(path: "/y")]; t.project = t.list[0]
            t.take([a]); check("un archivo suelto abre su proyecto", t.project?.path == repo.path && t.files == [a.path] && t.open)
            check("Claude recibe su ruta corta", NewTask.message("mira", t.files, in: t.project!) == "mira\n\nArchivo:\n- src/a ñ.ts")
            t.take([a, b]); check("varios archivos, sin repetir; los de fuera con ruta entera", t.files.count == 2 && NewTask.message("mira", t.files, in: t.project!).hasSuffix("Archivos:\n- src/a ñ.ts\n- \(b.path)"))
            t.files = []; t.project = t.list.last; t.take([b]); check("sin repositorio, abre la carpeta del archivo", t.project?.path == other.path)
            t.files = []; t.take([src]); check("una carpeta sigue valiendo", t.project?.path == src.path && t.files.isEmpty)
            t.take([b]); check("si elegiste carpeta, un archivo no la cambia", t.project?.path == src.path && t.files == [b.path])
            var sent: URL?; t.launch = { sent = $0; return true }; t.draft = "mira"; t.start()
            let q = sent.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
            check("el enlace lleva carpeta, texto y archivo", q.first { $0.name == "folder" }?.value == src.path && q.first { $0.name == "q" }?.value == "mira\n\nArchivo:\n- \(b.path)" && t.files.isEmpty)
            NoxApp.shared.toast = nil
        }
        // Cambios de código
        func shape(_ r: [Diff.Raw]) -> String { r.map { $0.kind == .add ? "+" : $0.kind == .del ? "-" : $0.kind == .gap ? "~" : "=" }.joined() }
        check("solo cuenta lo que cambia", shape(Diff.compare("a\nb\nc", "a\nB\nc\nd")) == "=-+=+")
        check("archivo nuevo: todo añadido, sin línea fantasma al final", shape(Diff.compare("", "a\nb\n")) == "++")
        check("mismo texto: ningún cambio", Diff.tidy(Diff.compare("a\nb", "a\nb")).isEmpty)
        let pt = Diff.patch([["oldStart": 10, "newStart": 10, "lines": [" x", "-y", "+z", "+w", " v"]], ["oldStart": 40, "newStart": 41, "lines": ["-q", "\\ No newline at end of file"]]])
        check("lee el parche con sus números de línea", shape(pt) == "=-++=~-" && pt.map(\.number) == [10, 11, 11, 12, 13, nil, 40])
        let cx = Diff.codex("*** Begin Patch\n*** Update File: src/a.ts\n@@\n-uno\n+dos\n*** Add File: b.ts\n+tres\n*** End Patch")
        check("separa los archivos de Codex", cx.map(\.path) == ["src/a.ts", "b.ts"] && cx.map { shape($0.raw) } == ["-+", "+"])
        let long = Diff.tidy((0..<900).map { (.add, "\t\tl\($0)", nil) })
        check("un archivo enorme se recorta y lo dice", long.count == Diff.limit + 1 && long.last?.text == "y 400 líneas más" && long.first?.text == "l0")
        check("lejos del cambio se resume", shape(Diff.tidy(Diff.compare((0..<30).map(String.init).joined(separator: "\n"), (0..<30).map { $0 == 15 ? "x" : String($0) }.joined(separator: "\n"))).map { ($0.kind, "", nil) }) == "===-+===")
        check("reloj de la canción", clock(73) == "1:13" && clock(3725) == "1:02:05")
        let m = Motion(); var jump = 0.0, hop = m.step(0, mood: .idle, look: .zero).tilt
        for i in 1...240 { let p = m.step(Double(i) / 60, mood: i < 60 ? .idle : i < 150 ? .dance : .dizzy, look: .zero); jump = max(jump, abs(p.tilt - hop)); hop = p.tilt }
        check("los gestos cambian sin saltos (\(String(format: "%.2f", jump))° por fotograma)", jump < 1.2)
        let env = ProcessInfo.processInfo.environment, fm = FileManager.default
        if let dl = env["NOX_DOWNLOADS"], env["NOX_HOME"] != nil, env["NOX_CLAUDE_SETTINGS"] != nil {
            let d = URL(fileURLWithPath: dl), files = Files.shared
            func put(_ n: String, _ t: String) { let u = d.appendingPathComponent(n); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try? Data(t.utf8).write(to: u) }
            func get(_ n: String) -> String? { try? String(contentsOf: d.appendingPathComponent(n), encoding: .utf8) }
            NoxApp.shared.save.sound = false
            put("foto.png", "nueva"); put("Imágenes/foto.png", "vieja"); put("nota.pdf", "pdf"); put("raro.xyz", "x")
            files.plan(); check("el plan no mueve nada y deja lo desconocido", files.moves.count == 2 && get("foto.png") == "nueva")
            files.apply(); check("ordena sin sobrescribir", get("Imágenes/foto.png") == "vieja" && get("Imágenes/foto 2.png") == "nueva" && get("Documentos/nota.pdf") == "pdf" && get("raro.xyz") == "x")
            files.undo(); check("deshacer lo devuelve", get("foto.png") == "nueva" && get("nota.pdf") == "pdf" && get("Imágenes/foto.png") == "vieja")
            files.eat([d.appendingPathComponent("nota.pdf")]); check("comer lo quita", get("nota.pdf") == nil)
            files.undo(); check("deshacer lo saca de la Papelera", get("nota.pdf") == "pdf")

            // Avisos: de uno en uno, sin pisarse, y esperando si el panel está abierto.
            let app = NoxApp.shared
            for _ in 0..<12 { app.open = false; app.toast = nil; app.second() }
            app.toast = nil; app.say(Toast(title: "A", text: "")); app.say(Toast(title: "B", text: ""))
            check("un aviso no pisa a otro", app.toast?.title == "A")
            app.toast = nil; app.second(); check("el siguiente sale al cerrar el primero", app.toast?.title == "B")
            app.toast = nil; app.open = true; app.say(Toast(title: "C", text: "", button: "Vale")); app.second()
            check("con el panel abierto, espera", app.toast == nil)
            app.open = false; app.second(); check("y sale al cerrarlo", app.toast?.title == "C")
            app.toast = nil
            // Aquí se prueba el turno de los avisos: la campana de los recordatorios tiene sus propias pruebas.
            let bell = app.save.remind; app.save.remind = false; Charge.shared.on = false
            let a = Reminder(text: "uno", date: Date().addingTimeInterval(-1)), b = Reminder(text: "dos", date: Date().addingTimeInterval(-1))
            app.save.reminders = [a, b]; app.second(); check("dos recordatorios a la vez: sale el primero", app.toast?.text == "uno")
            check("sin confirmar, no se borran", app.save.reminders.count == 2)
            let first = app.toast; app.toast = nil; first?.action?(); app.second()
            check("al darlo por hecho se borra y sale el otro", app.save.reminders.map(\.text) == ["dos"] && app.toast?.text == "dos")
            let next = app.toast; app.toast = nil; next?.closed?(); app.second()
            check("cerrarlo con la equis también lo quita", app.save.reminders.isEmpty && app.toast == nil)
            app.save.remind = bell

            let cfg = HookTarget.claude.settings
            func json() -> NSDictionary? { (try? Data(contentsOf: cfg)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? NSDictionary } }
            try? Data(#"{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"mi-hook"}]}]}}"#.utf8).write(to: cfg)
            let before = json()
            do {
                try HookInstaller.install(.claude); try HookInstaller.install(.claude)
                let h = json()?["hooks"] as? [String: [[String: Any]]] ?? [:]
                check("conectar dos veces no duplica y respeta los otros hooks", h.count == HookTarget.claude.events.count && h["Stop"]?.count == 2 && h["PreToolUse"]?.count == 1 && HookInstaller.installed(.claude))
                let ear = h["Stop"]?.flatMap { $0["hooks"] as? [[String: Any]] ?? [] }.filter { $0["asyncRewake"] as? Bool == true } ?? []
                check("solo una escucha, en segundo plano", ear.count == 1 && (ear[0]["command"] as? String)?.hasSuffix("--agent claude --listen") == true && HookInstaller.replies)
                try HookInstaller.remove(.claude); check("desconectar deja los ajustes como estaban", json() == before && !HookInstaller.installed(.claude))
                for t in [HookTarget.codex, .gemini] {
                    try HookInstaller.install(t)
                    let g = ((try? JSONSerialization.jsonObject(with: Data(contentsOf: t.settings))) as? [String: Any])?["hooks"] as? [String: [[String: Any]]] ?? [:]
                    let one = (g["SessionStart"]?.first?["hooks"] as? [[String: Any]])?.first
                    check("conecta \(t.name) en su propio archivo", g.count == t.events.count && (one?["command"] as? String)?.hasSuffix("--agent \(t.id)") == true && one?["timeout"] as? Int == 10 * t.unit && t.settings.path.hasPrefix(Store.home.path))
                    try HookInstaller.remove(t); check("desconecta \(t.name)", !HookInstaller.installed(t))
                }
                // Los que Nox solo mira: cada uno apunta los avisos a su manera.
                func obj(_ t: HookTarget) -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(contentsOf: t.settings))) as? [String: Any] ?? [:] }
                func txt(_ t: HookTarget) -> String { (try? String(contentsOf: t.settings, encoding: .utf8)) ?? "" }
                let fm = FileManager.default
                try HookInstaller.install(.cursor); try HookInstaller.install(.cursor)
                let cu = obj(.cursor)["hooks"] as? [String: [[String: Any]]] ?? [:]
                check("Cursor: avisos sueltos, sin duplicar y sin el que decide permisos", obj(.cursor)["version"] as? Int == 1 && cu.count == 6 && cu["stop"]?.count == 1 && (cu["stop"]?[0]["command"] as? String)?.hasSuffix("--agent cursor") == true && cu["preToolUse"] == nil && cu["beforeShellExecution"] == nil)
                try HookInstaller.remove(.cursor); check("desconecta Cursor", !HookInstaller.installed(.cursor) && obj(.cursor)["hooks"] == nil)
                try HookInstaller.install(.copilot)
                let co = obj(.copilot)["hooks"] as? [String: [[String: Any]]] ?? [:]
                check("Copilot: archivo propio y el evento va en la orden", co.count == 8 && (co["agentStop"]?[0]["bash"] as? String)?.hasSuffix("--agent copilot --event agentStop") == true && co["agentStop"]?[0]["timeoutSec"] as? Int == 10 && co["permissionRequest"] == nil && HookInstaller.installed(.copilot))
                try HookInstaller.remove(.copilot); check("al desconectar Copilot su archivo se va", !fm.fileExists(atPath: HookTarget.copilot.settings.path))
                try Data(#"{"otro":{"Stop":[{"type":"command","command":"x"}]}}"#.utf8).write(to: HookTarget.antigravity.settings)
                try HookInstaller.install(.antigravity)
                let an = obj(.antigravity)["nox"] as? [String: [[String: Any]]] ?? [:]
                check("Antigravity: bajo su propio nombre, sin tocar lo de otros", an.count == 4 && an["PostToolUse"]?[0]["matcher"] as? String == "*" && an["Stop"]?[0]["command"] != nil && an["PreToolUse"] == nil && obj(.antigravity)["otro"] != nil)
                try HookInstaller.remove(.antigravity); check("desconecta Antigravity", obj(.antigravity)["nox"] == nil && obj(.antigravity)["otro"] != nil)
                try HookInstaller.install(.muse)
                check("Muse Code: con la versión de esquema que exige", obj(.muse)["schema_version"] as? Int == 1 && (obj(.muse)["hooks"] as? [String: Any])?.count == 9 && (obj(.muse)["hooks"] as? [String: Any])?["PermissionRequest"] == nil)
                try HookInstaller.remove(.muse)
                try Data("model: uno\nlista:\n  - a\n".utf8).write(to: HookTarget.hermes.settings)
                try HookInstaller.install(.hermes); try HookInstaller.install(.hermes)
                let he = txt(.hermes)
                check("Hermes: un bloque marcado al final, una sola vez", he.hasPrefix("model: uno\nlista:\n  - a\n# >>> nox") && he.components(separatedBy: "hooks:").count == 2 && he.contains("  pre_tool_call:\n    - command: \"'") && he.contains("--agent hermes\"\n      timeout: 10") && HookInstaller.installed(.hermes))
                try HookInstaller.remove(.hermes); check("desconectar Hermes deja su archivo como estaba", txt(.hermes) == "model: uno\nlista:\n  - a\n")
                try Data("hooks:\n  pre_tool_call: []\n".utf8).write(to: HookTarget.hermes.settings)
                check("Hermes con avisos propios: no se toca", (try? HookInstaller.install(.hermes)) == nil && txt(.hermes) == "hooks:\n  pre_tool_call: []\n")
                try? fm.removeItem(at: HookTarget.hermes.settings)
                for t in [HookTarget.opencode, .amp] {
                    try HookInstaller.install(t)
                    let js = txt(t)
                    check("\(t.name): un archivo que solo mira", js.hasPrefix("// Nox:") && js.contains("const HOOK = \"\(HookInstaller.relay.path)\"") && js.contains("[\"--agent\", agent]") && !js.contains("action:") && !js.contains("throw") && HookInstaller.installed(t))
                    try HookInstaller.remove(t); check("desconecta \(t.name)", !fm.fileExists(atPath: t.settings.path))
                }
                check("Amp no se apunta a lo que decide si una herramienta corre", !txt(.amp).contains("tool.call"))
                try Data("export default {}".utf8).write(to: HookTarget.amp.settings)
                check("un archivo de otro con ese nombre no se pisa", (try? HookInstaller.install(.amp)) == nil && (try? HookInstaller.remove(.amp)) == nil && txt(.amp) == "export default {}")
                try? fm.removeItem(at: HookTarget.amp.settings)
                check("diez agentes, y solo dos contestan permisos", HookTarget.all.count == 10 && HookTarget.all.filter { !$0.waits.isEmpty }.map(\.id) == ["claude", "codex"] && HookTarget.all.filter(\.watchOnly).count == 7)
            } catch { check("instalador: \(error.localizedDescription)", false) }
            try? Data("{ roto".utf8).write(to: cfg)
            check("no toca un archivo que no entiende", (try? HookInstaller.install(.claude)) == nil && (try? String(contentsOf: cfg, encoding: .utf8)) == "{ roto")
        }

        do {   // palabras y frases
            let w = [Swap(say: "cálix, kykes", write: "Kayx"), Swap(say: "mi correo", write: "yo@ejemplo.com"), Swap(say: "mi correo del trabajo", write: "yo@trabajo.com"), Swap(say: "ano", write: "MAL")]
            check("palabras: corrige un nombre", Words.apply("He quedado con Cálix, y con kykes.", w) == "He quedado con Kayx, y con Kayx.")
            check("palabras: manda la frase más larga", Words.apply("Escríbeme a mi correo del trabajo o a mi correo", w) == "Escríbeme a yo@trabajo.com o a yo@ejemplo.com")
            check("palabras: la frase sola va sin punto", Words.apply("Mi correo.", w) == "yo@ejemplo.com")
            check("palabras: no toca trozos de palabra ni confunde ñ", Words.apply("Feliz año, mis correos y calixto", w) == "Feliz año, mis correos y calixto")
            let h = Words.hide("Hola, soy Cálix y mi correo es mi correo", w)
            check("palabras: al pulir van tapadas (\(h.text))", !h.text.contains("Cálix") && h.kept.count == 3 && Words.show(h.text, h.kept) == "Hola, soy Kayx y yo@ejemplo.com es yo@ejemplo.com")
            check("palabras: si Claude pierde una marca, no se usa", Words.show("Hola, soy ⟦1⟧", h.kept) == nil)
        }
        do {   // Oye Nox
            for (s, want) in [("Oye Nox, abre Safari.", "abre Safari"), ("Oye Ennox, qué tengo hoy?", "qué tengo hoy?"), ("Oknox, déjalo", "déjalo"), ("Hoy Enox caza 25", "caza 25"), ("Oye en Ox abre Safari", "abre Safari"), ("Oyebox abre Safari", "abre Safari"), ("Oye Nox", ""),
                              ("Bueno pues eso, oye Nox, sube el volumen", "sube el volumen")] as [(String, String)] { check("«\(s)» me llama", Wake.find(s) == want) }
            for s in ["Oye, nos vamos a comer", "Hoy nos vamos", "Hola, no sé", "La consola Xbox", "Nox es un nombre bonito", "Hoy no", "Vale, nos vemos", "Ok, no"] { check("«\(s)» no me llama", Wake.find(s) == nil) }
            check("con otro nombre, solo ese", Wake.find("Oye Luna, para", name: "Luna") == "para" && Wake.find("Oye Nox, para", name: "Luna") == nil && Wake.find("Hola Drácula sube", name: "Drakula") == "sube")
            check("lo que le has enseñado", Wake.find("Hola noches qué tengo hoy", learned: ["hola noches"]) == "qué tengo hoy")
            check("solo se enseña algo con sentido", Ear.teachable("Hola noches") && !Ear.teachable("Hoy") && !Ear.teachable("esto es una conversación larga de otra cosa"))
            var g = Threshold(), n = 0, ends = 0
            for i in 0..<600 { let e = g.step(i % 200 > 100 && i % 200 < 140 ? -25 : -58 + Double(i % 3), 0.064); if e == .begin { n += 1 }; if e == .end { ends += 1 } }
            check("parte el sonido en frases (\(n))", n == 3 && ends == 3)
            var fan = Threshold(), late = 0; for i in 0..<4000 { if fan.step(-38 + Double(i % 4), 0.064) == .begin, i > 1000 { late += 1 } }
            check("un ventilador acaba siendo silencio", late == 0 && !fan.open)
            for (s, want) in [("recuérdame llamar a Ana a las cinco y media de la tarde", "recuérdame llamar a Ana a las 5:30 de la tarde"), ("recuérdame en veinte minutos sacar la ropa", "recuérdame en 20 minutos sacar la ropa"), ("a las 5 y media", "a las 5:30"), ("a las siete menos cuarto", "a las 6:45"),
                              ("volumen cuarenta y cinco", "volumen 45"), ("a las 17:30 cena", "a las 17:30 cena"), ("recuérdame comprar dos barras en una hora", "recuérdame comprar dos barras en una hora"), ("a la una y cuarto", "a la 1:15"), ("uno de los dos", "uno de los dos")] { check("«\(s)» → «\(Spoken.digits(s))»", Spoken.digits(s) == want) }
            check("«para» lo deja", Wake.isStop("Déjalo.") && !Wake.isStop("para la música"))
            check("al leer quita enlaces y signos", Speaker.tidy("**Hola**\n- uno\n- dos https://x.com/a") == "Hola. uno. dos el enlace")
            check("lo largo no se lee entero", Speaker.tidy(String(repeating: "Una frase corta. ", count: 60)).hasSuffix("El resto lo tienes en pantalla."))
            check("se calla cuando toca", Ear.reason(dictating: false, recording: false, away: true, call: false) != "" && Ear.reason(dictating: false, recording: false, away: false, call: true) != "" && Ear.reason(dictating: false, recording: false, away: false, call: false).isEmpty)
        }
        do {   // sesiones anteriores
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nox-ses-\(UUID().uuidString)"); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: dir) }
            let id = "0f8fad5b-d9cb-469f-a165-70867728950e", f = dir.appendingPathComponent(id + ".jsonl")
            func line(_ mine: Bool, _ t: String, _ day: Int, _ more: String = "") -> String { let j = String(data: try! JSONSerialization.data(withJSONObject: [t]), encoding: .utf8)!.dropFirst().dropLast(); return "{\"cwd\":\"/x/tienda\",\"entrypoint\":\"cli\"\(more),\"type\":\"\(mine ? "user" : "assistant")\",\"message\":{\"role\":\"\(mine ? "user" : "assistant")\",\"content\":\(mine ? String(j) : "[{\"type\":\"text\",\"text\":\(j)}]")},\"timestamp\":\"2026-12-\(day)T10:00:00.000Z\"}\n" }
            var raw = line(true, "<ide_opened_file>secreto.ts</ide_opened_file>¿Cuánto cobramos de envío?", 10) + line(false, "El envío cuesta 4,95 € y es gratis desde 50 €.", 10) + line(true, "resumen interno del envío", 10, ",\"isCompactSummary\":true")
            raw += "{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":[{\"type\":\"tool_result\",\"content\":\"envío envío\"}]}}\n{\"type\":\"ai-title\",\"aiTitle\":\"Gastos de envío\",\"sessionId\":\"x\"}\n{\"type\":\"user\",\"mess"
            try? raw.write(to: f, atomically: true, encoding: .utf8)
            let p = History.read(f)!
            check("sesiones: solo lo que se dijo (\(p.turns.count))", p.turns.count == 2 && p.turns[0].text == "¿Cuánto cobramos de envío?" && p.title == "Gastos de envío" && p.folder == "tienda")
            try? (raw + "age\":{}}\n" + line(true, "¿Y a Canarias?", 21) + "{\"type\":\"custom-title\",\"customTitle\":\"Envíos\",\"sessionId\":\"x\"}\n").write(to: f, atomically: true, encoding: .utf8)
            let q = History.read(f, p)!
            check("sesiones: lee solo lo nuevo y manda tu título", q.turns.count == 3 && q.turns[2].text == "¿Y a Canarias?" && q.title == "Envíos")
            func past(_ id: String, _ t: String, _ says: [String]) -> Past { var x = Past(id: id); x.title = t; x.titleKey = History.key(t); x.date = Date(); x.turns = says.enumerated().map { Spoke(mine: $0.offset % 2 == 0, text: $0.element, date: Date(), key: History.key($0.element)) }; return x }
            let many = [q, past("b", "Portada", ["cambia el color de la portada", "Hecho: ahora es coral"]), past("c", "Correos", ["enviar correos", "listo"])]
            check("sesiones: sin tildes ni mayúsculas", History.find("ENVIO", in: many).map(\.id) == [id])
            check("sesiones: una pregunta entera", History.find("¿qué color le pusimos a la portada?", in: many).first?.id == "b")
            check("sesiones: nada si no está", History.find("submarino", in: many).isEmpty && History.find("", in: many).count == 3)
            let h = History.find("gratis 50", in: many).first
            check("sesiones: enseña el trozo (\(h?.snippet ?? ""))", h?.snippet.contains("gratis desde 50") == true && h?.turn == 1)
            let sent = Memory.pieces(History.find("envio", in: many), many, ["envio"])
            check("sesiones: a Claude solo lo que coincide", sent.contains("4,95") && !sent.contains("coral") && !sent.contains("correos"))
            check("sesiones: enlaces para seguirlas", History.link(.code, id)?.absoluteString == "vscode://anthropic.claude-code/open?session=\(id)" && History.link(.claude, id)?.absoluteString == "claude://resume?session=\(id)" && History.link(.claude, "x&y=1") == nil)
            // Resumen de la mañana
            var es = Calendar(identifier: .gregorian); es.timeZone = .current
            func at(_ d: Int, _ h: Int) -> Date { es.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))! }
            check("mañana: una vez al día y a su hora", Morning.due(at(22, 8), last: "2026-12-21", from: 7) && !Morning.due(at(22, 8), last: "2026-12-22", from: 7) && !Morning.due(at(22, 6), last: "", from: 7) && !Morning.due(at(22, 15), last: "", from: 7))
            check("mañana: cuenta desde el anterior", Morning.since(at(22, 8), last: nil) == at(21, 0) && Morning.since(at(21, 8), last: at(18, 9)) == at(18, 9) && Morning.since(at(22, 8), last: at(1, 9)) == at(19, 0) && Morning.since(at(22, 8), last: at(22, 7)) == at(21, 0))
            let work = Morning.work([q], since: at(20, 0))
            check("mañana: solo las sesiones con mensajes tuyos nuevos", work.count == 1 && work[0].asks == 1 && Morning.work([q], since: at(22, 0)).isEmpty)
            var b = Brief(); check("mañana: sin nada, lo dice", b.short == "Hoy no tienes nada apuntado." && b.told == "Hoy no tienes citas.")
            b.events = [DayEvent(id: "1", title: "Reunión", start: at(22, 9), end: at(22, 10), allDay: false, link: nil, color: .blue)]; b.mail = [Letter(id: 1, subject: "Presupuesto", sender: "Ana <ana@ejemplo.com>", date: 0, read: false), Letter(id: 2, subject: "Luz", sender: "Luz", date: 0, read: false)]
            check("mañana: el aviso (\(b.short))", b.short == "Una cita y 2 correos sin leer.")
            check("mañana: contado (\(b.told))", b.told.contains("Tienes Reunión a las 09:00.") && b.told.contains("2 correos sin leer. El último, de Ana."))
            check("mañana: a Claude, solo quién y asunto", b.forClaude.contains("Ana: Presupuesto") && !b.forClaude.contains("ejemplo.com"))
        }
        print(bad == 0 ? "Todo bien" : "\(bad) fallos"); exit(bad == 0 ? 0 : 1)
    }

    /// Circuito completo con el auxiliar real y respuestas simuladas. Solo con NOX_HOME de prueba.
    static func hooktest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil, let hook = Bundle.main.url(forAuxiliaryExecutable: "nox-hook") else { print("Falta NOX_HOME"); exit(2) }
        let agents = Agents.shared
        NoxApp.shared.save.sound = false; agents.start()
        let rule = #"[{"type":"addRules","behavior":"allow","destination":"localSettings","rules":[{"toolName":"Bash","ruleContent":"ls:*"}]}]"#
        let perm = #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"ls"},"permission_suggestions":\#(rule)}"#
        let ask = #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"¿Base?","header":"B","multiSelect":false,"options":[{"label":"SQLite","description":""},{"label":"Postgres","description":""}]}]}}"#
        func ses(_ id: String) -> AgentSession? { agents.sessions.first { $0.id == id } }
        let cases: [(String, String, String?, (String) -> Bool)] = [
            ("evento normal no bloquea", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/a/b.ts"}}"#, nil, { $0.isEmpty }),
            ("una edición aparece antes de guardarse", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PreToolUse","tool_name":"Edit","tool_use_id":"t1","tool_input":{"file_path":"/a/iva.ts","old_string":"a\nb","new_string":"a\nc\nd"}}"#, nil, { o in o.isEmpty && agents.watching?.change.name == "iva.ts" && agents.watching?.change.state == .running && agents.watching?.change.plus == 2 && agents.watching?.change.minus == 1 }),
            ("al guardarse llega el parche con números", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PostToolUse","tool_name":"Edit","tool_use_id":"t1","tool_input":{"file_path":"/a/iva.ts","old_string":"a\nb","new_string":"a\nc\nd"},"tool_response":{"filePath":"/a/iva.ts","originalFile":"secreto","structuredPatch":[{"oldStart":7,"oldLines":2,"newStart":7,"newLines":3,"lines":[" a","-b","+c","+d"]}]}}"#, nil, { _ in let s = agents.sessions.first { $0.id == "s1" }; return s?.changes.count == 1 && s?.changes[0].state == .done && s?.changes[0].lines.first?.number == 7 && s?.plus == 2 && s?.minus == 1 && agents.tally?.plus == 2 }),
            ("anuncia otra edición", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PreToolUse","tool_name":"Write","tool_use_id":"t2","tool_input":{"file_path":"/a/nuevo.ts","content":"uno\n"}}"#, nil, { _ in agents.watching?.change.name == "nuevo.ts" }),
            ("si falla, lo dice y no suma", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PostToolUseFailure","tool_name":"Write","tool_use_id":"t2","tool_input":{"file_path":"/a/nuevo.ts","content":"uno\n"}}"#, nil, { _ in agents.watching?.change.state == .failed && agents.sessions.first { $0.id == "s1" }?.plus == 2 }),
            ("sabe en qué sesión de la app de Claude corre", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/a/c.ts"}}"#, nil, { _ in agents.sessions.first { $0.id == "s1" }?.place.host == (ProcessInfo.processInfo.environment["CLAUDE_CODE_HOST_SESSION_ID"] ?? "") }),
            ("permitir", perm, "allow", { $0.contains("\"allow\"") && !$0.contains("updatedPermissions") }),
            ("permitir siempre guarda la regla", perm, "always", { $0.contains("\"allow\"") && $0.contains("ls:*") }),
            ("denegar", perm, "deny", { $0.contains("\"deny\"") }),
            ("en la terminal", perm, "ask", { $0.isEmpty }),
            ("responder una pregunta", ask, "pick", { $0.contains("Postgres") && $0.contains("updatedInput") }),
            ("si Claude cuelga, la tarjeta se va", perm, "hang", { _ in agents.asks.isEmpty }),
            ("Codex pide permiso", #"{"session_id":"c1","cwd":"/tmp/codex","nox":"codex","hook_event_name":"PermissionRequest","tool_name":"apply_patch","tool_input":{"command":"*** Begin Patch"}}"#, "allow", { $0.contains("\"allow\"") && !$0.contains("updated") && agents.sessions.first { $0.id == "c1" }?.agent == "Codex" }),
            ("Gemini empieza a trabajar", #"{"session_id":"g1","cwd":"/tmp/gemini","nox":"gemini","hook_event_name":"BeforeTool","tool_name":"run_shell_command","tool_input":{"command":"ls"}}"#, nil, { o in o == "{}" && agents.sessions.first { $0.id == "g1" }.map { $0.state == .working && $0.steps.last?.icon == "terminal" } == true }),
            ("Gemini edita sin número de llamada", #"{"session_id":"g1","cwd":"/tmp/gemini","nox":"gemini","hook_event_name":"BeforeTool","tool_name":"replace","tool_input":{"file_path":"/g/x.py","old_string":"a","new_string":"b"}}"#, nil, { _ in agents.sessions.first { $0.id == "g1" }?.changes.map(\.state) == [.running] }),
            ("Gemini guarda", #"{"session_id":"g1","cwd":"/tmp/gemini","nox":"gemini","hook_event_name":"AfterTool","tool_name":"replace","tool_input":{"file_path":"/g/x.py","old_string":"a","new_string":"b"}}"#, nil, { _ in agents.sessions.first { $0.id == "g1" }?.changes.map(\.state) == [.done] }),
            ("Gemini termina", #"{"session_id":"g1","cwd":"/tmp/gemini","nox":"gemini","hook_event_name":"AfterAgent","prompt_response":"Listo"}"#, nil, { o in o == "{}" && agents.sessions.first { $0.id == "g1" }.map { $0.state == .done && $0.last == "Listo" } == true }),
            ("fin de la sesión", #"{"session_id":"s1","cwd":"/tmp/tienda","hook_event_name":"SessionEnd","reason":"other"}"#, nil, { _ in !agents.sessions.contains { $0.id == "s1" } }),
            ("Cursor: escribes y sigue adelante", #"{"conversation_id":"u1","nox":"cursor","hook_event_name":"beforeSubmitPrompt","workspace_roots":["/tmp/web"],"prompt":"arregla el menú"}"#, nil, { o in o == #"{"continue":true}"# && ses("u1").map { $0.agent == "Cursor" && $0.project == "web" && $0.state == .thinking && $0.prompt == "arregla el menú" } == true }),
            ("Cursor: un comando se ve al terminar", #"{"conversation_id":"u1","nox":"cursor","hook_event_name":"postToolUse","tool_name":"Shell","tool_input":{"command":"npm test"},"cwd":"/tmp/web"}"#, nil, { o in o.isEmpty && ses("u1")?.steps.last?.text == "npm test" }),
            ("Cursor: una edición llega con su cambio", #"{"conversation_id":"u1","nox":"cursor","hook_event_name":"afterFileEdit","file_path":"/tmp/web/menu.ts","edits":[{"old_string":"a","new_string":"b\nc"}],"workspace_roots":["/tmp/web"]}"#, nil, { o in o.isEmpty && ses("u1").map { $0.changes.last?.name == "menu.ts" && $0.changes.last?.state == .done && $0.plus == 2 && $0.steps.count == 2 } == true }),
            ("Cursor: la herramienta de escribir no se cuenta dos veces", #"{"conversation_id":"u1","nox":"cursor","hook_event_name":"postToolUse","tool_name":"Write","tool_input":{"path":"/tmp/web/menu.ts"}}"#, nil, { o in o.isEmpty && ses("u1")?.steps.count == 2 }),
            ("Cursor termina", #"{"conversation_id":"u1","nox":"cursor","hook_event_name":"stop","status":"completed"}"#, nil, { _ in ses("u1")?.state == .done }),
            ("Cursor con los hooks de Claude Code se llama Cursor", #"{"conversation_id":"u2","session_id":"u2","cwd":"/tmp/web","hook_event_name":"PreToolUse","tool_name":"Read","tool_input":{"file_path":"/a.ts"}}"#, nil, { o in o.isEmpty && ses("u2")?.agent == "Cursor" }),
            ("Copilot: el evento viene en la orden", #"{"sessionId":"k1","nox":"copilot","nox_event":"preToolUse","cwd":"/tmp/api","toolName":"bash","toolArgs":"{\"command\":\"go build\"}"}"#, nil, { o in o.isEmpty && ses("k1").map { $0.agent == "Copilot" && $0.state == .working && $0.steps.last?.text == "go build" } == true }),
            ("Copilot te espera", #"{"sessionId":"k1","nox":"copilot","nox_event":"notification","cwd":"/tmp/api","hook_event_name":"Notification","notification_type":"permission_prompt","message":"x"}"#, nil, { o in o.isEmpty && ses("k1")?.state == .waiting }),
            ("Copilot termina", #"{"sessionId":"k1","nox":"copilot","nox_event":"agentStop","cwd":"/tmp/api","stopReason":"end_turn"}"#, nil, { _ in ses("k1")?.state == .done }),
            ("Antigravity: mensaje nuevo", #"{"hookEventName":"PreInvocation","nox":"antigravity","conversationId":"a1","cwd":"/tmp/app","lastUserInput":"haz la portada","invocationNum":0}"#, nil, { o in o == "{}" && ses("a1").map { $0.agent == "Antigravity" && $0.prompt == "haz la portada" } == true }),
            ("Antigravity edita", #"{"hookEventName":"PostToolUse","nox":"antigravity","conversationId":"a1","cwd":"/tmp/app","toolCall":{"id":"x1","name":"edit_file","args":{"Path":"/tmp/app/home.tsx","Target":"uno","Replacement":"dos"}}}"#, nil, { o in o == "{}" && ses("a1").map { $0.steps.last?.text == "Edita home.tsx" && $0.changes.last?.state == .done } == true }),
            ("Antigravity: otra vuelta del modelo no borra el turno", #"{"hookEventName":"PreInvocation","nox":"antigravity","conversationId":"a1","cwd":"/tmp/app","lastUserInput":"haz la portada","invocationNum":1}"#, nil, { _ in ses("a1")?.steps.count == 1 }),
            ("Hermes trabaja", #"{"hook_event_name":"pre_tool_call","nox":"hermes","session_id":"h1","cwd":"/tmp/bot","tool_name":"terminal","tool_input":{"command":"pytest"}}"#, nil, { o in o.isEmpty && ses("h1").map { $0.agent == "Hermes" && $0.quiet && $0.steps.last?.text == "pytest" } == true }),
            ("Muse Code: un permiso solo avisa, sin tarjeta", #"{"hook_event_name":"PermissionRequest","nox":"muse","session_id":"mu1","cwd":"/tmp/red","tool_name":"shell","tool_input":{"command":"rm x"}}"#, nil, { o in o.isEmpty && ses("mu1").map { $0.agent == "Muse Code" && $0.state == .waiting } == true }),
            ("Muse Code escribe un archivo", #"{"hook_event_name":"PreToolUse","nox":"muse","session_id":"mu1","cwd":"/tmp/red","tool_name":"write_file","tool_use_id":"w1","tool_input":{"path":"/tmp/red/a.py","content":"x\n"}}"#, nil, { _ in ses("mu1")?.steps.last?.text == "Escribe a.py" }),
            ("Amp: lo que manda su archivo", #"{"hook_event_name":"PostToolUse","nox":"amp","session_id":"T-1","cwd":"/tmp/amp","tool_name":"shell_command","tool_input":{"command":"make"},"tool_use_id":"q1"}"#, nil, { o in o.isEmpty && ses("T-1").map { $0.agent == "Amp" && $0.steps.last?.text == "make" } == true }),
            ("OpenCode: lo que manda su archivo", #"{"hook_event_name":"PreToolUse","nox":"opencode","session_id":"o1","cwd":"/tmp/oc","tool_name":"read","tool_input":{"filePath":"/tmp/oc/b.rs"},"tool_use_id":"r1"}"#, nil, { o in o.isEmpty && ses("o1").map { $0.agent == "OpenCode" && $0.steps.last?.text == "Lee b.rs" } == true }),
        ]
        Task {
            var bad = 0
            for (name, json, act, ok) in cases {
                let p = Process(), i = Pipe(), o = Pipe()
                func mark(_ k: String) -> String? { json.range(of: "\"\(k)\":\"[a-zA-Z]+\"", options: .regularExpression).map { String(json[$0].dropFirst(k.count + 4).dropLast()) } }
                p.executableURL = hook; p.arguments = ["--agent", mark("nox") ?? "claude"] + (mark("nox_event").map { ["--event", $0] } ?? []); p.standardInput = i; p.standardOutput = o
                // Como lo lanzaría Cursor: sin la marca que pone Claude Code.
                if json.contains("\"conversation_id\""), mark("nox") == nil { var env = ProcessInfo.processInfo.environment; env["CLAUDE_CODE_ENTRYPOINT"] = nil; p.environment = env }
                try? p.run(); i.fileHandleForWriting.write(Data(json.utf8)); try? i.fileHandleForWriting.close()
                if let act {
                    for _ in 0..<100 where agents.asks.isEmpty { try? await Task.sleep(for: .milliseconds(20)) }
                    if let a = agents.asks.first {
                        if act == "pick" { agents.pick(a, a.questions[0], "Postgres") } else if act == "hang" { p.terminate() } else { agents.answer(a, act) }
                    }
                }
                for _ in 0..<150 where p.isRunning { try? await Task.sleep(for: .milliseconds(20)) }
                try? await Task.sleep(for: .milliseconds(60))
                let hung = p.isRunning; if hung { p.terminate() }
                let out = String(data: o.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)!.trimmingCharacters(in: .whitespacesAndNewlines)
                let good = !hung && ok(out) && agents.asks.isEmpty
                print((good ? "bien  " : "FALLA ") + name + (good && act != "always" ? "" : "  " + out)); if !good { bad += 1 }
            }
            // Responder: el auxiliar de verdad, escuchando como lo lanza Claude Code.
            func check(_ n: String, _ ok: Bool, _ more: String = "") { print((ok ? "bien  " : "FALLA ") + n + (ok ? "" : "  " + more)); if !ok { bad += 1 } }
            func run(_ json: String, listen: Bool = false, entry: String = "claude-desktop", home: String? = nil) -> (p: Process, err: Pipe) {
                let p = Process(), i = Pipe(), e = Pipe()
                p.executableURL = hook; p.arguments = ["--agent", "claude"] + (listen ? ["--listen"] : []); p.standardInput = i; p.standardOutput = FileHandle.nullDevice; p.standardError = e
                var env = ProcessInfo.processInfo.environment; env["CLAUDE_CODE_ENTRYPOINT"] = entry; if let home { env["NOX_HOME"] = home }; p.environment = env
                try? p.run(); i.fileHandleForWriting.write(Data(json.utf8)); try? i.fileHandleForWriting.close(); return (p, e)
            }
            func event(_ n: String, _ more: String = "") -> String { #"{"session_id":"r1","cwd":"/tmp/tienda","hook_event_name":"\#(n)"\#(more)}"# }
            func ends(_ p: Process, _ s: Double = 3) async -> Bool { for _ in 0..<Int(s * 50) where p.isRunning { try? await Task.sleep(for: .milliseconds(20)) }; return !p.isRunning }
            func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
            @MainActor func one() -> AgentSession? { agents.sessions.first { $0.id == "r1" } }
            SettingsModel.shared.replies = true
            _ = await ends(run(event("UserPromptSubmit", #","prompt":"hola""#)).p); await pause(60)
            check("se puede escribir mientras trabaja", one().map(agents.canReply) == true)
            agents.drafts["r1"] = "arregla los tests\ny \"cuida\" las tildes: ñ $HOME `ls`"; agents.say("r1")
            check("lo guarda en cola y vacía el campo", agents.queued["r1"] != nil && agents.drafts["r1"] == "")
            _ = await ends(run(event("Stop")).p)
            var ear = run(event("Stop"), listen: true); let woke = await ends(ear.p, 4)
            let got = woke ? String(data: ear.err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)! : ""
            check("al acabar se lo entrega tal cual y despierta a Claude", woke && ear.p.terminationStatus == 2 && got.hasSuffix("arregla los tests\ny \"cuida\" las tildes: ñ $HOME `ls`\n"), got)
            check("la sesión vuelve a estar pensando", one()?.state == .thinking && agents.queued.isEmpty)
            _ = await ends(run(event("Stop")).p); ear = run(event("Stop"), listen: true); await pause(400)
            check("parada, se queda escuchando", ear.p.isRunning && one().map(agents.canReply) == true && agents.ears["r1"] != nil)
            let again = run(event("Stop"), listen: true); check("una escucha nueva releva a la vieja", await ends(ear.p) && ear.p.terminationStatus == 0 && again.p.isRunning)
            agents.drafts["r1"] = "sigue"; agents.say("r1")
            check("parada, le llega al momento", await ends(again.p, 1) && again.p.terminationStatus == 2)
            _ = await ends(run(event("Stop")).p); ear = run(event("Stop"), listen: true); await pause(400)
            _ = await ends(run(event("UserPromptSubmit", #","prompt":"desde la app""#)).p)
            check("si escribes en la app, la escucha se retira sin decir nada", await ends(ear.p) && ear.p.terminationStatus == 0)
            _ = await ends(run(event("Stop")).p); ear = run(event("Stop"), listen: true); await pause(400)
            _ = await ends(run(event("SessionEnd")).p); check("al cerrar la sesión, también", await ends(ear.p) && ear.p.terminationStatus == 0 && one() == nil && agents.ears.isEmpty)
            ear = run(event("Stop"), listen: true, entry: "sdk-cli"); check("en un script no escucha", await ends(ear.p, 1) && ear.p.terminationStatus == 0)
            ear = run(event("Stop"), listen: true, home: "/tmp/no-hay-nox"); check("sin Nox no espera", await ends(ear.p, 1) && ear.p.terminationStatus == 0)
            ear = run(event("Stop", #","last_assistant_message":"Hecho""#), listen: true); await pause(400)
            check("tras reiniciar Nox, la sesión vuelve a la lista", one()?.last == "Hecho" && one().map(agents.canReply) == true); ear.p.terminate(); _ = await ends(ear.p); await pause(200)
            check("si Claude corta la escucha, ya no deja responder", one().map(agents.canReply) == false)
            _ = await ends(run(event("UserPromptSubmit", #","prompt":"x""#)).p); await pause(60); agents.drafts["r1"] = "importante"; agents.say("r1")
            _ = await ends(run(event("Stop")).p); await pause(5400); NoxApp.shared.open = false
            // Los avisos salen de uno en uno: se pasan hasta dar con este.
            for _ in 0..<12 where NoxApp.shared.toast?.title.contains("no recibió") != true { NoxApp.shared.toast = nil; NoxApp.shared.second() }
            check("si no hay quien lo reciba, avisa y te devuelve el texto", agents.drafts["r1"] == "importante" && agents.queued.isEmpty && NoxApp.shared.toast?.title.contains("no recibió") == true)
            // Lo que cambia un comando de terminal, con archivos de verdad.
            let fm = FileManager.default, top = Store.home.appendingPathComponent("proyecto"), mirror = Store.home.appendingPathComponent("espejo/m1")
            func put(_ n: String, _ t: String) { let u = top.appendingPathComponent(n); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try? Data(t.utf8).write(to: u) }
            func sh(_ n: String, _ id: String, tool: String = "Bash", input: String = #"{"command":"x","description":"Aplica el cambio"}"#, cwd: String? = nil, session: String = "m1") async {
                _ = await ends(run(#"{"session_id":"\#(session)","cwd":"\#(cwd ?? top.path)","hook_event_name":"\#(n)","tool_name":"\#(tool)","tool_use_id":"\#(id)","tool_input":\#(input)}"#).p, 8); await pause(40)
            }
            @MainActor func m() -> AgentSession { agents.sessions.first { $0.id == "m1" } ?? AgentSession(id: "", agent: "", project: "", cwd: "") }
            let ten = (1...30).map { "linea \($0)" }
            put("a.ts", ten.joined(separator: "\n") + "\n"); put("sub/b.py", "uno\ndos\n"); put("node_modules/x.js", "1"); put(".env", "CLAVE=1"); put("igual.txt", "hola\n")
            await sh("PreToolUse", "b1")
            var t2 = ten; t2[4] = "cambiada"; t2[24] = "otra"; t2.append("final")
            put("a.ts", t2.joined(separator: "\n") + "\n"); put("nuevo.ts", "let x = 1\n"); put("carpeta/dentro.ts", "2\n"); try? fm.removeItem(at: top.appendingPathComponent("sub/b.py")); put("node_modules/x.js", "2"); put(".env", "CLAVE=2"); put("igual.txt", "hola\n")
            await sh("PostToolUse", "b1")
            let a1 = m().changes.first { $0.name == "a.ts" }
            check("un comando de terminal enseña lo que ha cambiado", Set(m().changes.map(\.name)) == ["a.ts", "nuevo.ts", "dentro.ts", "b.py"], "\(m().changes.map(\.name))")
            check("con sus líneas y sus números", a1?.plus == 3 && a1?.minus == 2 && a1?.lines.first { $0.kind == .add }?.number == 5 && a1?.lines.last { $0.kind == .add }?.number == 31 && a1?.lines.contains { $0.kind == .gap } == true, "\(String(describing: a1))")
            check("el paso queda enlazado y suma", m().steps.last?.change != nil && m().steps.last?.plus == 5 && m().plus == 5 && m().minus == 4 && agents.watching?.session.id == "m1", "\(m().plus) \(m().minus)")
            @MainActor func round(_ id: String, _ work: () -> Void) async -> Int { let n = m().changes.count; await sh("PreToolUse", id); work(); await sh("PostToolUse", id); return m().changes.count - n }
            check("sin cambios no inventa nada", await round("b2") {} == 0)
            put("a.ts", "lo cambias tú\n"); check("lo que cambias tú entre medias no se lo apunta", await round("b3") {} == 0)
            await sh("PreToolUse", "p1"); await sh("PreToolUse", "p2"); put("a.ts", "en paralelo\n"); await sh("PreToolUse", "p3"); let before = m().changes.count
            await sh("PostToolUse", "p2"); await sh("PostToolUse", "p1"); await sh("PostToolUse", "p3"); check("con varios comandos a la vez, ni se pierde ni se repite", m().changes.count == before + 1, "\(before) → \(m().changes.count)")
            let edit = #"{"file_path":"\#(top.path)/a.ts","old_string":"en paralelo","new_string":"editado"}"#, n0 = m().changes.count
            await sh("PreToolUse", "c1"); await sh("PreToolUse", "e1", tool: "Edit", input: edit); put("a.ts", "editado\n"); await sh("PostToolUse", "e1", tool: "Edit", input: edit); await sh("PostToolUse", "c1")
            check("lo que edita a su manera no sale dos veces", m().changes.count == n0 + 1, "\(n0) → \(m().changes.count)")
            let n1 = m().changes.count; await sh("PreToolUse", "f1"); put("a.ts", "a medias\n"); await sh("PostToolUseFailure", "f1")
            check("si el comando falla pero ha tocado algo, sale", m().changes.count == n1 + 1)
            let many = await round("b4") { for i in 0..<30 { put("lote/f\(i).ts", "\(i)\n") } }
            check("un comando que toca muchos no lo inunda", many == 12 && m().steps.last?.text.contains("18 archivos más") == true, "\(many) \(m().steps.last?.text ?? "")")
            check("las copias son solo tuyas", (try? fm.attributesOfItem(atPath: mirror.path)[.posixPermissions] as? Int) == 0o700)
            // Quitar de la lista.
            agents.dismiss(["m1"]); await sh("PreToolUse", "h1"); put("a.ts", "oculto\n"); await sh("PostToolUse", "h1")
            check("quitada no vuelve aunque siga trabajando", !agents.shown.contains { $0.id == "m1" } && agents.watching?.session.id != "m1" && m().hidden)
            NoxApp.shared.toast = nil; await sh("Stop", ""); check("ni avisa al terminar", !m().steps.isEmpty && m().state == .done && NoxApp.shared.toast?.title.contains("proyecto") != true)
            await sh("UserPromptSubmit", ""); check("si le escribes, vuelve", agents.shown.contains { $0.id == "m1" })
            await sh("SessionEnd", ""); check("al cerrar la sesión se borran las copias", !fm.fileExists(atPath: mirror.path))
            await sh("PreToolUse", "z", cwd: NSHomeDirectory(), session: "casa"); check("nunca copia tu carpeta personal entera", !fm.fileExists(atPath: Store.home.appendingPathComponent("espejo/casa").path))
            for n in ["vieja", "reciente"] { try? fm.createDirectory(at: Store.home.appendingPathComponent("espejo/" + n), withIntermediateDirectories: true) }
            try? fm.setAttributes([.modificationDate: Date().addingTimeInterval(-90000)], ofItemAtPath: Store.home.appendingPathComponent("espejo/vieja").path); Agents.sweep()
            check("al abrir Nox se borran las copias viejas, y solo esas", !fm.fileExists(atPath: Store.home.appendingPathComponent("espejo/vieja").path) && fm.fileExists(atPath: Store.home.appendingPathComponent("espejo/reciente").path))
            // Un proyecto grande: que no frene a Claude.
            for i in 0..<3500 { put("src/m\(i / 50)/f\(i).ts", "export const n = \(i)\n") }
            func time(_ n: String, _ id: String) async -> Int { let s = Date(); await sh(n, id, session: "gran"); return Int(Date().timeIntervalSince(s) * 1000) - 40 }
            let first = await time("PreToolUse", "g1"), post = await time("PostToolUse", "g1"), next = await time("PreToolUse", "g2")
            check("con 3500 archivos: primera vez \(first) ms, después \(next) ms antes y \(post) ms al acabar", first < 2500 && next < 400 && post < 400)
            // Clonar un repo desde «Tarea nueva», con un gh de mentira: nada sale a la red.
            do {
                final class Seen { var args: [String] = [] }
                let t = NewTask.shared, app = NoxApp.shared, base = Store.home.appendingPathComponent("clones-prueba").path, seen = Seen()
                try? FileManager.default.createDirectory(atPath: base, withIntermediateDirectories: true)
                t.gh = "/usr/bin/true"; t.launch = { _ in true }
                t.tool = { _, a in
                    seen.args = a; try? await Task.sleep(for: .milliseconds(120))
                    try? FileManager.default.createDirectory(atPath: a[3] + "/.git", withIntermediateDirectories: true)
                    try? "[remote \"origin\"]\n\turl = https://github.com/ana/nuevo.git\n".write(toFile: a[3] + "/.git/config", atomically: true, encoding: .utf8)
                    return Data()
                }
                app.save.cloneDir = base; app.save.clones = [:]; t.list = []; t.project = nil; t.repos = [Repo(full: "ana/nuevo")]
                t.pick(t.repos[0]); let busy = t.cloning == "ana/nuevo"
                t.draft = "hola"; t.start(); let blocked = !t.note.isEmpty && t.draft == "hola"
                for _ in 0..<150 where t.cloning != nil { try? await Task.sleep(for: .milliseconds(20)) }
                check("repos: al elegir uno que no tienes lo clona en tu carpeta y lo deja elegido", busy && seen.args == ["repo", "clone", "ana/nuevo", base + "/nuevo"] && t.project?.path == base + "/nuevo" && app.save.clones["ana/nuevo"] == base + "/nuevo" && t.repos[0].local == base + "/nuevo")
                check("repos: mientras se clona no deja lanzar la tarea en otra carpeta", blocked)
                t.tool = { _, _ in throw ChatError("sin red") }; t.project = nil; t.note = ""; t.pick(Repo(full: "ana/otro"))
                for _ in 0..<150 where t.cloning != nil { try? await Task.sleep(for: .milliseconds(20)) }
                check("repos: si falla el clonado lo dice y no cambia de carpeta", t.project == nil && t.note.contains("ana/otro") && t.cloning == nil && app.save.clones["ana/otro"] == nil)
                t.draft = ""; t.note = ""
            }
            agents.server.stop(); print(bad == 0 ? "Todo bien" : "\(bad) fallos"); exit(bad == 0 ? 0 : 1)
        }
    }

    /// Manda un mensaje real por el chat: --chattest "texto" [archivo].
    /// Ordenar el correo y deshacerlo, con un Mail de mentira que apunta lo que se le pide.
    static func correotest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let m = Mailbox.shared, app = NoxApp.shared, log = Bag()
        app.save.sound = false
        m.fake = { code, args in log.add("\(code == Mailbox.stateCode ? "estado" : "otro") \(args.joined(separator: ","))\n"); return Data() }
        m.letters = [Letter(id: 1, subject: "Tu factura", sender: "Luz <f@luz.example>", date: 3, read: false), Letter(id: 2, subject: "Hola", sender: "Ana <ana@ejemplo.com>", date: 2, read: false, flag: -1),
                     Letter(id: 3, subject: "Otra factura", sender: "Gas <g@gas.example>", date: 1, read: true, flag: 4)]
        app.save.mailRules = [MailRule(field: "asunto", text: "factura", action: "bandera3"), MailRule(field: "de", text: "ana", action: "leido")]
        Task {
            var bad = 0
            func check(_ n: String, _ ok: Bool) { print((ok ? "bien  " : "FALLA ") + n + (ok ? "" : "  " + log.text)); if !ok { bad += 1 } }
            await m.sort()
            check("ordena: banderas y leídos, cada uno con una sola orden", log.text == "estado 1,,3\nestado 2,1,\nestado 3,,3\n" && m.letters.map { $0.flag ?? -1 } == [3, -1, 3] && m.letters.map(\.read) == [false, true, true])
            check("apunta cómo estaba cada correo", m.undo == [.init(id: 1, read: false, flag: -1), .init(id: 2, read: false, flag: -1), .init(id: 3, read: true, flag: 4)])
            await m.sort(); check("ordenar otra vez no toca nada", log.text.components(separatedBy: "\n").count == 4)
            await m.unsort()
            check("deshacer lo deja como estaba", m.letters.map { $0.flag ?? -1 } == [-1, -1, 4] && m.letters.map(\.read) == [false, false, true] && m.undo.isEmpty && log.text.hasSuffix("estado 1,0,-1\nestado 2,0,-1\nestado 3,1,4\n"))
            m.toggleFlag(m.letters[1]); m.toggleRead(m.letters[2]); try? await Task.sleep(for: .milliseconds(200))
            check("bandera y leído a mano", m.letters[1].flag == 0 && m.letters[2].read == false)
            print(bad == 0 ? "Todo bien" : "\(bad) fallos"); exit(bad == 0 ? 0 : 1)
        }
    }

    static func chattest(_ args: [String]) {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil, let text = args.first else { print("Falta NOX_HOME o el texto"); exit(2) }
        NoxApp.shared.save.sound = false
        let chat = Chat.shared
        chat.files = args.dropFirst().map { Attachment(url: URL(fileURLWithPath: $0)) }; chat.draft = text; chat.send()
        Task {
            for _ in 0..<450 where chat.busy { try? await Task.sleep(for: .milliseconds(100)) }
            let m = chat.messages.last
            if let src = m?.sources, !src.isEmpty { print("fuentes: " + src.map { "\($0.host) (\($0.title))" }.joined(separator: " · ")) }
            print("[\(chat.provider)] \(m?.text ?? "nada") · consumo \(chat.usage.map { "\($0.five) / \($0.week)" } ?? "sin dato")"); exit(m?.failed == false && !chat.busy ? 0 : 1)
        }
    }

    /// Clics y teclado sobre la ventana real del notch, sin mover el ratón.
    static func clicktest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let app = NoxApp.shared, panel = Island.shared.panel
        app.save.sound = false; app.save.openOnHover = false; Island.shared.fakeMouse = CGPoint(x: 300, y: 200); Island.shared.fullScreenOverride = false; Island.shared.start()
        // El cursor de mentira está lejos mientras los clics simulados caen dentro: sin esto, cada clic parecería un menú desplegado.
        Island.shared.menuOverride = false
        // Por lo mismo, aquí el panel se cierra «al alejarse» aunque el cursor no haya entrado nunca, y con calma, para no pisar los pasos de la prueba.
        Island.shared.visitedOverride = true; Island.leave = 0.45
        let left = (Island.panelSize.width - 640) / 2
        // Tu ratón de verdad también llega a la ventana y cortaría los clics simulados: aquí solo pasan los nuestros.
        var real = 0
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp, .mouseMoved, .mouseEntered, .mouseExited, .scrollWheel]) { e in
            if [.leftMouseDown, .leftMouseUp].contains(e.type), e.eventNumber == 7777 { return e }
            real += 1; return nil
        }
        func click(_ x: CGFloat, _ y: CGFloat) async {
            let p = CGPoint(x: left + x, y: Island.panelSize.height - y)
            for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let e = NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 7777, clickCount: 1, pressure: 1) { NSApp.sendEvent(e) }
                try? await Task.sleep(for: .milliseconds(40))
            }
            try? await Task.sleep(for: .milliseconds(450))
        }
        Task {
            var bad = 0
            func check(_ n: String, _ ok: Bool) { print((ok ? "bien  " : "FALLA ") + n); if !ok { bad += 1 } }
            app.listening = true  // Evita que se cierre porque el ratón está lejos.
            app.show(.home); try? await Task.sleep(for: .milliseconds(600))
            for (i, t) in Tab.left.enumerated().reversed() { await click(23 + CGFloat(i) * 31, 19); check("pestaña \(t.title)", app.tab == t) }
            for (i, t) in Tab.right.enumerated() { await click(640 - 8 - 31 * CGFloat(Tab.right.count + 1) + 16 + CGFloat(i) * 31, 19); check("pestaña \(t.title)", app.tab == t) }
            app.show(.cave); try? await Task.sleep(for: .milliseconds(600))
            let fruit = app.save.fruit
            await click(382, 157); check("dar fruta", app.save.fruit == fruit - 1)
            await click(320, 195); check("abrir el armario", Closet.shared.open); try? await Task.sleep(for: .milliseconds(500))
            await click(348, 121); check("cambiar de color (\(app.save.skin))", app.save.skin == "violeta")
            await click(321, 236); check("ponerle el gorro (\(app.save.outfit))", app.save.outfit == "gorro")
            await click(384, 236); check("en el mismo sitio, lo cambia (\(app.save.outfit))", app.save.outfit == "fiesta")
            await click(509, 236); check("lo de otro nivel no se puede", app.save.outfit == "fiesta")
            app.show(.home); try? await Task.sleep(for: .milliseconds(500)); check("al salir se cierra el armario", !Closet.shared.open || app.tab == .home)
            let link = Link(open("/dev/null", O_RDWR))
            var a = Ask(session: "x", project: "prueba", kind: .permission, title: "quiere algo", link: link); a.code = "ls"
            Agents.shared.asks = [a]; try? await Task.sleep(for: .milliseconds(700))
            await click(200, 206); check("botón Denegar", Agents.shared.asks.isEmpty)
            // Código en directo: flechas, pasos y chincheta.
            let agents = Agents.shared
            var s = AgentSession(id: "k", agent: "Claude Code", project: "prueba", cwd: "/tmp", state: .working)
            s.changes = [Change(call: "1", path: "/a/uno.ts", raw: Diff.compare("a", "b")), Change(call: "2", path: "/a/dos.ts", raw: Diff.compare("", "c"))]
            s.steps = [Step(icon: "doc.text", text: "Lee uno.ts"), Step(icon: "pencil", text: "Edita uno.ts", change: s.changes[0].id), Step(icon: "pencil", text: "Edita dos.ts", change: s.changes[1].id)]
            agents.sessions = [s]; app.show(.agents); try? await Task.sleep(for: .milliseconds(700))
            check("sigue el último cambio", agents.watching?.change.name == "dos.ts")
            await click(471, 67); check("flecha al cambio anterior", agents.watching?.change.name == "uno.ts")
            await click(566, 67); check("volver a seguir en directo", agents.picked == nil && agents.watching?.change.name == "dos.ts")
            await click(106, 109); check("pulsar un paso enseña su cambio", agents.watching?.change.name == "uno.ts")
            // Otra ventana se queda el teclado: el primer clic tiene que valer igual.
            let other = NSWindow(contentRect: CGRect(x: 40, y: 40, width: 80, height: 40), styleMask: .titled, backing: .buffered, defer: false); other.isReleasedWhenClosed = false; other.makeKeyAndOrderFront(nil)
            agents.picked = nil; try? await Task.sleep(for: .milliseconds(300)); let lost = !panel.isKeyWindow
            await click(106, 109); check("sin el teclado, el primer clic en un paso también vale (lo tenía otra: \(lost))", agents.watching?.change.name == "uno.ts")
            other.makeKeyAndOrderFront(nil); agents.picked = nil; try? await Task.sleep(for: .milliseconds(600)); await click(471, 67); check("y en un botón", agents.watching?.change.name == "uno.ts")
            other.close(); agents.picked = agents.sessions.first?.changes.first?.id
            await click(603, 67); check("chincheta", agents.pinned)
            app.listening = false; try? await Task.sleep(for: .milliseconds(1300)); check("con chincheta no se cierra solo", app.open)
            await click(603, 67); try? await Task.sleep(for: .milliseconds(900)); check("sin ella, se cierra al estar lejos el cursor", !app.open)
            // Un menú desplegado: el cursor sale de la isla para elegir, y el panel aguanta.
            app.show(.agents); app.listening = false; Island.shared.menuOverride = true; try? await Task.sleep(for: .milliseconds(1300))
            check("con un menú desplegado no se cierra aunque el cursor esté fuera", app.open)
            Island.shared.menuOverride = false; try? await Task.sleep(for: .milliseconds(800)); let grace = app.open
            try? await Task.sleep(for: .milliseconds(1700))
            check("al cerrar el menú da un momento para volver, y luego se cierra como siempre", grace && !app.open)
            // Abrir y cerrar al pasar el cursor, con los tiempos de verdad.
            do {
                let isl = Island.shared, hover = app.save.openOnHover, far = CGPoint(x: 300, y: 200)
                isl.visitedOverride = nil; Island.leave = 0.16; app.save.openOnHover = true; app.listening = false; app.close(); isl.fakeMouse = far
                try? await Task.sleep(for: .milliseconds(400))
                let inside = { CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3) }
                // Mientras se abre, un reloj a 120 por segundo mide cuánto llega a pararse el hilo principal: un parón largo es un tirón en la animación.
                final class Pace { var last = CACurrentMediaTime(), worst = 0.0, opened: Double? }
                func watch(_ p: Pace) -> Timer {
                    let t = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in MainActor.assumeIsolated {
                        let now = CACurrentMediaTime(); p.worst = max(p.worst, now - p.last); p.last = now
                        if p.opened == nil, app.open { p.opened = now }
                    } }
                    RunLoop.main.add(t, forMode: .common); return t
                }
                let cold = Pace(), t1 = watch(cold), start = CACurrentMediaTime()
                isl.fakeMouse = inside(); try? await Task.sleep(for: .milliseconds(160))
                check("al pasar el cursor se abre casi al instante, sin asomarse antes", app.open && !app.peek)
                try? await Task.sleep(for: .milliseconds(500)); t1.invalidate()
                print(String(format: "nota  primera apertura: reacciona en %.0f ms; el hilo principal paró como mucho %.0f ms", ((cold.opened ?? start) - start) * 1000, cold.worst * 1000))
                isl.fakeMouse = far; try? await Task.sleep(for: .milliseconds(700))
                let warm = Pace(), t2 = watch(warm), again = CACurrentMediaTime()
                isl.fakeMouse = inside(); try? await Task.sleep(for: .milliseconds(650)); t2.invalidate()
                print(String(format: "nota  segunda apertura: reacciona en %.0f ms; el hilo principal paró como mucho %.0f ms", ((warm.opened ?? again) - again) * 1000, warm.worst * 1000))
                check("abrir no deja parado el hilo principal: ni un tirón de más de 50 ms", warm.worst < 0.05)
                try? await Task.sleep(for: .milliseconds(300)); let r = isl.rect
                isl.fakeMouse = CGPoint(x: r.maxX + 8, y: r.midY); try? await Task.sleep(for: .milliseconds(500))
                check("pasarse un poco del borde no lo cierra", app.open)
                isl.fakeMouse = far; try? await Task.sleep(for: .milliseconds(330))
                check("al irse el cursor se cierra enseguida", !app.open)
                try? await Task.sleep(for: .milliseconds(300)); app.show(.chat); try? await Task.sleep(for: .milliseconds(900))
                check("abierto con el atajo y el cursor lejos, no se cierra solo", app.open)
                isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.midY); try? await Task.sleep(for: .milliseconds(200)); isl.fakeMouse = far; try? await Task.sleep(for: .milliseconds(330))
                check("pero en cuanto el cursor entra y sale, sí", !app.open)
                app.save.openOnHover = hover; isl.visitedOverride = true; Island.leave = 0.45; try? await Task.sleep(for: .milliseconds(300))
            }
            // Y con un menú de verdad: se despliega, cambia lo de detrás (lo que antes lo rehacía y lo cerraba) y sigue ahí.
            do {
                Island.shared.menuOverride = nil      // aquí manda el modo real del bucle de eventos
                let task = NewTask.shared
                app.show(.agents); app.listening = false; task.repos = [Repo(full: "ana/web"), Repo(full: "ana/api", local: "/tmp/api")]; task.open = true
                try? await Task.sleep(for: .milliseconds(300))
                var held = false, ticks = 0, why = ""
                let timer = Timer(timeInterval: 0.25, repeats: true) { t in MainActor.assumeIsolated {
                    ticks += 1; app.look = CGSize(width: Double(ticks % 3) * 0.3, height: 0.2); app.now = Date()
                    if ticks == 6 { why = "abierto=\(app.open) menú=\(PopMenu.current != nil) modo=\(RunLoop.main.currentMode?.rawValue ?? "ninguno")"; held = app.open && PopMenu.current != nil && RunLoop.main.currentMode == .eventTracking; PopMenu.current?.cancelTracking(); t.invalidate() }
                } }
                RunLoop.main.add(timer, forMode: .common)
                let items = task.menu(); PopMenu.show(items)      // vuelve cuando el temporizador lo cierra
                let github = items.first { $0.title == "GitHub" }
                check("un menú de verdad aguanta desplegado segundo y medio con el cursor fuera, y el panel con él (\(why), al final abierto=\(app.open), pasos=\(ticks))", held && app.open && ticks == 6)
                check("el desplegable ofrece tus carpetas, tus repos de GitHub y elegir a mano", github?.children.map(\.title) == ["ana/web", "ana/api"] && github?.children.map(\.icon) == ["arrow.down.circle", "folder"] && items.last?.title == L("Elegir archivos o carpeta…"))
                Island.shared.menuOverride = false; task.open = false; task.repos = []; app.close()
            }
            // Responder y tarea nueva, con el teclado de verdad.
            func keysIn(_ t: String) async {
                for c in t { if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: String(c), charactersIgnoringModifiers: String(c), isARepeat: false, keyCode: c == "\r" ? 36 : 0) { panel.sendEvent(e) } }
                try? await Task.sleep(for: .milliseconds(250))
            }
            var pipe: [Int32] = [0, 0]; socketpair(AF_UNIX, SOCK_STREAM, 0, &pipe)
            var idle = AgentSession(id: "r", agent: "Claude Code", project: "tienda", cwd: "/tmp", state: .done); idle.live = true; idle.last = "Listo"
            agents.sessions = [idle]; agents.attach("r", Link(pipe[0]), since: 1); app.listening = true; app.show(.agents); try? await Task.sleep(for: .milliseconds(900))
            await keysIn("ahora los tests"); check("escribir una respuesta («\(agents.drafts["r"] ?? "")»)", agents.drafts["r"] == "ahora los tests")
            app.listening = false; try? await Task.sleep(for: .milliseconds(1000)); check("a medio escribir no se cierra solo", app.open)
            var some = pollfd(fd: pipe[1], events: Int16(POLLIN), revents: 0); check("no se envía nada antes de Intro", poll(&some, 1, 0) == 0)
            await keysIn("\r"); var buf = [UInt8](repeating: 0, count: 512); some.revents = 0
            let sent = poll(&some, 1, 500) > 0 ? String(decoding: buf[0..<max(0, read(pipe[1], &buf, 512))], as: UTF8.self) : ""
            check("Intro la envía", sent.contains("ahora los tests") && sent.contains("\"say\"") && agents.sessions[0].state == .thinking)
            var opened: URL?; let task = NewTask.shared; task.launch = { opened = $0; return true }
            task.project = Project(path: "/Applications"); task.show(); app.listening = true; app.show(.agents); try? await Task.sleep(for: .milliseconds(900))
            await keysIn("añade modo oscuro"); check("escribir una tarea («\(task.draft)»)", task.draft == "añade modo oscuro" && opened == nil)
            await keysIn("\r"); check("Intro prepara la sesión y cierra el notch", opened?.absoluteString == "claude://code/new?folder=%2FApplications&q=a%C3%B1ade%20modo%20oscuro" && !app.open && task.draft.isEmpty && app.toast?.title == "Applications: todo listo")
            app.toast = nil
            app.listening = true; agents.sessions = []
            app.show(.chat); try? await Task.sleep(for: .milliseconds(700))
            for c in "caza 5" { if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: String(c), charactersIgnoringModifiers: String(c), isARepeat: false, keyCode: 0) { panel.sendEvent(e) } }
            try? await Task.sleep(for: .milliseconds(200))
            check("escribir en el chat («\(Chat.shared.draft)»)", Chat.shared.draft == "caza 5")
            app.listening = false
            if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36) { panel.sendEvent(e) }
            try? await Task.sleep(for: .milliseconds(300))
            check("Intro envía y Nox sale de caza", app.hunting && Chat.shared.messages.count == 2)
            // Sin contar las burbujas del sistema que salen al escribir (idioma del teclado, mayúsculas): van y vienen solas.
            let shown = { NSApp.windows.filter { $0.isVisible && !$0.className.hasPrefix("TUI") }.count }, n = shown()
            Island.shared.toggleDesktop(); try? await Task.sleep(for: .milliseconds(300)); check("sale al escritorio (\(app.onDesktop), ventanas \(n) → \(shown()): \(NSApp.windows.filter(\.isVisible).map { "\($0.className) \(Int($0.frame.width))×\(Int($0.frame.height))" }.joined(separator: ", ")))", app.onDesktop && shown() == n + 1)
            Island.shared.toggleDesktop(); try? await Task.sleep(for: .milliseconds(300)); check("vuelve al notch", !app.onDesktop && shown() == n)
            // Atajos: elegir otro, rechazar uno malo y que el nuevo funcione de verdad.
            let keys = Keys.shared; Main.delegate.shortcut()
            app.listening = true; app.show(.day); try? await Task.sleep(for: .milliseconds(700)); app.save.reminders = []
            let now = Day.shared.month, cal = Calendar.current
            await click(302, 65); check("mes siguiente", Day.shared.month == cal.date(byAdding: .month, value: 1, to: now)!)
            await click(127, 154); let chosen = Day.shared.picked; check("elegir un día", chosen == MonthGrid.days(Day.shared.month)[9])
            await click(450, 326); await keysIn("dentista a las 17:30"); check("escribir en el día («\(Day.shared.draft)»)", Day.shared.draft == "dentista a las 17:30")
            await keysIn("\r"); check("Intro lo apunta en ese día", app.save.reminders.first.map { $0.text == "Dentista" && $0.date == cal.date(bySettingHour: 17, minute: 30, second: 0, of: chosen) } == true && Day.shared.draft.isEmpty)
            await click(243, 65); check("volver a hoy", cal.isDateInToday(Day.shared.picked) && Day.shared.month == now)
            app.save.reminders = []
            var one = AgentSession(id: "q1", agent: "Claude Code", project: "tienda", cwd: "/tmp", state: .done), two = one; one.last = "Listo"; two = AgentSession(id: "q2", agent: "Claude Code", project: "blog", cwd: "/tmp", state: .done)
            agents.sessions = [one, two]; app.show(.agents); try? await Task.sleep(for: .milliseconds(900))
            await click(603, 64); check("la equis quita esa sesión y deja la otra", agents.shown.map(\.id) == ["q2"])
            app.close(); app.listening = false; try? await Task.sleep(for: .milliseconds(500)); agents.sessions = []
            // Buscar en las sesiones, palabras del dictado y resumen del día, con teclado y ratón.
            let mem = Memory.shared; var went: URL?; mem.launch = { went = $0; return true }
            let root = Projects.root.appendingPathComponent("-x-tienda"); try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let sid = "0f8fad5b-d9cb-469f-a165-70867728950e", stamp = Date().formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            try? "{\"cwd\":\"/x/tienda\",\"entrypoint\":\"claude-desktop\",\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"cuánto cuesta el envío\"},\"timestamp\":\"\(stamp)\"}\n{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"El envío cuesta 4,95 €\"}]},\"timestamp\":\"\(stamp)\"}\n".write(to: root.appendingPathComponent(sid + ".jsonl"), atomically: true, encoding: .utf8)
            app.listening = true; app.show(.agents); mem.show(); try? await Task.sleep(for: .milliseconds(900))
            check("abre el buscador con tus sesiones", mem.pasts.map(\.id) == [sid] && mem.hits.count == 1)
            await keysIn("envio"); try? await Task.sleep(for: .milliseconds(300)); check("buscar escribiendo («\(mem.query)»)", mem.query == "envio" && mem.hits.first?.snippet.contains("envío") == true)
            await click(300, 112); check("abrir un resultado", mem.picked?.id == sid); try? await Task.sleep(for: .milliseconds(400))
            await click(565, 66); check("seguir la sesión en Claude", (went?.absoluteString == "claude://resume?session=\(sid)" || NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") == nil) && !app.open)
            app.toast = nil; app.listening = true; mem.query = ""
            app.save.words = []; app.show(.voice); WordBook.shared.open = true; try? await Task.sleep(for: .milliseconds(700))
            await click(420, 96); await keysIn("calix"); await click(420, 134); await keysIn("Kayx"); check("escribir una palabra («\(WordBook.shared.say)» → «\(WordBook.shared.write)»)", WordBook.shared.say == "calix" && WordBook.shared.write == "Kayx")
            await keysIn("\r"); check("Intro la guarda", app.save.words.map(\.write) == ["Kayx"] && WordBook.shared.say.isEmpty); WordBook.shared.open = false; app.save.words = []
            Morning.shared.show(); try? await Task.sleep(for: .milliseconds(1100)); check("tu día se abre con lo que hizo Claude", app.tab == .home && Morning.shared.open && Morning.shared.brief.work.map(\.id) == [sid])
            await click(23, 19); check("Inicio cierra el resumen", !Morning.shared.open && app.tab == .home)
            Speaker.shared.dry = true; app.close(); app.toast = nil; try? await Task.sleep(for: .milliseconds(300))
            Ear.shared.perform("recuérdame regar en veinte minutos"); check("de viva voz: apunta y contesta", app.save.reminders.last?.text == "Regar" && app.toast != nil && Speaker.shared.last.hasPrefix("Apuntado: Regar"))
            app.save.reminders = []; app.toast = nil; Ear.shared.release()
            func type(_ code: Int, _ f: NSEvent.ModifierFlags) async {
                if let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: f, timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: "x", charactersIgnoringModifiers: "x", isARepeat: false, keyCode: UInt16(code)) { NSApp.postEvent(e, atStart: false) }
                try? await Task.sleep(for: .milliseconds(150))
            }
            keys.record(.chat); await type(kVK_ANSI_K, [.control, .option]); check("elige un atajo nuevo (\(keys.label(.chat)))", keys.label(.chat) == "⌃⌥K" && keys.recording == nil)
            keys.record(.chat); await type(kVK_ANSI_C, .command); check("rechaza ⌘C y lo explica", keys.label(.chat) == "⌃⌥K" && keys.problem != nil && keys.recording == .chat)
            await type(kVK_ANSI_D, [.control, .option]); check("rechaza el del dictado", keys.label(.chat) == "⌃⌥K" && keys.problem != nil)
            await type(kVK_Escape, []); check("Esc cancela", keys.recording == nil && keys.label(.chat) == "⌃⌥K")
            keys.record(.voice); await type(kVK_Delete, []); check("⌫ lo deja sin atajo", keys.combo(.voice) == nil && keys.label(.voice) == "Ninguno")
            keys.reset(); check("volver a los de siempre", keys.label(.chat) == "⌃⌥N" && keys.label(.voice) == "⌃⌥D")
            app.close(); try? await Task.sleep(for: .milliseconds(300)); app.listening = true
            var ev: EventRef?; CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &ev)
            var hk = EventHotKeyID(signature: 0x4E4F5821, id: 1)
            if let ev { SetEventParameter(ev, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &hk); SendEventToEventTarget(ev, GetApplicationEventTarget()) }
            try? await Task.sleep(for: .milliseconds(200)); check("el atajo abre el chat", app.open && app.tab == .chat)
            app.listening = false
            app.close(); try? await Task.sleep(for: .milliseconds(400)); check("se cierra y suelta el teclado", !app.open && !panel.isKeyWindow)
            // Leer en voz alta (de verdad, sin volumen) no deja el notch abierto para siempre.
            let voice = Speaker.shared; voice.dry = false; voice.quiet = true
            app.show(.home, focus: false); voice.say("Hola."); check("mientras habla, consta y no se cierra", voice.on && app.open)
            var waited = 0.0; while voice.on, waited < 9 { try? await Task.sleep(for: .milliseconds(100)); waited += 0.1 }
            check("al terminar deja de constar como hablando (\(String(format: "%.1f", waited)) s)", !voice.on)
            try? await Task.sleep(for: .milliseconds(1200)); check("y el notch vuelve a cerrarse solo", !app.open)
            app.listening = true; app.show(.home, focus: false); voice.say("Uno, dos, tres, cuatro, cinco, seis, siete, ocho."); try? await Task.sleep(for: .milliseconds(400)); voice.stop(); check("callarlo a medias", !voice.on)
            voice.say("Primera frase, bastante larga para que no termine."); try? await Task.sleep(for: .milliseconds(300)); voice.say("Otra."); try? await Task.sleep(for: .milliseconds(300)); check("una frase que pisa a otra sigue constando", voice.on)
            waited = 0; while voice.on, waited < 9 { try? await Task.sleep(for: .milliseconds(100)); waited += 0.1 }; check("y también termina", !voice.on)
            voice.dry = true; app.close(); try? await Task.sleep(for: .milliseconds(400))
            // Sobre algo a pantalla completa (un juego): abrir y pulsar botones no le quita el teclado; pulsar donde se escribe, sí.
            let isl = Island.shared, game = NSWindow(contentRect: CGRect(x: 140, y: 40, width: 80, height: 40), styleMask: .titled, backing: .buffered, defer: false); game.isReleasedWhenClosed = false; game.title = "juego"; game.makeKeyAndOrderFront(nil)
            isl.fullScreenOverride = true; app.listening = false; app.tab = .cave
            isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3); try? await Task.sleep(for: .milliseconds(500))
            await click(320, 8); check("a pantalla completa, un clic en el notch lo abre sin quitar el teclado (abierto \(app.open), Nox con teclado \(panel.isKeyWindow), solo si hace falta \(panel.becomesKeyOnlyIfNeeded), lo tiene \(NSApp.keyWindow?.title ?? "nadie"))", app.open && !panel.isKeyWindow)
            app.listening = true; isl.fakeMouse = CGPoint(x: 300, y: 200)
            await click(23 + 31, 19); check("los botones funcionan y tampoco lo quitan (pestaña \(app.tab), Nox con teclado \(panel.isKeyWindow))", app.tab == Tab.left[1] && !panel.isKeyWindow)
            app.tab = .chat; try? await Task.sleep(for: .milliseconds(700))
            func field(_ v: NSView) -> NSView? { v is NSTextField && (v as? NSTextField)?.isEditable == true ? v : v.subviews.lazy.compactMap { field($0) }.first }
            if let f = panel.contentView.flatMap({ field($0) }) {
                let c = f.convert(CGPoint(x: f.bounds.midX, y: f.bounds.midY), to: nil)
                await click(c.x - left, Island.panelSize.height - c.y); check("pulsar donde se escribe sí se queda el teclado", panel.isKeyWindow)
                await keysIn("hola"); check("y se puede escribir («\(Chat.shared.draft)»)", Chat.shared.draft == "hola"); Chat.shared.draft = ""
            } else { check("encontrar el campo del chat", false) }
            game.makeKeyAndOrderFront(nil); try? await Task.sleep(for: .milliseconds(200)); app.show(.chat, focus: true); try? await Task.sleep(for: .milliseconds(200)); check("el atajo del chat se lo queda siempre", panel.isKeyWindow)
            isl.fullScreenOverride = false; game.makeKeyAndOrderFront(nil); app.close(); try? await Task.sleep(for: .milliseconds(300))
            isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3); try? await Task.sleep(for: .milliseconds(500)); await click(320, 8); check("sin pantalla completa, el clic se queda el teclado como siempre (abierto \(app.open), con teclado \(panel.isKeyWindow))", app.open && panel.isKeyWindow)
            isl.fakeMouse = CGPoint(x: 300, y: 200); game.close(); app.listening = false; app.close(); try? await Task.sleep(for: .milliseconds(400))
            app.save.focusEnd = nil; app.toast = nil; app.peek = false; try? await Task.sleep(for: .milliseconds(100))
            check("se esconde cuando no pasa nada", Island.shared.stage == .hidden || app.peek)
            app.save.hideIdle = false; check("se puede dejar siempre visible", Island.shared.stage == .closed)
            // Sin notch: la pestaña está a la vista, y un clic de verdad en ella lo abre.
            let trueNotch = (app.hasNotch, app.notch)
            app.save.hideIdle = true; app.save.flat = "tab"; app.hasNotch = false; app.notch = CGSize(width: 180, height: 24); try? await Task.sleep(for: .milliseconds(600))
            check("sin notch queda una pestaña a la vista", Island.shared.stage == .tab || app.peek)
            isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3); try? await Task.sleep(for: .milliseconds(500)); check("sin notch: al subir el cursor se asoma", app.peek && Island.shared.stage == .closed)
            await click(320, 8); check("sin notch: un clic lo abre", app.open)
            isl.fakeMouse = CGPoint(x: 300, y: 200); app.close(); try? await Task.sleep(for: .milliseconds(700)); check("sin notch: al alejarse vuelve a la pestaña", Island.shared.stage == .tab)
            (app.hasNotch, app.notch) = trueNotch; app.save.hideIdle = false; try? await Task.sleep(for: .milliseconds(300))
            // La bienvenida: se queda abierta aunque el ratón esté lejos y sus botones responden a clics de verdad.
            let wel = Welcome.shared
            app.save.welcomed = false; wel.start(); try? await Task.sleep(for: .milliseconds(1100))
            check("la bienvenida se abre sola y aguanta con el ratón lejos", app.open && wel.open && Island.shared.stage == .open)
            await click(576, 301); check("bienvenida: Siguiente", wel.step == 1)
            await click(498, 301); check("bienvenida: Atrás", wel.step == 0)
            for _ in 0..<(Welcome.steps - 1) { await click(576, 301) }; check("bienvenida: llega al último paso", wel.step == Welcome.steps - 1 && wel.open)
            await click(579, 301); check("bienvenida: Empezar la cierra y ya no vuelve", !wel.open && app.save.welcomed)
            app.save.welcomed = false; wel.start(); try? await Task.sleep(for: .milliseconds(700))
            await click(507, 301); check("bienvenida: Saltar", !wel.open && app.save.welcomed); app.close()
            print("nota  clics tuyos durante la prueba: \(Island.shared.strayClicks), y \(real) movimientos sobre la ventana"); print(bad == 0 ? "Todo bien" : "\(bad) fallos"); exit(bad == 0 ? 0 : 1)
        }
    }

    /// Enseña lo que suena durante unos segundos. Con «--control» también pausa, adelanta y salta.
    static func musictest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let m = Music.shared; m.start()
        func line() -> String { m.app == nil ? "nada" : "[\(m.app!)] \(m.title) · \(m.artist) · \(clock(m.position())) de \(clock(m.duration)) · \(m.playing ? "suena" : "en pausa") · carátula \(m.art == nil ? "no" : "sí")" }
        Task {
            try? await Task.sleep(for: .seconds(2.5)); print(line())
            if CommandLine.arguments.contains("--control") {
                for (name, act) in [("pausa", m.toggle), ("sigue", m.toggle), ("a la mitad", { m.seek(60) }), ("siguiente", m.next), ("anterior", m.previous)] as [(String, () -> Void)] { act(); try? await Task.sleep(for: .seconds(1.8)); print("\(name): \(line())") }
            }
            m.stop(); exit(0)
        }
    }
    /// Abre dos ventanas de Terminal, comprueba que se llega a cada una y las cierra. Lanzar con «open» para que el permiso sea de Nox.
    static func termtest() {
        guard let home = ProcessInfo.processInfo.environment["NOX_HOME"], let hook = Bundle.main.url(forAuxiliaryExecutable: "nox-hook") else { exit(2) }
        let agents = Agents.shared; NoxApp.shared.save.sound = false; agents.start()
        var log = ""; func note(_ s: String) { log += s + "\n"; try? log.write(toFile: home + "/termtest.txt", atomically: true, encoding: .utf8) }
        let front = "tell application id \"com.apple.Terminal\" to return tty of selected tab of front window"
        func ask(_ s: String) async -> String? { await withCheckedContinuation { c in Script.run(s) { c.resume(returning: $0) } } }
        Task {
            for n in ["A", "B"] {
                let f = home + "/prueba-\(n).command"
                try? "#!/bin/zsh\nexport NOX_HOME='\(home)'\nprint -r -- '{\"session_id\":\"\(n)\",\"cwd\":\"/tmp\",\"hook_event_name\":\"SessionStart\"}' | '\(hook.path)'\necho 'Prueba de Nox: se cierra sola'\nsleep 90\n".write(toFile: f, atomically: true, encoding: .utf8)
                chmod(f, 0o700)
                try? await NSWorkspace.shared.open([URL(fileURLWithPath: f)], withApplicationAt: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"), configuration: NSWorkspace.OpenConfiguration())
                for _ in 0..<60 where !agents.sessions.contains(where: { $0.id == n }) { try? await Task.sleep(for: .milliseconds(200)) }
            }
            let s = ["A", "B"].compactMap { n in agents.sessions.first { $0.id == n } }
            for x in s { note("sesión \(x.id): \(x.place.app) \(x.place.tty)") }
            guard s.count == 2, s[0].place.tty != s[1].place.tty else { note("FALLA no llegan las dos sesiones"); exit(1) }
            for x in [s[0], s[1], s[0]] {
                let ok = await withCheckedContinuation { c in Jump.go(x.place) { c.resume(returning: $0) } }
                try? await Task.sleep(for: .milliseconds(500))
                let now = await ask(front)
                note((ok && now == x.place.tty ? "bien  " : "FALLA ") + "ir a \(x.id): delante \(now ?? "sin permiso")")
            }
            var gone = TermPlace(); gone.app = "com.apple.Terminal"; gone.tty = "/dev/ttys999999"
            let ok = await withCheckedContinuation { c in Jump.go(gone) { c.resume(returning: $0) } }
            note((ok ? "FALLA " : "bien  ") + "una pestaña que ya no existe no engaña")
            for x in s { _ = await ask("tell application id \"com.apple.Terminal\" to close (every window whose tty of selected tab is \"\(x.place.tty)\") saving no") }
            note("fin"); agents.server.stop(); exit(0)
        }
    }
    /// Nox entero con un Claude Code de verdad (lo lanza la prueba): conecta los hooks en un archivo aparte y conversa con él.
    static func talktest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        setvbuf(stdout, nil, _IOLBF, 0)
        let agents = Agents.shared; NoxApp.shared.save.sound = false; agents.start()
        do { try HookInstaller.install(.claude) } catch { print("FALLA conectar"); exit(1) }
        SettingsModel.shared.replies = HookInstaller.replies; print("listo")
        Task {
            @MainActor func wait(_ s: Double, _ f: @MainActor () -> Bool) async -> Bool { for _ in 0..<Int(s * 20) { if f() { return true }; try? await Task.sleep(for: .milliseconds(50)) }; return f() }
            func check(_ n: String, _ ok: Bool) { print((ok ? "bien  " : "FALLA ") + n); if !ok { exit(1) } }
            check("aparece la sesión, y es de alguien, no de un script", await wait(20) { agents.sessions.first?.live == true })
            let id = agents.sessions[0].id
            check("se puede escribir mientras trabaja", await wait(5) { agents.sessions.first.map(agents.canReply) == true })
            agents.drafts[id] = "Crea con Write el archivo uno.txt con el texto: murciélago ñ"; agents.say(id)
            check("espera en cola", agents.queued[id] != nil)
            check("al acabar, Claude recibe el mensaje", await wait(20) { agents.queued.isEmpty })
            check("y termina ese turno", await wait(25) { agents.sessions.first?.state == .done && agents.ears[id] != nil })
            for (n, text) in [(2, "Crea con Write el archivo dos.txt con el texto: dos"), (3, "Ejecuta con Bash exactamente: python3 -c \"open('tres.txt','w').write('tres')\"")] {
                agents.drafts[id] = text; agents.say(id); check("mensaje \(n) enviado con la sesión parada", agents.queued.isEmpty && agents.sessions.first?.state == .thinking)
                if n == 3 {
                    let asked = await wait(20) { !agents.asks.isEmpty || agents.sessions.first?.state == .done }
                    let card = agents.asks.first; print("nota  permiso: " + (asked && card != nil ? "lo pide en el notch («\(card!.code)»)" : "sin tarjeta"))
                    if let a = card { agents.answer(a, "allow") }
                }
                check("mensaje \(n) atendido", await wait(25) { agents.sessions.first?.state == .done && agents.ears[id] != nil })
                if n == 3 { check("se ve el código que ha escrito el comando", agents.sessions[0].changes.contains { $0.name == "tres.txt" && $0.plus == 1 && $0.lines.first?.text == "tres" }) }
            }
            print("fin"); try? await Task.sleep(for: .seconds(12)); print("escuchas al final: \(agents.ears.count)"); exit(0)
        }
    }

    /// Consumo medio de la app en una situación fija: --consumo musica|agente|escondido|abierto [segundos].
    static func usage(_ args: [String]) {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let app = NoxApp.shared, m = Music.shared, scene = args.first ?? "musica", secs = args.count > 1 ? Double(args[1]) ?? 8 : 8
        app.save.sound = false; app.save.welcomed = true; app.flash = nil
        switch scene {
        case "musica": m.app = "com.apple.Music"; m.title = "Luna de papel"; m.duration = 214; m.playing = true
        case "agente": Agents.shared.sessions = [AgentSession(id: "a", agent: "Claude Code", project: "p", cwd: "/tmp", state: .working)]
        case "abierto": app.listening = true; app.tab = .home; app.open = true
        default: break
        }
        Island.shared.fakeMouse = CGPoint(x: 300, y: 200); Island.shared.start()
        func cpu() -> Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
        /// Fotos de la ventana real: en vivo (antes) y en bucle (después), para ver que no cambia nada a la vista.
        func photos(_ tag: String) async {
            guard let dir = ProcessInfo.processInfo.environment["NOX_FOTOS"], let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return }
            typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
            let shot = unsafeBitCast(sym, to: Shot.self)
            for i in 0..<6 {
                if let c = shot(.null, 8, UInt32(Island.shared.panel.windowNumber), 1)?.takeRetainedValue(), let k = c.cropping(to: CGRect(x: c.width / 2 - 320, y: 0, width: 640, height: 90)) {
                    try? NSBitmapImageRep(cgImage: k).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(tag)-\(i).png"))
                }
                try? await Task.sleep(for: .milliseconds(130))
            }
        }
        Task {
            try? await Task.sleep(for: .seconds(1)); await photos("vivo"); defer { exit(0) }
            try? await Task.sleep(for: .seconds(6)); await photos("bucle"); let a = cpu(), t = Date(); try? await Task.sleep(for: .seconds(secs))
            print("\(scene): \(String(format: "%.1f", (cpu() - a) / Date().timeIntervalSince(t) * 100)) % (\(Island.shared.stage))")
        }
    }
    static func githubtest() {
        let g = GitHub.shared; g.refresh()
        Task { for _ in 0..<150 where g.loading { try? await Task.sleep(for: .milliseconds(100)) }; print("tuyas \(g.mine.count), por revisar \(g.review.count) \(g.problem)"); exit(g.problem.isEmpty ? 0 : 1) }
    }
    /// Transcribe un archivo de audio con el mismo motor que el dictado.
    static func voicetest(_ path: String) {
        Task.detached {
            final class Out: @unchecked Sendable { var text = "", drafts = 0 }
            do {
                let f = try AVAudioFile(forReading: URL(fileURLWithPath: path)), s = Scribe(), out = Out(), t0 = Date()
                try await s.start { t, final in if final { out.text += t } else { out.drafts += 1 } }
                let ready = Date().timeIntervalSince(t0)
                while f.framePosition < f.length { let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: 2048)!; try f.read(into: b); s.feed(b) }
                await s.finish()
                print("listo en \(String(format: "%.2f", ready)) s, \(out.drafts) borradores, total \(String(format: "%.2f", Date().timeIntervalSince(t0))) s\n«\(out.text)»"); exit(out.text.isEmpty ? 1 : 0)
            } catch { print("FALLA \(error.localizedDescription)"); exit(1) }
        }
    }

    /// Pasa audios por el oído de verdad, a tres veces su velocidad, y dice qué ha entendido y qué haría.
    static func eartest(_ files: [String]) {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let app = NoxApp.shared, ear = Ear.shared; app.save.sound = false; Speaker.shared.dry = true; app.save.welcomed = true
        let pace = ProcessInfo.processInfo.environment["NOX_RITMO"] == "1" ? 63 : 21
        Task {
            func cpu() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
            let f = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
            @MainActor func quiet(_ s: Double) async {
                for _ in 0..<Int(s / 0.064) {
                    let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 1024)!; b.frameLength = 1024
                    for i in 0..<1024 { b.floatChannelData![0][i] = .random(in: -0.0012...0.0012) }
                    ear.hearing.feed(b); try? await Task.sleep(for: .milliseconds(pace))
                }
            }
            for p in files {
                guard let file = try? AVAudioFile(forReading: URL(fileURLWithPath: p)), let c = AVAudioConverter(from: file.processingFormat, to: f) else { print("no leo \(p)"); continue }
                app.toast = nil; app.close(); Chat.shared.clear()
                await quiet(1); let was = ear.missed; var woke = false, most = "", first: Double?, acted: Double?, over = Date()
                let t0 = Date(); @MainActor func look() { if ear.awake { woke = true; if first == nil { first = Date().timeIntervalSince(t0) } } else if woke, acted == nil { acted = Date().timeIntervalSince(over) }; if ear.command.count > most.count { most = ear.command } }
                let all = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!; try? file.read(into: all)
                let out = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(Double(file.length) * 16000 / file.processingFormat.sampleRate) + 64)!
                var given = false; c.convert(to: out, error: nil) { _, s in if given { s.pointee = .endOfStream; return nil }; given = true; s.pointee = .haveData; return all }
                var at = 0
                while at < Int(out.frameLength) {
                    let n = min(1024, Int(out.frameLength) - at), b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 1024)!; b.frameLength = AVAudioFrameCount(n)
                    for i in 0..<n { b.floatChannelData![0][i] = out.floatChannelData![0][at + i] + .random(in: -0.0012...0.0012) }
                    ear.hearing.feed(b); at += n; try? await Task.sleep(for: .milliseconds(pace)); look()
                }
                over = Date(); for _ in 0..<25 { await quiet(0.13); look() }
                print("\((p as NSString).lastPathComponent): \(woke ? "despierta" : "nada") orden«\(most)» aviso«\(app.toast?.text ?? "")» chat«\(Chat.shared.messages.first?.text ?? "")» oído«\(ear.missed == was ? "" : ear.missed)»" + (first.map { String(format: " despierta a los %.1f s, actúa %.1f s después de callar", $0, acted ?? -1) } ?? ""))
                Chat.shared.stop(); ear.rest()
            }
            let a = cpu(), t = Date(); await quiet(12); print(String(format: "callado: %.2f %% de CPU a velocidad normal", (cpu() - a) / Date().timeIntervalSince(t) * 100 / 3))
            exit(0)
        }
    }
    /// Sobre una app de verdad a pantalla completa (la abre la prueba): qué pasa con el teclado al abrir, pulsar, escribir y cerrar.
    static func fulltest() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let app = NoxApp.shared, isl = Island.shared, t0 = Date(); app.save.sound = false; app.save.welcomed = true; app.save.openOnHover = true; app.save.haptics = false; app.save.morning = false; Speaker.shared.dry = true
        setvbuf(stdout, nil, _IONBF, 0)
        let p = isl.panel, left = (Island.panelSize.width - 640) / 2
        func log(_ s: String) {
            print(String(format: "%5.1f s  %@: fase=\(isl.stage) Nox con teclado=\(p.isKeyWindow) pantalla completa=\(isl.overFullScreen) [\(isl.fullScreenWhy)] delante=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")", Date().timeIntervalSince(t0), s))
        }
        func click(_ x: CGFloat, _ y: CGFloat) async {
            let at = CGPoint(x: left + x, y: Island.panelSize.height - y)
            for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let e = NSEvent.mouseEvent(with: t, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: p.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { NSApp.sendEvent(e) }
                try? await Task.sleep(for: .milliseconds(40))
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        func field(_ v: NSView) -> NSView? { v is NSTextField && (v as? NSTextField)?.isEditable == true ? v : v.subviews.lazy.compactMap { field($0) }.first }
        let away = CGPoint(x: 300, y: 200); isl.fakeMouse = away; isl.start()
        Task {
            // Al lanzarla desde la terminal la prueba se queda el teclado: se devuelve antes de empezar.
            try? await Task.sleep(for: .seconds(1.6)); isl.unfocus(); NSApp.deactivate(); try? await Task.sleep(for: .seconds(0.9)); log("1 antes")
            isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3); try? await Task.sleep(for: .seconds(1.0)); log("2 abierto al pasar el cursor")
            await click(23 + 31 * 4, 19); log("3 tras pulsar una pestaña (\(app.tab))")
            isl.fakeMouse = away; try? await Task.sleep(for: .seconds(0.9)); app.save.openOnHover = false
            isl.fakeMouse = CGPoint(x: isl.rect.midX, y: isl.rect.maxY - 3); try? await Task.sleep(for: .seconds(0.5)); await click(320, 8); log("4 abierto con un clic en el notch")
            app.tab = .chat; try? await Task.sleep(for: .seconds(0.7))
            if let f = p.contentView.flatMap({ field($0) }) { let c = f.convert(CGPoint(x: f.bounds.midX, y: f.bounds.midY), to: nil); await click(c.x - left, Island.panelSize.height - c.y); log("5 tras pulsar donde se escribe") } else { log("5 no encuentro el campo del chat") }
            isl.fakeMouse = away; app.close(); try? await Task.sleep(for: .seconds(0.8)); log("6 cerrado")
            exit(0)
        }
    }
    /// Con Claude de verdad y datos inventados: responder sobre sesiones, contar el día y pulir un dictado.
    static func claudetest() {
        Task {
            func p(_ id: String, _ t: String, _ says: [String]) -> Past { var x = Past(id: id); x.title = t; x.titleKey = History.key(t); x.date = Date().addingTimeInterval(-3 * 86400); x.turns = says.enumerated().map { Spoke(mine: $0.offset % 2 == 0, text: $0.element, date: x.date, key: History.key($0.element)) }; return x }
            let m = Memory.shared; m.pasts = [p("a", "Gastos de envío", ["¿Cuánto cobramos de envío a Canarias?", "A Canarias son 9,90 €, porque la tarifa del transportista es otra."]), p("b", "Portada", ["pon la portada en coral", "Hecho."])]
            m.query = "¿cuánto cobramos de envío a Canarias?"
            func at(_ h: Double) -> Date { Calendar.current.startOfDay(for: Date()).addingTimeInterval(h * 3600) }
            Morning.shared.brief = Brief(events: [DayEvent(id: "1", title: "Reunión de equipo", start: at(10), end: at(11), allDay: false, link: nil, color: .blue), DayEvent(id: "2", title: "Dentista", start: at(10.5), end: at(11.5), allDay: false, link: nil, color: .blue)], mail: [Letter(id: 1, subject: "Necesito el presupuesto hoy", sender: "Ana <a@b.c>", date: 0, read: false)], work: [Work(id: "a", title: "Buscador de la tienda", folder: "tienda", asks: 3, last: "Quedan 2 pruebas en rojo por arreglar.", date: Date())])
            let words = [Swap(say: "cálix", write: "Kayx"), Swap(say: "mi correo", write: "yo@ejemplo.com")]
            async let nice = Dictation.polish("eh hola soy cálix esto escríbeme a mi correo o sea cuando puedas vale", words)
            try? await Task.sleep(for: .milliseconds(400)); m.ask(); Morning.shared.tell()
            print("pulido: \(await nice ?? "nada")")
            while m.asking || Morning.shared.telling { try? await Task.sleep(for: .milliseconds(200)) }
            print("sesiones: \(m.answer)\ndía: \(Morning.shared.story)\notra app con el micro: \(Ear.micInUse()), micro elegido: \(RoomMic.device()?.localizedName ?? "ninguno")"); exit(0)
        }
    }
    /// Con Claude de verdad: traducir un dictado y convertir otro en prompt, con una palabra guardada por medio.
    static func reworktest() {
        Task {
            let words = [Swap(say: "cálix", write: "Kayx")]
            async let en = Dictation.rework("eh hola soy cálix mañana no puedo ir a la reunión o sea la pasamos al jueves vale", words, style: "traducir", into: "en")
            async let pr = Dictation.rework("a ver quiero que en la tienda el botón de pagar esté desactivado si el carrito está vacío y eh que salga un aviso y que tenga pruebas", words, style: "prompt", into: "en")
            print("traducido: \(await en ?? "nada")\nprompt: \(await pr ?? "nada")"); exit(0)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(60)); exit(4)
    }
    /// Cuánto tarda y ocupa leer tus sesiones. Solo cifras.
    static func memorytest() {
        Task {
            func mb() -> Double { var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4); _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }; return Double(i.phys_footprint) / 1e6 }
            let m0 = mb(), t = Date(), all = await Shelf.shared.load(), a = Date().timeIntervalSince(t), t2 = Date(); _ = await Shelf.shared.load(); let b = Date().timeIntervalSince(t2)
            let t3 = Date(), hits = History.find("notch mascota animaciones", in: all), c = Date().timeIntervalSince(t3)
            print(String(format: "%d sesiones, %d mensajes en %.2f s; repetir %.3f s; buscar %.1f ms, %d resultados; memoria +%.0f MB", all.count, all.reduce(0) { $0 + $1.turns.count }, a, b, c * 1000, hits.count, mb() - m0))
            print("sin título: \(all.filter { $0.title.isEmpty }.count), con etiquetas: \(all.flatMap(\.turns).filter { $0.mine && $0.text.contains("<system-reminder") }.count), apps: \(Dictionary(grouping: all, by: \.app).mapValues(\.count))"); exit(0)
        }
    }

    /// Anota cada segundo el estado y el procesador que gasta la app normal.
    static func cost() {
        func cpu() -> Double { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
        Task {
            var last = cpu()
            while true {
                try? await Task.sleep(for: .seconds(1)); let c = cpu(), a = NoxApp.shared
                print("\(Island.shared.stage) asoma=\(a.peek) aviso=\(a.toast?.title ?? "no") activo=\(a.active) cursor=\(Int(NSScreen.screens[0].frame.maxY - NSEvent.mouseLocation.y)) \(String(format: "%.1f", (c - last) * 100)) %"); fflush(stdout); last = c
            }
        }
    }

    /// ¿Se puede devolver el teclado sin quitar la ventana de la pantalla?
    static func focustest() {
        let w = Island.shared.panel; setvbuf(stdout, nil, _IONBF, 0)
        w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.setFrame(CGRect(x: 40, y: 80, width: 60, height: 40), display: true)
        func keys() -> String {
            guard AXIsProcessTrusted() else { return "sin permiso para verlo" }
            var v: CFTypeRef?
            guard AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute as CFString, &v) == .success, let v else { return "nadie" }
            var pid: pid_t = 0; AXUIElementGetPid(v as! AXUIElement, &pid)
            return pid == getpid() ? "NOX" : NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "\(pid)"
        }
        func state() -> String { "panel con teclado \(w.isKeyWindow), activa \(NSApp.isActive), el teclado lo tiene \(keys())" }
        Task {
            w.orderFrontRegardless(); try? await Task.sleep(for: .milliseconds(300)); print("al empezar: \(state())")
            let before = NSWorkspace.shared.frontmostApplication
            for (name, act) in [("deactivate", { NSApp.deactivate() }), ("ceder a la anterior", { if let before { NSApp.yieldActivation(to: before); before.activate() } }), ("quitar y poner", { w.orderOut(nil); w.orderFrontRegardless() })] as [(String, () -> Void)] {
                w.makeKeyAndOrderFront(nil); try? await Task.sleep(for: .milliseconds(400)); print("  con el panel: \(state())")
                act(); try? await Task.sleep(for: .milliseconds(400))
                print("\(name): \(state()), visible \(w.isVisible)")
            }
            exit(0)
        }
    }

    /// Graba las transiciones a velocidad real y mide los fotogramas, para revisar que nada salta.
    static func film(_ dir: String) {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let out = URL(fileURLWithPath: dir), app = NoxApp.shared
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        Island.shared.fullScreenOverride = false   // que no dependa de lo que tengas delante
        Island.shared.place(); app.save.sound = false; app.save.hideIdle = true; app.save.xp = 760; app.tab = .home; app.open = false
        let last = Tab.allCases.first { "\($0)" == ProcessInfo.processInfo.environment["NOX_FILM_TAB"] } ?? .music
        let host = NSHostingView(rootView: IslandView().background(hex(0x5B4A86)))
        // La ventana de verdad, fuera del notch, para grabar también lo que pasa al soltar el teclado.
        let w = Island.shared.panel, real = CommandLine.arguments.contains("--foco")
        w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.setFrame(CGRect(origin: CGPoint(x: 40, y: 80), size: Island.panelSize), display: true)
        w.contentView = host; w.level = .floating; w.ignoresMouseEvents = true; w.orderFrontRegardless()
        // Una app puede fotografiar sus propias ventanas sin permisos.
        typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { print("sin captura"); exit(2) }
        let shot = unsafeBitCast(sym, to: Shot.self), id = UInt32(w.windowNumber), beat = Beat()
        let link = host.displayLink(target: beat, selector: #selector(Beat.tick(_:))); link.add(to: .main, forMode: .common)
        let capture = !CommandLine.arguments.contains("--medir"), fine = CommandLine.arguments.contains("--fino")
        Task {
            Island.shared.warm(); try? await Task.sleep(for: .milliseconds(700))
            for (name, act) in [("1-asoma", { app.peek = true }), ("2-abre", { if real { app.show(.home) } else { app.open = true } }), ("3-chat", { app.tab = .chat }), ("4-cueva", { app.tab = .cave }), ("5-inicio", { app.tab = .home }), ("6-ultima", { app.tab = last }), ("7-cierra", { if real { print("con teclado: \(w.isKeyWindow)"); app.close() } else { app.open = false; app.peek = false } }),
                ("8-aviso", { app.toast = Toast(title: "Reunión de diseño", text: "Empieza en 5 min", mood: .alert, button: "Entrar", seconds: 60) }), ("9-aviso-fuera", { app.toast = nil }),
                ("10-suena", { let m = Music.shared; m.app = "com.apple.Music"; m.title = "Luna de papel"; m.artist = "Los Murciélagos"; m.duration = 214; m.playing = true }),
                ("11-abre-con-musica", { if real { app.show(.home) } else { app.open = true } }), ("12-cierra-a-pastilla", { if real { app.close() } else { app.open = false } }),
                ("13-calla", { Music.shared.playing = false })] as [(String, () -> Void)] {
                beat.gaps = []; act(); let t0 = Date(); var frames: [(Int, CGImage)] = []
                // Segunda mirada, sin pasar por el sistema de capturas: la altura de la silueta tal como la dibuja la propia app.
                let twice = ProcessInfo.processInfo.environment["NOX_FILM_DOBLE"] != nil; var inner = "  interno:"
                while Date().timeIntervalSince(t0) < (ProcessInfo.processInfo.environment["NOX_FILM_LONG"] != nil ? 1.6 : 0.62) {
                    try? await Task.sleep(for: .milliseconds(fine ? 9 : capture ? 45 : 100))
                    if capture, let i = shot(.null, 8, id, 1 << 4)?.takeRetainedValue() { frames.append((Int(Date().timeIntervalSince(t0) * 1000), i)) }
                    if twice, let r = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                        host.cacheDisplay(in: host.bounds, to: r)
                        var h = 0
                        while h < r.pixelsHigh, let c = r.colorAt(x: r.pixelsWide / 2, y: h), c.redComponent + c.greenComponent + c.blueComponent < 0.5 { h += 1 }
                        inner += " \(Int(Date().timeIntervalSince(t0) * 1000)):\(Int(CGFloat(h) * host.bounds.width / CGFloat(r.pixelsWide)))"
                    }
                }
                let g = beat.gaps
                print("\(name): \(g.count) fotogramas, media \(String(format: "%.1f", g.reduce(0, +) / Double(max(1, g.count)))) ms, peor \(String(format: "%.0f", g.max() ?? 0)) ms, por encima de 34 ms: \(g.filter { $0 > 34 }.count)")
                if fine {
                    // Ancho y alto de la silueta en cada fotograma: debe cambiar sin saltos ni parones.
                    var line = "  ancho×alto:", light = "  brillo:"
                    for (ms, i) in frames {
                        let r = NSBitmapImageRep(cgImage: i), k = CGFloat(r.pixelsWide) / Island.panelSize.width
                        func bg(_ x: Int, _ y: Int) -> Bool { guard let c = r.colorAt(x: x, y: y) else { return true }; return abs(c.redComponent - 0.357) + abs(c.greenComponent - 0.29) + abs(c.blueComponent - 0.525) < 0.12 }
                        var a = 0, b = r.pixelsWide - 1, h = 0
                        while a < b, bg(a, 4) { a += 1 }; while b > a, bg(b, 4) { b -= 1 }
                        while h < r.pixelsHigh, !bg(r.pixelsWide / 2, h) { h += 1 }
                        line += " \(ms):\(Int(CGFloat(b - a) / k))×\(Int(CGFloat(h) / k))"
                        // Brillo medio del contenido: en un fundido limpio cambia poco a poco; un parpadeo se ve como un pico.
                        var sum = 0.0, n = 0.0
                        for y in stride(from: 46, to: 330, by: 9) { for x in stride(from: 50, to: 670, by: 11) {
                            if let c = r.colorAt(x: Int(CGFloat(x) * k), y: Int(CGFloat(y) * k)), !bg(Int(CGFloat(x) * k), Int(CGFloat(y) * k)) { sum += c.redComponent + c.greenComponent + c.blueComponent }; n += 1
                        } }
                        light += " \(ms):\(Int(sum / n * 1000))"
                    }
                    print(line); print(light); if twice { print(inner) }
                }
                for (ms, i) in frames { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(String(format: "%@-%03d.png", name, ms))) }
                try? await Task.sleep(for: .milliseconds(400))
            }
            exit(0)
        }
    }
    final class Beat: NSObject {
        var gaps: [Double] = []
        private var last = 0.0
        @objc func tick(_ l: CADisplayLink) { let t = CACurrentMediaTime(); if last > 0 { gaps.append((t - last) * 1000) }; last = t }
    }
}
