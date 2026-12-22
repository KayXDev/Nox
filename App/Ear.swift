// «Oye Nox»: escucha sin tocar nada. Todo se transcribe en el Mac y lo que no va para Nox se olvida al momento.
import AppKit
import AVFoundation
import CoreAudio
import SwiftUI

/// ¿Me están llamando?
enum Wake {
    private static let hello: Set<String> = ["oye", "oyes", "hoy", "oiga", "hey", "ey", "ei", "hola", "ok", "okay", "okey", "vale"]
    /// Cómo suena «Nox» para el que transcribe: Enox, Ennox, Knox, Nocs, Vox… y también pegado al saludo: «Oknox».
    private static let sounds = "(?:h?e?k?n+[ou](?:x|cs|ks|cks)|[vb]ox)"
    private static func isNox(_ k: String) -> Bool { k.range(of: "^\(sounds)$", options: .regularExpression) != nil }
    private static func isJoined(_ k: String) -> Bool { k.range(of: "^(?:oye|oy|hey|hola|ok|okey)\(sounds)$", options: .regularExpression) != nil }

    /// Lo que viene detrás de la llamada, o nada si no la hay. `learned` son las formas que has enseñado tú.
    static func find(_ text: String, name: String = "Nox", learned: [String] = []) -> String? {
        let all = Words.tokens(text), own = Words.tokens(name).map(\.key), isMe = own.isEmpty || own == ["nox"]
        let taught = learned.map { Words.tokens($0).map(\.key) }.filter { !$0.isEmpty }
        func at(_ i: Int, _ seq: [String]) -> Bool { i + seq.count <= all.count && zip(seq, all[i...]).allSatisfy { $0 == $1.key || (seq.count == 1 && seq[0].count > 4 && close($0, $1.key)) } }
        for i in all.indices {
            var end: Int?
            if let t = taught.first(where: { at(i, $0) }) { end = i + t.count }
            else if isMe, isJoined(all[i].key) { end = i + 1 }
            else if hello.contains(all[i].key) {
                if isMe { if i + 1 < all.count, isNox(all[i + 1].key) { end = i + 2 } else if at(i + 1, ["en", "ox"]) { end = i + 3 } }
                else if at(i + 1, own) { end = i + 1 + own.count }
            }
            guard let end else { continue }
            return String(text[all[end - 1].range.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:!¡\n"))
        }
        return nil
    }
    /// Una letra de diferencia, para nombres largos.
    private static func close(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        guard abs(x.count - y.count) <= 1 else { return false }
        var i = 0, j = 0, off = 0
        while i < x.count, j < y.count {
            if x[i] == y[j] { i += 1; j += 1; continue }
            off += 1; if off > 1 { return false }
            if x.count > y.count { i += 1 } else if y.count > x.count { j += 1 } else { i += 1; j += 1 }
        }
        return off + (x.count - i) + (y.count - j) <= 1
    }
    static func isStop(_ t: String) -> Bool { ["nada", "para", "cancela", "dejalo", "callate", "olvidalo", "da igual"].contains(Words.tokens(t).map(\.key).joined(separator: " ")) }
}

/// Distingue voz de silencio por el volumen, comparado con el ruido de la habitación. Mientras no hay voz, no se transcribe nada.
struct Threshold {
    enum Event { case none, begin, end }
    private(set) var floor = -60.0, open = false
    private var loud = 0.0, quiet = 0.0
    var hold = 0.8      // silencio que cierra una frase
    mutating func step(_ db: Double, _ seconds: Double) -> Event {
        if db < floor { floor += (db - floor) * 0.3 } else { floor += min(db - floor, (open ? 0.6 : 2.5) * seconds) }
        floor = min(-28, max(-72, floor))
        let voice = db > max(floor + 9, -54)
        if voice { loud += seconds; quiet = 0 } else { quiet += seconds; if quiet > 0.15 { loud = 0 } }
        if !open, loud >= 0.09 { open = true; return .begin }
        if open, quiet >= hold { open = false; loud = 0; return .end }
        return .none
    }
}

/// Una frase, de silencio a silencio.
private final class Phrase: @unchecked Sendable {
    private let lock = NSLock(), scribe = Scribe()
    private var waiting: [AVAudioPCMBuffer] = [], ready = false, closed = false
    private let ended: @Sendable () -> Void
    init(_ text: @escaping @Sendable (String, Bool) -> Void, ended: @escaping @Sendable () -> Void) {
        self.ended = ended
        Task {
            do { try await scribe.start(linger: true, text) } catch { ended(); return }
            let done = lock.withLock { () -> Bool in waiting.forEach(scribe.feed); waiting = []; ready = true; return closed }
            if done { await stop() }
        }
    }
    func feed(_ b: AVAudioPCMBuffer) { lock.withLock { if ready { scribe.feed(b) } else { waiting.append(b) } } }
    func close() { if lock.withLock({ closed = true; return ready }) { Task { await stop() } } }
    private func stop() async { await scribe.finish(); ended() }
}

/// Recibe el sonido y lo parte en frases. Vive en el hilo del audio.
final class Hearing: @unchecked Sendable {
    private let lock = NSLock()
    private var gate = Threshold(), before: [AVAudioPCMBuffer] = [], phrase: Phrase?, id = 0, long = 0.0, muted = false
    let text: @Sendable (Int, String, Bool) -> Void, ended: @Sendable (Int) -> Void, level: @Sendable (Double) -> Void
    init(text: @escaping @Sendable (Int, String, Bool) -> Void, ended: @escaping @Sendable (Int) -> Void, level: @escaping @Sendable (Double) -> Void) { self.text = text; self.ended = ended; self.level = level }

    func hold(_ s: Double) { lock.withLock { gate.hold = s } }
    /// Mientras habla Nox no se escucha a sí mismo.
    func mute(_ on: Bool) { lock.withLock { muted = on; if on { drop() } } }
    func stop() { lock.withLock { drop() } }
    private func drop() { phrase?.close(); phrase = nil; before = []; let h = gate.hold; gate = Threshold(); gate.hold = h }

    func feed(_ b: AVAudioPCMBuffer) {
        lock.lock(); defer { lock.unlock() }
        guard !muted, b.frameLength > 0, let c = b.floatChannelData?[0] else { return }
        var sum: Float = 0
        for i in 0..<Int(b.frameLength) { sum += c[i] * c[i] }
        let db = 20 * log10(max(1e-6, Double((sum / Float(b.frameLength)).squareRoot()))), secs = Double(b.frameLength) / b.format.sampleRate
        let e = gate.step(db, secs)
        // Se guarda algo más de medio segundo previo, para no perder la primera sílaba.
        if phrase == nil { before.append(b); while before.count > 1, before.reduce(0, { $0 + Double($1.frameLength) }) / b.format.sampleRate > 0.7 { before.removeFirst() } }
        if e == .begin || (e == .none && gate.open && phrase == nil) {
            id += 1; long = 0
            let n = id, text = text, ended = ended, p = Phrase({ text(n, $0, $1) }, ended: { ended(n) })
            before.forEach(p.feed); before = []; phrase = p
        } else if let p = phrase {
            p.feed(b); long += secs; level(min(1, max(0, (db + 52) / 40)))
            // Una tele de fondo no acaba nunca: se corta y se empieza otra.
            if e == .end || long > 25 { p.close(); phrase = nil }
        }
    }
}

/// El micrófono del propio Mac. Abrir el de unos AirPods bajaría la calidad de tu música todo el rato.
final class RoomMic: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let session = AVCaptureSession(), queue = DispatchQueue(label: "nox.oido", qos: .utility)
    private var on: (@Sendable (AVAudioPCMBuffer) -> Void)?
    static func device() -> AVCaptureDevice? {
        let all = AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone], mediaType: .audio, position: .unspecified).devices
        let wireless = [kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE, kAudioDeviceTransportTypeContinuityCaptureWireless, kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate].map { Int32(bitPattern: $0) }
        return all.first { $0.transportType == Int32(bitPattern: kAudioDeviceTransportTypeBuiltIn) } ?? all.first { !wireless.contains($0.transportType) }
    }
    func start(_ on: @escaping @Sendable (AVAudioPCMBuffer) -> Void) throws {
        guard let d = Self.device() else { throw ChatError("No encuentro un micrófono con cable o integrado.") }
        self.on = on
        let input = try AVCaptureDeviceInput(device: d), out = AVCaptureAudioDataOutput()
        out.audioSettings = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false]
        out.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input), session.canAddOutput(out) else { throw ChatError("No pude abrir el micrófono.") }
        session.addInput(input); session.addOutput(out)
        let s = session; queue.async { s.startRunning() }
    }
    func stop() { let s = session; queue.async { self.on = nil; s.stopRunning() } }
    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) {
        guard let on, var d = b.formatDescription?.audioStreamBasicDescription, let f = AVAudioFormat(streamDescription: &d), b.numSamples > 0,
              let copy = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(b.numSamples)) else { return }
        copy.frameLength = AVAudioFrameCount(b.numSamples)
        if CMSampleBufferCopyPCMDataIntoAudioBufferList(b, at: 0, frameCount: Int32(b.numSamples), into: copy.mutableAudioBufferList) == noErr { on(copy) }
    }
}

