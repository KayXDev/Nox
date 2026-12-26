// Recorrido grabado (--tour): pasa por todas las pantallas con datos de ejemplo y lo guarda en un vídeo. Solo para desarrollo.
import SwiftUI
import AVFoundation

/// Con esto puesto, el calendario, el correo y GitHub no leen nada tuyo: solo se ve la muestra.
nonisolated(unsafe) var demoData = false

final class TourCaption: ObservableObject {
    static let shared = TourCaption()
    @Published var title = ""
    @Published var text = ""
    @Published var big = false     // el cierre: Nox en grande y el nombre en el centro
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
    /// `launch`: el vídeo de lanzamiento. El mismo recorrido, más ágil, sobre un escritorio de mentira y con el saludo, el rayo y un cierre en grande.
    static func tour(_ path: String, launch: Bool = false) {
        let env = ProcessInfo.processInfo.environment
        guard let home = env["NOX_HOME"] else { print("Falta NOX_HOME"); exit(2) }
        demoData = true
        let app = NoxApp.shared, agents = Agents.shared, cap = TourCaption.shared, mac = MacInfo.shared
        Island.shared.fullScreenOverride = false; Island.shared.place()
        app.save.sound = false; app.save.hideIdle = true; app.save.player = true; app.save.xp = 760; app.save.habits = ["maker": 9]; app.save.items = Prize.all.prefix(9).map(\.id)
        app.save.reminders = [Reminder(text: "Call Ana", date: Date().addingTimeInterval(5000))]
        app.save.skin = "coral"; app.save.outfit = "none"; app.tab = .home; app.open = false
        mac.refresh(); mac.hasBattery = true; mac.battery = 0.74; mac.charging = false; mac.cpu = 0.31; mac.memory = 0.58; mac.diskFree = 212; mac.diskTotal = 494
        Day.shared.refresh()
        // El inicio enseña el tiempo: aquí, uno de mentira en una ciudad cualquiera.
        Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true), place: Weather.Place(name: "Madrid", lat: 40.42, lon: -3.7)); Controls.shared.stage()

        // Casi fuera de la pantalla, para no taparte nada; con NOX_TOUR_POS=x,y se pone donde digas.
        let scr = NSScreen.main?.frame ?? .zero
        var origin = CGPoint(x: scr.maxX - 3, y: scr.minY + 60)
        if let p = env["NOX_TOUR_POS"]?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { origin = CGPoint(x: p[0], y: p[1]) }
        let stage = launch ? CGSize(width: 1280, height: 720) : TourStage.size
        let host = NSHostingView(rootView: launch ? AnyView(ChargeStage(size: stage)) : AnyView(TourStage()))
        let w = NSWindow(contentRect: CGRect(origin: origin, size: stage), styleMask: .borderless, backing: .buffered, defer: false)
        w.isOpaque = true; w.hasShadow = false; w.level = .floating; w.ignoresMouseEvents = true; w.contentView = host; w.orderFrontRegardless()

        func song(_ on: Bool) {
            let m = Music.shared
            m.app = on ? "com.apple.Music" : nil; m.title = on ? "Paper Moon" : ""; m.artist = on ? "The Night Bats" : ""; m.duration = on ? 214 : 0; m.tint = hex(0xF2806B); m.playing = on
            m.elapsed = on ? 73 : 0; m.stamp = Date()  // Solo la muestra: no toca lo que suene de verdad.
        }
        func at(_ h: Double) -> Date { Calendar.current.startOfDay(for: Date()).addingTimeInterval(h * 3600) }

        Task { @MainActor in
            // `hold` espera lo que se le dice; `wait`, en el lanzamiento, algo menos: mismo recorrido a mejor ritmo.
            @MainActor func hold(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
            let pace = launch ? 0.56 : 1.0
            @MainActor func wait(_ s: Double) async { await hold(s * pace) }
            Island.shared.warm(); await hold(0.9)
            guard let reel = Reel(window: UInt32(w.windowNumber), to: URL(fileURLWithPath: path), fps: launch ? 60 : 30) else { print("sin captura"); exit(2) }
            var marks: [String] = []
            func scene(_ name: String, _ title: String, _ text: String) { marks.append("\(name)\t\(String(format: "%.2f", reel.now))"); FileHandle.standardError.write(Data("\(marks.last!) \(reel.frames)\n".utf8)); cap.title = title; cap.text = text }
            @MainActor func type(_ s: String, _ put: @MainActor (String) -> Void) async { var t = ""; for ch in s { t.append(ch); put(t); await wait(0.045) } }
            reel.start()

            scene("hola", "Meet Nox", "A small bat that lives in your Mac's notch")
            if launch {
                await hold(0.7); Charge.shared.greet(title: L("Buenos días"), line: L("Próxima cita: \("Design review"), \("10:00")"), hour: 9); await hold(Charge.length("hola") + 0.35)
            } else { await wait(1.5); app.peek = true; app.feel(.happy, 2); await wait(2.0) }

            scene("abrir", "Click to open", "Your day and your Mac at a glance")
            Day.shared.events = [DayEvent(id: "p", title: "Design review", start: Date().addingTimeInterval(9 * 60 + 40), end: Date().addingTimeInterval(40 * 60), allDay: false, link: URL(string: "https://meet.google.com/x"), color: hex(0x4D8BFF))]
            app.save.mail = true; Mailbox.shared.letters = [Letter(id: 1, subject: "Venue quote", sender: "Ana Ruiz <ana@example.com>", date: 0, read: false), Letter(id: 2, subject: "Your December bill", sender: "Power & Gas", date: 0, read: false)]
            app.save.github = true; GitHub.shared.review = [Pull(id: "3", title: "New home page", repo: "shop/web", url: URL(string: "https://github.com")!, checks: "PENDING", review: "", draft: false, author: "ana")]
            app.open = true; await wait(3.6)

            scene("agentes", "Follow your coding agents", "Claude Code, Codex, Cursor and seven more, step by step")
            var s = AgentSession(id: "a", agent: "Claude Code", project: "my-shop", cwd: "/tmp/my-shop", state: .working)
            s.steps = [Step(icon: "doc.text", text: "Lee cart.ts")]; agents.sessions = [s]; await wait(1.2)
            s.steps.append(Step(icon: "pencil", text: "Edita cart.ts", plus: 12, minus: 4)); s.plus = 12; s.minus = 4; agents.sessions = [s]; await wait(1.2)
            s.steps.append(Step(icon: "terminal", text: "Runs the tests")); agents.sessions = [s]; await wait(1.8)
            // Cuando te espera, la tarjeta cambia de color.
            var q = s; q.state = .waiting; q.steps.append(Step(icon: "questionmark.circle", text: "Asks whether free shipping should start at $50")); agents.sessions = [q]; app.feel(.alert, 2.4); await wait(2.4)
            agents.sessions = [s]; await wait(0.6)

            scene("permiso", "Approve from the notch", "Permission requests wait for your answer")
            let link = Link(open("/dev/null", O_RDWR))
            var bash = Ask(session: "a", project: "my-shop", kind: .permission, title: "Claude Code quiere ejecutar un comando", link: link)
            bash.code = "npm run test -- --watch=false"; bash.rule = "Bash(npm run test:*)"
            var edit = Ask(session: "a", project: "my-shop", kind: .permission, title: "Claude Code quiere editar cart.ts", link: link)
            edit.code = "/projects/my-shop/src/cart.ts"; edit.removed = "const vat = 0.18"; edit.added = "const vat = 0.21\nconst shipping = 4.95"
            agents.asks = [bash]; await wait(2.8)
            agents.asks = [edit]; await wait(2.8)
            agents.asks = []; app.feel(.happy, 1.5); await wait(1.0)

            scene("codigo", "Watch the code change", "Every line your agents add and remove, live")
            var c = Change(call: "1", path: "/projects/my-shop/src/cart.ts", raw: Diff.patch([
                ["oldStart": 41, "newStart": 41, "lines": [" export function total(items: Item[]) {", "-  const vat = 0.18", "+  // Standard VAT rate", "+  const vat = 0.21", "+  const ship = items.length > 3 ? 0 : 4.95", "   const base = sum(items)", "-  return base * (1 + vat)", "+  return base * (1 + vat) + ship", " }"]],
                ["oldStart": 88, "newStart": 90, "lines": [" test(\"total\", () => {", "-  expect(total([])).toBe(0)", "+  expect(total([])).toBe(4.95)", " })"]]]))
            c.state = .done; c.date = Date().addingTimeInterval(-60)
            s.changes = [c]; s.steps[1].change = c.id; agents.sessions = [s]; agents.picked = c.id; app.tab = .agents; await wait(3.4)
            // Un archivo nuevo, línea a línea, como cuando el agente lo va escribiendo.
            let file = ["export const freeFrom = 3", "export const mainland = 4.95", "export const islands = 9.90", "", "export function shipping(items: Item[], zone: Zone) {", "  if (items.length > freeFrom) return 0", "  return zone === \"islands\" ? islands : mainland", "}"]
            var d = Change(call: "2", path: "/projects/my-shop/src/shipping.ts", raw: Diff.compare("", file[0] + "\n"))
            s.changes = [c, d]; s.steps.append(Step(icon: "square.and.pencil", text: "Escribe shipping.ts", plus: 1, change: d.id)); agents.sessions = [s]; agents.picked = nil; await wait(0.9)
            for n in 2...file.count {
                let more = Change(call: "2", path: d.path, raw: Diff.compare("", file.prefix(n).joined(separator: "\n") + "\n"))
                d.lines = more.lines; d.plus = more.plus; s.changes = [c, d]; s.steps[3].plus = more.plus; agents.sessions = [s]; await wait(0.34)
            }
            d.state = .done; s.changes = [c, d]; agents.sessions = [s]; await wait(1.6)

            scene("responder", "Reply without leaving your work", "Or start a new task in any project")
            s.state = .done; s.live = true; s.last = "I changed the VAT rate and all 14 tests pass."; agents.sessions = [s]
            SettingsModel.shared.replies = true; SettingsModel.shared.hooked = ["claude"]; agents.attach("a", Link(open("/dev/null", O_RDWR)), since: 1); agents.replying = "a"; await wait(0.8)
            await type("Now add free shipping") { agents.drafts["a"] = $0 }; await wait(1.5)
            agents.replying = nil; agents.drafts = [:]
            NewTask.shared.project = Project(path: "/projects/my-shop"); NewTask.shared.files = ["/projects/my-shop/home.html", "/projects/my-shop/src/search.ts"]; NewTask.shared.draft = ""; NewTask.shared.open = true; await wait(0.8)
            await type("Add a search box to the home page and test it") { NewTask.shared.draft = $0 }; await wait(1.5)
            NewTask.shared.open = false; NewTask.shared.draft = ""; NewTask.shared.files = []

            if launch {
                scene("hecho", "A cheer when an agent finishes", "Confetti, the project and its last words")
                app.open = false; await hold(0.9)
                Charge.shared.cheer(project: "my-shop", agent: "Claude Code", line: "I changed the VAT rate and all 14 tests pass.", plus: 16, minus: 5); await hold(Charge.length("hecho") + 0.2)
                app.tab = .agents; app.open = true; await hold(0.5)
            }

            scene("buscar", "Search your past sessions", "By words, or just ask")
            func past(_ id: String, _ t: String, _ dir: String, _ days: Double, _ says: [String]) -> Past {
                var x = Past(id: id); x.title = t; x.titleKey = History.key(t); x.cwd = dir; x.app = "claude-desktop"; x.date = Date().addingTimeInterval(-days * 86400)
                x.turns = says.enumerated().map { Spoke(mine: $0.offset % 2 == 0, text: $0.element, date: x.date, key: History.key($0.element)) }; return x
            }
            Memory.shared.pasts = [
                past("a", "Shop shipping costs", "/x/my-shop", 0, ["How much do we charge for mainland shipping?", "Shipping costs $4.95 and is free on orders over $50. I left it in shipping.ts so you can change it in one place.", "And to the islands?", "It's $9.90 to the islands, because the carrier charges a different rate. It's in the same table."]),
                past("b", "Order confirmation email", "/x/my-shop", 1, ["Add the shipping cost to the email", "Done. The email now shows shipping on its own line."]),
                past("c", "Blog post about logistics", "/x/blog", 12, ["Write a post about choosing a shipping company", "Here's a draft with three comparisons."])]
            Memory.shared.open = true; await wait(0.8)
            await type("shipping") { Memory.shared.query = $0 }; await wait(1.6)
            Memory.shared.answer = "You charge $4.95 for mainland shipping, free over $50, and $9.90 to the islands. You decided it today in “Shop shipping costs”."; await wait(3.0)
            Memory.shared.open = false; Memory.shared.answer = ""

            scene("chat", "Ask anything", "Claude with your own plan, and quick commands with no AI")
            agents.sessions = []; Chat.shared.usage = (0.03, 0.04); Chat.shared.messages = []; app.tab = .chat; await wait(1.0)
            await type("How is my Mac doing?") { Chat.shared.draft = $0 }; await wait(0.5)
            Chat.shared.draft = ""; Chat.shared.messages = [Message(mine: true, text: "How is my Mac doing?")]; await wait(0.7)
            Chat.shared.messages.append(Message(mine: false, text: mac.summary)); await wait(2.6)
            if launch {
                // Y además hace cosas: lo que se pide con tus palabras.
                await type("Move the report to 4pm tomorrow and drop the Tebex reminder") { Chat.shared.draft = $0 }; await wait(0.5)
                Chat.shared.draft = ""; Chat.shared.messages.append(Message(mine: true, text: "Move the report to 4pm tomorrow and drop the Tebex reminder")); await wait(0.9)
                Chat.shared.messages.append(Message(mine: false, text: "Done.\n✓ Reminder moved: Send the report, tomorrow 16:00.\n✓ Reminder removed: Renew Tebex.")); await hold(2.4)
                // Y busca en internet cuando hace falta, con sus fuentes debajo.
                scene("web", "It searches the web", "With Claude, when a question needs something current")
                Chat.shared.messages = []; await hold(0.4)
                await type("What's the latest stable version of Swift?") { Chat.shared.draft = $0 }; await wait(0.5)
                Chat.shared.draft = ""; Chat.shared.messages = [Message(mine: true, text: "What's the latest stable version of Swift?")]; await hold(0.5)
                Chat.shared.messages.append(Message(mine: false, text: "", searching: true)); await hold(1.5)
                Chat.shared.messages[1] = Message(mine: false, text: "Swift 6.4.4 is the latest stable release. It was announced on the Swift forums this month.",
                                                  sources: [Source(["title": "Announcing Swift 6.4.4", "url": "https://forums.swift.org/"]), Source(["title": "Install Swift", "url": "https://www.swift.org/install/"])].compactMap { $0 })
                await hold(2.8)
            }

            scene("calendario", "Your whole month", "Events, reminders and a heads-up before each meeting")
            let cal = Calendar.current, day = Day.shared, t0 = cal.startOfDay(for: Date())
            func ev(_ n: Int, _ h: Double, _ len: Double, _ title: String, _ color: UInt32, all: Bool = false, link: Bool = false) -> DayEvent {
                let st = cal.date(byAdding: .day, value: n, to: t0)!.addingTimeInterval(h * 3600)
                return DayEvent(id: title + "\(n)", title: title, start: st, end: st.addingTimeInterval(len * 3600), allDay: all, link: link ? URL(string: "https://meet.google.com/x") : nil, color: hex(color))
            }
            let list = [ev(0, 0, 24, "Leo's birthday", 0xED93B1, all: true), ev(0, 9.5, 1, "Team meeting", 0x4D8BFF), ev(0, 23, 0.9, "Call with the venue supplier", 0x5CC98B, link: true), ev(1, 11, 1, "Dentist", 0xF0525F),
                        ev(3, 0, 96, "Trip to Lisbon", 0xB98CF0, all: true), ev(4, 20, 2, "Dinner", 0xFFB02E), ev(-6, 10, 1, "Delivery", 0x4D8BFF), ev(-6, 12, 1, "Lunch", 0x5CC98B), ev(-6, 17, 1, "Gym", 0xF0525F), ev(-6, 19, 1, "Movies", 0xB98CF0), ev(-12, 9, 1, "Bank", 0xFFB02E)]
            day.allowed = true; day.byDay = Day.spread(list, MonthGrid.days(day.month)); app.tab = .day; await wait(2.8)
            day.pick(cal.date(byAdding: .day, value: 4, to: t0)!); await wait(1.0)
            await type("Buy bread at 6 pm") { day.draft = $0 }; await wait(1.4)
            day.draft = ""; day.pick(t0)

            scene("resumen", "A summary every morning", "Meetings, reminders, unread mail and what your agents did")
            Morning.shared.brief = Brief(events: [DayEvent(id: "1", title: "Team meeting", start: at(9.5), end: at(10.5), allDay: false, link: nil, color: hex(0x4D8BFF)), DayEvent(id: "2", title: "Call with the venue supplier", start: at(16), end: at(16.5), allDay: false, link: nil, color: hex(0x5CC98B))], notes: [Reminder(text: "Call Ana", date: at(12))],
                mail: [Letter(id: 1, subject: "Venue quote", sender: "Ana Ruiz <ana@example.com>", date: 0, read: false), Letter(id: 2, subject: "Your December bill", sender: "Power & Gas", date: 0, read: false)],
                work: [Work(id: "a", title: "Shop shipping costs", folder: "my-shop", asks: 4, last: "It's $9.90 to the islands, because the rate is different.", date: Date()), Work(id: "b", title: "Order confirmation email", folder: "my-shop", asks: 2, last: "Done. The email now shows shipping.", date: Date())], review: 1, broken: 0)
            app.tab = .home; await wait(0.5); Morning.shared.open = true; await wait(3.8)
            Morning.shared.open = false
            if launch {
                scene("semana", "Your week", "What you and your agents got done, day by day")
                let f = NoxApp.dayFormat, now: [[String: Int]] = [["tareas": 3, "concentracion": 50, "preguntas": 4, "dictados": 6, "permisos": 5], ["tareas": 5, "concentracion": 75, "preguntas": 2, "dictados": 3, "permisos": 9, "archivos": 14],
                    ["tareas": 2, "preguntas": 5, "dictados": 8, "permisos": 3], ["tareas": 4, "concentracion": 25, "preguntas": 1, "dictados": 2, "permisos": 6], ["concentracion": 50, "preguntas": 3, "dictados": 4], ["tareas": 1, "preguntas": 2, "permisos": 1], ["tareas": 2, "concentracion": 25, "dictados": 5, "permisos": 4]]
                for back in 0..<7 {
                    app.save.days[f.string(from: cal.date(byAdding: .day, value: -back, to: Date())!)] = now[back]
                    app.save.days[f.string(from: cal.date(byAdding: .day, value: -back - 7, to: Date())!)] = ["tareas": back % 3 + 1, "concentracion": back % 2 * 25, "preguntas": 3, "dictados": back % 4, "permisos": 3]
                }
                Week.shared.load(); Week.shared.open = true; await hold(3.6)
                Week.shared.open = false
            }

            scene("musica", "Whatever is playing", "From any app, the browser included")
            song(true); app.tab = .music; await wait(3.4)
            app.open = false; app.peek = false; await wait(2.4)

            scene("dictado", "Dictate into any app", "Your voice becomes text on your Mac")
            song(false); await wait(0.5)
            let dict = Dictation.shared; dict.done = ""; dict.phase = .listening
            for (i, word) in "Hi Ana, confirming that I'll be there tomorrow at ten with the floor plans for the venue.".split(separator: " ").enumerated() {
                dict.done += (i == 0 ? "" : " ") + word; dict.levels = (0..<22).map { 0.2 + 0.6 * abs(sin(Double($0) * 0.9 + Double(i) * 1.3)) }; await wait(0.17)
            }
            await wait(1.2); dict.phase = .off; dict.done = ""; await wait(0.5)

            scene("oye", "“Hey Nox”", "Hands-free commands and questions, answered aloud")
            Ear.shared.sample("Remind me to call Ana at half past five", awake: true); await wait(3.0)
            Ear.shared.sample("", awake: false); await wait(0.5)

            scene("llamadas", "Notes from your calls", "Transcribed live, then summarized")
            let rec = Recorder.shared; rec.lines = []; rec.live = ""; app.tab = .voice; app.open = true; await wait(1.0)
            rec.on = true; await wait(0.7)
            rec.live = "Can we have the prototype"; await wait(0.6); rec.live = ""; rec.lines = [.init(mine: false, text: "Can we have the prototype by Thursday?")]; await wait(0.8)
            rec.live = "Yes, Thursday morning"; await wait(0.6); rec.live = ""; rec.lines.append(.init(mine: true, text: "Yes, I'll send it to you Thursday morning.")); await wait(0.7)
            rec.live = "Perfect, so let's plan on"; await wait(1.4)
            rec.on = false; rec.lines = []; rec.live = ""

            scene("correo", "Mail, summarized", "Nox drafts replies and never sends them")
            let box = Mailbox.shared; app.save.mail = true
            box.letters = [Letter(id: 1, subject: "Venue quote", sender: "Ana Ruiz <ana@example.com>", date: 0, read: false), Letter(id: 2, subject: "Your December bill", sender: "Power & Gas", date: 0, read: true)]
            app.tab = .mail; await wait(1.2)
            box.picked = box.letters[0]; box.body = "Hi,\n\nHere's the updated quote. Can you confirm before Friday whether we go ahead?\n\nBest,\nAna"; await wait(1.3)
            box.summary = "Ana sent the updated quote and needs your confirmation before Friday."; await wait(2.2)

            scene("github", "Your pull requests", "And the ones waiting for your review")
            let u = URL(string: "https://github.com")!
            GitHub.shared.mine = [Pull(id: "1", title: "Add the cart", repo: "shop/web", url: u, checks: "SUCCESS", review: "APPROVED", draft: false, author: ""), Pull(id: "2", title: "Fix the VAT rate", repo: "shop/web", url: u, checks: "FAILURE", review: "", draft: false, author: "")]
            GitHub.shared.review = [Pull(id: "3", title: "New home page", repo: "shop/web", url: u, checks: "PENDING", review: "", draft: false, author: "ana")]
            app.save.github = true; app.tab = .github; await wait(2.8)

            scene("archivos", "Drop files on the notch", "Keep them at hand, ask about them or feed them to Nox")
            let folder = URL(fileURLWithPath: home).appendingPathComponent("muestra"); try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            app.save.shelf = ["Venue quote.pdf", "Logo.png", "Meeting notes.txt"].map { n in let f = folder.appendingPathComponent(n); try? Data("muestra".utf8).write(to: f); return f.path }
            app.tab = .files; await wait(2.2)
            app.dragging = true; await wait(2.6); app.dragging = false; await wait(0.5)
            if launch {
                scene("copiado", "What you copied, and your screenshots", "One click puts them back. The clipboard stays in memory only")
                let pic = NSImage(size: NSSize(width: 48, height: 48), flipped: true) { r in NSGradient(starting: .systemTeal, ending: .systemIndigo)?.draw(in: r, angle: 45); return true }
                func ago(_ m: Double) -> Date { Date().addingTimeInterval(-m * 60) }
                app.save.clips = true
                Clips.shared.fill([Clip(kind: .text("npm run build && npm test"), at: ago(0.2), from: "Terminal"), Clip(kind: .text("https://github.com/KayXDev/Nox"), at: ago(6), from: "Safari"),
                                   Clip(kind: .image(Data(), .png), at: ago(14), from: "Figma", thumb: pic), Clip(kind: .files([URL(fileURLWithPath: "/tmp/Budget 2027.pdf")]), at: ago(52), from: "Finder"),
                                   Clip(kind: .text("12 Main Street, Apt 3B"), at: ago(130), from: "Notes")])
                Clips.shared.side = 1; await hold(2.8)
                Clips.shared.stage(6); Clips.shared.side = 2; await hold(2.2)
                Clips.shared.side = 0
            }

            if launch {
                scene("rayo", "Plug in your Mac", "Lightning strikes")
                app.open = false; await hold(0.9)
                Charge.shared.play(style: "rayo", level: 0.74, minutes: 72, watts: 67); await hold(Charge.length("rayo") - 0.2)
                // Más momentos, uno detrás de otro.
                let five = cal.date(bySettingHour: 17, minute: 0, second: 0, of: Date())!
                scene("auriculares", "Headphones connect", "Nox puts them on and dances")
                Charge.shared.buds("AirPods Pro"); await hold(Charge.length("audio") - 0.3)
                scene("campana", "A reminder comes due", "The bell rings with what you wrote down")
                Charge.shared.remind("Call the dentist to move the appointment", at: five); await hold(Charge.length("aviso") - 0.4)
                scene("pantalla", "A display connects", "Its name, its resolution and a tiny Nox inside")
                Charge.shared.screen("Studio Display", detail: "5120 × 2880 · 60 Hz"); await hold(Charge.length("pantalla") - 0.4)
                scene("descarga", "A download finishes", "Tap it to show the file in Finder")
                Charge.shared.download(URL(fileURLWithPath: "/tmp/Quarterly report.pdf"), size: 48_200_000); await hold(Charge.length("descarga") + 0.2)
                app.open = true
            }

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
            app.toast = Toast(title: "Design review", text: L("Empieza en 5 min"), mood: .alert, button: L("Entrar"), seconds: 60); await wait(2.8)
            app.toast = nil; await wait(0.8)

            if launch {
                app.save.skin = "coral"; app.save.outfit = "none"
                let c = Controls.shared
                scene("widgets", "Widgets in the notch", "Weather, battery, time, network speed: pick what sits on each side")
                app.save.hideIdle = false; Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true)); c.stage(); mac.netDown = 2_340_000
                for (l, r) in [("nox", "weather"), ("nox", "net"), ("weekday", "battery"), ("nox", "cpu"), ("weather", "clock")] { app.save.widgetLeft = l; app.save.widgetRight = r; await hold(1.05) }
                app.save.widgetLeft = "nox"; app.save.widgetRight = "weather"

                scene("volumen", "Volume, in the notch", "Turn it up, down or mute and see it right there")
                c.stage(volume: 0.3); app.save.volumeHud = true; await hold(0.5)
                for _ in 0..<7 { c.pressed(.up, fine: false); await hold(0.16) }
                await hold(0.7); c.pressed(.mute, fine: false); await hold(1.1); c.pressed(.mute, fine: false); await hold(2.2)

                scene("temporizador", "Quick timers", "A countdown in the notch and a bell when it ends")
                app.save.remind = true; app.save.widgetRight = "timer"; await hold(0.4); app.startTimer(5)
                for _ in 0..<12 { app.second(); await hold(0.5) }
                await hold(Charge.length("aviso") - 0.6); app.toast = nil; app.save.widgetRight = "weather"

                scene("controles", "Mac controls", "Volume, sound output, dark mode and keep awake, one tab away")
                c.stage(volume: 0.4); c.dark = false; app.tab = .mac; app.open = true; await hold(1.5)
                for v in [0.5, 0.62, 0.74] { c.setVolume(v); await hold(0.25) }
                await hold(0.5); c.setDark(true); await hold(0.8); c.setAwake(true); await hold(0.8); c.choose(c.outputs[1]); await hold(1.3)
                app.open = false; c.setAwake(false); await hold(0.9)

                scene("update", "Updates you can watch", "The download fills up, installs, and Nox reopens")
                Updater.shared.rehearse("2.0.0"); await hold(8.3)
                app.save.hideIdle = true; app.save.widgetRight = "auto"; app.toast = nil; await hold(0.6)

                scene("tarde", "And at the end of the day", "The sun sets and Nox tells you what you got done")
                await hold(0.5); Charge.shared.evening("\(L("Tareas")): 5 · \(L("Foco")): 1 h 20 min", at: cal.date(bySettingHour: 19, minute: 0, second: 0, of: Date())!); await hold(Charge.length("tarde") + 0.2)
                scene("fin", "Nox", "Free and open source · github.com/KayXDev/Nox"); cap.big = true; app.feel(.love, 4); await hold(3.6)
            }
            else {
                scene("fin", "Nox", "github.com/KayXDev/Nox")
                app.peek = true; app.feel(.love, 3); await wait(2.6)
                app.peek = false; await wait(1.4)
            }
            marks.append("total\t\(String(format: "%.2f", reel.now))")
            try? marks.joined(separator: "\n").write(toFile: path + ".txt", atomically: true, encoding: .utf8)
            reel.stop()
            print("fotogramas: \(reel.frames)"); exit(0)
        }
    }
}

