// Pantallas del notch.
import SwiftUI
import UniformTypeIdentifiers

let soft = hex(0x9A9BA3), faint = hex(0x74757E), cardColor = hex(0x131419), raised = hex(0x26272D)

struct Card<C: View>: View {
    var glow: Color? = nil
    @ViewBuilder var content: C
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(cardColor)
                if let glow {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(EllipticalGradient(colors: [glow.opacity(0.42), .clear], center: UnitPoint(x: 0.5, y: 1.2), startRadiusFraction: 0, endRadiusFraction: 0.75))
                }
            }
    }
}

struct Pill: ButtonStyle {
    var main = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .medium)).lineLimit(1)
            .foregroundStyle(main ? Color.black : .white)
            .padding(.horizontal, 13).padding(.vertical, 6.5)
            .background(Capsule().fill(main ? Color.white : raised))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1).scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(Ease.quick, value: configuration.isPressed).lift(1.04)
    }
}
struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1).scaleEffect(configuration.isPressed ? 0.92 : 1).animation(Ease.quick, value: configuration.isPressed)
    }
}

/// Como un toque, pero botón de verdad: responde al primer clic aunque el teclado lo tenga otra app.
struct Tap: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.7 : 1).animation(Ease.quick, value: c.isPressed) } }
extension View { func tap(_ act: @escaping () -> Void) -> some View { Button(action: act) { self }.buttonStyle(Tap()) } }

struct IconButton: View {
    let icon: String, label: String
    var on = false, size: CGFloat = 13
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).contentTransition(.symbolEffect(.replace)).font(.system(size: size, weight: .medium))
                .foregroundStyle(on ? .white : soft)
                .frame(width: 30, height: 24)
                .background(Capsule().fill(on ? hex(0x2A2B32) : .clear)).contentShape(Rectangle())
        }.buttonStyle(Press()).lift(1.12).help(L(label)).accessibilityLabel(L(label))
    }
}

/// Un menú nativo que se monta en el momento de abrirlo. Los de SwiftUI se rehacen cada vez que cambia algo en la interfaz,
/// y en el notch siempre cambia algo (la hora, hacia dónde mira Nox): un menú rehecho a medio elegir parpadea y se cierra.
@MainActor
final class PopMenu: NSObject {
    struct Item {
        var title: String
        var icon: String? = nil
        var on = false
        var children: [Item] = []
        var run: (() -> Void)? = nil
        static let line = Item(title: "-")
    }
    private var runs: [() -> Void] = []
    func build(_ items: [Item]) -> NSMenu {
        let m = NSMenu(); m.autoenablesItems = false
        for i in items {
            if i.title == "-" { m.addItem(.separator()); continue }
            let it = NSMenuItem(title: i.title, action: nil, keyEquivalent: "")
            if let icon = i.icon { it.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
            it.state = i.on ? .on : .off
            if !i.children.isEmpty { it.submenu = build(i.children) }
            else if let run = i.run { it.tag = runs.count; runs.append(run); it.target = self; it.action = #selector(pick(_:)) }
            else { it.isEnabled = false }
            m.addItem(it)
        }
        return m
    }
    @objc func pick(_ s: NSMenuItem) { if runs.indices.contains(s.tag) { runs[s.tag]() } }
    /// Lo despliega donde está el cursor y espera a que elijas o lo cierres.
    static func show(_ items: [Item]) {
        let holder = PopMenu(), menu = holder.build(items)
        current = menu
        withExtendedLifetime(holder) { _ = menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil) }
    }
    /// El que está desplegado ahora, si lo hay.
    static weak var current: NSMenu?
}

/// El botón que abre uno de esos menús: el nombre de lo elegido y una flechita.
struct MenuButton: View {
    let title: String
    var size: CGFloat = 13
    var hint = ""
    let items: () -> [PopMenu.Item]
    var body: some View {
        Button { PopMenu.show(items()) } label: {
            HStack(spacing: 4) {
                Text(verbatim: title).font(.system(size: size, weight: .medium)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: size * 0.62, weight: .bold)).foregroundStyle(soft)
            }.contentShape(Rectangle())
        }.buttonStyle(Press()).fixedSize().help(hint.isEmpty ? title : hint).accessibilityLabel(title).accessibilityAddTraits(.isButton)
    }
}

struct Meter: View {
    let label: String, value: Double, color: Color
    var bolt = false        // enchufado: un rayo junto al nombre, que no se corta como «Cargando»
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) { Text(L(label)); if bolt { Image(systemName: "bolt.fill").font(.system(size: 8)).foregroundStyle(color).accessibilityLabel(L("Cargando")) }; Spacer(minLength: 0); Text("\(Int(value * 100)) %").monospacedDigit().contentTransition(.numericText(value: value)) }.font(.system(size: 11)).lineLimit(1).foregroundStyle(soft)
            GeometryReader { g in
                Capsule().fill(raised).overlay(alignment: .leading) { Capsule().fill(color).frame(width: max(5, g.size.width * min(1, value))) }
            }.frame(height: 5)
        }.animation(Ease.smooth, value: value).accessibilityElement(children: .combine)
    }
}

// MARK: Raíz

struct IslandView: View {
    @ObservedObject var ear = Ear.shared
    @ObservedObject var morning = Morning.shared
    @ObservedObject var memory = Memory.shared
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var agents = Agents.shared
    @ObservedObject var dictation = Dictation.shared
    @ObservedObject var closet = Closet.shared
    @ObservedObject var welcome = Welcome.shared
    @ObservedObject var charge = Charge.shared
    @ObservedObject var updater = Updater.shared
    @ObservedObject var controls = Controls.shared
    @Namespace private var space

    var body: some View {
        // `stage` y `size` son lo que hay dentro; `look` y `outline`, la silueta, que al abrir arranca un fotograma después.
        let stage = Island.shared.stage, size = Island.shared.size, look = Island.shared.outlineStage, outline = Island.shared.outline, hidden = look == .hidden
        let shape = NotchShape(radius: look == .open ? 28 : look == .charge ? charge.radius : look == .toast || look == .dictation || look == .update ? 24 : look == .volume ? 20 : look == .tab ? 10 : 13, ear: hidden ? 0 : look == .tab ? 6 : NotchShape.ear)
        ZStack(alignment: .top) {
            // Cada pantalla nace con su tamaño final: crece la silueta, no se recoloca el texto.
            switch stage {
            case .open: OpenView().frame(width: size.width, height: size.height).transition(Self.bloom)
            case .toast: if let t = app.toast { ToastView(toast: t).frame(width: size.width, height: size.height).id(t.id).transition(Self.enter) }
            case .dictation: Group { if ear.awake { EarView() } else { DictationView() } }.frame(width: size.width, height: size.height).transition(Self.enter)
            case .charge: ChargeView().frame(width: size.width, height: size.height).transition(Self.enter)
            case .update: UpdateView().frame(width: size.width, height: size.height).transition(Self.enter)
            case .volume: VolumeView().frame(width: size.width, height: size.height).transition(Self.enter)
            case .closed: ClosedView().frame(width: size.width, height: size.height).transition(Self.enter)
            case .tab: NubView().frame(width: size.width, height: size.height).transition(Self.enter)
            case .hidden: EmptyView()
            }
        }
        .environment(\.noxSpace, Ease.calm ? nil : space)
        .frame(width: outline.width, height: outline.height, alignment: .top)
        .background { shape.fill(.black).padding(.horizontal, -NotchShape.ear) }
        .padding(.horizontal, NotchShape.ear)
        .clipShape(shape)
        .padding(.horizontal, -NotchShape.ear)
        .onDrop(of: [.fileURL], isTargeted: Binding(get: { app.dragging }, set: { if $0 { app.dragging = true; app.toast = nil; app.open = true } })) { _ in false }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { ChargeGlow() }
        .animation(look == .open || look == .toast || look == .charge || look == .update || look == .volume ? Ease.open : Ease.close, value: outline)
        // Detrás del notch ya no se ve, pero sí saldría en una captura de pantalla: se apaga cuando termina de encogerse.
        .opacity(hidden ? 0 : 1).animation(hidden ? .easeOut(duration: 0.12).delay(0.40) : .linear(duration: 0.02), value: hidden)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
    /// El panel grande: se enfoca al crecer con la silueta y, al cerrar, se difumina y se recoge hacia el notch.
    private static var bloom: AnyTransition {
        let calm = Ease.calm
        return .asymmetric(
            // El desenfoque y la opacidad llevan ritmos distintos: al llegar se ve primero y luego se enfoca; al irse se emborrona antes de apagarse.
            insertion: AnyTransition.modifier(active: Soft(blur: 16, scale: calm ? 1 : 0.86, y: calm ? 0 : -4), identity: Soft()).animation(.spring(response: 0.50, dampingFraction: 0.92).delay(0.04))
                .combined(with: .opacity.animation(.easeOut(duration: 0.24).delay(0.04))),
            removal: AnyTransition.modifier(active: Soft(blur: 18, scale: calm ? 1 : 0.8), identity: Soft()).animation(.easeOut(duration: 0.30))
                .combined(with: .opacity.animation(.easeIn(duration: 0.28))))
    }
    private static let enter = AnyTransition.asymmetric(
        insertion: .soft(y: -6, scale: 0.93).animation(.spring(response: 0.50, dampingFraction: 0.92).delay(0.06)),
        // Al salir se desvanece y se desenfoca un poco, al paso de la silueta que se recoge.
        removal: .modifier(active: Soft(opacity: 0, blur: 5, scale: 0.95), identity: Soft()).animation(.easeOut(duration: 0.2)))
}

/// Sin notch: lo poco que se ve cuando no pasa nada. Un clic lo abre.
struct NubView: View {
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let h = min(31, app.notch.height - 3)
        Hero(width: h * 34 / 31, height: h, fps: 24, badge: false, rest: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()).tap { app.show(app.tab) }
            .accessibilityElement(children: .ignore).accessibilityLabel("Abrir Nox").accessibilityAddTraits(.isButton)
    }
}