/// Lee en voz alta con la mejor voz en español que tengas instalada.
@MainActor
final class Speaker: NSObject, ObservableObject, @preconcurrency AVSpeechSynthesizerDelegate {
    static let shared = Speaker()
    @Published private(set) var on = false
    /// Las voces en español de este Mac, la más natural primero.
    @Published private(set) var voices: [AVSpeechSynthesisVoice] = []
    // Crear el sintetizador y enumerar las voces tarda una décima: nunca en mitad de una animación.
    private lazy var synth: AVSpeechSynthesizer = { let s = AVSpeechSynthesizer(); s.delegate = self; return s }()
    private var current: AVSpeechUtterance?
    var dry = false     // en pruebas no suena
    var quiet = false   // en pruebas: habla de verdad, pero sin volumen
    private(set) var last = ""
    private override init() {
        super.init()
        DispatchQueue.global(qos: .utility).async { let all = AVSpeechSynthesisVoice.speechVoices(); DispatchQueue.main.async { MainActor.assumeIsolated { Speaker.shared.take(all) } } }
        // Al descargar una voz mejor en Ajustes del Sistema, se usa sin reiniciar.
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Speaker.shared.reload() } }
    }
    /// Las de robot (Eddy, Flo…) quedan las últimas; entre iguales, la de tu país.
    static func robot(_ v: AVSpeechSynthesisVoice) -> Bool { v.identifier.contains(".eloquence.") }
    static func rank(_ v: AVSpeechSynthesisVoice, here: String) -> Int {
        v.quality.rawValue * 100 + (robot(v) ? 0 : 50) + (v.language == here ? 3 : ["es-ES", "en-US"].contains(v.language) ? 2 : ["es-MX", "en-GB"].contains(v.language) ? 1 : 0)
    }
    static func grade(_ v: AVSpeechSynthesisVoice) -> String { L(v.quality == .premium ? "premium" : v.quality == .enhanced ? "mejorada" : "básica") }
    static func place(_ v: AVSpeechSynthesisVoice) -> String { Lang.locale.localizedString(forRegionCode: String(v.language.suffix(2))) ?? v.language }
    func reload() { take(AVSpeechSynthesisVoice.speechVoices()) }
    private func take(_ all: [AVSpeechSynthesisVoice]) {
        let here = Locale.current.identifier.replacingOccurrences(of: "_", with: "-")
        // Habla en el idioma de la interfaz.
        voices = all.filter { $0.language.hasPrefix(Lang.code == "en" ? "en" : "es") }
            .sorted { let a = Self.rank($0, here: here), b = Self.rank($1, here: here); return a != b ? a > b : $0.name < $1.name }
    }
    /// La que elegiste, si sigue instalada; si no, la mejor.
    var voice: AVSpeechSynthesisVoice? { voices.first { $0.identifier == NoxApp.shared.save.voice } ?? voices.first }
    /// Solo quedan las básicas: las buenas se descargan en Ajustes del Sistema.
    var basic: Bool { !voices.contains { $0.quality != .default } }
    static func download() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.universalaccess?TextToSpeech")!) }
    /// Sin enlaces ni signos de formato, y con un límite: lo largo se lee mejor en pantalla.
    static func tidy(_ s: String) -> String {
        var t = s
        for (p, by) in [("https?://\\S+", "el enlace"), ("(?s)```.*?```", " Te dejo el código en pantalla. "), ("[*_`#>|~]", ""), ("(?m)^\\s*[-•]\\s+", ""), ("\\n+", ". "), ("\\.\\s*\\.", "."), ("([:,;])\\s*\\.", "$1"), ("\\s+", " ")] { t = t.replacingOccurrences(of: p, with: by, options: .regularExpression) }
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 520 else { return t }
        let cut = String(t.prefix(480)), end = cut.lastIndex { ".!?".contains($0) }.map { String(cut[...$0]) } ?? cut + "."
        return end + " El resto lo tienes en pantalla."
    }
    func say(_ s: String) {
        let t = Self.tidy(s); last = t
        guard !t.isEmpty, !dry else { return }
        if voices.isEmpty { reload() }
        let u = AVSpeechUtterance(string: t); u.voice = voice; u.rate = AVSpeechUtteranceDefaultSpeechRate; if quiet { u.volume = 0 }
        synth.stopSpeaking(at: .immediate)
        current = u; on = true; Ear.shared.mute(true); synth.speak(u)
        // Por si el sistema no avisa nunca de que terminó: que no se quede «hablando» para siempre.
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(t.count) / 8 + 8) { [weak u] in MainActor.assumeIsolated { if let u { Speaker.shared.end(u) } } }
    }
    func stop() { guard let u = current else { return }; synth.stopSpeaking(at: .immediate); end(u) }
    /// Se acabó esta frase. No vale preguntarle al sintetizador: cuando avisa de que termina aún dice que está hablando.
    private func end(_ u: AVSpeechUtterance) {
        guard u === current else { return }
        current = nil; on = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated { if !Speaker.shared.on { Ear.shared.mute(false) } } }
    }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { end(u) }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { end(u) }
}

