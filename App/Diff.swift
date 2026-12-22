// Los cambios de código de cada agente: qué líneas quita y añade, y cómo se enseñan en directo.
import SwiftUI

struct DiffLine: Identifiable {
    enum Kind { case same, add, del, gap }
    let id: Int
    var kind: Kind, text: String, number: Int? = nil
}

struct Change: Identifiable {
    enum State { case running, done, failed }
    let id = UUID()
    let call: String, path: String
    var lines: [DiffLine], plus: Int, minus: Int
    var state = State.running, date = Date()
    var name: String { (path as NSString).lastPathComponent }
    init(call: String, path: String, raw: [Diff.Raw]) {
        self.call = call; self.path = path
        plus = raw.filter { $0.kind == .add }.count; minus = raw.filter { $0.kind == .del }.count
        lines = Diff.tidy(raw)
    }
}

enum Diff {
    typealias Raw = (kind: DiffLine.Kind, text: String, number: Int?)
    static let limit = 500

    static func split(_ t: String) -> [String] {
        guard !t.isEmpty else { return [] }
        var l = t.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if l.count > 1, l.last == "" { l.removeLast() }
        return l
    }
    /// Compara línea a línea: lo que no cambia no se cuenta ni como quitado ni como añadido.
    static func compare(_ old: String, _ new: String) -> [Raw] {
        let a = split(old), b = split(new)
        var head = 0, tail = 0
        while head < min(a.count, b.count), a[head] == b[head] { head += 1 }
        while tail < min(a.count, b.count) - head, a[a.count - 1 - tail] == b[b.count - 1 - tail] { tail += 1 }
        let x = Array(a[head..<(a.count - tail)]), y = Array(b[head..<(b.count - tail)])
        var out: [Raw] = a[..<head].map { (.same, $0, nil) }
        if x.count + y.count > 3000 {
            out += x.map { (.del, $0, nil) }; out += y.map { (.add, $0, nil) }
        } else {
            var gone = Set<Int>(), born = Set<Int>()
            for c in y.difference(from: x) { switch c { case .remove(let o, _, _): gone.insert(o); case .insert(let o, _, _): born.insert(o) } }
            var i = 0, j = 0
            while i < x.count || j < y.count {
                if i < x.count, gone.contains(i) { out.append((.del, x[i], nil)); i += 1 }
                else if j < y.count, born.contains(j) { out.append((.add, y[j], nil)); j += 1 }
                else { out.append((.same, y[j], nil)); i += 1; j += 1 }
            }
        }
        return out + a[(a.count - tail)...].map { (.same, $0, nil) }
    }
    /// El parche que devuelve Claude Code al guardar: trae los números de línea de verdad.
    static func patch(_ hunks: [[String: Any]]) -> [Raw] {
        var out: [Raw] = []
        for h in hunks {
            var o = h["oldStart"] as? Int ?? 1, n = h["newStart"] as? Int ?? 1
            if !out.isEmpty { out.append((.gap, "", nil)) }
            for l in h["lines"] as? [String] ?? [] {
                let t = String(l.dropFirst())
                switch l.first {
                case "+": out.append((.add, t, n)); n += 1
                case "-": out.append((.del, t, o)); o += 1
                case "\\": continue
                default: out.append((.same, t, n)); o += 1; n += 1
                }
            }
        }
        return out
    }
    /// El formato de Codex: un texto con varios archivos dentro.
    static func codex(_ text: String) -> [(path: String, raw: [Raw])] {
        var out: [(path: String, raw: [Raw])] = []
        for l in text.components(separatedBy: "\n") {
            if let p = ["*** Update File: ", "*** Add File: ", "*** Delete File: "].first(where: l.hasPrefix) { out.append((String(l.dropFirst(p.count)), [])); continue }
            guard !out.isEmpty, !l.hasPrefix("***") else { continue }
            let i = out.count - 1, t = String(l.dropFirst())
            if l.hasPrefix("@@") { if !out[i].raw.isEmpty { out[i].raw.append((.gap, "", nil)) } }
            else if l.hasPrefix("+") { out[i].raw.append((.add, t, nil)) }
            else if l.hasPrefix("-") { out[i].raw.append((.del, t, nil)) }
            else if l.hasPrefix(" ") { out[i].raw.append((.same, t, nil)) }
        }
        return out
    }
    /// Lo que una herramienta va a cambiar, antes de que lo haga.
    static func changes(_ tool: String, _ i: [String: Any], call: String) -> [Change] {
        func s(_ k: String) -> String { i[k] as? String ?? "" }
        let path = (i["file_path"] ?? i["notebook_path"] ?? i["path"]) as? String ?? ""
        switch tool {
        case "Edit": return [Change(call: call, path: path, raw: compare(s("old_string"), s("new_string")))]
        case "Write": return [Change(call: call, path: path, raw: compare("", s("content")))]
        case "NotebookEdit": return [Change(call: call, path: path, raw: compare("", s("new_source")))]
        case "MultiEdit":
            let parts = (i["edits"] as? [[String: Any]] ?? []).map { compare($0["old_string"] as? String ?? "", $0["new_string"] as? String ?? "") }
            return [Change(call: call, path: path, raw: Array(parts.joined(separator: [(.gap, "", nil)])))]
        case "apply_patch": return codex(s("command").isEmpty ? s("input") : s("command")).map { Change(call: call, path: $0.path, raw: $0.raw) }
        default: return []
        }
    }
    /// Deja tres líneas alrededor de cada cambio, quita el sangrado común y pone un tope.
    static func tidy(_ raw: [Raw]) -> [DiffLine] {
        var keep = [Bool](repeating: false, count: raw.count)
        for (i, r) in raw.enumerated() where r.kind != .same { for k in max(0, i - 3)...min(raw.count - 1, i + 3) { keep[k] = true } }
        var out: [Raw] = []
        for (i, r) in raw.enumerated() {
            if keep[i] { if r.kind != .gap || (!out.isEmpty && out.last?.kind != .gap) { out.append(r) } }
            else if !out.isEmpty, out.last?.kind != .gap { out.append((.gap, "", nil)) }
        }
        if out.last?.kind == .gap { out.removeLast() }
        let extra = out.count - limit
        if extra > 0 { out = Array(out.prefix(limit)); out.append((.gap, "y \(extra) líneas más", nil)) }
        let text = out.map { $0.kind == .gap ? $0.text : String($0.text.replacingOccurrences(of: "\t", with: "    ").prefix(400)) }
        let indent = zip(out, text).filter { $0.0.kind != .gap && !$0.1.allSatisfy(\.isWhitespace) }.map { $0.1.prefix { $0 == " " }.count }.min() ?? 0
        return zip(out, text).enumerated().map { i, l in DiffLine(id: i, kind: l.0.kind, text: l.0.kind == .gap ? l.1 : String(l.1.dropFirst(indent)), number: l.0.number) }
    }

