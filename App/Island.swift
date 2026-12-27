// Ventana del notch: tamaño, ratón, apertura y cierre. También el Nox suelto en el escritorio.
import AppKit
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Silueta que sale del borde superior: esquinas cóncavas arriba y redondeadas abajo.
struct NotchShape: Shape {
    var radius: CGFloat
    var ear = Self.ear
    static let ear: CGFloat = 10
    var animatableData: AnimatablePair<CGFloat, CGFloat> { get { .init(radius, ear) } set { radius = newValue.first; ear = newValue.second } }
    func path(in full: CGRect) -> Path {
        // El rectángulo siempre deja sitio para las orejas; al esconderse, se encogen.
        let e = max(0, min(ear, full.height / 2)), b = max(0, min(radius, full.height / 2)), r = full.insetBy(dx: Self.ear - e, dy: 0)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + e, y: r.minY + e), control: CGPoint(x: r.minX + e, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + e, y: r.maxY - b))
        p.addQuadCurve(to: CGPoint(x: r.minX + e + b, y: r.maxY), control: CGPoint(x: r.minX + e, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - e - b, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - e, y: r.maxY - b), control: CGPoint(x: r.maxX - e, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - e, y: r.minY + e))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - e, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// El primer clic vale aunque el teclado lo tenga otra app.
final class FirstClickHost<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }

