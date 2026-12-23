// Dibujo y animación de Nox. Todo se dibuja en un lienzo de 120 × 110, sin imágenes.
import SwiftUI

enum Mood: String, CaseIterable {
    case idle, happy, think, alert, sleep, love, dizzy, eat, hot, weak, dance, listen, sad
}

enum Stage: Int { case baby, young, adult }

struct Skin: Identifiable {
    let id: String, name: String
    let light: Color, mid: Color, dark: Color, ear: Color, inner: Color, wing: Color
    var ink = hex(0x1C1B26), glint = Color.white       // cara; en los oscuros, al revés

    static let all: [Skin] = [
        Skin(id: "coral", name: "Coral", light: hex(0xFFE3D3), mid: hex(0xFF9F7C), dark: hex(0xCF5648), ear: hex(0xF58A69), inner: hex(0xFFD0BD), wing: hex(0xB9463F)),
        Skin(id: "violeta", name: "Violeta", light: hex(0xF4EEFF), mid: hex(0xBBA6F5), dark: hex(0x7459CB), ear: hex(0xA48BEA), inner: hex(0xE9DFFF), wing: hex(0x5E45B0)),
        Skin(id: "menta", name: "Menta", light: hex(0xE2FBE9), mid: hex(0x8FDCAE), dark: hex(0x3F9D78), ear: hex(0x72CB98), inner: hex(0xD5F7E1), wing: hex(0x2F8364)),
        Skin(id: "cielo", name: "Cielo", light: hex(0xE3F2FF), mid: hex(0x8DC3F6), dark: hex(0x3F7CC4), ear: hex(0x70AEEB), inner: hex(0xD6EBFF), wing: hex(0x2F65A8)),
        Skin(id: "miel", name: "Miel", light: hex(0xFFF3D0), mid: hex(0xF3C364), dark: hex(0xB9791B), ear: hex(0xE3AC47), inner: hex(0xFFE9B5), wing: hex(0x97600F)),
        Skin(id: "rosa", name: "Rosa", light: hex(0xFFEAF3), mid: hex(0xFFA3C7), dark: hex(0xD4588E), ear: hex(0xF58DB6), inner: hex(0xFFD9E8), wing: hex(0xB9447A)),
        Skin(id: "cereza", name: "Cereza", light: hex(0xFFD9D9), mid: hex(0xF0626C), dark: hex(0xA3202F), ear: hex(0xDB4C58), inner: hex(0xFFC2C6), wing: hex(0x861A28)),
        Skin(id: "mandarina", name: "Mandarina", light: hex(0xFFEAD0), mid: hex(0xFFA24A), dark: hex(0xCC5F12), ear: hex(0xF38D33), inner: hex(0xFFD9AE), wing: hex(0xAA4B0A)),
        Skin(id: "limon", name: "Limón", light: hex(0xFFFDDC), mid: hex(0xFBE56B), dark: hex(0xC2A014), ear: hex(0xEDD24C), inner: hex(0xFFF6BE), wing: hex(0x9E8109)),
        Skin(id: "lima", name: "Lima", light: hex(0xF4FFD9), mid: hex(0xBFE05F), dark: hex(0x6F9620), ear: hex(0xA8CC48), inner: hex(0xE9FABF), wing: hex(0x587A15)),
        Skin(id: "turquesa", name: "Turquesa", light: hex(0xDDFBFA), mid: hex(0x6FD9D6), dark: hex(0x1F8F96), ear: hex(0x55C4C3), inner: hex(0xCBF5F3), wing: hex(0x187580)),
        Skin(id: "lavanda", name: "Lavanda", light: hex(0xFCF1FF), mid: hex(0xDDB3F0), dark: hex(0x9A62B8), ear: hex(0xCC9CE3), inner: hex(0xF5E2FC), wing: hex(0x7F4B9C)),
        Skin(id: "cacao", name: "Cacao", light: hex(0xF3DFCD), mid: hex(0xB98562), dark: hex(0x6E4229), ear: hex(0xA47150), inner: hex(0xE8CDB8), wing: hex(0x5A3420)),
        Skin(id: "nieve", name: "Nieve", light: hex(0xFFFFFF), mid: hex(0xE9EDF5), dark: hex(0x9CA7BD), ear: hex(0xD6DCE8), inner: hex(0xFFE3E6), wing: hex(0x8390A8)),
        Skin(id: "carbon", name: "Carbón", light: hex(0xA9ADBD), mid: hex(0x63677A), dark: hex(0x2F3240), ear: hex(0x555969), inner: hex(0x8C90A2), wing: hex(0x3D4150), ink: hex(0xF6F4FF), glint: hex(0x23263F)),
        Skin(id: "noche", name: "Noche", light: hex(0x9FA9F0), mid: hex(0x4B55A8), dark: hex(0x20265E), ear: hex(0x414A98), inner: hex(0x8089DC), wing: hex(0x343C80), ink: hex(0xF6F4FF), glint: hex(0x23263F)),
    ]
    static func find(_ id: String) -> Skin { all.first { $0.id == id } ?? all[0] }
}

