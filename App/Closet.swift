// El armario de Nox: colores y accesorios. Lleva uno en cada sitio, y todos los sitios a la vez.
import SwiftUI

enum Place: String, CaseIterable {
    case head = "Cabeza", eyes = "Ojos", neck = "Cuello", ears = "Orejas", face = "Cara", hand = "Mano", back = "Espalda"
}

struct Outfit: Identifiable {
    let id: String, name: String, level: Int, place: Place
    private init(_ id: String, _ name: String, _ level: Int, _ place: Place) { self.id = id; self.name = name; self.level = level; self.place = place }
    static let all = [
        Outfit("gorro", "Gorro", 1, .head), Outfit("fiesta", "Gorro de fiesta", 1, .head), Outfit("boina", "Boina", 2, .head), Outfit("chistera", "Chistera", 3, .head),
        Outfit("vaquero", "Sombrero vaquero", 4, .head), Outfit("mago", "Gorro de mago", 5, .head), Outfit("corona", "Corona", 6, .head), Outfit("aureola", "Aureola", 7, .head),
        Outfit("sol", "Gafas de sol", 1, .eyes), Outfit("parche", "Parche", 2, .eyes), Outfit("gafas", "Gafas", 3, .eyes), Outfit("corazones", "Gafas de corazón", 4, .eyes), Outfit("monoculo", "Monóculo", 5, .eyes),
        Outfit("pajarita", "Pajarita", 1, .neck), Outfit("bufanda", "Bufanda", 2, .neck), Outfit("cascabel", "Cascabel", 2, .neck), Outfit("corbata", "Corbata", 3, .neck), Outfit("medalla", "Medalla", 6, .neck),
        Outfit("lazo", "Lazo", 1, .ears), Outfit("flor", "Flor", 2, .ears), Outfit("pendiente", "Pendiente", 3, .ears), Outfit("cascos", "Cascos", 4, .ears),
        Outfit("coloretes", "Coloretes", 1, .face), Outfit("bigote", "Bigote", 3, .face),
        Outfit("piruleta", "Piruleta", 1, .hand), Outfit("globo", "Globo", 2, .hand), Outfit("varita", "Varita", 5, .hand),
        Outfit("capa", "Capa", 5, .back),
    ]
    static func find(_ id: String) -> Outfit? { all.first { $0.id == id } }
    /// Lo puesto se guarda en una sola línea, «gorro,gafas». Así vale también lo que ya llevaba de antes.
    static func worn(_ line: String) -> [String] { line.split(separator: ",").map(String.init).filter { find($0) != nil } }
    /// Pone o quita uno. Si ya había otro en ese sitio, lo cambia.
    static func toggle(_ id: String, in line: String) -> String {
        guard let o = find(id) else { return line }
        let now = worn(line)
        let rest = now.filter { find($0)?.place != o.place }
        let new = now.contains(id) ? rest : rest + [id]
        return new.isEmpty ? "none" : new.joined(separator: ",")
    }
}

@MainActor final class Closet: ObservableObject { static let shared = Closet(); @Published var open = false }

struct ClosetView: View {
    @ObservedObject var app = NoxApp.shared
    private let grid = Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)
    var body: some View {
        let worn = Outfit.worn(app.save.outfit)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Armario").font(.system(size: 15, weight: .semibold)); Spacer()
                if !worn.isEmpty { Button("Quitar todo") { app.save.outfit = "none" }.buttonStyle(Pill()).transition(.opacity) }
                IconButton(icon: "xmark", label: "Cerrar el armario", size: 11) { Closet.shared.open = false }
            }.frame(height: 24)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    title("Color")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 8), spacing: 5) {
                        ForEach(Skin.all) { s in tile(L(s.name), on: app.save.skin == s.id, skin: s, wears: "none", height: 28) { app.save.skin = s.id } }
                    }
                    ForEach(Place.allCases, id: \.self) { p in
                        title(p.rawValue).padding(.top, 4)
                        LazyVGrid(columns: grid, spacing: 5) {
                            ForEach(Outfit.all.filter { $0.place == p }) { o in
                                tile(L(o.name), on: worn.contains(o.id), skin: .find(app.save.skin), wears: o.id, level: o.level > app.save.level && !worn.contains(o.id) ? o.level : nil) { app.save.outfit = Outfit.toggle(o.id, in: app.save.outfit) }
                            }
                        }
                    }
                    title("Emblema").padding(.top, 4)
                    HStack(spacing: 5) {
                        ForEach(Save.marks, id: \.id) { m in
                            let on = app.save.mark == m.id
                            Button { app.save.mark = m.id } label: {
                                VStack(spacing: 3) {
                                    Image(systemName: m.icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? .white : soft).frame(height: 16)
                                    Text(L(m.name)).font(.system(size: 9.5, weight: .medium)).foregroundStyle(on ? .white : faint).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .padding(.vertical, 6).padding(.horizontal, 3).frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 11).fill(hex(0x212228)))
                                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(on ? .white : .clear, lineWidth: 1.5) }
                            }.buttonStyle(Press()).help(L(m.name)).accessibilityLabel(L(m.name)).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Text(L(app.save.stage == .adult ? "Lo que lleva en la frente. «El que me toque» sale de lo que más haces con él." : "Se ve en la frente cuando llega a adulto, en el nivel 6.")).font(.system(size: 10.5)).foregroundStyle(faint)
                }
            }
        }.animation(Ease.quick, value: app.save.outfit).animation(Ease.quick, value: app.save.skin).animation(Ease.quick, value: app.save.mark)
    }
    private func title(_ t: String) -> some View { Text(L(t)).font(.system(size: 11, weight: .semibold)).foregroundStyle(soft) }
    private func tile(_ name: String, on: Bool, skin: Skin, wears: String, level: Int? = nil, height: CGFloat = 44, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Canvas { g, s in NoxArt(t: 2.3, skin: skin, outfit: wears, pose: Pose()).draw(g, s) }.frame(height: height).opacity(level == nil ? 1 : 0.3)
                .padding(.vertical, 4).frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) { if let level { Text("Nivel \(level)").font(.system(size: 10, weight: .semibold)).padding(.horizontal, 5).padding(.vertical, 1).background(Capsule().fill(.black.opacity(0.7))).padding(.bottom, 3) } }
                .background(RoundedRectangle(cornerRadius: 11).fill(hex(0x212228)))
                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(on ? .white : .clear, lineWidth: 1.5) }
        }.buttonStyle(Press()).disabled(level != nil).help(L(level.map { "\(name): se desbloquea en el nivel \($0)" } ?? name)).accessibilityLabel(L(name + (level.map { ", nivel \($0)" } ?? ""))).accessibilityAddTraits(on ? .isSelected : [])
    }
}
