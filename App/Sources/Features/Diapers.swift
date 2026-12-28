import SwiftData
import SwiftUI
import TiBaBaCore

struct DiapersView: View {
    @Environment(AppModel.self) private var model
    @State private var back = 30
    var body: some View { CareScreen(title: "Changes") { c in DiapersContent(child: c, since: (model.today - back).date(hour: 0), older: { back += 90 }).id(c.uid) } }
}
extension DiaperKind { var icon: String { switch self { case .wet: "drop.fill"; case .dirty: "leaf.fill"; case .mixed: "drop.halffull" } } }

private struct DiapersContent: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: Child, older: () -> Void
    @Query private var items: [DiaperEntry]
    @Query private var before: [DiaperEntry]
    @State private var edit: DiaperEntry?
    @State private var adding = false
    @State private var span = 7
    init(child: Child, since: Date, older: @escaping () -> Void) {
        self.child = child; self.older = older; let uid = child.uid
        _items = Query(filter: #Predicate { $0.child == uid && $0.date >= since }, sort: \.date, order: .reverse)
        var d = FetchDescriptor<DiaperEntry>(predicate: #Predicate { $0.child == uid && $0.date < since }); d.fetchLimit = 1; _before = Query(d)
    }
    var body: some View {
        let s = items.map(\.sample), day = CareStats.last24h(at: model.now, diapers: s)
        VStack(alignment: .leading, spacing: 14) {
            Text("Noter un change").font(.display(.title2)).ink().accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) { ForEach(DiaperKind.allCases) { k in
                Button { add(k) } label: { VStack(spacing: 8) { Image(systemName: k.icon).font(.title); Text(k.title).font(.headline).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(Tint.clay).frame(maxWidth: .infinity, minHeight: 104).background(Tint.surface, in: .rect(cornerRadius: 26, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityLabel("Noter maintenant : \(k.title)").accessibilityIdentifier("diaper-" + k.rawValue)
            } }
            Button { adding = true } label: { Label("À une autre heure", systemImage: "clock") }.buttonStyle(SoftButtonStyle(fill: Tint.surface, text: Tint.clay))
        }.padding(20).background(Tint.sand, in: .rect(cornerRadius: 32, style: .continuous)).sensoryFeedback(.success, trigger: items.count)
        if let l = items.first { Label { Text("Dernier change \(CareStats.ago(l.date, now: model.now)), \(l.type.title.lowercased())").font(.headline).ink() } icon: { Image(systemName: "clock").foregroundStyle(Tint.clay) }.accessibilityIdentifier("lastDiaper") }
        CareSummary(title: "Dernières 24 heures", stats: [("\(day.diapers)", day.diapers > 1 ? "changes" : "change"), ("\(day.wet)", "avec urines"), ("\(day.dirty)", "avec selles")], color: Tint.clay)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle("Jour après jour")
                DayBars(bars: CareStats.days((model.today - (span - 1))...model.today, diapers: s).flatMap { d in [DayBar(day: d.day, value: Double(d.diapers - d.dirty), kind: "Urines"), DayBar(day: d.day, value: Double(d.diapers - d.wet), kind: "Selles"), DayBar(day: d.day, value: Double(d.wet + d.dirty - d.diapers), kind: "Mixte")] }, kinds: [("Urines", .careB), ("Selles", .careA), ("Mixte", .careC)], unit: "changes")
                SpanPicker(span: $span)
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Notice(text: "Le nombre de selles varie beaucoup d’un bébé à l’autre. Des selles blanches ou décolorées, du sang ou des couches peu mouillées demandent un avis médical.", icon: "phone")
            if let a = Library.article("sellesnn") { ArticleRow(article: a) }; if let a = Library.article("couche") { ArticleRow(article: a) }
            SourceLink(id: "selles")
        }
        CareHistory(items: items, date: { $0.date }, edit: { edit = $0 }, older: before.isEmpty ? nil : older) { d in
            HStack(spacing: 10) { Image(systemName: d.type.icon).foregroundStyle(Tint.clay).frame(width: 24); VStack(alignment: .leading) { Text(d.type.title).font(.headline).ink(); if !d.note.isEmpty { Text(d.note).font(.subheadline).inkSoft() } }.multilineTextAlignment(.leading) }
        }
        .sheet(item: $edit) { DiaperEditor(child: child.uid, target: $0) }.sheet(isPresented: $adding) { DiaperEditor(child: child.uid, target: nil) }
    }
    private func add(_ k: DiaperKind) { context.insert(DiaperEntry(child: child.uid, sample: .init(date: model.now, kind: k))); if context.commit(model, "Change noté à \(model.now.timeText)") { model.publish(context) } }
}
private struct DiaperEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: String, target: DiaperEntry?
    @State private var date: Date
    @State private var kind: DiaperKind
    @State private var note: String
    init(child: String, target: DiaperEntry?) { self.child = child; self.target = target; _date = State(initialValue: target?.date ?? AppModel.current?.now ?? .now); _kind = State(initialValue: target?.type ?? .wet); _note = State(initialValue: target?.note ?? "") }
    var body: some View {
        CareSheet(title: "Change", save: save, delete: target.map { t in { context.delete(t); if context.commit(model, "Change supprimé") { model.publish(context) } } }) {
            Section { Picker("Contenu", selection: $kind) { ForEach(DiaperKind.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented); DatePicker("Heure", selection: $date, in: ...max(model.now, date)) }
            Section { CareNote(text: $note) }
        }
    }
    private func save() -> Bool {
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let target { target.date = date; target.kind = kind.rawValue; target.note = n } else { context.insert(DiaperEntry(child: child, sample: .init(date: date, kind: kind), note: n)) }
        guard context.commit(model, "Change enregistré") else { return false }; model.publish(context); return true
    }
}
