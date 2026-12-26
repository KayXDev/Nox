// Los controles del Mac: volumen, salida de sonido, modo oscuro, no dormir y apagar la pantalla. Todo con lo que macOS ofrece para ello.
import AppKit
import AudioToolbox
import CoreAudio
import IOKit.pwr_mgt
import SwiftUI

@MainActor
final class Controls: ObservableObject {
    static let shared = Controls()
    struct Output: Identifiable, Equatable { let id: AudioDeviceID; var name: String, icon: String }
    @Published var volume = 0.5
    @Published var canVolume = true        // hay salidas (una tele por HDMI) que no dejan tocar el volumen
    @Published var muted = false
    @Published var outputs: [Output] = []
    @Published var current: AudioDeviceID = 0
    @Published var dark = false
    @Published var awake = false
    @Published var awakeSince: Date?
    @Published var note = ""
    @Published var hud = false             // el volumen se está viendo en la isla
    private var hudTurn = 0
    private var primed = false             // ya se leyó una vez: lo de antes no cuenta como cambio
    private var tap: CFMachPort?
    /// En las pruebas, el vídeo y las capturas no se toca el Mac de verdad: los botones solo cambian lo que se ve.
    var dry = Updater.testing
    private var assertion = IOPMAssertionID(0)
    private var watched: AudioDeviceID = 0
    private var block: AudioObjectPropertyListenerBlock?
    private var started = false

    // MARK: Sonido, con CoreAudio

