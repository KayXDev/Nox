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
    @Published var hasKey = Keychain.has(SettingsModel.account)
    @Published var languages: [(String, String)] = []
    @Published var query = ""           // lo que buscas en los ajustes
    @Published var language = Lang.chosen
    static let startLanguage = Lang.chosen
    /// La clave que toca según con quién responda el chat.
    static var account: String { Chat.shared.other?.account ?? Keychain.claude }
    func syncKey() { key = ""; hasKey = Keychain.has(Self.account) }
    @Published var login = SMAppService.mainApp.status == .enabled

    func hooks(_ t: HookTarget, _ on: Bool) {
        let a = NSAlert()
        a.messageText = L(on ? "¿Conectar Nox con \(t.name)?" : "¿Desconectar Nox de \(t.name)?")
        a.informativeText = L(on
            ? "\(t.shape == .plugin ? "Se creará un archivo que avisa a Nox de \(t.events.count) eventos:" : "Se añadirán avisos (hooks) para \(t.events.count) eventos en:")\n\(t.settings.path)\n\n\(t.watchOnly ? "De \(t.name) Nox solo mira: los permisos los sigues aprobando en su ventana.\n\n" : "")\(t.id == "claude" ? "Al acabar cada turno, uno se queda esperando por si le respondes desde el notch.\n\n" : "")Solo hablan con Nox dentro de tu Mac. Tus otros ajustes no cambian y se guarda una copia antes. Si Nox está cerrado, \(t.name) funciona como siempre."
            : "Se quitarán solo los hooks de Nox. Antes se guarda una copia de tus ajustes.")
        a.addButton(withTitle: L(on ? "Conectar" : "Desconectar")); a.addButton(withTitle: L("Cancelar"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        do {
            if on { try HookInstaller.install(t) } else { try HookInstaller.remove(t) }
            message = on ? L("\(t.name) conectado.") + " " + L(t.note) : "\(t.name) desconectado."
        } catch { message = error.localizedDescription }
        hooked = HookInstaller.connected; replies = HookInstaller.replies
    }
    func saveKey() {
        let ok = Keychain.write(key.trimmingCharacters(in: .whitespacesAndNewlines), Self.account)
        if ok { syncKey(); if Chat.shared.other != nil { Chat.shared.loadModels() }; message = "Clave guardada en el Llavero." } else { message = "No pude guardar la clave en el Llavero." }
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
    @ObservedObject var up = Updater.shared
    @ObservedObject var chat = Chat.shared
    @ObservedObject var tg = Telegram.shared
    /// Si un apartado tiene que verse con lo que has escrito en el buscador.
    static func hit(_ words: String, _ query: String) -> Bool {
        func plain(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased() }
        let w = plain(words)
        return plain(query).split(separator: " ").allSatisfy { w.contains($0) }
    }
    static let words = ["nox nombre sonidos saludar saludo tapa abrir despertar cargador enchufar batería animación rayo esconderse notch pantalla monitor pestaña barra cursor trackpad iniciar sesión descanso general dock idioma language english bienvenida welcome ayuda", "permisos micrófono accesibilidad grabación pantalla calendario terminal mail privacidad automatización", "carpeta datos copias"]
    private func hit(_ words: String) -> Bool { Self.hit(words, m.query) }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Buscar en los ajustes", text: $m.query).textFieldStyle(.plain)
                if !m.query.isEmpty { Button { m.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel("Borrar la búsqueda") }
            }.padding(.horizontal, 10).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 9).fill(.quaternary.opacity(0.6))).padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 2)
        Form {
            if hit(Self.words[0]) { Section("Nox") {
                TextField("Nombre", text: $app.save.name)
                Toggle("Sonidos", isOn: $app.save.sound)
                if MacInfo.shared.hasBattery {
                    Picker("Al enchufar el Mac", selection: $app.save.plug) { ForEach(Charge.all, id: \.id) { Text(L($0.name)).tag($0.id) } }
                    if app.save.plug != "none" { Button("Probar la animación") { Charge.shared.play(style: app.save.plug, level: MacInfo.shared.battery, sound: true) } }
                }
                Toggle("Saludar al abrir el Mac", isOn: $app.save.hello)
                if app.save.hello { Button("Probar el saludo") { MacInfo.shared.greet(away: 0, force: true) } }
                if app.hasNotch { Toggle("Esconderse cuando no pasa nada", isOn: $app.save.hideIdle) }
                else { Picker("Sin notch, cuando no pasa nada", selection: $app.save.flat) { ForEach(Flat.all, id: \.id) { Text(L($0.hint)).tag($0.id) } } }
                if Island.screens.count > 1 || !app.save.screen.isEmpty {
                    Picker("Pantalla", selection: Binding(get: { app.save.screen }, set: { app.save.screen = $0; Island.shared.place() })) {
                        Text("Automática").tag(""); ForEach(Island.screens, id: \.self) { Text(verbatim: $0).tag($0) }
                        if !app.save.screen.isEmpty, !Island.screens.contains(app.save.screen) { Text(verbatim: app.save.screen).tag(app.save.screen) }
                    }
                }
                Toggle("Abrir al pasar el cursor", isOn: $app.save.openOnHover)
                Toggle("Toque en el trackpad al asomar", isOn: $app.save.haptics)
                Toggle("Abrir al iniciar sesión", isOn: Binding(get: { m.login }, set: { m.setLogin($0) }))
                Picker("Sugerir un descanso", selection: $app.save.breakMinutes) {
                    Text("Nunca").tag(0); Text("Cada 25 minutos").tag(25); Text("Cada 50 minutos").tag(50); Text("Cada 90 minutos").tag(90)
                }
                Picker("Idioma", selection: Binding(get: { m.language }, set: { m.language = $0; Lang.chosen = $0 })) {
                    Text("El de tu Mac").tag(""); Text(verbatim: "Español").tag("es"); Text(verbatim: "English").tag("en")
                }
                if m.language != SettingsModel.startLanguage { LabeledContent("Se verá al volver a abrir \(app.save.name).") { Button("Reabrir ahora") { Permits.reopen() } } }
                LabeledContent("Cómo funciona \(app.save.name)") { Button("Ver la bienvenida") { Welcome.shared.start(force: true) } }
                Toggle("Tener a \(app.save.name) en el Dock", isOn: Binding(get: { app.save.dock }, set: { app.save.dock = $0; SettingsWindow.dock() }))
            } }
            if hit(Self.words[1]) { PermitsSection() }
            if hit("momentos animación animaciones escenas batería baja auriculares airpods cascos agente termina celebrar confeti recordatorio campana pantalla monitor descarga descargas jornada tarde despedida probar") { Section {
                if MacInfo.shared.hasBattery { Toggle("Batería baja", isOn: $app.save.low) }
                Toggle("Unos auriculares que se conectan", isOn: $app.save.buds)
                Toggle("Una pantalla que se conecta", isOn: $app.save.screens)
                Toggle("Un agente que termina", isOn: $app.save.cheer)
                Toggle("Un recordatorio que vence", isOn: $app.save.remind)
                Toggle("Una descarga que termina", isOn: $app.save.downloads)
                Toggle("El final de la jornada", isOn: $app.save.dayEnd)
                if app.save.dayEnd { Picker("A partir de las", selection: $app.save.dayEndHour) { ForEach(15..<24, id: \.self) { Text("\($0):00").tag($0) } } }
                LabeledContent("Verlas ahora") {
                    Menu(L("Probar")) {
                        if MacInfo.shared.hasBattery { Button("Batería baja") { Charge.shared.low(level: min(MacInfo.shared.battery, 0.1), minutes: 24, sound: true) } }
                        Button("Auriculares") { MacInfo.shared.buds(MacInfo.sound().flatMap { $0.wireless ? $0.name : nil } ?? "AirPods Pro", force: true) }
                        Button("Pantalla") { let s = NSScreen.screens.last; MacInfo.shared.plugged(screen: s?.localizedName ?? "Studio Display", detail: s.map(MacInfo.detail) ?? "5120 × 2880 · 60 Hz", force: true) }
                        Button("Agente") { Charge.shared.cheer(project: app.save.name, agent: "Claude Code", line: L("Listo: he arreglado el fallo y pasan todas las pruebas."), plus: 128, minus: 34, sound: true) }
                        Button("Recordatorio") { Charge.shared.remind(L("Llamar al dentista para cambiar la cita"), at: Date(), sound: true) }
                        Button("Descarga") { Charge.shared.download(URL(fileURLWithPath: NSHomeDirectory() + "/Downloads/" + L("Informe trimestral.pdf")), size: 48_200_000, sound: true) }
                        Button("Fin de la jornada") { let line = Week.today(app.save.days); Charge.shared.evening(line.isEmpty ? "\(L("Tareas")): 5 · \(L("Foco")): 1 h 20 min" : line, at: Date(), sound: true) }
                    }.fixedSize()
                }
            } header: { Text("Momentos") } footer: { Text("Escenas cortas en el notch cuando pasa algo. Si hay otra cosa delante, o con «Reducir movimiento», sale el aviso de siempre. Para saber cuándo termina una descarga, Nox mira tu carpeta de Descargas cada pocos segundos; macOS te pedirá permiso la primera vez.") } }
            if hit("atajos teclado teclas abrir chat dictar dictado") { Section {
                ComboRow(title: "Abrir el chat", job: .chat)
                ComboRow(title: "Dictar en cualquier app", job: .voice)
                if app.save.chatKey != .chat || app.save.voiceKey != .voice || app.save.chatOff || app.save.voiceOff { Button("Volver a los de siempre") { Keys.shared.reset() } }
            } header: { Text("Atajos") } footer: { Text("Funcionan desde cualquier app. Pulsa uno para cambiarlo.") } }
            if hit("agentes claude code codex gemini cursor copilot antigravity hermes muse opencode amp hooks conectar sesiones permisos avisos") { Section {
                ForEach(HookTarget.all) { t in
                    let on = m.hooked.contains(t.id)
                    let old = on && t.id == "claude" && !m.replies
                    LabeledContent {
                        HStack { if old { Button("Actualizar…") { m.hooks(t, true) } }; Text(L(on ? "Conectado" : t.present ? "Sin conectar" : "No está en este Mac")).foregroundStyle(.secondary); Button(L(on ? "Desconectar…" : "Conectar…")) { m.hooks(t, !on) }.disabled(!on && !t.present) }
                    } label: { Text(L(t.name)); if old { Text("Actualiza la conexión para poder responder desde el notch.").foregroundStyle(.orange) } }
                }
            } header: { Text("Agentes") } footer: { Text("Muestra tus sesiones. En Claude Code y Codex también apruebas permisos desde el notch; en los demás ves qué hacen y te avisa cuando terminan o te esperan. Las copias de tus ajustes quedan en la carpeta de datos de Nox.") } }
            if hit("chat modelo clave api openai gemini deepseek ollama lm studio claude responde local buscar internet web búsqueda") { Section {
                Picker("Responde con", selection: Binding(get: { chat.provider }, set: { app.save.provider = $0; m.syncKey(); chat.loadModels() })) {
                    Text("Tu plan de Claude (Claude Code)").tag("cli"); Text("Clave de API de Claude").tag("api")
                    ForEach(Provider.others) { Text(L($0.name)).tag($0.id) }
                }
                if let p = chat.other {
                    let mine = app.save.otherModel[p.id] ?? "", all = chat.listed[p.id] ?? []
                    Picker("Modelo", selection: Binding(get: { mine }, set: { app.save.otherModel[p.id] = $0 })) {
                        if !all.contains(mine) { Text(L(mine.isEmpty ? "El primero que haya" : mine)).tag(mine) }
                        ForEach(all, id: \.self) { Text(L($0)).tag($0) }
                    }
                    LabeledContent(L(chat.listNote.isEmpty ? (p.local ? "\(p.short) tiene que estar abierto en tu Mac." : "La lista sale de tu cuenta de \(p.short).") : chat.listNote)) { Button("Cargar modelos") { chat.loadModels() } }
                    if p.local { TextField("Dirección", text: Binding(get: { app.save.localURL[p.id] ?? "" }, set: { app.save.localURL[p.id] = $0 }), prompt: Text(p.base)) }
                } else { Picker("Modelo", selection: $app.save.model) { ForEach(Chat.models, id: \.0) { Text(L($0.1)).tag($0.0) } } }
                if chat.provider == "api" || chat.other?.local == false {
                    HStack { SecureField(L(m.hasKey ? "Hay una clave guardada" : (chat.other?.hint ?? "sk-ant-…")), text: $m.key); Button("Guardar") { m.saveKey() }.disabled(m.key.isEmpty) }
                    if m.hasKey { Button("Borrar clave") { Keychain.write("", SettingsModel.account); m.syncKey() } }
                } else if chat.provider == "cli", ClaudeCLI.path == nil { Text("No encuentro Claude Code en este Mac.").foregroundStyle(.red) }
                if chat.other == nil {
                    Toggle(isOn: chat.provider == "cli" ? $app.save.webSearch : $app.save.webPaid) {
                        Text("Buscar en internet cuando haga falta")
                        Text(L(chat.provider == "cli" ? "Para noticias, precios o versiones. Va incluido en tu plan." : "Anthropic cobra cada búsqueda aparte: 1 céntimo de dólar, más lo que ocupe lo que encuentra."))
                    }
                }
            } header: { Text("Chat") } footer: { Text("Lo que escribes en el chat y los archivos que adjuntas se envían al modelo que elijas; con Ollama o LM Studio no salen de tu Mac. Las claves se guardan en el Llavero. Resúmenes, borradores y el pulido del dictado usan ese mismo modelo. Las órdenes como «abre Safari» se resuelven en tu Mac.") } }
            if hit("música musica reproductor suena spotify canción") { Section {
                Toggle("Mostrar y controlar lo que suena", isOn: Binding(get: { app.save.player }, set: { app.save.player = $0; $0 ? Music.shared.start() : Music.shared.stop() }))
            } header: { Text("Música") } footer: { Text("Funciona con cualquier app, también con el navegador.") } }
            if hit("voz dictado dictar idioma traducir prompt pulir palabras frases transcribir") { Section {
                Picker("Idioma del dictado", selection: $app.save.voiceLocale) {
                    Text("El de tu Mac").tag("")
                    ForEach(m.languages, id: \.0) { Text(L($0.1)).tag($0.0) }
                    if !app.save.voiceLocale.isEmpty, !m.languages.contains(where: { $0.0 == app.save.voiceLocale }) { Text(app.save.voiceLocale).tag(app.save.voiceLocale) }
                }
                .task { if m.languages.isEmpty { m.languages = await Dictation.languages() } }
                Picker("Al terminar de dictar", selection: Binding(get: { app.save.style }, set: { app.save.voiceStyle = $0; app.save.polish = $0 == "pulir" })) {
                    Text("Pegarlo tal cual").tag("tal"); Text("Pulirlo con Claude").tag("pulir"); Text("Traducirlo").tag("traducir"); Text("Convertirlo en un prompt").tag("prompt")
                }
                if app.save.style == "traducir" { Picker("Traducir al", selection: $app.save.voiceInto) { ForEach(Dictation.tongues, id: \.0) { Text(L($0.1)).tag($0.0) } } }
                Button("Palabras y frases…") { app.show(.voice); WordBook.shared.open = true }
            } header: { Text("Voz") } footer: { Text("Tu voz se convierte en texto en el Mac, sin conexión, con el modelo de Apple; la primera vez que uses un idioma se descarga. Si lo pules, lo traduces o lo conviertes en prompt, el texto (no el audio) se envía a Claude y tarda unos segundos más. Tus palabras y frases guardadas van tapadas.") } }
            if hit("oye nox escuchar micrófono voz alta hablar voces contestar") { Section {
                Toggle("Escuchar «Oye \(app.save.name)»", isOn: Binding(get: { app.save.ear }, set: { Ear.shared.toggle($0) }))
                Toggle("Contestar en voz alta", isOn: $app.save.aloud)
                Picker("Voz", selection: $app.save.voice) {
                    Text(verbatim: L("La mejor que tengas") + (speaker.voices.first.map { ": \($0.name), \(Speaker.grade($0))" } ?? "")).tag("")
                    ForEach(speaker.voices.filter { !Speaker.robot($0) || $0.identifier == app.save.voice }, id: \.identifier) { v in Text("\(v.name) · \(Speaker.grade(v)) · \(Speaker.place(v))").tag(v.identifier) }
                }
                LabeledContent(L(speaker.basic ? "Solo tienes voces básicas. Las «mejoradas» y «premium» suenan mucho más naturales y son gratis." : "Hay más voces para descargar, gratis.")) {
                    Button(L(speaker.on ? "Callar" : "Probar")) { speaker.on ? speaker.stop() : speaker.say("Hola, soy \(app.save.name). Así sueno cuando te leo algo en voz alta.") }
                    Button("Descargar voces…") { Speaker.download() }
                }
                if !app.save.wakeHeard.isEmpty { LabeledContent(L("También respondo a: " + app.save.wakeHeard.map { "«\($0)»" }.joined(separator: ", "))) { Button("Olvidar") { app.save.wakeHeard = [] } } }
            } header: { Text("Oye \(app.save.name)") } footer: { Text("El micrófono del Mac se queda abierto y macOS muestra un punto naranja en la barra de menús. Lo que oye se convierte en texto en el Mac y se olvida; solo lo que dices después de «Oye \(app.save.name)» puede ir a Claude, si es una pregunta. Para una voz mejor: en Ajustes del Sistema, Accesibilidad, Contenido leído, abre «Voz del sistema», entra en gestionar voces y descarga en Español una «mejorada» o «premium»; Nox la usa sola. Las de Siri no sirven: macOS no las presta a otras apps. No escucha con la pantalla apagada ni durante una llamada.") } }
            if hit("tu día dia resumen mañana hora agenda semana semanal domingo") { Section {
                Toggle("Resumen de la semana, los domingos por la tarde", isOn: $app.save.weekly)
                Toggle("Resumen de la mañana", isOn: $app.save.morning)
                if app.save.morning { Picker("A partir de las", selection: $app.save.morningHour) { ForEach(5..<12, id: \.self) { Text("\($0):00").tag($0) } } }
            } header: { Text("Tu día") } footer: { Text("La primera vez que uses el Mac cada mañana. Se prepara en el Mac, sin enviar nada.") } }
            if hit("portapapeles copiar copiado copias historial pegar capturas pantalla") { Section {
                Toggle("Guardar lo último que copias", isOn: Binding(get: { app.save.clips }, set: { app.save.clips = $0; if !$0 { Clips.shared.clear() } }))
            } header: { Text("Portapapeles") } footer: { Text("Lo verás en Archivos → Copiado. Se guardan los últimos 30 solo en la memoria: no se escriben en disco, no se envían a ningún modelo y se olvidan al cerrar Nox. Lo que copian los gestores de contraseñas no se guarda.") } }
            if hit("conexiones correo mail github pull requests") { Section {
                Toggle("Correo de la app Mail", isOn: $app.save.mail)
                Toggle("Pull requests de GitHub", isOn: $app.save.github)
            } header: { Text("Conexiones") } footer: { Text("Un correo solo se envía a Claude cuando pulsas Resumir o Responder. Nox nunca envía correos por ti.") } }
            if hit("telegram avisos bot token notificaciones móvil movil") { Section {
                if tg.hasToken {
                    Toggle("Avisarme por Telegram", isOn: $app.save.telegram).disabled(app.save.telegramChat == 0)
                    LabeledContent(L(app.save.telegramChat == 0 ? "Falta saber a qué chat escribirte" : "Chat enlazado")) {
                        HStack { Button("Buscar mi chat") { tg.find() }.disabled(tg.busy); if app.save.telegramChat != 0 { Button("Probar") { tg.test() } }; Button("Borrar token") { tg.forget() } }
                    }
                } else {
                    HStack { SecureField("Token de tu bot", text: $tg.token); Button("Guardar") { tg.save() }.disabled(tg.token.isEmpty) }
                }
                if !tg.note.isEmpty { Text(L(tg.note)).foregroundStyle(.secondary) }
            } header: { Text("Telegram") } footer: { Text("Crea un bot hablando con @BotFather en Telegram, pega aquí su token y escríbele un mensaje. Te avisa cuando un agente termina, falla o te espera: solo el proyecto, el agente y qué pasa, nunca código ni lo que ha escrito. Los permisos se siguen aprobando en el Mac. El token se guarda en el Llavero.") } }
            if hit("versión version actualizar actualizaciones nueva instalar homebrew") { Section {
                Toggle("Avisarme de versiones nuevas", isOn: $app.save.updates)
                LabeledContent(L(up.note.isEmpty ? "Tienes la versión \(Updater.current)." : up.note)) {
                    if up.found != nil { Button(L(up.busy ? "Instalando…" : "Instalar")) { up.install() }.disabled(up.busy) }
                    Button("Buscar ahora") { Task { await up.check(manual: true) } }.disabled(up.busy)
                }
            } header: { Text("Versión") } footer: { Text("Pregunta a GitHub una vez al día si hay una versión nueva. No envía nada tuyo. Al instalarla, comprueba que está firmada como esta.") } }
            if !m.message.isEmpty { Text(L(m.message)) }
            if hit(Self.words[2]) { Button("Abrir la carpeta de datos") { NSWorkspace.shared.open(Store.home) } }
            if !m.query.isEmpty, !(Self.words + Self.sections).contains(where: { hit($0) }) { Text("No hay ningún ajuste con «\(m.query)».").foregroundStyle(.secondary) }
        }.formStyle(.grouped)
        }.frame(minWidth: 500, idealWidth: 500, maxWidth: 640, minHeight: 420, idealHeight: 680).background(Color(nsColor: .windowBackgroundColor))
    }
    /// Las palabras de cada apartado, para saber si una búsqueda se queda sin nada.
    static let sections = ["atajos teclado teclas abrir chat dictar dictado", "agentes claude code codex gemini cursor copilot antigravity hermes muse opencode amp hooks conectar sesiones permisos avisos", "chat modelo clave api openai gemini deepseek ollama lm studio claude responde local", "música musica reproductor suena spotify canción", "voz dictado dictar idioma traducir prompt pulir palabras frases transcribir", "oye nox escuchar micrófono voz alta hablar voces contestar", "tu día dia resumen mañana hora agenda", "conexiones correo mail github pull requests", "telegram avisos bot token notificaciones móvil movil", "versión version actualizar actualizaciones nueva instalar homebrew"]
}