struct ClosedView: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var agents = Agents.shared
    @ObservedObject var mac = MacInfo.shared
    @ObservedObject var music = Music.shared
    @ObservedObject var recorder = Recorder.shared
    /// Lo que miden Nox y los widgets a su lado cuando está cerrado: lo mismo los dos, y con aire alrededor.
    private var tall: CGFloat { min(26, app.notch.height - 6) }
    /// «Lo que toque»: lo más vivo de lo que esté pasando.
    private var auto: String { agents.busy ? "agents" : music.playing ? "music" : mac.hasBattery ? "battery" : "clock" }
    /// La caza y la grabación mandan sobre lo que hayas elegido: son cosas que has puesto en marcha tú y hay que verlas.
    private var left: String {
        let w = Widget.current(Widget.known(app.save.widgetLeft, Widget.left, or: "nox"), app.save.widgetLeft2, at: app.now)
        return app.hunting ? "moon" : w == "nox" && app.onDesktop ? "away" : w
    }
    private var right: String {
        if app.hunting { return "hunt" }
        if recorder.on { return "record" }
        let left = app.save.timers.first.map { $0.end.timeIntervalSince(app.now) }
        return Widget.right(main: app.save.widgetRight, second: app.save.widgetRight2, auto: auto, agents: agents.busy, urgent: agents.busy && agents.tally != nil, timer: left, at: app.now)
    }
    var body: some View {
        HStack {
            ZStack {
                switch left {
                case "moon": Image(systemName: "moon.stars.fill").font(.system(size: 13)).foregroundStyle(hex(0xFFD27A)).transition(.soft())
                case "away": Image(systemName: "arrow.down.forward").font(.system(size: 12)).foregroundStyle(soft).transition(.soft())
                case "nox": WidgetView(id: "nox", height: tall + (app.peek ? 4 : 0), lively: app.peek)
                default: WidgetView(id: left, height: tall).id(left).transition(.soft())
                }
            }.font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).frame(width: 38).animation(Ease.smooth, value: left)
            Spacer()
            ZStack {
                switch right {
                case "hunt":
                    let left = max(0, Int((app.save.focusEnd ?? app.now).timeIntervalSince(app.now)))
                    Text(left >= 60 ? "\((left + 59) / 60) m" : "\(left) s").foregroundStyle(hex(0xFFD27A)).contentTransition(.numericText()).transition(.soft())
                case "record":
                    HStack(spacing: 4) {
                        Circle().fill(hex(0xFF5A5A)).frame(width: 6, height: 6)
                        Text(clock(app.now.timeIntervalSince(recorder.began))).contentTransition(.numericText())
                    }.minimumScaleFactor(0.7).lineLimit(1).transition(.soft())
                default: WidgetView(id: right, height: tall).id(right).transition(.soft())
                }
            }.font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).frame(width: 38).animation(Ease.smooth, value: right).animation(Ease.smooth, value: app.now).animation(Ease.smooth, value: agents.tally?.plus)
        }
        .padding(.horizontal, 4).frame(maxHeight: .infinity)
        .contentShape(Rectangle()).tap { app.show(recorder.on ? .voice : agents.tally != nil ? .agents : app.tab) }
        .accessibilityElement(children: .combine).accessibilityLabel("Abrir Nox").accessibilityAddTraits(.isButton)
    }
}

struct ToastView: View {
    let toast: Toast
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        HStack(spacing: 12) {
            Hero(mood: toast.mood, width: 58, height: 53)
            VStack(alignment: .leading, spacing: 2) {
                Text(L(toast.title)).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                Text(L(toast.text)).font(.system(size: 12)).foregroundStyle(soft).lineLimit(2)
            }
            Spacer(minLength: 4)
            if let b = toast.button { Button(L(b)) { app.toast = nil; toast.action?() }.buttonStyle(Pill(main: true)) }
            IconButton(icon: "xmark", label: "Cerrar aviso", size: 10) { app.toast = nil; toast.closed?() }
        }
        .padding(.horizontal, 18).padding(.top, app.notch.height - 1).frame(maxHeight: .infinity)
    }
}

struct OpenView: View {
    @ObservedObject var week = Week.shared
    @ObservedObject var morning = Morning.shared
    @ObservedObject var welcome = Welcome.shared
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var agents = Agents.shared
    @Namespace private var pills
    var body: some View {
        VStack(spacing: 0) {
            let tabs = app.save.layout
            HStack(spacing: 1) {
                ForEach(tabs.left, id: \.self, content: button)
                Spacer(minLength: app.notch.width)
                ForEach(tabs.right, id: \.self, content: button)
                IconButton(icon: "gearshape.fill", label: "Ajustes", size: 12) { SettingsWindow.show() }
            }.padding(.horizontal, 8).frame(height: app.notch.height).animation(.spring(response: 0.36, dampingFraction: 0.8), value: app.tab)
            ZStack {
                if app.dragging { DropView().transition(.soft(y: 10)) }
                else if let ask = agents.asks.first { AskView(ask: ask).id(ask.id).transition(.soft(y: 10)) }
                else { screen.id(app.tab).transition(AnyTransition(Turn())) }
            }.padding([.horizontal, .bottom], 8)
                .animation(Ease.open, value: app.tab).animation(Ease.open, value: app.dragging).animation(Ease.open, value: agents.asks.first?.id)
        }
    }
    private func button(_ t: Tab) -> some View {
        let on = app.tab == t && agents.asks.isEmpty && !app.dragging
        return Button { app.tab = t; app.game = nil; Morning.shared.open = false; Week.shared.open = false } label: {
            Image(systemName: t.icon).font(.system(size: 13, weight: .medium)).foregroundStyle(on ? .white : soft)
                .frame(width: 30, height: 24)
                .background { if on { Capsule().fill(hex(0x2A2B32)).matchedGeometryEffect(id: "pastilla", in: pills) } }
                .contentShape(Rectangle())
        }.buttonStyle(Press()).lift(1.1).help(L(t.title)).accessibilityLabel(L(t.title)).accessibilityAddTraits(on ? .isSelected : [])
    }
    @ViewBuilder private var screen: some View {
        switch app.tab {
        case .home: ZStack { if welcome.open { WelcomeView().transition(.soft(y: 10)) } else if morning.open { MorningView().transition(.soft(y: 10)) } else if week.open { WeekView().transition(.soft(y: 10)) } else { HomeView().transition(.soft(y: 10)) } }.animation(Ease.smooth, value: morning.open).animation(Ease.smooth, value: week.open).animation(Ease.smooth, value: welcome.open)
        case .chat: ChatView()
        case .agents: AgentsView()
        case .day: DayView()
        case .files: FilesView()
        case .cave: CaveView()
        case .mac: ControlsView()
        case .music: MusicView()
        case .voice: VoiceView()
        case .mail: MailView()
        case .github: GitHubView()
        }
    }
}

