// Estado de la app, de la mascota y lo que se guarda en disco.
import AppKit
import SwiftUI

struct Reminder: Codable, Identifiable { var id = UUID(); var text: String; var date: Date }
/// Una cuenta atrás: cuándo acaba y cuánto duraba, para pintar lo que lleva.
struct Countdown: Codable, Identifiable, Equatable {
    var id = UUID()
    var label = ""
    var end: Date
    var seconds: Double
    /// «4:32», «1:05:00»: lo que queda.
    static func clock(_ left: Double) -> String {
        let s = max(0, Int(left.rounded(.up)))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
    /// «10 min», «90 s», «1 h 30 min»: lo que duraba, dicho en corto.
    static func span(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        if s < 60 || (s < 120 && s % 60 != 0) { return "\(s) s" }
        let m = s / 60
        return m >= 60 ? (m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min") : "\(m) min"
    }
}

struct Save: Codable {
    var name = "Nox", xp = 0, hunger = 0.8, love = 0.6, fruit = 3
    var skin = "coral", outfit = "none"
    var items: [String] = [], shelf: [String] = [], reminders: [Reminder] = []
    var habits: [String: Int] = [:]
    var days: [String: [String: Int]] = [:]
    var lastSeen = Date(), born = Date()
    var focusEnd: Date? = nil, focusMinutes = 0
    var sound = true, openOnHover = false, hideIdle = true, haptics = true, breakMinutes = 50
    var player = true, polish = false, mail = false, github = false
    var mailRules: [MailRule] = []
    var telegram = false, telegramChat: Int64 = 0
    var dock = false
    var provider = "", model = "claude-opus-5-6", otherModel: [String: String] = [:], localURL: [String: String] = [:]
    var desktopX: Double? = nil, desktopY: Double? = nil
    var welcomed = false        // ya vio la bienvenida, o la saltó
    /// En una pantalla sin notch: "tab" (una pestaña pequeña siempre a la vista), "bar" (la barra entera) o "hover" (nada hasta subir el cursor).
    var flat = "tab"
    /// Lo que se ve al enchufar el Mac: "rayo", "liquido", "aurora" o "none" (solo el gesto de Nox).
    var plug = "rayo"
    /// Al abrir la tapa (o despertar el Mac), Nox baja a saludar.
    var hello = true
    /// Las otras escenas de la isla: batería baja, unos auriculares que se conectan y un agente que termina.
    var low = true, buds = true, cheer = true
    /// El chat busca en internet cuando hace falta. Con tu plan de Claude va incluido; con clave de API se cobra aparte, así que ahí empieza apagado.
    var webSearch = true, webPaid = false
    /// La pantalla donde vive, por su nombre. Vacío: la que tiene notch y, si no hay, la principal.
    var screen = ""
    var words: [Swap] = [], wakeHeard: [String] = [], ear = false, aloud = true, voice = ""
    var morning = true, morningHour = 7, morningDay = "", morningAt: Date? = nil
    /// El resumen de la semana, los domingos por la tarde. `weekDay`: el domingo del último que se avisó.
    var weekly = true, weekDay = ""
    /// Guardar lo último que copias. Empieza apagado: leer el portapapeles es cosa tuya decidirlo.
    var clips = false
    /// Los repos de GitHub que has clonado desde «Tarea nueva» («dueño/nombre» → carpeta) y la carpeta donde se guardan.
    var clones: [String: String] = [:], cloneDir = ""
    /// Más escenas: un recordatorio que vence, una pantalla que se conecta y la despedida al final de la jornada.
    var remind = true, screens = true, dayEnd = true, dayEndHour = 19, dayEndDay = ""
    /// Avisar cuando termina una descarga. Apagado de entrada: para saberlo hay que mirar tu carpeta de Descargas, y macOS pide permiso.
    var downloads = false
    /// Lo que se ve a cada lado del notch cerrado (los id de `Widget`), la ciudad del tiempo y en qué grados.
    var widgetLeft = "nox", widgetRight = "auto"
    /// Un segundo widget por lado, que se turna con el primero; "none" es no turnarse.
    var widgetLeft2 = "none", widgetRight2 = "none"
    var place: Weather.Place? = nil
    var fahrenheit = false
    /// Las pestañas del panel: las de cada lado del notch, en su orden, y las escondidas. Se leen siempre a través de `layout`, que las deja en orden.
    var tabsLeft: [String] = Tab.left.map(\.rawValue), tabsRight: [String] = Tab.right.map(\.rawValue), tabsHidden: [String] = []
    /// El emblema de la frente de Nox adulto: "auto", "none" o una de sus formas.
    var mark = "auto"
    /// Enseñar el volumen en la isla al cambiarlo, y si además Nox atiende las teclas de volumen para que no salga el aviso de macOS.
    var volumeHud = true, volumeKeys = false
    /// Las cuentas atrás en marcha, la que antes acaba primero.
    var timers: [Countdown] = []
    var chatKey = Combo.chat, voiceKey = Combo.voice, chatOff = false, voiceOff = false
    var updates = true, updateAsked: Date? = nil, updateSeen = ""
    /// Qué se hace con lo dictado antes de pegarlo: "" (lo que diga `polish`), "tal", "pulir", "traducir" o "prompt".
    var voiceStyle = "", voiceInto = "en", voiceApps: [String: Int] = [:], voiceLocale = ""
    var style: String { voiceStyle.isEmpty ? (polish ? "pulir" : "tal") : voiceStyle }

    var level: Int { 1 + Int((Double(xp) / 20).squareRoot()) }
    /// Avance dentro del nivel, de 0 a 1.
    var progress: Double {
        let a = Double((level - 1) * (level - 1) * 20), b = Double(level * level * 20)
        return (Double(xp) - a) / (b - a)
    }
    var stage: Stage { level < 3 ? .baby : level < 6 ? .young : .adult }
    static let forms: [String: (name: String, icon: String)] = [
        "night": ("nocturno", "moon.fill"), "maker": ("creador", "hammer.fill"),
        "zen": ("sereno", "leaf.fill"), "play": ("juguetón", "star.fill"),
    ]
    var form: String? { habits.filter { Self.forms[$0.key] != nil }.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key }
    /// El emblema de la frente: el de tu forma ("auto"), uno que elijas (la clave de `forms`) o ninguno ("none").
    var emblem: String? { mark == "none" ? nil : Self.forms[mark]?.icon ?? form.flatMap { Self.forms[$0]?.icon } }
    static let marks: [(id: String, name: String, icon: String)] = [("auto", "El que me toque", "wand.and.stars"), ("night", "Nocturno", "moon.fill"), ("maker", "Creador", "hammer.fill"),
                                                                    ("zen", "Sereno", "leaf.fill"), ("play", "Juguetón", "star.fill"), ("none", "Ninguno", "circle.slash")]
    var title: String {
        switch stage {
        case .baby: return L("Cría")
        case .young: return L("Joven")
        case .adult: return L("Adulto " + (form.flatMap { Self.forms[$0]?.name } ?? ""))
        }
    }
}

enum Store {
    static let home: URL = {
        let env = ProcessInfo.processInfo.environment["NOX_HOME"]
        let url = env.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Nox")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return url
    }()
    static var file: URL { home.appendingPathComponent("state.json") }

    static func load() -> Save {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: file) else { return Save() }
        // Los campos que falten (versiones anteriores) toman su valor por defecto.
        if var base = json(Save()), let saved = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            base.merge(saved) { $1 }
            if let merged = try? JSONSerialization.data(withJSONObject: base), let s = try? dec.decode(Save.self, from: merged) { return s }
        }
        // Ilegible: se aparta en vez de sobrescribirlo.
        try? FileManager.default.moveItem(at: file, to: home.appendingPathComponent("state-dañado-\(Int(Date().timeIntervalSince1970)).json"))
        return Save()
    }
    static func write(_ s: Save) {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(s) { try? d.write(to: file, options: .atomic) }
    }
    private static func json(_ s: Save) -> [String: Any]? {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        return (try? enc.encode(s)).flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
    }
}

