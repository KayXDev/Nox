// Lo que Nox siente y maneja en tu Mac: sistema, agenda y archivos.
import AppKit
import CoreAudio
import EventKit
import IOKit.ps
import SwiftUI

@MainActor
final class MacInfo: ObservableObject {
    static let shared = MacInfo()
    @Published var battery = 1.0
    @Published var charging = true
    @Published var hasBattery = false
    var minutesLeft: Int? = nil     // lo que el sistema calcula que le queda sin enchufar
    @Published var cpu = 0.0
    @Published var memory = 0.0
    @Published var diskFree = 0.0
    @Published var diskTotal = 1.0
    @Published var netDown = 0.0          // bytes por segundo que bajan
    @Published var netUp = 0.0
    private var traffic: (down: UInt64, up: UInt64, at: Date)?
    var idle = 0.0
    private var diskChecked = Date.distantPast
    private var before: (used: Double, total: Double)?

    /// Batería y cargador. Se mira cada pocos segundos y, además, en el instante en que cambia la corriente.
    func power() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return }
        for s in list {
            guard let d = IOPSGetPowerSourceDescription(info, s)?.takeUnretainedValue() as? [String: Any], d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let c = d[kIOPSCurrentCapacityKey] as? Int, let m = d[kIOPSMaxCapacityKey] as? Int, m > 0 else { continue }
            let ac = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue, just = hasBattery && ac && !charging
            battery = Double(c) / Double(m); charging = ac; hasBattery = true
            minutesLeft = ac ? nil : (d[kIOPSTimeToEmptyKey] as? Int).flatMap { $0 > 0 ? $0 : nil }
            if just {
                let watts = (IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any])?[kIOPSPowerAdapterWattsKey] as? Int
                plugged(minutes: d[kIOPSTimeToFullChargeKey] as? Int, watts: watts)
            }
        }
    }
    /// Acabas de enchufarlo. Si hay algo delante, o prefieres menos movimiento, solo el gesto de siempre.
    func plugged(minutes: Int?, watts: Int?) {
        let app = NoxApp.shared, style = app.save.plug
        let busy = app.open || app.toast != nil || Dictation.shared.floating || Ear.shared.awake || Island.shared.overFullScreen
        guard style != "none", !Ease.calm, !busy else { app.feel(.eat, 3); Sound.play(.eat); return }
        Charge.shared.play(style: style, level: battery, minutes: minutes, watts: watts, sound: true)
        app.feel(.happy, Charge.length(style) + 3)
    }
    /// Queda poca batería. Con sitio, la escena; si no, el aviso de siempre.
    func low() {
        let app = NoxApp.shared
        guard app.save.low, Charge.shared.free else {
            app.say(Toast(title: "Queda un \(Int(battery * 100)) % de batería", text: "\(app.save.name) necesita que lo enchufes.", mood: .weak, seconds: 12)); return
        }
        Charge.shared.low(level: battery, minutes: minutesLeft, sound: true)
        app.feel(.weak, Charge.length("baja") + 6)
    }

    // MARK: Auriculares

    private var output: AudioDeviceID = 0, budsAt = Date.distantPast
    /// La salida de sonido de ahora: su nombre y si va sin cable.
    static func sound() -> (id: AudioDeviceID, name: String, wireless: Bool)? {
        func at(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain) }
        var a = at(kAudioHardwarePropertyDefaultOutputDevice), id = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &id) == noErr, id != 0 else { return nil }
        var t = at(kAudioDevicePropertyTransportType), kind = UInt32(0); n = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &t, 0, nil, &n, &kind) == noErr else { return nil }
        var w = at(kAudioObjectPropertyName), name: Unmanaged<CFString>?; n = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &w, 0, nil, &n, &name) == noErr, let text = name?.takeRetainedValue() as String? else { return nil }
        return (id, text, kind == kAudioDeviceTransportTypeBluetooth || kind == kAudioDeviceTransportTypeBluetoothLE)
    }
    /// El sonido ha cambiado de salida: si ahora va a unos auriculares sin cable, Nox lo celebra.
    func route() {
        guard let now = Self.sound(), now.id != output else { return }
        output = now.id
        guard now.wireless, Date().timeIntervalSince(budsAt) > 20 else { return }
        budsAt = Date(); buds(now.name)
    }
    func buds(_ name: String, force: Bool = false) {
        let app = NoxApp.shared
        guard force || (app.save.buds && Charge.shared.free) else { return }
        Charge.shared.buds(name, sound: true)
        app.feel(.dance, Charge.length("audio") + 3)
    }

    // MARK: Pantallas

    private var displays: Set<CGDirectDisplayID> = [], wokeAt = Date.distantPast
    static func displayID(_ s: NSScreen) -> CGDirectDisplayID? { (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }
    /// Lo que se dice de una pantalla: sus píxeles y, si se sabe, su refresco.
    static func detail(_ s: NSScreen) -> String {
        let k = s.backingScaleFactor, hz = s.maximumFramesPerSecond
        return "\(Int(s.frame.width * k)) × \(Int(s.frame.height * k))" + (hz > 0 ? " · \(hz) Hz" : "")
    }
    /// Han cambiado las pantallas: si hay una externa nueva, Nox la saluda. Al despertar el Mac vuelven todas a la vez: eso no cuenta.
    func screens() {
        let now = NSScreen.screens.compactMap { s in Self.displayID(s).map { ($0, s) } }
        let new = now.filter { !displays.contains($0.0) && CGDisplayIsBuiltin($0.0) == 0 }
        displays = Set(now.map(\.0))
        guard let s = new.first?.1, Date().timeIntervalSince(wokeAt) > 20 else { return }
        let name = s.localizedName, detail = Self.detail(s)
        // Un momento después, por si el aviso de que el Mac despierta llega más tarde que el de las pantallas.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { MainActor.assumeIsolated { let m = MacInfo.shared; if Date().timeIntervalSince(m.wokeAt) > 20 { m.plugged(screen: name, detail: detail) } } }
    }
    func plugged(screen name: String, detail: String, force: Bool = false) {
        let app = NoxApp.shared
        guard force || (app.save.screens && Charge.shared.free) else { return }
        Charge.shared.screen(name, detail: detail, sound: true)
        app.feel(.happy, Charge.length("pantalla") + 2)
    }

    // MARK: Abrir la tapa

    private var lidShut = false, leftAt: Date?, owed = false, greeted = Date.distantPast
    /// ¿Está la tapa cerrada? `nil` en un Mac sin tapa.
    static var lidClosed: Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool
    }
    static var screenLocked: Bool { ((CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue ?? false }
    private func left() { if leftAt == nil { leftAt = Date() }; wokeAt = Date() }
    private func back() {
        owed = true; wokeAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { MainActor.assumeIsolated { MacInfo.shared.hello() } }
    }
    /// En cada pasada: ¿se ha abierto la tapa desde la anterior?
    private func lid() {
        guard let shut = Self.lidClosed else { return }
        if shut, !lidShut { left() }
        if !shut, lidShut { back() }
        lidShut = shut
    }
    /// Si te debe un saludo y ya se ve el escritorio (no la pantalla de bloqueo), sale.
    func hello() {
        guard owed, !Self.screenLocked else { return }
        owed = false
        let away = leftAt.map { Date().timeIntervalSince($0) } ?? 0
        leftAt = nil
        // Ni dos veces seguidas, ni por cerrar y abrir en un momento.
        guard Date().timeIntervalSince(greeted) > 20, away >= 8 else { return }
        greeted = Date(); greet(away: away)
    }
    /// `force`: el botón de Ajustes, que lo enseña siempre.
    func greet(away: Double, now: Date = Date(), force: Bool = false) {
        let app = NoxApp.shared
        let busy = app.open || app.toast != nil || Dictation.shared.floating || Ear.shared.awake || Island.shared.overFullScreen
        // Por la mañana ya saluda el resumen del día: no hacen falta dos.
        let morning = app.save.morning && Morning.due(now, last: app.save.morningDay, from: app.save.morningHour)
        guard force || (app.save.hello && !Ease.calm && !busy && !morning) else { return }
        Charge.shared.greet(title: L(Morning.hello(now)), line: line(away: away, now: now), hour: Calendar.current.component(.hour, from: now), sound: true)
        app.feel(.happy, Charge.length("hola") + 2)
    }
    /// Lo útil que dice al saludar: tu próxima cita de hoy; si no, cuánto has estado fuera; si no, la batería.
    func line(away: Double, now: Date) -> String {
        if let e = Day.shared.next, Calendar.current.isDate(e.start, inSameDayAs: now) { return L("Próxima cita: \(e.title), \(Day.hour.string(from: e.start))") }
        if away >= 1800 { let m = Int(away / 60); return L("Has estado fuera \(m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min")") }
        if hasBattery { return L("Batería al \(Int((battery * 100).rounded())) %") }
        return ""
    }

    private var watching = false
    /// Para enterarse al momento de que lo enchufas, sin esperar a la siguiente pasada.
    func watch() {
        guard !watching, let src = IOPSNotificationCreateRunLoopSource({ _ in DispatchQueue.main.async { MainActor.assumeIsolated { MacInfo.shared.power() } } }, nil)?.takeRetainedValue() else { return }
        watching = true
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { MacInfo.shared.left() } }
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { MacInfo.shared.back() } }
        // Al encenderse las pantallas tras un reposo vuelven todas a la vez: eso no es conectar una.
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { MacInfo.shared.wokeAt = Date() } }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { MainActor.assumeIsolated { MacInfo.shared.hello() } }
        }
        lidShut = Self.lidClosed ?? false
        displays = Set(NSScreen.screens.compactMap(Self.displayID))
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { MacInfo.shared.screens() } }
        // La salida de sonido: se apunta la de ahora, para no celebrar unos auriculares que ya estaban puestos.
        output = Self.sound()?.id ?? 0
        var out = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &out, DispatchQueue.main) { _, _ in MainActor.assumeIsolated { MacInfo.shared.route() } }
    }

    /// Lo que ha entrado y salido por la red desde que arrancó el Mac, sumando wifi, cable y el móvil compartido.
    nonisolated static func traffic() -> (down: UInt64, up: UInt64) {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return (0, 0) }
        defer { freeifaddrs(head) }
        var down: UInt64 = 0, up: UInt64 = 0, p = head
        while let a = p {
            let flags = Int32(a.pointee.ifa_flags), name = String(cString: a.pointee.ifa_name)
            if let sa = a.pointee.ifa_addr, sa.pointee.sa_family == UInt8(AF_LINK), flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, name.hasPrefix("en") || name.hasPrefix("pdp_ip"), let d = a.pointee.ifa_data {
                let s = d.assumingMemoryBound(to: if_data.self).pointee
                down += UInt64(s.ifi_ibytes); up += UInt64(s.ifi_obytes)
            }
            p = a.pointee.ifa_next
        }
        return (down, up)
    }
    /// La velocidad sale de comparar dos lecturas. Los contadores dan la vuelta cada 4 GB: esa lectura se salta.
    func net(now: Date = Date()) {
        let t = Self.traffic()
        if let b = traffic, t.down >= b.down, t.up >= b.up {
            let dt = now.timeIntervalSince(b.at)
            if dt > 0.5 { netDown = Double(t.down - b.down) / dt; netUp = Double(t.up - b.up) / dt }
        }
        traffic = (t.down, t.up, now)
    }
    func refresh() {
        net()
        idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        power(); if watching { lid() }
        var load = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let ok = withUnsafeMutablePointer(to: &load) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n) } }
        if ok == KERN_SUCCESS {
            let t = load.cpu_ticks, used = Double(t.0) + Double(t.1) + Double(t.3), total = used + Double(t.2)
            if let b = before, total > b.total { cpu = (used - b.used) / (total - b.total) }
            before = (used, total)
        }
        var vm = vm_statistics64(), c = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let got = withUnsafeMutablePointer(to: &vm) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(c)) { host_statistics64(host, HOST_VM_INFO64, $0, &c) } }
        if got == KERN_SUCCESS {
            let used = Double(vm.active_count) + Double(vm.wire_count) + Double(vm.compressor_page_count)
            memory = min(1, used * Double(getpagesize()) / Double(ProcessInfo.processInfo.physicalMemory))
        }
        // Consultar el disco es caro: una vez por minuto.
        if Date().timeIntervalSince(diskChecked) < 60 { return }
        diskChecked = Date()
        if let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]) {
            diskFree = Double(v.volumeAvailableCapacityForImportantUsage ?? 0) / 1e9; diskTotal = Double(v.volumeTotalCapacity ?? 1) / 1e9
        }
    }
    var summary: String {
        var parts: [String] = []
        if hasBattery { parts.append(L("batería al \(Int(battery * 100)) %\(charging ? " y enchufado" : "")")) }
        parts.append(L("procesador al \(Int(cpu * 100)) %")); parts.append(L("memoria al \(Int(memory * 100)) %")); parts.append(L("\(Int(diskFree)) GB libres"))
        let worry = L(diskFree / diskTotal < 0.1 ? " Me noto algo hinchado: queda poco disco." : cpu > 0.85 ? " ¡Qué calor hace aquí!" : "")
        return L("Tu Mac: ") + parts.joined(separator: ", ") + "." + worry
    }
}

