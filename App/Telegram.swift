// Avisos en tu Telegram cuando un agente termina o te espera. Solo avisa: no se aprueba nada desde Telegram.
// Usa la API oficial de bots, con un bot que creas tú; el aviso lleva el proyecto, el agente y qué pasa, nunca código.
import Foundation
import SwiftUI

@MainActor
final class Telegram: ObservableObject {
    static let shared = Telegram()
    static let account = "telegram-bot-token"
    @Published var token = ""           // lo que estás escribiendo; al guardar va al Llavero
    @Published var hasToken = Keychain.has(Telegram.account) || (Updater.testing && ProcessInfo.processInfo.environment["NOX_TELEGRAM_TOKEN"] != nil)
    @Published var note = ""
    @Published var busy = false

    nonisolated static func valid(_ t: String) -> Bool { t.range(of: #"^\d{5,15}:[A-Za-z0-9_-]{30,60}$"#, options: .regularExpression) != nil }
    private nonisolated static var base: String {
        if Updater.testing, let u = ProcessInfo.processInfo.environment["NOX_TELEGRAM_URL"] { return u }
        return "https://api.telegram.org"
    }
    private nonisolated static var secret: String? {
        if Updater.testing { return ProcessInfo.processInfo.environment["NOX_TELEGRAM_TOKEN"] }
        return Keychain.read(account)
    }
    /// Una llamada a la API de bots. El token solo viaja a Telegram.
    nonisolated static func call(_ method: String, _ body: [String: Any] = [:]) async throws -> Any {
        guard let t = secret, valid(t), let url = URL(string: "\(base)/bot\(t)/\(method)") else { throw ChatError("Falta el token del bot, o no tiene la forma de un token de Telegram.") }
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: r)
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard o?["ok"] as? Bool == true, let result = o?["result"] else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401 || code == 404 { throw ChatError("Telegram no reconoce ese token. Cópialo otra vez desde BotFather.") }
            throw ChatError("Telegram respondió con un error: \(String((o?["description"] as? String ?? "\(code)").prefix(140)))")
        }
        return result
    }
    /// Quién te ha escrito al bot por privado: el último chat que encuentra.
    nonisolated static func lastChat(_ updates: Any) -> (id: Int64, name: String)? {
        for u in (updates as? [[String: Any]] ?? []).reversed() {
            guard let chat = (u["message"] as? [String: Any])?["chat"] as? [String: Any], chat["type"] as? String == "private", let id = (chat["id"] as? NSNumber)?.int64Value else { continue }
            return (id, chat["first_name"] as? String ?? chat["username"] as? String ?? "tu chat")
        }
        return nil
    }
    /// El texto de un aviso: corto y sin nada de lo que el agente ha escrito.
    nonisolated static func text(project: String, agent: String, what: String) -> String { "\(project.isEmpty ? "Sesión" : String(project.prefix(60))) · \(agent)\n\(what)" }

    func save() {
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.valid(t) else { note = "Eso no parece un token de bot. Tiene números, dos puntos y una clave larga."; return }
        guard Keychain.write(t, Self.account) else { note = "No pude guardar el token en el Llavero."; return }
        token = ""; hasToken = true; busy = true; note = "Comprobando…"
        Task {
            do {
                let me = try await Self.call("getMe") as? [String: Any]
                note = "Bot @\(me?["username"] as? String ?? "?") conectado. Ábrelo en Telegram, escríbele «hola» y pulsa Buscar mi chat."
            } catch { note = error.localizedDescription }
            busy = false
        }
    }
    func forget() { Keychain.write("", Self.account); hasToken = false; NoxApp.shared.save.telegramChat = 0; NoxApp.shared.save.telegram = false; note = "Token borrado." }
    func find() {
        busy = true; note = "Buscando tu mensaje…"
        Task {
            do {
                if let c = Self.lastChat(try await Self.call("getUpdates", ["timeout": 0, "allowed_updates": ["message"]])) {
                    NoxApp.shared.save.telegramChat = c.id; NoxApp.shared.save.telegram = true
                    note = "Listo: te aviso en el chat de \(c.name)."
                    _ = try? await Self.call("sendMessage", ["chat_id": c.id, "text": "\(NoxApp.shared.save.name) te avisará aquí cuando un agente termine o te espere."])
                } else { note = "No veo ningún mensaje. Escribe algo a tu bot desde Telegram y pulsa otra vez." }
            } catch { note = error.localizedDescription }
            busy = false
        }
    }
    func test() { Task { note = await Self.send("Prueba de \(NoxApp.shared.save.name): así te llegan los avisos.", force: true) ? "Enviado. Mira tu Telegram." : "No pude enviarlo. Revisa el token y el chat." } }

    /// Manda un aviso si lo tienes activado. No bloquea ni molesta si falla.
    @discardableResult nonisolated static func send(_ text: String, force: Bool = false) async -> Bool {
        let (on, chat) = await MainActor.run { (NoxApp.shared.save.telegram, NoxApp.shared.save.telegramChat) }
        guard on || force, chat != 0 else { return false }
        return (try? await call("sendMessage", ["chat_id": chat, "text": String(text.prefix(600)), "disable_web_page_preview": true])) != nil
    }
    func tell(_ s: AgentSession, _ what: String) {
        guard NoxApp.shared.save.telegram, NoxApp.shared.save.telegramChat != 0, hasToken else { return }
        let text = Self.text(project: s.project, agent: s.agent, what: L(what))
        Task { await Self.send(text) }
    }
}
