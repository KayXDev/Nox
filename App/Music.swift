// Lo que suena en el Mac, venga de la app que venga (Spotify, Música, YouTube en el navegador…).
// macOS no ofrece esto de forma pública: se lee del mismo sitio que usa el Centro de control.
import AppKit
import SwiftUI

@MainActor
final class Music: ObservableObject {
    static let shared = Music()
    @Published var app: String?
    @Published var title = ""
    @Published var artist = ""
    @Published var art: NSImage?
    @Published var tint = hex(0x5B95FF)
    @Published var duration = 0.0
    @Published var playing = false { didSet { if playing != oldValue { NoxApp.shared.objectWillChange.send() } } }
    @Published var volume = 0.5
    var elapsed = 0.0, stamp = Date()
    private var helper: Process?

    func position(_ now: Date = Date()) -> Double {
        let p = elapsed + (playing ? now.timeIntervalSince(stamp) : 0)
        return duration > 0 ? min(duration, max(0, p)) : max(0, p)
    }
    /// Icono de la app que suena, para cuando no hay carátula.
    var icon: NSImage? { app.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.map { NSWorkspace.shared.icon(forFile: $0.path) } }
    var appName: String {
        guard let app else { return "" }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: app).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? ""
    }

    // MARK: Lectura

    /// Un único proceso que solo escribe cuando algo cambia. Se renueva cada media hora.
    private static let script = """
    ObjC.import('Foundation'); ObjC.import('unistd');
    $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
    const R = $.NSClassFromString('MRNowPlayingRequest'), out = $.NSFileHandle.fileHandleWithStandardOutput, P = 'kMRMediaRemoteNowPlayingInfo';
    let last = null, cover = null;
    for (let n = 0; n < 1800 && $.getppid() !== 1; n++) {
      let o = {};
      try {
        const i = R.localNowPlayingItem.nowPlayingInfo;
        const g = k => { const v = i.objectForKey(P + k); return (!v || v.isNil()) ? null : ObjC.unwrap(v); };
        o.title = g('Title'); o.artist = g('Artist'); o.album = g('Album'); o.duration = g('Duration') || 0; o.rate = g('PlaybackRate') || 0; o.elapsed = g('ElapsedTime') || 0;
        const d = g('Timestamp'); o.stamp = d ? d.getTime() / 1000 : 0;
        try { o.app = ObjC.unwrap(R.localNowPlayingPlayerPath.client.bundleIdentifier); } catch (e) {}
        const a = i.objectForKey(P + 'ArtworkData'), id = o.title + '|' + o.artist + '|' + ((!a || a.isNil()) ? 0 : a.length);
        if (id !== cover) { cover = id; o.art = (!a || a.isNil()) ? '' : ObjC.unwrap(a.base64EncodedStringWithOptions(0)); }
      } catch (e) { o = {}; cover = null; }
      const key = JSON.stringify([o.title, o.artist, o.duration, o.rate, o.elapsed, o.stamp, o.app]);
      if (key !== last || o.art !== undefined) { last = key; out.writeData($(JSON.stringify(o) + '\\n').dataUsingEncoding(4)); }
      delay(o.title ? 0.8 : 2);
    }
    """
    func start() {
        guard NoxApp.shared.save.player, helper == nil else { return }
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-l", "JavaScript", "-e", Self.script]
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return }
        helper = p
        Self.read(pipe.fileHandleForReading, p)
        Script.run("output volume of (get volume settings)") { if let v = $0.flatMap(Double.init) { self.volume = v / 100 } }
    }
    func stop() { helper?.terminate(); helper = nil; reset() }
    private nonisolated static func read(_ h: FileHandle, _ p: Process) {
        Thread.detachNewThread {
            var buffer = Data()
            while true {
                let d = h.availableData
                if d.isEmpty { break }
                buffer.append(d)
                while let nl = buffer.firstIndex(of: 10) {
                    let line = Data(buffer[buffer.startIndex..<nl]); buffer = Data(buffer[(nl + 1)...])
                    DispatchQueue.main.async { MainActor.assumeIsolated { Music.shared.take(line) } }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated {
                let m = Music.shared
                // Solo si sigue siendo el ayudante actual: si no, se acumularían varios.
                if m.helper === p { m.helper = nil; m.start() }
            } }
        }
    }
    private func take(_ line: Data) {
        guard helper != nil, let o = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return }
        guard let t = o["title"] as? String, !t.isEmpty else { reset(); return }
        if title != t { title = t }
        let who = o["artist"] as? String ?? ""
        if artist != who { artist = who }
        app = o["app"] as? String ?? app ?? ""
        duration = o["duration"] as? Double ?? 0; elapsed = o["elapsed"] as? Double ?? 0
        let s = o["stamp"] as? Double ?? 0
        stamp = s > 0 ? Date(timeIntervalSince1970: s) : Date()
        playing = (o["rate"] as? Double ?? 0) > 0
        if let b = o["art"] as? String {
            art = Data(base64Encoded: b).flatMap(NSImage.init(data:)); tint = art.flatMap(Self.average) ?? hex(0x5B95FF)
        }
    }
    private func reset() { if app != nil { app = nil; title = ""; artist = ""; art = nil; duration = 0; elapsed = 0; playing = false } }
    /// Color medio de la carátula, avivado para que luzca sobre negro.
    private static func average(_ i: NSImage) -> Color? {
        guard let cg = i.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        guard let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .medium; c.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let n = NSColor(red: CGFloat(px[0]) / 255, green: CGFloat(px[1]) / 255, blue: CGFloat(px[2]) / 255, alpha: 1)
        return Color(hue: n.hueComponent, saturation: min(1, n.saturationComponent * 1.4), brightness: max(0.72, n.brightnessComponent))
    }

    // MARK: Control

    private typealias SendFn = @convention(c) (Int32, CFDictionary?) -> Bool
    private typealias SeekFn = @convention(c) (Double) -> Void
    private static let lib = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY)
    private static let sendFn = dlsym(lib, "MRMediaRemoteSendCommand").map { unsafeBitCast($0, to: SendFn.self) }
    private static let seekFn = dlsym(lib, "MRMediaRemoteSetElapsedTime").map { unsafeBitCast($0, to: SeekFn.self) }
    private func command(_ n: Int32) { _ = Self.sendFn?(n, nil) }

    func toggle() { elapsed = position(); stamp = Date(); playing.toggle(); command(2) }
    func next() { command(4) }
    func previous() { command(5) }
    func seek(_ s: Double) { elapsed = s; stamp = Date(); objectWillChange.send(); Self.seekFn?(s) }
    func setVolume(_ v: Double) { volume = v; Script.run("set volume output volume \(Int(v * 100))") }
}