// MARK: Inicio

struct HomeView: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var agents = Agents.shared
    @ObservedObject var mac = MacInfo.shared
    @ObservedObject var music = Music.shared
    @ObservedObject var day = Day.shared
    @ObservedObject var mail = Mailbox.shared
    @ObservedObject var hub = GitHub.shared
    @ObservedObject var codex = CodexPlan.shared
    @ObservedObject var weather = Weather.shared
    @ObservedObject var controls = Controls.shared

    /// La sesión que más importa ahora: la que te espera, la que trabaja o la que acaba de terminar.
    static func lead(_ all: [AgentSession], now: Date) -> AgentSession? {
        all.first { $0.state == .waiting } ?? all.first { $0.state == .working || $0.state == .thinking }
            ?? all.first { ($0.state == .done || $0.state == .error) && now.timeIntervalSince($0.updated) < 120 }
    }
    /// «en 12 min», «en 2 h 5 min»; a más de un día, la fecha.
    static func until(_ d: Date, now: Date) -> String {
        let m = Int((d.timeIntervalSince(now) / 60).rounded(.up))
        if m <= 0 { return L("ahora") }
        if m < 60 { return L("en \(m) min") }
        if m < 1440 { return m % 60 == 0 ? L("en \(m / 60) h") : L("en \(m / 60) h \(m % 60) min") }
        return Day.when(d)
    }
    struct Next: Equatable { var title: String, date: Date, color: Color, bell: Bool, link: URL? }
    /// Lo siguiente del día: la cita o el recordatorio que llegue antes.
    static func next(event: DayEvent?, reminder: Reminder?) -> Next? {
        let e = event.map { Next(title: $0.title, date: $0.start, color: $0.color, bell: false, link: $0.link) }
        let r = reminder.map { Next(title: $0.text, date: $0.date, color: hex(0xFFD27A), bell: true, link: nil) }
        guard let e else { return r }
        guard let r else { return e }
        return r.date < e.date ? r : e
    }
    private var next: Next? { Self.next(event: day.next, reminder: app.save.reminders.first) }
    private var amber: Color { hex(0xFFB02E) }

    var body: some View {
        let lead = app.save.focusEnd == nil ? Self.lead(agents.shown, now: app.now) : nil
        HStack(spacing: 8) {
            // El color de la tarjeta dice cómo va el agente; sin agentes, un toque del color de Nox.
            Card(glow: lead.map { $0.color.opacity($0.state == .waiting ? 0.95 : 0.6) } ?? Skin.find(app.save.skin).mid.opacity(0.45)) {
                HStack(spacing: 12) {
                    if let end = app.save.focusEnd { Hunting(end: end) }
                    else {
                        Button { app.poke() } label: { Hero(width: 90, height: 82) }.buttonStyle(Press()).help("Acaricia a \(app.save.name), o arrástralo hasta una ventana para pasársela al chat")
                            .simultaneousGesture(DragGesture(minimumDistance: 16).onChanged { _ in Carry.shared.begin() })
                        VStack(alignment: .leading, spacing: 5) {
                            if let s = lead {
                                HStack(spacing: 6) {
                                    Circle().fill(s.color).frame(width: 7, height: 7)
                                    Text(s.project).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                }
                                Text(verbatim: "\(s.agent) · \(s.label)").font(.system(size: 11.5)).foregroundStyle(s.state == .waiting ? s.color : soft).lineLimit(1)
                                    .contentTransition(.opacity).animation(Ease.smooth, value: s.state)
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(s.steps.suffix(3)) { st in
                                        // El último paso es el que importa: se lee entero, en dos líneas si hace falta.
                                        Text(L(st.text)).font(.system(size: 12)).lineLimit(st.id == s.steps.last?.id ? 2 : 1).fixedSize(horizontal: false, vertical: true)
                                            .foregroundStyle(st.id == s.steps.last?.id ? .white : faint).transition(.soft(y: 10, scale: 1))
                                    }
                                }.animation(Ease.smooth, value: s.steps.last?.id).padding(.top, 1)
                            } else {
                                Text(L(app.moodName)).font(.system(size: 14, weight: .semibold)).contentTransition(.opacity).animation(Ease.smooth, value: app.moodName)
                                Text(L(line)).font(.system(size: 12)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                                Button("Resumen de hoy") { Morning.shared.show() }.buttonStyle(Pill()).padding(.top, 2).help("Agenda, correo y lo que hicieron tus agentes")
                            }
                        }.contentShape(Rectangle()).tap { if lead != nil { app.tab = .agents } }
                            .help(lead == nil ? "" : "Ver el código").accessibilityAddTraits(lead == nil ? [] : .isButton)
                        Spacer(minLength: 0)
                    }
                }
            }.animation(Ease.smooth, value: lead?.state).frame(width: 278)
            // A la derecha, cuatro tarjetas pequeñas: el día, lo siguiente, el Mac y lo que tienes a mano.
            VStack(spacing: 8) {
                HStack(spacing: 8) { today; upNext }
                HStack(spacing: 8) {
                    ZStack { if music.app != nil { playing.transition(.soft(y: 8)) } else { machine.transition(.soft(y: 8)) } }
                    actions
                }
            }.animation(Ease.smooth, value: music.app).animation(Ease.smooth, value: chips.map(\.id))
        }.onAppear { mail.tick(); Weather.shared.tick(home: true) }
    }

    /// Una de las tarjetas pequeñas del inicio.
    private func tile<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        content().padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(cardColor))
    }
    static let dayLine: DateFormatter = { let f = DateFormatter(); f.locale = Lang.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMM"); return f }()
    /// Hoy: la fecha, el tiempo que hace y lo que llevas hecho.
    private var today: some View {
        let done = Week.today(app.save.days, now: app.now, room: 26), date = Self.dayLine.string(from: app.now)
        return tile {
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: date.prefix(1).uppercased() + date.dropFirst()).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                if let n = weather.now {
                    HStack(spacing: 5) {
                        Image(systemName: Weather.icon(n.code, day: n.day)).symbolRenderingMode(.multicolor).font(.system(size: 15))
                        Text(verbatim: Weather.degrees(n.temp, fahrenheit: app.save.fahrenheit)).font(.system(size: 15, weight: .semibold, design: .rounded))
                        Text(L(Weather.words(n.code))).font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(1)
                    }
                } else if app.save.place == nil {
                    Button { SettingsModel.shared.query = ""; SettingsModel.shared.page = "widgets"; SettingsWindow.show() } label: {
                        HStack(spacing: 5) { Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.system(size: 13)); Text("Pon tu ciudad").font(.system(size: 11.5, weight: .medium)).foregroundStyle(hex(0x8FB4FF)) }
                    }.buttonStyle(Press()).help("Escribe tu ciudad en Ajustes para ver aquí el tiempo")
                } else { HStack(spacing: 5) { Image(systemName: "cloud").font(.system(size: 13)).foregroundStyle(faint); Text("Mirando el tiempo…").font(.system(size: 11.5)).foregroundStyle(faint) } }
                Spacer(minLength: 0)
                // Lo que llevas hecho hoy; si aún nada, la ciudad del tiempo.
                if !done.isEmpty { Text(verbatim: done).font(.system(size: 11)).foregroundStyle(soft).lineLimit(1).minimumScaleFactor(0.8) }
                else if let p = app.save.place, weather.now != nil { Text(verbatim: p.name).font(.system(size: 11)).foregroundStyle(faint).lineLimit(1) }
            }
        }.contentShape(Rectangle()).onTapGesture { app.tab = .day }
    }
    /// Lo siguiente del día y los contadores de lo que te espera.
    private var upNext: some View {
        tile {
            VStack(alignment: .leading, spacing: 6) {
                if let n = next { nextRow(n, compact: false, join: false) }
                else {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle").font(.system(size: 15)).foregroundStyle(hex(0x4CC38A)).frame(width: 16)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Nada pendiente").font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                            Text("Ni citas ni recordatorios").font(.system(size: 11)).foregroundStyle(soft).lineLimit(1)
                        }
                    }.contentShape(Rectangle()).tap { app.tab = .day }.help("Ver tu día")
                }
                Spacer(minLength: 0)
                // Abajo, los contadores y, si la cita es una llamada que empieza ya, el botón para entrar.
                let call = next.flatMap { n in n.date.timeIntervalSince(app.now) < 900 ? n.link : nil }
                HStack(spacing: 5) {
                    if chips.isEmpty, call == nil { Button("Apuntar algo") { app.tab = .day }.buttonStyle(.plain).font(.system(size: 11.5, weight: .medium)).foregroundStyle(hex(0x8FB4FF)).help("Escribe una cita o un recordatorio, como «dentista a las 17:00»") }
                    chipRow
                    Spacer(minLength: 0)
                    if let call {
                        Button { NSWorkspace.shared.open(call) } label: { Text("Entrar").font(.system(size: 12, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 11).frame(height: 24).background(Capsule().fill(.white)).contentShape(Capsule()) }
                            .buttonStyle(Press()).lift(1.05)
                    }
                }
            }
        }
    }
    /// El Mac de un vistazo: tres anillos.
    private var machine: some View {
        tile {
            HStack(spacing: 0) {
                Ring(label: "CPU", value: mac.cpu, color: hex(0x5B95FF)).frame(maxWidth: .infinity)
                Ring(label: "Memoria", value: mac.memory, color: hex(0xB79CF5)).frame(maxWidth: .infinity)
                if mac.hasBattery { Ring(label: "Batería", value: mac.battery, color: mac.battery < 0.2 && !mac.charging ? hex(0xFF8A80) : hex(0x4CC38A), bolt: mac.charging).frame(maxWidth: .infinity) }
                else { Ring(label: "Disco", value: 1 - mac.diskFree / max(1, mac.diskTotal), color: hex(0xFFB454)).frame(maxWidth: .infinity) }
            }.frame(maxHeight: .infinity)
        }.contentShape(Rectangle()).onTapGesture { app.tab = .mac }.help("Ver los controles del Mac")
    }
    /// Con música, lo que suena ocupa el sitio del Mac.
    private var playing: some View {
        tile {
            VStack(alignment: .leading, spacing: 5) {
                Button { app.tab = .music } label: {
                    HStack(spacing: 8) {
                        Cover(size: 30, radius: 7)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(music.title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                            Text(music.artist.isEmpty ? music.appName : music.artist).font(.system(size: 10.5)).foregroundStyle(soft).lineLimit(1)
                        }.contentTransition(.opacity).animation(Ease.smooth, value: music.title)
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(Press()).help("Ver el reproductor")
                Spacer(minLength: 0)
                HStack { Spacer(minLength: 0); Transport(); Spacer(minLength: 0) }
            }
        }
    }
    /// Lo que tienes a mano: salir de caza y cuatro interruptores.
    private var actions: some View {
        let c = Controls.shared
        return tile {
            VStack(alignment: .leading, spacing: 0) {
                if app.hunting { Button("Volver ya") { app.stopHunt() }.buttonStyle(Pill()) }
                else {
                    HStack(spacing: 4) {
                        Image(systemName: "moon.stars.fill").font(.system(size: 11)).foregroundStyle(hex(0xFFD27A)).frame(width: 16)
                        ForEach([15, 25, 50], id: \.self) { m in
                            Button { app.hunt(m) } label: { Text(verbatim: "\(m)").font(.system(size: 12, weight: .medium)).monospacedDigit().frame(width: 27, height: 24).background(Capsule().fill(raised)).contentShape(Capsule()) }
                                .buttonStyle(Press()).lift(1.06).accessibilityLabel(L("Cazar \(m) minutos"))
                        }
                        Text("min").font(.system(size: 10.5)).foregroundStyle(faint)
                    }.help("Te concentras y Nox sale a cazar. Vuelve con un regalo.")
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    quick("timer", on: !app.save.timers.isEmpty, tint: hex(0xFFB454), help: app.save.timers.isEmpty ? "Temporizador de 5 minutos" : "Parar el temporizador") { if app.save.timers.isEmpty { app.startTimer(300) } else { app.stopTimers() } }
                    quick(controls.awake ? "cup.and.saucer.fill" : "cup.and.saucer", on: controls.awake, tint: hex(0xFFB454), help: "No dormir") { c.setAwake(!c.awake) }
                    quick(controls.dark ? "moon.fill" : "sun.max.fill", on: controls.dark, tint: hex(0x8B7BFF), help: "Modo oscuro") { c.setDark(!c.dark) }
                    quick(controls.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", on: controls.muted, tint: hex(0xFF7A7A), help: "Silencio") { c.setMuted(!c.muted) }
                }
            }
        }
    }
    private func quick(_ icon: String, on: Bool, tint: Color, help: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: icon).contentTransition(.symbolEffect(.replace)).font(.system(size: 12, weight: .semibold)).foregroundStyle(on ? .white : soft)
                .frame(width: 30, height: 26).background(Capsule().fill(on ? tint : raised)).contentShape(Capsule())
        }.buttonStyle(Press()).lift(1.06).help(L(help)).accessibilityLabel(L(help)).accessibilityAddTraits(on ? .isSelected : []).animation(Ease.quick, value: on)
    }
    /// Un anillo que se llena con su dato, y el número dentro.
    struct Ring: View {
        let label: String, value: Double, color: Color
        var bolt = false
        var body: some View {
            let v = min(1, max(0, value))
            VStack(spacing: 4) {
                ZStack {
                    Circle().stroke(raised, lineWidth: 4)
                    Circle().trim(from: 0, to: max(0.02, v)).stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                    if bolt { Image(systemName: "bolt.fill").font(.system(size: 10)).foregroundStyle(color) }
                    else { Text(verbatim: "\(Int((v * 100).rounded()))").font(.system(size: 11, weight: .semibold, design: .rounded)).monospacedDigit().contentTransition(.numericText(value: v)) }
                }.frame(width: 36, height: 36)
                Text(L(label)).font(.system(size: 10)).foregroundStyle(soft).lineLimit(1)
            }
            .animation(Ease.smooth, value: v).accessibilityElement(children: .ignore).accessibilityLabel(Text(L(label) + ": \(Int((v * 100).rounded())) %"))
        }
    }

    /// La próxima cita o recordatorio, con lo que falta. Si es una llamada que empieza ya, el botón para entrar.
    @ViewBuilder private func nextRow(_ n: Next, compact: Bool, join: Bool = true) -> some View {
        let left = n.date.timeIntervalSince(app.now), soon = left < 600, t = Self.until(n.date, now: app.now)
        HStack(spacing: compact ? 6 : 8) {
            if n.bell { Image(systemName: "bell.fill").font(.system(size: compact ? 10 : 13)).foregroundStyle(hex(0xFFD27A)).frame(width: compact ? 12 : 16) }
            else { RoundedRectangle(cornerRadius: 2).fill(n.color).frame(width: 3, height: compact ? 13 : 26) }
            if compact {
                Text(n.title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Text(verbatim: t).font(.system(size: 11.5)).monospacedDigit().foregroundStyle(soon ? amber : soft).lineLimit(1).fixedSize()
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(n.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                    HStack(spacing: 4) {
                        Text(verbatim: t.prefix(1).uppercased() + t.dropFirst()).foregroundStyle(soon ? amber : soft).contentTransition(.numericText())
                        if left < 86400 { Text(verbatim: "· " + Day.hour.string(from: n.date)).foregroundStyle(faint) }
                    }.font(.system(size: 11)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if join, let link = n.link, left < 900 { Button("Entrar") { NSWorkspace.shared.open(link) }.buttonStyle(Pill(main: true)) }
            }
        }.contentShape(Rectangle()).tap { app.tab = .day }.help("Ver tu día").accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }

    private struct Chip: Identifiable { let id: String, icon: String, text: String, tint: Color, help: String, go: () -> Void }
    /// Contadores que solo salen si hay algo que contar. Cada uno lleva a su pestaña.
    private var chips: [Chip] {
        var c: [Chip] = []
        let busy = agents.shown.filter { [.working, .thinking, .waiting].contains($0.state) }.count
        if busy > 1 || (busy == 1 && app.save.focusEnd != nil) { c.append(Chip(id: "agentes", icon: "terminal.fill", text: "\(busy)", tint: hex(0x5B95FF), help: busy == 1 ? L("Un agente en marcha") : L("\(busy) agentes en marcha")) { app.tab = .agents }) }
        let unread = app.save.mail ? mail.letters.filter { !$0.read }.count : 0
        if unread > 0 { c.append(Chip(id: "correo", icon: "envelope.fill", text: "\(unread)", tint: hex(0x5B95FF), help: unread == 1 ? L("Un correo sin leer") : L("\(unread) correos sin leer")) { app.tab = .mail }) }
        let review = app.save.github ? hub.review.count : 0
        if review > 0 { c.append(Chip(id: "revisar", icon: "arrow.triangle.pull", text: "\(review)", tint: hex(0xB79CF5), help: review == 1 ? L("Un pull request espera tu revisión") : L("\(review) pull requests esperan tu revisión")) { app.tab = .github }) }
        if let used = codex.usage?.windows.map(\.used).max() {
            let p = Int(used.rounded())
            c.append(Chip(id: "codex", icon: "gauge.with.dots.needle.50percent", text: music.app != nil && next != nil ? "\(p) %" : "Codex \(p) %", tint: p >= 80 ? hex(0xFF8A80) : hex(0x4CC38A), help: L("Uso del plan de Codex: \(p) %")) { app.tab = .agents })
        }
        return c
    }
    private var chipRow: some View {
        ForEach(chips) { c in
            Button(action: c.go) {
                HStack(spacing: 4) {
                    Image(systemName: c.icon).font(.system(size: 10, weight: .semibold)).foregroundStyle(c.tint)
                    Text(verbatim: c.text).font(.system(size: 11.5, weight: .medium)).monospacedDigit().contentTransition(.numericText())
                }.padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(raised)).contentShape(Capsule())
            }.buttonStyle(Press()).help(c.help).accessibilityLabel(c.help).transition(.soft(y: 6))
        }
    }
    private var line: String {
        if app.save.hunger < 0.15 { return "Una fruta en la cueva le vendría bien." }
        let h = Calendar.current.component(.hour, from: app.now)
        return h < 6 ? "Es su hora favorita. La tuya quizá sea dormir." : h < 13 ? "Buenos días. ¿Qué hacemos hoy?" : h < 21 ? "Pídele algo en el chat." : "Está más despierto que nunca."
    }
}

struct Hunting: View {
    let end: Date
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let left = max(0, end.timeIntervalSince(app.now)), total = Double(max(1, app.save.focusMinutes)) * 60
        ZStack {
            Circle().stroke(raised, lineWidth: 5)
            Circle().trim(from: 0, to: 1 - left / total).stroke(hex(0xFFD27A), style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)).animation(.linear(duration: 1), value: left)
            Image(systemName: "moon.stars.fill").font(.system(size: 26)).foregroundStyle(hex(0xFFD27A))
        }.frame(width: 84, height: 84).padding(.horizontal, 6)
        VStack(alignment: .leading, spacing: 3) {
            Text(clock(left)).font(.system(size: 26, weight: .semibold)).monospacedDigit().contentTransition(.numericText(countsDown: true)).animation(Ease.quick, value: Int(left))
            Text("\(app.save.name) está de caza").font(.system(size: 12)).foregroundStyle(soft)
        }
        Spacer(minLength: 0)
    }
}

