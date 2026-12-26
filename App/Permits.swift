// Qué permisos de macOS tiene Nox, para qué los usa y cómo darlos.
import AppKit
import AVFoundation
import EventKit
import SwiftUI

@MainActor
final class Permits: ObservableObject {
    enum Kind: String, CaseIterable, Identifiable {
        case mic, paste, screen, calendar, terminal, mail
        var id: String { rawValue }
        var name: String { ["mic": "Micrófono", "paste": "Accesibilidad", "screen": "Grabación de pantalla y audio", "calendar": "Calendario", "terminal": "Controlar Terminal", "mail": "Controlar Mail"][rawValue]! }
        var why: String { ["mic": "Para dictar, tomar notas de llamadas y oírte decir «Oye Nox».", "paste": "Para pegar lo que dictas en la app que tengas delante.", "screen": "Para oír a los demás en una llamada y para pasarle al chat la ventana a la que arrastres a Nox. Solo hace esa foto cuando tú lo sueltas ahí.",
                           "calendar": "Para avisarte antes de tus reuniones.", "terminal": "Para llevarte a la pestaña de cada sesión.", "mail": "Para leer y resumir tu correo."][rawValue]! }
        var icon: String { ["mic": "mic.fill", "paste": "accessibility", "screen": "rectangle.inset.filled.badge.record", "calendar": "calendar", "terminal": "terminal.fill", "mail": "envelope.fill"][rawValue]! }
        var pane: String { ["mic": "Microphone", "paste": "Accessibility", "screen": "ScreenCapture", "calendar": "Calendars", "terminal": "Automation", "mail": "Automation"][rawValue]! }
        /// En estos macOS a veces conserva una entrada vieja que aparece encendida pero ya no vale.
        var sticky: Bool { self == .paste || self == .screen }
    }
    enum State { case yes, no, ask, later }     // dado, denegado, sin pedir, se sabe al usarlo
    static let shared = Permits()
    @Published var state: [Kind: State] = [:]
    @Published var tried: Set<Kind> = []

    func refresh() {
        var s = state
        func from(_ raw: Int, yes: Int) -> State { raw == yes ? .yes : raw == 0 ? .ask : .no }
        s[.mic] = from(AVCaptureDevice.authorizationStatus(for: .audio).rawValue, yes: AVAuthorizationStatus.authorized.rawValue)
        s[.paste] = AXIsProcessTrusted() ? .yes : .no
        s[.screen] = CGPreflightScreenCaptureAccess() ? .yes : .no
        s[.calendar] = from(EKEventStore.authorizationStatus(for: .event).rawValue, yes: EKAuthorizationStatus.fullAccess.rawValue)
        if s != state { state = s }
        for (k, id) in [(Kind.terminal, "com.apple.Terminal"), (.mail, "com.apple.mail")] { check(k, id, ask: false) }
    }
    /// macOS solo contesta si la otra app está abierta. Puede tardar, así que se pregunta aparte.
    private func check(_ k: Kind, _ id: String, ask: Bool) {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty else { if state[k] == nil { state[k] = .later }; return }
        DispatchQueue.global(qos: .userInitiated).async {
            let to = NSAppleEventDescriptor(bundleIdentifier: id)
            let r = AEDeterminePermissionToAutomateTarget(to.aeDesc, typeWildCard, typeWildCard, ask)
            let s: State = r == noErr ? .yes : Int(r) == errAEEventNotPermitted ? .no : Int(r) == -1744 ? .ask : .later
            DispatchQueue.main.async { MainActor.assumeIsolated { if Permits.shared.state[k] != s { Permits.shared.state[k] = s } } }
        }
    }
    func fix(_ k: Kind) {
        tried.insert(k)
        switch k {
        case .mic where state[k] == .ask: Task { _ = await Mic.allowed(); refresh() }
        case .calendar where state[k] == .ask: Day.shared.request()
        case .paste: _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary); openPrivacy(k.pane)
        case .screen: CGRequestScreenCaptureAccess(); openPrivacy(k.pane)
        case .terminal where state[k] == .ask: check(k, "com.apple.Terminal", ask: true)
        case .mail where state[k] == .ask: check(k, "com.apple.mail", ask: true)
        default: openPrivacy(k.pane)
        }
    }
    /// macOS aplica algunos permisos solo al volver a abrir la app.
    static func reopen() {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        // La ruta va como argumento, no dentro de la orden.
        p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"", "nox", String(getpid()), Bundle.main.bundlePath]
        if (try? p.run()) != nil { NSApp.terminate(nil) }
    }
}

struct PermitsSection: View {
    @ObservedObject var m = Permits.shared
    var titled = true       // en su propia página el título ya está arriba
    var body: some View {
        Section {
            ForEach(Permits.Kind.allCases) { k in
                let s = m.state[k] ?? .later
                LabeledContent {
                    switch s {
                    case .yes: Label("Dado", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .ask: Button("Permitir…") { m.fix(k) }
                    case .no: Button("Abrir Ajustes…") { m.fix(k) }
                    case .later: Text("Se pide al usarlo").foregroundStyle(.secondary)
                    }
                } label: {
                    Label(L(k.name), systemImage: k.icon)
                    Text(L(k.why))
                    if s == .no, k.sticky, m.tried.contains(k) { Text("Si Nox ya sale activado en la lista, quítalo con «−», vuelve a añadirlo y pulsa Reabrir Nox.").foregroundStyle(.orange) }
                }
            }
            if !m.tried.isEmpty { Button("Reabrir Nox") { Permits.reopen() } }
        } header: { if titled { Text("Permisos") } } footer: { Text("Todos son opcionales: sin uno, solo deja de funcionar lo que pone al lado.") }
        .task { while !Task.isCancelled { if SettingsWindow.visible { m.refresh() }; try? await Task.sleep(for: .seconds(1.5)) } }
    }
}