enum Tab: String, CaseIterable {
    case home, chat, agents, day, files, cave, mac, music, voice, mail, github
    static let left: [Tab] = [.home, .chat, .agents, .day, .files, .cave], right: [Tab] = [.mac, .music, .voice, .mail, .github]
    var icon: String {
        ["home": "house.fill", "chat": "bubble.left.fill", "agents": "terminal.fill", "day": "calendar", "files": "tray.fill", "cave": "moon.stars.fill", "mac": "switch.2",
         "music": "music.note", "voice": "waveform", "mail": "envelope.fill", "github": "arrow.triangle.branch"][rawValue]!
    }
    var title: String {
        ["home": "Inicio", "chat": "Chat", "agents": "Agentes", "day": "Tu día", "files": "Archivos", "cave": "La cueva", "mac": "Controles",
         "music": "Música", "voice": "Voz y notas", "mail": "Correo", "github": "GitHub"][rawValue]!
    }
}

/// Las pestañas del panel tal como las has dejado: a cada lado del notch, en su orden, y las que has escondido.
struct TabLayout: Equatable {
    private(set) var left: [Tab], right: [Tab], hidden: [Tab]
    /// Lo que cabe a cada lado: a la derecha una menos, que ahí va el engranaje.
    static let room = (left: 6, right: 5)
    static let standard = TabLayout(left: Tab.left.map(\.rawValue), right: Tab.right.map(\.rawValue), hidden: [])
    /// Pone orden en lo guardado: fuera lo desconocido y lo repetido, las pestañas que no estaban (las de una versión nueva) a su lado de siempre,
    /// Inicio siempre a la vista y nada que no quepa.
    init(left l: [String], right r: [String], hidden h: [String]) {
        var seen = Set<Tab>()
        func pick(_ raw: [String]) -> [Tab] { raw.compactMap { Tab(rawValue: $0) }.filter { seen.insert($0).inserted } }
        left = pick(l); right = pick(r); hidden = pick(h).filter { $0 != .home }
        for t in Tab.allCases where !left.contains(t) && !right.contains(t) && !hidden.contains(t) {
            if t == .home { left.insert(t, at: 0) } else if Tab.left.contains(t) { left.append(t) } else { right.append(t) }
        }
        while left.count > Self.room.left, let t = left.last(where: { $0 != .home }) { left.removeAll { $0 == t }; if right.count < Self.room.right { right.append(t) } else { hidden.append(t) } }
        while right.count > Self.room.right, let t = right.last(where: { $0 != .home }) { right.removeAll { $0 == t }; if left.count < Self.room.left { left.append(t) } else { hidden.append(t) } }
    }
    var shown: [Tab] { left + right }
    func onLeft(_ t: Tab) -> Bool { left.contains(t) }
    /// Inicio no se esconde: es donde salen la bienvenida y los resúmenes.
    func canHide(_ t: Tab) -> Bool { t != .home && shown.contains(t) }
    var hasRoom: Bool { left.count < Self.room.left || right.count < Self.room.right }
    func canFlip(_ t: Tab) -> Bool { left.contains(t) ? right.count < Self.room.right : right.contains(t) && left.count < Self.room.left }
    func canMove(_ t: Tab, by d: Int) -> Bool {
        let side = left.contains(t) ? left : right
        guard let i = side.firstIndex(of: t) else { return false }
        return side.indices.contains(i + d)
    }
    mutating func hide(_ t: Tab) { guard canHide(t) else { return }; left.removeAll { $0 == t }; right.removeAll { $0 == t }; hidden.append(t) }
    /// Vuelve a su lado de siempre si cabe; si no, al otro.
    mutating func show(_ t: Tab) {
        guard hidden.contains(t), hasRoom else { return }
        hidden.removeAll { $0 == t }
        let home = Tab.left.contains(t)
        if home ? left.count < Self.room.left : right.count >= Self.room.right { left.append(t) } else { right.append(t) }
    }
    /// Un puesto antes (−1) o después (+1) dentro de su lado.
    mutating func move(_ t: Tab, by d: Int) {
        guard canMove(t, by: d) else { return }
        if let i = left.firstIndex(of: t) { left.swapAt(i, i + d) } else if let i = right.firstIndex(of: t) { right.swapAt(i, i + d) }
    }
    /// Al otro lado del notch, y pegada a él: la primera de la derecha o la última de la izquierda.
    mutating func flip(_ t: Tab) {
        guard canFlip(t) else { return }
        if left.contains(t) { left.removeAll { $0 == t }; right.insert(t, at: 0) } else { right.removeAll { $0 == t }; left.append(t) }
    }
}
extension Save {
    var layout: TabLayout {
        get { TabLayout(left: tabsLeft, right: tabsRight, hidden: tabsHidden) }
        set { tabsLeft = newValue.left.map(\.rawValue); tabsRight = newValue.right.map(\.rawValue); tabsHidden = newValue.hidden.map(\.rawValue) }
    }
}