/// AppleScript en segundo plano, para que un permiso pendiente nunca bloquee a Nox.
enum Script {
    static func run(_ source: String, done: (@MainActor @Sendable (String?) -> Void)? = nil) {
        DispatchQueue.global(qos: .utility).async {
            let p = Process(), out = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-e", source]
            p.standardOutput = out; p.standardError = FileHandle.nullDevice
            var text: String?
            if (try? p.run()) != nil {
                let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
                if p.terminationStatus == 0 { text = String(data: d, encoding: .utf8)?.trimmingCharacters(in: .newlines) }
            }
            let result = text
            if let done { DispatchQueue.main.async { MainActor.assumeIsolated { done(result) } } }
        }
    }
}

struct DayEvent: Identifiable { let id: String; var title: String, start: Date, end: Date, allDay: Bool, link: URL?, color: Color }

@MainActor
final class Day: ObservableObject {
    static let shared = Day()
    private let store = EKEventStore()
    @Published var events: [DayEvent] = []
    @Published var allowed = false
    @Published var denied = false
    private var warned: Set<String> = []
    // El mes que se ve y el día elegido.
    @Published var byDay: [Date: [DayEvent]] = [:]
    @Published private(set) var month = MonthGrid.first(Date())
    @Published private(set) var picked = Calendar.current.startOfDay(for: Date())
    @Published var draft = "" { didSet { if !draft.isEmpty { hint = "" } } }
    @Published private(set) var hint = ""
    private(set) var way = 1
    private var seen = Calendar.current.startOfDay(for: Date())