func hex(_ v: UInt32) -> Color {
    Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
}

/// Letras y símbolos para los dibujos animados. Pintados como texto, cada tamaño nuevo deja una copia en la caché de letras de macOS,
/// y en una animación eso no para de crecer; así que las letras se convierten una vez en trazos, y los símbolos en una imagen.
enum Glyph {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var paths: [String: Path] = [:]
    private nonisolated(unsafe) static var symbols: [String: Image] = [:]
    /// El texto como trazo, centrado en el origen y con una altura de letra de 1: se coloca y se escala al dibujarlo.
    static func path(_ text: String, weight: NSFont.Weight = .bold, rounded: Bool = false) -> Path {
        let key = "\(text)|\(weight.rawValue)|\(rounded)"
        lock.lock(); defer { lock.unlock() }
        if let p = paths[key] { return p }
        let plain = NSFont.systemFont(ofSize: 100, weight: weight)
        let font = rounded ? plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? plain : plain
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let out = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            // Si la letra no está en la fuente del sistema («♪»), el tramo trae la que la sustituye.
            let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font as CTFont
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), at = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs); CTRunGetPositions(run, CFRange(location: 0, length: 0), &at)
            for i in 0..<n { if let g = CTFontCreatePathForGlyph(used, glyphs[i], nil) { out.addPath(g, transform: CGAffineTransform(translationX: at[i].x, y: at[i].y)) } }
        }
        let box = out.boundingBoxOfPath
        var turn = CGAffineTransform(scaleX: 0.01, y: -0.01).translatedBy(x: -box.midX, y: -box.midY)
        let p = Path(out.copy(using: &turn) ?? out)
        paths[key] = p
        return p
    }
    /// Dibuja ese trazo en un punto, con el tamaño de letra que toque en ese instante.
    static func draw(_ g: GraphicsContext, _ text: String, size: CGFloat, weight: NSFont.Weight = .bold, rounded: Bool = false, color: Color, at point: CGPoint) {
        var c = g
        c.translateBy(x: point.x, y: point.y); c.scaleBy(x: size, y: size)
        c.fill(path(text, weight: weight, rounded: rounded), with: .color(color))
    }
    /// Un símbolo del sistema, dibujado una vez y guardado como imagen que se tiñe del color que haga falta.
    static func symbol(_ name: String) -> Image {
        lock.lock(); defer { lock.unlock() }
        if let i = symbols[name] { return i }
        var made = Image(systemName: name)
        if let ns = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 64, weight: .regular)) {
            var r = CGRect(origin: .zero, size: ns.size)
            if let cg = ns.cgImage(forProposedRect: &r, context: nil, hints: nil) { made = Image(decorative: cg, scale: 1).renderingMode(.template) }
        }
        symbols[name] = made
        return made
    }
}

/// Convierte un trazado SVG con órdenes absolutas M, L, C, Q y Z.
func svg(_ d: String) -> Path {
    var path = Path(), nums: [CGFloat] = [], cmd: Character = " ", token = ""
    func flushToken() { if let v = Double(token) { nums.append(CGFloat(v)) }; token = "" }
    func run() {
        func p(_ i: Int) -> CGPoint { CGPoint(x: nums[i], y: nums[i + 1]) }
        let step = ["M": 2, "L": 2, "C": 6, "Q": 4][cmd] ?? 0
        while step > 0, nums.count >= step {
            switch cmd {
            case "M": path.move(to: p(0))
            case "L": path.addLine(to: p(0))
            case "C": path.addCurve(to: p(4), control1: p(0), control2: p(2))
            default: path.addQuadCurve(to: p(2), control: p(0))
            }
            nums.removeFirst(step)
        }
        nums = []
    }
    for ch in d {
        if ch.isLetter {
            flushToken(); run(); cmd = ch
            if ch == "Z" { path.closeSubpath() }
        } else if ch == " " { flushToken() } else { token.append(ch) }
    }
    flushToken(); run()
    return path
}