extension Dev {
    /// Abrir y cerrar el panel unas cuantas veces, grabado a 60 por segundo: para ver la animación fotograma a fotograma (--openfilm). Solo para desarrollo.
    static func openfilm(_ path: String) {
        let env = ProcessInfo.processInfo.environment
        guard env["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        demoData = true
        let app = NoxApp.shared, mac = MacInfo.shared, cap = TourCaption.shared
        Island.shared.fullScreenOverride = false; Island.shared.place()
        app.save.sound = false; app.save.hideIdle = true; app.save.welcomed = true; app.save.xp = 760; app.save.skin = "coral"; app.save.outfit = "none"; app.tab = .home; app.open = false
        mac.refresh(); mac.hasBattery = true; mac.battery = 0.74; mac.charging = false; mac.cpu = 0.31; mac.memory = 0.58; mac.diskFree = 212; mac.diskTotal = 494
        let scr = NSScreen.main?.frame ?? .zero, stage = CGSize(width: 1280, height: 720)
        var origin = CGPoint(x: scr.maxX - 3, y: scr.minY + 60)
        if let p = env["NOX_TOUR_POS"]?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { origin = CGPoint(x: p[0], y: p[1]) }
        let host = NSHostingView(rootView: ChargeStage(size: stage))
        let w = NSWindow(contentRect: CGRect(origin: origin, size: stage), styleMask: .borderless, backing: .buffered, defer: false)
        w.isOpaque = true; w.hasShadow = false; w.level = .floating; w.ignoresMouseEvents = true; w.contentView = host; w.orderFrontRegardless()
        cap.title = ""; cap.text = ""
        Task { @MainActor in
            @MainActor func hold(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
            Island.shared.warm(); await hold(1.0)
            guard let reel = Reel(window: UInt32(w.windowNumber), to: URL(fileURLWithPath: path), fps: 60) else { print("sin captura"); exit(2) }
            var marks: [String] = []
            reel.start(); await hold(0.5)
            for tab in [Tab.home, .agents, .chat, .home] {
                app.tab = tab
                marks.append("abre-\(tab.rawValue)\t\(String(format: "%.3f", reel.now))"); app.open = true; await hold(1.2)
                marks.append("cierra-\(tab.rawValue)\t\(String(format: "%.3f", reel.now))"); app.open = false; await hold(0.9)
            }
            try? marks.joined(separator: "\n").write(toFile: path + ".txt", atomically: true, encoding: .utf8)
            reel.stop()
            print("fotogramas: \(reel.frames)"); exit(0)
        }
    }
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