    nonisolated static func at(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
    nonisolated private static let system = AudioObjectID(kAudioObjectSystemObject)
    nonisolated static func defaultOutput() -> AudioDeviceID? {
        var a = at(kAudioHardwarePropertyDefaultOutputDevice), id = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectGetPropertyData(system, &a, 0, nil, &n, &id) == noErr && id != 0 ? id : nil
    }
    nonisolated private static func number<T>(_ d: AudioObjectID, _ a: AudioObjectPropertyAddress, _ zero: T) -> T? {
        var a = a, v = zero, n = UInt32(MemoryLayout<T>.size)
        return AudioObjectHasProperty(d, &a) && AudioObjectGetPropertyData(d, &a, 0, nil, &n, &v) == noErr ? v : nil
    }
    nonisolated private static func put<T>(_ d: AudioObjectID, _ a: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var a = a, v = value, can = DarwinBoolean(false)
        guard AudioObjectHasProperty(d, &a), AudioObjectIsPropertySettable(d, &a, &can) == noErr, can.boolValue else { return false }
        return AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<T>.size), &v) == noErr
    }
    nonisolated static let level = at(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput)
    nonisolated static let silence = at(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)
    /// El icono que mejor cuenta qué es cada salida.
    nonisolated static func icon(transport: UInt32, name: String) -> String {
        let n = name.lowercased()
        if n.contains("airpods max") { return "airpodsmax" }
        if n.contains("airpods pro") { return "airpodspro" }
        if n.contains("airpods") { return "airpods" }
        if n.contains("homepod") { return "homepod.fill" }
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn: return n.contains("headphone") || n.contains("auricular") ? "headphones" : "laptopcomputer"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: return "headphones"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: return "display"
        case kAudioDeviceTransportTypeAirPlay: return "airplayaudio"
        case kAudioDeviceTransportTypeUSB, kAudioDeviceTransportTypeThunderbolt: return "hifispeaker.fill"
        case kAudioDeviceTransportTypeVirtual, kAudioDeviceTransportTypeAggregate: return "waveform"
        default: return "speaker.wave.2.fill"
        }
    }
    /// Las salidas de sonido que hay ahora mismo: los aparatos que tienen por dónde sonar.
    nonisolated static func devices() -> [Output] {
        var a = at(kAudioHardwarePropertyDevices), size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var s = at(kAudioDevicePropertyStreams, kAudioDevicePropertyScopeOutput), n = UInt32(0)
            guard AudioObjectGetPropertyDataSize(id, &s, 0, nil, &n) == noErr, n > 0 else { return nil }
            var w = at(kAudioObjectPropertyName), name: Unmanaged<CFString>?; n = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            guard AudioObjectGetPropertyData(id, &w, 0, nil, &n, &name) == noErr, let text = name?.takeRetainedValue() as String?, !text.isEmpty else { return nil }
            let kind = number(id, at(kAudioDevicePropertyTransportType), UInt32(0)) ?? 0
            return Output(id: id, name: text, icon: icon(transport: kind, name: text))
        }
    }

    /// Lee cómo está todo. Barato: se puede llamar cada vez que algo cambia.
    func refresh() {
        dark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        guard !dry else { return }
        outputs = Self.devices()
        guard let d = Self.defaultOutput() else { current = 0; canVolume = false; return }
        let before = (current, volume, muted)
        current = d
        if let v = Self.number(d, Self.level, Float32(0)) { volume = Double(min(1, max(0, v))); canVolume = true } else { canVolume = false }
        muted = (Self.number(d, Self.silence, UInt32(0)) ?? 0) != 0
        follow(d)
        // Un cambio en la misma salida (las teclas, otra app) se enseña en la isla; cambiar de salida ya tiene su escena.
        if primed, before.0 == d, canVolume, abs(before.1 - volume) > 0.004 || before.2 != muted { pop() }
        primed = true
    }
    /// Se entera al momento si subes el volumen con las teclas o cambias de salida en otro sitio.
    func start() {
        guard !started, !dry else { refresh(); return }
        started = true
        for s in [kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDevices] {
            var a = Self.at(s)
            AudioObjectAddPropertyListenerBlock(Self.system, &a, DispatchQueue.main) { _, _ in MainActor.assumeIsolated { Controls.shared.refresh() } }
        }
        DistributedNotificationCenter.default().addObserver(forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Controls.shared.refresh() }
        }
        refresh()
    }
    private func follow(_ d: AudioDeviceID) {
        guard d != watched else { return }
        if watched != 0, let block { for var a in [Self.level, Self.silence] { AudioObjectRemovePropertyListenerBlock(watched, &a, DispatchQueue.main, block) } }
        let fresh: AudioObjectPropertyListenerBlock = { _, _ in MainActor.assumeIsolated { Controls.shared.refresh() } }
        for var a in [Self.level, Self.silence] { AudioObjectAddPropertyListenerBlock(d, &a, DispatchQueue.main, fresh) }
        watched = d; block = fresh
    }

    /// Enseña el volumen en la isla un momento. Con el panel abierto no hace falta: ya se ve lo que haces.
    func pop() {
        let app = NoxApp.shared
        guard app.save.volumeHud, !app.open else { return }
        hud = true; hudTurn += 1; let mine = hudTurn
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) { MainActor.assumeIsolated { if self.hudTurn == mine { self.hud = false } } }
    }

    // MARK: Las teclas de volumen

    enum MediaKey: Equatable { case up, down, mute }
    /// Lo que dice un evento de tecla especial: cuál es y si se está pulsando. Las demás (brillo, música) no son cosa de Nox.
    nonisolated static func mediaKey(subtype: Int, data1: Int) -> (key: MediaKey, down: Bool)? {
        guard subtype == 8 else { return nil }
        let code = (data1 & 0xFFFF0000) >> 16, down = ((data1 & 0xFF00) >> 8) == 0xA
        switch code { case 0: return (.up, down); case 1: return (.down, down); case 7: return (.mute, down); default: return nil }
    }
    /// Un paso de volumen, como el de macOS: dieciséis de abajo arriba; con Mayúsculas y Opción, cuatro veces más fino.
    nonisolated static func stepped(_ v: Double, up: Bool, fine: Bool) -> Double {
        let n: Double = fine ? 64 : 16
        return min(1, max(0, ((v * n).rounded() + (up ? 1 : -1)) / n))
    }
    func pressed(_ key: MediaKey, fine: Bool) {
        switch key {
        case .mute: setMuted(!muted)
        case .up: setVolume(Self.stepped(muted ? 0 : volume, up: true, fine: fine))
        case .down: setVolume(Self.stepped(volume, up: false, fine: fine))
        }
        pop()
    }
    /// Si lo eliges, Nox atiende él las teclas de volumen: así no sale el aviso de macOS encima del suyo. Hace falta el permiso de Accesibilidad.
    func watchKeys(_ on: Bool) {
        if !on {
            if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap); self.tap = nil }
            return
        }
        guard tap == nil, !dry, AXIsProcessTrusted() else { return }
        let callback: CGEventTapCallBack = { _, type, event, _ in
            let pass = Unmanaged.passUnretained(event)
            guard Thread.isMainThread else { return pass }
            return MainActor.assumeIsolated {
                let c = Controls.shared
                // macOS apaga la escucha si alguna vez tarda: se vuelve a encender.
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput { if let t = c.tap { CGEvent.tapEnable(tap: t, enable: true) }; return pass }
                guard type.rawValue == 14, c.canVolume, c.current != 0, let e = NSEvent(cgEvent: event), let k = Controls.mediaKey(subtype: Int(e.subtype.rawValue), data1: e.data1) else { return pass }
                if k.down { c.pressed(k.key, fine: e.modifierFlags.contains(.shift) && e.modifierFlags.contains(.option)) }
                return nil
            }
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: CGEventMask(1 << 14), callback: callback, userInfo: nil) else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        CGEvent.tapEnable(tap: t, enable: true); tap = t
    }
    var keysOn: Bool { tap != nil }
    /// Se llama cada pocos segundos: recoge un permiso recién dado o un ajuste recién cambiado.
    func tick() { let s = NoxApp.shared.save; watchKeys(s.volumeHud && s.volumeKeys) }

    func setVolume(_ v: Double) {
        let v = min(1, max(0, v))
        volume = v
        // Subir el volumen desde el silencio lo quita, como hacen las teclas.
        if muted, v > 0 { setMuted(false) }
        guard !dry, current != 0 else { return }
        if !Self.put(current, Self.level, Float32(v)) { canVolume = false }
    }
    func setMuted(_ on: Bool) {
        muted = on
        guard !dry, current != 0 else { return }
        if !Self.put(current, Self.silence, UInt32(on ? 1 : 0)) { refresh() }
    }
    func choose(_ o: Output) {
        guard o.id != current else { return }
        if dry { current = o.id; return }
        var a = Self.at(kAudioHardwarePropertyDefaultOutputDevice), id = o.id
        if AudioObjectSetPropertyData(Self.system, &a, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &id) != noErr { note = "macOS no me dejó cambiar la salida de sonido." } else { note = "" }
        refresh()
    }
    var output: Output? { outputs.first { $0.id == current } }
    /// El altavoz con más o menos ondas según lo alto que esté.
    nonisolated static func speaker(_ volume: Double, muted: Bool) -> String {
        muted || volume <= 0.001 ? "speaker.slash.fill" : volume < 0.34 ? "speaker.wave.1.fill" : volume < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    // MARK: Modo oscuro

    /// macOS no deja cambiar el aspecto más que pidiéndoselo a System Events, y la primera vez pregunta si Nox puede.
    func setDark(_ on: Bool) {
        dark = on; note = ""
        guard !dry else { return }
        Script.run("tell application \"System Events\" to tell appearance preferences to set dark mode to \(on)") { result in
            let c = Controls.shared
            if result == nil { c.note = "macOS no me dejó cambiar el aspecto. Dale permiso en Ajustes del Sistema → Privacidad y seguridad → Automatización." }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { MainActor.assumeIsolated { c.refresh() } }
        }
    }

    // MARK: No dormir

    /// Mientras está puesto, ni la pantalla ni el Mac se duermen solos. Se quita al apagarlo o al cerrar Nox.
    func setAwake(_ on: Bool) {
        if on == awake { return }
        if dry { awake = on; awakeSince = on ? Date() : nil; return }
        if on {
            var id = IOPMAssertionID(0)
            guard IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Nox: no dormir" as CFString, &id) == kIOReturnSuccess else {
                note = "macOS no me dejó mantenerlo despierto."; return
            }
            assertion = id; awake = true; awakeSince = Date(); note = ""
        } else {
            if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
            awake = false; awakeSince = nil
        }
    }
    /// Apaga la pantalla ya, sin dormir el Mac.
    func screenOff() {
        guard !dry else { return }
        DispatchQueue.global(qos: .utility).async { Process.launch("/usr/bin/pmset", ["displaysleepnow"]) }
    }
    /// Salidas de mentira para las pruebas, el vídeo y las capturas.
    func stage(volume v: Double = 0.62) {
        outputs = [Output(id: 1, name: L("Altavoces del MacBook Pro"), icon: "laptopcomputer"), Output(id: 2, name: "AirPods Pro", icon: "airpodspro"), Output(id: 3, name: "Studio Display", icon: "display")]
        current = 1; volume = v; muted = false; canVolume = true; dark = true; awake = false; awakeSince = nil; note = ""
    }
}