struct NoxArt {
    static let body = svg("M60 27C91 27 105 47 105 69C105 92 89 103 60 103C31 103 15 92 15 69C15 47 29 27 60 27Z")
    static let wingL = svg("M26 60C10 50 3 57 0 68C8 66 10 72 12 80C17 75 22 77 29 82Z")
    static let wingR = svg("M94 60C110 50 117 57 120 68C112 66 110 72 108 80C103 75 98 77 91 82Z")
    static let earL = svg("M22 52C17 32 19 17 25 12C32 10 47 21 53 32Z")
    static let earR = svg("M98 52C103 32 101 17 95 12C88 10 73 21 67 32Z")
    static let innerL = svg("M29 42C26 31 26 24 28 20C33 21 40 27 44 33Z")
    static let innerR = svg("M91 42C94 31 94 24 92 20C87 21 80 27 76 33Z")
    static let heart = svg("M0 3C-2 -3 -9 -2 -8 4C-7 9 -2 11 0 14C2 11 7 9 8 4C9 -2 2 -3 0 3Z")

    var t: Double
    var mood: Mood = .idle
    var look: CGSize = .zero
    var skin = Skin.all[0]
    var outfit = "none"
    var stage = Stage.adult
    var emblem: String? = nil
    var badge = true
    var pose: Pose? = nil
    var looping = false
    /// Un vaivén; en bucle, ajustado para que cierre justo.
    private func wave(_ rate: Double) -> Double { sin(t * (looping ? Loop.snap(rate) : rate)) }

    private func about(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, angle: Double = 0, sx: CGFloat = 1, sy: CGFloat = 1) -> GraphicsContext {
        var c = g
        c.translateBy(x: x, y: y); c.rotate(by: .degrees(angle)); c.scaleBy(x: sx, y: sy); c.translateBy(x: -x, y: -y)
        return c
    }
    private func line(_ g: GraphicsContext, _ d: String, _ w: CGFloat, _ color: Color? = nil) {
        g.stroke(svg(d), with: .color(color ?? skin.ink), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    private func dot(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color? = nil) {
        g.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color ?? skin.ink))
    }

    func draw(_ context: GraphicsContext, _ size: CGSize) {
        var base = context
        let s = min(size.width / 134, size.height / 110)
        base.translateBy(x: (size.width - 120 * s) / 2, y: (size.height - 110 * s) / 2)
        base.scaleBy(x: s, y: s)

        // Cuerpo entero: respiración, saltos y balanceo.
        let grow: CGFloat = stage == .baby ? 0.80 : stage == .young ? 0.90 : 1
        let p = pose ?? Motion().step(t, mood: mood, look: look)
        let breath = CGFloat(p.breath), squash = CGFloat(p.squash)
        var g = about(base, 60, 103, angle: p.tilt, sx: grow * (1 + breath * 0.012 + squash * 0.06), sy: grow * (1 - breath * 0.015 - squash * 0.09))
        g.translateBy(x: 0, y: CGFloat(p.hop))

        let worn = outfit.split(separator: ",")
        if worn.contains("capa") { g.fill(svg("M32 60C12 70 4 94 1 105Q16 112 30 106Q45 112 60 106Q75 112 90 106Q104 112 119 105C116 94 108 70 88 60Z"), with: .linearGradient(Gradient(colors: [hex(0xE04455), hex(0x9C1B33)]), startPoint: CGPoint(x: 60, y: 60), endPoint: CGPoint(x: 60, y: 109))) }

        // Alas.
        let span: CGFloat = stage == .adult ? 1.16 : 1
        about(g, 27, 71, angle: p.flap, sx: span, sy: span).fill(Self.wingL, with: .color(skin.wing))
        about(g, 93, 71, angle: -p.flap, sx: span, sy: span).fill(Self.wingR, with: .color(skin.wing))

        // Orejas.
        let droop = p.droop, tall = CGFloat(p.tall)
        let left = about(g, 36, 44, angle: -droop, sx: tall, sy: tall), right = about(g, 84, 44, angle: droop, sx: tall, sy: tall)
        left.fill(Self.earL, with: .color(skin.ear)); right.fill(Self.earR, with: .color(skin.ear))
        left.fill(Self.innerL, with: .color(skin.inner)); right.fill(Self.innerR, with: .color(skin.inner))

        g.fill(Self.body, with: .radialGradient(
            Gradient(stops: [.init(color: skin.light, location: 0), .init(color: skin.mid, location: 0.55), .init(color: skin.dark, location: 1)]),
            center: CGPoint(x: 48, y: 40), startRadius: 0, endRadius: 80))

        if let emblem, stage == .adult {
            var mark = g.resolve(Glyph.symbol(emblem))
            mark.shading = .color(skin.dark.opacity(0.75))
            g.draw(mark, in: CGRect(x: 54, y: 37, width: 12, height: 12))
        }
        face(g, p)
        // De abajo arriba, para que cada cosa tape lo que debe.
        for id in Self.order where worn.contains(id) { wear(g, String(id)) }
        base.opacity = p.extras
        extras(base, p.face)
    }

