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
        Widget(id: "none", name: "Nada", icon: "circle.slash"),
    ]
    /// A la izquierda puede ir Nox; a la derecha, «lo que toque», que va cambiando solo según lo que pase.
    static let left: [Widget] = all.filter { $0.id != "auto" }
    static let right: [Widget] = all.filter { $0.id != "nox" }
    static func known(_ id: String, _ list: [Widget], or fallback: String) -> String { list.contains { $0.id == id } ? id : fallback }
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
    var wanted: Bool { let s = NoxApp.shared.save; return s.place != nil && (s.widgetLeft == "weather" || s.widgetRight == "weather") }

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
    func tick() {
        guard wanted, !busy, !Updater.testing, Date().timeIntervalSince(asked) > (failed > 0 ? min(3600, 120 * Double(failed)) : 900) else { return }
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
    static let date: DateFormatter = { let f = DateFormatter(); f.locale = Lang.locale; f.setLocalizedDateFormatFromTemplate("dMMM"); return f }()
    /// «12 m», «2 h», «3 d»: lo que falta, en lo que quepa.
    static func short(_ d: Date, now: Date) -> String {
        let m = max(0, Int((d.timeIntervalSince(now) / 60).rounded(.up)))
        return m < 60 ? "\(m) m" : m < 1440 ? "\(m / 60) h" : "\(m / 1440) d"
    }
    private func load(_ v: Double) -> Color { v > 0.85 ? hex(0xFF8A80) : v > 0.6 ? hex(0xFFD27A) : soft }
    var body: some View {
        switch id {
        case "nox": Hero(width: height * 34 / 31, height: height, fps: lively ? 60 : 24, badge: false, rest: !lively)
        case "agents":
            if let t = agents.tally {
                VStack(spacing: -1) { Text("+\(t.plus)").foregroundStyle(hex(0x6FD6A0)); Text("−\(t.minus)").foregroundStyle(hex(0xFF9C94)) }
                    .font(.system(size: 10, weight: .semibold)).minimumScaleFactor(0.6).lineLimit(1)
            } else { HStack(spacing: 3) { ForEach(agents.shown.prefix(4)) { Circle().fill($0.color).frame(width: 6, height: 6) } } }
        case "music":
            if music.playing { HStack(spacing: 5) { Cover(size: 20, radius: 5); Bars(color: music.tint).frame(width: 15, height: 13) } }
            else { Image(systemName: "music.note").font(.system(size: 12)).foregroundStyle(faint) }
        case "battery":
            HStack(spacing: 1) {
                if mac.charging, mac.hasBattery { Image(systemName: "bolt.fill").font(.system(size: 7.5)).foregroundStyle(hex(0x6FD6A0)) }
                Text(mac.hasBattery ? "\(Int(mac.battery * 100)) %" : "–").foregroundStyle(mac.battery < 0.2 && !mac.charging ? hex(0xFF8A80) : soft)
            }
        case "clock": Text(Day.hour.string(from: app.now)).foregroundStyle(soft)
        case "date": Text(Self.date.string(from: app.now).replacingOccurrences(of: ".", with: "")).foregroundStyle(soft)
        case "weather":
            if let n = weather.now {
                HStack(spacing: 3) {
                    Image(systemName: Weather.icon(n.code, day: n.day)).symbolRenderingMode(.multicolor).font(.system(size: 11))
                    Text(Weather.degrees(n.temp, fahrenheit: app.save.fahrenheit)).foregroundStyle(.white.opacity(0.92))
                }
            } else { Image(systemName: app.save.place == nil ? "cloud.sun" : "cloud").font(.system(size: 12)).foregroundStyle(faint) }
        case "cpu": gauge("cpu", mac.cpu)
        case "memory": gauge("memorychip", mac.memory)
        case "next":
            if let n = HomeView.next(event: day.next, reminder: app.save.reminders.first) {
                HStack(spacing: 3) { Image(systemName: n.bell ? "bell.fill" : "calendar").font(.system(size: 9)).foregroundStyle(n.color); Text(Self.short(n.date, now: app.now)).foregroundStyle(soft) }
            } else { Image(systemName: "calendar").font(.system(size: 12)).foregroundStyle(faint) }
        default: EmptyView()
        }
    }
    private func gauge(_ icon: String, _ v: Double) -> some View {
        HStack(spacing: 2) { Image(systemName: icon).font(.system(size: 9)).foregroundStyle(faint); Text("\(Int((min(1, max(0, v)) * 100).rounded()))%").foregroundStyle(load(v)) }
    }
}

/// Una maqueta del notch cerrado para los ajustes: lo que has elegido, tal como se va a ver.
struct WidgetPreview: View {
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        HStack(spacing: 0) {
            WidgetView(id: app.save.widgetLeft, height: 24).frame(width: 46)
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(white: 0.16)).frame(width: 110, height: 22)
                .overlay { Text("notch").font(.system(size: 9, weight: .medium)).foregroundStyle(.white.opacity(0.35)) }
            WidgetView(id: app.save.widgetRight == "auto" ? (MacInfo.shared.hasBattery ? "battery" : "clock") : app.save.widgetRight, height: 24).frame(width: 46)
        }
        .font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 6).frame(height: 32).background(Capsule().fill(.black)).environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore).accessibilityLabel("Así se ve el notch")
    }
}