// MARK: Permisos y preguntas

/// Una tarjeta recién llegada no acepta clics al instante: así un clic que iba a la anterior no aprueba esta.
final class Gate: ObservableObject { @Published var open = false }

struct AskView: View {
    let ask: Ask
    @ObservedObject var agents = Agents.shared
    @StateObject private var gate = Gate()
    var body: some View {
        Card(glow: hex(0xFFB02E)) {
            HStack(alignment: .center, spacing: 14) {
                Hero(mood: .alert, width: 88, height: 80)
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Text(ask.project).font(.system(size: 13, weight: .semibold)).lineLimit(1).layoutPriority(1)
                        Text(L(ask.title)).font(.system(size: 12)).foregroundStyle(soft).lineLimit(1)
                        Spacer(minLength: 0)
                        if agents.asks.count > 1 { Text("1 de \(agents.asks.count)").font(.system(size: 11)).foregroundStyle(soft) }
                    }
                    if ask.kind == .question { questions } else {
                        detail
                        if !ask.extra.isEmpty { Label("También pide: \(ask.extra)", systemImage: "exclamationmark.triangle.fill").font(.system(size: 11, weight: .medium)).foregroundStyle(hex(0xFFB02E)).lineLimit(1).textSelection(.enabled) }
                        if let r = ask.rule { Text("«Siempre» guardará esta regla: \(r)").font(.system(size: 11)).foregroundStyle(soft).lineLimit(3).textSelection(.enabled) }
                        decisions
                    }
                }
            }
        }
        .allowsHitTesting(gate.open).onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { gate.open = true } }
    }
    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 1) {
                if !ask.code.isEmpty { Text(ask.code).foregroundStyle(ask.removed.isEmpty && ask.added.isEmpty ? .white : soft) }
                if !ask.removed.isEmpty { diff(ask.removed, "−", hex(0xFF9C94), hex(0x4A1A1C)) }
                if !ask.added.isEmpty { diff(ask.added, "+", hex(0x8FE3B4), hex(0x12382A)) }
            }
            .font(ask.kind == .plan ? .system(size: 12) : .system(size: 11.5, design: .monospaced)).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading).padding(9)
        }.background(RoundedRectangle(cornerRadius: 11).fill(hex(0x1D1E24)))
    }
    private func diff(_ t: String, _ sign: String, _ fg: Color, _ bg: Color) -> some View {
        Text(t.components(separatedBy: "\n").map { sign + " " + $0 }.joined(separator: "\n")).foregroundStyle(fg)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).background(bg)
    }
    private var decisions: some View {
        HStack(spacing: 7) {
            Button(L(ask.kind == .plan ? "Rechazar" : "Denegar")) { agents.answer(ask, "deny") }.buttonStyle(Pill())
            if let r = ask.rule { Button("Permitir siempre") { agents.answer(ask, "always") }.buttonStyle(Pill()).help("Guarda esta regla: \(r)") }
            Button(L(ask.kind == .plan ? "Aprobar plan" : "Permitir")) { agents.answer(ask, "allow") }.buttonStyle(Pill(main: true))
            Spacer(minLength: 0)
            Button("En la terminal") { agents.hand(ask) }.buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(soft)
        }
    }
    private var questions: some View {
        VStack(alignment: .leading, spacing: 9) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(ask.questions) { q in
                        Text(q.id).font(.system(size: 13, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                            ForEach(q.options, id: \.label) { o in
                                let on = agents.picks[agents.key(ask, q)]?.contains(o.label) ?? false
                                Button { agents.pick(ask, q, o.label) } label: {
                                    Text(L(o.label)).font(.system(size: 12.5, weight: .medium)).lineLimit(2)
                                        .frame(maxWidth: .infinity, minHeight: 34).padding(.horizontal, 8)
                                        .foregroundStyle(on ? .black : .white)
                                        .background(RoundedRectangle(cornerRadius: 11).fill(on ? .white : raised)).animation(Ease.quick, value: on)
                                }.buttonStyle(Press()).lift(1.02).help(L(o.detail))
                            }
                        }
                    }
                }
            }
            HStack {
                if ask.questions.count > 1 || ask.questions.contains(where: \.multi) {
                    Button("Enviar") { agents.answer(ask, "allow") }.buttonStyle(Pill(main: agents.ready(ask))).disabled(!agents.ready(ask))
                }
                Spacer()
                Button("En la terminal") { agents.hand(ask) }.buttonStyle(.plain).font(.system(size: 11.5)).foregroundStyle(soft)
            }
        }
    }
}