    private func face(_ g: GraphicsContext, _ p: Pose) {
        // Detrás de unas gafas oscuras no se dibujan los ojos: asomarían por los bordes.
        let covered = outfit.split(separator: ",").contains { $0 == "sol" || $0 == "corazones" }
        let y: CGFloat = 66, l: CGFloat = 43, r: CGFloat = 77, shut = CGFloat(p.lid), blinking = CGFloat(Motion.blink(t))
        let mood = p.face, look = p.look
        let both: [CGFloat] = covered ? [] : [l, r]
        func arc(_ x: CGFloat, up: Bool) {
            if covered { return }
            line(about(g, x, y + 1, sy: shut), "M\(x - 7) \(y + (up ? 3 : -1))Q\(x) \(y + (up ? -7 : 6)) \(x + 7) \(y + (up ? 3 : -1))", 4)
        }
        func eyes(scale: CGFloat = 1, dx: CGFloat = 0, dy: CGFloat = 0, lid: CGFloat = 1) {
            let blink = max(0.07, min(lid, blinking, shut))
            let k = scale * (stage == .baby ? 1.2 : 1)
            for x in both {
                let c = about(g, x + dx, y + dy, sy: blink)
                dot(c, x + dx, y + dy, 5.6 * k, 8.2 * k)
                dot(c, x + dx + 1.8, y + dy - 3.4 * k, 2, 2, skin.glint)
            }
        }
        let lx = look.width * 5, ly = look.height * 3.5
        switch mood {
        case .happy, .dance:
            arc(l, up: true); arc(r, up: true)
            g.fill(svg("M52 \(y + 9)Q60 \(y + 21) 68 \(y + 9)Z"), with: .color(skin.ink))
        case .love:
            for x in both {
                var c = about(g, x, y, sx: 1 + 0.12 * CGFloat(wave(7)), sy: shut * (1 + 0.12 * CGFloat(wave(7))))
                c.translateBy(x: x, y: y - 6)
                c.fill(Self.heart, with: .color(hex(0xE8384F)))
            }
            line(g, "M54 \(y + 12)Q60 \(y + 18) 66 \(y + 12)", 3)
        case .sleep:
            arc(l, up: false); arc(r, up: false)
            dot(g, 60, y + 13, 3 + CGFloat(wave(1.2)), 2.5 + CGFloat(wave(1.2)))
        case .dizzy:
            for x in both {
                var spiral = Path()
                for i in 0...40 {
                    let a = Double(i) / 40 * 4.2 * .pi + t * (looping ? Loop.snap(6) : 6), rad = CGFloat(i) / 40 * 9
                    let p = CGPoint(x: x + CGFloat(cos(a)) * rad, y: y + CGFloat(sin(a)) * rad)
                    i == 0 ? spiral.move(to: p) : spiral.addLine(to: p)
                }
                g.stroke(spiral, with: .color(skin.ink), lineWidth: 2.4)
            }
            line(g, "M53 \(y + 14)Q56.5 \(y + 10) 60 \(y + 14)Q63.5 \(y + 18) 67 \(y + 14)", 3)
        case .eat:
            eyes(dy: 1)
            dot(g, 60, y + 14, 6, 2 + 5 * abs(CGFloat(wave(9))))
        case .alert:
            eyes(scale: 1.18, dx: lx, dy: ly)
            dot(g, 60, y + 15, 3.4, 4)
        case .think:
            eyes(dx: CGFloat(wave(1.4)) * 4, dy: -5)
            line(g, "M56 \(y + 13)L64 \(y + 13)", 3)
        case .weak:
            eyes(dy: 3, lid: 0.45)
            line(g, "M55 \(y + 15)Q60 \(y + 12) 65 \(y + 15)", 3)
        case .sad:
            eyes(dx: lx * 0.4, dy: 3)
            line(g, "M54 \(y + 16)Q60 \(y + 10) 66 \(y + 16)", 3)
        case .hot:
            eyes(dx: lx, dy: ly, lid: 0.7)
            dot(g, 60, y + 14, 5, 4); dot(g, 60, y + 17, 3, 3, hex(0xF27B8A))
        case .listen:
            eyes(scale: 1.1, dx: lx, dy: ly)
            dot(g, 60, y + 14, 2.6, 2.6)
        case .idle:
            eyes(dx: lx, dy: ly)
            line(g, "M54 \(y + 12)Q60 \(y + 17) 66 \(y + 12)", 3)
        }
        if mood != .alert, mood != .dizzy, mood != .hot { g.fill(svg("M63 \(y + 14.5)L65 \(y + 18.5)L67 \(y + 13)Z"), with: .color(.white.opacity(0.95))) }
    }

