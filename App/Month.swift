// Tu día: el mes entero, y lo que hay en el día que elijas.
import SwiftUI

enum MonthGrid {
    static func first(_ d: Date, _ c: Calendar = .current) -> Date { c.date(from: c.dateComponents([.year, .month], from: d))! }
    /// Seis semanas completas, para que la rejilla no cambie de tamaño de un mes a otro.
    static func days(_ month: Date, _ c: Calendar = .current) -> [Date] {
        let f = first(month, c), back = (c.component(.weekday, from: f) - c.firstWeekday + 7) % 7
        return (0..<42).map { c.date(byAdding: .day, value: $0 - back, to: f)! }
    }
    /// L M X J V S D, empezando por el día que tengas puesto en tu Mac.
    static func letters(_ c: Calendar = .current) -> [String] {
        let all = Lang.code == "en" ? ["S", "M", "T", "W", "T", "F", "S"] : ["D", "L", "M", "X", "J", "V", "S"]
        return (0..<7).map { all[($0 + c.firstWeekday - 1) % 7] }
    }
    private static func format(_ d: Date, _ f: String) -> String {
        let x = DateFormatter(); x.locale = Lang.locale; x.dateFormat = f
        let s = x.string(from: d); return s.prefix(1).uppercased() + s.dropFirst()
    }
    static func title(_ d: Date) -> String { format(d, Lang.pick("MMMM 'de' yyyy", "MMMM yyyy")) }
    static func day(_ d: Date) -> String { format(d, Lang.pick("EEEE, d 'de' MMMM", "EEEE, MMMM d")) }
}

struct DayView: View {
    @ObservedObject var day = Day.shared
    var body: some View {
        HStack(spacing: 8) {
            Card { MonthView() }.frame(width: 322)
            Card { PickedDay() }
        }.onAppear { day.refresh() }
    }
}

