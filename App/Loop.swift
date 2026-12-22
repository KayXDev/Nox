// Movimiento sin gasto: lo que se repite se prepara una vez y lo reproduce macOS, sin que la app dibuje cada fotograma.
import AppKit
import SwiftUI

enum Loop {
    static let length = 10.0, fps = 30.0
    /// Ajusta un ritmo para que dé vueltas enteras y el bucle no pegue un salto al empezar de nuevo.
    static func snap(_ rate: Double) -> Double { max(1, (rate * length / (2 * .pi)).rounded()) * 2 * .pi / length }
}

/// Fotogramas ya dibujados de Nox para cada aspecto. Guarda solo los últimos.
@MainActor
final class LoopStore {
    static let shared = LoopStore()
    private var ready: [(key: String, frames: [CGImage])] = []
    func find(_ key: String) -> [CGImage]? { ready.first { $0.key == key }?.frames }
    /// Dibuja poco a poco, cediendo el paso, para que no se note.
    func make(_ key: String, _ size: CGSize, _ art: (Double) -> NoxArt) async -> [CGImage]? {
        if let f = find(key) { return f }
        var out: [CGImage] = []
        let n = Int(Loop.length * Loop.fps)
        for i in 0..<n {
            if Task.isCancelled { return nil }
            let a = art(Double(i) / Loop.fps)
            let r = ImageRenderer(content: Canvas { g, s in a.draw(g, s) }.frame(width: size.width, height: size.height)); r.scale = 2
            guard let c = r.cgImage else { return nil }
            out.append(c)
            if i % 3 == 2 { try? await Task.sleep(for: .milliseconds(8)) }
        }
        ready.removeAll { $0.key == key }
        ready.append((key, out)); if ready.count > 3 { ready.removeFirst() }
        return out
    }
}

/// Espera a que Nox lleve un rato con el mismo aspecto antes de cambiar al bucle.
@MainActor
final class Rest: ObservableObject {
    @Published private(set) var frames: [CGImage]?
    private(set) var key = ""
    private var task: Task<Void, Never>?
    func settle(_ key: String?, _ size: CGSize, _ art: @escaping (Double) -> NoxArt) {
        guard key ?? "" != self.key else { return }
        task?.cancel(); self.key = key ?? ""; if frames != nil { frames = nil }
        guard let key else { return }
        task = Task {
            try? await Task.sleep(for: .seconds(2)); if Task.isCancelled { return }
            let f = await LoopStore.shared.make(key, size, art)
            if !Task.isCancelled { frames = f }
        }
    }
}

/// Vista con una capa animada por el sistema.
class LayerView: NSView {
    var build: ((CALayer) -> Void)?
    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layerContentsRedrawPolicy = .never }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); refresh() }
    override func layout() { super.layout(); refresh() }
    func refresh() {
        guard window != nil, let layer, bounds.width > 0 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); build?(layer); CATransaction.commit()
    }
}

struct LoopView: NSViewRepresentable {
    let frames: [CGImage], key: String
    final class Mark { var key = "" }
    func makeCoordinator() -> Mark { Mark() }
    func makeNSView(context: Context) -> LayerView { let v = LayerView(); set(v, context); return v }
    func updateNSView(_ v: LayerView, context: Context) { if context.coordinator.key != key { v.layer?.removeAllAnimations(); set(v, context); v.refresh() } }
    private func set(_ v: LayerView, _ c: Context) {
        c.coordinator.key = key; let f = frames
        v.build = { l in
            l.contentsGravity = .resizeAspect; l.contents = f[0]
            guard l.animation(forKey: "nox") == nil else { return }
            let a = CAKeyframeAnimation(keyPath: "contents")
            a.values = f; a.calculationMode = .discrete; a.duration = Loop.length; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
            a.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
            l.add(a, forKey: "nox")
        }
    }
}

/// Barras al ritmo de la música.
struct Dancing: NSViewRepresentable {
    var count = 4, color = Color.white, moving = true
    final class Mark { var state = "" }
    func makeCoordinator() -> Mark { Mark() }
    private var state: String { "\(count)|\(moving)|\(color)" }
    func makeNSView(context: Context) -> LayerView { let v = LayerView(); set(v, context); return v }
    func updateNSView(_ v: LayerView, context: Context) { if context.coordinator.state != state { set(v, context); v.refresh() } }
    private func set(_ v: LayerView, _ c: Context) {
        c.coordinator.state = state
        let n = count, tint = NSColor(color).cgColor, on = moving, tag = state
        v.build = { host in
            let size = host.bounds.size, w = size.width / CGFloat(n), stamp = tag + "\(size)"
            guard host.name != stamp else { return }
            host.name = stamp; host.sublayers?.forEach { $0.removeFromSuperlayer() }
            for i in 0..<n {
                let b = CALayer(), d = Double(i)
                func height(_ t: Double) -> CGFloat {
                    let k = on ? 0.35 + 0.3 * sin(t * Loop.snap(5 + d * 1.3) + d * 2) + 0.3 * abs(sin(t * Loop.snap(2.7) + d)) : 0.18
                    return max(w * 0.6, size.height * CGFloat(min(1, max(0.08, k))))
                }
                b.backgroundColor = tint; b.cornerRadius = w * 0.3; b.position = CGPoint(x: (CGFloat(i) + 0.5) * w, y: size.height / 2)
                b.bounds = CGRect(x: 0, y: 0, width: w * 0.6, height: height(0)); host.addSublayer(b)
                guard on else { continue }
                let a = CAKeyframeAnimation(keyPath: "bounds.size.height"), steps = Int(Loop.length * 15)
                a.values = (0...steps).map { height(Double($0) / 15) }; a.duration = Loop.length; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                a.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
                b.add(a, forKey: "baile")
            }
        }
    }
}
