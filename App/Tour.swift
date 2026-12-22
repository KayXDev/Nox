// Recorrido grabado (--tour): pasa por todas las pantallas con datos de ejemplo y lo guarda en un vídeo. Solo para desarrollo.
import SwiftUI
import AVFoundation

/// Con esto puesto, el calendario, el correo y GitHub no leen nada tuyo: solo se ve la muestra.
nonisolated(unsafe) var demoData = false

final class TourCaption: ObservableObject {
    static let shared = TourCaption()
    @Published var title = ""
    @Published var text = ""
}

/// El notch arriba, como en la pantalla, y debajo un rótulo que dice qué se está viendo.
struct TourStage: View {
    static let size = CGSize(width: 1024, height: 576)
    @ObservedObject var c = TourCaption.shared
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [hex(0x2C2B52), hex(0x5B4A86)], startPoint: .top, endPoint: .bottom)
            IslandView().frame(width: Island.panelSize.width, height: Island.panelSize.height)
            VStack(spacing: 5) {
                Text(c.title).font(.system(size: 24, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                Text(c.text).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.72))
            }
            .id(c.title).transition(.opacity)
            .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 22)
        }
        .frame(width: Self.size.width, height: Self.size.height).animation(.easeInOut(duration: 0.3), value: c.title)
    }
}

/// Graba una ventana propia en un vídeo, con el tiempo real de cada fotograma. No necesita permisos.
final class Reel: @unchecked Sendable {
    private typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    private let writer: AVAssetWriter, input: AVAssetWriterInput, adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let shot: Shot, id: UInt32, fps: Double, w: Int, h: Int
    private let t0 = CACurrentMediaTime(), done = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var running = true
    private var on: Bool { get { lock.lock(); defer { lock.unlock() }; return running } set { lock.lock(); running = newValue; lock.unlock() } }
    private(set) var frames = 0
    var now: Double { CACurrentMediaTime() - t0 }

    init?(window: UInt32, to url: URL, fps: Double = 30) {
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        shot = unsafeBitCast(sym, to: Shot.self); id = window; self.fps = fps
        guard let first = shot(.null, 8, window, 1 | 1 << 3)?.takeRetainedValue() else { return nil }
        w = first.width & ~1; h = first.height & ~1
        try? FileManager.default.removeItem(at: url)
        guard let wr = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return nil }
        writer = wr
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 40_000_000, AVVideoMaxKeyFrameIntervalKey: 30, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        ])
        input.expectsMediaDataInRealTime = true
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
        ])
        writer.add(input)
        guard writer.startWriting() else { return nil }
        writer.startSession(atSourceTime: .zero)
    }

    func start() {
        let t = Thread { [self] in
            let space = CGColorSpace(name: CGColorSpace.sRGB)!
            var n = 0
            while on {
                let wait = Double(n) / fps - now
                if wait > 0 { Thread.sleep(forTimeInterval: wait) }
                let at = now
                if input.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool, let img = shot(.null, 8, id, 1 | 1 << 3)?.takeRetainedValue() {
                    var made: CVPixelBuffer?
                    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
                    if let pb = made {
                        CVPixelBufferLockBaseAddress(pb, [])
                        if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: w, height: h, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: space,
                                               bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                            ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
                        }
                        CVPixelBufferUnlockBaseAddress(pb, [])
                        if adaptor.append(pb, withPresentationTime: CMTime(seconds: at, preferredTimescale: 600)) { frames += 1 }
                    }
                }
                n = max(n + 1, Int(now * fps))
            }
            input.markAsFinished()
            writer.finishWriting { self.done.signal() }
        }
        t.qualityOfService = .userInitiated; t.start()
    }
    /// Para y espera a que el archivo esté entero.
    func stop() { on = false; done.wait() }
}

