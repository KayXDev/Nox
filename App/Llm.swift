// Otros modelos para el chat. Todos hablan el mismo formato (el de la API de OpenAI): en la nube con tu clave, o en tu Mac.
import Foundation

struct Provider: Identifiable, Sendable {
    let id: String, name: String, base: String, local: Bool, hint: String
    /// Otra dirección para un programa local que no está en su puerto de siempre.
    var custom = ""
    static let others = [
        Provider(id: "openai", name: "OpenAI", base: "https://api.openai.com/v1", local: false, hint: "sk-…"),
        Provider(id: "gemini", name: "Gemini", base: "https://generativelanguage.googleapis.com/v1beta/openai", local: false, hint: "AIza…"),
        Provider(id: "deepseek", name: "DeepSeek", base: "https://api.deepseek.com", local: false, hint: "sk-…"),
        Provider(id: "ollama", name: "Ollama (en tu Mac)", base: "http://localhost:11434/v1", local: true, hint: ""),
        Provider(id: "lmstudio", name: "LM Studio (en tu Mac)", base: "http://localhost:1234/v1", local: true, hint: ""),
    ]
    static func find(_ id: String) -> Provider? { others.first { $0.id == id } }
    var short: String { name.replacingOccurrences(of: " (en tu Mac)", with: "") }
    var account: String { id + "-api-key" }
    /// En pruebas se puede apuntar a un servidor de mentira; fuera de ellas, siempre a la dirección de la lista.
    var url: URL {
        if Updater.testing, let u = ProcessInfo.processInfo.environment["NOX_LLM_URL"].flatMap(URL.init(string:)) { return u }
        if local, let u = URL(string: custom.trimmingCharacters(in: .whitespaces)), ["http", "https"].contains(u.scheme ?? ""), u.host != nil { return u }
        return URL(string: base)!
    }
    var key: String? {
        if Updater.testing { return ProcessInfo.processInfo.environment["NOX_LLM_KEY"] }
        return Keychain.read(account)
    }
}

enum OpenAILike {
    private static func request(_ p: Provider, _ path: String) throws -> URLRequest {
        var r = URLRequest(url: p.url.appendingPathComponent(path), timeoutInterval: 300)
        if !p.local {
            guard let k = p.key, !k.isEmpty else { throw ChatError("Falta la clave de \(p.short). Ponla en Ajustes, en el apartado Chat.") }
            r.setValue("Bearer " + k, forHTTPHeaderField: "Authorization")
        }
        return r
    }
    private static func explain(_ p: Provider, _ code: Int, _ raw: Data) -> ChatError {
        let o = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any]
        let detail = String(((o?["error"] as? [String: Any])?["message"] as? String ?? o?["error"] as? String ?? "").prefix(200))
        switch code {
        case 401, 403: return ChatError("La clave de \(p.short) no es válida. Revísala en Ajustes, en el apartado Chat.")
        case 404: return ChatError("\(p.short) no conoce ese modelo. Elige otro en Ajustes. \(detail)")
        case 429: return ChatError("Has llegado al límite de \(p.short). Espera un poco y prueba otra vez.")
        case 500...: return ChatError("\(p.short) está fallando ahora mismo. Prueba en un momento.")
        default: return ChatError("\(p.short) respondió con un error \(code). \(detail)")
        }
    }
    private static func reach<T>(_ p: Provider, _ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch let e as URLError where p.local && [.cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .timedOut].contains(e.code) {
            throw ChatError("No encuentro \(p.short) en tu Mac. Ábrelo y prueba otra vez.")
        }
    }
    /// Los modelos que ofrece tu cuenta o tu Mac, tal como los nombra el propio servicio.
    static func models(_ p: Provider) async throws -> [String] {
        var r = try request(p, "models"); r.timeoutInterval = 15
        let (data, response) = try await reach(p) { try await URLSession.shared.data(for: r) }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw explain(p, code, data) }
        let list = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["data"] as? [[String: Any]] ?? []
        return list.compactMap { $0["id"] as? String }.filter { !$0.isEmpty }.sorted()
    }
    static func ask(_ p: Provider, history: [Message], files: [Attachment], system: String, model: String, onText: @escaping @Sendable (String) -> Void) async throws {
        // Gemini lista sus modelos con «models/» delante, pero los pide sin él.
        var model = p.id == "gemini" && model.hasPrefix("models/") ? String(model.dropFirst(7)) : model
        if model.isEmpty {
            guard let first = try await models(p).first else { throw ChatError(p.local ? "\(p.short) no tiene ningún modelo descargado." : "\(p.short) no me dio ningún modelo. Elige uno en Ajustes.") }
            model = first
        }
        var turns: [[String: Any]] = [["role": "system", "content": system]]
        for m in history.dropLast() where !m.failed && !m.text.isEmpty { turns.append(["role": m.mine ? "user" : "assistant", "content": m.text]) }
        let text = try Chat.text(of: files) + (history.last?.text ?? "")
        var parts: [[String: Any]] = [["type": "text", "text": text]]
        for f in files {
            guard let mime = f.mime else { continue }
            let d = try Data(contentsOf: f.url)
            guard d.count < 5_000_000 else { throw ChatError("\(f.name) pesa demasiado. El máximo son 5 MB.") }
            // Ollama documenta la imagen como texto suelto; los demás, dentro de un objeto.
            let image = "data:\(mime);base64,\(d.base64EncodedString())"
            parts.append(["type": "image_url", "image_url": p.id == "ollama" ? image : ["url": image] as Any])
        }
        // Sin imágenes va como texto llano, que es lo que entienden todos los modelos.
        turns.append(["role": "user", "content": parts.count == 1 ? text : parts])

        var r = try request(p, "chat/completions")
        r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["model": model, "messages": turns, "stream": true])
        let (bytes, response) = try await reach(p) { try await URLSession.shared.bytes(for: r) }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            var raw = Data()
            for try await b in bytes { raw.append(b); if raw.count > 20000 { break } }
            throw explain(p, code, raw)
        }
        for try await line in bytes.lines where line.hasPrefix("data:") {
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" { break }
            guard let e = (try? JSONSerialization.jsonObject(with: Data(payload.utf8))) as? [String: Any] else { continue }
            if let err = e["error"] as? [String: Any] { throw ChatError((err["message"] as? String).map { String($0.prefix(200)) } ?? "Se cortó la respuesta.") }
            guard let c = (e["choices"] as? [[String: Any]])?.first else { continue }
            if let t = (c["delta"] as? [String: Any])?["content"] as? String, !t.isEmpty { onText(t) }
            if c["finish_reason"] as? String == "length" { onText("\n\n(Me quedé sin espacio para terminar la respuesta.)") }
        }
    }
}