@MainActor
final class Ear: ObservableObject {
    static let shared = Ear()
    @Published private(set) var running = false
    @Published private(set) var pause = ""          // por qué no escucha ahora
    @Published private(set) var awake = false { didSet { NoxApp.shared.listening = awake } }
    @Published private(set) var command = ""
    @Published private(set) var levels = [Double](repeating: 0, count: 22)
    @Published private(set) var missed = ""         // lo último que oyó y no iba para él; solo en memoria
    private var mic: RoomMic?, mine = 0, done: [Int: String] = [:], live: [Int: String] = [:], deadline = Date.distantFuture
    private var locked = false, asleep = false, until = Date.distantPast
    private var app: NoxApp { .shared }
    private(set) lazy var hearing = Hearing(text: { id, t, f in Task { @MainActor in Ear.shared.heard(id, t, f) } }, ended: { id in Task { @MainActor in Ear.shared.ended(id) } },
                                            level: { l in Task { @MainActor in let e = Ear.shared; if e.awake { e.levels = Array(e.levels.dropFirst()) + [l] } } })
    /// Mantiene el panel abierto mientras lee la respuesta y un poco después.
    var holding: Bool { Speaker.shared.on || Date() < until }

    // MARK: Cuándo escucha

    func watch() {
        let w = NSWorkspace.shared.notificationCenter, d = DistributedNotificationCenter.default()
        func on(_ c: NotificationCenter, _ n: String, _ f: @escaping @MainActor (Ear) -> Void) { c.addObserver(forName: .init(n), object: nil, queue: .main) { _ in MainActor.assumeIsolated { f(Ear.shared); Ear.shared.sync() } } }
        on(w, "NSWorkspaceScreensDidSleepNotification") { $0.asleep = true }; on(w, "NSWorkspaceScreensDidWakeNotification") { $0.asleep = false }
        on(d, "com.apple.screenIsLocked") { $0.locked = true }; on(d, "com.apple.screenIsUnlocked") { $0.locked = false }
        sync()
    }
    func toggle(_ on: Bool) {
        guard on else { app.save.ear = false; sync(); return }
        Task {
            guard await Mic.allowed() else { app.say(Toast(title: "No puedo oírte", text: "Dale permiso de micrófono a Nox.", mood: .sad, button: "Abrir Ajustes", action: { openPrivacy("Microphone") }, seconds: 12)); return }
            app.save.ear = true; sync()
        }
    }
    static func reason(dictating: Bool, recording: Bool, away: Bool, call: Bool) -> String {
        dictating ? "Estás dictando" : recording ? "Estoy tomando notas" : away ? "La pantalla está apagada o bloqueada" : call ? "Otra app está usando el micrófono" : ""
    }
    func sync() {
        guard app.save.ear else { if running { halt() }; if !pause.isEmpty { pause = "" }; return }
        let why = Self.reason(dictating: Dictation.shared.phase != .off, recording: Recorder.shared.on || Recorder.shared.busy, away: locked || asleep, call: Self.micInUse())
        if why != pause { pause = why }
        if !why.isEmpty { if running { halt() } }
        else if !running {
            let m = RoomMic(), h = hearing
            do { try m.start { h.feed($0) }; mic = m; running = true } catch { pause = error.localizedDescription }
        }
    }
    private func halt() { mic?.stop(); mic = nil; running = false; hearing.stop(); if awake { rest() } }
    func mute(_ on: Bool) { hearing.mute(on) }
    /// ¿Hay una llamada? Mira qué otras apps tienen el micrófono abierto; las del sistema que escuchan siempre no cuentan.
    static func micInUse() -> Bool {
        func list(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain) }
        var a = list(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
        let sys = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(sys, &a, 0, nil, &size) == noErr, size > 0 else { return false }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(sys, &a, 0, nil, &size, &ids) == noErr else { return false }
        let calls = ["com.apple.FaceTime", "com.apple.avconferenced", "com.apple.WebKit.GPU", "com.apple.Safari"]
        return ids.contains { o in
            var r = list(kAudioProcessPropertyIsRunningInput), on: UInt32 = 0, n = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(o, &r, 0, nil, &n, &on) == noErr, on != 0 else { return false }
            var p = list(kAudioProcessPropertyPID), pid: pid_t = 0; n = UInt32(MemoryLayout<pid_t>.size)
            guard AudioObjectGetPropertyData(o, &p, 0, nil, &n, &pid) == noErr, pid != getpid() else { return false }
            var b = list(kAudioProcessPropertyBundleID), name: Unmanaged<CFString>?; n = UInt32(MemoryLayout<CFString?>.size)
            guard AudioObjectGetPropertyData(o, &b, 0, nil, &n, &name) == noErr, let id = name?.takeRetainedValue() as String?, !id.isEmpty else { return false }
            return !id.hasPrefix("com.apple.") || calls.contains(id)
        }
    }