extension Dev {
    static func tour(_ path: String) {
        let env = ProcessInfo.processInfo.environment
        guard let home = env["NOX_HOME"] else { print("Falta NOX_HOME"); exit(2) }
        demoData = true
        let app = NoxApp.shared, agents = Agents.shared, cap = TourCaption.shared, mac = MacInfo.shared
        Island.shared.fullScreenOverride = false; Island.shared.place()
        app.save.sound = false; app.save.hideIdle = true; app.save.player = true; app.save.xp = 760; app.save.habits = ["maker": 9]; app.save.items = Prize.all.prefix(9).map(\.id)
        app.save.reminders = [Reminder(text: "Llamar a Ana", date: Date().addingTimeInterval(5000))]
        app.save.skin = "coral"; app.save.outfit = "none"; app.tab = .home; app.open = false
        mac.refresh(); mac.hasBattery = true; mac.battery = 0.74; mac.charging = false; mac.cpu = 0.31
        Day.shared.refresh()

        // Casi fuera de la pantalla, para no taparte nada; con NOX_TOUR_POS=x,y se pone donde digas.
        let scr = NSScreen.main?.frame ?? .zero
        var origin = CGPoint(x: scr.maxX - 3, y: scr.minY + 60)
        if let p = env["NOX_TOUR_POS"]?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { origin = CGPoint(x: p[0], y: p[1]) }
        let host = NSHostingView(rootView: TourStage())
        let w = NSWindow(contentRect: CGRect(origin: origin, size: TourStage.size), styleMask: .borderless, backing: .buffered, defer: false)
        w.isOpaque = true; w.hasShadow = false; w.level = .floating; w.ignoresMouseEvents = true; w.contentView = host; w.orderFrontRegardless()

        func song(_ on: Bool) {
            let m = Music.shared
            m.app = on ? "com.apple.Music" : nil; m.title = on ? "Luna de papel" : ""; m.artist = on ? "Los Murciélagos" : ""; m.duration = on ? 214 : 0; m.tint = hex(0xF2806B); m.playing = on
            m.elapsed = on ? 73 : 0; m.stamp = Date()  // Solo la muestra: no toca lo que suene de verdad.
        }
        func at(_ h: Double) -> Date { Calendar.current.startOfDay(for: Date()).addingTimeInterval(h * 3600) }

        Task { @MainActor in
            @MainActor func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
            Island.shared.warm(); await wait(0.9)
            guard let reel = Reel(window: UInt32(w.windowNumber), to: URL(fileURLWithPath: path)) else { print("sin captura"); exit(2) }
            var marks: [String] = []
            func scene(_ name: String, _ title: String, _ text: String) { marks.append("\(name)\t\(String(format: "%.2f", reel.now))"); FileHandle.standardError.write(Data("\(marks.last!) \(reel.frames)\n".utf8)); cap.title = title; cap.text = text }
            @MainActor func type(_ s: String, _ put: @MainActor (String) -> Void) async { var t = ""; for ch in s { t.append(ch); put(t); await wait(0.045) } }
            reel.start()

            scene("hola", "Meet Nox", "A small bat that lives in your Mac's notch")
            await wait(1.5); app.peek = true; app.feel(.happy, 2); await wait(2.0)

            scene("abrir", "Click to open", "Your day and your Mac at a glance")
            app.open = true; await wait(3.0)

            scene("agentes", "Follow your coding agents", "Claude Code, Codex and Gemini CLI, step by step")
            var s = AgentSession(id: "a", agent: "Claude Code", project: "mi-tienda", cwd: "/tmp/mi-tienda", state: .working)
            s.steps = [Step(icon: "doc.text", text: "Lee carrito.ts")]; agents.sessions = [s]; await wait(1.2)
            s.steps.append(Step(icon: "pencil", text: "Edita carrito.ts", plus: 12, minus: 4)); s.plus = 12; s.minus = 4; agents.sessions = [s]; await wait(1.2)
            s.steps.append(Step(icon: "terminal", text: "Ejecuta las pruebas")); agents.sessions = [s]; await wait(1.5)

            scene("permiso", "Approve from the notch", "Permission requests wait for your answer")
            let link = Link(open("/dev/null", O_RDWR))
            var bash = Ask(session: "a", project: "mi-tienda", kind: .permission, title: "Claude Code quiere ejecutar un comando", link: link)
            bash.code = "npm run test -- --watch=false"; bash.rule = "Bash(npm run test:*)"
            var edit = Ask(session: "a", project: "mi-tienda", kind: .permission, title: "Claude Code quiere editar carrito.ts", link: link)
            edit.code = "/proyectos/mi-tienda/src/carrito.ts"; edit.removed = "const iva = 0.18"; edit.added = "const iva = 0.21\nconst envio = 4.95"
            agents.asks = [bash]; await wait(2.8)
            agents.asks = [edit]; await wait(2.8)
            agents.asks = []; app.feel(.happy, 1.5); await wait(1.0)

            scene("codigo", "Watch the code change", "Every line your agents add and remove, live")
            var c = Change(call: "1", path: "/proyectos/mi-tienda/src/carrito.ts", raw: Diff.patch([
                ["oldStart": 41, "newStart": 41, "lines": [" export function total(items: Item[]) {", "-  const iva = 0.18", "+  // El IVA general", "+  const iva = 0.21", "+  const envio = items.length > 3 ? 0 : 4.95", "   const base = suma(items)", "-  return base * (1 + iva)", "+  return base * (1 + iva) + envio", " }"]],
                ["oldStart": 88, "newStart": 90, "lines": [" test(\"total\", () => {", "-  expect(total([])).toBe(0)", "+  expect(total([])).toBe(4.95)", " })"]]]))
            c.state = .done; c.date = Date().addingTimeInterval(-60)
            s.changes = [c]; s.steps[1].change = c.id; agents.sessions = [s]; agents.picked = c.id; app.tab = .agents; await wait(3.4)
            // Un archivo nuevo, línea a línea, como cuando el agente lo va escribiendo.
            let file = ["export const gratis = 3", "export const peninsula = 4.95", "export const canarias = 9.90", "", "export function envio(items: Item[], zona: Zona) {", "  if (items.length > gratis) return 0", "  return zona === \"canarias\" ? canarias : peninsula", "}"]
            var d = Change(call: "2", path: "/proyectos/mi-tienda/src/envio.ts", raw: Diff.compare("", file[0] + "\n"))
            s.changes = [c, d]; s.steps.append(Step(icon: "square.and.pencil", text: "Escribe envio.ts", plus: 1, change: d.id)); agents.sessions = [s]; agents.picked = nil; await wait(0.9)
            for n in 2...file.count {
                let more = Change(call: "2", path: d.path, raw: Diff.compare("", file.prefix(n).joined(separator: "\n") + "\n"))
                d.lines = more.lines; d.plus = more.plus; s.changes = [c, d]; s.steps[3].plus = more.plus; agents.sessions = [s]; await wait(0.34)
            }
            d.state = .done; s.changes = [c, d]; agents.sessions = [s]; await wait(1.6)

            scene("responder", "Reply without leaving your work", "Or start a new task in any project")
            s.state = .done; s.live = true; s.last = "He cambiado el IVA y las 14 pruebas pasan."; agents.sessions = [s]
            SettingsModel.shared.replies = true; SettingsModel.shared.hooked = ["claude"]; agents.attach("a", Link(open("/dev/null", O_RDWR)), since: 1); agents.replying = "a"; await wait(0.8)
            await type("Ahora añade el envío gratis") { agents.drafts["a"] = $0 }; await wait(1.5)
            agents.replying = nil; agents.drafts = [:]
            NewTask.shared.project = Project(path: "/proyectos/mi-tienda"); NewTask.shared.files = ["/proyectos/mi-tienda/portada.html", "/proyectos/mi-tienda/src/buscar.ts"]; NewTask.shared.draft = ""; NewTask.shared.open = true; await wait(0.8)
            await type("Añade un buscador a la portada y pruébalo") { NewTask.shared.draft = $0 }; await wait(1.5)
            NewTask.shared.open = false; NewTask.shared.draft = ""; NewTask.shared.files = []

            scene("buscar", "Search your past sessions", "By words, or just ask")
            func past(_ id: String, _ t: String, _ dir: String, _ days: Double, _ says: [String]) -> Past {
                var x = Past(id: id); x.title = t; x.titleKey = History.key(t); x.cwd = dir; x.app = "claude-desktop"; x.date = Date().addingTimeInterval(-days * 86400)
                x.turns = says.enumerated().map { Spoke(mine: $0.offset % 2 == 0, text: $0.element, date: x.date, key: History.key($0.element)) }; return x
            }
            Memory.shared.pasts = [
                past("a", "Gastos de envío de la tienda", "/x/mi-tienda", 0, ["¿Cuánto cobramos por el envío a la península?", "El envío cuesta 4,95 € y sale gratis a partir de 50 €. Lo dejé en envio.ts para que lo cambies en un solo sitio.", "¿Y a Canarias?", "A Canarias son 9,90 €, porque la tarifa del transportista es otra. Lo tienes en la misma tabla."]),
                past("b", "Correo de confirmación del pedido", "/x/mi-tienda", 1, ["Añade el coste del envío al correo", "Hecho. El correo enseña ahora el envío en su propia línea."]),
                past("c", "Entrada sobre logística", "/x/blog", 12, ["Escribe una entrada sobre cómo elegir empresa de envíos", "Te dejo un borrador con tres comparativas."])]
            Memory.shared.open = true; await wait(0.8)
            await type("envío") { Memory.shared.query = $0 }; await wait(1.6)
            Memory.shared.answer = "Cobráis 4,95 € a la península, gratis desde 50 €, y 9,90 € a Canarias. Lo decidiste hoy en «Gastos de envío de la tienda»."; await wait(3.0)
            Memory.shared.open = false; Memory.shared.answer = ""

            scene("chat", "Ask anything", "Claude with your own plan, and quick commands with no AI")
            agents.sessions = []; Chat.shared.usage = (0.03, 0.04); Chat.shared.messages = []; app.tab = .chat; await wait(1.0)
            await type("¿Cómo está mi Mac?") { Chat.shared.draft = $0 }; await wait(0.5)
            Chat.shared.draft = ""; Chat.shared.messages = [Message(mine: true, text: "¿Cómo está mi Mac?")]; await wait(0.7)
            Chat.shared.messages.append(Message(mine: false, text: mac.summary)); await wait(2.6)

            scene("calendario", "Your whole month", "Events, reminders and a heads-up before each meeting")
            let cal = Calendar.current, day = Day.shared, t0 = cal.startOfDay(for: Date())
            func ev(_ n: Int, _ h: Double, _ len: Double, _ title: String, _ color: UInt32, all: Bool = false, link: Bool = false) -> DayEvent {
                let st = cal.date(byAdding: .day, value: n, to: t0)!.addingTimeInterval(h * 3600)
                return DayEvent(id: title + "\(n)", title: title, start: st, end: st.addingTimeInterval(len * 3600), allDay: all, link: link ? URL(string: "https://meet.google.com/x") : nil, color: hex(color))
            }
            let list = [ev(0, 0, 24, "Cumpleaños de Leo", 0xED93B1, all: true), ev(0, 9.5, 1, "Reunión de equipo", 0x4D8BFF), ev(0, 23, 0.9, "Llamada con el proveedor del local", 0x5CC98B, link: true), ev(1, 11, 1, "Dentista", 0xF0525F),
                        ev(3, 0, 96, "Viaje a Lisboa", 0xB98CF0, all: true), ev(4, 20, 2, "Cena", 0xFFB02E), ev(-6, 10, 1, "Entrega", 0x4D8BFF), ev(-6, 12, 1, "Comida", 0x5CC98B), ev(-6, 17, 1, "Gimnasio", 0xF0525F), ev(-6, 19, 1, "Cine", 0xB98CF0), ev(-12, 9, 1, "Banco", 0xFFB02E)]
            day.allowed = true; day.byDay = Day.spread(list, MonthGrid.days(day.month)); app.tab = .day; await wait(2.8)
            day.pick(cal.date(byAdding: .day, value: 4, to: t0)!); await wait(1.0)
            await type("Comprar pan a las 18:00") { day.draft = $0 }; await wait(1.4)
            day.draft = ""; day.pick(t0)

            scene("resumen", "A summary every morning", "Meetings, reminders, unread mail and what your agents did")
            Morning.shared.brief = Brief(events: [DayEvent(id: "1", title: "Reunión de equipo", start: at(9.5), end: at(10.5), allDay: false, link: nil, color: hex(0x4D8BFF)), DayEvent(id: "2", title: "Llamada con el proveedor del local", start: at(16), end: at(16.5), allDay: false, link: nil, color: hex(0x5CC98B))], notes: [Reminder(text: "Llamar a Ana", date: at(12))],
                mail: [Letter(id: 1, subject: "Presupuesto del local", sender: "Ana Ruiz <ana@ejemplo.com>", date: 0, read: false), Letter(id: 2, subject: "Tu factura de diciembre", sender: "Luz y Gas", date: 0, read: false)],
                work: [Work(id: "a", title: "Gastos de envío de la tienda", folder: "mi-tienda", asks: 4, last: "A Canarias son 9,90 €, porque la tarifa es otra.", date: Date()), Work(id: "b", title: "Correo de confirmación del pedido", folder: "mi-tienda", asks: 2, last: "Hecho. El correo enseña ahora el envío.", date: Date())], review: 1, broken: 0)
            app.tab = .home; await wait(0.5); Morning.shared.open = true; await wait(3.8)
            Morning.shared.open = false

            scene("musica", "Whatever is playing", "From any app, the browser included")
            song(true); app.tab = .music; await wait(3.4)
            app.open = false; app.peek = false; await wait(2.4)

            scene("dictado", "Dictate into any app", "Your voice becomes text on your Mac")
            song(false); await wait(0.5)
            let dict = Dictation.shared; dict.done = ""; dict.phase = .listening
            for (i, word) in "Hola Ana, te confirmo que mañana llego a las diez y llevo los planos del local.".split(separator: " ").enumerated() {
                dict.done += (i == 0 ? "" : " ") + word; dict.levels = (0..<22).map { 0.2 + 0.6 * abs(sin(Double($0) * 0.9 + Double(i) * 1.3)) }; await wait(0.17)
            }
            await wait(1.2); dict.phase = .off; dict.done = ""; await wait(0.5)

            scene("oye", "“Oye Nox”", "Hands-free commands and questions, answered aloud")
            Ear.shared.sample("Recuérdame llamar a Ana a las cinco y media", awake: true); await wait(3.0)
            Ear.shared.sample("", awake: false); await wait(0.5)

            scene("llamadas", "Notes from your calls", "Transcribed live, then summarized")
            let rec = Recorder.shared; rec.lines = []; rec.live = ""; app.tab = .voice; app.open = true; await wait(1.0)
            rec.on = true; await wait(0.7)
            rec.live = "¿Podemos tener el prototipo"; await wait(0.6); rec.live = ""; rec.lines = [.init(mine: false, text: "¿Podemos tener el prototipo el jueves?")]; await wait(0.8)
            rec.live = "Sí, el jueves por la mañana"; await wait(0.6); rec.live = ""; rec.lines.append(.init(mine: true, text: "Sí, el jueves por la mañana te lo mando.")); await wait(0.7)
            rec.live = "Perfecto, entonces quedamos"; await wait(1.4)
            rec.on = false; rec.lines = []; rec.live = ""

            scene("correo", "Mail, summarized", "Nox drafts replies and never sends them")
            let box = Mailbox.shared; app.save.mail = true
            box.letters = [Letter(id: 1, subject: "Presupuesto del local", sender: "Ana Ruiz <ana@ejemplo.com>", date: 0, read: false), Letter(id: 2, subject: "Tu factura de diciembre", sender: "Luz y Gas", date: 0, read: true)]
            app.tab = .mail; await wait(1.2)
            box.picked = box.letters[0]; box.body = "Hola:\n\nTe paso el presupuesto actualizado. ¿Me confirmas antes del viernes si seguimos adelante?\n\nUn abrazo,\nAna"; await wait(1.3)
            box.summary = "Ana te manda el presupuesto y necesita tu confirmación antes del viernes."; await wait(2.2)

            scene("github", "Your pull requests", "And the ones waiting for your review")
            let u = URL(string: "https://github.com")!
            GitHub.shared.mine = [Pull(id: "1", title: "Añade el carrito", repo: "tienda/web", url: u, checks: "SUCCESS", review: "APPROVED", draft: false, author: ""), Pull(id: "2", title: "Corrige el IVA", repo: "tienda/web", url: u, checks: "FAILURE", review: "", draft: false, author: "")]
            GitHub.shared.review = [Pull(id: "3", title: "Nueva portada", repo: "tienda/web", url: u, checks: "PENDING", review: "", draft: false, author: "ana")]
            app.save.github = true; app.tab = .github; await wait(2.8)

            scene("archivos", "Drop files on the notch", "Keep them at hand, ask about them or feed them to Nox")
            let folder = URL(fileURLWithPath: home).appendingPathComponent("muestra"); try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            app.save.shelf = ["Presupuesto del local.pdf", "Logo.png", "Notas de la reunión.txt"].map { n in let f = folder.appendingPathComponent(n); try? Data("muestra".utf8).write(to: f); return f.path }
            app.tab = .files; await wait(2.2)
            app.dragging = true; await wait(2.6); app.dragging = false; await wait(0.5)

            scene("cueva", "And it's a pet, too", "It levels up, eats, hunts fireflies and brings things back")
            app.tab = .cave; await wait(3.0)

            scene("armario", "16 colors, 28 accessories", "Up to seven at a time")
            Closet.shared.open = true; await wait(1.0)
            for (skin, outfit, mood) in [("violeta", "gorro", Mood.love), ("turquesa", "sol,piruleta", .happy), ("miel", "vaquero,bigote,corbata", .happy), ("noche", "mago,monoculo,varita,capa", .happy),
                                         ("rosa", "lazo,globo,cascabel,coloretes", .love), ("nieve", "gorro,cascos,bufanda", .happy), ("cereza", "corona,corazones,medalla,capa,flor", .love), ("coral", "chistera,sol,pajarita,bigote,varita,capa", .happy)] {
                app.save.skin = skin; app.save.outfit = outfit; app.feel(mood, 2); await wait(0.7)
            }
            await wait(0.8); Closet.shared.open = false

            scene("caza", "Focus sessions", "Nox goes hunting while you work")
            app.tab = .home; app.save.focusMinutes = 25; app.save.focusEnd = app.now.addingTimeInterval(1500); await wait(2.8)

            scene("aviso", "A heads-up when it matters", "Before a meeting, or when an agent needs you")
            app.save.focusEnd = nil; app.open = false; app.peek = false; await wait(0.9)
            app.toast = Toast(title: "Reunión de diseño", text: "Empieza en 5 min", mood: .alert, button: "Entrar", seconds: 60); await wait(2.8)
            app.toast = nil; await wait(0.8)

            scene("fin", "Nox", "github.com/KayXDev/Nox")
            app.peek = true; app.feel(.love, 3); await wait(2.6)
            app.peek = false; await wait(1.4)
            marks.append("total\t\(String(format: "%.2f", reel.now))")
            try? marks.joined(separator: "\n").write(toFile: path + ".txt", atomically: true, encoding: .utf8)
            reel.stop()
            print("fotogramas: \(reel.frames)"); exit(0)
        }
    }
}