    func turn(_ n: Int) { go(Calendar.current.date(byAdding: .month, value: n, to: month)!) }
    private func go(_ m: Date) { guard m != month else { return }; way = m > month ? 1 : -1; month = m; loadMonth() }
    func pick(_ d: Date) { picked = d; hint = ""; go(MonthGrid.first(d)) }
    func today() { pick(Calendar.current.startOfDay(for: Date())) }
    /// Si ha cambiado el día desde la última vez, vuelve a hoy.
    func refresh() { let t = Calendar.current.startOfDay(for: Date()); if t != seen { seen = t; today() } }
    func loadMonth() {
        guard allowed, !demoData else { return }
        let c = Calendar.current, days = MonthGrid.days(month), end = c.date(byAdding: .day, value: 1, to: days[41])!
        let all = store.events(matching: store.predicateForEvents(withStart: days[0], end: end, calendars: nil)).filter { $0.status != .canceled }.map(Self.make)
        byDay = Self.spread(all, days)
    }
    /// Reparte los eventos por días; los que duran varios salen en todos.
    static func spread(_ all: [DayEvent], _ days: [Date], _ c: Calendar = .current) -> [Date: [DayEvent]] {
        var out: [Date: [DayEvent]] = [:]
        for d in days {
            let next = c.date(byAdding: .day, value: 1, to: d)!
            let list = all.filter { $0.start < next && ($0.end > d || $0.start >= d) }.sorted { ($0.allDay ? 0 : 1, $0.start) < ($1.allDay ? 0 : 1, $1.start) }
            if !list.isEmpty { out[d] = list }
        }
        return out
    }
    /// «Dentista a las 17:00», en el día elegido. Sin hora, a las 9.
    func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard let r = Self.reminder(text, on: picked) else { hint = "Esa hora ya ha pasado. Prueba con otra, por ejemplo «dentista a las 18:00»."; return }
        NoxApp.shared.save.reminders.append(r); NoxApp.shared.save.reminders.sort { $0.date < $1.date }
        draft = ""; hint = ""; Sound.play(.pop)
    }
    static func reminder(_ text: String, on day: Date, now: Date = Date()) -> Reminder? {
        let c = Calendar.current, today = c.isDate(day, inSameDayAs: now)
        // Otro día se lee como si fueran las siete de la mañana de ese día: «a las 5» es por la tarde.
        if let (t, at) = Commands.parseReminder("recuérdame " + text, now: today ? now : c.date(bySettingHour: 7, minute: 0, second: 0, of: day)!) {
            // Si dices tú el día («mañana a las 10», «en 3 horas»), manda lo que dices.
            let said = text.range(of: "(?<!la )\\bmañana\\b|\\b(en|dentro de)\\s+(\\d|un|media)", options: [.regularExpression, .caseInsensitive]) != nil
            if today, said { return Reminder(text: t, date: at) }
            let h = c.dateComponents([.hour, .minute], from: at)
            guard let d = c.date(bySettingHour: h.hour!, minute: h.minute!, second: 0, of: day) else { return nil }
            return d > now ? Reminder(text: t, date: d) : nil
        }
        let d = c.date(bySettingHour: 9, minute: 0, second: 0, of: day)!
        return d > now ? Reminder(text: text.prefix(1).uppercased() + text.dropFirst(), date: d) : nil
    }

    func start() {
        let s = EKEventStore.authorizationStatus(for: .event)
        allowed = s == .fullAccess; denied = s == .denied || s == .restricted
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { _ in MainActor.assumeIsolated { Day.shared.load() } }
        load()
    }
    func request() {
        if denied { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!); return }
        NSApp.activate()
        Task { allowed = (try? await store.requestFullAccessToEvents()) ?? false; denied = !allowed; load() }
    }
    private var loaded = Date.distantPast
    func load() {
        guard allowed else { return }
        loaded = Date()
        let from = Calendar.current.startOfDay(for: Date()), to = Calendar.current.date(byAdding: .day, value: 2, to: from)!
        events = store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil))
            .filter { $0.endDate > Date() && $0.status != .canceled }
            .sorted { $0.startDate < $1.startDate }
            .map(Self.make)
        loadMonth()
    }
    private static func make(_ e: EKEvent) -> DayEvent { DayEvent(id: (e.eventIdentifier ?? e.title ?? "") + "\(e.startDate.timeIntervalSince1970)", title: e.title ?? "Sin título", start: e.startDate, end: e.endDate, allDay: e.isAllDay, link: Self.link(e), color: Color(cgColor: e.calendar.cgColor)) }
    /// Solo enlaces https de servicios de videollamada conocidos.
    static func link(_ e: EKEvent) -> URL? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "whereby.com", "facetime.apple.com"]
        let text = [e.url?.absoluteString, e.location, e.notes].compactMap { $0 }.joined(separator: "\n")
        let found = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue).matches(in: text, range: NSRange(text.startIndex..., in: text))
        return found?.compactMap(\.url).first { u in u.scheme == "https" && hosts.contains { u.host == $0 || u.host?.hasSuffix("." + $0) == true } }
    }
    func check() {
        guard allowed else { return }
        // También cada diez minutos: si no, tras medianoche no aparecerían las reuniones del día nuevo.
        if events.contains(where: { $0.end < Date() }) || Date().timeIntervalSince(loaded) > 600 { load() }
        for e in events where !e.allDay && !warned.contains(e.id) {
            let left = e.start.timeIntervalSinceNow
            guard left > 0, left <= 300 else { continue }
            warned.insert(e.id)
            NoxApp.shared.say(Toast(title: e.title, text: "Empieza en \(max(1, Int((left / 60).rounded()))) min", mood: .alert, button: e.link == nil ? nil : "Entrar", action: { if let l = e.link { NSWorkspace.shared.open(l) } }, seconds: 45))
            Sound.play(.alert)
        }
    }
    var next: DayEvent? { events.first { !$0.allDay && $0.start > Date() } }

    static let hour: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    static func when(_ d: Date) -> String {
        let c = Calendar.current, h = hour.string(from: d)
        if c.isDateInToday(d) { return L("hoy a las \(h)") }
        if c.isDateInTomorrow(d) { return L("mañana a las \(h)") }
        let f = DateFormatter(); f.locale = Lang.locale; f.dateFormat = Lang.pick("d 'de' MMMM", "MMMM d")
        return L("el \(f.string(from: d)) a las \(h)")
    }
    /// Citas y recordatorios de un día cualquiera, para cuando el chat los pide.
    func agenda(on day: Date) -> String {
        let c = Calendar.current, from = c.startOfDay(for: day), to = c.date(byAdding: .day, value: 1, to: from)!
        let found = allowed && !demoData ? store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil)).filter { $0.status != .canceled }.map(Self.make) : events.filter { $0.start < to && $0.end > from }
        var lines = found.sorted { $0.start < $1.start }.map { ($0.allDay ? L("Todo el día") : Self.hour.string(from: $0.start) + "–" + Self.hour.string(from: $0.end)) + ": " + $0.title }
        lines += NoxApp.shared.save.reminders.filter { $0.date >= from && $0.date < to }.map { Self.hour.string(from: $0.date) + ": " + $0.text + " (recordatorio de Nox)" }
        let f = DateFormatter(); f.locale = Lang.locale; f.dateFormat = Lang.pick("EEEE d 'de' MMMM", "EEEE, MMMM d")
        let head = f.string(from: from) + (allowed ? "" : " (sin acceso al calendario: solo recordatorios de Nox; se conecta en Tu día)")
        return head + ":\n" + (lines.isEmpty ? "nada apuntado" : lines.joined(separator: "\n"))
    }
    func summary(tomorrow: Bool) -> String {
        let c = Calendar.current, inDay: (Date) -> Bool = { tomorrow ? c.isDateInTomorrow($0) : c.isDateInToday($0) }
        var lines = events.filter { inDay($0.start) || ($0.allDay && !tomorrow) }.map { ($0.allDay ? L("Todo el día") : Self.hour.string(from: $0.start)) + ": " + $0.title }
        lines += NoxApp.shared.save.reminders.filter { inDay($0.date) }.map { Self.hour.string(from: $0.date) + ": " + $0.text }
        let day = tomorrow ? "Mañana" : "Hoy"
        if lines.isEmpty { return L("\(day) no tienes nada apuntado.") + (allowed ? "" : L(" Aún no puedo ver tu calendario: conéctalo en Tu día.")) }
        return L(day) + ":\n" + lines.sorted().joined(separator: "\n")
    }
}