func clock(_ s: Double) -> String { let n = max(0, Int(s)); return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60) }

struct Cover: View {
    @ObservedObject var music = Music.shared
    var size: CGFloat, radius: CGFloat = 9
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(music.tint.opacity(0.35))
            if let a = music.art { Image(nsImage: a).resizable().aspectRatio(contentMode: .fill).frame(width: size, height: size).transition(.opacity).id(ObjectIdentifier(a)) }
            else if let i = music.icon { Image(nsImage: i).resizable().frame(width: size * 0.72, height: size * 0.72).transition(.opacity) }
            else { Image(systemName: "music.note").font(.system(size: size * 0.42)).foregroundStyle(.white) }
        }
        .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .scaleEffect(music.playing ? 1 : 0.93).animation(Ease.quick, value: music.playing).animation(Ease.smooth, value: music.title)
        .accessibilityHidden(true)
    }
}

final class Drag: ObservableObject { @Published var value: Double? }
/// Barra que se arrastra; se ensancha mientras la tocas.
struct Slide: View {
    let label: String, value: Double, color: Color
    let commit: (Double) -> Void
    @StateObject private var drag = Drag()
    @StateObject private var hover = Hover()
    var body: some View {
        GeometryReader { g in
            let v = min(1, max(0, drag.value ?? value)), h: CGFloat = hover.on || drag.value != nil ? 8 : 5
            Capsule().fill(.white.opacity(0.16)).overlay(alignment: .leading) { Capsule().fill(color).frame(width: max(h, g.size.width * v)) }
                .frame(height: h).frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag.value = min(1, max(0, $0.location.x / g.size.width)) }.onEnded { _ in if let v = drag.value { commit(v) }; drag.value = nil })
                .animation(Ease.quick, value: h)
        }
        .frame(height: 14).onHover { hover.on = $0 }
        .accessibilityElement().accessibilityLabel(L(label)).accessibilityValue("\(Int(value * 100)) %")
        .accessibilityAdjustableAction { commit(min(1, max(0, value + ($0 == .increment ? 0.05 : -0.05)))) }
    }
}