    // MARK: Qué oye

    private func full(_ id: Int) -> String { ((done[id] ?? "") + (live[id] ?? "")).trimmingCharacters(in: .whitespacesAndNewlines) }
    private func heard(_ id: Int, _ t: String, _ final: Bool) {
        if final { done[id, default: ""] += t; live[id] = nil } else { live[id] = t }
        let all = full(id), call = Wake.find(all, name: app.save.name, learned: app.save.wakeHeard)
        if !awake {
            guard let call else { return }
            wake(); mine = id; set(call)
        } else if id == mine { if let call { set(call) } else if loose { set(all) } }
        else if id > mine, command.isEmpty { mine = id; loose = true; set(call ?? all) }     // «Oye Nox»… y luego la orden
    }
    private var loose = false
    private func set(_ s: String) {
        // El texto definitivo a veces llega más corto que el borrador: nunca se pierde lo ya oído.
        if s.isEmpty, !command.isEmpty { return }
        command = Words.apply(s, app.save.words); if !command.isEmpty { deadline = .distantFuture }
    }
    private func ended(_ id: Int) {
        let all = full(id); done[id] = nil; live[id] = nil
        if awake, id == mine { if !command.isEmpty { act() } }
        else if !awake, !all.isEmpty { missed = String(all.prefix(90)) }
    }
    private func wake() {
        Speaker.shared.stop(); if app.open { app.close() }
        app.toast = nil; command = ""; loose = false; levels = levels.map { _ in 0 }; awake = true; deadline = Date().addingTimeInterval(6)
        hearing.hold(1.3); app.feel(.listen, 1.5); Sound.play(.pop)
    }
    func rest() { awake = false; command = ""; loose = false; deadline = .distantFuture; hearing.hold(0.8) }
    /// Una vez por segundo.
    func tick() {
        if awake, Date() > deadline { rest(); app.feel(.idle, 0.1) }
    }
    /// Has enseñado cómo suena tu «Oye Nox».
    static func teachable(_ s: String) -> Bool { let n = Words.tokens(s); return (2...4).contains(n.count) || (n.count == 1 && n[0].key.count >= 6) }
    func teach() { guard Self.teachable(missed) else { return }; app.save.wakeHeard = Array((app.save.wakeHeard + [missed]).suffix(12)); missed = ""; app.feel(.happy, 2); Sound.play(.pop) }

