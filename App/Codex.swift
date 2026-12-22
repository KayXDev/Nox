// El uso del plan de Codex, tal como lo deja escrito el propio Codex en sus sesiones. No toca sus credenciales.
import Foundation

@MainActor
final class CodexPlan: ObservableObject {
    static let shared = CodexPlan()
    struct Window: Equatable {
        var used: Double, minutes: Int, resets: Date?
        /// «en 5 h», «semanal», «del mes»…
        var span: String {
            switch minutes {
            case 0: return ""
            case ..<1440: return "en \(max(1, Int((Double(minutes) / 60).rounded()))) h"
            case 10080: return "semanal"
            case 40320...44640: return "del mes"
            default: return "en \(Int((Double(minutes) / 1440).rounded())) días"
            }
        }
    }
    struct Usage: Equatable {
        var windows: [Window], plan: String
        var short: String { "Plan: " + windows.map { "\(Int($0.used.rounded())) % \($0.span)".trimmingCharacters(in: .whitespaces) }.joined(separator: " · ") }
    }
    @Published var usage: Usage?
    private var asked = Date.distantPast

    nonisolated static var sessions: URL {
        let env = ProcessInfo.processInfo.environment
        let home = env["NOX_CODEX_HOME"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        return home.appendingPathComponent("sessions")
    }
    /// Una línea del registro de una sesión de Codex que lleve los límites.
    nonisolated static func parse(_ line: Substring) -> Usage? {
        guard line.contains("\"rate_limits\""), let o = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any],
              let r = (o["payload"] as? [String: Any])?["rate_limits"] as? [String: Any] else { return nil }
        let w = ["primary", "secondary"].compactMap { k -> Window? in
            guard let x = r[k] as? [String: Any], let used = x["used_percent"] as? Double else { return nil }
            return Window(used: min(100, max(0, used)), minutes: x["window_minutes"] as? Int ?? 0, resets: (x["resets_at"] as? Double).map(Date.init(timeIntervalSince1970:)))
        }
        return w.isEmpty ? nil : Usage(windows: w, plan: String((r["plan_type"] as? String ?? "").prefix(20)))
    }
    /// El dato más reciente de las últimas sesiones. Solo lee el final de cada archivo.
    nonisolated static func read() -> Usage? {
        let fm = FileManager.default
        guard let all = fm.enumerator(at: sessions, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return nil }
        var files: [(URL, Date)] = []
        for case let u as URL in all where u.pathExtension == "jsonl" { files.append((u, (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)) }
        for (u, _) in files.sorted(by: { $0.1 > $1.1 }).prefix(4) {
            guard let h = try? FileHandle(forReadingFrom: u) else { continue }
            defer { try? h.close() }
            let size = (try? h.seekToEnd()) ?? 0, take: UInt64 = 400_000
            try? h.seek(toOffset: size > take ? size - take : 0)
            guard let text = (try? h.readToEnd()).flatMap({ String(decoding: $0, as: UTF8.self) }) else { continue }
            for line in text.split(separator: "\n").reversed() { if let u = parse(line) { return u } }
        }
        return nil
    }
    /// Como mucho cada medio minuto, y fuera del hilo principal.
    func refresh(force: Bool = false) {
        guard force || Date().timeIntervalSince(asked) > 30 else { return }
        asked = Date()
        Task { let u = await Task.detached(priority: .utility) { Self.read() }.value; if u != self.usage { self.usage = u } }
    }
}
