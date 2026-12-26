// Los widgets del notch: lo que se ve a cada lado cuando está cerrado, y el tiempo que hace.
import SwiftUI

struct Widget: Identifiable, Equatable {
    let id: String, name: String, icon: String
    static let all: [Widget] = [
        Widget(id: "nox", name: "Nox", icon: "pawprint.fill"),
        Widget(id: "auto", name: "Lo que toque", icon: "wand.and.stars"),
        Widget(id: "battery", name: "Batería", icon: "battery.75percent"),
        Widget(id: "clock", name: "Hora", icon: "clock.fill"),
        Widget(id: "weather", name: "Tiempo", icon: "cloud.sun.fill"),
        Widget(id: "cpu", name: "Procesador", icon: "cpu"),
        Widget(id: "memory", name: "Memoria", icon: "memorychip"),
        Widget(id: "date", name: "Fecha", icon: "calendar"),
        Widget(id: "next", name: "Lo siguiente del día", icon: "bell.fill"),
        Widget(id: "music", name: "Música", icon: "music.note"),
        Widget(id: "volume", name: "Volumen", icon: "speaker.wave.2.fill"),
        Widget(id: "net", name: "Velocidad de red", icon: "arrow.down.circle"),
        Widget(id: "disk", name: "Espacio libre", icon: "internaldrive"),
        Widget(id: "weekday", name: "Día de la semana", icon: "calendar.day.timeline.left"),
        Widget(id: "reminders", name: "Recordatorios", icon: "bell.badge.fill"),
        Widget(id: "mail", name: "Correo sin leer", icon: "envelope.fill"),
        Widget(id: "github", name: "Pull requests", icon: "arrow.triangle.branch"),
        Widget(id: "awake", name: "No dormir", icon: "cup.and.saucer.fill"),
        Widget(id: "timer", name: "Temporizador", icon: "timer"),
        Widget(id: "none", name: "Nada", icon: "circle.slash"),
    ]
    /// A la izquierda puede ir Nox; a la derecha, «lo que toque», que va cambiando solo según lo que pase.
    static let left: [Widget] = all.filter { $0.id != "auto" }
    static let right: [Widget] = all.filter { $0.id != "nox" }
    static func known(_ id: String, _ list: [Widget], or fallback: String) -> String { list.contains { $0.id == id } ? id : fallback }
    /// Lo que puede turnarse con el widget de un lado: cualquiera menos Nox y «lo que toque»; «Nada» es no turnarse.
    static let extra: [Widget] = all.filter { $0.id != "nox" && $0.id != "auto" }
    /// Cada cuánto cambia un lado que tiene dos widgets.
    static let turn = 8.0
    /// El que toca ahora en un lado: el principal o, si has puesto otro, el que le releva a ratos.
    static func current(_ main: String, _ other: String, at t: Date) -> String {
        let second = known(other, extra, or: "none")
        return second == "none" || second == main || Int(t.timeIntervalSince1970 / turn) % 2 == 0 ? main : second
    }
    /// Lo que se ve a la derecha. Un agente trabajando no se pierde por haber fijado otro widget: se turna con él,
    /// y si acaba de guardar cambios o te está esperando, pasa delante. Con «lo que toque» ya sale él solo.
    /// Una cuenta atrás en marcha (`timer`: los segundos que le quedan) también se turna, y en los últimos diez segundos se queda fija.
    static func right(main: String, second: String, auto: String, agents: Bool, urgent: Bool, timer: Double? = nil, at t: Date) -> String {
        let m = known(main, right, or: "auto"), s = known(second, extra, or: "none")
        if let timer, timer <= 10 { return "timer" }
        if urgent { return "agents" }
        var turns = [m == "auto" ? auto : m]
        if s != "none", s != m { turns.append(s) }
        if timer != nil, !turns.contains("timer") { turns.append("timer") }
        if agents, !turns.contains("agents") { turns.append("agents") }
        return turns[Int(t.timeIntervalSince1970 / turn) % turns.count]
    }
    /// ¿Hay algún lado donde se turnen cosas? Entonces el reloj del notch cerrado tiene que avanzar en cada relevo.
    @MainActor static var turning: Bool {
        let s = NoxApp.shared.save
        return s.widgetLeft2 != "none" || s.widgetRight2 != "none" || !s.timers.isEmpty || (s.widgetRight != "auto" && Agents.shared.busy)
    }
    /// «1,2M», «340K»: lo que baja por segundo, en lo que quepa.
    static func speed(_ bytes: Double) -> String {
        let k = bytes / 1000
        if k < 1 { return "0K" }
        if k < 1000 { return "\(Int(k.rounded()))K" }
        let m = k / 1000
        return m < 10 ? String(format: "%.1fM", locale: Lang.locale, m) : "\(Int(m.rounded()))M"
    }
    /// «212G», «1,8T»: el sitio que queda.
    static func room(_ gb: Double) -> String { gb >= 1000 ? String(format: "%.1fT", locale: Lang.locale, gb / 1000) : "\(Int(gb.rounded()))G" }
}