    // MARK: Qué hace

    private func act() { let c = command; rest(); perform(c) }
    func perform(_ said: String) {
        // «Caza 25 minutos» se oye a veces como «casa 25 minutos».
        let text = Spoken.digits(said).replacingOccurrences(of: "^casa (?=\\d|de \\d|durante)", with: "caza ", options: [.regularExpression, .caseInsensitive])
        guard !Wake.isStop(text) else { app.feel(.idle, 0.1); return }
        app.gain(1, count: "voz")
        if let reply = Commands.run(text) {
            if app.open { hold(8) } else { app.say(Toast(title: "«\(said)»", text: reply, mood: .happy, seconds: 7)) }
            speak(reply); return
        }
        guard !Chat.shared.busy else { app.say(Toast(title: "Espera un momento", text: "Aún estoy con la pregunta anterior.", mood: .think)); return }
        app.show(.chat, focus: false); Chat.shared.draft = text; Chat.shared.send(aloud: true)
    }
    /// Solo para las muestras.
    func sample(_ s: String, awake a: Bool) { awake = a; if a { command = s; levels = (0..<22).map { 0.25 + 0.6 * abs(sin(Double($0) * 0.9)) } } else { command = ""; missed = s } }
    func hold(_ s: Double) { until = Date().addingTimeInterval(s) }
    func release() { until = .distantPast }
    func speak(_ t: String) { hold(8); if app.save.aloud { Speaker.shared.say(t) } }
}