// MARK: Chat

struct ChatView: View {
    @ObservedObject var chat = Chat.shared
    @ObservedObject var app = NoxApp.shared
    @FocusState private var focused: Bool
    var body: some View {
        Card {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    MenuButton(title: chat.modelLabel, size: 11.5) {
                        if let p = chat.other {
                            let all = chat.listed[p.id] ?? [], mine = app.save.otherModel[p.id] ?? ""
                            return all.isEmpty ? [PopMenu.Item(title: L("Cargar los modelos de \(p.short)")) { chat.loadModels() }]
                                               : all.map { m in PopMenu.Item(title: m, on: m == mine) { app.save.otherModel[p.id] = m } }
                        }
                        return Chat.models.map { m in PopMenu.Item(title: L(m.1), on: m.0 == app.save.model) { app.save.model = m.0 } }
                    }
                    if chat.provider == "cli", let u = chat.usage {
                        Text("Plan: \(Int(u.five * 100)) % en 5 h · \(Int(u.week * 100)) % semanal").font(.system(size: 11)).foregroundStyle(soft)
                    }
                    Spacer()
                    if !chat.messages.isEmpty { IconButton(icon: "square.and.pencil", label: "Conversación nueva", size: 12) { chat.clear() } }
                }.frame(height: 20)
                HStack(alignment: .bottom, spacing: 12) {
                    Hero(width: 76, height: 70)
                    if chat.messages.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("¿En qué te ayudo?").font(.system(size: 14, weight: .semibold))
                            ForEach(["Recuérdame estirarme en 20 minutos", "¿Cómo está mi Mac?", "Ordena mis descargas"], id: \.self) { s in
                                Button(L(s)) { chat.draft = s; chat.send() }.buttonStyle(Pill())
                            }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    } else { list }
                }
                field
            }
        }.onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { focused = true } }
    }
    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(chat.messages) { m in
                        VStack(alignment: m.mine ? .trailing : .leading, spacing: 3) {
                            ForEach(m.files, id: \.self) { Label(L($0), systemImage: "paperclip").font(.system(size: 11)).foregroundStyle(soft) }
                            if m.text.isEmpty { Text(L(m.searching ? "Buscando en internet…" : "Pensando…")).font(.system(size: 13)).foregroundStyle(soft).phaseAnimator([1, 0.4]) { v, o in v.opacity(o) } animation: { _ in .easeInOut(duration: 0.7) } }
                            else {
                                Text(m.text).font(.system(size: 13)).textSelection(.enabled).foregroundStyle(m.failed ? hex(0xFFB4AB) : .white)
                                    .padding(.horizontal, m.mine ? 12 : 0).padding(.vertical, m.mine ? 7 : 2)
                                    .background { if m.mine { RoundedRectangle(cornerRadius: 15).fill(raised) } }
                                // De dónde sale lo que ha buscado: cada una abre su página.
                                if !m.sources.isEmpty {
                                    HStack(spacing: 5) {
                                        ForEach(m.sources, id: \.self) { s in
                                            Button { if let u = URL(string: s.url) { NSWorkspace.shared.open(u) } } label: {
                                                Label { Text(verbatim: s.host).lineLimit(1) } icon: { Image(systemName: "link") }
                                                    .font(.system(size: 10.5, weight: .medium)).foregroundStyle(soft)
                                                    .padding(.horizontal, 8).padding(.vertical, 3.5).background(Capsule().fill(raised))
                                            }.buttonStyle(.plain).help(s.title).accessibilityLabel(L("Fuente: \(s.host)"))
                                        }
                                    }
                                }
                            }
                        }.frame(maxWidth: .infinity, alignment: m.mine ? .trailing : .leading).padding(m.mine ? .leading : .trailing, 40).transition(.soft(y: 14, scale: 1))
                    }
                    Color.clear.frame(height: 1).id("fin")
                }.animation(Ease.smooth, value: chat.messages.count)
            }
            .onChange(of: chat.messages.last?.text.count) { withAnimation(.smooth(duration: 0.25)) { proxy.scrollTo("fin", anchor: .bottom) } }
            .onAppear { proxy.scrollTo("fin", anchor: .bottom) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private var field: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !chat.files.isEmpty {
                HStack { ForEach(chat.files) { f in
                    Button { chat.files.removeAll { $0.id == f.id } } label: { Label(L(f.name), systemImage: "xmark.circle.fill").font(.system(size: 11)).lineLimit(1) }.buttonStyle(Pill()).help("Quitar")
                } }
            }
            HStack(spacing: 6) {
                TextField("Pídele algo a \(app.save.name)", text: $chat.draft).textFieldStyle(.plain).font(.system(size: 13)).focused($focused).onSubmit { chat.send() }
                IconButton(icon: "camera.viewfinder", label: "Capturar una parte de la pantalla") { chat.capture() }
                IconButton(icon: app.listening ? "waveform" : "mic.fill", label: app.listening ? "Dejar de escuchar" : "Dictar", on: app.listening) { Dictation.shared.toggle(.chat) }
                Button { chat.busy ? chat.stop() : chat.send() } label: {
                    Image(systemName: chat.busy ? "stop.fill" : "arrow.up").contentTransition(.symbolEffect(.replace)).font(.system(size: 12, weight: .bold)).foregroundStyle(.black).frame(width: 26, height: 26).background(Circle().fill(.white))
                }.buttonStyle(Press()).lift().accessibilityLabel(L(chat.busy ? "Parar" : "Enviar"))
            }.padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 5).background(Capsule().fill(hex(0x212228)))
        }
    }
}