struct MonthView: View {
    @ObservedObject var day = Day.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let c = Calendar.current, days = MonthGrid.days(day.month), today = c.startOfDay(for: Date())
        let marked = Set(app.save.reminders.map { c.startOfDay(for: $0.date) })
        VStack(spacing: 6) {
            HStack(spacing: 2) {
                Text(MonthGrid.title(day.month)).font(.system(size: 14, weight: .semibold)).contentTransition(.opacity)
                Spacer()
                if day.picked != today || day.month != MonthGrid.first(today) { Button("Hoy") { day.today() }.buttonStyle(Pill()).transition(.opacity) }
                IconButton(icon: "chevron.left", label: "Mes anterior", size: 12) { day.turn(-1) }
                IconButton(icon: "chevron.right", label: "Mes siguiente", size: 12) { day.turn(1) }
            }.frame(height: 26)
            HStack(spacing: 0) {
                ForEach(Array(MonthGrid.letters().enumerated()), id: \.offset) { _, l in Text(L(l)).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(faint).frame(maxWidth: .infinity) }
            }
            ZStack {
                VStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { w in
                        HStack(spacing: 0) {
                            ForEach(days[(w * 7)..<(w * 7 + 7)], id: \.self) { d in
                                cell(d, today: d == today, on: d == day.picked, inside: c.isDate(d, equalTo: day.month, toGranularity: .month), weekend: c.isDateInWeekend(d), marked: marked.contains(d))
                            }
                        }
                    }
                }.id(day.month).transition(.soft(x: CGFloat(day.way) * 26, scale: 1))
            }.animation(Ease.smooth, value: day.month)
            Spacer(minLength: 0)
        }.animation(Ease.quick, value: day.picked)
    }
    private func cell(_ d: Date, today: Bool, on: Bool, inside: Bool, weekend: Bool, marked: Bool) -> some View {
        let list = day.byDay[d] ?? []
        return Button { day.pick(d) } label: {
            VStack(spacing: 2) {
                Text("\(Calendar.current.component(.day, from: d))").font(.system(size: 12.5, weight: today || on ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(on ? .black : today ? hex(0xFF9F7C) : weekend ? soft : .white)
                    .frame(width: 25, height: 25)
                    .background { if on { Circle().fill(.white) } else if today { Circle().strokeBorder(hex(0xFF9F7C), lineWidth: 1.5) } }
                HStack(spacing: 2.5) {
                    ForEach(Array(list.prefix(marked ? 2 : 3).enumerated()), id: \.offset) { _, e in Circle().fill(e.color).frame(width: 4, height: 4) }
                    if marked { Circle().fill(hex(0xFFD27A)).frame(width: 4, height: 4) }
                }.frame(height: 4)
            }.frame(maxWidth: .infinity).frame(height: 36).contentShape(Rectangle()).opacity(inside ? 1 : 0.32)
        }.buttonStyle(Press()).accessibilityLabel(MonthGrid.day(d) + (list.isEmpty && !marked ? "" : ", \(list.count + (marked ? 1 : 0)) cosas")).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct PickedDay: View {
    @ObservedObject var day = Day.shared
    @ObservedObject var app = NoxApp.shared
    var body: some View {
        let c = Calendar.current, events = day.byDay[day.picked] ?? [], notes = app.save.reminders.filter { c.isDate($0.date, inSameDayAs: day.picked) }
        VStack(alignment: .leading, spacing: 9) {
            Text(L(c.isDateInToday(day.picked) ? "Hoy" : c.isDateInTomorrow(day.picked) ? "Mañana" : MonthGrid.day(day.picked))).font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            if events.isEmpty, notes.isEmpty {
                Text("Nada apuntado.").font(.system(size: 12)).foregroundStyle(soft)
                Spacer(minLength: 0)
            } else {
                ScrollView { VStack(alignment: .leading, spacing: 9) {
                    ForEach(Self.mix(events, notes)) { i in
                        if let e = i.event {
                            row(e.color, e.title, hours(e)) { if let l = e.link, e.end > Date() { Button("Entrar") { NSWorkspace.shared.open(l) }.buttonStyle(Pill()) } }
                        } else if let r = i.note {
                            row(hex(0xFFD27A), r.text, L("Recordatorio, ") + Day.hour.string(from: r.date)) { IconButton(icon: "xmark", label: "Quitar recordatorio", size: 10) { app.save.reminders.removeAll { $0.id == r.id } } }.transition(.soft(x: 24, scale: 1))
                        }
                    }
                }.animation(Ease.smooth, value: notes.map(\.id)) }
            }
            if !day.allowed {
                Text("Conecta tu calendario para ver tus eventos y que te avise antes de cada reunión.").font(.system(size: 11.5)).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
                Button(L(day.denied ? "Abrir Ajustes del Sistema" : "Conectar calendario")) { day.request() }.buttonStyle(Pill(main: true))
            }
            if day.picked >= c.startOfDay(for: Date()) {
                if !day.hint.isEmpty { Text(L(day.hint)).font(.system(size: 11)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
                HStack(spacing: 6) {
                    TextField("Dentista a las 17:00", text: $day.draft).textFieldStyle(.plain).font(.system(size: 12.5)).onSubmit { day.add() }
                    Button { day.add() } label: { Image(systemName: "plus").font(.system(size: 11, weight: .bold)).foregroundStyle(.black).frame(width: 22, height: 22).background(Circle().fill(.white.opacity(day.draft.isEmpty ? 0.35 : 1))) }
                        .buttonStyle(Press()).disabled(day.draft.isEmpty).accessibilityLabel("Añadir recordatorio").help("Añadir recordatorio")
                }.padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 4).background(Capsule().fill(hex(0x212228)))
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    struct Item: Identifiable { let id: String; var event: DayEvent? = nil, note: Reminder? = nil }
    /// Eventos y recordatorios juntos, por hora; lo de todo el día, primero.
    static func mix(_ events: [DayEvent], _ notes: [Reminder]) -> [Item] {
        let a = events.map { ($0.allDay ? Date.distantPast : $0.start, Item(id: $0.id, event: $0)) } + notes.map { ($0.date, Item(id: $0.id.uuidString, note: $0)) }
        return a.enumerated().sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }.map(\.element.1)
    }
    private func hours(_ e: DayEvent) -> String {
        if e.allDay { return "Todo el día" }
        let c = Calendar.current, a = c.isDate(e.start, inSameDayAs: day.picked), b = c.isDate(e.end, inSameDayAs: day.picked)
        if a, b { return Day.hour.string(from: e.start) + L(" a ") + Day.hour.string(from: e.end) }
        return a ? "Desde las " + Day.hour.string(from: e.start) : b ? "Hasta las " + Day.hour.string(from: e.end) : "Todo el día"
    }
    private func row<T: View>(_ color: Color, _ title: String, _ sub: String, @ViewBuilder _ end: () -> T) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 1) { Text(L(title)).font(.system(size: 12.5, weight: .medium)).lineLimit(1); Text(L(sub)).font(.system(size: 11)).foregroundStyle(soft) }.help(L(title))
            Spacer(minLength: 0); end()
        }
    }
}