extension Dev {
    /// Lo que Nox lee del sonido de este Mac, sin cambiar nada (--soundinfo): cuántas salidas hay, si se puede tocar el volumen y la red.
    static func soundinfo() {
        let c = Controls.shared
        c.dry = false; c.refresh()
        // Escribir el mismo volumen que ya hay comprueba que se puede, sin que cambie nada.
        let same = c.volume; c.setVolume(same); c.refresh()
        let t = MacInfo.traffic()
        print("salidas: \(c.outputs.count) (\(Set(c.outputs.map(\.icon)).sorted().joined(separator: ", "))); actual entre ellas: \(c.output != nil); volumen legible: \(c.canVolume); sigue igual: \(abs(c.volume - same) < 0.011); modo oscuro: \(c.dark); red con datos: \(t.down > 0 && t.up > 0)")
        exit(0)
    }
}

/// El volumen en la isla: Nox escucha, el altavoz cambia con lo alto que esté y la barra se mueve con cada pulsación.
struct VolumeView: View {
    @ObservedObject var c = Controls.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let v = c.muted ? 0 : c.volume, off = c.muted || c.volume <= 0.001
        HStack(spacing: 9) {
            Hero(mood: off ? .sleep : v > 0.8 ? .dance : .listen, width: 31, height: 28)
            Image(systemName: Controls.speaker(c.volume, muted: c.muted)).contentTransition(.symbolEffect(.replace)).font(.system(size: 13, weight: .semibold))
                .foregroundStyle(off ? ControlsView.rose : .white).frame(width: 22)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.16)).overlay(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: off ? [faint, faint] : [.white.opacity(0.85), .white], startPoint: .leading, endPoint: .trailing)).frame(width: max(6, g.size.width * v))
                }
            }.frame(height: 6)
            Text(verbatim: off ? "0" : "\(Int((v * 100).rounded()))").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(off ? ControlsView.rose : soft)
                .frame(width: 26, alignment: .trailing).contentTransition(.numericText(value: v))
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: v).animation(Ease.quick, value: off)
        .padding(.horizontal, 16).padding(.top, app.notch.height - 2).frame(maxHeight: .infinity)
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(L("Volumen") + ": " + (off ? L("Silencio") : "\(Int((v * 100).rounded())) %")))
    }
}