// MARK: Agentes

struct AgentsView: View {
    @ObservedObject var agents = Agents.shared
    @ObservedObject var settings = SettingsModel.shared
    @ObservedObject var task = NewTask.shared
    @ObservedObject var memory = Memory.shared
    @ObservedObject var codex = CodexPlan.shared
    var body: some View {
        ZStack { if memory.open { MemoryView().transition(.soft(y: 10)) } else if task.open { TaskView().transition(.soft(y: 10)) } else { list.transition(.soft(y: 10)) } }.animation(Ease.smooth, value: task.open).animation(Ease.smooth, value: memory.open)
    }
    @ViewBuilder private var list: some View {
        if agents.shown.isEmpty {
            Card {
                HStack(spacing: 16) {
                    Hero(width: 96, height: 88)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Vigila a tus agentes por ti").font(.system(size: 14, weight: .semibold))
                        Text(L(settings.hooked.isEmpty ? "Verás cada paso de Claude Code, Codex o Gemini y podrás aprobar permisos sin salir de lo que haces." : "Todo conectado. Empieza una sesión nueva y la verás aquí."))
                            .font(.system(size: 12.5)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                        HStack {
                            if settings.hooked.isEmpty { Button("Conectar en Ajustes") { SettingsWindow.show() }.buttonStyle(Pill(main: true)) }
                            Button("Tarea nueva") { task.show() }.buttonStyle(Pill(main: !settings.hooked.isEmpty))
                            Button("Buscar en tus sesiones") { memory.show() }.buttonStyle(Pill())
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        } else {
            // Sin cambios, la lista ocupa todo; en cuanto toca código, se aparta y aparece a su lado.
            let seen = agents.watching, open = agents.shown.filter(agents.canReply), target = agents.replying ?? (open.count == 1 ? open[0].id : nil)
            HStack(spacing: 8) {
            Card {
                VStack(alignment: .leading, spacing: 8) {
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(agents.shown) { s in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 7) {
                                    Circle().fill(s.color).frame(width: 7, height: 7).help(L(s.label)).accessibilityLabel(L(s.label))
                                    Text(s.project).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                    if seen == nil { Text(L("\(s.agent) · \(s.label)" + (s.agent == "Codex" ? codex.usage.map { " · " + $0.short } ?? "" : ""))).font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(1) }
                                    Spacer()
                                    if seen == nil, s.plus + s.minus > 0 {
                                        Text("+\(s.plus)").foregroundStyle(hex(0x6FD6A0)).font(.system(size: 11.5)).monospacedDigit()
                                        Text("−\(s.minus)").foregroundStyle(hex(0xFF9C94)).font(.system(size: 11.5)).monospacedDigit()
                                    }
                                    if s.id != target, agents.canReply(s) { IconButton(icon: "arrowshape.turn.up.left", label: "Responder a \(s.project)", size: 12) { agents.replying = s.id } }
                                    IconButton(icon: "arrow.up.forward.app", label: [.done, .idle, .error].contains(s.state) ? "Ir a \(s.place.name) y quitarla de la lista" : "Ir a \(s.place.name)", size: 12) { agents.openTerminal(s) }
                                    IconButton(icon: "xmark", label: "Quitar de la lista. Vuelve cuando le escribas", size: 11) { agents.dismiss([s.id]) }
                                }
                                VStack(alignment: .leading, spacing: 5) { ForEach(s.steps.suffix(agents.shown.count > 1 ? 3 : seen == nil ? 5 : 8)) { st in
                                    HStack(spacing: 7) {
                                        Image(systemName: st.icon).frame(width: 15)
                                        Text(L(st.text)).lineLimit(1)
                                        if st.plus + st.minus > 0 { Text("+\(st.plus) −\(st.minus)").foregroundStyle(faint) }
                                        Spacer(minLength: 0)
                                    }.font(.system(size: 12)).foregroundStyle((st.id == s.steps.last?.id && s.state == .working) || (st.change != nil && st.change == seen?.change.id) ? .white : soft).padding(.leading, 14)
                                    .contentShape(Rectangle()).tap { if let c = st.change { agents.picked = c } }.disabled(st.change == nil).help(L(st.change == nil ? st.text : "Ver este cambio"))
                                   .transition(.soft(y: 12, scale: 1))
                                } }.animation(Ease.smooth, value: s.steps.last?.id)
                                if !s.last.isEmpty { Text(s.last).font(.system(size: 12)).lineLimit(3).foregroundStyle(.white.opacity(0.88)).padding(.leading, 14) }
                                if s.id == target, agents.canReply(s) || !(agents.drafts[s.id] ?? "").isEmpty { ReplyField(session: s).padding(.top, 3).transition(.soft(y: 8, scale: 1)) }
                            }.transition(.soft(y: 12, scale: 1))
                        }
                    }.animation(Ease.smooth, value: agents.shown.map(\.id)).animation(Ease.smooth, value: target)
                }
                HStack(spacing: 8) {
                    Button { task.show() } label: { Label("Tarea nueva", systemImage: "plus").font(.system(size: 11.5, weight: .medium)) }.buttonStyle(Pill())
                    Button { memory.show() } label: { Group { if seen == nil { Label("Buscar", systemImage: "magnifyingglass") } else { Image(systemName: "magnifyingglass") } }.font(.system(size: 11.5, weight: .medium)) }.buttonStyle(Pill()).help("Buscar en tus sesiones anteriores").accessibilityLabel("Buscar en tus sesiones anteriores")
                    if seen == nil, agents.over.count > 1 { Button("Quitar terminadas") { agents.dismiss(agents.over) }.buttonStyle(Pill()).transition(.opacity) }
                    if settings.hooked.contains("claude"), !settings.replies { Button("Activar respuestas") { SettingsWindow.show() }.buttonStyle(Pill()).help("Actualiza la conexión con Claude Code en Ajustes") }
                }
                }
            }.frame(width: seen == nil ? nil : 226)
            if let seen { Card { CodePanel(session: seen.session, change: seen.change) }.transition(.soft(x: 14)) }
            }.animation(Ease.smooth, value: seen == nil)
        }
    }
}