struct Transport: View {
    @ObservedObject var music = Music.shared
    var big = false
    var body: some View {
        HStack(spacing: big ? 14 : 2) {
            IconButton(icon: "backward.fill", label: "Anterior", size: big ? 17 : 11) { music.previous() }
            Button { music.toggle() } label: {
                Image(systemName: music.playing ? "pause.fill" : "play.fill").contentTransition(.symbolEffect(.replace))
                    .font(.system(size: big ? 19 : 13, weight: .semibold)).foregroundStyle(big ? .black : .white)
                    .frame(width: big ? 44 : 30, height: big ? 44 : 24).background { if big { Circle().fill(.white) } }.contentShape(Rectangle())
            }.buttonStyle(Press()).lift().help(music.playing ? "Pausar" : "Reproducir").accessibilityLabel(music.playing ? "Pausar" : "Reproducir")
            IconButton(icon: "forward.fill", label: "Siguiente", size: big ? 17 : 11) { music.next() }
        }
    }
}

struct MusicView: View {
    @ObservedObject var music = Music.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        if music.app != nil {
            Card(glow: music.tint) {
                HStack(spacing: 18) {
                    Cover(size: 148, radius: 16).shadow(color: music.tint.opacity(0.45), radius: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(music.title).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                                Text(music.artist.isEmpty ? music.appName : music.artist).font(.system(size: 13)).foregroundStyle(soft).lineLimit(1)
                            }.id(music.title).transition(.soft(x: 14, scale: 1)).animation(Ease.smooth, value: music.title)
                            Spacer(minLength: 6)
                            Hero(mood: music.playing ? .dance : .idle, width: 62, height: 56)
                        }
                        Spacer(minLength: 4)
                        TimelineView(.periodic(from: .now, by: music.playing ? 0.5 : 60)) { time in
                            let p = music.position(time.date)
                            VStack(spacing: 0) {
                                Slide(label: "Posición", value: music.duration > 0 ? p / music.duration : 0, color: .white) { music.seek($0 * music.duration) }
                                    .animation(.linear(duration: 0.5), value: p).disabled(music.duration <= 0)
                                HStack { Text(clock(p)); Spacer(); if music.duration > 0 { Text(L("−" + clock(music.duration - p))) } }.font(.system(size: 11)).monospacedDigit().foregroundStyle(soft)
                            }
                        }
                        Spacer(minLength: 4)
                        HStack(spacing: 10) {
                            Transport(big: true)
                            Spacer(minLength: 8)
                            Image(systemName: "speaker.fill").font(.system(size: 10)).foregroundStyle(soft)
                            Slide(label: "Volumen", value: music.volume, color: music.tint) { music.setVolume($0) }.frame(width: 100)
                            Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).foregroundStyle(soft)
                        }
                    }
                }
            }.animation(Ease.smooth, value: music.tint)
        } else {
            Card {
                HStack(spacing: 16) {
                    Hero(width: 96, height: 88)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L(app.save.player ? "No suena nada" : "La música está desactivada")).font(.system(size: 14, weight: .semibold))
                        Text(L(app.save.player ? "Pon algo en Spotify, en Música o en el navegador y lo controlas desde aquí." : "Actívala para ver y controlar lo que suena.")).font(.system(size: 12.5)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                        if !app.save.player { Button("Activar") { app.save.player = true; music.start() }.buttonStyle(Pill(main: true)) }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