/// La cuenta atrás, en la pestaña de controles: de un clic se pone una; en marcha, se ve lo que queda.
struct TimerStrip: View {
    @ObservedObject var app = NoxApp.shared
    static let tint = hex(0xFFB454)
    var body: some View {
        HStack(spacing: 8) {
            if let c = app.save.timers.first {
                let left = c.end.timeIntervalSince(app.now)
                Image(systemName: "timer").font(.system(size: 14, weight: .semibold)).foregroundStyle(Self.tint).frame(width: 20)
                Text(verbatim: Countdown.clock(left)).font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit().contentTransition(.numericText(countsDown: true)).animation(Ease.quick, value: Int(left))
                Text(verbatim: (c.label.isEmpty ? Countdown.span(c.seconds) : c.label) + (app.save.timers.count > 1 ? "  +\(app.save.timers.count - 1)" : "")).font(.system(size: 11.5)).foregroundStyle(soft).lineLimit(1)
                GeometryReader { g in
                    Capsule().fill(.white.opacity(0.13)).overlay(alignment: .leading) { Capsule().fill(Self.tint).frame(width: max(5, g.size.width * min(1, max(0, 1 - left / max(1, c.seconds))))) }
                }.frame(height: 5).animation(.linear(duration: 1), value: Int(left))
                Button("+1 min") { app.extendTimer() }.buttonStyle(Pill())
                Button("Parar") { app.stopTimers() }.buttonStyle(Pill())
            } else {
                Image(systemName: "timer").font(.system(size: 14, weight: .semibold)).foregroundStyle(soft).frame(width: 20)
                Text("Temporizador").font(.system(size: 12.5, weight: .semibold))
                Spacer(minLength: 4)
                ForEach([1, 5, 10, 15, 30], id: \.self) { m in Button("\(m) min") { app.startTimer(Double(m) * 60) }.buttonStyle(Pill()) }
            }
        }
        .padding(.horizontal, 12).frame(height: 38)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(cardColor))
        .help("También en el chat: «temporizador 10 minutos» o «avísame en 5 minutos»")
    }
}

