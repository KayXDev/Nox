// Movimiento: suaviza los gestos de Nox y define las transiciones de la interfaz.
import SwiftUI

/// Postura de Nox en un instante. Los valores ya vienen suavizados.
struct Pose {
    var hop = 0.0, tilt = 0.0, flap = 0.0, droop = 0.0, tall = 1.0, breath = 0.0
    var look = CGSize.zero
    var lid = 1.0          // 1 abierto, 0 cerrado: el parpadeo que tapa el cambio de cara
    var squash = 0.0       // rebote al cambiar de ánimo
    var extras = 1.0       // opacidad de corazones, notas, avisos…
    var face = Mood.idle
    /// Con «Reducir movimiento» solo quedan la respiración y la cara.
    func still(_ on: Bool) -> Pose {
        guard on else { return self }
        var p = self; p.hop = 0; p.tilt = 0; p.flap = 0; p.squash = 0
        return p
    }
}

/// Lleva la cuenta entre fotogramas. Las fases se integran, así un cambio de ritmo no da saltos.
final class Motion: ObservableObject {
    private struct Gait { var hop = 0.0, hopRate = 5.0, tilt = 0.0, tiltRate = 4.0, lean = 0.0, flap = 5.0, flapRate = 1.6, droop = 0.0, tall = 1.0, breathRate = 1.9 }
    private static func gait(_ m: Mood) -> Gait {
        var g = Gait()
        switch m {
        case .happy: g.hop = 6; g.hopRate = 6; g.flap = 18; g.flapRate = 13
        case .dance: g.hop = 4; g.tilt = 7; g.tiltRate = 5; g.flap = 16; g.flapRate = 10
        case .dizzy: g.tilt = 8; g.tiltRate = 3.5
        case .alert: g.tilt = 3; g.tiltRate = 8; g.flap = 10; g.flapRate = 7
        case .listen: g.lean = 5; g.droop = -8; g.tall = 1.18
        case .love: g.flap = 12; g.flapRate = 8
        case .hot: g.flap = 20; g.flapRate = 15
        case .sleep: g.flap = 2; g.droop = 16; g.breathRate = 1.2
        case .weak: g.flap = 1; g.droop = 22; g.breathRate = 1.2
        case .sad: g.droop = 24
        default: break
        }
        return g
    }
    private struct State {
        var gait = Gait(), last = 0.0, changed = -10.0
        var hopPhase = 0.0, tiltPhase = 0.0, flapPhase = 0.0, breathPhase = 0.0
        var look = CGSize.zero, from = Mood.idle, to = Mood.idle, dress = ""
    }
    private var s: State?
    /// Último gesto del Nox principal: al cambiar de pantalla, el siguiente continúa desde ahí.
    private static var recent: State?

    func step(_ t: Double, mood: Mood, look aim: CGSize, dress key: String = "", hero: Bool = false) -> Pose {
        if s == nil {
            if hero, let r = Self.recent, abs(t - r.last) < 0.5 { s = r } else {
                let g = Self.gait(mood)
                s = State(gait: g, last: t, hopPhase: t * g.hopRate, tiltPhase: t * g.tiltRate, flapPhase: t * g.flapRate, breathPhase: t * g.breathRate, look: aim, from: mood, to: mood, dress: key)
            }
        }
        advance(&s!, t, mood, aim, key)
        if hero { Self.recent = s }
        return pose(s!, t)
    }
    private func advance(_ s: inout State, _ t: Double, _ mood: Mood, _ aim: CGSize, _ key: String) {
        let goal = Self.gait(mood)
        var g = s.gait
        let dt = min(0.1, max(0, t - s.last)); s.last = t
        if mood != s.to { s.from = Self.shown(s, t); s.to = mood; s.changed = t }
        else if key != s.dress { s.from = s.to; s.changed = t }
        s.dress = key
        let k = 1 - exp(-dt * 8)
        func ease(_ a: inout Double, _ b: Double) { a += (b - a) * k }
        ease(&g.hop, goal.hop); ease(&g.hopRate, goal.hopRate); ease(&g.tilt, goal.tilt); ease(&g.tiltRate, goal.tiltRate); ease(&g.lean, goal.lean)
        ease(&g.flap, goal.flap); ease(&g.flapRate, goal.flapRate); ease(&g.droop, goal.droop); ease(&g.tall, goal.tall); ease(&g.breathRate, goal.breathRate)
        s.gait = g
        s.hopPhase += g.hopRate * dt; s.tiltPhase += g.tiltRate * dt; s.flapPhase += g.flapRate * dt; s.breathPhase += g.breathRate * dt
        let e = 1 - exp(-dt * 11)
        s.look.width += (aim.width - s.look.width) * e; s.look.height += (aim.height - s.look.height) * e
    }
    private static let half = 0.11
    private static func shown(_ s: State, _ t: Double) -> Mood { t - s.changed < half ? s.from : s.to }
    private func pose(_ s: State, _ t: Double) -> Pose {
        let age = t - s.changed, g = s.gait
        var p = Pose()
        p.hop = -abs(sin(s.hopPhase)) * g.hop
        p.tilt = g.lean + sin(s.tiltPhase) * g.tilt
        p.flap = sin(s.flapPhase) * g.flap
        p.droop = g.droop + sin(t * 1.3) * 2
        p.tall = g.tall; p.breath = sin(s.breathPhase); p.look = s.look
        p.face = Self.shown(s, t)
        if age < Self.half * 2, age >= 0 { p.lid = max(0.06, abs(age - Self.half) / Self.half) }
        if age < 1, age >= 0 { p.squash = exp(-6 * age) * sin(17 * age) }
        p.extras = age < Self.half ? 0 : min(1, (age - Self.half) / 0.25)
        return p
    }
    /// La misma postura, pero en función solo del tiempo y con ritmos que cierran el bucle.
    static func loop(_ t: Double, _ m: Mood) -> Pose {
        let g = gait(m)
        var p = Pose()
        p.hop = -abs(sin(t * Loop.snap(g.hopRate))) * g.hop; p.tilt = g.lean + sin(t * Loop.snap(g.tiltRate)) * g.tilt
        p.flap = sin(t * Loop.snap(g.flapRate)) * g.flap; p.droop = g.droop + sin(t * Loop.snap(1.3)) * 2
        p.tall = g.tall; p.breath = sin(t * Loop.snap(g.breathRate)); p.face = m
        return p
    }
    /// Parpadeo natural, con dos ritmos que no coinciden.
    static func blink(_ t: Double) -> Double {
        for every in [4.7, 11.3] { let b = fmod(t, every); if b < 0.2 { return 1 - 0.92 * sin(.pi * b / 0.2) } }
        return 1
    }
}

