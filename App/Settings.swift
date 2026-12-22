// Ventana de ajustes.
import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class SettingsModel: ObservableObject {
    static let shared = SettingsModel()
    @Published var hooked = HookInstaller.connected
    @Published var replies = HookInstaller.replies
    @Published var message = ""
    @Published var key = ""
    @Published var hasKey = Keychain.exists
    @Published var login = SMAppService.mainApp.status == .enabled

    func hooks(_ t: HookTarget, _ on: Bool) {
        let a = NSAlert()
        a.messageText = on ? "¿Conectar Nox con \(t.name)?" : "¿Desconectar Nox de \(t.name)?"
        a.informativeText = on
            ? "Se añadirán avisos (hooks) para \(t.events.count) eventos en:\n\(t.settings.path)\n\n\(t.id == "claude" ? "Al acabar cada turno, uno se queda esperando por si le respondes desde el notch.\n\n" : "")Solo hablan con Nox dentro de tu Mac. Tus otros ajustes no cambian y se guarda una copia antes. Si Nox está cerrado, \(t.name) funciona como siempre."
            : "Se quitarán solo los hooks de Nox. Antes se guarda una copia de tus ajustes."
        a.addButton(withTitle: on ? "Conectar" : "Desconectar"); a.addButton(withTitle: "Cancelar")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        do {
            if on { try HookInstaller.install(t) } else { try HookInstaller.remove(t) }
            message = on ? "\(t.name) conectado. \(t.note)" : "\(t.name) desconectado."
        } catch { message = error.localizedDescription }
        hooked = HookInstaller.connected; replies = HookInstaller.replies
    }
    func saveKey() {
        let ok = Keychain.write(key.trimmingCharacters(in: .whitespacesAndNewlines))
        if ok { key = ""; hasKey = Keychain.exists; message = "Clave guardada en el Llavero." } else { message = "No pude guardar la clave en el Llavero." }
    }
    func setLogin(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { message = "macOS no lo permitió: \(error.localizedDescription)" }
        login = SMAppService.mainApp.status == .enabled
    }
}