struct Toast: Identifiable {
    let id = UUID()
    var title: String, text: String, mood: Mood = .happy
    var button: String? = nil
    var action: (() -> Void)? = nil
    var closed: (() -> Void)? = nil      // al cerrarlo con la equis
    var seconds: Double = 7
}

/// Cómo se deja ver Nox en una pantalla sin notch.
enum Flat {
    static let all: [(id: String, name: String, hint: String)] = [
        ("tab", "Pestaña", "Una pestaña pequeña siempre a la vista"), ("bar", "Barra", "La barra entera siempre a la vista"), ("hover", "Escondido", "Nada hasta que subes el cursor"),
    ]
}

struct Prize { let id: String, name: String
    static let all = [
        Prize(id: "lamp.table.fill", name: "Lámpara"), Prize(id: "leaf.fill", name: "Planta"), Prize(id: "book.fill", name: "Libro"),
        Prize(id: "cup.and.saucer.fill", name: "Taza"), Prize(id: "guitars.fill", name: "Guitarra"), Prize(id: "camera.macro", name: "Flor"),
        Prize(id: "globe.desk.fill", name: "Globo"), Prize(id: "fish.fill", name: "Pez"), Prize(id: "umbrella.fill", name: "Paraguas"),
        Prize(id: "gift.fill", name: "Regalo"), Prize(id: "diamond.fill", name: "Cristal"), Prize(id: "trophy.fill", name: "Trofeo"),
    ]
    static func name(_ id: String) -> String { all.first { $0.id == id }?.name ?? "Objeto" }
}