/// La pestaña de controles: a la izquierda el sonido, a la derecha los interruptores.
struct ControlsView: View {
    @ObservedObject var c = Controls.shared
    @ObservedObject var app = NoxApp.shared
    static let sky = hex(0x5B95FF), night = hex(0x8B7BFF), coffee = hex(0xFFB454), rose = hex(0xFF7A7A)
    var body: some View {
        VStack(spacing: 8) {
        HStack(spacing: 8) {
            Card {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Sonido").font(.system(size: 13, weight: .semibold))
                    HStack(spacing: 8) {
                        Button { c.setMuted(!c.muted) } label: {
                            Image(systemName: Controls.speaker(c.volume, muted: c.muted)).contentTransition(.symbolEffect(.replace)).font(.system(size: 14, weight: .medium))
                                .foregroundStyle(c.muted ? Self.rose : .white).frame(width: 26, height: 24).contentShape(Rectangle())
                        }.buttonStyle(Press()).help(L(c.muted ? "Quitar el silencio" : "Silenciar")).accessibilityLabel(L(c.muted ? "Quitar el silencio" : "Silenciar"))
                        Slide(label: "Volumen", value: c.muted ? 0 : c.volume, color: c.muted ? faint : Self.sky) { c.setVolume($0) }.disabled(!c.canVolume).opacity(c.canVolume ? 1 : 0.4)
                        Text(verbatim: c.canVolume ? "\(Int((c.muted ? 0 : c.volume) * 100)) %" : "–").font(.system(size: 11.5, weight: .medium)).monospacedDigit().foregroundStyle(soft).frame(width: 36, alignment: .trailing)
                            .contentTransition(.numericText(value: c.volume))
                    }.animation(Ease.quick, value: c.volume).animation(Ease.quick, value: c.muted)
                    if !c.canVolume { Text("Esta salida lleva su propio volumen.").font(.system(size: 11)).foregroundStyle(faint) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Suena por").font(.system(size: 11)).foregroundStyle(faint)
                        if (2...3).contains(c.outputs.count) {
                            // Con pocas salidas se ven todas: cambiar es un clic.
                            ForEach(c.outputs) { o in
                                let on = o.id == c.current
                                Button { c.choose(o) } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: o.icon).font(.system(size: 12)).foregroundStyle(on ? Self.sky : soft).frame(width: 20)
                                        Text(verbatim: o.name).font(.system(size: 12, weight: on ? .semibold : .regular)).foregroundStyle(on ? .white : soft).lineLimit(1)
                                        Spacer(minLength: 0)
                                        if on { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Self.sky).transition(.scale.combined(with: .opacity)) }
                                    }
                                    .padding(.horizontal, 7).frame(height: 23).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Self.sky.opacity(0.14) : .clear)).contentShape(Rectangle())
                                }.buttonStyle(Press()).accessibilityLabel(Text(verbatim: o.name)).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                            }
                        } else {
                            HStack(spacing: 7) {
                                Image(systemName: c.output?.icon ?? "speaker.wave.2.fill").font(.system(size: 13)).foregroundStyle(Self.sky).frame(width: 20)
                                if c.outputs.count > 1 {
                                    MenuButton(title: c.output?.name ?? L("Sin salida"), size: 12.5, hint: "Elegir por dónde suena el Mac") {
                                        c.outputs.map { o in PopMenu.Item(title: o.name, icon: o.icon, on: o.id == c.current) { c.choose(o) } }
                                    }
                                } else { Text(verbatim: c.output?.name ?? L("Sin salida")).font(.system(size: 12.5, weight: .medium)).lineLimit(1) }
                                Spacer(minLength: 0)
                            }
                        }
                    }.animation(Ease.quick, value: c.current)
                    Spacer(minLength: 0)
                    if !c.note.isEmpty { Text(L(c.note)).font(.system(size: 11)).foregroundStyle(hex(0xFFD27A)).lineLimit(2).fixedSize(horizontal: false, vertical: true).transition(.soft(y: 6, scale: 1)) }
                }.frame(maxWidth: .infinity, alignment: .leading).animation(Ease.smooth, value: c.note)
            }
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Switch(icon: c.dark ? "moon.fill" : "sun.max.fill", title: "Modo oscuro", state: c.dark ? "Activado" : "Apagado", on: c.dark, tint: Self.night) { c.setDark(!c.dark) }
                    Switch(icon: c.awake ? "cup.and.saucer.fill" : "cup.and.saucer", title: "No dormir", state: c.awake ? "Despierto" : "Apagado", on: c.awake, tint: Self.coffee) { c.setAwake(!c.awake) }
                }
                HStack(spacing: 8) {
                    Switch(icon: c.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", title: "Silencio", state: c.muted ? "Activado" : "Apagado", on: c.muted, tint: Self.rose) { c.setMuted(!c.muted) }
                    Switch(icon: "display", title: "Apagar pantalla", state: "Ahora", on: false, tint: Self.sky) { c.screenOff() }
                }
            }.frame(width: 300)
        }
        TimerStrip()
        }
        .onAppear { c.refresh() }
    }
    /// Un interruptor grande: se enciende con su color y dice cómo está.
    struct Switch: View {
        let icon: String, title: String, state: String
        var on: Bool, tint: Color
        let action: () -> Void
        var body: some View {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 0) {
                    Image(systemName: icon).contentTransition(.symbolEffect(.replace)).font(.system(size: 15, weight: .semibold)).foregroundStyle(on ? .white : soft)
                        .frame(width: 30, height: 30).background(Circle().fill(on ? tint : .white.opacity(0.09)))
                    Spacer(minLength: 4)
                    Text(L(title)).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(L(state)).font(.system(size: 11)).foregroundStyle(on ? tint : faint).lineLimit(1).contentTransition(.opacity)
                }
                .padding(11).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? tint.opacity(0.16) : cardColor))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? tint.opacity(0.55) : .white.opacity(0.06), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(Press()).animation(Ease.quick, value: on)
            .accessibilityElement(children: .ignore).accessibilityLabel(Text(L(title) + ", " + L(state))).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        }
    }
}