struct SettingsView: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var m = SettingsModel.shared
    @ObservedObject var speaker = Speaker.shared
    var body: some View {
        Form {
            Section("Nox") {
                TextField("Nombre", text: $app.save.name)
                Toggle("Sonidos", isOn: $app.save.sound)
                Toggle("Esconderse cuando no pasa nada", isOn: $app.save.hideIdle)
                Toggle("Abrir al pasar el cursor", isOn: $app.save.openOnHover)
                Toggle("Toque en el trackpad al asomar", isOn: $app.save.haptics)
                Toggle("Abrir al iniciar sesión", isOn: Binding(get: { m.login }, set: { m.setLogin($0) }))
                Picker("Sugerir un descanso", selection: $app.save.breakMinutes) {
                    Text("Nunca").tag(0); Text("Cada 25 minutos").tag(25); Text("Cada 50 minutos").tag(50); Text("Cada 90 minutos").tag(90)
                }
            }
            PermitsSection()
            Section {
                ComboRow(title: "Abrir el chat", job: .chat)
                ComboRow(title: "Dictar en cualquier app", job: .voice)
                if app.save.chatKey != .chat || app.save.voiceKey != .voice || app.save.chatOff || app.save.voiceOff { Button("Volver a los de siempre") { Keys.shared.reset() } }
            } header: { Text("Atajos") } footer: { Text("Funcionan desde cualquier app. Pulsa uno para cambiarlo.") }
            Section {
                ForEach(HookTarget.all) { t in
                    let on = m.hooked.contains(t.id)
                    let old = on && t.id == "claude" && !m.replies
                    LabeledContent {
                        HStack { if old { Button("Actualizar…") { m.hooks(t, true) } }; Text(on ? "Conectado" : t.present ? "Sin conectar" : "No está en este Mac").foregroundStyle(.secondary); Button(on ? "Desconectar…" : "Conectar…") { m.hooks(t, !on) }.disabled(!on && !t.present) }
                    } label: { Text(t.name); if old { Text("Actualiza la conexión para poder responder desde el notch.").foregroundStyle(.orange) } }
                }
            } header: { Text("Agentes") } footer: { Text("Muestra tus sesiones. En Claude Code y Codex también apruebas permisos desde el notch. Las copias de tus ajustes quedan en la carpeta de datos de Nox.") }
            Section {
                Picker("Responde con", selection: Binding(get: { Chat.shared.provider }, set: { app.save.provider = $0 })) {
                    Text("Tu plan de Claude (Claude Code)").tag("cli"); Text("Clave de API").tag("api")
                }
                Picker("Modelo", selection: $app.save.model) { ForEach(Chat.models, id: \.0) { Text($0.1).tag($0.0) } }
                if Chat.shared.provider == "api" {
                    HStack { SecureField(m.hasKey ? "Hay una clave guardada" : "sk-ant-…", text: $m.key); Button("Guardar") { m.saveKey() }.disabled(m.key.isEmpty) }
                    if m.hasKey { Button("Borrar clave") { Keychain.write(""); m.hasKey = Keychain.exists } }
                } else if ClaudeCLI.path == nil { Text("No encuentro Claude Code en este Mac.").foregroundStyle(.red) }
            } header: { Text("Chat") } footer: { Text("Lo que escribes en el chat y los archivos que adjuntas se envían a Claude. Las órdenes como «abre Safari» se resuelven en tu Mac.") }
            Section {
                Toggle("Mostrar y controlar lo que suena", isOn: Binding(get: { app.save.player }, set: { app.save.player = $0; $0 ? Music.shared.start() : Music.shared.stop() }))
            } header: { Text("Música") } footer: { Text("Funciona con cualquier app, también con el navegador.") }
            Section {
                Toggle("Pulir lo dictado con Claude", isOn: $app.save.polish)
                Button("Palabras y frases…") { app.show(.voice); WordBook.shared.open = true }
            } header: { Text("Voz") } footer: { Text("Tu voz se convierte en texto en el Mac. Si lo pules, el texto (no el audio) se envía a Claude y tarda unos segundos más. Tus palabras y frases guardadas van tapadas.") }
            Section {
                Toggle("Escuchar «Oye \(app.save.name)»", isOn: Binding(get: { app.save.ear }, set: { Ear.shared.toggle($0) }))
                Toggle("Contestar en voz alta", isOn: $app.save.aloud)
                Picker("Voz", selection: $app.save.voice) {
                    Text("La mejor que tengas" + (speaker.voices.first.map { ": \($0.name), \(Speaker.grade($0))" } ?? "")).tag("")
                    ForEach(speaker.voices.filter { !Speaker.robot($0) || $0.identifier == app.save.voice }, id: \.identifier) { v in Text("\(v.name) · \(Speaker.grade(v)) · \(Speaker.place(v))").tag(v.identifier) }
                }
                LabeledContent(speaker.basic ? "Solo tienes voces básicas. Las «mejoradas» y «premium» suenan mucho más naturales y son gratis." : "Hay más voces para descargar, gratis.") {
                    Button(speaker.on ? "Callar" : "Probar") { speaker.on ? speaker.stop() : speaker.say("Hola, soy \(app.save.name). Así sueno cuando te leo algo en voz alta.") }
                    Button("Descargar voces…") { Speaker.download() }
                }
                if !app.save.wakeHeard.isEmpty { LabeledContent("También respondo a: " + app.save.wakeHeard.map { "«\($0)»" }.joined(separator: ", ")) { Button("Olvidar") { app.save.wakeHeard = [] } } }
            } header: { Text("Oye \(app.save.name)") } footer: { Text("El micrófono del Mac se queda abierto y macOS muestra un punto naranja en la barra de menús. Lo que oye se convierte en texto en el Mac y se olvida; solo lo que dices después de «Oye \(app.save.name)» puede ir a Claude, si es una pregunta. Para una voz mejor: en Ajustes del Sistema, Accesibilidad, Contenido leído, abre «Voz del sistema», entra en gestionar voces y descarga en Español una «mejorada» o «premium»; Nox la usa sola. Las de Siri no sirven: macOS no las presta a otras apps. No escucha con la pantalla apagada ni durante una llamada.") }
            Section {
                Toggle("Resumen de la mañana", isOn: $app.save.morning)
                if app.save.morning { Picker("A partir de las", selection: $app.save.morningHour) { ForEach(5..<12, id: \.self) { Text("\($0):00").tag($0) } } }
            } header: { Text("Tu día") } footer: { Text("La primera vez que uses el Mac cada mañana. Se prepara en el Mac, sin enviar nada.") }
            Section {
                Toggle("Correo de la app Mail", isOn: $app.save.mail)
                Toggle("Pull requests de GitHub", isOn: $app.save.github)
            } header: { Text("Conexiones") } footer: { Text("Un correo solo se envía a Claude cuando pulsas Resumir o Responder. Nox nunca envía correos por ti.") }
            if !m.message.isEmpty { Text(m.message) }
            Button("Abrir la carpeta de datos") { NSWorkspace.shared.open(Store.home) }
        }.formStyle(.grouped).frame(width: 500, height: 680)
    }
}

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?
    static var visible: Bool { window?.isVisible ?? false }
    static func show() {
        if window == nil {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 500, height: 680), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "Ajustes de Nox"; w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: SettingsView()); w.center()
            window = w
        }
        SettingsModel.shared.hooked = HookInstaller.connected; SettingsModel.shared.replies = HookInstaller.replies; Permits.shared.refresh()
        NoxApp.shared.close(); NSApp.activate(); window?.makeKeyAndOrderFront(nil)
    }
}