// MARK: Transiciones

struct Soft: ViewModifier {
    var opacity = 1.0, blur = 0.0, scale = 1.0, x = 0.0, y = 0.0
    func body(content: Content) -> some View {
        content.scaleEffect(scale, anchor: .top).offset(x: x, y: y).blur(radius: blur).opacity(opacity)
    }
}
extension AnyTransition {
    static func soft(x: Double = 0, y: Double = 0, scale: Double = 0.96) -> AnyTransition {
        .modifier(active: Soft(opacity: 0, blur: 7, scale: scale, x: x, y: y), identity: Soft())
    }
}
/// Cambio de pestaña: entra por el lado hacia el que vas y sale por el contrario.
struct Turn: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        // Se lee al moverse, para que la pantalla que se va también conozca la dirección nueva.
        let d = Ease.calm ? 0 : NoxApp.shared.direction
        content.modifier(Soft(opacity: phase.isIdentity ? 1 : 0, blur: phase.isIdentity ? 0 : 6, x: phase == .willAppear ? 40 * d : phase == .didDisappear ? -40 * d : 0))
    }
}
enum Ease {
    @MainActor static var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    // Como la isla del iPhone: sale con decisión, frena suave y se pasa un pelo antes de asentarse; al cerrar, sin rebote.
    @MainActor static var open: Animation { calm ? .easeInOut(duration: 0.18) : .spring(response: 0.50, dampingFraction: 0.80) }
    @MainActor static var close: Animation { calm ? .easeInOut(duration: 0.18) : .spring(response: 0.44, dampingFraction: 1.0) }
    static let quick = Animation.spring(response: 0.28, dampingFraction: 0.72)
    static let smooth = Animation.smooth(duration: 0.45)
}

private struct NoxSpace: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues { var noxSpace: Namespace.ID? { get { self[NoxSpace.self] } set { self[NoxSpace.self] = newValue } } }

/// El Nox principal de cada pantalla: viaja de una a otra en vez de aparecer y desaparecer.
struct Hero: View {
    var mood: Mood? = nil
    var width: CGFloat, height: CGFloat
    var fps = 60.0, badge = true, rest = false
    @Environment(\.noxSpace) private var space
    var body: some View {
        Group {
            if let space { NoxView(mood: mood, fps: fps, badge: badge, hero: true, rest: rest).matchedGeometryEffect(id: "nox", in: space) }
            else { NoxView(mood: mood, fps: fps, badge: badge, hero: true, rest: rest) }
        }.frame(width: width, height: height)
    }
}

final class Hover: ObservableObject { @Published var on = false }
struct Lift: ViewModifier {
    var scale = 1.05
    @StateObject private var hover = Hover()
    func body(content: Content) -> some View {
        content.brightness(hover.on ? 0.07 : 0).scaleEffect(hover.on ? scale : 1).animation(Ease.quick, value: hover.on).onHover { hover.on = $0 }
    }
}
extension View { func lift(_ scale: Double = 1.05) -> some View { modifier(Lift(scale: scale)) } }

/// Barras de sonido: con niveles reales del micrófono o animadas al ritmo de la música.
struct Bars: View {
    var levels: [Double]? = nil
    var count = 4, color = Color.white, moving = true
    var body: some View {
        if levels == nil { Dancing(count: count, color: color, moving: moving) } else {
        TimelineView(.animation(minimumInterval: 1 / 30)) { time in
            Canvas { g, s in
                let t = time.date.timeIntervalSinceReferenceDate, n = levels?.count ?? count, w = s.width / CGFloat(n)
                for i in 0..<n {
                    let v = levels.map { $0[i] } ?? (moving ? 0.35 + 0.3 * sin(t * (5 + Double(i) * 1.3) + Double(i) * 2) + 0.3 * abs(sin(t * 2.7 + Double(i))) : 0.18)
                    let h = max(w * 0.6, s.height * CGFloat(min(1, max(0.08, v))))
                    g.fill(Path(roundedRect: CGRect(x: CGFloat(i) * w + w * 0.2, y: (s.height - h) / 2, width: w * 0.6, height: h), cornerRadius: w * 0.3), with: .color(color))
                }
            }
        }
        }
    }
}