struct Move: Identifiable { let id = UUID(); let from: URL; let folder: String }

@MainActor
final class Files: ObservableObject {
    static let shared = Files()
    @Published var moves: [Move] = []
    @Published var note = ""
    @Published var canUndo = false
    private var undoList: [(now: URL, was: URL)] = []
    private var root: URL { ProcessInfo.processInfo.environment["NOX_DOWNLOADS"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }

    // Las descargas que terminan. `settled`: lo que ya estaba o ya se ha avisado; `growing`: lo nuevo, con el tamaño de la pasada anterior.
    private var settled: Set<String>?, growing: [String: Int] = [:], hush = Date.distantPast, stamp: Date?
    static let partial: Set<String> = ["crdownload", "download", "part", "partial", "tmp", "opdownload", "aria2"]
    /// Nox acaba de mover archivos: durante un rato, lo que cambie en Descargas es cosa suya.
    func quiet() { hush = Date().addingTimeInterval(12) }
    /// Cada cinco segundos, si lo has activado. Un archivo nuevo cuenta como terminado cuando ya no es un parcial y su tamaño no ha cambiado entre dos pasadas.
    @discardableResult
    func watch(now: Date = Date()) -> URL? {
        // Si la carpeta no ha cambiado y no hay nada a medio bajar, no hace falta leerla entera.
        let changed = (try? FileManager.default.attributesOfItem(atPath: root.path))?[.modificationDate] as? Date
        if settled != nil, growing.isEmpty, changed != nil, changed == stamp, now > hush { return nil }
        stamp = changed
        guard let list = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey], options: .skipsHiddenFiles) else { return nil }
        var sizes: [String: Int] = [:]
        for u in list where !Self.partial.contains(u.pathExtension.lowercased()) {
            guard let v = try? u.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), v.isRegularFile == true else { continue }
            sizes[u.lastPathComponent] = v.fileSize ?? 0
        }
        guard var known = settled, now > hush else { settled = Set(sizes.keys); growing = [:]; return nil }
        known.formIntersection(sizes.keys)        // lo que se ha ido puede volver a bajar
        var done: [String] = []
        for (name, size) in sizes where !known.contains(name) {
            if size > 0, growing[name] == size { known.insert(name); done.append(name) } else { growing[name] = size }
        }
        growing = growing.filter { sizes[$0.key] != nil && !known.contains($0.key) }
        settled = known
        guard let name = done.sorted().first else { return nil }
        let url = root.appendingPathComponent(name), app = NoxApp.shared
        if Charge.shared.free { Charge.shared.download(url, size: Int64(sizes[name] ?? 0), sound: true); app.feel(.happy, Charge.length("descarga") + 2) }
        else { app.say(Toast(title: "Descarga terminada", text: name, mood: .happy, button: "Ver", action: { NSWorkspace.shared.activateFileViewerSelecting([url]) })) }
        return url
    }

    var shelf: [URL] { NoxApp.shared.save.shelf.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) } }
    func keep(_ urls: [URL]) {
        for u in urls where !NoxApp.shared.save.shelf.contains(u.path) { NoxApp.shared.save.shelf.append(u.path) }
        NoxApp.shared.show(.files); NoxApp.shared.feel(.happy)
    }
    func forget(_ u: URL) { NoxApp.shared.save.shelf.removeAll { $0 == u.path } }

    static let kinds: [(String, Set<String>)] = [
        ("Imágenes", ["png", "jpg", "jpeg", "gif", "webp", "heic", "svg", "tiff", "bmp", "psd", "ai"]),
        ("Documentos", ["pdf", "doc", "docx", "txt", "md", "rtf", "pages", "xls", "xlsx", "csv", "numbers", "ppt", "pptx", "key", "epub", "odt"]),
        ("Vídeos", ["mp4", "mov", "mkv", "avi", "webm", "m4v"]),
        ("Audio", ["mp3", "wav", "m4a", "flac", "aac", "ogg"]),
        ("Instaladores", ["dmg", "pkg", "iso"]),
        ("Comprimidos", ["zip", "rar", "7z", "gz", "tar", "tgz", "xz"]),
    ]
    func plan() {
        note = ""
        guard let list = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles) else {
            note = "No puedo leer tus Descargas. Dame permiso en Ajustes del Sistema → Privacidad → Archivos y carpetas."; moves = []; return
        }
        moves = list.compactMap { u in
            guard (try? u.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return nil }
            let ext = u.pathExtension.lowercased()
            return Self.kinds.first { $0.1.contains(ext) }.map { Move(from: u, folder: $0.0) }
        }
        if moves.isEmpty { note = "Tus Descargas ya están ordenadas." }
    }
    var groups: [(String, Int)] { Self.kinds.compactMap { k in let n = moves.filter { $0.folder == k.0 }.count; return n > 0 ? (k.0, n) : nil } }

    /// Mueve a subcarpetas de Descargas. Nunca sobrescribe.
    func apply() {
        quiet()
        var done: [(URL, URL)] = [], failed = 0
        for m in moves {
            do {
                let dir = root.appendingPathComponent(m.folder)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let to = Self.free(dir.appendingPathComponent(m.from.lastPathComponent))
                try FileManager.default.moveItem(at: m.from, to: to)
                done.append((to, m.from))
            } catch { failed += 1 }
        }
        moves = []; undoList = done.map { (now: $0.0, was: $0.1) }; canUndo = !done.isEmpty
        note = "\(done.count) archivos ordenados." + (failed > 0 ? " \(failed) no se pudieron mover." : "")
        if !done.isEmpty { NoxApp.shared.gain(5, count: "archivos", by: done.count); NoxApp.shared.feel(.happy) }
    }
    static func free(_ u: URL) -> URL {
        var out = u, i = 2
        let base = u.deletingPathExtension().lastPathComponent, ext = u.pathExtension
        while FileManager.default.fileExists(atPath: out.path) {
            out = u.deletingLastPathComponent().appendingPathComponent("\(base) \(i)" + (ext.isEmpty ? "" : ".\(ext)")); i += 1
        }
        return out
    }
    func undo() {
        quiet()
        var back = 0
        for (now, was) in undoList where !FileManager.default.fileExists(atPath: was.path) { if (try? FileManager.default.moveItem(at: now, to: was)) != nil { back += 1 } }
        note = back == undoList.count ? "Todo ha vuelto a su sitio." : "\(back) de \(undoList.count) archivos han vuelto a su sitio."
        undoList = []; canUndo = false
    }
    /// Nox se los come: van a la Papelera y se pueden recuperar.
    func eat(_ urls: [URL]) {
        var eaten: [(now: URL, was: URL)] = []
        for u in urls {
            var where_: NSURL?
            if (try? FileManager.default.trashItem(at: u, resultingItemURL: &where_)) != nil, let t = where_ as URL? { eaten.append((t, u)); forget(u) }
        }
        guard !eaten.isEmpty else { NoxApp.shared.say(Toast(title: "No pude con eso", text: "macOS no me deja mover ese archivo a la Papelera.", mood: .sad)); return }
        undoList = eaten; canUndo = true; note = eaten.count == 1 ? "\(eaten[0].was.lastPathComponent) está en la Papelera." : "\(eaten.count) archivos están en la Papelera."
        NoxApp.shared.save.hunger = min(1, NoxApp.shared.save.hunger + 0.06)
        NoxApp.shared.gain(1, count: "archivos", by: eaten.count); Sound.play(.eat)
        NoxApp.shared.close()
        NoxApp.shared.say(Toast(title: "¡Ñam!", text: note, mood: .eat, button: "Deshacer", action: { Files.shared.undo() }, seconds: 10))
    }
}

