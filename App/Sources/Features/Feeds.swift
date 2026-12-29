import SwiftData
import SwiftUI
import TiBaBaCore

struct FeedsView: View {
    @Environment(AppModel.self) private var model
    @State private var back = 30
    var body: some View { CareScreen(title: "Repas") { c in FeedsContent(child: c, since: (model.today - back).date(hour: 0), older: { back += 90 }).id(c.uid) } }
}

private enum FeedTarget: Identifiable { case new(FeedKind), edit(FeedEntry), finish(FeedSample)
    var id: String { switch self { case let .new(k): "new-" + k.rawValue; case let .edit(e): "\(e.persistentModelID.hashValue)"; case .finish: "finish" } }
}

private struct FeedsContent: View {
    enum Metric: String, CaseIterable { case count = "Nombre", time = "Durée", ml = "Quantité" }
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: Child, older: () -> Void
    @Query private var feeds: [FeedEntry]
    @Query private var before: [FeedEntry]
    @State private var target: FeedTarget?
    @State private var metric = Metric.count
    @State private var span = 7
    private let timers = CareTimers.shared
    init(child: Child, since: Date, older: @escaping () -> Void) {
        self.child = child; self.older = older; let uid = child.uid
        _feeds = Query(filter: #Predicate { $0.child == uid && $0.start >= since }, sort: \.start, order: .reverse)
        var d = FetchDescriptor<FeedEntry>(predicate: #Predicate { $0.child == uid && $0.start < since }); d.fetchLimit = 1; _before = Query(d)
    }
    private var live: BreastTimer { timers[child.uid].breast }

    var body: some View {
        let samples = feeds.map(\.sample), day = CareStats.last24h(at: model.now, feeds: samples)
        breast
        bottle
        if let l = feeds.first { Label { Text("\(l.type.title) \(CareStats.ago(l.start, now: model.now))" + (l.type == .bottle ? l.ml.map { ", \($0) ml" } ?? "" : l.lastSide.map { ", côté \($0 == .left ? "gauche" : "droit")" } ?? "")).font(.headline).ink() } icon: { Image(systemName: "clock").foregroundStyle(Tint.rose) }.accessibilityIdentifier("lastFeed") }
        CareSummary(title: "Dernières 24 heures", stats: [("\(day.feeds)", day.feeds > 1 ? "tétées" : "tétée"), (CareStats.hours(day.breastSeconds), "au sein"), ("\(day.bottles)", day.bottles > 1 ? "biberons" : "biberon"), ("\(day.ml) ml", "au biberon")])
        if !feeds.isEmpty { chart(samples) }
        Notice(text: "Un nouveau-né mange à la demande, souvent et de façon irrégulière. TiBaBa note ce que vous indiquez, sans fixer ni quantité ni rythme. Si bébé refuse de boire ou mouille peu ses couches, demandez un avis le jour même.")
        SourceLink(id: "allaitement")
        CareHistory(items: feeds, date: { $0.start }, edit: { target = .edit($0) }, older: before.isEmpty ? nil : older) { f in
            VStack(alignment: .leading, spacing: 2) { Text(f.type.title).font(.headline).ink(); Text(detail(f)).font(.subheadline).inkSoft() }.multilineTextAlignment(.leading)
        }
        .sheet(item: $target) { t in FeedEditor(child: child.uid, target: { if case let .edit(e) = t { e } else { nil } }(), kind: { if case let .new(k) = t { k } else { .breast } }(), draft: { if case let .finish(s) = t { s } else { nil } }(), last: feeds.first { $0.type == .bottle }) }
    }
    private func detail(_ f: FeedEntry) -> String {
        var p: [String] = []
        if f.type == .breast { if f.left > 0 { p.append("Gauche \(CareStats.hours(f.left))") }; if f.right > 0 { p.append("Droite \(CareStats.hours(f.right))") }; if p.isEmpty { p.append("Durée non notée") } } else { p.append(f.ml.map { "\($0) ml" } ?? "Quantité non notée"); if !f.milk.isEmpty { p.append(f.milk) } }
        if !f.note.isEmpty { p.append(f.note) }; return p.joined(separator: " · ")
    }

    private var breast: some View {
        let next = feeds.first { $0.type == .breast }?.lastSide?.other
        return VStack(spacing: 16) {
            TimelineView(.periodic(from: .now, by: 1)) { t in
                VStack(spacing: 4) {
                    Text(Format.clock(live.seconds(at: t.date))).font(.system(size: 60, weight: .medium, design: .serif).monospacedDigit()).ink().accessibilityIdentifier("feedClock")
                    Text(live.isEmpty ? next.map { "Dernière fois à \($0 == .left ? "droite" : "gauche"). Proposer \($0 == .left ? "la gauche" : "la droite") ?" } ?? "Touchez le côté pour commencer" : live.running == nil ? "En pause" : "Gauche\u{00A0}\(Format.clock(live.seconds(.left, at: t.date))) · Droite\u{00A0}\(Format.clock(live.seconds(.right, at: t.date)))").font(.subheadline).inkSoft().multilineTextAlignment(.center)
                    if live.forgotten(at: t.date) { Notice(text: "Ce chronomètre tourne depuis plus de quatre heures. La durée est arrêtée à quatre heures : vérifiez-la avant d’enregistrer.", icon: "exclamationmark.circle") }
                }
            }
            HStack(spacing: 14) { side(.left, next); side(.right, next) }
            if !live.isEmpty {
                HStack(spacing: 12) {
                    if live.running != nil { Button("Pause") { timers.pauseBreast(child: child.uid) }.buttonStyle(SoftButtonStyle()) }
                    Button("Terminer") { finish() }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("feedEnd")
                }
            }
        }.padding(20).frame(maxWidth: .infinity).background(Tint.blush, in: .rect(cornerRadius: 32, style: .continuous))
    }
    private func side(_ s: BreastSide, _ next: BreastSide?) -> some View {
        let on = live.running == s, hint = live.isEmpty && next == s
        return Button { withAnimation(.snappy) { timers.startBreast(s, child: child.uid) } } label: {
            VStack(spacing: 6) { Image(systemName: on ? "waveform" : "play.fill").font(.title2).symbolEffect(.variableColor, isActive: on); Text(s.title).font(.display(.title3, .semibold)) }
                .foregroundStyle(on || hint ? .white : Tint.rose).frame(maxWidth: .infinity, minHeight: 104).background(on || hint ? Tint.roseFill : Tint.surface, in: .rect(cornerRadius: 28, style: .continuous))
        }.buttonStyle(PressStyle()).sensoryFeedback(.impact, trigger: on).accessibilityLabel("Sein \(s == .left ? "gauche" : "droit")").accessibilityValue(on ? "En cours" : "").accessibilityHint(on ? "" : live.isEmpty ? "Démarre la tétée" : "Change de côté").accessibilityIdentifier("side-" + s.rawValue)
    }
    private var bottle: some View {
        Flow(spacing: 10) {
            Button { target = .new(.bottle) } label: { Label("Noter un biberon", systemImage: "plus") }.buttonStyle(SoftButtonStyle(fill: Tint.sand, text: Tint.clay)).accessibilityIdentifier("addBottle")
            Button { target = .new(.breast) } label: { Label("Tétée passée", systemImage: "pencil") }.buttonStyle(SoftButtonStyle()).accessibilityIdentifier("addFeed")
        }
    }
    private func finish() {
        guard let s = live.finish(at: .now) else { return }
        if live.forgotten(at: .now) { target = .finish(s); return }
        context.insert(FeedEntry(child: child.uid, sample: s))
        if context.commit(model, "Tétée enregistrée") { timers.clearBreast(child: child.uid); model.publish(context) }
    }
    private func chart(_ s: [FeedSample]) -> some View {
        let days = CareStats.days((model.today - (span - 1))...model.today, feeds: s)
        let bars: [DayBar], kinds: [(String, Color)], unit: String
        switch metric {
        case .count: bars = days.flatMap { [DayBar(day: $0.day, value: Double($0.feeds), kind: "Tétées"), DayBar(day: $0.day, value: Double($0.bottles), kind: "Biberons")] }; kinds = [("Tétées", .careA), ("Biberons", .careB)]; unit = "repas"
        case .time: bars = days.map { DayBar(day: $0.day, value: ($0.breastSeconds / 60).rounded(), kind: "Au sein") }; kinds = [("Au sein", .careA)]; unit = "minutes"
        case .ml: bars = days.map { DayBar(day: $0.day, value: Double($0.ml), kind: "Biberons") }; kinds = [("Biberons", .careB)]; unit = "ml"
        }
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Jour après jour")
            Picker("Mesure", selection: $metric.animation(.snappy)) { ForEach(Metric.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            DayBars(bars: bars, kinds: kinds, unit: unit); SpanPicker(span: $span)
        }
    }
}
struct SpanPicker: View { @Binding var span: Int; var body: some View { Picker("Période", selection: $span.animation(.snappy)) { Text("7 jours").tag(7); Text("30 jours").tag(30) }.pickerStyle(.segmented) } }

private struct FeedEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: String, target: FeedEntry?, fromTimer: Bool
    @State private var kind: FeedKind
    @State private var start: Date
    @State private var left: Int
    @State private var right: Int
    @State private var ml: String
    @State private var milk: String
    @State private var note: String
    init(child: String, target: FeedEntry?, kind: FeedKind, draft: FeedSample?, last: FeedEntry?) {
        self.child = child; self.target = target; fromTimer = draft != nil
        let s = target?.sample ?? draft
        _kind = State(initialValue: s?.kind ?? kind); _start = State(initialValue: s?.start ?? (AppModel.current?.now ?? .now)); _left = State(initialValue: Int(((s?.left ?? 0) / 60).rounded())); _right = State(initialValue: Int(((s?.right ?? 0) / 60).rounded()))
        _ml = State(initialValue: s?.ml.map(String.init) ?? ""); _milk = State(initialValue: target?.milk ?? last?.milk ?? ""); _note = State(initialValue: target?.note ?? "")
    }
    private var amount: Int? { Int(ml.trimmingCharacters(in: .whitespaces)) }
    private var problem: String? { kind == .bottle && !ml.isEmpty && amount.map({ InfantBounds.bottleMl.contains($0) }) != true ? "Indiquez une quantité entre 1 et 500 ml." : nil }
    var body: some View {
        CareSheet(title: kind.title, ready: problem == nil, save: save, delete: target.map { t in { context.delete(t); if context.commit(model, "Repas supprimé") { model.publish(context) } } }) {
            Section { Picker("Type", selection: $kind.animation()) { ForEach(FeedKind.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented); DatePicker("Heure", selection: $start, in: ...max(model.now, start)) }
            if kind == .breast {
                Section { minutes("Côté gauche", $left); minutes("Côté droit", $right) } footer: { Text("Les durées sont facultatives.") }
            } else {
                Section {
                    HStack { Text("Quantité"); Spacer(); TextField("0", text: $ml).keyboardType(.numberPad).multilineTextAlignment(.trailing).font(.title3.weight(.semibold)).frame(maxWidth: 90).accessibilityLabel("Quantité en millilitres").accessibilityIdentifier("bottleMl"); Text("ml").inkSoft() }
                    HStack { step("−10", -10); step("+10", 10); step("+30", 30) }
                    if let problem { CareError(text: problem) }
                    HStack { Text("Type de lait"); Spacer(); TextField("Maternel, 1er âge…", text: $milk).multilineTextAlignment(.trailing).accessibilityLabel("Type de lait") }
                } footer: { Text("Notez ce que bébé a bu. Aucune quantité n’est proposée par l’app.") }
            }
            Section { CareNote(text: $note) }
        }
    }
    private func minutes(_ t: String, _ v: Binding<Int>) -> some View { Stepper(value: v, in: InfantBounds.feedMinutes) { HStack { Text(t); Spacer(); Text("\(v.wrappedValue) min").font(.headline).foregroundStyle(Tint.rose) } } }
    private func step(_ t: String, _ d: Int) -> some View { Button(t) { ml = String(min(500, max(1, (amount ?? 0) + d))) }.buttonStyle(SoftButtonStyle(fill: Tint.sand, text: Tint.clay)).accessibilityLabel(d > 0 ? "Ajouter \(d) millilitres" : "Retirer 10 millilitres") }
    private func save() -> Bool {
        let l = kind == .breast ? Double(left * 60) : 0, r = kind == .breast ? Double(right * 60) : 0
        let s = FeedSample(kind: kind, start: start, end: start.addingTimeInterval(l + r), left: l, right: r, ml: kind == .bottle ? amount : nil), m = kind == .bottle ? milk.trimmingCharacters(in: .whitespaces) : "", n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let target { target.sample = s; target.milk = m; target.note = n } else { context.insert(FeedEntry(child: child, sample: s, milk: m, note: n)) }
        guard context.commit(model, "Repas enregistré") else { return false }
        if fromTimer { CareTimers.shared.clearBreast(child: child) }; model.publish(context); return true
    }
}
