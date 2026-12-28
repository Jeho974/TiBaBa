import SwiftData
import SwiftUI
import TiBaBaCore

struct BabySleepView: View {
    @Environment(AppModel.self) private var model
    @State private var back = 30
    var body: some View { CareScreen(title: "Sommeil") { c in SleepContent(child: c, since: (model.today - back).date(hour: 0), older: { back += 90 }).id(c.uid) } }
}
private struct SleepContent: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: Child, older: () -> Void
    @Query private var items: [SleepEntry]
    @Query private var before: [SleepEntry]
    @State private var edit: SleepEntry?
    @State private var draft: SleepSample?
    @State private var adding = false
    @State private var span = 7
    private let timers = CareTimers.shared
    init(child: Child, since: Date, older: @escaping () -> Void) {
        self.child = child; self.older = older; let uid = child.uid
        _items = Query(filter: #Predicate { $0.child == uid && $0.end >= since }, sort: \.start, order: .reverse)
        var d = FetchDescriptor<SleepEntry>(predicate: #Predicate { $0.child == uid && $0.end < since }); d.fetchLimit = 1; _before = Query(d)
    }
    var body: some View {
        let s = items.map(\.sample), day = CareStats.last24h(at: model.now, sleeps: s)
        toggle
        CareSummary(title: "Dernières 24 heures", stats: [(CareStats.hours(day.sleep), "de sommeil"), (CareStats.hours(day.nap), "en siestes"), (CareStats.hours(day.longest), "plus longue période")], color: Tint.mauve)
        safe
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 14) { SectionTitle("Sa semaine, heure par heure"); SleepWeek(samples: s, today: model.today) }
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Jour après jour")
                DayBars(bars: CareStats.days((model.today - (span - 1))...model.today, sleeps: s).flatMap { [DayBar(day: $0.day, value: $0.nap / 3600, kind: "Siestes"), DayBar(day: $0.day, value: ($0.sleep - $0.nap) / 3600, kind: "Nuit")] }, kinds: [("Siestes", .careB), ("Nuit", .careC)], unit: "heures")
                SpanPicker(span: $span)
                Text("Un sommeil qui passe minuit est réparti sur les deux jours.").font(.footnote).inkSoft()
            }
        }
        CareHistory(items: items, date: { $0.start }, edit: { edit = $0 }, older: before.isEmpty ? nil : older) { e in
            VStack(alignment: .leading, spacing: 2) { Text("\(e.type.title), \(CareStats.hours(e.sample.duration))").font(.headline).ink(); Text(["Jusqu’à \(e.end.timeText)" + (e.end.day == e.start.day ? "" : " le \(e.end.day.formatted(.dayMonth))"), e.wakes > 0 ? Format.plural(e.wakes, "réveil") : "", e.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).inkSoft() }.multilineTextAlignment(.leading)
        }
        .sheet(item: $edit) { SleepEditor(child: child.uid, target: $0, draft: nil) }.sheet(isPresented: $adding) { SleepEditor(child: child.uid, target: nil, draft: draft) }
    }
    private var toggle: some View {
        let live = timers[child.uid]
        return VStack(spacing: 16) {
            Image("tool-lune").resizable().scaledToFit().frame(height: 96).accessibilityHidden(true)
            if let since = live.sleepStart {
                TimelineView(.periodic(from: .now, by: 1)) { t in VStack(spacing: 2) { Text(Format.clock(t.date.timeIntervalSince(since))).font(.system(size: 56, weight: .medium, design: .serif).monospacedDigit()).ink().accessibilityIdentifier("sleepClock"); Text("\(child.title) dort depuis \(since.timeText)" + (live.wakes > 0 ? ", \(Format.plural(live.wakes, "réveil"))" : "")).font(.subheadline).inkSoft() } }
                Button("Bébé est réveillé") { stop() }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x7A5796))).accessibilityIdentifier("sleepStop")
                Flow(spacing: 10) { Button("Bref réveil") { timers.wake(child: child.uid) }.buttonStyle(SoftButtonStyle(fill: Tint.surface, text: Tint.mauve)); Button("Annuler") { timers.clearSleep(child: child.uid); model.publish(context) }.buttonStyle(SoftButtonStyle(fill: Tint.surface, text: Tint.mauve)) }
            } else {
                Text(items.first.map { "Réveillé \(CareStats.ago($0.end, now: model.now))" } ?? "Prêt pour noter un dodo").font(.display(.title3)).ink().multilineTextAlignment(.center)
                Button("Bébé s’endort") { timers.startSleep(child: child.uid); model.publish(context) }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x7A5796))).accessibilityIdentifier("sleepStart")
                Button { draft = nil; adding = true } label: { Label("Noter un sommeil passé", systemImage: "pencil") }.buttonStyle(SoftButtonStyle(fill: Tint.surface, text: Tint.mauve)).accessibilityIdentifier("addSleep")
            }
        }.padding(20).frame(maxWidth: .infinity).background(Tint.lilac, in: .rect(cornerRadius: 32, style: .continuous)).sensoryFeedback(.impact, trigger: live.sleepStart)
    }
    /// Un sommeil trop long ou qui en recouvre un autre est relu avant d’être enregistré.
    private func stop() {
        guard let start = timers[child.uid].sleepStart else { return }
        let now = Date.now, s = SleepSample(start: start, end: now, kind: .suggested(hour: Calendar.current.component(.hour, from: start)), wakes: timers[child.uid].wakes)
        if s.duration > InfantBounds.sleepHours.upperBound * 3600 || CareStats.overlaps(s, with: items.map(\.sample)) { draft = s; adding = true; return }
        context.insert(SleepEntry(child: child.uid, sample: s)); if context.commit(model, "Sommeil enregistré") { timers.clearSleep(child: child.uid); model.publish(context) }
    }
    private var safe: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Dormir en sécurité", systemImage: "bed.double.fill").font(.display(.title3, .semibold)).foregroundStyle(Tint.sage)
            ForEach(["Toujours sur le dos, même pour la sieste.", "Matelas ferme, lit à barreaux, turbulette.", "Rien d’autre dans le lit : ni oreiller, ni couverture, ni peluche.", "Chambre entre 18 et 20\u{00A0}°C, dans celle des parents les six premiers mois.", "Pas de partage du lit."], id: \.self) { t in Label(t, systemImage: "checkmark").font(.subheadline).ink() }
            if let a = Library.article("dodosur") { NavigationLink(value: ToolRoute.article(a)) { Text("Lire l’article").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.sage).frame(minHeight: 44) } }
            SourceLink(id: "couchage")
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.sageSoft, in: .rect(cornerRadius: 28, style: .continuous))
    }
}