extension Dev {
    /// La hoja de trajes del README (--outfits): Nox con distintos colores, accesorios y gestos, en grande y sin deformar.
    static func outfits(_ path: String) {
        let looks: [(String, String, Mood, Stage)] = [
            ("coral", "none", .happy, .adult), ("noche", "mago,monoculo,varita,capa", .idle, .adult), ("limon", "fiesta,corazones,pajarita,globo", .happy, .adult), ("nieve", "gorro,bufanda,cascos,coloretes", .idle, .adult),
            ("cacao", "vaquero,corbata,bigote", .idle, .adult), ("cereza", "corona,medalla,capa,flor", .love, .adult), ("turquesa", "sol,flor,piruleta", .happy, .adult),
            ("lavanda", "gorro,gafas,bufanda", .sleep, .adult), ("mandarina", "boina,sol,cascos", .dance, .adult), ("lima", "aureola,gafas,pajarita", .think, .adult), ("rosa", "lazo,cascabel,globo", .idle, .baby),
            ("miel", "chistera,monoculo,bigote,corbata", .idle, .young), ("carbon", "chistera,parche,pendiente", .alert, .adult), ("violeta", "corona,bigote,capa", .happy, .adult),
        ]
        func tile(_ l: (String, String, Mood, Stage)) -> some View {
            let skin = Skin.find(l.0)
            return ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white.opacity(0.045))
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(RadialGradient(colors: [skin.mid.opacity(0.30), skin.mid.opacity(0)], center: .center, startRadius: 4, endRadius: 86))
                // Con margen alrededor, para que no se corten los sombreros ni lo que lleva en la mano.
                Canvas { g, _ in var c = g; c.translateBy(x: 20, y: 24); NoxArt(t: 2.3, mood: l.2, skin: skin, outfit: l.1, stage: l.3, emblem: "star.fill").draw(c, CGSize(width: 120, height: 110)) }
                    .frame(width: 160, height: 150)
            }.frame(width: 160, height: 150)
        }
        let sheet = LazyVGrid(columns: Array(repeating: GridItem(.fixed(160), spacing: 12), count: 7), spacing: 12) { ForEach(0..<looks.count, id: \.self) { tile(looks[$0]) } }
            .padding(26).background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(LinearGradient(colors: [hex(0x1B1B22), hex(0x0D0D11)], startPoint: .top, endPoint: .bottom)))
        png(sheet, 2, URL(fileURLWithPath: path))
    }
}