// MARK: Lo último que has copiado, y tus capturas

struct Clip: Identifiable {
    enum Kind { case text(String), image(Data, NSPasteboard.PasteboardType), files([URL]) }
    let id = UUID()
    let kind: Kind, at: Date, from: String
    var thumb: NSImage? = nil
    /// Una línea para la lista.
    var title: String {
        switch kind {
        case .text(let t): return String(t.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ").prefix(140))
        case .image: return L("Imagen")
        case .files(let u): return u.count == 1 ? u[0].lastPathComponent : L("\(u.count) archivos")
        }
    }
    var icon: String {
        switch kind {
        case .text: return "text.alignleft"
        case .image: return "photo"
        case .files: return "doc"
        }
    }
}
struct Shot: Identifiable, Hashable { let url: URL, date: Date; var id: String { url.path } }

/// El historial del portapapeles y las últimas capturas de pantalla. Lo copiado vive solo en la memoria: no se escribe en disco ni se envía a ningún sitio.
@MainActor
final class Clips: ObservableObject {
    static let shared = Clips()
    @Published private(set) var items: [Clip] = []
    @Published var side = 0                         // 0 a mano, 1 copiado, 2 capturas
    @Published private(set) var note = ""           // por qué no puede leer el portapapeles
    @Published private(set) var shots: [Shot] = []
    @Published private(set) var thumbs: [String: NSImage] = [:]
    @Published private(set) var shotNote = ""
    @Published private(set) var just: String?       // lo que acabas de volver a copiar, para marcarlo un instante
    private var seen = -1, mine = -1