@MainActor
final class NoxApp: ObservableObject {
    static let shared = NoxApp()

    @Published var save = Store.load() { didSet { dirty = true } }
    @Published var open = false {
        didSet {
            guard open != oldValue else { return }
            bloom = false
            // Un fotograma después de montar el panel, la silueta empieza a crecer: así el trabajo de montarlo no se come el arranque de la animación.
            if open { DispatchQueue.main.asyncAfter(deadline: .now() + 0.016) { MainActor.assumeIsolated { if self.open { self.bloom = true } } } }
        }
    }
    @Published var bloom = false
    @Published var peek = false
    @Published var tab = Tab.home {
        willSet { if newValue != .home, Morning.shared.open { Morning.shared.open = false }; if newValue != tab { let order = save.layout.shown + save.layout.hidden; if let a = order.firstIndex(of: tab), let b = order.firstIndex(of: newValue) { direction = b > a ? 1 : -1 } } }
    }
    private(set) var direction = 1.0     // hacia dónde se mueve el cambio de pestaña
    @Published var toast: Toast?
    @Published var dragging = false
    @Published var onDesktop = false
    @Published var flash: Mood?          // emoción pasajera
    @Published var listening = false
    @Published var game: Int?            // luciérnagas atrapadas
    @Published var bug = CGPoint(x: 0.5, y: 0.5)
    @Published var now = Date()
    @Published var notch = CGSize(width: 200, height: 32)
    var hasNotch = true
    /// Cuando no pasa nada se quita de en medio: detrás del notch o, sin notch, según el estilo elegido.
    var hides: Bool { hasNotch ? save.hideIdle : save.flat != "bar" }

    var look: CGSize = .zero
    private var dirty = false
    private var flashEnd = Date.distantPast
    private var toastEnd = Date.distantPast
    private var clicks: [Date] = []
    private var lastPet = Date.distantPast
    private var activeSeconds = 0.0
    private var warnedBattery = false

    private init() {
        let hours = Date().timeIntervalSince(save.lastSeen) / 3600
        if hours > 0 { save.hunger = max(0.05, save.hunger - hours * 0.03); save.love = max(0.15, save.love - hours * 0.008) }
        save.lastSeen = Date()
    }

    // MARK: Ánimo

