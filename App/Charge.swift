// Las escenas de la isla: el rayo de cuando enchufas el Mac y el saludo de cuando lo abres. Todo se dibuja a partir del tiempo transcurrido, para que cada gesto caiga en su sitio.
import SwiftUI

final class Charge: ObservableObject {
    static let shared = Charge()
    @Published var on = false
    var started = Date()
    var style = "rayo"          // "rayo" | "liquido" | "aurora" al enchufar; "hola" al abrir la tapa; "baja", "audio" y "hecho" son los otros momentos
    var note = ""               // la línea pequeña: quién ha terminado, o lo que pide Nox
    var tag = ""                // la extensión del archivo descargado, para pintarla en su icono
    var file: URL?              // el archivo descargado, para enseñarlo en el Finder al tocar la escena
    var plus = 0, minus = 0
    var hello = (title: "", line: "", hour: 12)
    var level = 1.0
    var minutes: Int? = nil     // lo que falta para llenarse
    var watts: Int? = nil       // potencia del cargador
    private var turn = 0
    static let all: [(id: String, name: String)] = [("rayo", "Rayo"), ("liquido", "Energía líquida"), ("aurora", "Aurora"), ("none", "Nada")]

    static func length(_ style: String) -> Double { ["aurora": 3.6, "liquido": 4.4, "hola": 4.9, "baja": 4.8, "audio": 4.6, "hecho": 4.8, "aviso": 4.6, "pantalla": 4.4, "descarga": 4.4, "tarde": 5.4][style] ?? 4.2 }
    static func span(_ m: Int) -> String { m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min" }
    var radius: CGFloat { style == "aurora" ? 14 : 26 }
    func size(_ n: CGSize) -> CGSize {
        switch style {
        case "aurora": return CGSize(width: n.width + 200, height: n.height + 8)
        case "liquido": return CGSize(width: max(400, n.width + 150), height: n.height + 96)
        default: return CGSize(width: max(400, n.width + 150), height: n.height + 92)
        }
    }
    var sub: String {
        if level >= 0.995 { return L("Batería llena") }
        guard let m = minutes, m > 0 else { return "" }
        return L("\(Self.span(m)) para llenarse")
    }

    func play(style: String, level: Double, minutes: Int? = nil, watts: Int? = nil, sound: Bool = false) {
        self.style = style; self.level = min(1, max(0, level)); self.minutes = minutes; self.watts = watts
        turn += 1; let mine = turn
        started = Date(); on = true
        // El sonido cae con el golpe, no al empezar.
        if sound {
            let cues: [String: (Sound, Double)] = ["liquido": (.eat, 0.55), "aurora": (.done, 0.45), "hola": (.pet, 0.74), "baja": (.dizzy, 0.9), "audio": (.start, 0.9), "hecho": (.level, 0.86),
                                                    "aviso": (.alert, 0.88), "pantalla": (.start, 0.88), "descarga": (.done, 0.9), "tarde": (.pet, 0.9)]
            let cue = cues[style] ?? (.zap, 0.9)
            DispatchQueue.main.asyncAfter(deadline: .now() + cue.1) { [self] in if turn == mine, on { MainActor.assumeIsolated { Sound.play(cue.0) } } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.length(style)) { [self] in if turn == mine { on = false } }
    }
}

extension Charge {
    /// El saludo: Nox baja del notch, aletea y dice algo útil.
    func greet(title: String, line: String, hour: Int, sound: Bool = false) {
        hello = (title, line, hour); play(style: "hola", level: 0, sound: sound)
    }
    /// ¿Hay sitio para una escena? Con algo delante, o con «Reducir movimiento», no.
    @MainActor var free: Bool {
        let app = NoxApp.shared
        return !on && !Ease.calm && !app.open && app.toast == nil && !Controls.shared.hud && Updater.shared.phase == .idle && !Dictation.shared.floating && !Ear.shared.awake && !Island.shared.overFullScreen
    }
    /// Queda poca batería: Nox se queda sin fuerzas y la barra se vacía hasta lo que hay.
    func low(level: Double, minutes: Int? = nil, sound: Bool = false) {
        note = L("Enchúfame"); play(style: "baja", level: level, minutes: minutes, sound: sound)
    }
    /// Unos auriculares recién conectados: le caen los cascos y baila.
    func buds(_ name: String, sound: Bool = false) {
        hello = (name, L("Conectado"), 12); play(style: "audio", level: 0, sound: sound)
    }
    /// Un recordatorio que vence: suena la campana con lo que tenías apuntado. Si es largo, lo que no cabe baja a la segunda línea.
    func remind(_ text: String, at: Date, sound: Bool = false) {
        var first = text, rest = ""
        if text.count > 18, let cut = text.prefix(19).lastIndex(of: " ") { first = String(text[..<cut]); rest = String(text[text.index(after: cut)...]) }
        hello = (first, rest, 12); note = L("Recordatorio") + " · " + Day.hour.string(from: at)
        play(style: "aviso", level: 0, sound: sound)
    }
    /// Una cuenta atrás que llega a cero: la misma campana, con lo que duraba.
    func timeUp(_ what: String, at: Date, sound: Bool = false) {
        hello = (L("Se acabó el tiempo"), what, 12); note = L("Temporizador") + " · " + Day.hour.string(from: at)
        play(style: "aviso", level: 0, sound: sound)
    }
    /// Una pantalla recién conectada: se dibuja, se enciende y Nox la saluda.
    func screen(_ name: String, detail: String, sound: Bool = false) {
        hello = (name, detail, 12); note = L("Pantalla conectada"); play(style: "pantalla", level: 0, sound: sound)
    }
    /// Una descarga que termina: el archivo cae en la isla con su nombre y su tamaño.
    func download(_ url: URL, size: Int64, sound: Bool = false) {
        let ext = url.pathExtension.uppercased()
        file = url; tag = ext.count <= 4 ? ext : ""
        hello = (url.lastPathComponent, ByteCountFormatter.string(fromByteCount: size, countStyle: .file), 12); note = L("Descarga terminada")
        play(style: "descarga", level: 0, sound: sound)
    }
    /// El final de la jornada: se pone el sol y Nox te dice lo que has hecho hoy.
    func evening(_ line: String, at: Date, sound: Bool = false) {
        hello = (L("Buen trabajo hoy"), line, Calendar.current.component(.hour, from: at)); note = L("Fin de la jornada") + " · " + Day.hour.string(from: at)
        play(style: "tarde", level: 0, sound: sound)
    }
    /// Tocar una escena lleva a lo suyo: los agentes, tu día, el archivo en el Finder o tu semana.
    @MainActor func tapped() {
        let app = NoxApp.shared
        on = false
        switch style {
        case "hecho": app.show(.agents)
        case "aviso": app.show(note.hasPrefix(L("Temporizador")) ? .mac : .day)
        case "descarga": if let file { NSWorkspace.shared.activateFileViewerSelecting([file]) }
        case "tarde": Week.shared.show()
        default: app.show(app.tab)
        }
    }
    /// Un agente ha acabado su turno: confeti, el visto y lo último que ha dicho.
    func cheer(project: String, agent: String, line: String, plus: Int = 0, minus: Int = 0, sound: Bool = false) {
        let first = line.split(whereSeparator: \.isNewline).first.map(String.init) ?? line
        hello = (project, first.isEmpty ? L("Terminado") : String(first.prefix(120)), 12); note = agent; self.plus = plus; self.minus = minus
        play(style: "hecho", level: 0, sound: sound)
    }
}

private func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
private func outCubic(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
private func inOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
private func outBack(_ x: Double) -> Double { let c = 1.70158; return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2) }
/// Un número fijo entre 0 y 1 para cada par: así las chispas no cambian de sitio entre fotogramas.
private func rnd(_ i: Int, _ k: Int) -> Double { let x = sin(Double(i) * 127.1 + Double(k) * 311.7) * 43758.5453; return x - floor(x) }

struct ChargeArt {
    var t = 0.0                 // segundos desde que empezó
    var wall = 0.0              // el reloj, para que Nox respire
    var style: String
    var level: Double
    var label: String, sub: String
    var watts: String?
    var nh: CGFloat             // alto del notch
    var radius: CGFloat
    var skin: Skin, outfit: String, stage: Stage, emblem: String?
    var hour = 12               // para el saludo: de día sale el sol; de noche, la luna
    var note = ""               // la línea pequeña de las escenas nuevas
    var plus = 0, minus = 0     // líneas que ha tocado el agente

    static let green = hex(0x30E57E), mint = hex(0xB6FFD6), deep = hex(0x0A9A52), ink = hex(0x04361E)
    private var len: Double { Charge.length(style) }

    func draw(_ g0: GraphicsContext, _ s: CGSize) {
        var g = g0
        g.opacity = ramp(t, 0.1, 0.36) * (1 - ramp(t, len - 0.34, len - 0.06))
        g.drawLayer { layer in
            switch style {
            case "aurora": aurora(layer, s)
            case "liquido": liquido(layer, s)
            case "hola": hola(layer, s)
            case "baja": baja(layer, s)
            case "audio": audio(layer, s)
            case "hecho": hecho(layer, s)
            case "aviso": aviso(layer, s)
            case "pantalla": pantalla(layer, s)
            case "descarga": descarga(layer, s)
            case "tarde": tarde(layer, s)
            default: rayo(layer, s)
            }
        }
    }

    // MARK: Piezas

    private func nox(_ g: GraphicsContext, center: CGPoint, height: CGFloat, mood: Mood, look: CGSize = .zero, scale: Double = 1, angle: Double = 0, flash: Double = 0, tint: Color = .white, pose: Pose? = nil) {
        let w = height * 134 / 110
        var c = g
        c.translateBy(x: center.x, y: center.y); c.rotate(by: .degrees(angle)); c.scaleBy(x: CGFloat(scale), y: CGFloat(scale)); c.translateBy(x: -w / 2, y: -height / 2)
        let art = NoxArt(t: wall, mood: mood, look: look, skin: skin, outfit: outfit, stage: stage, emblem: emblem, badge: false, pose: pose), box = CGSize(width: w, height: height)
        guard flash > 0.01 else { art.draw(c, box); return }
        // El fogonazo solo tiñe la silueta, no el fondo.
        c.drawLayer { l in
            art.draw(l, box)
            var over = l; over.blendMode = .sourceAtop
            over.fill(Path(CGRect(x: -w, y: -height, width: w * 3, height: height * 3)), with: .color(tint.opacity(flash)))
        }
    }
    @discardableResult
    private func text(_ g: GraphicsContext, _ s: String, _ size: CGFloat, _ weight: Font.Weight, _ color: Color, at p: CGPoint, anchor: UnitPoint = .leading) -> CGSize {
        let r = g.resolve(Text(verbatim: s).font(.system(size: size, weight: weight, design: .rounded).monospacedDigit()).foregroundColor(color))
        g.draw(r, at: p, anchor: anchor)
        return r.measure(in: CGSize(width: 600, height: 200))
    }
    private func boltIcon(_ g: GraphicsContext, at p: CGPoint, height: CGFloat, color: Color) {
        let k = height / 16
        let pts: [(CGFloat, CGFloat)] = [(6.2, 0), (0, 9.2), (4.3, 9.2), (3.2, 16), (10, 6.2), (5.6, 6.2)]
        var path = Path()
        for (i, q) in pts.enumerated() {
            let pt = CGPoint(x: p.x + (q.0 - 5) * k, y: p.y + (q.1 - 8) * k)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        g.fill(path, with: .color(color))
    }
    private func zigzag(_ a: CGPoint, _ b: CGPoint, seed: Int, kinks: Int, spread: CGFloat) -> Path {
        var p = Path(); p.move(to: a)
        let dx = b.x - a.x, dy = b.y - a.y, len = max(1, hypot(dx, dy)), nx = -dy / len, ny = dx / len
        for i in 1..<kinks {
            let f = CGFloat(i) / CGFloat(kinks), off = CGFloat(rnd(seed, i) - 0.5) * 2 * spread
            p.addLine(to: CGPoint(x: a.x + dx * f + nx * off, y: a.y + dy * f + ny * off))
        }
        p.addLine(to: b)
        return p
    }
    /// El borde de la isla, de arriba a la izquierda a arriba a la derecha, sin el lado que toca el filo de la pantalla.
    private func edge(_ s: CGSize) -> Path {
        let b = min(radius, s.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0, y: s.height - b))
        p.addQuadCurve(to: CGPoint(x: b, y: s.height), control: CGPoint(x: 0, y: s.height))
        p.addLine(to: CGPoint(x: s.width - b, y: s.height))
        p.addQuadCurve(to: CGPoint(x: s.width, y: s.height - b), control: CGPoint(x: s.width, y: s.height))
        p.addLine(to: CGPoint(x: s.width, y: 0))
        return p
    }
    private func round(_ c: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }

    // MARK: Rayo

    private static let hit = 1.0     // el instante en que cae
    private func rayo(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.hit
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 2)
        let x0: CGFloat = 136, x1 = s.width - 26
        let value = level * outCubic(ramp(after, 0.12, 1.5))
        let shake = after >= 0 ? exp(-after * 4.6) : 0

        if after > 0 {
            let aura = min(1, after * 2.2) * (0.8 + 0.2 * sin(t * 3.1))
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.green.opacity(0.36 * aura), Self.green.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
        }
        for k in 0..<2 {
            let a = ramp(after, Double(k) * 0.13, Double(k) * 0.13 + 0.72)
            if a > 0, a < 1 {
                let r = 24 + 170 * CGFloat(outCubic(a))
                g.stroke(round(c, r), with: .color(Self.mint.opacity((1 - a) * 0.5)), lineWidth: CGFloat(2.4 * (1 - a) + 0.5))
            }
        }

        let mood: Mood = after < 0 ? (t > 0.7 ? .alert : .idle) : after < 0.85 ? .dizzy : .happy
        let grow = outBack(ramp(t, 0.3, 0.66)) * (1 + 0.12 * shake * sin(after * 38))
        let at = CGPoint(x: c.x + CGFloat(sin(t * 97) * 3.2 * shake), y: c.y + CGFloat(cos(t * 83) * 2.2 * shake))
        nox(g, center: at, height: 62, mood: mood, look: after < 0 ? CGSize(width: 1, height: -0.2) : .zero, scale: grow, angle: sin(t * 61) * 5 * shake,
            flash: after >= 0 ? 0.9 * exp(-after * 6.5) * (0.55 + 0.45 * abs(sin(after * 42))) : 0)

        // El rayo: entra por la derecha y cruza la isla hasta él.
        let strike = ramp(t, Self.hit - 0.14, Self.hit - 0.02), fade = 1 - ramp(t, Self.hit + 0.05, Self.hit + 0.3)
        if strike > 0, fade > 0 {
            let seed = Int(t * 26)
            let a = CGPoint(x: s.width + 4, y: nh + 16), b = CGPoint(x: c.x + 24, y: c.y - 6)
            let whole = zigzag(a, b, seed: seed, kinks: 9, spread: 12)
            let main = whole.trimmedPath(from: 0, to: strike)
            let line = StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
            var halo = g; halo.addFilter(.blur(radius: 7)); halo.blendMode = .plusLighter
            halo.stroke(main, with: .color(Self.green.opacity(0.9 * fade)), style: line)
            var core = g; core.blendMode = .plusLighter
            core.stroke(main, with: .color(Self.mint.opacity(fade)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
            core.stroke(main, with: .color(.white.opacity(fade)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            if strike > 0.5 {
                for k in 0..<2 {
                    let f = CGFloat(0.28 + 0.3 * Double(k))
                    let from = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
                    let to = CGPoint(x: from.x - 46, y: from.y + (k == 0 ? 26 : -18))
                    core.stroke(zigzag(from, to, seed: seed + 9 + k, kinks: 4, spread: 5), with: .color(Self.mint.opacity(0.8 * fade)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                }
            }
        }
        // Calambres alrededor de Nox y chispas que saltan.
        if after > 0, shake > 0.05 {
            var arc = g; arc.blendMode = .plusLighter
            let seed = Int(t * 24)
            for k in 0..<4 {
                let a0 = rnd(seed, k * 7 + 1) * 2 * Double.pi, a1 = a0 + 0.7 + rnd(seed, k * 7 + 2) * 0.9
                let r0 = 31 + rnd(seed, k * 7 + 3) * 11, r1 = 31 + rnd(seed, k * 7 + 4) * 13
                let p = CGPoint(x: c.x + CGFloat(cos(a0) * r0), y: c.y + CGFloat(sin(a0) * r0 * 0.9))
                let q = CGPoint(x: c.x + CGFloat(cos(a1) * r1), y: c.y + CGFloat(sin(a1) * r1 * 0.9))
                arc.stroke(zigzag(p, q, seed: seed + k * 13, kinks: 5, spread: 6), with: .color(Self.mint.opacity(shake * 0.95)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
        if after > 0, after < 1.1 {
            var sp = g; sp.blendMode = .plusLighter
            for i in 0..<26 {
                let life = 0.45 + 0.55 * rnd(i, 3)
                if after >= life { continue }
                let ang = rnd(i, 1) * 2 * Double.pi, speed = 70 + 190 * rnd(i, 2)
                let vx = cos(ang) * speed, vy = sin(ang) * speed - 40
                let x = Double(c.x) + vx * after * (1 - 0.35 * after), y = Double(c.y) + vy * after + 150 * after * after
                let k = 1 - after / life
                var p = Path()
                p.move(to: CGPoint(x: x - vx * 0.045, y: y - (vy + 300 * after) * 0.045)); p.addLine(to: CGPoint(x: x, y: y))
                sp.stroke(p, with: .color((i % 3 == 0 ? Color.white : Self.mint).opacity(k)), style: StrokeStyle(lineWidth: CGFloat(1.2 + 1.2 * k), lineCap: .round))
            }
        }
        if after >= 0 { g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white.opacity(0.4 * exp(-after * 10)))) }

        // Los datos.
        let a1 = ramp(after, 0.12, 0.42), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        boltIcon(tx, at: CGPoint(x: x0 + 5 + slide, y: nh + 18), height: 12, color: Self.green)
        text(tx, label, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 15 + slide, y: nh + 18))
        var late = g; late.opacity = ramp(after, 0.35, 0.7)
        if !sub.isEmpty { text(late, sub, 11.5, .medium, .white.opacity(0.46), at: CGPoint(x: x1, y: nh + 18), anchor: .trailing) }
        if let watts { text(late, watts, 12.5, .semibold, .white.opacity(0.5), at: CGPoint(x: x1, y: nh + 50), anchor: .trailing) }
        let landed = ramp(after, 1.5, 1.85), pop = 1 + 0.07 * sin(landed * Double.pi)
        var num = tx
        num.translateBy(x: x0 + slide, y: nh + 47); num.scaleBy(x: CGFloat(pop), y: CGFloat(pop))
        let w = text(num, "\(Int((value * 100).rounded()))", 40, .heavy, .white, at: .zero).width
        text(num, "%", 19, .bold, Self.green, at: CGPoint(x: w + 3, y: 5))

        let bar = CGRect(x: x0, y: nh + 73, width: x1 - x0, height: 5)
        tx.fill(Path(roundedRect: bar, cornerRadius: 2.5), with: .color(.white.opacity(0.12)))
        let full = CGRect(x: bar.minX, y: bar.minY, width: max(5, bar.width * CGFloat(value)), height: bar.height)
        if value > 0.001 {
            let shape = Path(roundedRect: full, cornerRadius: 2.5)
            tx.fill(shape, with: .linearGradient(Gradient(colors: [Self.deep, Self.green, Self.mint]), startPoint: CGPoint(x: bar.minX, y: 0), endPoint: CGPoint(x: full.maxX, y: 0)))
            var shine = tx; shine.clip(to: shape)
            let sx = bar.minX - 50 + CGFloat((t * 0.75).truncatingRemainder(dividingBy: 1)) * (bar.width + 100)
            shine.fill(Path(CGRect(x: sx, y: bar.minY, width: 46, height: bar.height)), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.75), .white.opacity(0)]), startPoint: CGPoint(x: sx, y: 0), endPoint: CGPoint(x: sx + 46, y: 0)))
            let head = CGPoint(x: full.maxX, y: bar.midY)
            tx.fill(round(head, 11), with: .radialGradient(Gradient(colors: [Self.mint.opacity(0.75), Self.green.opacity(0)]), center: head, startRadius: 0, endRadius: 11))
        }
    }

    // MARK: Saludo

    private var night: Bool { hour < 6 || hour >= 21 }
    private var warm: Color { night ? hex(0x9DBBFF) : hex(0xFFC857) }
    private static let land = 0.74      // cuando toca el suelo
    private func star(_ c: CGPoint, _ r: CGFloat) -> Path {
        var p = Path()
        for i in 0..<8 {
            let a = Double(i) * Double.pi / 4, k = i % 2 == 0 ? r : r * 0.34
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * k, y: c.y + CGFloat(sin(a)) * k)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
    private func hola(_ g: GraphicsContext, _ s: CGSize) {
        let mid = Double(nh + (s.height - nh) / 2) + 2
        let since = t - Self.land, leave = len - 0.66
        let fall = ramp(t, 0.3, Self.land), up = ramp(t, leave, leave + 0.36)
        let cx: CGFloat = 70

        // Baja del notch, da un par de botes y, al acabar, se vuelve de un salto.
        var y = -36 + (mid + 36) * fall * fall
        if since >= 0 { y = mid - 15 * exp(-since * 5.2) * abs(sin(since * 11.5)) }
        if up > 0 { y = mid + 5 * sin(min(1, up * 3) * Double.pi) - (mid + 44) * pow(max(0, up - 0.25) / 0.75, 2) }
        let wave = since < 0.28 ? 0 : min(1, (since - 0.28) * 4) * (1 - ramp(t, leave - 0.45, leave - 0.12))
        var pose = Pose()
        pose.face = since < 0 ? .idle : .happy
        pose.flap = fall < 1 ? -26 * fall : 32 * sin(t * 15.5) * wave
        pose.tilt = 7 * sin(t * 7.75) * wave
        pose.squash = since >= 0 && since < 0.24 ? 0.9 * sin(since / 0.24 * Double.pi) : up > 0 && up < 0.25 ? 0.7 * sin(up / 0.25 * Double.pi) : 0
        pose.breath = sin(wall * 2.4)

        // El halo cálido y el polvo del aterrizaje.
        if since > 0 {
            let aura = min(1, since * 3) * (1 - up) * (0.85 + 0.15 * sin(t * 2.8))
            let c = CGPoint(x: cx, y: CGFloat(mid))
            g.fill(round(c, 74), with: .radialGradient(Gradient(colors: [warm.opacity(0.3 * aura), warm.opacity(0)]), center: c, startRadius: 6, endRadius: 72))
            let puff = ramp(since, 0, 0.5)
            if puff < 1 {
                for side in [-1.0, 1.0] {
                    let x = cx + CGFloat(side * (20 + 26 * outCubic(puff))), r = CGFloat(3 + 5 * puff)
                    g.fill(round(CGPoint(x: x, y: CGFloat(mid) + 29 - CGFloat(6 * puff)), r), with: .color(.white.opacity(0.34 * (1 - puff))))
                    g.fill(round(CGPoint(x: x - CGFloat(side * 9), y: CGFloat(mid) + 31 - CGFloat(3 * puff)), r * 0.65), with: .color(.white.opacity(0.26 * (1 - puff))))
                }
            }
        }
        nox(g, center: CGPoint(x: cx, y: CGFloat(y)), height: 64, mood: pose.face, pose: pose)

        // Las rayitas del saludo junto al ala y unos destellos alrededor.
        if wave > 0.02 {
            for k in 0..<2 {
                let r = CGFloat(40 + 7 * k), beat = 0.5 + 0.5 * sin(t * 15.5 + Double(k) * 0.9)
                var arc = Path()
                arc.addArc(center: CGPoint(x: cx, y: CGFloat(mid) + 2), radius: r, startAngle: .degrees(-52), endAngle: .degrees(-22), clockwise: false)
                g.stroke(arc, with: .color(.white.opacity(0.75 * wave * beat)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                var left = Path()
                left.addArc(center: CGPoint(x: cx, y: CGFloat(mid) + 2), radius: r, startAngle: .degrees(-158), endAngle: .degrees(-128), clockwise: false)
                g.stroke(left, with: .color(.white.opacity(0.75 * wave * (1 - beat))), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        if since > 0.15, up <= 0 {
            let spots: [(CGFloat, CGFloat, CGFloat)] = [(-44, -30, 5), (40, -36, 4), (52, 8, 3.2), (-52, 12, 3.6), (18, -46, 3)]
            for (i, q) in spots.enumerated() {
                let tw = sin((t * 1.6 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1) * Double.pi)
                g.fill(star(CGPoint(x: cx + q.0, y: CGFloat(mid) + q.1), q.2 * CGFloat(0.4 + 0.6 * tw)), with: .color(warm.opacity(0.9 * tw * min(1, (since - 0.15) * 3))))
            }
        }

        // El sol o la luna, arriba a la derecha.
        let rise = outBack(ramp(since, 0.1, 0.62)) * (1 - up)
        if rise > 0 {
            let c = CGPoint(x: s.width - 44, y: nh + 22 + CGFloat(1 - rise) * 30), r: CGFloat = 10
            var sky = g; sky.opacity = min(1, rise)
            sky.fill(round(c, 26), with: .radialGradient(Gradient(colors: [warm.opacity(0.32), warm.opacity(0)]), center: c, startRadius: 4, endRadius: 26))
            if night {
                // La luna menguante: un disco claro y, encima, otro del color de la isla que le da el mordisco.
                sky.fill(round(c, r), with: .color(hex(0xE9EEFF)))
                sky.fill(round(CGPoint(x: c.x + 5.5, y: c.y - 3.5), r * 0.86), with: .color(.black))
                for (i, q) in [(-22.0, -6.0, 2.6), (-12.0, 12.0, 2.0), (16.0, 14.0, 2.3)].enumerated() {
                    let tw = 0.45 + 0.55 * abs(sin(t * 2.2 + Double(i) * 1.7))
                    sky.fill(star(CGPoint(x: c.x + CGFloat(q.0), y: c.y + CGFloat(q.1)), CGFloat(q.2) * CGFloat(tw) * 1.5), with: .color(hex(0xE9EEFF).opacity(tw)))
                }
            } else {
                for i in 0..<8 {
                    let a = Double(i) * Double.pi / 4 + t * 0.7, grow = CGFloat(1 + 0.18 * sin(t * 3 + Double(i)))
                    var ray = Path()
                    ray.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * (r + 4), y: c.y + CGFloat(sin(a)) * (r + 4)))
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * (r + 4 + 5 * grow), y: c.y + CGFloat(sin(a)) * (r + 4 + 5 * grow)))
                    sky.stroke(ray, with: .color(warm), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
                sky.fill(round(c, r), with: .linearGradient(Gradient(colors: [hex(0xFFE08A), hex(0xFFB03A)]), startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)))
            }
        }

        // Lo que dice.
        let x0: CGFloat = 140, room = s.width - 26 - x0
        let a1 = ramp(since, 0.12, 0.42) * (1 - up), lift = CGFloat(1 - outCubic(ramp(since, 0.12, 0.5))) * 10
        var big = g; big.opacity = a1
        text(big, label, 23, .heavy, .white, at: CGPoint(x: x0, y: CGFloat(mid) + (sub.isEmpty ? 0 : -11) + lift))
        guard !sub.isEmpty else { return }
        var line = sub
        var small = g; small.opacity = 0
        while line.count > 8, text(small, line, 12.5, .medium, .white, at: .zero).width > room { line = String(line.dropLast(2)).trimmingCharacters(in: .whitespaces) + "…" }
        small.opacity = ramp(since, 0.4, 0.75) * (1 - up)
        text(small, line, 12.5, .medium, .white.opacity(0.62), at: CGPoint(x: x0, y: CGFloat(mid) + 15))
    }

    // MARK: Piezas de las escenas nuevas

    /// Recorta un texto con puntos suspensivos hasta que cabe.
    private func fit(_ g: GraphicsContext, _ s: String, _ size: CGFloat, _ weight: Font.Weight, room: CGFloat) -> String {
        var line = s
        var probe = g; probe.opacity = 0
        while line.count > 6, text(probe, line, size, weight, .white, at: .zero).width > room { line = String(line.dropLast(2)).trimmingCharacters(in: .whitespaces) + "…" }
        return line
    }
    /// Un fogonazo que cubre la isla un instante.
    private func blink(_ g: GraphicsContext, _ s: CGSize, _ after: Double, _ strength: Double) {
        if after >= 0 { g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white.opacity(strength * exp(-after * 10)))) }
    }
    private func rings(_ g: GraphicsContext, _ c: CGPoint, _ after: Double, from: CGFloat, reach: CGFloat, _ color: Color) {
        for k in 0..<2 {
            let a = ramp(after, Double(k) * 0.13, Double(k) * 0.13 + 0.72)
            if a > 0, a < 1 { g.stroke(round(c, from + reach * CGFloat(outCubic(a))), with: .color(color.opacity((1 - a) * 0.5)), lineWidth: CGFloat(2.4 * (1 - a) + 0.5)) }
        }
    }

    // MARK: Batería baja

    static let red = hex(0xFF5A52), rose = hex(0xFFC2BC), ember = hex(0xB3261E)
    private static let drop = 0.95      // cuando se queda sin fuerzas
    /// Dos latidos seguidos y una pausa, como un corazón.
    private func heart(_ x: Double) -> Double {
        guard x > 0 else { return 0 }
        let p = x.truncatingRemainder(dividingBy: 1.15)
        return max(exp(-pow((p - 0.08) / 0.07, 2)), 0.7 * exp(-pow((p - 0.36) / 0.085, 2))) * (1 - ramp(t, len - 0.9, len - 0.4))
    }
    private func baja(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.drop
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 2)
        let x0: CGFloat = 136, x1 = s.width - 26
        let beat = heart(after)
        // Empieza más llena de lo que está y se vacía hasta lo que queda de verdad.
        let from = min(1, level + 0.34), value = from + (level - from) * outCubic(ramp(after, 0.1, 1.6))

        g.fill(Path(CGRect(origin: .zero, size: s)), with: .radialGradient(Gradient(colors: [Self.red.opacity(0), Self.red.opacity(0.30 * beat)]),
               center: CGPoint(x: s.width / 2, y: mid), startRadius: 70, endRadius: s.width * 0.62))
        if after > 0 {
            let aura = min(1, after * 2.2) * (0.45 + 0.55 * beat)
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.red.opacity(0.34 * aura), Self.red.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
        }
        if after > 0 { rings(g, c, after, from: 24, reach: 64, Self.rose) }

        // Nox mira la batería y, cuando cae, se queda sin fuerzas: orejas abajo y un escalofrío.
        let sag = outCubic(ramp(after, 0, 0.5)), shiver = after >= 0 ? exp(-after * 5) : 0
        var pose = Pose()
        pose.face = after < 0.12 ? (t > 0.72 ? .alert : .idle) : .weak
        pose.look = after < 0 ? CGSize(width: 1, height: 0.1) : .zero
        pose.lid = after < 0 ? 1 : 1 - sin(ramp(after, 0, 0.24) * Double.pi)
        pose.droop = 22 * sag; pose.flap = -10 * sag + 1.2 * sin(wall * 1.3)
        pose.tilt = -5 * sag + 3 * shiver * sin(after * 44)
        pose.squash = 0.5 * sag + 0.25 * beat
        pose.breath = sin(wall * 1.2)
        let grow = outBack(ramp(t, 0.3, 0.66))
        nox(g, center: CGPoint(x: c.x + CGFloat(2.4 * shiver * sin(after * 61)), y: c.y + CGFloat(3 * sag)), height: 62, mood: pose.face, scale: grow, flash: 0.34 * beat, tint: Self.red, pose: pose)

        // Las ascuas que se le caen a la barra mientras se vacía.
        let bar = CGRect(x: x0, y: nh + 73, width: x1 - x0, height: 5)
        if after > 0.1, after < 2.6 {
            var sp = g; sp.blendMode = .plusLighter
            for i in 0..<18 {
                let born = 0.1 + 1.5 * Double(i) / 18, age = after - born, life = 0.5 + 0.4 * rnd(i, 4)
                if age < 0 || age > life { continue }
                let at = from + (level - from) * outCubic(ramp(born, 0.1, 1.6))
                let x = bar.minX + bar.width * CGFloat(at) + CGFloat((rnd(i, 2) - 0.3) * 26 * age), y = bar.midY - CGFloat(18 * rnd(i, 3) * age) + CGFloat(46 * age * age)
                let k = 1 - age / life
                sp.fill(round(CGPoint(x: x, y: y), CGFloat(1 + 1.5 * k)), with: .color((i % 3 == 0 ? Self.rose : Self.red).opacity(k)))
            }
        }
        blink(g, s, after, 0.22)

        // Los datos.
        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        let cell = CGRect(x: x0 + slide, y: nh + 13.5, width: 16, height: 9)
        tx.stroke(Path(roundedRect: cell, cornerRadius: 2.6), with: .color(.white.opacity(0.62)), lineWidth: 1.2)
        tx.fill(Path(roundedRect: CGRect(x: cell.maxX + 1.4, y: cell.midY - 2, width: 1.8, height: 4), cornerRadius: 0.9), with: .color(.white.opacity(0.62)))
        tx.fill(Path(roundedRect: CGRect(x: cell.minX + 2, y: cell.minY + 2, width: 3.4, height: cell.height - 4), cornerRadius: 1), with: .color(Self.red.opacity(0.55 + 0.45 * beat)))
        text(tx, label, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 23 + slide, y: nh + 18))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if !sub.isEmpty { text(late, sub, 11.5, .medium, .white.opacity(0.46), at: CGPoint(x: x1, y: nh + 18), anchor: .trailing) }
        var ask = g; ask.opacity = ramp(after, 1.5, 1.85) * (0.6 + 0.4 * beat)
        text(ask, note, 12.5, .semibold, Self.rose, at: CGPoint(x: x1, y: nh + 50), anchor: .trailing)
        let pop = 1 + 0.05 * beat
        var num = tx
        num.translateBy(x: x0 + slide, y: nh + 47); num.scaleBy(x: CGFloat(pop), y: CGFloat(pop))
        let w = text(num, "\(Int((value * 100).rounded()))", 40, .heavy, .white, at: .zero).width
        text(num, "%", 19, .bold, Self.red, at: CGPoint(x: w + 3, y: 5))

        tx.fill(Path(roundedRect: bar, cornerRadius: 2.5), with: .color(.white.opacity(0.12)))
        let full = CGRect(x: bar.minX, y: bar.minY, width: max(5, bar.width * CGFloat(value)), height: bar.height)
        tx.fill(Path(roundedRect: full, cornerRadius: 2.5), with: .linearGradient(Gradient(colors: [Self.ember, Self.red, Self.rose]), startPoint: CGPoint(x: bar.minX, y: 0), endPoint: CGPoint(x: full.maxX, y: 0)))
        let head = CGPoint(x: full.maxX, y: bar.midY), hr = CGFloat(9 + 5 * beat)
        tx.fill(round(head, hr), with: .radialGradient(Gradient(colors: [Self.rose.opacity(0.8), Self.red.opacity(0)]), center: head, startRadius: 0, endRadius: hr))
    }

    // MARK: Auriculares

    static let cyan = hex(0x55C4E8), ice = hex(0xCDF3FF), sea = hex(0x1F7FA6)
    private static let wear = 0.92        // cuando se los pone
    private static let tempo = 0.5      // segundos por golpe
    /// Sube de golpe en cada tiempo y se apaga hasta el siguiente.
    private func pulse(_ after: Double) -> Double { after < 0 ? 0 : exp(-5 * (after / Self.tempo).truncatingRemainder(dividingBy: 1)) }
    private func audio(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.wear
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let hit = pulse(after), phase = max(0, after) / Self.tempo * Double.pi

        if after > 0 {
            let aura = min(1, after * 2.4) * (0.6 + 0.4 * hit)
            g.fill(round(c, 74), with: .radialGradient(Gradient(colors: [Self.cyan.opacity(0.34 * aura), Self.cyan.opacity(0)]), center: c, startRadius: 6, endRadius: 72))
            // Las ondas del sonido: una por golpe, a los dos lados.
            let beatNow = Int(after / Self.tempo)
            for n in max(0, beatNow - 2)...beatNow {
                let a = (after - Double(n) * Self.tempo) / 1.15
                if a <= 0 || a >= 1 { continue }
                let r = 36 + 25 * CGFloat(outCubic(a))
                for side in [0.0, 180.0] {
                    var arc = Path()
                    arc.addArc(center: c, radius: r, startAngle: .degrees(side - 30), endAngle: .degrees(side + 30), clockwise: false)
                    g.stroke(arc, with: .color(Self.ice.opacity((1 - a) * 0.6)), style: StrokeStyle(lineWidth: CGFloat(2.4 * (1 - a) + 0.6), lineCap: .round))
                }
            }
            rings(g, c, after, from: 24, reach: 70, Self.ice)
        }

        // Nox los ve venir, le caen encima y se pone a bailar al compás.
        var pose = Pose()
        pose.face = after < 0 ? .idle : .dance
        pose.look = after < 0 ? CGSize(width: 0, height: -1) : .zero
        pose.lid = after < 0 ? 1 : 1 - sin(ramp(after, 0, 0.2) * Double.pi)
        pose.hop = after < 0 ? 0 : -4.5 * abs(sin(phase))
        pose.tilt = after < 0 ? 0 : 6.5 * sin(phase) * min(1, after * 3)
        pose.flap = after < 0 ? 0 : 15 * sin(phase * 2) * min(1, after * 3)
        pose.squash = after >= 0 && after < 0.26 ? 0.95 * sin(after / 0.26 * Double.pi) : 0.22 * hit
        pose.breath = sin(wall * 2.4)
        let grow = outBack(ramp(t, 0.3, 0.66)), h: CGFloat = 62
        var art = self
        if after >= 0 { art.outfit = outfit == "none" || outfit.isEmpty ? "cascos" : outfit + ",cascos" }
        art.nox(g, center: c, height: h, mood: pose.face, scale: grow, flash: after >= 0 ? 0.8 * exp(-after * 7) : 0, tint: Self.ice, pose: pose)
        // Mientras caen, los cascos se dibujan aparte, en el mismo sitio donde luego los lleva puestos.
        let fall = ramp(t, 0.5, Self.wear)
        if after < 0, fall > 0 {
            let k = h / 110, ox = c.x - 60 * k, oy = c.y - h / 2 - CGFloat(64 * (1 - fall * fall))
            var d = g; d.opacity = min(1, fall * 4)
            d.translateBy(x: ox, y: oy); d.scaleBy(x: k, y: k)
            let band = svg("M16 62C14 10 106 10 104 62")
            var soft = d; soft.addFilter(.blur(radius: 5))
            soft.stroke(band, with: .color(Self.cyan.opacity(0.7)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            d.stroke(band, with: .color(hex(0x6E6D7A)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            for x in [8.0, 98.0] { d.fill(Path(roundedRect: CGRect(x: x, y: 54, width: 14, height: 26), cornerRadius: 6), with: .color(Self.cyan)) }
        }
        blink(g, s, after, 0.24)

        // Lo que se ha conectado.
        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        var icon = tx; icon.translateBy(x: x0 + slide, y: nh + 11.5)
        var arch = Path(); arch.addArc(center: CGPoint(x: 7.5, y: 8), radius: 6.2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        icon.stroke(arch, with: .color(.white.opacity(0.62)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        for x in [0.0, 11.4] { icon.fill(Path(roundedRect: CGRect(x: x, y: 7, width: 3.6, height: 6.4), cornerRadius: 1.6), with: .color(Self.cyan)) }
        text(tx, sub, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 22 + slide, y: nh + 18))
        text(tx, fit(g, label, 21, .heavy, room: x1 - x0), 21, .heavy, .white, at: CGPoint(x: x0 + slide, y: nh + 43))

        // El ecualizador: barras que crecen desde el centro y siguen el compás.
        let step: CGFloat = 7, count = Int((x1 - x0) / step), cy = nh + 73.5
        for i in 0..<max(1, count) {
            let show = ramp(after, 0.2 + Double(i) * 0.018, 0.5 + Double(i) * 0.018)
            if show <= 0 { continue }
            let f = Double(i) / Double(max(1, count - 1))
            let wob = 0.5 + 0.5 * sin(t * 9.1 + Double(i) * 1.9 + 4 * rnd(i, 9)), slow = 0.5 + 0.5 * sin(t * 3.4 - Double(i) * 0.53 + 1.1), dome = 0.72 + 0.28 * sin(f * Double.pi)
            let loud = show * (0.16 + 0.84 * (0.62 * wob + 0.38 * slow) * dome * (0.5 + 0.5 * hit)) * (1 - ramp(t, len - 0.8, len - 0.4) * 0.85)
            let hh = CGFloat(3 + 21 * loud)
            let r = CGRect(x: x0 + CGFloat(i) * step, y: cy - hh / 2, width: 4, height: hh)
            g.fill(Path(roundedRect: r, cornerRadius: 2), with: .linearGradient(Gradient(colors: [Self.ice, Self.cyan, Self.sea]), startPoint: CGPoint(x: 0, y: cy - 11), endPoint: CGPoint(x: 0, y: cy + 11)))
        }
    }

    // MARK: Un agente ha terminado

    private static let win = 0.9        // cuando lo celebra
    private static let paper = [hex(0x30E57E), hex(0xB6FFD6), hex(0xFFD166), hex(0xFF7AA2), hex(0x6BB8FF), Color.white]
    private func hecho(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.win
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let badge = CGPoint(x: x1 - 17, y: mid - 1), br: CGFloat = 16

        if after > 0 {
            let aura = min(1, after * 2.2) * (0.8 + 0.2 * sin(t * 3.1))
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.green.opacity(0.34 * aura), Self.green.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
            rings(g, c, after, from: 24, reach: 100, Self.mint)
        }

        // Dos saltos de alegría: uno grande y otro de propina.
        let j1 = ramp(after, 0, 0.44), j2 = ramp(after, 0.5, 0.86), air = after < 0 ? 0 : sin(j1 * Double.pi) + 0.55 * sin(j2 * Double.pi)
        var pose = Pose()
        pose.face = after < 0 ? .think : .happy
        pose.look = after < 0 ? CGSize(width: 0.8, height: 0.3) : .zero
        pose.lid = after < 0 ? 1 : 1 - sin(ramp(after, 0, 0.18) * Double.pi)
        pose.flap = after < 0 ? 2 * sin(wall * 2) : 30 * sin(t * 24) * min(1, air * 1.6) + 8 * sin(t * 6) * ramp(after, 0.9, 1.3)
        pose.tilt = after < 0 ? 0 : 6 * sin(after * 9) * exp(-after * 1.3)
        pose.squash = after < 0 ? 0 : 0.8 * (exp(-pow((after - 0.46) / 0.07, 2)) + 0.6 * exp(-pow((after - 0.88) / 0.07, 2)))
        pose.breath = sin(wall * 2.4)
        let grow = outBack(ramp(t, 0.3, 0.66))
        nox(g, center: CGPoint(x: c.x, y: c.y - CGFloat(15 * air)), height: 62, mood: pose.face, scale: grow, flash: after >= 0 ? 0.7 * exp(-after * 7) : 0, pose: pose)

        // El confeti: un puñado sale de detrás de él y el resto llueve por toda la isla, dando vueltas.
        if after > 0, after < 3.4 {
            for i in 0..<60 {
                let burst = i < 24
                let born = burst ? 0 : 0.05 + 1.1 * rnd(i, 7), age = after - born, life = burst ? 1.1 + 0.8 * rnd(i, 3) : 2.2
                if age <= 0 || age >= life { continue }
                var x = 0.0, y = 0.0
                if burst {
                    let ang = -Double.pi * (0.08 + 0.84 * rnd(i, 1)), speed = 70 + 170 * rnd(i, 2), drag = (1 - exp(-2.6 * age)) / 2.6
                    x = Double(c.x) + cos(ang) * speed * drag; y = Double(c.y) - 12 + sin(ang) * speed * drag + 70 * age * age
                } else {
                    x = Double(s.width) * (0.04 + 0.92 * rnd(i, 1)) + 10 * sin(age * 3.4 + Double(i)); y = -6 + (44 + 40 * rnd(i, 2)) * age
                }
                let spin = age * (5 + 9 * rnd(i, 5)) + Double(i), k = min(1, (life - age) * 2.2) * (burst ? 1 : 0.85)
                var p = g
                p.translateBy(x: CGFloat(x), y: CGFloat(y)); p.rotate(by: .radians(spin)); p.scaleBy(x: 1, y: CGFloat(0.25 + 0.75 * abs(cos(spin * 1.7))))
                let w = CGFloat(4 + 3 * rnd(i, 6))
                p.fill(Path(roundedRect: CGRect(x: -w / 2, y: -1.6, width: w, height: 3.2), cornerRadius: 0.8), with: .color(Self.paper[i % Self.paper.count].opacity(k)))
            }
        }
        blink(g, s, after, 0.2)

        // La insignia: el círculo crece, el visto se dibuja solo y suelta un destello.
        let seal = outBack(ramp(after, 0.08, 0.42))
        if seal > 0 {
            let shine = ramp(after, 0.34, 1.0)
            if shine > 0, shine < 1 { g.stroke(round(badge, br + 26 * CGFloat(outCubic(shine))), with: .color(Self.mint.opacity((1 - shine) * 0.6)), lineWidth: CGFloat(2.2 * (1 - shine) + 0.4)) }
            g.fill(round(badge, 34), with: .radialGradient(Gradient(colors: [Self.green.opacity(0.36 * min(1, seal)), Self.green.opacity(0)]), center: badge, startRadius: 8, endRadius: 34))
            var b = g; b.translateBy(x: badge.x, y: badge.y); b.scaleBy(x: CGFloat(seal), y: CGFloat(seal))
            b.fill(round(.zero, br), with: .linearGradient(Gradient(colors: [Self.mint, Self.green, Self.deep]), startPoint: CGPoint(x: -br, y: -br), endPoint: CGPoint(x: br, y: br)))
            var tick = Path(); tick.move(to: CGPoint(x: -7, y: 0.5)); tick.addLine(to: CGPoint(x: -2.2, y: 5.4)); tick.addLine(to: CGPoint(x: 7.4, y: -5.2))
            b.stroke(tick.trimmedPath(from: 0, to: ramp(after, 0.3, 0.56)), with: .color(Self.ink), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
            for (i, q) in [(-24.0, -14.0, 3.4), (22.0, -19.0, 2.8), (25.0, 15.0, 3.0), (-21.0, 18.0, 2.4)].enumerated() {
                let tw = sin((t * 1.5 + Double(i) * 0.29).truncatingRemainder(dividingBy: 1) * Double.pi) * ramp(after, 0.5, 0.8)
                g.fill(star(CGPoint(x: badge.x + CGFloat(q.0), y: badge.y + CGFloat(q.1)), CGFloat(q.2) * CGFloat(0.4 + 0.6 * tw)), with: .color(Self.mint.opacity(0.9 * tw)))
            }
        }

        // Quién ha terminado y qué dice.
        let a1 = ramp(after, 0.12, 0.42), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        tx.fill(round(CGPoint(x: x0 + 4 + slide, y: nh + 18), 3.6), with: .color(Self.green))
        text(tx, fit(g, note, 12.5, .semibold, room: x1 - x0 - 14 - (plus + minus > 0 ? 84 : 0)), 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 14 + slide, y: nh + 18))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if plus + minus > 0 {
            let w = text(late, "−\(minus)", 11.5, .semibold, hex(0xFF8A80), at: CGPoint(x: x1, y: nh + 18), anchor: .trailing).width
            text(late, "+\(plus)", 11.5, .semibold, Self.green, at: CGPoint(x: x1 - w - 6, y: nh + 18), anchor: .trailing)
        }
        let room = badge.x - br - 14 - x0
        text(tx, fit(g, label, 21, .heavy, room: room), 21, .heavy, .white, at: CGPoint(x: x0 + slide, y: mid + (sub.isEmpty ? 4 : -1)))
        if !sub.isEmpty { text(late, fit(g, sub, 12.5, .medium, room: x1 - x0), 12.5, .medium, .white.opacity(0.62), at: CGPoint(x: x0, y: mid + 26)) }
    }

    // MARK: Recordatorio

    static let gold = hex(0xFFD27A), cream = hex(0xFFF3D1), amber = hex(0xD98A1F)
    private static let ding = 0.9       // la primera campanada
    private func aviso(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.ding
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let bell = CGPoint(x: x1 - 19, y: mid - 2)
        // Suena a ráfagas: un toque fuerte que se va apagando, y otra vez.
        let beat = after < 0 ? 0 : after.truncatingRemainder(dividingBy: 1.25)
        let loud = after < 0 ? 0 : exp(-beat * 3.0) * (1 - ramp(t, len - 0.9, len - 0.4))
        let swing = 30 * loud * sin(beat * 24)

        if after > 0 {
            let aura = min(1, after * 2.2) * (0.6 + 0.4 * loud)
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.gold.opacity(0.32 * aura), Self.gold.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
            rings(g, c, after, from: 24, reach: 66, Self.cream)
        }
        var pose = Pose()
        pose.face = after < 0 ? .idle : after < 0.55 ? .alert : .happy
        pose.look = after < 0 ? CGSize(width: 1, height: -0.1) : CGSize(width: 0.5 * loud, height: 0)
        pose.hop = -5 * loud * abs(sin(beat * 12))
        pose.tilt = 4.5 * loud * sin(beat * 24)
        pose.flap = 16 * loud * sin(beat * 24)
        pose.tall = 1 + 0.12 * loud
        pose.squash = after >= 0 && after < 0.22 ? 0.8 * sin(after / 0.22 * Double.pi) : 0
        pose.breath = sin(wall * 2.4)
        nox(g, center: c, height: 62, mood: pose.face, scale: outBack(ramp(t, 0.3, 0.66)), flash: after >= 0 ? 0.6 * exp(-after * 7) : 0, tint: Self.cream, pose: pose)
        blink(g, s, after, 0.18)

        // La campana: aparece y se balancea colgada de su asa, con el badajo yéndose al otro lado.
        let pop = outBack(ramp(t, 0.5, 0.86))
        if pop > 0 {
            g.fill(round(bell, 36), with: .radialGradient(Gradient(colors: [Self.gold.opacity(0.18 + 0.3 * loud), Self.gold.opacity(0)]), center: bell, startRadius: 6, endRadius: 36))
            for k in 0..<2 where loud > 0.05 {
                let r = CGFloat(25 + 7 * k)
                for side in [0.0, 180.0] {
                    var arc = Path(); arc.addArc(center: CGPoint(x: bell.x, y: bell.y + 3), radius: r, startAngle: .degrees(side - 28), endAngle: .degrees(side + 28), clockwise: false)
                    g.stroke(arc, with: .color(Self.cream.opacity(0.8 * loud * (k == 0 ? 1 : 0.6))), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
            var b = g
            b.translateBy(x: bell.x, y: bell.y - 15); b.rotate(by: .degrees(swing)); b.scaleBy(x: CGFloat(pop), y: CGFloat(pop))
            var dome = Path()
            dome.move(to: CGPoint(x: -13, y: 25)); dome.addQuadCurve(to: CGPoint(x: -9, y: 12), control: CGPoint(x: -9.5, y: 21))
            dome.addCurve(to: CGPoint(x: 9, y: 12), control1: CGPoint(x: -9, y: -4), control2: CGPoint(x: 9, y: -4))
            dome.addQuadCurve(to: CGPoint(x: 13, y: 25), control: CGPoint(x: 9.5, y: 21)); dome.closeSubpath()
            b.fill(round(CGPoint(x: CGFloat(-swing * 0.14), y: 28.5), 3.4), with: .color(Self.amber))
            b.fill(dome, with: .linearGradient(Gradient(colors: [Self.cream, Self.gold, Self.amber]), startPoint: CGPoint(x: -10, y: 0), endPoint: CGPoint(x: 12, y: 26)))
            var handle = Path(); handle.addArc(center: .zero, radius: 3, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            b.stroke(handle, with: .color(Self.gold), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            b.fill(Path(roundedRect: CGRect(x: -14.5, y: 23.5, width: 29, height: 3.6), cornerRadius: 1.8), with: .color(Self.cream))
        }

        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        tx.fill(round(CGPoint(x: x0 + 4 + slide, y: nh + 18), 3.6), with: .color(Self.gold))
        text(tx, note, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 14 + slide, y: nh + 18))
        let room = bell.x - 34 - x0
        text(tx, fit(g, label, 19, .heavy, room: room), 19, .heavy, .white, at: CGPoint(x: x0 + slide, y: mid + (sub.isEmpty ? 5 : 0)))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if !sub.isEmpty { text(late, fit(g, sub, 12.5, .medium, room: room), 12.5, .medium, .white.opacity(0.62), at: CGPoint(x: x0, y: mid + 25)) }
    }

    // MARK: Una pantalla que se conecta

    static let sky = hex(0x7C9CFF), mist = hex(0xD5DEFF), navy = hex(0x3D55C9)
    private static let lit = 0.9        // cuando se enciende
    private func pantalla(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.lit
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let m = CGRect(x: x1 - 48, y: mid - 23, width: 48, height: 31)

        if after > 0 {
            let aura = min(1, after * 2.2) * (0.8 + 0.2 * sin(t * 3.1))
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.sky.opacity(0.32 * aura), Self.sky.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
            rings(g, c, after, from: 24, reach: 66, Self.mist)
        }
        // Nox mira cómo se dibuja la pantalla y, cuando se enciende, la saluda con el ala.
        let wave = ramp(after, 0.12, 0.4) * (1 - ramp(after, 1.7, 2.1))
        var pose = Pose()
        pose.face = after < 0 ? .idle : .happy
        pose.look = CGSize(width: after < 0 ? 1 : 0.7 * (1 - ramp(after, 1.8, 2.3)), height: 0)
        pose.flap = 30 * sin(t * 15.5) * wave + 3 * sin(wall * 2)
        pose.tilt = 6 * sin(t * 7.75) * wave
        pose.squash = after >= 0 && after < 0.24 ? 0.8 * sin(after / 0.24 * Double.pi) : 0
        pose.breath = sin(wall * 2.4)
        nox(g, center: c, height: 62, mood: pose.face, scale: outBack(ramp(t, 0.3, 0.66)), flash: after >= 0 ? 0.5 * exp(-after * 7) : 0, tint: Self.mist, pose: pose)
        blink(g, s, after, 0.16)

        // El monitor: primero el contorno y el pie, a trazos; luego se enciende, con un Nox pequeño dentro.
        let draw = ramp(t, 0.42, 0.88), on = outCubic(ramp(after, 0, 0.45))
        if draw > 0 {
            let center = CGPoint(x: m.midX, y: m.midY)
            g.fill(round(center, 42), with: .radialGradient(Gradient(colors: [Self.sky.opacity(0.34 * on), Self.sky.opacity(0)]), center: center, startRadius: 8, endRadius: 42))
            let frame = Path(roundedRect: m, cornerRadius: 5.5)
            if on > 0 {
                let glass = Path(roundedRect: m.insetBy(dx: 2.6, dy: 2.6), cornerRadius: 3.2)
                var scr = g; scr.opacity = on
                scr.fill(glass, with: .linearGradient(Gradient(colors: [Self.navy, Self.sky, Self.mist]), startPoint: CGPoint(x: m.minX, y: m.maxY), endPoint: CGPoint(x: m.maxX, y: m.minY)))
                var inside = scr; inside.clip(to: glass)
                let sx = m.minX - 30 + CGFloat((after * 0.6).truncatingRemainder(dividingBy: 1)) * (m.width + 60)
                var shine = Path(); shine.move(to: CGPoint(x: sx, y: m.maxY)); shine.addLine(to: CGPoint(x: sx + 12, y: m.maxY)); shine.addLine(to: CGPoint(x: sx + 26, y: m.minY)); shine.addLine(to: CGPoint(x: sx + 14, y: m.minY)); shine.closeSubpath()
                inside.fill(shine, with: .color(.white.opacity(0.3)))
                nox(inside, center: CGPoint(x: m.midX, y: m.midY + 2 + CGFloat(1 - on) * 14), height: 19, mood: .happy)
            }
            g.stroke(frame.trimmedPath(from: 0, to: draw), with: .color(Self.mist), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            var stand = Path()
            stand.move(to: CGPoint(x: m.midX, y: m.maxY + 1)); stand.addLine(to: CGPoint(x: m.midX, y: m.maxY + 6))
            stand.move(to: CGPoint(x: m.midX - 9, y: m.maxY + 7)); stand.addLine(to: CGPoint(x: m.midX + 9, y: m.maxY + 7))
            g.stroke(stand.trimmedPath(from: 0, to: ramp(t, 0.7, 0.9)), with: .color(Self.mist), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            for (i, q) in [(-33.0, -20.0, 3.2), (31.0, -24.0, 2.6), (34.0, 16.0, 2.8)].enumerated() {
                let tw = sin((t * 1.5 + Double(i) * 0.31).truncatingRemainder(dividingBy: 1) * Double.pi) * ramp(after, 0.3, 0.6)
                g.fill(star(CGPoint(x: m.midX + CGFloat(q.0), y: m.midY + CGFloat(q.1)), CGFloat(q.2) * CGFloat(0.4 + 0.6 * tw)), with: .color(Self.mist.opacity(0.9 * tw)))
            }
        }

        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        tx.fill(round(CGPoint(x: x0 + 4 + slide, y: nh + 18), 3.6), with: .color(Self.sky))
        text(tx, note, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 14 + slide, y: nh + 18))
        let room = m.minX - 12 - x0
        text(tx, fit(g, label, 20, .heavy, room: room), 20, .heavy, .white, at: CGPoint(x: x0 + slide, y: mid + (sub.isEmpty ? 5 : 0)))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if !sub.isEmpty { text(late, fit(g, sub, 12.5, .medium, room: x1 - x0), 12.5, .medium, .white.opacity(0.62), at: CGPoint(x: x0, y: mid + 25)) }
    }

    // MARK: Una descarga que termina

    static let azure = hex(0x5B95FF), pale = hex(0xD3E2FF), cobalt = hex(0x2A56C6)
    private static let thud = 0.92      // cuando cae el archivo
    private func descarga(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.thud
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let spot = CGPoint(x: x1 - 19, y: mid - 2)

        if after > 0 {
            let aura = min(1, after * 2.2) * (0.8 + 0.2 * sin(t * 3.1))
            g.fill(round(c, 72), with: .radialGradient(Gradient(colors: [Self.azure.opacity(0.32 * aura), Self.azure.opacity(0)]), center: c, startRadius: 6, endRadius: 70))
        }
        // Nox lo ve venir desde arriba y da un bote cuando aterriza.
        let fall = ramp(t, 0.5, Self.thud), hop = after < 0 ? 0 : sin(ramp(after, 0.05, 0.45) * Double.pi)
        var pose = Pose()
        pose.face = after < 0 ? (fall > 0 ? .alert : .idle) : .happy
        pose.look = after < 0 ? CGSize(width: 0.8, height: -0.8 + 0.9 * fall) : CGSize(width: 0.6 * (1 - ramp(after, 1.4, 1.9)), height: 0)
        pose.flap = after < 0 ? 0 : 28 * sin(t * 22) * hop + 6 * sin(t * 6) * ramp(after, 0.6, 1.0)
        pose.squash = after < 0 ? 0 : 0.8 * exp(-pow((after - 0.5) / 0.07, 2))
        pose.breath = sin(wall * 2.4)
        nox(g, center: CGPoint(x: c.x, y: c.y - CGFloat(11 * hop)), height: 62, mood: pose.face, scale: outBack(ramp(t, 0.3, 0.66)), pose: pose)

        // El archivo cae con su estela, bota y se queda; luego le sale el visto.
        if fall > 0 {
            let y = after < 0 ? spot.y - CGFloat(74 * (1 - fall * fall)) : spot.y - CGFloat(9 * exp(-after * 6) * abs(sin(after * 15)))
            if after < 0 {
                for k in 0..<3 {
                    var streak = Path(); let x = spot.x + CGFloat(k - 1) * 8
                    streak.move(to: CGPoint(x: x, y: y - 22)); streak.addLine(to: CGPoint(x: x, y: y - 22 - CGFloat(10 + 5 * (k % 2))))
                    g.stroke(streak, with: .color(Self.pale.opacity(0.5 * fall)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                }
            } else {
                g.fill(round(spot, 38), with: .radialGradient(Gradient(colors: [Self.azure.opacity(0.36 * min(1, after * 4)), Self.azure.opacity(0)]), center: spot, startRadius: 8, endRadius: 38))
                let puff = ramp(after, 0, 0.5)
                if puff < 1 {
                    for i in 0..<10 {
                        let side: CGFloat = i % 2 == 0 ? -1 : 1, reach = CGFloat(12 + 22 * rnd(i, 1)) * CGFloat(outCubic(puff))
                        g.fill(round(CGPoint(x: spot.x + side * (11 + reach), y: spot.y + 15 - CGFloat(14 * rnd(i, 2) * puff)), CGFloat(1 + 1.6 * (1 - puff))), with: .color(Self.pale.opacity(0.9 * (1 - puff))))
                    }
                }
            }
            var d = g; d.opacity = min(1, fall * 5)
            d.translateBy(x: spot.x, y: y); d.rotate(by: .degrees(after < 0 ? -8 * (1 - fall) : 3 * exp(-after * 5) * sin(after * 15)))
            var sheet = Path()
            sheet.move(to: CGPoint(x: -13, y: -17)); sheet.addLine(to: CGPoint(x: 5, y: -17)); sheet.addLine(to: CGPoint(x: 13, y: -9)); sheet.addLine(to: CGPoint(x: 13, y: 17)); sheet.addLine(to: CGPoint(x: -13, y: 17)); sheet.closeSubpath()
            let paper = Path(roundedRect: CGRect(x: -13, y: -17, width: 26, height: 34), cornerRadius: 3.5)
            var clipped = d; clipped.clip(to: paper)
            clipped.fill(sheet, with: .linearGradient(Gradient(colors: [.white, Self.pale]), startPoint: CGPoint(x: 0, y: -17), endPoint: CGPoint(x: 0, y: 17)))
            var fold = Path(); fold.move(to: CGPoint(x: 5, y: -17)); fold.addLine(to: CGPoint(x: 5, y: -9)); fold.addLine(to: CGPoint(x: 13, y: -9)); fold.closeSubpath()
            d.fill(fold, with: .color(Self.azure.opacity(0.55)))
            for k in 0..<2 { d.fill(Path(roundedRect: CGRect(x: -8, y: -6 + CGFloat(k) * 5, width: CGFloat(14 - k * 4), height: 2.2), cornerRadius: 1.1), with: .color(Self.cobalt.opacity(0.28))) }
            if let tag = watts, !tag.isEmpty {
                d.fill(Path(roundedRect: CGRect(x: -11, y: 5.5, width: 22, height: 9), cornerRadius: 2.6), with: .color(Self.azure))
                text(d, tag, 6.6, .heavy, .white, at: CGPoint(x: 0, y: 10), anchor: .center)
            }
            let ok = outBack(ramp(after, 0.3, 0.6))
            if ok > 0 {
                var k = g; k.translateBy(x: spot.x + 13, y: y + 15); k.scaleBy(x: CGFloat(ok), y: CGFloat(ok))
                k.fill(round(.zero, 8.5), with: .color(.black)); k.fill(round(.zero, 7), with: .linearGradient(Gradient(colors: [Self.mint, Self.green]), startPoint: CGPoint(x: -7, y: -7), endPoint: CGPoint(x: 7, y: 7)))
                var tick = Path(); tick.move(to: CGPoint(x: -3.2, y: 0.3)); tick.addLine(to: CGPoint(x: -0.9, y: 2.6)); tick.addLine(to: CGPoint(x: 3.4, y: -2.4))
                k.stroke(tick.trimmedPath(from: 0, to: ramp(after, 0.42, 0.62)), with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
            }
        }
        blink(g, s, after, 0.16)

        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        tx.fill(round(CGPoint(x: x0 + 4 + slide, y: nh + 18), 3.6), with: .color(Self.azure))
        text(tx, note, 12.5, .semibold, .white.opacity(0.68), at: CGPoint(x: x0 + 14 + slide, y: nh + 18))
        let room = spot.x - 30 - x0
        text(tx, fit(g, label, 19, .heavy, room: room), 19, .heavy, .white, at: CGPoint(x: x0 + slide, y: mid + (sub.isEmpty ? 5 : 0)))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if !sub.isEmpty { text(late, fit(g, sub, 12.5, .medium, room: room), 12.5, .medium, .white.opacity(0.62), at: CGPoint(x: x0, y: mid + 25)) }
    }

    // MARK: El final de la jornada

    static let dusk = hex(0xFF9F5A), peach = hex(0xFFD9A8)
    private static let bye = 0.9
    /// Un color entre dos, por componentes.
    private func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ k: Double) -> Color {
        Color(red: a.0 + (b.0 - a.0) * k, green: a.1 + (b.1 - a.1) * k, blue: a.2 + (b.2 - a.2) * k)
    }
    private func tarde(_ g: GraphicsContext, _ s: CGSize) {
        let after = t - Self.bye
        let mid = nh + (s.height - nh) / 2
        let c = CGPoint(x: 68, y: mid + 3)
        let x0: CGFloat = 136, x1 = s.width - 26
        let dark = inOut(ramp(t, 1.0, 3.8)), show = ramp(t, 0.35, 0.9)
        let ground = s.height - 15

        // El cielo, del atardecer a la noche. Arriba, junto al notch, sigue negro.
        let low = mix((1.0, 0.52, 0.27), (0.20, 0.15, 0.42), dark), high = mix((0.36, 0.20, 0.46), (0.07, 0.06, 0.17), dark)
        g.fill(Path(CGRect(x: 0, y: nh, width: s.width, height: s.height - nh)), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0), location: 0), .init(color: high.opacity(0.75 * show), location: 0.42), .init(color: low.opacity(0.82 * show), location: 1)]),
               startPoint: CGPoint(x: 0, y: nh), endPoint: CGPoint(x: 0, y: s.height)))
        // Las estrellas salen según oscurece.
        for i in 0..<12 {
            let p = CGPoint(x: 118 + CGFloat(rnd(i, 1)) * (s.width - 140), y: nh + 8 + CGFloat(rnd(i, 2)) * 44)
            let tw = (0.5 + 0.5 * sin(t * (2 + 2 * rnd(i, 3)) + Double(i))) * ramp(dark, 0.25 + 0.5 * rnd(i, 4), 0.6 + 0.4 * rnd(i, 4))
            if tw > 0.02 { g.fill(star(p, CGFloat(1.4 + 1.8 * rnd(i, 5)) * CGFloat(0.6 + 0.4 * tw)), with: .color(Color.white.opacity(0.85 * tw * show))) }
        }
        // El sol baja hasta esconderse detrás de las colinas.
        let sun = CGPoint(x: s.width - 40, y: nh + 30 + CGFloat(dark) * (ground - nh - 12)), sr: CGFloat = 13
        var sunny = g; sunny.opacity = show
        sunny.fill(round(sun, 46), with: .radialGradient(Gradient(colors: [Self.dusk.opacity(0.55 * (1 - 0.6 * dark)), Self.dusk.opacity(0)]), center: sun, startRadius: 6, endRadius: 46))
        sunny.fill(round(sun, sr), with: .linearGradient(Gradient(colors: [hex(0xFFE9A8), hex(0xFF9A4D)]), startPoint: CGPoint(x: sun.x, y: sun.y - sr), endPoint: CGPoint(x: sun.x, y: sun.y + sr)))
        var hills = Path()
        hills.move(to: CGPoint(x: 0, y: s.height)); hills.addLine(to: CGPoint(x: 0, y: ground + 4))
        hills.addQuadCurve(to: CGPoint(x: s.width * 0.5, y: ground + 3), control: CGPoint(x: s.width * 0.24, y: ground - 13))
        hills.addQuadCurve(to: CGPoint(x: s.width, y: ground - 1), control: CGPoint(x: s.width * 0.78, y: ground - 16))
        hills.addLine(to: CGPoint(x: s.width, y: s.height)); hills.closeSubpath()
        var land = g; land.opacity = show
        land.fill(hills, with: .color(mix((0.16, 0.10, 0.24), (0.04, 0.035, 0.10), dark)))

        // Nox se despide con el ala y, cuando ya es de noche, se le cierran los ojos.
        let wave = ramp(after, 0.1, 0.4) * (1 - ramp(after, 1.7, 2.1)), sleepy = ramp(t, 3.2, 3.9)
        var pose = Pose()
        pose.face = sleepy > 0.5 ? .sleep : .happy
        pose.lid = 1 - sin(ramp(t, 3.2, 3.9) * Double.pi) * 0.9
        pose.flap = 30 * sin(t * 15.5) * wave + 2 * sin(wall * 1.6)
        pose.tilt = 6 * sin(t * 7.75) * wave - 4 * sleepy
        pose.droop = 16 * sleepy
        pose.squash = after >= 0 && after < 0.24 ? 0.7 * sin(after / 0.24 * Double.pi) : 0
        pose.breath = sin(wall * (2.4 - 1.2 * sleepy))
        g.fill(round(c, 70), with: .radialGradient(Gradient(colors: [Self.dusk.opacity(0.28 * show * (1 - 0.5 * dark)), Self.dusk.opacity(0)]), center: c, startRadius: 6, endRadius: 68))
        nox(g, center: c, height: 62, mood: pose.face, scale: outBack(ramp(t, 0.3, 0.66)), pose: pose)

        let a1 = ramp(after, 0.1, 0.4), slide = CGFloat(1 - outCubic(a1)) * 12
        var tx = g; tx.opacity = a1
        tx.fill(round(CGPoint(x: x0 + 4 + slide, y: nh + 18), 3.6), with: .color(Self.dusk))
        text(tx, note, 12.5, .semibold, .white.opacity(0.74), at: CGPoint(x: x0 + 14 + slide, y: nh + 18))
        text(tx, fit(g, label, 21, .heavy, room: x1 - x0 - 30), 21, .heavy, .white, at: CGPoint(x: x0 + slide, y: mid + (sub.isEmpty ? 5 : 0)))
        var late = g; late.opacity = ramp(after, 0.4, 0.75)
        if !sub.isEmpty { text(late, fit(g, sub, 12.5, .medium, room: x1 - x0), 12.5, .medium, .white.opacity(0.78), at: CGPoint(x: x0, y: mid + 25)) }
    }

    // MARK: Líquido

    private func liquido(_ g: GraphicsContext, _ s: CGSize) {
        let r = ramp(t, 0.5, 2.0)
        let rise = outCubic(r) + 0.05 * sin(r * Double.pi)
        let top = s.height - CGFloat(level * rise) * 70          // la superficie en calma
        let amp = r <= 0 ? 0 : 1.6 + 4.4 * (1 - ramp(t, 0.5, 3.0))
        let now = t
        func surface(_ x: CGFloat, _ way: Double, _ k: Double) -> CGFloat {
            let a = sin(Double(x) / 46 * k + now * 3.0 * way), b = 0.45 * sin(Double(x) / 21 * k - now * 4.1 * way + 1.3)
            return top + CGFloat(amp * (a + b))
        }
        func water(_ way: Double, _ k: Double, lift: CGFloat, closed: Bool) -> Path {
            var p = Path(), x: CGFloat = -2
            p.move(to: CGPoint(x: x, y: surface(x, way, k) + lift))
            while x <= s.width + 2 { x += 3; p.addLine(to: CGPoint(x: x, y: surface(x, way, k) + lift)) }
            if closed { p.addLine(to: CGPoint(x: s.width + 2, y: s.height + 2)); p.addLine(to: CGPoint(x: -2, y: s.height + 2)); p.closeSubpath() }
            return p
        }
        let wet = level * rise > 0.004
        let front = water(1, 1, lift: 0, closed: true)
        let x1 = s.width - 26
        let count = "\(Int((level * 100 * outCubic(r)).rounded()))"
        let head = watts.map { "\(label) · \($0)" } ?? label
        func words(_ c: GraphicsContext, _ main: Color, _ soft: Color, _ accent: Color) {
            var d = c; d.opacity = ramp(now, 0.42, 0.8)
            text(d, head, 12.5, .semibold, soft, at: CGPoint(x: x1, y: nh + 17), anchor: .trailing)
            let pw = text(d, "%", 21, .bold, accent, at: CGPoint(x: x1, y: nh + 53), anchor: .trailing).width
            text(d, count, 42, .heavy, main, at: CGPoint(x: x1 - pw - 2, y: nh + 49), anchor: .trailing)
            if !sub.isEmpty { text(d, sub, 11.5, .medium, soft, at: CGPoint(x: x1, y: nh + 82), anchor: .trailing) }
        }

        if wet { g.fill(water(-0.8, 0.83, lift: -3.5, closed: true), with: .color(Self.deep.opacity(0.92))) }

        // Nox flota: sube con el nivel y se mece con la ola.
        let nx: CGFloat = 72, float = surface(nx, 1, 1)
        let slope = Double(surface(nx + 9, 1, 1) - surface(nx - 9, 1, 1)) / 18
        let mood: Mood = t < 0.56 ? .idle : r < 0.92 ? .alert : .happy
        nox(g, center: CGPoint(x: nx, y: min(float - 14, s.height - 26)), height: 50, mood: mood, scale: outBack(ramp(t, 0.26, 0.6)), angle: wet ? atan(slope) * 180 / Double.pi * 0.8 : 0)

        var above = g
        if wet { above.clip(to: front, options: .inverse) }
        words(above, .white, .white.opacity(0.6), Self.green)
        guard wet else { return }

        g.fill(front, with: .linearGradient(Gradient(colors: [Self.green.opacity(0.86), Self.deep.opacity(0.92)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: s.height)))
        var inside = g; inside.clip(to: front)
        for i in 0..<14 {
            let period = 1.5 + 1.4 * rnd(i, 1), phase = (t / period + rnd(i, 2)).truncatingRemainder(dividingBy: 1)
            let x = CGFloat(rnd(i, 3)) * s.width + CGFloat(sin(t * 2.2 + Double(i))) * 3
            let y = s.height + 4 - CGFloat(phase) * (s.height - top + 10)
            inside.stroke(round(CGPoint(x: x, y: y), 1.1 + 2.3 * CGFloat(rnd(i, 4))), with: .color(.white.opacity(0.4 * (1 - phase * 0.5))), lineWidth: 0.9)
        }
        g.stroke(water(1, 1, lift: 0.6, closed: false), with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
        // Rayitos que se escapan de la superficie: no es agua, es energía.
        for i in 0..<3 {
            let phase = (t / 1.25 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let x = 150 + CGFloat(i) * 42 + CGFloat(sin(t * 1.7 + Double(i) * 2)) * 4
            let y = surface(x, 1, 1) - 6 - CGFloat(phase) * 24
            boltIcon(g, at: CGPoint(x: x, y: y), height: 9, color: Self.mint.opacity(sin(phase * Double.pi) * 0.85 * ramp(r, 0.3, 0.6)))
        }
        words(inside, Self.ink, Self.ink.opacity(0.78), Self.ink)
    }

    // MARK: Aurora

    /// La luz que recorre el borde. Se pinta dos veces: fina por dentro y difuminada por fuera.
    private func halo(_ g: GraphicsContext, _ path: Path, width: CGFloat, dim: Bool) {
        let head = inOut(ramp(t, 0.42, 1.6)), lit = min(head, max(0.02, level))
        let line = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        if dim { g.stroke(path, with: .color(.white.opacity(0.1)), style: line) }
        g.stroke(path.trimmedPath(from: 0, to: lit), with: .color(Self.green.opacity(0.92)), style: line)
        let tail = 1 - ramp(t, 1.6, 1.9)
        if head > 0, tail > 0 {
            for k in 0..<12 {
                let b = head - 0.028 * Double(k), a = max(0, b - 0.028)
                if b <= 0 { break }
                let alpha = pow(1 - Double(k) / 12, 2) * tail
                g.stroke(path.trimmedPath(from: a, to: b), with: .color(Self.mint.opacity(alpha)), style: StrokeStyle(lineWidth: width * 1.5, lineCap: .butt))
            }
            if head > 0.012, let p = path.trimmedPath(from: 0, to: head).currentPoint { g.fill(round(p, min(7, width * 1.1)), with: .color((dim ? Color.white : Self.mint).opacity(tail))) }
        }
        // Después, un brillo suave sigue paseándose por lo que ya está encendido.
        if t > 1.85 {
            let pos = ((t - 1.85) / 1.25).truncatingRemainder(dividingBy: 1), at = pos * lit
            g.stroke(path.trimmedPath(from: max(0, at - 0.07), to: at), with: .color(Self.mint.opacity(sin(pos * Double.pi) * 0.9)), style: line)
        }
    }
    private func aurora(_ g: GraphicsContext, _ s: CGSize) {
        let mid = s.height / 2 + 1, h = min(30, nh - 2)
        nox(g, center: CGPoint(x: 15 + h * 0.61, y: mid), height: h, mood: t > 1.45 ? .happy : .idle, scale: outBack(ramp(t, 0.24, 0.6)))
        boltIcon(g, at: CGPoint(x: 15 + h * 1.22 + 9, y: mid), height: 12, color: Self.green.opacity(ramp(t, 0.5, 0.8) * (0.75 + 0.25 * sin(t * 6))))

        let value = level * outCubic(ramp(t, 0.55, 1.75))
        var d = g; d.opacity = ramp(t, 0.45, 0.8)
        let box = CGRect(x: s.width - 16 - 24, y: mid - 5.5, width: 22, height: 11)
        d.stroke(Path(roundedRect: box, cornerRadius: 3.2), with: .color(.white.opacity(0.5)), lineWidth: 1)
        d.fill(Path(roundedRect: CGRect(x: box.maxX + 1.5, y: mid - 2, width: 1.6, height: 4), cornerRadius: 0.8), with: .color(.white.opacity(0.5)))
        d.fill(Path(roundedRect: CGRect(x: box.minX + 1.8, y: box.minY + 1.8, width: max(2, (box.width - 3.6) * CGFloat(value)), height: box.height - 3.6), cornerRadius: 1.6), with: .color(Self.green))
        text(d, "\(Int((value * 100).rounded())) %", 13.5, .semibold, Self.mint, at: CGPoint(x: box.minX - 7, y: mid), anchor: .trailing)
        halo(g, edge(s), width: 3, dim: true)
    }

    // MARK: La luz que se derrama fuera de la isla

    func glow(_ g0: GraphicsContext, _ full: CGSize, island s: CGSize) {
        let gone = ramp(t, 0.3, 0.5) * (1 - ramp(t, len - 0.5, len - 0.12))
        guard gone > 0 else { return }
        var g = g0
        g.translateBy(x: (full.width - s.width) / 2, y: 0); g.opacity = gone
        let path = edge(s)
        if style == "aurora" {
            var wide = g; wide.addFilter(.blur(radius: 15))
            halo(wide, path, width: 14, dim: false)
            var near = g; near.addFilter(.blur(radius: 4.5))
            halo(near, path, width: 5, dim: false)
            return
        }
        var power = 0.0, far = Self.green, close = Self.mint
        if style == "liquido" { let r = ramp(t, 0.5, 2.0); power = 0.62 * outCubic(r) * (0.9 + 0.1 * sin(t * 2.4)) }
        else if style == "hola" { let since = t - Self.land; far = warm; close = warm; power = since < 0 ? 0 : min(1, 0.7 * exp(-since * 3) + 0.34 * min(1, since * 2)) }
        else if style == "baja" { let after = t - Self.drop; far = Self.red; close = Self.rose; power = after < 0 ? 0 : min(1, 0.6 * exp(-after * 3) + 0.2 + 0.7 * heart(after)) }
        else if style == "aviso" { let after = t - Self.ding; far = Self.gold; close = Self.cream; power = after < 0 ? 0 : min(1, 0.25 + 0.65 * exp(-after.truncatingRemainder(dividingBy: 1.25) * 3)) }
        else if style == "pantalla" { let after = t - Self.lit; far = Self.sky; close = Self.mist; power = after < 0 ? 0 : min(1, 0.7 * exp(-after * 3) + 0.36) }
        else if style == "descarga" { let after = t - Self.thud; far = Self.azure; close = Self.pale; power = after < 0 ? 0 : min(1, 0.7 * exp(-after * 3) + 0.36) }
        else if style == "tarde" { far = Self.dusk; close = Self.peach; power = 0.55 * ramp(t, 0.5, 1.0) * (1 - 0.7 * inOut(ramp(t, 1.0, 3.8))) }
        else if style == "audio" { let after = t - Self.wear; far = Self.cyan; close = Self.ice; power = after < 0 ? 0 : min(1, 0.6 * exp(-after * 3) + 0.3 + 0.3 * pulse(after)) }
        else { let after = t - Self.hit; power = after < 0 ? 0 : min(1, 1.0 * exp(-after * 3.2) + 0.46 * ramp(after, 0.1, 1.5)) }
        guard power > 0 else { return }
        let below = path.trimmedPath(from: 0.1, to: 0.9)
        var wide = g; wide.addFilter(.blur(radius: 18))
        wide.stroke(below, with: .color(far.opacity(0.8 * power)), style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round))
        var near = g; near.addFilter(.blur(radius: 5))
        near.stroke(below, with: .color(close.opacity(0.7 * power)), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
    }
}

extension Charge {
    @MainActor var art: ChargeArt {
        let app = NoxApp.shared
        var label = L("Cargando"), line = sub, outfit = app.save.outfit
        switch style {
        case "hola", "hecho", "audio", "aviso", "pantalla", "descarga", "tarde": label = hello.title; line = hello.line
        case "baja": label = L("Batería baja"); line = minutes.map { $0 > 0 ? L("Quedan unos \(Self.span($0))") : "" } ?? ""
        default: break
        }
        // Los cascos van en las orejas: lo que llevara ahí se lo quita mientras dura.
        if style == "audio" { let rest = outfit.split(separator: ",").filter { Outfit.find(String($0))?.place != .ears && $0 != "none" }; outfit = rest.isEmpty ? "none" : rest.joined(separator: ",") }
        var a = ChargeArt(style: style, level: level, label: label, sub: line, watts: style == "descarga" ? tag : watts.map { "\($0) W" }, nh: app.notch.height, radius: radius,
                          skin: .find(app.save.skin), outfit: outfit, stage: app.save.stage, emblem: app.save.emblem, hour: hello.hour)
        a.note = note; a.plus = plus; a.minus = minus
        return a
    }
}

struct ChargeView: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var charge = Charge.shared
    var body: some View {
        let base = charge.art, began = charge.started
        TimelineView(.animation) { time in
            Canvas { g, size in
                var art = base
                art.t = time.date.timeIntervalSince(began); art.wall = time.date.timeIntervalSinceReferenceDate
                art.draw(g, size)
            }
        }
        .contentShape(Rectangle()).tap { charge.tapped() }
        .accessibilityElement(children: .ignore).accessibilityLabel(["rayo", "liquido", "aurora", "baja"].contains(charge.style) ? "\(base.label), \(Int(charge.level * 100)) %" : charge.style == "hecho" ? "\(base.label): \(L("Terminado")). \(base.sub)" : "\(base.label). \(base.sub)")
    }
}

/// Va detrás de la isla y ocupa toda la ventana: lo que asoma por fuera es el resplandor.
struct ChargeGlow: View {
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var charge = Charge.shared
    var body: some View {
        if charge.on, Island.shared.stage == .charge {
            let base = charge.art, began = charge.started, island = charge.size(app.notch)
            TimelineView(.animation) { time in
                Canvas { g, size in
                    var art = base
                    art.t = time.date.timeIntervalSince(began)
                    art.glow(g, size, island: island)
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

// MARK: Muestra grabada (--chargefilm). Solo para desarrollo.

/// Un escritorio de mentira con su barra de menús y su notch, ampliado para que se vea bien.
struct ChargeStage: View {
    static let size = CGSize(width: 1080, height: 500)
    var size = ChargeStage.size
    @ObservedObject var c = TourCaption.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let n = app.notch, k = size.width / 1080
        ZStack(alignment: .top) {
            LinearGradient(colors: [hex(0x1B2444), hex(0x4A3F7A), hex(0x94608F)], startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack(alignment: .top) {
                HStack(spacing: 16) {
                    Image(systemName: "apple.logo").font(.system(size: 14))
                    Text(verbatim: "Finder").fontWeight(.semibold); Text(verbatim: "File"); Text(verbatim: "Edit"); Text(verbatim: "View")
                    Spacer()
                    Image(systemName: "wifi"); Image(systemName: "battery.75percent"); Text(verbatim: "9:41")
                }
                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.9)).padding(.horizontal, 18)
                .frame(height: n.height).background(Color.black.opacity(0.18))
                NotchShape(radius: 9, ear: 0).fill(.black).frame(width: n.width + NotchShape.ear * 2, height: n.height)
                IslandView().frame(width: Island.panelSize.width, height: Island.panelSize.height)
            }
            .frame(width: size.width / 1.5, height: (size.height - 60) / 1.5, alignment: .top).scaleEffect(1.5, anchor: .top)
            VStack(spacing: 5 * k) {
                Text(c.title).font(.system(size: 24 * k, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                Text(c.text).font(.system(size: 15 * k, weight: .medium)).foregroundStyle(.white.opacity(0.72))
            }
            .id(c.title).transition(.opacity).opacity(c.big ? 0 : 1)
            .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 26 * k)
            if c.big {
                VStack(spacing: 10 * k) {
                    NoxView(mood: .love, fps: 60, badge: false).frame(width: 220 * k, height: 180 * k)
                    Text(c.title).font(.system(size: 64 * k, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(c.text).font(.system(size: 21 * k, weight: .medium)).foregroundStyle(.white.opacity(0.78))
                }
                .frame(maxHeight: .infinity).transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .frame(width: size.width, height: size.height).animation(.easeInOut(duration: 0.3), value: c.title).animation(.spring(response: 0.5, dampingFraction: 0.8), value: c.big)
    }
}

extension Dev {
    static func chargefilm(_ path: String) {
        let env = ProcessInfo.processInfo.environment
        guard env["NOX_HOME"] != nil else { print("Falta NOX_HOME"); exit(2) }
        demoData = true
        let app = NoxApp.shared, cap = TourCaption.shared, charge = Charge.shared
        Island.shared.fullScreenOverride = false; Island.shared.place()
        app.save.sound = false; app.save.hideIdle = true; app.save.skin = "coral"; app.save.outfit = "none"; app.tab = .home; app.open = false
        let scr = NSScreen.main?.frame ?? .zero
        var origin = CGPoint(x: scr.maxX - 3, y: scr.minY + 60)
        if let p = env["NOX_TOUR_POS"]?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { origin = CGPoint(x: p[0], y: p[1]) }
        let host = NSHostingView(rootView: ChargeStage())
        let w = NSWindow(contentRect: CGRect(origin: origin, size: ChargeStage.size), styleMask: .borderless, backing: .buffered, defer: false)
        w.isOpaque = true; w.hasShadow = false; w.level = .floating; w.ignoresMouseEvents = true; w.contentView = host; w.orderFrontRegardless()
        let only = env["NOX_CHARGE"], level = Double(env["NOX_CHARGE_LEVEL"] ?? "") ?? 0.74
        let all = [("rayo", "1 · Rayo", "Un rayo cruza la isla y le da de lleno a Nox"), ("liquido", "2 · Energía líquida", "La isla se llena hasta tu batería y Nox flota encima"),
                   ("aurora", "3 · Aurora", "Discreta: una luz recorre el borde del notch"), ("hola", "Al abrir la tapa", "Nox baja del notch, saluda y te dice lo siguiente del día"),
                   ("baja", "Batería baja", "Nox se queda sin fuerzas y te pide que lo enchufes"), ("audio", "Auriculares", "Le caen los cascos y baila al compás"),
                   ("hecho", "Un agente termina", "Confeti, el visto y lo último que ha dicho"), ("aviso", "Un recordatorio vence", "Suena la campana con lo que tenías apuntado"),
                   ("pantalla", "Una pantalla se conecta", "Se dibuja, se enciende y Nox la saluda"), ("descarga", "Una descarga termina", "El archivo cae en la isla con su nombre y su tamaño"),
                   ("tarde", "Fin de la jornada", "Se pone el sol y Nox te cuenta lo que has hecho hoy"), ("update", "Una versión nueva", "Nox se la come: baja, se instala y vuelve a abrirse"),
                   ("widgets", "Widgets en el notch", "Elige qué se ve a cada lado: batería, hora, tiempo, procesador…"),
                   ("controles", "Controles del Mac", "Volumen, salida de sonido, modo oscuro y no dormir, sin salir del notch"),
                   ("agente", "Un agente trabajando", "Aunque tengas un widget fijado, el aviso del agente se turna con él"),
                   ("volumen", "El volumen", "Sube, baja o silencia: se ve en la isla"), ("temporizador", "Temporizador", "La cuenta atrás en el notch y la campana al acabar"),
                   ("emblema", "El emblema", "Elige lo que Nox lleva en la frente, o nada")]
        let hour = Int(env["NOX_HOUR"] ?? "") ?? 9
        Task { @MainActor in
            @MainActor func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
            Island.shared.warm(); await wait(0.9)
            guard let reel = Reel(window: UInt32(w.windowNumber), to: URL(fileURLWithPath: path), fps: 60) else { print("sin captura"); exit(2) }
            var marks: [String] = []
            reel.start()
            for (style, title, text) in all where only == style || (only == nil && ["rayo", "liquido", "aurora"].contains(style)) {
                cap.title = title; cap.text = text
                // Para los clips de la web: sin rótulo, que ya lo pone la página.
                if env["NOX_NOCAP"] != nil { cap.title = ""; cap.text = "" }
                await wait(0.9)
                marks.append("\(style)\t\(String(format: "%.2f", reel.now))")
                if style == "update" { Updater.shared.rehearse("1.1.0"); await wait(8.6); continue }
                if style == "controles" {
                    let c = Controls.shared
                    c.stage(volume: 0.35); c.dark = false; app.show(.mac, focus: false); await wait(1.6)
                    for v in [0.45, 0.58, 0.72] { c.setVolume(v); await wait(0.28) }
                    await wait(0.7); c.setDark(true); await wait(1.0); c.setAwake(true); await wait(1.0); c.choose(c.outputs[1]); await wait(1.1); c.setMuted(true); await wait(1.2); c.setMuted(false); await wait(0.9)
                    app.close(); await wait(1.0); continue
                }
                if style == "volumen" {
                    let c = Controls.shared
                    app.save.hideIdle = false; app.save.volumeHud = true; c.stage(volume: 0.25); await wait(1.2)
                    for _ in 0..<7 { c.pressed(.up, fine: false); await wait(0.17) }
                    await wait(0.9)
                    for _ in 0..<4 { c.pressed(.down, fine: false); await wait(0.17) }
                    await wait(0.8); c.pressed(.mute, fine: false); await wait(1.3); c.pressed(.mute, fine: false); await wait(0.5)
                    for _ in 0..<6 { c.pressed(.up, fine: false); await wait(0.15) }
                    await wait(2.6); continue
                }
                if style == "temporizador" {
                    app.save.hideIdle = false; app.save.remind = true; app.save.widgetLeft = "nox"; app.save.widgetRight = "timer"; await wait(1.0)
                    app.startTimer(13)
                    for _ in 0..<27 { app.second(); await wait(0.5) }
                    await wait(Charge.length("aviso") + 0.4); app.toast = nil; await wait(0.8); continue
                }
                if style == "emblema" {
                    app.save.xp = 2400; app.save.habits = ["maker": 9]; app.show(.cave, focus: false); await wait(1.4)
                    for m in ["night", "zen", "play", "none", "auto"] { app.save.mark = m; await wait(1.1) }
                    app.close(); await wait(1.0); continue
                }
                if style == "agente" {
                    // Un widget fijado a la derecha y un agente que se pone a trabajar: el puntito se turna con el tiempo.
                    let ag = Agents.shared
                    app.save.hideIdle = false; Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true)); app.save.widgetLeft = "nox"; app.save.widgetRight = "weather"; await wait(2.0)
                    var a = AgentSession(id: "a", agent: "Claude Code", project: "my-shop", cwd: "/tmp/my-shop", state: .working); a.live = true
                    var b = AgentSession(id: "b", agent: "Codex", project: "blog", cwd: "/tmp/blog", state: .thinking); b.live = true
                    ag.sessions = [a, b]
                    for _ in 0..<26 { app.second(); await wait(1.0) }
                    ag.sessions = []; await wait(1.5); continue
                }
                if style == "widgets" {
                    let mac = MacInfo.shared
                    app.save.hideIdle = false; Weather.shared.stage(Weather.Now(temp: 21.4, code: 1, day: true)); mac.hasBattery = true; mac.battery = 0.82; mac.charging = false; mac.cpu = 0.37; mac.memory = 0.58
                    Controls.shared.stage(); mac.netDown = 2_340_000; mac.diskFree = 212; mac.diskTotal = 494; app.save.reminders = [Reminder(text: "A", date: Date().addingTimeInterval(4000)), Reminder(text: "B", date: Date().addingTimeInterval(9000))]
                    let all = env["NOX_WIDGETS"] == "todos" ? [("nox", "battery"), ("nox", "clock"), ("nox", "date"), ("nox", "memory"), ("nox", "next"), ("nox", "music"), ("nox", "mail"), ("nox", "github"), ("nox", "awake"), ("nox", "timer")] : []
                    for (l, r) in [("nox", "weather"), ("nox", "volume"), ("nox", "net"), ("weekday", "disk"), ("nox", "reminders"), ("weather", "battery"), ("awake", "clock"), ("nox", "cpu")] + all {
                        app.save.widgetLeft = l; app.save.widgetRight = r; await wait(1.5)
                    }
                    continue
                }
                if style == "hola" { charge.greet(title: L(Morning.hello(Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!)), line: env["NOX_LINE"] ?? L("Próxima cita: \("Design review"), \("10:00")"), hour: hour) }
                else if style == "baja" { charge.low(level: Double(env["NOX_CHARGE_LEVEL"] ?? "") ?? 0.1, minutes: 24) }
                else if style == "audio" { charge.buds(env["NOX_LINE"] ?? "AirPods Pro") }
                else if style == "aviso" { charge.remind(env["NOX_LINE"] ?? L("Llamar al dentista para cambiar la cita"), at: Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date())!) }
                else if style == "pantalla" { charge.screen(env["NOX_LINE"] ?? "Studio Display", detail: "5120 × 2880 · 60 Hz") }
                else if style == "descarga" { charge.download(URL(fileURLWithPath: "/tmp/" + (env["NOX_LINE"] ?? L("Informe trimestral.pdf"))), size: 48_200_000) }
                else if style == "tarde" { charge.evening(env["NOX_LINE"] ?? "\(L("Tareas")): 5 · \(L("Foco")): 1 h 20 min", at: Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: Date())!) }
                else if style == "hecho" { charge.cheer(project: "nox-app", agent: "Claude Code", line: env["NOX_LINE"] ?? L("Listo: he arreglado el fallo y pasan todas las pruebas."), plus: 128, minus: 34) }
                else { charge.play(style: style, level: level, minutes: 72, watts: 67) }
                await wait(Charge.length(style) + 1.1)
            }
            try? marks.joined(separator: "\n").write(toFile: path + ".txt", atomically: true, encoding: .utf8)
            reel.stop()
            print("fotogramas: \(reel.frames)"); exit(0)
        }
    }
}