// MARK: Archivos

struct DropView: View {
    var body: some View {
        HStack(spacing: 8) {
            Zone(title: "Preguntar", text: "Lo lee en el chat", mood: .listen, color: hex(0x5B95FF)) { urls in
                Chat.shared.files += urls.map { Attachment(url: $0) }; NoxApp.shared.show(.chat)
            }
            Zone(title: "Tarea", text: "Para Claude Code", mood: .alert, color: hex(0xFFB02E)) { urls in NewTask.shared.take(urls); NoxApp.shared.show(.agents) }
            Zone(title: "Guardar", text: "Se queda a mano", mood: .happy, color: hex(0x4CC38A)) { Files.shared.keep($0) }
            Zone(title: "Comer", text: "Va a la Papelera", mood: .eat, color: hex(0xFF8A5C)) { Files.shared.eat($0) }
        }
    }
}
final class ZoneState: ObservableObject { @Published var over = false }
struct Zone: View {
    let title: String, text: String, mood: Mood, color: Color
    let act: @MainActor ([URL]) -> Void
    @StateObject private var state = ZoneState()
    var body: some View {
        Card(glow: state.over ? color : nil) {
            VStack(spacing: 3) {
                NoxView(mood: state.over ? mood : .idle, badge: false).frame(width: 76, height: 70)
                Text(L(title)).font(.system(size: 13, weight: .semibold)); Text(L(text)).font(.system(size: 11)).foregroundStyle(soft)
            }.frame(maxWidth: .infinity)
        }
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(state.over ? color : .clear, lineWidth: 2) }
        .scaleEffect(state.over ? 1.02 : 1).animation(Ease.quick, value: state.over)
        .onDrop(of: [.fileURL], isTargeted: Binding(get: { state.over }, set: { state.over = $0; if $0 { NoxApp.shared.dragging = true } })) { providers in
            Task { @MainActor in
                var urls: [URL] = []
                for p in providers { if let u = await Self.url(p) { urls.append(u) } }
                NoxApp.shared.dragging = false
                if !urls.isEmpty { act(urls) }
            }
            return true
        }
    }
    static func url(_ p: NSItemProvider) async -> URL? {
        await withCheckedContinuation { c in _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u) } }
    }
}