/// Sept lignes de 24 heures. Chaque trait est un sommeil.
private struct SleepWeek: View {
    let samples: [SleepSample], today: Day
    var body: some View {
        let parts = samples.flatMap { s in CareStats.split(s.start, s.end).map { (day: $0.day, start: $0.start, end: $0.end, night: s.kind == .night) } }
        VStack(spacing: 6) {
            ForEach((0..<7).map { today - $0 }, id: \.self) { d in
                HStack(spacing: 10) {
                    Text(["L", "M", "M", "J", "V", "S", "D"][d.isoWeekday - 1]).font(.caption.weight(d == today ? .bold : .regular)).foregroundStyle(d == today ? Tint.mauve : Tint.inkSoft).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(width: 22)
                    GeometryReader { g in
                        let from = d.date(hour: 0), length = (d + 1).date(hour: 0).timeIntervalSince(from)
                        ZStack(alignment: .leading) {
                            Capsule().fill(Tint.sunken)
                            ForEach(Array(parts.filter { $0.day == d }.enumerated()), id: \.offset) { _, p in Capsule().fill(p.night ? Color.careC : Color.careB).frame(width: max(3, g.size.width * p.end.timeIntervalSince(p.start) / length)).offset(x: g.size.width * p.start.timeIntervalSince(from) / length) }
                        }
                    }.frame(height: 18)
                }.accessibilityElement().accessibilityLabel(d.formatted(.full)).accessibilityValue("\(CareStats.hours(parts.filter { $0.day == d }.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) })) de sommeil")
            }
            HStack { ForEach(["0 h", "6 h", "12 h", "18 h", "24 h"], id: \.self) { h in Text(h).font(.caption2).inkSoft(); if h != "24 h" { Spacer() } } }.padding(.leading, 32).accessibilityHidden(true)
        }
    }
}
private struct SleepEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: String, target: SleepEntry?, fromTimer: Bool
    @Query private var all: [SleepEntry]
    @State private var start: Date
    @State private var end: Date
    @State private var kind: SleepKind
    @State private var wakes: Int
    @State private var note: String
    init(child: String, target: SleepEntry?, draft: SleepSample?) {
        self.child = child; self.target = target; fromTimer = draft != nil
        let now = AppModel.current?.now ?? .now, s = target?.sample ?? draft ?? SleepSample(start: now.addingTimeInterval(-3600), end: now, kind: .suggested(hour: Calendar.current.component(.hour, from: now.addingTimeInterval(-3600))))
        _start = State(initialValue: s.start); _end = State(initialValue: s.end); _kind = State(initialValue: s.kind); _wakes = State(initialValue: s.wakes); _note = State(initialValue: target?.note ?? "")
        let from = s.start.addingTimeInterval(-4 * 86_400); _all = Query(filter: #Predicate { $0.child == child && $0.start >= from })
    }
    private var problem: String? {
        if end <= start { return "Le réveil doit être après l’endormissement." }
        if end.timeIntervalSince(start) > InfantBounds.sleepHours.upperBound * 3600 { return "Plus de 24 heures : vérifiez les dates." }
        if CareStats.overlaps(.init(start: start, end: end, kind: kind), with: all.filter { $0 !== target }.map(\.sample)) { return "Un autre sommeil est déjà noté sur ce créneau." }
        return nil
    }
    var body: some View {
        CareSheet(title: "Sommeil", ready: problem == nil, save: save, delete: target.map { t in { context.delete(t); if context.commit(model, "Sommeil supprimé") { model.publish(context) } } }) {
            Section { Picker("Type", selection: $kind) { ForEach(SleepKind.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented); DatePicker("Endormi à", selection: $start, in: ...max(model.now, start)); DatePicker("Réveillé à", selection: $end, in: ...max(model.now, end)); if let problem { CareError(text: problem) } else { LabeledContent("Durée", value: CareStats.hours(end.timeIntervalSince(start))) } }
            Section { Stepper(value: $wakes, in: 0...20) { LabeledContent("Réveils", value: "\(wakes)") }; CareNote(text: $note) }
        }
    }
    private func save() -> Bool {
        let s = SleepSample(start: start, end: end, kind: kind, wakes: wakes), n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let target { target.sample = s; target.note = n } else { context.insert(SleepEntry(child: child, sample: s, note: n)) }
        guard context.commit(model, "Sommeil enregistré") else { return false }
        if fromTimer { CareTimers.shared.clearSleep(child: child) }; model.publish(context); return true
    }
}