/// El tiempo que hace en la ciudad que escribas. Se pregunta a Open-Meteo, que no pide cuenta ni clave; no se usa tu ubicación.
@MainActor
final class Weather: ObservableObject {
    static let shared = Weather()
    struct Place: Codable, Equatable { var name: String, lat: Double, lon: Double }
    struct Now: Equatable { var temp: Double, code: Int, day: Bool }
    @Published var now: Now?
    @Published var busy = false
    @Published var note = ""
    private var asked = Date.distantPast
    private var failed = 0

    /// ¿Hay algún sitio donde se vaya a ver? Si no, no se pregunta nada.
    var wanted: Bool { let s = NoxApp.shared.save; return s.place != nil && [s.widgetLeft, s.widgetRight, s.widgetLeft2, s.widgetRight2].contains("weather") }

    nonisolated static func icon(_ code: Int, day: Bool) -> String {
        switch code {
        case 0: return day ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return day ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
    nonisolated static func words(_ code: Int) -> String {
        switch code {
        case 0: return "Despejado"
        case 1, 2: return "Poco nuboso"
        case 3: return "Nublado"
        case 45, 48: return "Niebla"
        case 51...57: return "Llovizna"
        case 61...67, 80...82: return "Lluvia"
        case 71...77, 85, 86: return "Nieve"
        case 95...99: return "Tormenta"
        default: return "Nublado"
        }
    }
    /// «21°»: en Celsius o en Fahrenheit, sin decimales.
    nonisolated static func degrees(_ celsius: Double, fahrenheit: Bool) -> String { "\(Int((fahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded()))°" }
    /// Lo que responde Open-Meteo al tiempo de ahora.
    nonisolated static func read(_ data: Data) -> Now? {
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let c = o["current"] as? [String: Any],
              let t = (c["temperature_2m"] as? NSNumber)?.doubleValue, let code = (c["weather_code"] as? NSNumber)?.intValue, (-90...70).contains(t) else { return nil }
        return Now(temp: t, code: code, day: (c["is_day"] as? NSNumber)?.intValue != 0)
    }
    /// La primera ciudad que encuentra su buscador.
    nonisolated static func place(_ data: Data) -> Place? {
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let r = (o["results"] as? [[String: Any]])?.first,
              let name = r["name"] as? String, let lat = (r["latitude"] as? NSNumber)?.doubleValue, let lon = (r["longitude"] as? NSNumber)?.doubleValue,
              (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
        let country = r["country"] as? String ?? ""
        return Place(name: country.isEmpty ? name : "\(name), \(country)", lat: lat, lon: lon)
    }
    /// Las coordenadas van redondeadas: para el tiempo sobra con saber la zona.
    nonisolated static func query(_ p: Place) -> URL? {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        c?.queryItems = [URLQueryItem(name: "latitude", value: String(format: "%.2f", p.lat)), URLQueryItem(name: "longitude", value: String(format: "%.2f", p.lon)),
                         URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day")]
        return c?.url
    }
    nonisolated private static func get(_ url: URL) async -> Data? {
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15); r.setValue("Nox", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: r), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// Cada cuarto de hora mientras se vea; si falla, espera más antes de volver a probar.
    /// `home`: se está viendo el inicio, que también enseña el tiempo.
    func tick(home: Bool = false) {
        guard wanted || (home && NoxApp.shared.save.place != nil), !busy, !Updater.testing, Date().timeIntervalSince(asked) > (failed > 0 ? min(3600, 120 * Double(failed)) : 900) else { return }
        Task { await refresh() }
    }
    func refresh() async {
        guard let p = NoxApp.shared.save.place, let url = Self.query(p), !busy else { return }
        busy = true; asked = Date(); defer { busy = false }
        guard let data = await Self.get(url), let n = Self.read(data) else { failed += 1; if now == nil { note = "No pude consultar el tiempo. Lo intento otra vez en un rato." }; return }
        failed = 0; now = n; note = ""
    }
    /// Busca la ciudad que has escrito y se queda con ella.
    func find(_ text: String) async {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !busy else { return }
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        c?.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "1"), URLQueryItem(name: "language", value: Lang.code == "en" ? "en" : "es"), URLQueryItem(name: "format", value: "json")]
        guard let url = c?.url else { return }
        busy = true
        let data = await Self.get(url)
        busy = false
        guard let data else { note = "No pude buscar la ciudad. Revisa tu conexión."; return }
        guard let p = Self.place(data) else { note = "No encuentro esa ciudad. Prueba con otro nombre."; return }
        NoxApp.shared.save.place = p; now = nil; note = ""
        await refresh()
    }
    func forget() { NoxApp.shared.save.place = nil; now = nil; note = "" }
    /// Datos de mentira para las pruebas, el vídeo y las capturas.
    func stage(_ n: Now?, place: Place? = Place(name: "Madrid, España", lat: 40.42, lon: -3.7)) { NoxApp.shared.save.place = place; now = n; note = "" }
}

/// Un widget en su hueco del notch cerrado: cabe en unos cuarenta puntos y se lee de un vistazo.
struct WidgetView: View {
    let id: String
    var height: CGFloat = 30, lively = false
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var mac = MacInfo.shared
    @ObservedObject var music = Music.shared
    @ObservedObject var agents = Agents.shared
    @ObservedObject var weather = Weather.shared
    @ObservedObject var day = Day.shared
    @ObservedObject var controls = Controls.shared
    @ObservedObject var mail = Mailbox.shared
    @ObservedObject var hub = GitHub.shared
    static let weekdayName: DateFormatter = { let f = DateFormatter(); f.locale = Lang.locale; f.dateFormat = "EEE"; return f }()
    static let monthName: DateFormatter = { let f = DateFormatter(); f.locale = Lang.locale; f.dateFormat = "MMM"; return f }()
    /// «12 m», «2 h», «3 d»: lo que falta, en lo que quepa.
    static func short(_ d: Date, now: Date) -> String {
        let m = max(0, Int((d.timeIntervalSince(now) / 60).rounded(.up)))
        return m < 60 ? "\(m) m" : m < 1440 ? "\(m / 60) h" : "\(m / 1440) d"
    }
    /// La pila que toca según lo llena que esté.
    static func battery(_ level: Double, charging: Bool) -> String {
        charging ? "battery.100percent.bolt" : level < 0.13 ? "battery.0percent" : level < 0.38 ? "battery.25percent" : level < 0.63 ? "battery.50percent" : level < 0.88 ? "battery.75percent" : "battery.100percent"
    }
    /// «SÁB», «DIC»: tres letras, sin punto.
    static func tag(_ f: DateFormatter, _ d: Date) -> String { String(f.string(from: d).replacingOccurrences(of: ".", with: "").prefix(3)).uppercased() }
    private func load(_ v: Double) -> Color { v > 0.85 ? hex(0xFF8A80) : v > 0.6 ? hex(0xFFD27A) : soft }
    private static let ink = Color.white.opacity(0.93), amber = hex(0xFFB454), red = hex(0xFF8A80), green = hex(0x6FD6A0)
    /// Todo se mide contra la altura de Nox (30 puntos): así un widget pesa lo mismo que él a su lado.
    private var k: CGFloat { height / 30 }
    /// Un icono arriba y su dato debajo: ocupa de alto lo mismo que Nox.
    private func stack(_ icon: String, _ text: String, tint: Color = soft, ink: Color = WidgetView.ink, multicolor: Bool = false) -> some View {
        VStack(spacing: 1.5 * k) {
            Image(systemName: icon).symbolRenderingMode(multicolor ? .multicolor : .monochrome).font(.system(size: (multicolor ? 14 : 12.5) * k, weight: .semibold)).foregroundStyle(tint).frame(height: 14.5 * k)
            Text(verbatim: text).font(.system(size: 12 * k, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.65)
        }
    }
    /// Una palabra pequeña arriba y un número grande debajo, como una hoja de calendario.
    private func two(_ top: String, _ bottom: String, tint: Color = WidgetView.red) -> some View {
        VStack(spacing: -1 * k) {
            Text(verbatim: top).font(.system(size: 8 * k, weight: .bold, design: .rounded)).foregroundStyle(tint).lineLimit(1)
            Text(verbatim: bottom).font(.system(size: 15.5 * k, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Self.ink).lineLimit(1)
        }
    }
    private func big(_ text: String, ink: Color = WidgetView.ink) -> some View {
        Text(verbatim: text).font(.system(size: 15 * k, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.7)
    }
    private func lone(_ icon: String, _ tint: Color = faint) -> some View { Image(systemName: icon).font(.system(size: 17 * k, weight: .medium)).foregroundStyle(tint) }
    /// Un icono con su cuenta; a cero, solo el icono, apagado.
    @ViewBuilder private func count(_ icon: String, _ n: Int, _ tint: Color) -> some View {
        if n > 0 { stack(icon, "\(min(n, 99))", tint: tint) } else { lone(icon) }
    }
    var body: some View {
        switch id {
        case "nox": Hero(width: height * 34 / 31, height: height, fps: lively ? 60 : 24, badge: false, rest: !lively)
        // Lo que ya salía antes de los widgets (los agentes, sus líneas de código y la música) se queda con su tamaño de siempre: discreto.
        case "agents":
            if let t = agents.tally {
                VStack(spacing: -1) { Text("+\(t.plus)").foregroundStyle(hex(0x6FD6A0)); Text("−\(t.minus)").foregroundStyle(hex(0xFF9C94)) }
                    .font(.system(size: 10 * k, weight: .semibold)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
            } else { HStack(spacing: 3 * k) { ForEach(agents.shown.prefix(4)) { Circle().fill($0.color).frame(width: 6 * k, height: 6 * k) } } }
        case "music":
            if music.playing { HStack(spacing: 5 * k) { Cover(size: 20 * k, radius: 5 * k); Bars(color: music.tint).frame(width: 15 * k, height: 13 * k) } }
            else { lone("music.note") }
        case "battery":
            if mac.hasBattery {
                let low = mac.battery < 0.2 && !mac.charging
                stack(Self.battery(mac.battery, charging: mac.charging), "\(Int(mac.battery * 100))%", tint: low ? Self.red : mac.charging ? Self.green : soft, ink: low ? Self.red : Self.ink)
            } else { lone("powerplug.fill") }
        case "clock": big(Day.hour.string(from: app.now))
        case "date": two(Self.tag(Self.monthName, app.now), "\(Calendar.current.component(.day, from: app.now))")
        case "weekday": two(Self.tag(Self.weekdayName, app.now), "\(Calendar.current.component(.day, from: app.now))")
        case "weather":
            if let n = weather.now { stack(Weather.icon(n.code, day: n.day), Weather.degrees(n.temp, fahrenheit: app.save.fahrenheit), multicolor: true) }
            else { lone(app.save.place == nil ? "cloud.sun" : "cloud") }
        case "cpu": stack("cpu", "\(Int((min(1, max(0, mac.cpu)) * 100).rounded()))%", tint: load(mac.cpu))
        case "memory": stack("memorychip", "\(Int((min(1, max(0, mac.memory)) * 100).rounded()))%", tint: load(mac.memory))
        case "next":
            if let n = HomeView.next(event: day.next, reminder: app.save.reminders.first) { stack(n.bell ? "bell.fill" : "calendar", Self.short(n.date, now: app.now), tint: n.color) }
            else { lone("calendar") }
        case "volume":
            if controls.muted || controls.volume <= 0.001 { lone("speaker.slash.fill", Self.red) }
            else { stack(Controls.speaker(controls.volume, muted: false), "\(Int((controls.volume * 100).rounded()))") }
        case "net": stack("arrow.down", Widget.speed(mac.netDown), tint: mac.netDown > 50_000 ? Self.green : soft)
        case "disk":
            let tight = mac.diskFree / max(1, mac.diskTotal) < 0.1
            stack("internaldrive", Widget.room(mac.diskFree), tint: tight ? Self.red : soft, ink: tight ? Self.red : Self.ink)
        case "reminders": count("bell.fill", app.save.reminders.count, hex(0xFFD27A))
        case "mail": count("envelope.fill", mail.letters.filter { !$0.read }.count, hex(0x5B95FF))
        case "github": count("arrow.triangle.branch", hub.mine.count + hub.review.count, hex(0xB79CF5))
        case "timer":
            if let c = app.save.timers.first {
                let left = c.end.timeIntervalSince(app.now), tint = left <= 10 ? Self.red : Self.amber
                stack("timer", Countdown.clock(left), tint: tint, ink: tint).contentTransition(.numericText(countsDown: true))
            } else { lone("timer") }
        case "awake": lone(controls.awake ? "cup.and.saucer.fill" : "cup.and.saucer", controls.awake ? Self.amber : faint)
        default: EmptyView()
        }
    }
}

/// Una maqueta del notch cerrado para los ajustes: lo que has elegido, tal como se va a ver.
struct WidgetPreview: View {
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        HStack(spacing: 0) {
            WidgetView(id: Widget.current(app.save.widgetLeft, app.save.widgetLeft2, at: app.now), height: 24).frame(width: 46)
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(white: 0.16)).frame(width: 110, height: 22)
                .overlay { Text("notch").font(.system(size: 9, weight: .medium)).foregroundStyle(.white.opacity(0.35)) }
            WidgetView(id: { let w = Widget.current(app.save.widgetRight, app.save.widgetRight2, at: app.now); return w == "auto" ? (MacInfo.shared.hasBattery ? "battery" : "clock") : w }(), height: 24).frame(width: 46)
        }
        .font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 6).frame(height: 32).background(Capsule().fill(.black)).environment(\.colorScheme, .dark)
        // El Nox de la maqueta es una copia: el de verdad no tiene que irse a vivir a ella.
        .environment(\.noxSpace, nil)
        .accessibilityElement(children: .ignore).accessibilityLabel("Así se ve el notch")
    }
}