    /// Lo que marcan los gestores de contraseñas y las apps que no quieren dejar rastro: eso no se guarda nunca.
    static let secret: Set<String> = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType", "com.agilebits.onepassword"]
    static let most = 30, pictures = 5, longest = 50_000, heaviest = 6_000_000

    /// Una vez por segundo: ¿ha cambiado el portapapeles? Lo que ya había al arrancar no cuenta, ni lo que acaba de poner Nox.
    func tick(_ pb: NSPasteboard = .general) {
        let n = pb.changeCount
        guard n != seen else { return }
        let first = seen < 0; seen = n
        guard !first, n != mine else { return }
        read(pb)
    }
    func read(_ pb: NSPasteboard, from app: String? = nil) {
        let types = Set((pb.types ?? []).map(\.rawValue))
        guard types.isDisjoint(with: Self.secret) else { return }
        // Si macOS pregunta en cada lectura, o lo ha prohibido, no se insiste: se explica cómo permitirlo.
        if #available(macOS 15.4, *), pb.accessBehavior == .ask || pb.accessBehavior == .alwaysDeny {
            note = L("macOS no deja que Nox lea el portapapeles sin preguntar. Permítelo en Ajustes del Sistema → Privacidad y seguridad → Pegar desde otras apps."); return
        }
        note = ""
        let from = app ?? NSWorkspace.shared.frontmostApplication?.localizedName ?? ""
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty { add(Clip(kind: .files(urls), at: Date(), from: from)); return }
        // Un texto con formato trae a veces su propia imagen: ahí manda el texto. Una imagen suelta, aunque venga con su dirección, es una imagen.
        let rich = types.contains(NSPasteboard.PasteboardType.rtf.rawValue) || types.contains(NSPasteboard.PasteboardType.html.rawValue)
        for kind in [NSPasteboard.PasteboardType.png, .tiff] where !rich && types.contains(kind.rawValue) {
            guard let d = pb.data(forType: kind) else { continue }
            guard d.count <= Self.heaviest, let small = Self.small(d, side: 96) else { return }
            add(Clip(kind: .image(d, kind), at: Date(), from: from, thumb: small)); return
        }
        guard let text = pb.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.count <= Self.longest else { return }
        add(Clip(kind: .text(text), at: Date(), from: from))
    }
    private func add(_ c: Clip) {
        // Copiar otra vez lo mismo lo sube arriba, sin repetirlo.
        if case .text(let t) = c.kind { items.removeAll { if case .text(let old) = $0.kind { return old == t }; return false } }
        if case .files(let u) = c.kind { items.removeAll { if case .files(let old) = $0.kind { return old == u }; return false } }
        items.insert(c, at: 0)
        var images = 0
        items = items.filter { if case .image = $0.kind { images += 1; return images <= Self.pictures }; return true }
        if items.count > Self.most { items.removeLast(items.count - Self.most) }
    }
    /// Vuelve a dejarlo en el portapapeles, listo para pegar.
    func copy(_ c: Clip, to pb: NSPasteboard = .general) {
        pb.clearContents()
        switch c.kind {
        case .text(let t): pb.setString(t, forType: .string)
        case .image(let d, let type): pb.setData(d, forType: type)
        case .files(let u): pb.writeObjects(u.map { $0 as NSURL })
        }
        mine = pb.changeCount; seen = pb.changeCount
        if let i = items.firstIndex(where: { $0.id == c.id }), i > 0 { items.insert(items.remove(at: i), at: 0) }
        flash(c.id.uuidString)
    }
    private func flash(_ id: String) {
        just = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { MainActor.assumeIsolated { if Clips.shared.just == id { Clips.shared.just = nil } } }
    }
    func remove(_ c: Clip) { items.removeAll { $0.id == c.id } }
    /// «hace 5 min», en el idioma de la interfaz.
    static func ago(_ d: Date, now: Date = Date()) -> String {
        guard now.timeIntervalSince(d) >= 60 else { return L("ahora") }
        let f = RelativeDateTimeFormatter(); f.locale = Lang.locale; f.unitsStyle = .abbreviated
        return f.localizedString(for: d, relativeTo: now)
    }
    func provider(_ c: Clip) -> NSItemProvider {
        switch c.kind {
        case .text(let t): return NSItemProvider(object: t as NSString)
        case .image(let d, _): return NSItemProvider(object: NSImage(data: d) ?? NSImage())
        case .files(let u): return NSItemProvider(contentsOf: u[0]) ?? NSItemProvider()
        }
    }
    func clear() { items = [] }
    /// Para las capturas de prueba y el vídeo: nada de esto sale de tu portapapeles.
    func fill(_ demo: [Clip]) { items = demo }
    private var staged = false
    /// Capturas de mentira, dibujadas aquí mismo: así las pruebas no miran tu Escritorio.
    func stage(_ n: Int) {
        staged = true; shotNote = ""
        let colors: [(NSColor, NSColor)] = [(.systemIndigo, .systemPink), (.systemTeal, .systemBlue), (.systemOrange, .systemRed), (.systemGreen, .systemTeal), (.systemPurple, .systemIndigo), (.systemYellow, .systemOrange)]
        shots = (0..<n).map { Shot(url: URL(fileURLWithPath: "/tmp/captura-\($0).png"), date: Date().addingTimeInterval(Double(-$0) * 1900)) }
        thumbs = Dictionary(uniqueKeysWithValues: shots.enumerated().map { i, s in
            (s.id, NSImage(size: NSSize(width: 150, height: 94), flipped: true) { r in
                NSGradient(starting: colors[i % colors.count].0, ending: colors[i % colors.count].1)?.draw(in: r, angle: 35)
                NSColor.white.withAlphaComponent(0.92).setFill(); NSBezierPath(roundedRect: NSRect(x: 18 + CGFloat(i % 3) * 9, y: 16, width: 96, height: 62), xRadius: 6, yRadius: 6).fill()
                NSColor.black.withAlphaComponent(0.16).setFill()
                for k in 0..<4 { NSBezierPath(roundedRect: NSRect(x: 28 + CGFloat(i % 3) * 9, y: 28 + CGFloat(k) * 11, width: CGFloat(70 - k * 12), height: 5), xRadius: 2.5, yRadius: 2.5).fill() }
                return true
            })
        })
    }