    var hunting: Bool { save.focusEnd != nil }
    /// Hay algo que enseñar arriba. Si no, Nox se esconde detrás del notch.
    var active: Bool {
        !hides || hunting || !save.timers.isEmpty || Agents.shared.busy || !Agents.shared.asks.isEmpty || Chat.shared.busy || Music.shared.playing || Recorder.shared.on || Recorder.shared.busy
    }
    var mood: Mood {
        if let flash { return flash }
        if !Agents.shared.asks.isEmpty { return .alert }
        if listening { return .listen }
        if Chat.shared.busy || Agents.shared.busy { return .think }
        if Recorder.shared.on { return .listen }
        let mac = MacInfo.shared
        if mac.battery < 0.12 && !mac.charging { return .weak }
        if mac.cpu > 0.85 { return .hot }
        if Music.shared.playing { return .dance }
        if save.hunger < 0.15 { return .sad }
        if mac.idle > 240 { return .sleep }
        return .idle
    }
    var moodName: String {
        let names: [Mood: String] = [
            .idle: "Todo tranquilo", .happy: "Contento", .think: "Trabajando", .alert: "Te necesita", .sleep: "Durmiendo", .love: "Le encantas",
            .dizzy: "Mareado", .eat: "Comiendo", .hot: "Tu Mac va a tope", .weak: "Queda poca batería", .dance: "Bailando", .listen: "Te escucha", .sad: "Tiene hambre",
        ]
        return L(names[mood]!)
    }
    func feel(_ m: Mood, _ seconds: Double = 2) { flash = m; flashEnd = Date().addingTimeInterval(seconds) }

    // MARK: Progreso

