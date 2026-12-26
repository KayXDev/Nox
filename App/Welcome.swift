// La bienvenida: lo que ve quien abre Nox por primera vez. Seis pasos dentro del propio notch.
import SwiftUI

@MainActor
final class Welcome: ObservableObject {
    static let shared = Welcome()
    static let steps = 6
    @Published var open = false
    @Published var step = 0

    /// Sale sola una vez, en una instalación nueva. Desde Ajustes se puede volver a ver.
    func start(force: Bool = false) {
        guard force || !NoxApp.shared.save.welcomed else { return }
        step = 0; open = true; NoxApp.shared.show(.home, focus: false)
    }
    func next() { if step + 1 < Self.steps { step += 1 } else { finish() } }
    func back() { step = max(0, step - 1) }
    /// Al acabar o al saltarla ya no vuelve a salir sola.
    func finish() { open = false; step = 0; NoxApp.shared.save.welcomed = true }
}

struct WelcomeView: View {
    @ObservedObject var w = Welcome.shared
    @ObservedObject var app = NoxApp.shared
    @ObservedObject var m = SettingsModel.shared
    @ObservedObject var keys = Keys.shared
    private var moods: [Mood] { [.happy, .idle, .think, .listen, .dance, .love] }

    var body: some View {
        Card(glow: Skin.find(app.save.skin).mid.opacity(0.5)) {
            HStack(alignment: .top, spacing: 18) {
                Hero(mood: moods[min(w.step, moods.count - 1)], width: 132, height: 120, badge: false).padding(.top, 26)
                VStack(alignment: .leading, spacing: 10) {
                    Group {
                        switch w.step {
                        case 0: hello
                        case 1: place
                        case 2: agents
                        case 3: permits
                        case 4: yours
                        default: ready
                        }
                    }.transition(.soft(y: 10)).id(w.step)
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        HStack(spacing: 5) { ForEach(0..<Welcome.steps, id: \.self) { i in Capsule().fill(i == w.step ? Color.white : Color.white.opacity(0.22)).frame(width: i == w.step ? 16 : 6, height: 6) } }
                            .accessibilityElement().accessibilityLabel(L("Paso \(w.step + 1) de \(Welcome.steps)"))
                        Spacer()
                        if w.step + 1 < Welcome.steps { Button("Saltar") { w.finish() }.buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(soft).padding(.trailing, 4) }
                        if w.step > 0 { Button("Atrás") { w.back() }.buttonStyle(Pill()) }
                        Button(L(w.step + 1 < Welcome.steps ? "Siguiente" : "Empezar")) { w.next() }.buttonStyle(Pill(main: true))
                    }
                }.animation(Ease.smooth, value: w.step)
            }
        }
    }

    private func title(_ t: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L(t)).font(.system(size: 18, weight: .semibold, design: .rounded))
            Text(L(sub)).font(.system(size: 12.5)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func row(_ icon: String, _ head: String, _ text: String, tint: Color = hex(0x8FB4FF)) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 13, weight: .medium)).foregroundStyle(tint).frame(width: 20, height: 18)
            VStack(alignment: .leading, spacing: 1) {
                if !head.isEmpty { Text(L(head)).font(.system(size: 12.5, weight: .medium)) }
                Text(L(text)).font(.system(size: 12)).foregroundStyle(head.isEmpty ? .white : soft).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var hello: some View {
        title("Hola, soy \(app.save.name)", app.hasNotch ? "Un murciélago que vive en el notch de tu Mac. Estoy escondido hasta que me necesitas." : "Un murciélago que vive arriba del todo en tu pantalla. Me quedo quieto hasta que me necesitas.")
        row("cursorarrow.motionlines", "", app.hasNotch ? "Sube el cursor al notch y me asomo." : "Sube el cursor al centro de la barra de menús y me asomo.")
        row("hand.tap", "", "Haz clic y me abro. Aléjate y me cierro solo.")
        row("tray.and.arrow.down", "", "Suelta archivos encima para guardarlos o preguntarme por ellos.")
    }
    /// Dónde vive: detrás del notch o, si la pantalla no lo tiene, como tú elijas.
    @ViewBuilder private var place: some View {
        if app.hasNotch {
            title("Tu Mac tiene notch", "Me he colocado detrás de él: no ocupo sitio y solo salgo cuando hay algo que enseñarte.")
            HStack(alignment: .top, spacing: 12) {
                MiniScreen(kind: "notch")
                VStack(alignment: .leading, spacing: 8) {
                    row("eye", "", "Si prefieres verme siempre, apaga «Esconderse cuando no pasa nada» en Ajustes.")
                    row("menubar.rectangle", "", "En una pantalla sin notch me pongo en el centro de la barra de menús.")
                }
            }
        } else {
            title("Tu pantalla no tiene notch", "No hace falta: me pongo arriba, en el centro de la barra de menús. Elige cómo quieres verme.")
            HStack(spacing: 8) {
                ForEach(Flat.all, id: \.id) { o in
                    let on = app.save.flat == o.id
                    Button { app.save.flat = o.id } label: {
                        VStack(spacing: 5) { MiniScreen(kind: o.id); Text(L(o.name)).font(.system(size: 11.5, weight: .medium)).foregroundStyle(on ? .white : soft) }
                            .padding(6).background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(raised.opacity(on ? 0.9 : 0.4)))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(on ? Color.white.opacity(0.85) : .clear, lineWidth: 1.5))
                    }.buttonStyle(Tap()).help(L(o.hint)).accessibilityLabel(L(o.hint)).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.animation(Ease.quick, value: app.save.flat)
            Text(L(Flat.all.first { $0.id == app.save.flat }?.hint ?? "") + L(". Se puede cambiar en Ajustes.")).font(.system(size: 11)).foregroundStyle(faint)
        }
        if Island.screens.count > 1 { Text("Con varias pantallas, elige en Ajustes en cuál vivo.").font(.system(size: 11)).foregroundStyle(faint) }
    }
    @ViewBuilder private var agents: some View {
        let here = HookTarget.all.filter(\.present)
        title("Tus agentes", "Te enseño qué hace cada uno paso a paso y te aviso cuando termina o te necesita.")
        if here.isEmpty { row("questionmark.circle", "", "No he encontrado ningún agente en este Mac. Cuando instales uno, conéctalo en Ajustes.", tint: soft) }
        else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], alignment: .leading, spacing: 6) {
                ForEach(here.prefix(6)) { t in
                    let on = m.hooked.contains(t.id)
                    HStack(spacing: 6) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 12)).foregroundStyle(on ? hex(0x4CC38A) : faint)
                        Text(L(t.name)).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 2)
                        if on { Text("Conectado").font(.system(size: 11)).foregroundStyle(soft) }
                        else { Button("Conectar…") { m.hooks(t, true) }.buttonStyle(.plain).font(.system(size: 11.5, weight: .medium)).foregroundStyle(hex(0x8FB4FF)) }
                    }.padding(.horizontal, 9).padding(.vertical, 6).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(raised.opacity(0.6)))
                }
            }
        }
        Text("Conectar solo añade avisos a los ajustes de ese agente, y antes guarda una copia. Puedes hacerlo más tarde en Ajustes.").font(.system(size: 11)).foregroundStyle(faint).fixedSize(horizontal: false, vertical: true)
    }
    @ViewBuilder private var permits: some View {
        title("Permisos, solo los que quieras", "Todos son opcionales: sin uno, solo deja de funcionar lo que va con él.")
        row("mic.fill", "Micrófono", "Para dictar en cualquier app y tomar notas de tus llamadas.")
        row("accessibility", "Accesibilidad", "Para pegar lo que dictas en la app que tengas delante.")
        row("calendar", "Calendario", "Para enseñarte tu día y avisarte antes de cada cita.")
        Button("Abrir los permisos") { SettingsWindow.show() }.buttonStyle(Pill()).help("Se dan en Ajustes, uno a uno, cuando quieras")
    }
    /// Lo que se ve con Nox cerrado y lo que hay a mano: se elige aquí mismo y se cambia cuando quieras.
    @ViewBuilder private var yours: some View {
        title("El notch, a tu gusto", "Elige qué quieres ver a mi lado cuando estoy cerrado.")
        HStack(spacing: 10) {
            WidgetPreview()
            Toggle(isOn: Binding(get: { !app.save.hideIdle }, set: { app.save.hideIdle = !$0 })) { Text("Siempre a la vista").font(.system(size: 11.5)).foregroundStyle(soft) }
                .toggleStyle(.switch).controlSize(.mini).opacity(app.hasNotch ? 1 : 0)
        }
        HStack(spacing: 5) {
            ForEach(["auto", "battery", "clock", "date", "cpu", "net"], id: \.self) { id in
                let on = app.save.widgetRight == id, w = Widget.all.first { $0.id == id }
                Button { app.save.widgetRight = id } label: {
                    Text(L(id == "auto" ? "Lo que toque" : id == "cpu" ? "CPU" : id == "net" ? "Red" : w?.name ?? id)).font(.system(size: 11.5, weight: .medium)).foregroundStyle(on ? .black : .white).lineLimit(1)
                        .padding(.horizontal, 9).frame(height: 24).background(Capsule().fill(on ? Color.white : raised))
                }.buttonStyle(Tap()).help(L(w?.name ?? id)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }.animation(Ease.quick, value: app.save.widgetRight)
        row("switch.2", "", "En la pestaña Controles: volumen, modo oscuro, no dormir y temporizadores.")
        row("slider.horizontal.3", "", "Más widgets (el tiempo incluido) y qué pestañas ves, en Ajustes.", tint: soft)
    }
    @ViewBuilder private var ready: some View {
        title("Todo listo", "Dos atajos que funcionan desde cualquier app. Puedes cambiarlos en Ajustes.")
        row("bubble.left.fill", "\(keys.label(.chat))", "Abrir el chat y pedirme algo.")
        row("waveform", "\(keys.label(.voice))", "Dictar: pulsa, habla y vuelve a pulsar.")
        row("gearshape.fill", "", "El idioma, la voz, otros modelos y todo lo demás están en el engranaje de arriba.", tint: soft)
    }
}

/// Una pantalla en miniatura con Nox arriba, para enseñar dónde queda.
struct MiniScreen: View {
    let kind: String        // "notch", "tab", "bar" o "hover"
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let w: CGFloat = kind == "tab" ? 11 : kind == "bar" ? 36 : 24, lip = UnevenRoundedRectangle(bottomLeadingRadius: 3.5, bottomTrailingRadius: 3.5, style: .continuous)
        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(LinearGradient(colors: [hex(0x2C2B52), hex(0x5B4A86)], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 8) }
            .overlay(alignment: .top) {
                if kind == "hover" { lip.strokeBorder(Color.white.opacity(0.75), style: StrokeStyle(lineWidth: 1, dash: [2, 2])).frame(width: w, height: 8) }
                else {
                    lip.fill(.black).frame(width: w, height: 8)
                        .overlay(alignment: kind == "bar" ? .leading : .center) { if kind != "notch" { Circle().fill(Skin.find(app.save.skin).mid).frame(width: 4.5, height: 4.5).padding(.leading, kind == "bar" ? 4 : 0) } }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            .frame(width: 88, height: 48).accessibilityHidden(true)
    }
}