@MainActor
enum SettingsWindow {
    private static var window: NSWindow?
    static var visible: Bool { window?.isVisible ?? false }
    static var loaded: Bool { window != nil }
    private static let watcher = Watcher()
    private final class Watcher: NSObject, NSWindowDelegate {
        // Al cerrar se suelta la ventana entera: escondida seguiría redibujándose con cada cambio y acumulando memoria.
        func windowWillClose(_ n: Notification) { DispatchQueue.main.async { SettingsWindow.drop(); SettingsWindow.dock() } }
    }
    /// Nox vive en el notch. En el Dock está mientras tengas abiertos los ajustes, o siempre si lo eliges.
    static func dock() {
        guard ProcessInfo.processInfo.environment["NOX_HOME"] == nil else { return }
        let want: NSApplication.ActivationPolicy = NoxApp.shared.save.dock || visible ? .regular : .accessory
        if NSApp.activationPolicy() != want { NSApp.setActivationPolicy(want) }
    }
    static func hide() { window?.close() }
    static func drop() { guard let w = window, !w.isVisible else { return }; w.delegate = nil; w.contentView = nil; window = nil }
    static func show() {
        if window == nil {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 500, height: 680), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = L("Ajustes de Nox"); w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: SettingsView()); w.center()
            w.delegate = watcher; w.setFrameAutosaveName("ajustes")
            window = w
        }
        SettingsModel.shared.hooked = HookInstaller.connected; SettingsModel.shared.replies = HookInstaller.replies; Permits.shared.refresh()
        NoxApp.shared.close(); window?.makeKeyAndOrderFront(nil); dock(); NSApp.activate()
    }
}