    static let dayFormat: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f }()
    func gain(_ xp: Int, habit: String? = nil, count: String? = nil, by n: Int = 1) {
        let before = save.level, stage = save.stage
        save.xp += xp
        if let habit { save.habits[habit, default: 0] += 1 }
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= 22 || hour < 6 { save.habits["night", default: 0] += 1 }
        if let count { save.days[Self.dayFormat.string(from: Date()), default: [:]][count, default: 0] += n }
        guard save.level > before else { return }
        if save.stage != stage {
            say(Toast(title: "¡\(save.name) ha evolucionado!", text: "Ahora es \(save.title.lowercased()).", mood: .love, seconds: 10))
        } else {
            let new = Outfit.all.filter { $0.level > before && $0.level <= save.level }.map(\.name)
            say(Toast(title: "Nivel \(save.level)", text: new.isEmpty ? "\(save.name) crece contigo." : "Desbloqueaste: \(new.joined(separator: ", ").lowercased()).", mood: .happy))
        }
        Sound.play(.level)
    }
    /// Suma a un contador del día sin dar experiencia.
    func tally(_ key: String, _ n: Int) { if n > 0 { save.days[Self.dayFormat.string(from: Date()), default: [:]][key, default: 0] += n } }
    func total(_ key: String) -> Int { save.days.values.reduce(0) { $0 + ($1[key] ?? 0) } }
    /// Días seguidos con al menos uno; hoy puede estar aún vacío sin romper la racha.
    func streak(_ key: String, today: Date = Date()) -> Int {
        var n = 0, d = today
        func has(_ d: Date) -> Bool { (save.days[Self.dayFormat.string(from: d)]?[key] ?? 0) > 0 }
        if !has(d) { d = Calendar.current.date(byAdding: .day, value: -1, to: d)! }
        while has(d) { n += 1; d = Calendar.current.date(byAdding: .day, value: -1, to: d)! }
        return n
    }
    func week(_ key: String) -> Int {
        (0..<7).reduce(0) { sum, d in
            sum + (save.days[Self.dayFormat.string(from: Calendar.current.date(byAdding: .day, value: -d, to: Date())!)]?[key] ?? 0)
        }
    }

    // MARK: Mimos, comida y juego

    func poke() {
        let t = Date()
        clicks = clicks.filter { t.timeIntervalSince($0) < 1.6 } + [t]
        if clicks.count >= 5 { clicks = []; feel(.dizzy, 4); Sound.play(.dizzy); return }
        feel(.love, 1.8); Sound.play(.pet)
        save.love = min(1, save.love + 0.03)
        if t.timeIntervalSince(lastPet) > 60 { lastPet = t; gain(1, habit: "play", count: "mimos") }
    }
    func feed() {
        guard save.fruit > 0 else { say(Toast(title: "No queda fruta", text: "Ganas más cazando concentrado o terminando tareas.", mood: .sad)); return }
        guard save.hunger < 0.98 else { say(Toast(title: "Está lleno", text: "Guárdale la fruta para luego.", mood: .happy)); return }
        save.fruit -= 1; save.hunger = min(1, save.hunger + 0.25)
        feel(.eat, 2.4); Sound.play(.eat); gain(2)
    }
    func play() { game = 0; gameEnd = Date().addingTimeInterval(20); moveBug() }
    private var gameEnd = Date.distantPast
    private var bugMoved = Date.distantPast
    var gameLeft: Int { max(0, Int(gameEnd.timeIntervalSince(now).rounded(.up))) }
    func moveBug() { bugMoved = Date(); bug = CGPoint(x: .random(in: 0.08...0.92), y: .random(in: 0.12...0.88)) }
    func catchBug() { guard let g = game else { return }; game = g + 1; Sound.play(.pop); feel(.happy, 0.6); moveBug() }

    // MARK: Caza (concentración)

    /// Pone una cuenta atrás. Sigue en marcha aunque cierres Nox: al volver, si ya pasó, avisa.
    @discardableResult func startTimer(_ seconds: Double, label: String = "") -> Countdown {
        let s = min(24 * 3600, max(1, seconds)), c = Countdown(label: label, end: Date().addingTimeInterval(s), seconds: s)
        save.timers.append(c); save.timers.sort { $0.end < $1.end }; now = Date()
        Sound.play(.start)
        return c
    }
    func stopTimers() { save.timers.removeAll(); now = Date() }
    /// Un minuto más para la que antes acaba.
    func extendTimer(_ seconds: Double = 60) {
        guard !save.timers.isEmpty else { return }
        save.timers[0].end.addTimeInterval(seconds); save.timers[0].seconds += seconds; save.timers.sort { $0.end < $1.end }; now = Date()
    }
    func hunt(_ minutes: Int) {
        save.focusMinutes = minutes; save.focusEnd = Date().addingTimeInterval(Double(minutes) * 60)
        Sound.play(.start)
        say(Toast(title: "\(save.name) sale de caza", text: "Vuelve en \(minutes) minutos. A por ello.", mood: .happy, seconds: 4))
    }
    func stopHunt() {
        save.focusEnd = nil
        say(Toast(title: "\(save.name) ha vuelto antes", text: "Sin presa esta vez, y no pasa nada.", mood: .idle, seconds: 4))
    }
    private func finishHunt() {
        let m = save.focusMinutes
        save.focusEnd = nil; save.fruit += 1; activeSeconds = 0
        gain(max(5, m / 2), habit: "zen", count: "concentracion", by: m)
        var text = "Trae una fruta para la cueva."
        // Las cazas de prueba muy cortas no dan objetos.
        if m >= 10, let p = Prize.all.filter({ !save.items.contains($0.id) }).randomElement() {
            save.items.append(p.id); text = "Te trae: \(p.name.lowercased()). Mírala en la cueva."
            if p.name == "Libro" || p.name == "Globo" || p.name == "Pez" || p.name == "Paraguas" || p.name == "Regalo" || p.name == "Cristal" || p.name == "Trofeo" {
                text = "Te trae: \(p.name.lowercased()). Míralo en la cueva."
            }
        }
        say(Toast(title: "\(m) minutos concentrado", text: text, mood: .happy, seconds: 12)); Sound.play(.level)
    }

    // MARK: Avisos

    private var waiting: [(toast: Toast, at: Date)] = []
    private var toastStart = Date.distantPast
    private var rung: Set<UUID> = []
    /// Un aviso cada vez. Si ya hay uno, o el panel está abierto y no se vería, espera su turno en vez de pisar al otro.
    func say(_ t: Toast) {
        if toast == nil, !open, !Charge.shared.on { present(t) } else { waiting.append((t, Date())); if waiting.count > 8 { waiting.removeFirst() } }
    }
    private func present(_ t: Toast) { toast = t; toastStart = Date(); toastEnd = toastStart.addingTimeInterval(t.seconds); feel(t.mood, min(t.seconds, 4)) }
    private func turn(_ t: Date) {
        if let cur = toast, !peek, !open {
            if t > toastEnd { toast = nil }
            else if !waiting.isEmpty, t.timeIntervalSince(toastStart) > 4 {
                // Cede el sitio; si tenía un botón, vuelve a la cola con el tiempo que le quedaba.
                if cur.button != nil { var again = cur; again.seconds = toastEnd.timeIntervalSince(t); waiting.append((again, t)) }
                toast = nil
            }
        }
        // Los que solo informaban caducan pronto; los que piden algo esperan.
        while toast == nil, !open, !Charge.shared.on, !waiting.isEmpty {
            let w = waiting.removeFirst()
            if w.toast.button != nil || t.timeIntervalSince(w.at) < 8 { present(w.toast) }
        }
    }
    /// Sin decir nada, se queda el teclado salvo que lo de delante esté a pantalla completa; `true` es que lo has pedido tú (el atajo del chat).
    func show(_ t: Tab, focus: Bool? = nil) {
        tab = t; toast = nil; open = true
        // Sin quedarse el teclado no hay nada que decidir ahora: lo de pantalla completa se mira aparte, sin frenar la apertura.
        if focus == false { Island.shared.mindLater(); return }
        let over = Island.shared.mind()
        if focus ?? !over { Island.shared.focus() }
    }
    func close() {
        // Dictando en el chat, cerrar también suelta el micrófono.
        if listening, !Dictation.shared.floating { Dictation.shared.finish() }
        Agents.shared.pinned = false; Agents.shared.picked = nil; Closet.shared.open = false
        Morning.shared.open = false; Week.shared.open = false; Memory.shared.open = false; Memory.shared.picked = nil; WordBook.shared.open = false; WordBook.shared.clear()
        Speaker.shared.stop(); Ear.shared.release()
        open = false; peek = false; game = nil; Island.shared.unfocus(); Island.shared.settle()
    }

    /// Una vez por segundo.
    func second() {
        let t = Date()
        // En reposo basta con refrescar el reloj de vez en cuando.
        // Con dos widgets turnándose en un lado, también en cada relevo.
        let relay = Widget.turning && Int(t.timeIntervalSince1970 / Widget.turn) != Int(now.timeIntervalSince1970 / Widget.turn)
        if open || hunting || Recorder.shared.on || relay || !save.timers.isEmpty || t.timeIntervalSince(now) >= 20 || Int(t.timeIntervalSince1970) / 60 != Int(now.timeIntervalSince1970) / 60 { now = t }
        if flash != nil, t > flashEnd { flash = nil }
        turn(t); Ear.shared.tick()
        if save.clips { Clips.shared.tick() }
        if let end = save.focusEnd, t >= end { finishHunt() }
        if game != nil {
            if t >= gameEnd, let g = game {
                game = nil; save.love = min(1, save.love + 0.05)
                gain(min(10, g), habit: "play", count: "juegos")
                say(Toast(title: "\(g) luciérnagas", text: g > 12 ? "¡Menudos reflejos!" : "¿Otra ronda?", mood: .happy, seconds: 5))
            } else if t.timeIntervalSince(bugMoved) > 1.3 { moveBug() }
        }
        // Una cuenta atrás que llega a cero: suena, con su escena si hay sitio, y deja un aviso por si no estabas mirando.
        for c in save.timers where c.end <= t {
            save.timers.removeAll { $0.id == c.id }
            let what = c.label.isEmpty ? Countdown.span(c.seconds) : c.label
            if save.remind, Charge.shared.free { Charge.shared.timeUp(what, at: c.end, sound: true) } else { Sound.play(.alert) }
            say(Toast(title: "Se acabó el tiempo", text: L("Temporizador") + " · " + what, mood: .alert, button: "Otra vez", action: { self.startTimer(c.seconds, label: c.label) }, seconds: 30))
        }
        // El recordatorio sigue en la lista hasta que lo das por hecho o lo cierras: si no llegas a verlo, no se pierde.
        for r in save.reminders where r.date <= t && !rung.contains(r.id) {
            rung.insert(r.id)
            let done = { self.save.reminders.removeAll { $0.id == r.id } }
            // Con sitio, primero suena la campana; el aviso con su botón sale en cuanto acaba.
            if save.remind, Charge.shared.free { Charge.shared.remind(r.text, at: r.date, sound: true) } else { Sound.play(.alert) }
            say(Toast(title: "Recordatorio", text: r.text, mood: .alert, button: "Hecho", action: { done(); self.save.fruit += 1; self.gain(2) }, closed: done, seconds: 60))
        }
        if dirty { dirty = false; save.lastSeen = t; dirty = false; Store.write(save) }
    }
    private var beats = 0
    /// Cada cinco segundos.
    func slow() {
        let mac = MacInfo.shared
        mac.refresh()
        Weather.shared.tick(); Controls.shared.tick()
        beats += 1
        if beats % 12 == 0 { save.hunger = max(0.05, save.hunger - 60.0 / 3600 * 0.03) }
        if mac.idle < 120 { activeSeconds += 5 } else if mac.idle > 180 { activeSeconds = 0 }
        if save.breakMinutes > 0, activeSeconds > Double(save.breakMinutes) * 60, !hunting {
            activeSeconds = 0
            say(Toast(title: "Llevas \(save.breakMinutes) minutos seguidos", text: "Estira las alas un momento.", mood: .weak, seconds: 12))
        }
        if mac.battery < 0.12, !mac.charging, !warnedBattery {
            warnedBattery = true; mac.low()
        } else if mac.charging { warnedBattery = false }
        Day.shared.check()
        Agents.shared.prune()
        if save.ear { Ear.shared.sync() }
        Morning.shared.check(); Week.shared.check(); Week.shared.goodbye()
        if save.downloads { Files.shared.watch() }
        GitHub.shared.tick()
    }
    func flushSave() { save.lastSeen = Date(); Store.write(save) }
}

