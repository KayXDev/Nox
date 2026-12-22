// Atajos de teclado para toda la pantalla: se eligen en Ajustes.
import AppKit
import Carbon.HIToolbox
import SwiftUI

struct Combo: Codable, Equatable {
    var code: UInt32, mods: UInt32      // mods, en el formato de Carbon
    static let chat = Combo(code: UInt32(kVK_ANSI_N), mods: UInt32(controlKey | optionKey))
    static let voice = Combo(code: UInt32(kVK_ANSI_D), mods: UInt32(controlKey | optionKey))

    init(code: UInt32, mods: UInt32) { self.code = code; self.mods = mods }
    init(_ e: NSEvent) {
        var m = 0; let f = e.modifierFlags
        if f.contains(.control) { m |= controlKey }; if f.contains(.option) { m |= optionKey }
        if f.contains(.shift) { m |= shiftKey }; if f.contains(.command) { m |= cmdKey }
        code = UInt32(e.keyCode); mods = UInt32(m)
    }
    private static let names: [Int: String] = [
        kVK_Space: "Espacio", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_ANSI_KeypadEnter: "⌅",
    ]
    private static let fkeys = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20]
    /// Lo que pone en tu teclado, no en uno americano.
    private var key: String {
        if let i = Self.fkeys.firstIndex(of: Int(code)) { return "F\(i + 1)" }
        if let n = Self.names[Int(code)] { return n }
        guard let src = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(), let raw = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var dead: UInt32 = 0, chars = [UniChar](repeating: 0, count: 4), n = 0
        data.withUnsafeBytes { b in
            _ = UCKeyTranslate(b.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &n, &chars)
        }
        let t = String(utf16CodeUnits: chars, count: n).uppercased()
        return t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Tecla \(code)" : t
    }
    var label: String {
        let m = Int(mods)
        return (m & controlKey != 0 ? "⌃" : "") + (m & optionKey != 0 ? "⌥" : "") + (m & shiftKey != 0 ? "⇧" : "") + (m & cmdKey != 0 ? "⌘" : "") + key
    }
    /// Por qué no vale, o nada si vale. Con una sola tecla modificadora se comería atajos de todas las apps, como ⌘C.
    var problem: String? {
        let count = [controlKey, optionKey, shiftKey, cmdKey].filter { Int(mods) & $0 != 0 }.count
        if count < 2, !Self.fkeys.contains(Int(code)) { return "Usa al menos dos de ⌃ ⌥ ⇧ ⌘ y otra tecla, o una tecla F." }
        if Self.system.contains(self) { return "\(label) ya lo usa macOS." }
        return nil
    }
    private static var system: [Combo] {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let all = list?.takeRetainedValue() as? [[String: Any]] else { return [] }
        return all.compactMap { k in
            guard k[kHISymbolicHotKeyEnabled as String] as? Bool == true, let c = k[kHISymbolicHotKeyCode as String] as? Int, let m = k[kHISymbolicHotKeyModifiers as String] as? Int, c >= 0, c < 0xFFFF else { return nil }
            return Combo(code: UInt32(c), mods: UInt32(m & (controlKey | optionKey | shiftKey | cmdKey)))
        }
    }
}

@MainActor
final class Keys: ObservableObject {
    enum Job: UInt32, CaseIterable { case chat = 1, voice }
    static let shared = Keys()
    @Published private(set) var recording: Job?
    @Published private(set) var problem: (job: Job, text: String)?
    var changed: () -> Void = {}
    private var refs: [Job: EventHotKeyRef] = [:]
    private var monitor: Any?, watch: Any?
    private var app: NoxApp { .shared }

    func combo(_ j: Job) -> Combo? { j == .chat ? (app.save.chatOff ? nil : app.save.chatKey) : (app.save.voiceOff ? nil : app.save.voiceKey) }
    func label(_ j: Job) -> String { combo(j)?.label ?? "Ninguno" }
    private func store(_ j: Job, _ c: Combo?) {
        if j == .chat { app.save.chatOff = c == nil; if let c { app.save.chatKey = c } } else { app.save.voiceOff = c == nil; if let c { app.save.voiceKey = c } }
    }

    /// Los pone en marcha y devuelve los que el sistema no aceptó.
    @discardableResult func register() -> Set<Job> {
        for r in refs.values { UnregisterEventHotKey(r) }; refs = [:]
        var bad = Set<Job>()
        for j in Job.allCases {
            guard let c = combo(j) else { continue }
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(c.code, c.mods, EventHotKeyID(signature: 0x4E4F5821, id: j.rawValue), GetApplicationEventTarget(), 0, &ref) == noErr, let ref { refs[j] = ref } else { bad.insert(j) }
        }
        changed(); return bad
    }
    func record(_ j: Job) {
        if recording != nil { stop(); return }
        // Mientras eliges, los atajos actuales descansan: así puedes pulsar uno que ya esté en uso.
        for r in refs.values { UnregisterEventHotKey(r) }; refs = [:]
        recording = j; problem = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in MainActor.assumeIsolated { Keys.shared.pressed(e) }; return nil }
        watch = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Keys.shared.stop() } }
    }
    func stop() {
        guard recording != nil else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }; if let watch { NotificationCenter.default.removeObserver(watch) }
        monitor = nil; watch = nil; recording = nil; register()
    }
    private func pressed(_ e: NSEvent) {
        guard let j = recording, !e.isARepeat else { return }
        let c = Combo(e)
        if c.mods == 0, Int(c.code) == kVK_Escape { stop(); return }
        if c.mods == 0, Int(c.code) == kVK_Delete { set(j, nil); return }
        set(j, c)
    }
    /// Solo cambia el atajo si vale; si no, se queda el que había y explica por qué.
    func set(_ j: Job, _ c: Combo?) {
        let old = combo(j), other = Job.allCases.first { $0 != j }!
        if let c {
            if let p = c.problem { problem = (j, p); return }
            if c == combo(other) { problem = (j, "\(c.label) ya lo usa Nox para \(other == .chat ? "abrir el chat" : "dictar")."); return }
        }
        problem = nil; store(j, c)
        if recording != nil { stop() } else { register() }
        if c != nil, refs[j] == nil { store(j, old); register(); problem = (j, "Otra app ya usa ese atajo.") }
    }
    func reset() { stop(); problem = nil; store(.chat, .chat); store(.voice, .voice); register() }
}

struct ComboRow: View {
    let title: String, job: Keys.Job
    @ObservedObject var keys = Keys.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let on = keys.recording == job
        LabeledContent {
            Button(L(on ? "Pulsa las teclas…" : keys.label(job))) { keys.record(job) }
                .monospacedDigit().accessibilityLabel("Cambiar el atajo: \(title). Ahora \(keys.label(job))")
        } label: {
            Text(L(title))
            if on { Text("Esc cancela. ⌫ lo deja sin atajo.") }
            if let p = keys.problem, p.job == job { Text(p.text).foregroundStyle(.orange) }
        }
    }
}