    // MARK: Capturas

    /// Donde macOS guarda las capturas: la carpeta que hayas elegido o, si no, el Escritorio.
    static var shotsFolder: URL {
        if let p = ProcessInfo.processInfo.environment["NOX_SHOTS"] { return URL(fileURLWithPath: p) }
        if let p = CFPreferencesCopyAppValue("location" as CFString, "com.apple.screencapture" as CFString) as? String, !p.isEmpty { return URL(fileURLWithPath: (p as NSString).expandingTildeInPath) }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
    }
    /// macOS marca cada captura con este atributo, se llame como se llame el archivo.
    nonisolated static func isShot(_ u: URL) -> Bool { getxattr(u.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0 }
    nonisolated static func small(_ data: Data, side: Int) -> NSImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return small(src, side: side)
    }
    nonisolated static func small(_ src: CGImageSource, side: Int) -> NSImage? {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side * 2]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width / 2, height: cg.height / 2))
    }
    nonisolated static func recent(in dir: URL, most: Int = 9) -> [Shot]? {
        guard let list = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles) else { return nil }
        return Array(list.filter { ["png", "jpg", "jpeg", "heic", "tiff"].contains($0.pathExtension.lowercased()) && isShot($0) }
            .compactMap { u in (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate).map { Shot(url: u, date: $0) } }.sorted { $0.date > $1.date }.prefix(most))
    }
    /// Lee la carpeta de capturas. Se hace solo cuando abres ese apartado: la primera vez, macOS te pedirá permiso para esa carpeta.
    func loadShots() {
        guard !staged else { return }
        let dir = Self.shotsFolder, have = thumbs
        Task.detached(priority: .userInitiated) {
            guard let found = Clips.recent(in: dir) else {
                await MainActor.run { Clips.shared.shots = []; Clips.shared.shotNote = L("No puedo leer la carpeta de capturas. Dame permiso en Ajustes del Sistema → Privacidad y seguridad → Archivos y carpetas.") }
                return
            }
            var made: [String: NSImage] = [:]
            for s in found { made[s.id] = have[s.id] ?? CGImageSourceCreateWithURL(s.url as CFURL, nil).flatMap { Clips.small($0, side: 150) } }
            let ready = made
            await MainActor.run {
                Clips.shared.shots = found; Clips.shared.thumbs = ready
                Clips.shared.shotNote = found.isEmpty ? L("Aún no hay capturas en «\(dir.lastPathComponent)». Haz una con ⇧⌘4 y aparecerá aquí.") : ""
            }
        }
    }
    /// Copia la captura como imagen, lista para pegar en un chat o un documento.
    func copy(_ s: Shot, to pb: NSPasteboard = .general) {
        guard let img = NSImage(contentsOf: s.url) else { return }
        pb.clearContents(); pb.writeObjects([img])
        mine = pb.changeCount; seen = pb.changeCount
        flash(s.id)
    }
}