/// Sonidos propios, sintetizados al vuelo.
enum Sound {
    case pet, pop, eat, dizzy, alert, done, level, start, zap
    private static var playing: [NSSound] = []

    @MainActor static func play(_ s: Sound) {
        guard NoxApp.shared.save.sound else { return }
        let notes: [(Double, Double)]
        switch s {
        case .pet: notes = [(880, 0.07), (1175, 0.10)]
        case .pop: notes = [(1320, 0.05)]
        case .eat: notes = [(330, 0.05), (0, 0.05), (392, 0.05), (0, 0.05), (330, 0.06)]
        case .dizzy: notes = [(700, 0.08), (620, 0.08), (540, 0.08), (460, 0.12)]
        case .alert: notes = [(784, 0.10), (0, 0.04), (1047, 0.16)]
        case .done: notes = [(659, 0.08), (880, 0.14)]
        case .level: notes = [(523, 0.08), (659, 0.08), (784, 0.08), (1047, 0.2)]
        case .start: notes = [(523, 0.08), (784, 0.14)]
        case .zap: notes = [(1976, 0.025), (1245, 0.025), (2349, 0.03), (988, 0.04), (0, 0.05), (659, 0.07), (988, 0.16)]
        }
        guard let sound = NSSound(data: wav(notes)) else { return }
        sound.volume = 0.35
        playing = playing.filter(\.isPlaying) + [sound]
        sound.play()
    }
    private static func wav(_ notes: [(Double, Double)]) -> Data {
        let rate = 44100.0
        var pcm: [Int16] = []
        for (f, d) in notes {
            let n = Int(d * rate)
            for i in 0..<n {
                let t = Double(i) / rate, env = min(1, t / 0.006) * min(1, Double(n - i) / rate / 0.03)
                let v = f == 0 ? 0 : (sin(2 * .pi * f * t) + 0.25 * sin(4 * .pi * f * t)) / 1.25
                pcm.append(Int16(v * env * 22000))
            }
        }
        var d = Data()
        func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: "RIFF".utf8); u32(36 + pcm.count * 2); d.append(contentsOf: "WAVEfmt ".utf8)
        u32(16); u16(1); u16(1); u32(44100); u32(88200); u16(2); u16(16)
        d.append(contentsOf: "data".utf8); u32(pcm.count * 2)
        pcm.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
}
