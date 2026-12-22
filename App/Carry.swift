// Coges a Nox del notch, lo llevas hasta una ventana y lo sueltas: esa ventana queda adjunta en el chat.
import AppKit
import SwiftUI

@MainActor
final class Carry {
    static let shared = Carry()
    private var ghost: NSPanel?
    private var monitors: [Any] = []
    var active: Bool { ghost != nil }

    struct Target: Equatable { let id: CGWindowID, app: String, frame: CGRect }

    /// La ventana de otra app que hay justo debajo de un punto de la pantalla (medido como AppKit, desde abajo).
    nonisolated static func window(at p: CGPoint, in list: [[String: Any]], me: pid_t, screenHeight: CGFloat) -> Target? {
        // Las ventanas vienen medidas desde arriba y ordenadas de delante hacia atrás.
        let q = CGPoint(x: p.x, y: screenHeight - p.y)
        for w in list {
            guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowOwnerPID as String] as? Int).map({ pid_t($0) }) != me,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
                  let d = w[kCGWindowBounds as String] as? NSDictionary, let b = CGRect(dictionaryRepresentation: d), b.width > 80, b.height > 60, b.contains(q),
                  let n = w[kCGWindowNumber as String] as? Int else { continue }
            return Target(id: CGWindowID(n), app: w[kCGWindowOwnerName as String] as? String ?? "", frame: b)
        }
        return nil
    }

    /// Empieza el paseo: una copia de Nox sigue al ratón hasta que sueltas.
    func begin() {
        guard ghost == nil else { return }
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 96, height: 88), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.ignoresMouseEvents = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2); p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.contentView = NSHostingView(rootView: NoxView(mood: .happy, badge: false).frame(width: 96, height: 88))
        ghost = p; follow(); p.orderFrontRegardless()
        let events: NSEvent.EventTypeMask = [.leftMouseDragged, .leftMouseUp]
        // Con el botón aún pulsado los movimientos llegan a Nox aunque el ratón ya esté sobre otra app.
        if let m = NSEvent.addLocalMonitorForEvents(matching: events, handler: { e in MainActor.assumeIsolated { Carry.shared.handle(e.type) }; return e }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { e in MainActor.assumeIsolated { Carry.shared.handle(e.type) } }) { monitors.append(m) }
    }
    private func handle(_ type: NSEvent.EventType) { if type == .leftMouseUp { drop() } else { follow() } }
    private func follow() { let m = NSEvent.mouseLocation; ghost?.setFrameOrigin(NSPoint(x: m.x - 48, y: m.y - 44)) }

    func drop() {
        guard let g = ghost else { return }
        g.orderOut(nil); ghost = nil
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        let at = NSEvent.mouseLocation
        // Soltarlo en el propio notch es arrepentirse.
        let f = Island.shared.panel.frame
        if NoxApp.shared.open, CGRect(x: f.minX, y: f.maxY - 300, width: f.width, height: 300).contains(at) { return }
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        guard let w = Self.window(at: at, in: list, me: getpid(), screenHeight: NSScreen.screens.first?.frame.height ?? 0) else {
            NoxApp.shared.say(Toast(title: "Ahí no hay ninguna ventana", text: "Suéltame encima de la ventana que quieras enseñarle al chat.", mood: .think)); return
        }
        attach(w)
    }

    /// Para probarlo sin ratón: qué ventana hay en un punto y si se deja fotografiar.
    static func probe(_ at: CGPoint) async -> String {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        guard let w = window(at: at, in: list, me: getpid(), screenHeight: NSScreen.screens.first?.frame.height ?? 0) else { return "sin ventana en ese punto" }
        let to = FileManager.default.temporaryDirectory.appendingPathComponent("nox-prueba-\(w.id).png")
        _ = try? await runTool("/usr/sbin/screencapture", ["-x", "-o", "-l", String(w.id), to.path], limit: 20)
        let size = NSImage(contentsOf: to).map { "\(Int($0.size.width))×\(Int($0.size.height))" } ?? "sin imagen"
        try? FileManager.default.removeItem(at: to)
        return "\(w.app) · ventana \(Int(w.frame.width))×\(Int(w.frame.height)) · permiso \(CGPreflightScreenCaptureAccess() ? "sí" : "no") · captura \(size)"
    }

    private func attach(_ w: Target) {
        let app = NoxApp.shared
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess(); Permits.shared.refresh()
            app.say(Toast(title: "Me falta un permiso", text: "Para ver una ventana necesito «Grabación de pantalla y audio». Actívalo y vuelve a soltarme.", mood: .think,
                          button: "Abrir Ajustes", action: { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) }, seconds: 12))
            return
        }
        let name = w.app.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let to = FileManager.default.temporaryDirectory.appendingPathComponent("Ventana de \(name.isEmpty ? "otra app" : name) \(Int(Date().timeIntervalSince1970)).png")
        Task {
            // Solo esa ventana, sin sombra y sin sonido.
            _ = try? await runTool("/usr/sbin/screencapture", ["-x", "-o", "-l", String(w.id), to.path], limit: 20)
            guard FileManager.default.fileExists(atPath: to.path) else {
                app.say(Toast(title: "No pude ver esa ventana", text: "Prueba otra vez, o usa la captura del chat para elegir una zona.", mood: .sad)); return
            }
            Chat.shared.files.append(Attachment(url: to))
            app.show(.chat, focus: true)
        }
    }
}