/// Horas y cantidades dichas con letras: «a las cinco y media» es «a las 5:30».
enum Spoken {
    private static let units: [String: Int] = {
        var d: [String: Int] = [:]
        for (i, w) in "cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciseis diecisiete dieciocho diecinueve veinte veintiuno veintidos veintitres veinticuatro veinticinco veintiseis veintisiete veintiocho veintinueve".split(separator: " ").enumerated() { d[String(w)] = i }
        d["una"] = 1; return d
    }()
    private static let tens = ["treinta": 30, "cuarenta": 40, "cincuenta": 50, "sesenta": 60, "setenta": 70, "ochenta": 80, "noventa": 90, "cien": 100]
    /// Solo toca números que siguen a «las», «en», «volumen», «caza»… Un «uno» suelto se queda como está.
    static func digits(_ s: String) -> String {
        let t = Words.tokens(s); var out = "", at = s.startIndex, i = 0
        func number(_ i: Int) -> (Int, Int)? {
            guard i < t.count else { return nil }
            if let n = units[t[i].key] ?? Int(t[i].key) { return (n, 1) }
            guard let n = tens[t[i].key] else { return nil }
            if i + 2 < t.count, t[i + 1].key == "y", let u = units[t[i + 2].key], u > 0, u < 10 { return (n + u, 3) }
            return (n, 1)
        }
        while i < t.count {
            let hour = i > 0 && ["las", "la"].contains(t[i - 1].key) && i > 1 && t[i - 2].key == "a"
            let count = i > 0 && ["en", "de", "volumen", "al", "a", "caza", "durante"].contains(t[i - 1].key) && !hour
            guard hour || count, let (n, used) = number(i) else { i += 1; continue }
            var text = "\(n)", next = i + used
            if hour, n < 25 {
                // Pegado a la hora: «17:30» ya viene como dos números.
                if next < t.count, s[t[next - 1].range.upperBound..<t[next].range.lowerBound].contains(":") { i = next + 1; continue }
                if next + 1 < t.count, t[next].key == "y" {
                    if t[next + 1].key == "media" { text += ":30"; next += 2 } else if t[next + 1].key == "cuarto" { text += ":15"; next += 2 }
                    else if let (m, u) = number(next + 1), m < 60 { text += String(format: ":%02d", m); next += 1 + u }
                } else if next + 1 < t.count, t[next].key == "menos" {
                    let m = t[next + 1].key == "cuarto" ? 15 : number(next + 1)?.0 ?? 0
                    if m > 0, m < 60 { text = "\(n == 1 ? 12 : n - 1):" + String(format: "%02d", 60 - m); next += 2 }
                } else if let (m, u) = number(next), m >= 10, m < 60 { text += ":\(m)"; next += u }
            } else if n == 1, t[i].key == "una" { i += 1; continue }
            out += s[at..<t[i].range.lowerBound] + text; at = t[next - 1].range.upperBound; i = next
        }
        return out + s[at...]
    }
}