    // MARK: Color

    private static let rules: [(NSRegularExpression, Color)] = [
        (#"\b\d[\d_.]*\b"#, hex(0xF5C27A)),
        (#"\b(let|var|const|func|function|def|class|struct|enum|import|from|export|default|return|if|else|elif|for|while|in|of|switch|case|break|continue|guard|try|catch|except|throw|throws|async|await|new|public|private|static|final|self|this|nil|null|None|true|false|True|False|type|interface|extends|fn|pub|use|impl|match)\b"#, hex(0xC6A4FF)),
        (#""(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|`(?:[^`\\]|\\.)*`"#, hex(0x9CD8FF)),
        (#"(?:^|\s)(?://|#(?=\s)|--\s).*$|/\*.*?(?:\*/|$)|<!--.*?(?:-->|$)"#, hex(0x8B8C94)),
    ].compactMap { p, c in (try? NSRegularExpression(pattern: p)).map { ($0, c) } }
    static func paint(_ t: String) -> AttributedString {
        var a = AttributedString(t)
        for (r, c) in rules { for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
            if let s = Range(m.range, in: t), let q = Range(s, in: a) { a[q].foregroundColor = c }
        } }
        return a
    }
}

/// Las líneas van entrando de arriba abajo cuando el cambio acaba de llegar.
@MainActor
final class Reveal: ObservableObject {
    @Published var shown = 0
    private var task: Task<Void, Never>?
    func play(_ total: Int, fresh: Bool) {
        task?.cancel()
        guard fresh, !Ease.calm, total > 1 else { shown = total; return }
        // Como mucho segundo y medio, sea cual sea el tamaño.
        let ticks = min(total, 45), step = Double(total) / Double(ticks)
        shown = 0
        task = Task { for i in 1...ticks { try? await Task.sleep(for: .milliseconds(33)); if Task.isCancelled { return }; shown = Int((Double(i) * step).rounded(.up)) }; shown = total }
    }
    func finish(_ total: Int) { if task == nil || shown >= total { shown = total } }
}

struct CodeLines: View {
    let change: Change
    let live: Bool
    @StateObject private var reveal = Reveal()
    private var gutter: CGFloat { change.lines.contains { $0.number != nil } ? CGFloat(max(2, String(change.lines.compactMap(\.number).max() ?? 0).count)) * 6.4 + 4 : 0 }
    var body: some View {
        let g = gutter
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(change.lines.prefix(max(reveal.shown, 0))) { l in row(l, g).id(l.id).transition(.opacity) }
                }.padding(.vertical, 6)
            }
            .onChange(of: reveal.shown) { _, n in if live, n > 0, n < change.lines.count { scroll.scrollTo(n - 1, anchor: .bottom) } }
        }
        .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
        .background(RoundedRectangle(cornerRadius: 11).fill(hex(0x121317))).clipShape(RoundedRectangle(cornerRadius: 11))
        .onAppear { reveal.play(change.lines.count, fresh: live && Date().timeIntervalSince(change.date) < 2) }
        // Al guardarse llega el parche definitivo, que puede traer más líneas.
        .onChange(of: change.lines.count) { _, n in reveal.play(n, fresh: false) }
    }
    @ViewBuilder private func row(_ l: DiffLine, _ g: CGFloat) -> some View {
        if l.kind == .gap {
            Text(l.text.isEmpty ? "···" : "··· \(l.text)").foregroundStyle(faint).padding(.leading, g + 10).padding(.vertical, 2)
        } else {
            HStack(alignment: .top, spacing: 5) {
                if g > 0 { Text(l.number.map(String.init) ?? "").foregroundStyle(faint).frame(width: g, alignment: .trailing) }
                Text(l.kind == .add ? "+" : l.kind == .del ? "−" : " ").foregroundStyle(l.kind == .add ? hex(0x6FD6A0) : hex(0xFF9C94))
                Text(Diff.paint(l.text)).foregroundStyle(.white.opacity(l.kind == .same ? 0.6 : 0.95)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(l.kind == .add ? hex(0x12382A) : l.kind == .del ? hex(0x4A1A1C) : .clear)
            .accessibilityElement(children: .combine).accessibilityLabel(L((l.kind == .add ? "Añade: " : l.kind == .del ? "Quita: " : "") + l.text))
        }
    }
}

/// Panel de la derecha en Agentes: el archivo que se está tocando.
struct CodePanel: View {
    let session: AgentSession, change: Change
    @ObservedObject var agents = Agents.shared
    private var status: (String, Color) {
        switch change.state {
        case .running: return session.state == .waiting ? ("Espera tu permiso", hex(0xFFB02E)) : ("Editando", hex(0x5B95FF))
        case .done: return ("Guardado", hex(0x4CC38A))
        case .failed: return ("No se aplicó", hex(0xFF6B6B))
        }
    }
    var body: some View {
        let i = session.changes.firstIndex { $0.id == change.id } ?? 0, live = agents.picked == nil
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L(change.name.isEmpty ? "Archivo" : change.name)).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle).help(L(change.path))
                    HStack(spacing: 5) {
                        Text(L(status.0)).foregroundStyle(status.1)
                        Text("+\(change.plus)").foregroundStyle(hex(0x6FD6A0)); Text("−\(change.minus)").foregroundStyle(hex(0xFF9C94))
                    }.font(.system(size: 11)).monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 0)
                if session.changes.count > 1 {
                    IconButton(icon: "chevron.left", label: "Cambio anterior", size: 11) { agents.picked = session.changes[max(0, i - 1)].id }.disabled(i == 0).opacity(i == 0 ? 0.35 : 1)
                    Text("\(i + 1)/\(session.changes.count)").font(.system(size: 11)).monospacedDigit().foregroundStyle(soft).fixedSize()
                    IconButton(icon: "chevron.right", label: "Cambio siguiente", size: 11) { agents.picked = session.changes[min(session.changes.count - 1, i + 1)].id }.disabled(i == session.changes.count - 1).opacity(i == session.changes.count - 1 ? 0.35 : 1)
                }
                IconButton(icon: "dot.radiowaves.left.and.right", label: live ? "Siguiendo el último cambio" : "Volver a seguir en directo", on: live, size: 11) { agents.picked = nil }
                IconButton(icon: agents.pinned ? "pin.fill" : "pin", label: agents.pinned ? "Soltar: se cerrará al apartar el cursor" : "Dejar abierto mientras trabajas", on: agents.pinned, size: 11) { agents.pinned.toggle() }
            }
            if change.lines.isEmpty {
                Text("Este cambio no toca ninguna línea.").font(.system(size: 12)).foregroundStyle(soft).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else { CodeLines(change: change, live: live).id(change.id).transition(.opacity) }
        }.animation(Ease.smooth, value: change.id)
    }
}