@MainActor
final class Island {
    static let shared = Island()
    static let panelSize = CGSize(width: 720, height: 480)
    let panel = NotchPanel(contentRect: CGRect(origin: .zero, size: panelSize), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private var app: NoxApp { .shared }
    private var screen: NSScreen?
    private var outsideSince: Date?
    var menuOverride: Bool?         // solo en pruebas
    private var menuAt = Date.distantPast
    /// ¿Hay un menú desplegado? Mientras dura, el bucle de eventos va en modo de seguimiento.
    private var menuOpen: Bool { menuOverride ?? (RunLoop.main.currentMode == .eventTracking) }
    private var hoverSince: Date?
    static let beat = 0.05
    /// Lo que tarda en cerrarse cuando el cursor se va, y el margen alrededor del panel que aún cuenta como estar dentro.
    static var leave = 0.16
    static let slack: CGFloat = 14
    /// ¿Ha pasado el cursor por el panel desde que se abrió? Si lo abriste con el atajo y el cursor está en otra parte, no hay de dónde irse: no se cierra solo.
    private var visited = false
    var visitedOverride: Bool?      // solo en pruebas
    private var releasedSince: Date?
    private var timers: [Timer] = []
    private var pet: NSPanel?

    enum Stage { case hidden, tab, closed, toast, charge, volume, update, dictation, open }
    var stage: Stage { stage(open: app.open) }
    /// La silueta, que al abrir va un instante por detrás del contenido: primero se monta el panel (lo que cuesta) y, ya montado, la isla crece sin tropiezos.
    var outlineStage: Stage { stage(open: app.open && app.bloom) }
    var outline: CGSize { size(outlineStage) }
    func stage(open: Bool) -> Stage {
        if open { return .open }
        if Dictation.shared.floating || Ear.shared.awake { return .dictation }
        if Updater.shared.phase != .idle { return .update }
        if Controls.shared.hud { return .volume }
        if app.toast != nil { return .toast }
        if Charge.shared.on { return .charge }
        return app.peek || (app.active && !covered) ? .closed : tabbed ? .tab : .hidden
    }
    /// Sin notch no hay dónde esconderse: queda una pestaña pequeña para saber que está ahí.
    private var tabbed: Bool { !app.hasNotch && app.save.flat == "tab" && !covered }
    static let tabWidth: CGFloat = 46
    /// Sin notch y con la barra de menús escondida (un vídeo a pantalla completa): no se pinta nada encima.
    private var covered: Bool { guard !app.hasNotch, let s = screen else { return false }; return s.visibleFrame.maxY >= s.frame.maxY - 1 }
    private var hoverBlocked = false
    /// Tras cerrar, no vuelve a abrirse solo hasta que el cursor salga y vuelva a entrar.
    func settle() { hoverBlocked = true }
    static let openWidth: CGFloat = 640

    var size: CGSize { size(stage) }
    func size(_ stage: Stage) -> CGSize {
        let n = app.notch
        switch stage {
        case .open:
            let body: CGFloat
            if app.dragging { body = 150 }
            else if let ask = Agents.shared.asks.first { body = ask.height }
            else { body = [.home: Welcome.shared.open ? 292 : Morning.shared.open ? 318 : 172, .chat: 318, .agents: Memory.shared.open ? 360 : Agents.shared.watching == nil ? 270 : 340, .day: 316, .files: 226, .cave: Closet.shared.open ? 340 : 268, .mac: 250, .music: 184, .voice: 300, .mail: 318, .github: 240][app.tab]! }
            return CGSize(width: Self.openWidth, height: n.height + body + 8)
        case .toast, .dictation, .update: return CGSize(width: max(450, n.width + 90), height: n.height + 74)
        case .charge: return Charge.shared.size(n)
        case .volume: return CGSize(width: max(330, n.width + 130), height: n.height + 38)
        case .closed: return CGSize(width: n.width + (app.peek ? 100 : 84), height: n.height + (app.peek ? 5 : 0))
        case .tab: return CGSize(width: Self.tabWidth, height: n.height)
        // Justo detrás del notch; sin notch, sube y desaparece por el borde.
        // Se mete bien adentro, para cruzar el borde con velocidad en vez de frenar justo en él.
        case .hidden: return CGSize(width: n.width - 30, height: app.hasNotch ? n.height - 10 : 0)
        }
    }

    func start() {
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true; panel.isMovable = false; panel.hidesOnDeactivate = false
        panel.title = "Nox"
        panel.contentView = FirstClickHost(rootView: IslandView())
        place()
        panel.orderFrontRegardless()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Island.shared.place() }
        }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53, Island.shared.panel.isKeyWindow { NoxApp.shared.close(); return nil }
            return e
        }
        // Un clic en cualquier otra parte cierra al momento, sin esperar a que el cursor se aleje.
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
            MainActor.assumeIsolated { let a = NoxApp.shared; if Island.shared.fakeMouse != nil { Island.shared.strayClicks += 1; return }; if a.open, !a.dragging, !a.listening, Agents.shared.asks.isEmpty, !(Agents.shared.pinned && a.tab == .agents) { a.close() } }
        }
        // El cursor entrando se atiende con el propio movimiento, sin esperar al siguiente latido: abrirse al pasar tiene que ser inmediato.
        NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { _ in MainActor.assumeIsolated { Island.shared.heard += 1; Island.shared.moved() } }
        NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { e in MainActor.assumeIsolated { Island.shared.moved() }; return e }
        // Veinte veces por segundo para todo lo demás: irse con el cursor, la mirada y soltar lo que se arrastra.
        every(Island.beat) { Island.shared.tick() }
        every(1) { NoxApp.shared.second() }
        every(5) { NoxApp.shared.slow() }
    }
    /// La primera vez que se crea el campo del chat tarda: mejor al arrancar que en mitad de una animación.
    /// Y lo mismo el panel abierto entero: dibujarlo una vez fuera de la vista deja listas las letras y los iconos, para que la primera apertura salga tan fluida como las demás.
    func warm() {
        func draw<V: View>(_ view: V, _ size: CGSize) {
            let v = NSHostingView(rootView: view.environment(\.colorScheme, .dark)); v.frame = CGRect(origin: .zero, size: size)
            let w = NSWindow(contentRect: v.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false; w.contentView = v; v.layoutSubtreeIfNeeded(); v.display()
        }
        draw(ChatView(), CGSize(width: 624, height: 318))
        draw(OpenView(), size(.open))
    }
    private func every(_ s: Double, _ f: @escaping @MainActor () -> Void) {
        let t = Timer(timeInterval: s, repeats: true) { _ in MainActor.assumeIsolated { f() } }
        t.tolerance = s * 0.2
        RunLoop.main.add(t, forMode: .common); timers.append(t)
    }

    func place() {
        guard let s = Self.pick(app.save.screen, NSScreen.screens.map { ($0, $0.localizedName, $0.safeAreaInsets.top > 0) }) else { return }
        screen = s
        // NOX_NOTCH=0 hace como si la pantalla no tuviera notch, para probarlo en un Mac que sí lo tiene.
        if ProcessInfo.processInfo.environment["NOX_NOTCH"] != "0", s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            app.hasNotch = true
            app.notch = CGSize(width: r.minX - l.maxX, height: s.safeAreaInsets.top)
        } else {
            app.hasNotch = false
            // La altura de la barra de menús; con notch simulado, la de una pantalla externa.
            app.notch = CGSize(width: 180, height: s.safeAreaInsets.top > 0 ? 24 : max(24, s.frame.maxY - s.visibleFrame.maxY))
        }
        panel.setFrame(CGRect(x: s.frame.midX - Self.panelSize.width / 2, y: s.frame.maxY - Self.panelSize.height, width: Self.panelSize.width, height: Self.panelSize.height), display: true)
    }

    /// La pantalla elegida por su nombre; si ya no está o no se ha elegido, la que tiene notch y, si no hay, la principal.
    static func pick<S>(_ name: String, _ all: [(screen: S, name: String, notch: Bool)]) -> S? {
        (all.first { !name.isEmpty && $0.name == name } ?? all.first { $0.notch } ?? all.first)?.screen
    }
    /// Las pantallas conectadas, para elegir una en Ajustes.
    static var screens: [String] { var seen = Set<String>(); return NSScreen.screens.map(\.localizedName).filter { seen.insert($0).inserted } }

    var rect: CGRect {
        guard let s = screen else { return .zero }
        // Un punto más arriba para que cuente el borde mismo de la pantalla.
        // Escondido cuenta el notch entero, aunque la silueta esté más adentro.
        let size = stage == .hidden ? CGSize(width: app.notch.width, height: app.hasNotch ? app.notch.height : 0) : self.size, h = max(3, size.height)
        return CGRect(x: s.frame.midX - size.width / 2, y: s.frame.maxY - h, width: size.width, height: h + 1)
    }

    var fakeMouse: NSPoint?   // solo en pruebas, para que no dependan de dónde esté tu cursor
    var heard = 0             // movimientos del ratón que han llegado: para comprobar que macOS los entrega
    /// El cursor se ha movido. Solo importa el momento en que entra con el panel cerrado; lo demás lo lleva el latido.
    /// Se descarta lo antes posible: esto se llama con cada movimiento del ratón.
    func moved(test: Bool = false) {
        guard test || fakeMouse == nil, !app.open, hoverSince == nil, let s = screen else { return }
        let m = fakeMouse ?? NSEvent.mouseLocation
        guard m.y > s.frame.maxY - 60, abs(m.x - s.frame.midX) < 360, rect.contains(m) else { return }
        tick()
    }
    var strayClicks = 0       // clics tuyos durante una prueba: no cuentan
    private func tick() {
        // Con un menú desplegado se queda todo como está: ni se cierra el panel, ni se redibuja nada, ni se toca la ventana.
        if menuOpen { menuAt = Date(); return }
        let mouse = fakeMouse ?? NSEvent.mouseLocation, area = rect, inside = area.contains(mouse)
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }

        let eye = pet.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) } ?? CGPoint(x: area.minX + 60, y: area.midY)
        let dx = mouse.x - eye.x, dy = eye.y - mouse.y, d = max(1, hypot(dx, dy)), k = min(1, d / 160)
        let look = CGSize(width: dx / d * k, height: dy / d * k)
        // Escondido no hay nadie que mire: nada que redibujar.
        if (stage != .hidden && stage != .tab) || pet != nil, abs(look.width - app.look.width) + abs(look.height - app.look.height) > 0.02 { app.look = look }

        if app.dragging {
            if NSEvent.pressedMouseButtons == 0 {
                if releasedSince == nil { releasedSince = Date() }
                if Date().timeIntervalSince(releasedSince!) > 0.5 { app.dragging = false; releasedSince = nil }
            } else { releasedSince = nil }
        }
        if !app.open { visited = false } else if inside { visited = true }
        if inside {
            outsideSince = nil
            if !app.open {
                let entering = hoverSince == nil
                if entering { hoverSince = Date(); if app.save.haptics { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) } }
                // Con «abrir al pasar» va directo a abierto, sin asomarse antes: dos animaciones seguidas se verían como un tirón.
                let direct = app.save.openOnHover && !hoverBlocked && app.toast == nil && !Dictation.shared.floating && Updater.shared.phase == .idle
                if !direct, !app.peek { app.peek = true }
                // Abrir al pasar no se queda con el teclado: eso llega al hacer clic dentro. Y no espera a nada: en cuanto entra, se abre.
                if direct { app.show(app.tab, focus: false) } else if entering { mindLater() }
            }
        } else {
            hoverSince = nil; hoverBlocked = false
            if app.peek { app.peek = false }
            // Pasarse un poco del borde no es irse: alrededor del panel abierto hay un margen. Y al cerrar un menú se da un momento para volver.
            let near = app.open && area.insetBy(dx: -Self.slack, dy: -Self.slack).contains(mouse)
            if app.open, visitedOverride ?? visited, !sticky, !near, Date().timeIntervalSince(menuAt) > 1.5 {
                if outsideSince == nil { outsideSince = Date() }
                if Date().timeIntervalSince(outsideSince!) >= Self.leave { app.close(); outsideSince = nil }
            } else { outsideSince = nil }
        }
    }
    private var sticky: Bool {
        app.dragging || !Agents.shared.asks.isEmpty || app.listening || app.game != nil || (app.tab == .home && Welcome.shared.open)
            || (app.tab == .agents && (Agents.shared.pinned || Agents.shared.writing || (NewTask.shared.open && !(NewTask.shared.draft.isEmpty && NewTask.shared.files.isEmpty)))) || (app.tab == .voice && (Recorder.shared.on || Recorder.shared.busy)) || (app.tab == .mail && !Mailbox.shared.working.isEmpty)
            || (app.tab == .day && !Day.shared.draft.isEmpty)
            || (app.tab == .agents && NewTask.shared.open && NewTask.shared.cloning != nil)
            || (app.tab == .home && Morning.shared.telling) || (app.tab == .agents && Memory.shared.open && !Memory.shared.query.isEmpty) || (app.tab == .voice && !(WordBook.shared.say + WordBook.shared.write).isEmpty)
            || Ear.shared.holding
            || (app.tab == .chat && (Chat.shared.busy || !Chat.shared.draft.isEmpty || !Chat.shared.files.isEmpty))
    }

    func focus() { panel.makeKeyAndOrderFront(nil) }
    var fullScreenOverride: Bool?   // solo en pruebas
    private(set) var fullScreenWhy = String()   // para las pruebas: en qué se ha basado
    /// ¿Lo de delante ocupa la pantalla entera (un juego, un vídeo, una app a pantalla completa)?
    /// Muchos juegos se esconden y dejan la pantalla en negro cuando pierden el teclado: ahí Nox no se lo queda sin que se lo pidas.
    var overFullScreen: Bool {
        if let f = fullScreenOverride { return f }
        guard let f = front else { return false }
        let r = Self.covered(f); fullScreenWhy = r.why; return r.over
    }
    /// Lo que hace falta saber de lo de delante para preguntarlo sin tocar nada de la interfaz.
    struct Front: Sendable { let pid: pid_t, display: CGDirectDisplayID, top: CGFloat, trusted: Bool }
    private var front: Front? {
        guard let s = screen, let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
        return Front(pid: front.processIdentifier, display: id, top: s.safeAreaInsets.top, trusted: AXIsProcessTrusted() && ProcessInfo.processInfo.environment["NOX_SIN_AX"] == nil)
    }
    nonisolated static func covered(_ f: Front) -> (over: Bool, why: String) {
        var why = String()
        // Con el permiso de Accesibilidad, macOS lo dice tal cual. Si la app no contesta enseguida, no se espera.
        if f.trusted {
            let a = AXUIElementCreateApplication(f.pid); AXUIElementSetMessagingTimeout(a, 0.15)
            var w: CFTypeRef?, full: CFTypeRef?
            let e1 = AXUIElementCopyAttributeValue(a, kAXFocusedWindowAttribute as CFString, &w)
            let e2 = w.flatMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? AXUIElementCopyAttributeValue($0 as! AXUIElement, "AXFullScreen" as CFString, &full) : nil }
            why = "accesibilidad \(e1.rawValue)/\(e2?.rawValue ?? -1)"
            if e2 == .success, (full as? NSNumber)?.boolValue == true { return (true, why) }
        }
        // Sin él, por las ventanas que hay en esta pantalla (solo su dueño, su capa y su marco).
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return (false, why) }
        let whole = CGDisplayBounds(f.display)
        var covers = false, wide = false, desktop = false
        for w in list {
            guard let d = w[kCGWindowBounds as String] as? NSDictionary, let b = CGRect(dictionaryRepresentation: d), b.intersects(whole) else { continue }
            if (w[kCGWindowLayer as String] as? Int) == Int(CGWindowLevelForKey(.desktopIconWindow)) { desktop = true }
            guard (w[kCGWindowOwnerPID as String] as? Int).map({ pid_t($0) }) == f.pid, b.width >= whole.width - 1 else { continue }
            if b.height >= whole.height - 1 { covers = true } else if b.height >= whole.height - f.top - 1 { wide = true }
        }
        // Un juego que lo tapa todo, barra de menús incluida; o la pantalla completa de macOS, donde detrás ya no queda escritorio.
        why += " ventanas: tapa todo \(covers), ancha \(wide), escritorio detrás \(desktop)"
        return (covers || (wide && !desktop), why)
    }
    /// Sobre algo a pantalla completa, pulsar un botón de Nox no le quita el teclado a lo de debajo; escribir en un campo, sí.
    @discardableResult func mind() -> Bool { let o = overFullScreen; mind(o); return o }
    private func mind(_ o: Bool) { if panel.becomesKeyOnlyIfNeeded != o { panel.becomesKeyOnlyIfNeeded = o } }
    private var minding = false
    /// Lo mismo sin hacer esperar a nadie. Preguntárselo a la app de delante puede tardar, y abrirse no depende de la respuesta: hace falta antes del primer clic, no antes de la animación.
    func mindLater() {
        if fullScreenOverride != nil { mind(); return }
        guard !minding else { return }
        guard let f = front else { mind(false); return }
        minding = true
        DispatchQueue.global(qos: .userInitiated).async {
            let r = Island.covered(f)
            DispatchQueue.main.async { MainActor.assumeIsolated { let i = Island.shared; i.minding = false; i.fullScreenWhy = r.why; i.mind(r.over) } }
        }
    }
    func unfocus() {
        guard panel.isKeyWindow else { return }
        // Devuelve el teclado a la app que estabas usando, sin tocar la ventana: quitarla y ponerla cortaba la animación de cierre.
        if let other = NSApp.windows.first(where: { $0 !== panel && $0.isVisible && $0.canBecomeMain }) { other.makeKey() } else { NSApp.deactivate() }
    }

    // MARK: Escritorio

    func toggleDesktop() {
        if let p = pet {
            app.save.desktopX = p.frame.minX; app.save.desktopY = p.frame.minY
            p.orderOut(nil); pet = nil; app.onDesktop = false
            return
        }
        guard let s = screen else { return }
        var origin = CGPoint(x: app.save.desktopX ?? s.visibleFrame.maxX - 190, y: app.save.desktopY ?? s.visibleFrame.minY + 60)
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(CGRect(origin: origin, size: CGSize(width: 150, height: 150))) }) {
            origin = CGPoint(x: s.visibleFrame.maxX - 190, y: s.visibleFrame.minY + 60)
        }
        let p = NSPanel(contentRect: CGRect(origin: origin, size: CGSize(width: 150, height: 150)), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; p.hidesOnDeactivate = false
        p.contentView = DesktopHost(rootView: NoxView(fps: 60).padding(14))
        p.orderFrontRegardless()
        pet = p; app.onDesktop = true; app.close(); app.feel(.happy)
    }
}

