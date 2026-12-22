// Palabras y frases del dictado: lo que oigo mal o lo que quieres abreviar, y lo que tengo que escribir.
import SwiftUI

struct Swap: Codable, Identifiable, Equatable { var id = UUID(); var say: String; var write: String }

enum Words {
    struct Token { let key: String; let range: Range<String.Index> }
    /// Minúsculas y sin tildes. La ñ se conserva: «año» y «ano» no son lo mismo.
    static func key(_ s: String) -> String {
        s.lowercased().precomposedStringWithCanonicalMapping.split(separator: "ñ", omittingEmptySubsequences: false)
            .map { $0.folding(options: .diacriticInsensitive, locale: nil) }.joined(separator: "ñ")
    }
    static func tokens(_ s: String) -> [Token] {
        var out: [Token] = [], from: String.Index?
        var i = s.startIndex
        while i < s.endIndex {
            if s[i].isLetter || s[i].isNumber { if from == nil { from = i } }
            else if let f = from { out.append(Token(key: key(String(s[f..<i])), range: f..<i)); from = nil }
            i = s.index(after: i)
        }
        if let f = from { out.append(Token(key: key(String(s[f...])), range: f..<s.endIndex)) }
        return out
    }
    /// Cambia lo que se oye por lo que se escribe. Mandan las frases más largas, y lo ya escrito no se vuelve a tocar.
    static func apply(_ text: String, _ swaps: [Swap], as mark: ((String) -> String)? = nil) -> String {
        let table = swaps.flatMap { s in s.say.split(separator: ",").map { (tokens(String($0)).map(\.key), s.write) } }.filter { !$0.0.isEmpty && !$0.1.isEmpty }.sorted { $0.0.count > $1.0.count }
        guard !table.isEmpty else { return text }
        let all = tokens(text)
        var out = "", at = text.startIndex, i = 0
        while i < all.count {
            if let (say, write) = table.first(where: { t in i + t.0.count <= all.count && zip(t.0, all[i...]).allSatisfy { $0 == $1.key } }) {
                // Si solo has dicho la frase, sobra el punto que pone el dictado.
                if say.count == all.count { return mark?(write) ?? write }
                out += text[at..<all[i].range.lowerBound] + (mark?(write) ?? write)
                i += say.count; at = all[i - 1].range.upperBound
            } else { i += 1 }
        }
        return out + text[at...]
    }
    /// Para pulir con Claude: tus palabras y frases van tapadas con una marca, así ni las cambia ni salen de tu Mac.
    static func hide(_ text: String, _ swaps: [Swap]) -> (text: String, kept: [String]) {
        var kept: [String] = []
        let t = apply(text, swaps) { w in kept.append(w); return "⟦\(kept.count)⟧" }
        return (t, kept)
    }
    /// Destapa las marcas. Si falta o se repite alguna, nada: mejor el texto sin pulir que perder un trozo.
    static func show(_ text: String, _ kept: [String]) -> String? {
        var t = text
        for (i, w) in kept.enumerated() {
            let parts = t.components(separatedBy: "⟦\(i + 1)⟧")
            guard parts.count == 2 else { return nil }
            t = parts.joined(separator: w)
        }
        return t
    }
}

@MainActor
final class WordBook: ObservableObject {
    static let shared = WordBook()
    @Published var open = false
    @Published var say = ""
    @Published var write = ""
    @Published private(set) var editing: UUID?
    private var app: NoxApp { .shared }
    var ready: Bool { !Words.tokens(say).isEmpty && !write.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func add() {
        guard ready else { return }
        if Dictation.shared.phase != .off, Dictation.shared.target == .heard { Dictation.shared.cancel() }
        let s = say.trimmingCharacters(in: .whitespacesAndNewlines), w = write.trimmingCharacters(in: .whitespacesAndNewlines)
        if let e = editing, let i = app.save.words.firstIndex(where: { $0.id == e }) { app.save.words[i].say = s; app.save.words[i].write = w }
        else if let i = app.save.words.firstIndex(where: { $0.write == w }) { app.save.words[i].say += ", " + s }   // otra forma de oír lo mismo
        else { app.save.words.insert(Swap(say: s, write: w), at: 0) }
        clear(); Sound.play(.pop)
    }
    func edit(_ s: Swap) { editing = s.id; say = s.say; write = s.write }
    func remove(_ s: Swap) { app.save.words.removeAll { $0.id == s.id }; if editing == s.id { clear() } }
    func clear() { say = ""; write = ""; editing = nil }
}

struct WordsView: View {
    @ObservedObject var book = WordBook.shared
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var voice = Dictation.shared
    var body: some View {
        let on = voice.phase != .off && voice.target == .heard
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Palabras y frases").font(.system(size: 13, weight: .semibold)); Spacer()
                IconButton(icon: "xmark", label: "Volver a tus notas", size: 11) { book.open = false; book.clear() }
            }
            HStack(spacing: 4) {
                TextField("Cuando digo…", text: $book.say).textFieldStyle(.plain).font(.system(size: 12.5))
                IconButton(icon: on ? "waveform" : "mic.fill", label: on ? "Dejar de escuchar" : "Decirlo, para que apunte cómo lo oigo", on: on, size: 12) { voice.toggle(.heard) }
            }.padding(.leading, 12).padding(.trailing, 4).frame(height: 30).background(Capsule().fill(hex(0x212228)))
            HStack(spacing: 4) {
                TextField("Escribe…", text: $book.write, axis: .vertical).lineLimit(1...3).textFieldStyle(.plain).font(.system(size: 12.5)).padding(.vertical, 6).onSubmit { book.add() }
                Button { book.add() } label: {
                    Image(systemName: book.editing == nil ? "plus" : "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.black).frame(width: 22, height: 22).background(Circle().fill(.white.opacity(book.ready ? 1 : 0.35)))
                }.buttonStyle(Press()).disabled(!book.ready).accessibilityLabel(L(book.editing == nil ? "Añadir" : "Guardar el cambio")).help(L(book.editing == nil ? "Añadir" : "Guardar el cambio"))
            }.padding(.leading, 12).padding(.trailing, 4).background(RoundedRectangle(cornerRadius: 15).fill(hex(0x212228)))
            if app.save.words.isEmpty {
                Text("Para nombres que oigo mal («cálix» → Kayx) y para abreviar («mi dirección» → la dirección entera). Separa con comas si lo oigo de varias formas.").font(.system(size: 12)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else {
                ScrollView { VStack(spacing: 2) { ForEach(app.save.words) { w in
                    HStack(spacing: 6) {
                        Button { book.edit(w) } label: {
                            VStack(alignment: .leading, spacing: 1) { Text(w.write.replacingOccurrences(of: "\n", with: " ")).font(.system(size: 12.5, weight: .medium)).lineLimit(1); Text("«\(w.say)»").font(.system(size: 11)).foregroundStyle(soft).lineLimit(1) }
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(Press()).help("Cambiarla")
                        IconButton(icon: "trash", label: "Borrar", size: 11) { book.remove(w) }
                    }.padding(.horizontal, 6).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 9).fill(book.editing == w.id ? raised : .clear)).transition(.soft(x: 20, scale: 1))
                } }.animation(Ease.smooth, value: app.save.words) }
            }
        }
    }
}