    static let order: [Substring] = ["coloretes", "bigote", "bufanda", "pajarita", "cascabel", "corbata", "medalla", "gafas", "sol", "corazones", "parche", "monoculo",
        "gorro", "fiesta", "boina", "chistera", "vaquero", "mago", "corona", "aureola", "cascos", "lazo", "flor", "pendiente", "piruleta", "globo", "varita"]
    private func star(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        var p = Path()
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2, k = i % 2 == 0 ? r : r * 0.45, at = CGPoint(x: x + CGFloat(cos(a)) * k, y: y + CGFloat(sin(a)) * k)
            i == 0 ? p.move(to: at) : p.addLine(to: at)
        }
        p.closeSubpath(); g.fill(p, with: .color(color))
    }
    private func wear(_ g: GraphicsContext, _ id: String) {
        switch id {
        case "fiesta":
            g.fill(svg("M44 34L60 7L76 34Q60 39 44 34Z"), with: .color(hex(0xFF6FA5)))
            line(g, "M51 24L68 20", 3, hex(0xFFE27A)); line(g, "M47 32L74 28", 3, hex(0x7FE0E8)); dot(g, 60, 7, 5, 5, hex(0xFFE27A))
        case "boina":
            line(g, "M63 13L66 6", 4, hex(0x33427A))
            g.fill(svg("M27 35C22 17 48 9 70 12C94 14 104 27 93 34C76 28 48 30 27 35Z"), with: .color(hex(0x4A5DA8)))
        case "chistera":
            g.fill(svg("M42 31L39 5Q60 1 81 5L78 31Z"), with: .color(hex(0x4C485C)))
            g.fill(svg("M41.6 28L40.6 19Q60 22 79.4 19L78.4 28Z"), with: .color(hex(0xE0475A)))
            g.fill(Path(ellipseIn: CGRect(x: 28, y: 26, width: 64, height: 11)), with: .color(hex(0x5A566C)))
        case "vaquero":
            g.fill(svg("M40 31C38 12 45 5 52 9Q60 14 68 9C75 5 82 12 80 31Z"), with: .color(hex(0xB57A45)))
            g.fill(svg("M40 29L39.6 23Q60 27 80.4 23L80 29Z"), with: .color(hex(0x6E4323)))
            g.fill(svg("M14 25C28 32 40 27 60 28C80 27 92 32 106 25C100 40 82 38 60 38C38 38 20 40 14 25Z"), with: .color(hex(0xC58A52)))
        case "mago":
            g.fill(svg("M37 33C46 24 52 12 70 3C68 14 76 25 83 33Z"), with: .color(hex(0x6A55D0)))
            star(g, 57, 22, 4.5, hex(0xFFE27A)); star(g, 69, 26, 3.2, hex(0xFFE27A)); star(g, 65, 12, 2.6, hex(0xFFE27A))
            g.fill(Path(ellipseIn: CGRect(x: 25, y: 27, width: 70, height: 11)), with: .color(hex(0x5140AE)))
        case "aureola":
            let y = 7 + CGFloat(wave(2)) * 1.5
            g.stroke(Path(ellipseIn: CGRect(x: 38, y: y, width: 44, height: 12)), with: .color(hex(0xFFE27A)), lineWidth: 4)
        case "sol":
            for x in [29.0, 64.0] {
                g.fill(Path(roundedRect: CGRect(x: x, y: 55, width: 27, height: 20), cornerRadius: 8), with: .linearGradient(Gradient(colors: [hex(0x17161F), hex(0x4A4E78)]), startPoint: CGPoint(x: x, y: 55), endPoint: CGPoint(x: x, y: 75)))
                line(g, "M\(x + 6) 61L\(x + 11) 59", 2.4, .white.opacity(0.75))
            }
            line(g, "M55 60Q60 57 65 60", 3.4, hex(0x17161F))
        case "corazones":
            line(g, "M54 62Q60 59 66 62", 3, hex(0xE03A68))
            for x in [43.0, 77.0] {
                var c = g; c.translateBy(x: x, y: 58); c.scaleBy(x: 1.75, y: 1.6)
                c.fill(Self.heart, with: .color(hex(0xFF4F7B))); c.fill(Path(ellipseIn: CGRect(x: -5.5, y: -0.5, width: 3, height: 2.4)), with: .color(.white.opacity(0.8)))
            }
        case "parche":
            line(g, "M25 45L68 60M86 70L103 78", 3, hex(0x2B2A35)); g.fill(svg("M64 58Q77 52 90 60Q91 78 77 80Q64 77 64 58Z"), with: .color(hex(0x2B2A35)))
        case "monoculo":
            line(g, "M87 75Q97 86 93 100", 1.6, hex(0xE3B341)); g.fill(Path(ellipseIn: CGRect(x: 64, y: 53, width: 26, height: 26)), with: .color(.white.opacity(0.18)))
            g.stroke(Path(ellipseIn: CGRect(x: 64, y: 53, width: 26, height: 26)), with: .color(hex(0xE3B341)), lineWidth: 3)
        case "pajarita":
            g.fill(svg("M60 95L42 87Q39 95 42 104L60 96L78 104Q81 95 78 87Z"), with: .color(hex(0xE0475A))); dot(g, 60, 95.5, 4.5, 4.5, hex(0xA82A3E))
        case "cascabel":
            line(g, "M25 88Q60 104 95 88", 6, hex(0xD63A45)); dot(g, 60, 101, 7.5, 7.5, hex(0xF6C445)); line(g, "M54 101L66 101", 1.6, hex(0x8A6410)); dot(g, 60, 104.5, 1.6, 1.6, hex(0x8A6410))
        case "corbata":
            g.fill(svg("M54 87L66 87L63 94L57 94Z"), with: .color(hex(0x2B57A8))); g.fill(svg("M57 94L63 94L67 105L60 110L53 105Z"), with: .color(hex(0x3E78D8))); line(g, "M56.5 101L63 97M57 107L66 102", 1.8, .white.opacity(0.7))
        case "medalla":
            line(g, "M42 87L60 99L78 87", 5, hex(0x3E78D8)); dot(g, 60, 101, 8, 8, hex(0xF6C445)); star(g, 60, 101, 5, hex(0xB07A12))
        case "lazo":
            g.fill(svg("M88 28L73 17Q69 27 73 38Z"), with: .color(hex(0xFF7FB2))); g.fill(svg("M88 28L103 17Q107 27 103 38Z"), with: .color(hex(0xFF7FB2))); dot(g, 88, 28, 4.6, 4.6, hex(0xDB4C86))
        case "flor":
            for i in 0..<5 { let a = Double(i) * .pi * 0.4 - .pi / 2; dot(g, 88 + CGFloat(cos(a)) * 7, 29 + CGFloat(sin(a)) * 7, 5.4, 5.4, hex(0xFFF4FA)) }
            dot(g, 88, 29, 4.4, 4.4, hex(0xF9C23C))
        case "pendiente":
            g.stroke(Path(ellipseIn: CGRect(x: 14, y: 45, width: 11, height: 12)), with: .color(hex(0xF6C445)), lineWidth: 2.8)
        case "bigote":
            g.fill(svg("M60 79C55 72 43 73 37 83C46 87 56 86 60 82C64 86 74 87 83 83C77 73 65 72 60 79Z"), with: .color(hex(0x5B3A26)))
        case "coloretes":
            for x in [30.0, 90.0] { dot(g, x, 79, 6.5, 4.4, hex(0xFF5C8A).opacity(0.5)) }
        case "piruleta":
            line(g, "M102 94L112 68", 3, hex(0xF4EFE6)); dot(g, 113, 63, 10, 10, hex(0xFF7FB2)); g.stroke(Path(ellipseIn: CGRect(x: 107, y: 57, width: 12, height: 12)), with: .color(.white.opacity(0.85)), lineWidth: 2.2); dot(g, 113, 63, 2.2, 2.2, .white)
        case "globo":
            let x = 112 + CGFloat(wave(1.1)) * 2
            line(g, "M104 88Q112 66 \(x) 40", 1.6, hex(0xD9D9E3)); g.fill(Path(ellipseIn: CGRect(x: x - 11, y: 11, width: 22, height: 27)), with: .color(hex(0xF0525F))); g.fill(svg("M\(x) 36L\(x - 3.5) 42L\(x + 3.5) 42Z"), with: .color(hex(0xC93A48))); dot(g, x - 4, 19, 2.4, 3.6, .white.opacity(0.7))
        case "varita":
            line(g, "M101 94L113 64", 4, hex(0x7A5CD6)); star(g, 114, 59, 11, hex(0xFFE27A))
        case "gorro":
            g.fill(svg("M27 38C30 6 66 -2 99 20C86 19 82 27 92 38Z"), with: .color(hex(0xD63A45)))
            g.fill(Path(roundedRect: CGRect(x: 21, y: 32, width: 78, height: 11), cornerRadius: 5.5), with: .color(hex(0xF7F4F0)))
            dot(g, 99, 21, 7, 7, hex(0xF7F4F0))
        case "bufanda":
            g.fill(Path(roundedRect: CGRect(x: 72, y: 92, width: 14, height: 18), cornerRadius: 4), with: .color(hex(0x2F6FB3)))
            g.fill(Path(roundedRect: CGRect(x: 24, y: 88, width: 72, height: 12), cornerRadius: 6), with: .color(hex(0x4A90D9)))
        case "gafas":
            for x in [43.0, 77.0] {
                g.stroke(Path(ellipseIn: CGRect(x: x - 13, y: 53, width: 26, height: 26)), with: .color(hex(0x26252E)), lineWidth: 3)
            }
            line(g, "M56 65Q60 62 64 65", 3, hex(0x26252E))
        case "cascos":
            line(g, "M16 62C14 10 106 10 104 62", 6, hex(0x34333D))
            for x in [8.0, 98.0] { g.fill(Path(roundedRect: CGRect(x: x, y: 54, width: 14, height: 26), cornerRadius: 6), with: .color(hex(0x55C4E8))) }
        case "corona":
            g.fill(svg("M40 31L36 8L50 19L60 4L70 19L84 8L80 31Z"), with: .color(hex(0xF6C445)))
            for (x, c) in [(48.0, hex(0xE8384F)), (60.0, hex(0x4A90D9)), (72.0, hex(0x3FA97A))] { dot(g, x, 26, 2.6, 2.6, c) }
        default: break
        }
    }

    private func extras(_ g: GraphicsContext, _ mood: Mood) {
        switch mood {
        case .sleep:
            for i in 0..<2 {
                let k = fmod(t * 0.35 + Double(i) * 0.5, 1)
                var c = g; c.opacity *= sin(k * .pi)
                Glyph.draw(c, "z", size: 13 + CGFloat(k) * 6, rounded: true, color: hex(0xB9BAC6), at: CGPoint(x: 101 + CGFloat(k) * 12, y: 34 - CGFloat(k) * 26))
            }
        case .love:
            for i in 0..<3 {
                let k = fmod(t * 0.6 + Double(i) / 3, 1)
                var c = g; c.opacity *= 1 - k
                c.translateBy(x: 20 + CGFloat(i) * 40, y: 30 - CGFloat(k) * 26); c.scaleBy(x: 0.7, y: 0.7)
                c.fill(Self.heart, with: .color(hex(0xFF6B81)))
            }
        case .hot:
            for i in 0..<2 {
                let k = fmod(t * 0.9 + Double(i) * 0.5, 1)
                var c = g; c.opacity *= 1 - k * 0.7
                c.translateBy(x: i == 0 ? 26 : 95, y: 42 + CGFloat(k) * 26)
                c.fill(svg("M0 -7C4 -1 5 1 5 4C5 7 3 9 0 9C-3 9 -5 7 -5 4C-5 1 -4 -1 0 -7Z"), with: .color(hex(0x7CC8F5)))
            }
        case .dance:
            for i in 0..<2 {
                let k = fmod(t * 0.7 + Double(i) * 0.5, 1)
                var c = g; c.opacity *= sin(k * .pi)
                Glyph.draw(c, i == 0 ? "♪" : "♫", size: 18, color: hex(0xFFD27A), at: CGPoint(x: i == 0 ? 8 : 112, y: 42 - CGFloat(k) * 30))
            }
        case .think where badge:
            g.fill(Path(roundedRect: CGRect(x: 2, y: 14, width: 38, height: 22), cornerRadius: 11), with: .color(hex(0x131419)))
            g.fill(Path(roundedRect: CGRect(x: 4, y: 16, width: 34, height: 18), cornerRadius: 9), with: .color(hex(0x4D8BFF)))
            for i in 0..<3 { dot(g, 14 + CGFloat(i) * 7, 25 - 2.2 * CGFloat(max(0, sin(t * (looping ? Loop.snap(6) : 6) - Double(i)))), 2.3, 2.3, .white) }
        case .alert where badge:
            dot(g, 18, 26, 13, 13, hex(0x131419)); dot(g, 18, 26, 10.5, 10.5, hex(0xFFB02E))
            line(g, "M18 20L18 27M18 31.4L18 31.6", 3, hex(0x402800))
        default: break
        }
    }
}