/// Arrastrar lo mueve, un clic lo acaricia y dos clics lo devuelven al notch.
final class DesktopHost<V: View>: NSHostingView<V> {
    private var grab: NSPoint?
    private var moved = false
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
    override func mouseDown(with e: NSEvent) { grab = e.locationInWindow; moved = false }
    override func mouseDragged(with e: NSEvent) {
        guard let grab, let window else { return }
        moved = true
        let m = NSEvent.mouseLocation
        window.setFrameOrigin(CGPoint(x: m.x - grab.x, y: m.y - grab.y))
    }
    override func mouseUp(with e: NSEvent) {
        if moved { if let window { NoxApp.shared.save.desktopX = window.frame.minX; NoxApp.shared.save.desktopY = window.frame.minY }; return }
        if e.clickCount >= 2 { Island.shared.toggleDesktop() } else { NoxApp.shared.poke() }
    }
}

extension Dev {
    /// Mide lo que pasa desde que el cursor entra en el notch hasta que se abre, y el tirón más largo al dibujarlo. El cursor es simulado: el tuyo no se mueve.
    static func hovertime() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        let app = NoxApp.shared, isl = Island.shared
        app.save.sound = false; app.save.haptics = false; app.save.welcomed = true; app.save.openOnHover = true
        let far = CGPoint(x: 300, y: 200); isl.fakeMouse = far; isl.start()
        var opened = Date.distantPast
        let watch = app.$open.sink { if $0 { opened = Date() } }
        var mark = CFAbsoluteTimeGetCurrent(), worst = 0.0
        let obs = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, a in
            let now = CFAbsoluteTimeGetCurrent()
            if a == .afterWaiting { mark = now } else { worst = max(worst, now - mark) }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), obs, .commonModes)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            var costs: [Double] = []
            for _ in 0..<5 { let t = Date(); _ = isl.overFullScreen; costs.append(Date().timeIntervalSince(t) * 1000) }
            print("mirar si hay pantalla completa (ms): " + costs.map { String(format: "%.1f", $0) }.joined(separator: " ") + "  [con Accesibilidad: \(AXIsProcessTrusted())]")
            var waits: [Double] = [], stalls: [Double] = [], later: [Double] = []
            if ProcessInfo.processInfo.environment["NOX_FRIO"] == nil { isl.warm(); try? await Task.sleep(for: .milliseconds(600)) }
            for i in 0..<10 {
                try? await Task.sleep(for: .milliseconds(700 + i * 13))
                let r = isl.rect; worst = 0; opened = .distantPast
                let t0 = Date(); isl.fakeMouse = CGPoint(x: r.midX, y: r.maxY - 3); isl.moved(test: true)
                try? await Task.sleep(for: .milliseconds(90)); stalls.append(worst * 1000); worst = 0
                try? await Task.sleep(for: .milliseconds(710)); later.append(worst * 1000)
                waits.append(opened == .distantPast ? -1 : opened.timeIntervalSince(t0) * 1000)
                isl.fakeMouse = far; app.close()
            }
            func line(_ v: [Double]) -> String { v.map { String(format: "%.0f", $0) }.joined(separator: " ") + String(format: "  (media %.0f, peor %.0f)", v.reduce(0, +) / Double(v.count), v.max() ?? 0) }
            print("de entrar a abrirse (ms): " + line(waits))
            print("primer dibujo al abrir (ms): " + line(stalls))
            // ¿Entrega macOS los movimientos del ratón? Se avisa de uno en el sitio exacto donde ya está el cursor: no se mueve.
            let before = isl.heard
            if let at = CGEvent(source: nil)?.location { for _ in 0..<3 { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap); try? await Task.sleep(for: .milliseconds(60)) } }
            try? await Task.sleep(for: .milliseconds(200))
            print("movimientos del ratón recibidos: \(isl.heard - before) de 3 avisados (en total \(isl.heard))")
            print("fotograma más largo del resto de la animación (ms): " + line(later))
            watch.cancel(); exit(0)
        }
    }
}