struct EarView: View {
    @ObservedObject var ear = Ear.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        HStack(spacing: 12) {
            Hero(mood: .listen, width: 58, height: 53, badge: false)
            VStack(alignment: .leading, spacing: 4) {
                Text(L(ear.command.isEmpty ? "Dime" : ear.command.count > 62 ? "…" + ear.command.suffix(58) : ear.command))
                    .font(.system(size: 13, weight: .medium)).lineLimit(2).contentTransition(.opacity).animation(.easeOut(duration: 0.15), value: ear.command)
                Bars(levels: ear.levels, color: hex(0xFFD27A)).frame(height: 16)
            }.frame(maxWidth: .infinity, alignment: .leading)
            IconButton(icon: "xmark", label: "Nada, déjalo", size: 10) { ear.rest() }
        }.padding(.horizontal, 18).padding(.top, app.notch.height - 1).frame(maxHeight: .infinity)
    }
}

/// El de macOS se pone gris cuando la ventana no tiene el teclado, y en el notch casi nunca lo tiene.
struct Switch: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { c.isOn.toggle() } label: {
            HStack(spacing: 8) {
                c.label
                Capsule().fill(c.isOn ? hex(0x4CC38A) : raised).frame(width: 30, height: 18)
                    .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(.white).frame(width: 14, height: 14).padding(2) }
            }.contentShape(Rectangle()).animation(Ease.quick, value: c.isOn)
        }.buttonStyle(Press()).accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

/// El interruptor y lo que está pasando, en Voz.
struct EarRow: View {
    @ObservedObject var ear = Ear.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: Binding(get: { app.save.ear }, set: { ear.toggle($0) })) { Text("«Oye \(app.save.name)»").font(.system(size: 13, weight: .semibold)) }.toggleStyle(Switch())
            Text(L(line)).font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            if app.save.ear, Ear.teachable(ear.missed) {
                HStack(spacing: 6) {
                    Text("Oí «\(ear.missed)»").font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(1)
                    Button("Te llamaba a ti") { ear.teach() }.buttonStyle(Pill()).help("Aprende que «\(ear.missed)» es como suena tu «Oye \(app.save.name)»")
                }.transition(.opacity)
            }
        }.animation(Ease.smooth, value: ear.missed)
    }
    private var line: String {
        if !app.save.ear { return "Llámame sin tocar nada: «Oye \(app.save.name), ¿qué tengo hoy?»" }
        return ear.pause.isEmpty ? "Te escucho. Lo que oigo no sale de tu Mac." : ear.pause + ": ahora no escucho."
    }
}