struct NoxView: View {
    /// Los ánimos tranquilos se mueven despacio: con menos fotogramas se ven igual y dibujarlos cuesta bastante menos.
    static let slow: Set<Mood> = [.idle, .think, .sleep, .weak, .sad, .listen]
    static func rate(_ m: Mood, _ fps: Double) -> Double { slow.contains(m) ? min(fps, 24) : fps }
    @ObservedObject var app = NoxApp.shared
    var mood: Mood? = nil
    var skin: String? = nil
    var outfit: String? = nil
    var fps: Double = 30
    var badge = true
    var hero = false
    var rest = false          // en la píldora: cuando se queda tranquilo pasa al bucle
    @StateObject private var motion = Motion()
    @StateObject private var still = Rest()

    var body: some View {
        let m = mood ?? app.mood, wears = outfit ?? app.save.outfit, coat = skin ?? app.save.skin, calm = Ease.calm
        let look = "\(m)|\(coat)|\(wears)|\(app.save.stage)|\(app.save.emblem ?? "")|\(badge)|\(calm)"
        let stage = app.save.stage, emblem = app.save.emblem, badge = badge
        Group {
        if rest, still.key == look, let f = still.frames { LoopView(frames: f, key: look).transition(.opacity) } else {
        TimelineView(.animation(minimumInterval: 1 / Self.rate(m, fps))) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            let pose = motion.step(t, mood: m, look: app.look, dress: wears + coat, hero: hero).still(calm)
            Canvas { g, size in
                NoxArt(t: t, mood: m, skin: .find(coat), outfit: wears, stage: app.save.stage, emblem: app.save.emblem, badge: badge, pose: pose).draw(g, size)
            }
        }.transition(.opacity)
        }
        }
        .animation(.easeInOut(duration: 0.25), value: still.frames != nil)
        .task(id: rest ? look : "") {
            still.settle(rest ? look : nil, CGSize(width: 34, height: 31)) { t in
                NoxArt(t: t, mood: m, skin: .find(coat), outfit: wears, stage: stage, emblem: emblem, badge: badge, pose: Motion.loop(t, m).still(calm), looping: true)
            }
        }
        .accessibilityLabel("\(app.save.name), \(app.moodName)")
    }
}
