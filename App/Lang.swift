// El idioma de la interfaz. Los textos del código están en español; la versión en inglés va en en.lproj/Localizable.strings.
// Lo que SwiftUI recibe como texto fijo lo traduce él solo con esa tabla; lo que se monta en marcha pasa por L().
import Foundation

/// Una tabla de traducción: textos fijos y textos con huecos («%@: terminado»).
struct Book {
    let table: [String: String]
    private let patterns: [(re: NSRegularExpression, head: String, tail: String, to: String)]

    init(_ table: [String: String]) {
        self.table = table
        var found: [(Int, NSRegularExpression, String, String, String)] = []
        for (key, to) in table where key.contains("%@") && !key.contains("%lld") {
            let parts = key.components(separatedBy: "%@").map { $0.replacingOccurrences(of: "%%", with: "%") }
            let fixed = parts.reduce(0) { $0 + $1.trimmingCharacters(in: .whitespaces).count }
            // Con muy poco texto fijo se confundiría con cualquier cosa.
            guard fixed >= 3, let re = try? NSRegularExpression(pattern: "^" + parts.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "(.*?)") + "$", options: [.dotMatchesLineSeparators]) else { continue }
            found.append((fixed, re, parts.first ?? "", parts.last ?? "", to))
        }
        patterns = found.sorted { $0.0 > $1.0 }.map { ($0.1, $0.2, $0.3, $0.4) }
    }

    /// Rellena un texto con huecos: en orden, o por número si el otro idioma los cambia de sitio («%2$@ de %1$@»).
    static func fill(_ format: String, _ values: [String]) -> String {
        var out = "", next = 0, i = format.startIndex
        while i < format.endIndex {
            guard format[i] == "%" else { out.append(format[i]); i = format.index(after: i); continue }
            let rest = format[format.index(after: i)...]
            if rest.hasPrefix("%") { out += "%"; i = format.index(i, offsetBy: 2) }
            else if rest.hasPrefix("@") { out += next < values.count ? values[next] : ""; next += 1; i = format.index(i, offsetBy: 2) }
            else if let d = rest.first, let n = d.wholeNumberValue, rest.dropFirst().hasPrefix("$@") { out += (1...values.count).contains(n) ? values[n - 1] : ""; i = format.index(i, offsetBy: 4) }
            else { out += "%"; i = format.index(after: i) }
        }
        return out
    }

    func say(_ s: String, long: Bool = false, depth: Int = 0) -> String? {
        if let t = table[s] { return t }
        guard long || s.count <= 400 else { return nil }
        let ns = s as NSString
        for p in patterns where s.hasPrefix(p.head) && s.hasSuffix(p.tail) {
            guard let m = p.re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { continue }
            // Lo que va en un hueco puede ser a su vez un texto fijo («Marcar como leído»).
            return Self.fill(p.to, (1..<m.numberOfRanges).map { ns.substring(with: m.range(at: $0)) }.map { v in table[v] ?? (depth < 2 ? say(v, long: long, depth: depth + 1) : nil) ?? v })
        }
        return nil
    }
}

enum Lang {
    /// El idioma en que ha quedado la interfaz: el que elijas en Ajustes o, si no, el de tu Mac.
    static let code = Bundle.main.preferredLocalizations.first ?? "es"
    /// Para fechas y nombres de idiomas.
    static let locale = Locale(identifier: code == "en" ? "en" : "es")
    static func pick(_ es: String, _ en: String) -> String { code == "en" ? en : es }
    static let book: Book? = {
        guard code == "en", let u = Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"),
              let d = NSDictionary(contentsOf: u) as? [String: String] else { return nil }
        return Book(d)
    }()
    private static let lock = NSLock()
    private nonisolated(unsafe) static var cache: [String: String] = [:]

    static func say(_ s: String, long: Bool = false) -> String {
        guard let book, !s.isEmpty else { return s }
        if let t = book.table[s] { return t }
        lock.lock(); let seen = cache[s]; lock.unlock()
        if let seen { return seen }
        let out = book.say(s, long: long) ?? s
        lock.lock(); if cache.count > 4000 { cache.removeAll() }; cache[s] = out; lock.unlock()
        return out
    }
    /// Lo que has elegido en Ajustes: «» es «el de tu Mac».
    static var chosen: String {
        get { (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String])?.first.map { String($0.prefix(2)) } ?? "" }
        set {
            guard ProcessInfo.processInfo.environment["NOX_HOME"] == nil else { return }
            if newValue.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") } else { UserDefaults.standard.set([newValue], forKey: "AppleLanguages") }
        }
    }
}

/// Un texto de la interfaz, en el idioma que toque.
func L(_ s: String) -> String { Lang.say(s) }
/// Lo mismo para textos largos, como las instrucciones que se dan al modelo.
func LP(_ s: String) -> String { Lang.say(s, long: true) }