struct FilesView: View {
    @ObservedObject var files = Files.shared
    @ObservedObject var clips = Clips.shared
    @ObservedObject var app = NoxApp.shared
    private static let sides = ["A mano", "Copiado", "Capturas"]
    private func hint(_ s: String) -> some View { Text(verbatim: s).font(.system(size: 12)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true) }
    /// Los archivos que has soltado en el notch.
    @ViewBuilder private var hand: some View {
        if files.shelf.isEmpty {
            hint(L("Arrastra archivos hasta el notch para guardarlos aquí, preguntar por ellos o dárselos de comer."))
            Spacer(minLength: 0)
        } else {
            ScrollView {
                VStack(spacing: 5) { ForEach(files.shelf, id: \.self) { u in
                    HStack(spacing: 8) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: 22, height: 22)
                        Text(u.lastPathComponent).font(.system(size: 12.5)).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        IconButton(icon: "xmark", label: "Quitar de aquí", size: 10) { files.forget(u) }
                    }.contentShape(Rectangle()).onDrag { NSItemProvider(contentsOf: u) ?? NSItemProvider() }.onTapGesture(count: 2) { NSWorkspace.shared.open(u) }.transition(.soft(x: -24, scale: 1))
                } }.animation(Ease.smooth, value: files.shelf)
            }
        }
    }
    /// Lo último que has copiado: un clic lo deja otra vez listo para pegar.
    @ViewBuilder private var copied: some View {
        if !app.save.clips {
            hint(L("Nox puede guardar lo último que copias para recuperarlo con un clic. Se queda en la memoria del Mac: no se escribe en disco ni se envía a nadie, y lo que copian los gestores de contraseñas no se guarda."))
            Spacer(minLength: 0)
            Button("Activar") { app.save.clips = true }.buttonStyle(Pill(main: true))
        } else if !clips.note.isEmpty { hint(clips.note); Spacer(minLength: 0) }
        else if clips.items.isEmpty { hint(L("Copia algo y aparecerá aquí. Un clic lo deja otra vez listo para pegar.")); Spacer(minLength: 0) }
        else {
            ScrollView {
                VStack(spacing: 3) { ForEach(clips.items) { c in
                    let again = clips.just == c.id.uuidString
                    HStack(spacing: 8) {
                        if let t = c.thumb, !again { Image(nsImage: t).resizable().aspectRatio(contentMode: .fill).frame(width: 22, height: 22).clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous)) }
                        else { Image(systemName: again ? "checkmark" : c.icon).font(.system(size: 11, weight: .medium)).foregroundStyle(again ? hex(0x4CC38A) : soft).frame(width: 22, height: 22).background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(raised)) }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: c.title).font(.system(size: 12.5)).lineLimit(1).truncationMode(.tail)
                            Text(verbatim: again ? L("Copiado") : [c.from, Clips.ago(c.at, now: app.now)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 10)).foregroundStyle(again ? hex(0x4CC38A) : faint).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        IconButton(icon: "xmark", label: "Quitar de aquí", size: 10) { clips.remove(c) }
                    }.contentShape(Rectangle()).onTapGesture { clips.copy(c) }.onDrag { clips.provider(c) }.help("Clic para copiarlo otra vez; también puedes arrastrarlo").transition(.soft(x: -24, scale: 1))
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                } }.animation(Ease.smooth, value: clips.items.map(\.id))
            }
        }
    }
    /// Tus últimas capturas de pantalla.
    @ViewBuilder private var captured: some View {
        if !clips.shotNote.isEmpty { hint(clips.shotNote); Spacer(minLength: 0) } else {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 3), spacing: 5) { ForEach(clips.shots) { s in
                    ZStack {
                        raised
                        if let t = clips.thumbs[s.id] { Image(nsImage: t).resizable().aspectRatio(contentMode: .fill) }
                        if clips.just == s.id { Color.black.opacity(0.6); Label("Copiada", systemImage: "checkmark").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(hex(0x4CC38A)) }
                    }
                    .frame(maxWidth: .infinity).frame(height: 46).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous)).contentShape(Rectangle())
                    .onTapGesture(count: 2) { NSWorkspace.shared.open(s.url) }.onTapGesture { clips.copy(s) }.onDrag { NSItemProvider(contentsOf: s.url) ?? NSItemProvider() }
                    .help("Clic para copiarla, doble clic para abrirla; también puedes arrastrarla").accessibilityLabel(L("Captura, \(Clips.ago(s.date, now: app.now))")).accessibilityAddTraits(.isButton)
                } }
            }
        }
    }
    var body: some View {
        HStack(spacing: 8) {
            Card {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 11) {
                        ForEach(0..<3, id: \.self) { i in
                            Button { clips.side = i } label: { Text(L(Self.sides[i])).font(.system(size: 13, weight: .semibold)).foregroundStyle(clips.side == i ? Color.white : faint).contentShape(Rectangle()) }
                                .buttonStyle(Press()).accessibilityAddTraits(clips.side == i ? .isSelected : [])
                        }
                        Spacer(minLength: 0)
                        if clips.side == 1, app.save.clips, !clips.items.isEmpty { IconButton(icon: "trash", label: "Olvidar todo lo copiado", size: 11) { clips.clear() } }
                        if clips.side == 2 { IconButton(icon: "arrow.clockwise", label: "Volver a mirar", size: 11) { clips.loadShots() } }
                    }.frame(height: 20)
                    if clips.side == 1 { copied } else if clips.side == 2 { captured } else { hand }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .task(id: clips.side) { if clips.side == 2 { clips.loadShots() } }
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Descargas").font(.system(size: 13, weight: .semibold))
                    if !files.moves.isEmpty {
                        ScrollView { VStack(alignment: .leading, spacing: 4) { ForEach(files.groups, id: \.0) { g in
                            HStack { Text(L(g.0)); Spacer(); Text("\(g.1)").monospacedDigit().foregroundStyle(soft) }.font(.system(size: 12.5))
                        } } }
                        HStack { Button("Cancelar") { files.moves = [] }.buttonStyle(Pill()); Button("Mover \(files.moves.count)") { files.apply() }.buttonStyle(Pill(main: true)) }
                    } else {
                        Text(L(files.note.isEmpty ? "Las ordena en carpetas por tipo. Primero ves el plan." : files.note)).font(.system(size: 12)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        HStack { if files.canUndo { Button("Deshacer") { files.undo() }.buttonStyle(Pill()) }; Button("Ver plan") { files.plan() }.buttonStyle(Pill(main: true)) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: Cueva

struct CaveView: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var closet = Closet.shared
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                CaveArt()
                if app.game != nil {
                    GeometryReader { g in
                        Button { app.catchBug() } label: {
                            Circle().fill(hex(0xFFE58A)).frame(width: 13, height: 13).padding(9).background(Circle().fill(hex(0xFFE58A).opacity(0.22))).contentShape(Circle())
                                    }.buttonStyle(Press()).accessibilityLabel("Luciérnaga")
                            .position(x: app.bug.x * g.size.width, y: app.bug.y * g.size.height).animation(.easeInOut(duration: 0.35), value: app.bug)
                    }
                    VStack { HStack { Text("\(app.game ?? 0) atrapadas"); Spacer(); Text("\(app.gameLeft) s") }.font(.system(size: 12, weight: .semibold)).monospacedDigit(); Spacer() }.padding(12).allowsHitTesting(false)
                } else if !app.hunting {
                    Button { app.poke() } label: { Hero(width: 124, height: 114) }.buttonStyle(Press()).offset(y: 34).help("Acariciar a \(app.save.name)")
                }
            }.frame(width: 262).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            Card {
                if closet.open { ClosetView().transition(.soft(y: 10)) } else {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(app.save.name).font(.system(size: 15, weight: .semibold)); Spacer()
                        Text("\(app.save.title) · nivel \(app.save.level)").font(.system(size: 11.5)).foregroundStyle(soft)
                    }
                    Meter(label: "Siguiente nivel", value: app.save.progress, color: hex(0xFFD27A))
                    HStack(spacing: 14) { Meter(label: "Comida", value: app.save.hunger, color: hex(0xFF9F7C)); Meter(label: "Cariño", value: app.save.love, color: hex(0xED93B1)) }
                    HStack(spacing: 6) {
                        Button("Dar fruta (\(app.save.fruit))") { app.feed() }.buttonStyle(Pill())
                        Button("Jugar") { app.play() }.buttonStyle(Pill())
                        Button(L(app.onDesktop ? "Al notch" : "Al escritorio")) { Island.shared.toggleDesktop() }.buttonStyle(Pill())
                    }
                    HStack(spacing: 8) {
                        Button("Vestir") { closet.open = true }.buttonStyle(Pill(main: true))
                        let on = Outfit.worn(app.save.outfit).compactMap { Outfit.find($0)?.name }
                        Text(([Skin.find(app.save.skin).name] + on).map { L($0) }.joined(separator: ", ")).font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .center, spacing: 8) {
                        Text(week).font(.system(size: 11)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button("Tu semana") { Week.shared.show() }.buttonStyle(Pill()).help("Lo que habéis hecho estos siete días, con una gráfica por día")
                    }
                }.transition(.soft(y: 10))
                }
            }.animation(Ease.smooth, value: closet.open)
        }
    }
    private var week: String {
        L("Esta semana: \(app.week("concentracion")) min concentrado, \(app.week("tareas")) tareas de agentes, \(app.week("archivos")) archivos.")
    }
}

struct CaveArt: View {
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { time in
            Canvas { g, s in
                let t = time.date.timeIntervalSinceReferenceDate, h = Calendar.current.component(.hour, from: time.date)
                let day = h >= 8 && h < 20
                g.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: day ? [hex(0x3A5A86), hex(0x7C86A8)] : [hex(0x15173A), hex(0x3A2F63)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
                if day { g.fill(Path(ellipseIn: CGRect(x: s.width - 74, y: 34, width: 30, height: 30)), with: .color(hex(0xFFE6A3))) }
                else {
                    for i in 0..<14 {
                        var c = g; c.opacity = 0.45 + 0.45 * sin(t * 1.4 + Double(i) * 1.7)
                        c.fill(Path(ellipseIn: CGRect(x: CGFloat((i * 53) % 230) + 14, y: CGFloat((i * 37) % 84) + 36, width: 2, height: 2)), with: .color(.white))
                    }
                    var moon = Path(ellipseIn: CGRect(x: s.width - 76, y: 34, width: 32, height: 32))
                    moon = moon.subtracting(Path(ellipseIn: CGRect(x: s.width - 66, y: 28, width: 30, height: 30)))
                    g.fill(moon, with: .color(hex(0xFFF1CF)))
                }
                let rock = hex(0x2A2633), front = hex(0x1D1A25)
                var top = Path(); top.move(to: .zero)
                for (i, y) in [24.0, 40, 20, 52, 22, 34, 18, 46, 26, 38].enumerated() { top.addLine(to: CGPoint(x: s.width * CGFloat(i) / 9, y: y)) }
                top.addLine(to: CGPoint(x: s.width, y: 0)); top.closeSubpath()
                g.fill(top, with: .color(rock))
                var floor = Path(); floor.move(to: CGPoint(x: 0, y: s.height))
                floor.addLine(to: CGPoint(x: 0, y: s.height - 54))
                floor.addQuadCurve(to: CGPoint(x: s.width, y: s.height - 50), control: CGPoint(x: s.width / 2, y: s.height - 20)); floor.addLine(to: CGPoint(x: s.width, y: s.height)); floor.closeSubpath()
                g.fill(floor, with: .color(front))
                // Los tesoros de las cacerías, a los lados.
                let slots: [CGPoint] = [(26, 64), (236, 64), (52, 36), (210, 36), (24, 24), (238, 24), (26, 104), (236, 104), (78, 18), (184, 18), (26, 140), (236, 140)].map { CGPoint(x: $0.0, y: s.height - $0.1) }
                let tints = [hex(0xFFD27A), hex(0x8FDCAE), hex(0x8DC3F6), hex(0xF5A48C), hex(0xBBA6F5)]
                for (i, id) in app.save.items.prefix(slots.count).enumerated() {
                    var img = g.resolve(Image(systemName: id)); img.shading = .color(tints[i % tints.count])
                    let k = 22 / max(img.size.width, img.size.height)
                    g.draw(img, in: CGRect(x: slots[i].x - img.size.width * k / 2, y: slots[i].y - img.size.height * k / 2, width: img.size.width * k, height: img.size.height * k))
                }
            }
        }.accessibilityLabel("Cueva con \(app.save.items.count) de \(Prize.all.count) objetos")
    }
}
