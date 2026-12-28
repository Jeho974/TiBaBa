import Charts
import SwiftData
import SwiftUI
import TiBaBaCore

struct BabyGrowthView: View { var body: some View { CareScreen(title: "Croissance") { GrowthContent(child: $0).id($0.uid) } } }

enum GrowthMetric: String, CaseIterable, Identifiable { case weight = "Poids", length = "Taille", head = "Tour de tête"
    var id: String { rawValue }
    var unit: String { self == .weight ? "kg" : "cm" }
    var color: Color { switch self { case .weight: .careA; case .length: .careC; case .head: Tint.clay } }
    func text(_ v: Double) -> String { Format.decimal(v, self == .weight ? 3 : 1) + " " + unit }
}

private struct GrowthContent: View {
    @Environment(AppModel.self) private var model
    let child: Child
    @Query private var items: [GrowthEntry]
    @State private var metric = GrowthMetric.weight
    @State private var edit: GrowthEntry?
    @State private var adding = false
    @State private var touched: Date?
    init(child: Child) { self.child = child; let uid = child.uid; _items = Query(filter: #Predicate { $0.child == uid }, sort: \.date) }
    private func value(_ g: Int?, _ l: Int?, _ h: Int?) -> Double? { switch metric { case .weight: g.map { Double($0) / 1000 }; case .length: l.map { Double($0) / 10 }; case .head: h.map { Double($0) / 10 } } }
    private var points: [(date: Date, value: Double)] {
        let birth = value(child.grams, child.millimeters, child.headMm).map { [(child.birth.date(hour: 0, minute: 0).addingTimeInterval(Double(child.birthMinutes ?? 720) * 60), $0)] } ?? []
        return (birth + items.compactMap { i in value(i.grams, i.millimeters, i.headMm).map { (i.date, $0) } }).sorted { $0.0 < $1.0 }.map { (date: $0.0, value: $0.1) }
    }
    var body: some View {
        let p = points
        VStack(alignment: .leading, spacing: 16) {
            Picker("Mesure", selection: $metric.animation(.snappy)) { ForEach(GrowthMetric.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("growthMetric")
            if let last = p.last {
                let sel = touched.flatMap { t in p.min { abs($0.date.timeIntervalSince(t)) < abs($1.date.timeIntervalSince(t)) } } ?? last
                HStack(alignment: .center, spacing: 12) { VStack(alignment: .leading, spacing: 4) {
                    Text(metric.text(sel.value)).font(.system(size: 44, weight: .medium, design: .serif)).foregroundStyle(metric.color).contentTransition(.numericText()).accessibilityIdentifier("growthLast")
                    Text("\(sel.date.day.formatted()) · \(child.age(on: sel.date.day)?.text ?? "")").font(.subheadline).inkSoft()
                }.accessibilityElement(children: .combine); Spacer(minLength: 0)
                    Button { adding = true } label: { Image(systemName: "plus").font(.title3.weight(.semibold)).foregroundStyle(.white).frame(width: 52, height: 52).background(Tint.roseFill, in: .circle) }.buttonStyle(PressStyle()).accessibilityLabel("Ajouter une mesure").accessibilityIdentifier("addGrowth")
                }
                if p.count > 1 { chart(p) } else { Text("La courbe se dessinera dès la deuxième mesure.").font(.subheadline).inkSoft() }
            } else { EmptyState(art: "tool-pieds", title: "Pas encore de mesure", text: "Recopiez les mesures du carnet de santé après chaque examen."); add }
        }
        if let c = child.corrected(on: model.today) { Notice(text: "Né avant 37 SA. Âge corrigé : \(c.text). C’est celui qu’utilise le médecin pour suivre sa croissance, jusqu’à deux ans.") }
        Notice(text: "TiBaBa montre uniquement les mesures de votre enfant. Les courbes officielles sont dans le carnet de santé : c’est la forme de la courbe dans le temps, lue par un professionnel, qui compte.")
        if let a = Library.article("poidsnn") { ArticleRow(article: a) }
        SourceLink(id: "carnet")
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle("Mesures").padding(.bottom, 6)
                ForEach(items.reversed()) { i in
                    Button { edit = i } label: { HStack(spacing: 14) { VStack(alignment: .leading, spacing: 3) { Text(i.date.day.formatted()).font(.headline).ink(); Text(line(i)).font(.subheadline).inkSoft(); if !i.note.isEmpty { Text(i.note).font(.footnote).inkSoft() } }.multilineTextAlignment(.leading); Spacer(minLength: 0); Image(systemName: "pencil").imageScale(.small).inkSoft() }.padding(.vertical, 10).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }.contentShape(.rect) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("growthRow")
                }
            }
        }
        Color.clear.frame(height: 0).sheet(item: $edit) { GrowthEditor(child: child, target: $0) }.sheet(isPresented: $adding) { GrowthEditor(child: child, target: nil) }
    }
    private var add: some View { Button { adding = true } label: { Label("Ajouter une mesure", systemImage: "plus") }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("addGrowth") }
    private func line(_ i: GrowthEntry) -> String { [i.grams.map { InfantInput.kilos($0) + " kg" }, i.millimeters.map { InfantInput.centimeters($0) + " cm" }, i.headMm.map { "tête " + InfantInput.centimeters($0) + " cm" }].compactMap { $0 }.joined(separator: " · ") }
    private func chart(_ p: [(date: Date, value: Double)]) -> some View {
        let lo = p.map(\.value).min()!, hi = p.map(\.value).max()!, pad = max(metric == .weight ? 0.2 : 1, (hi - lo) * 0.2), color = metric.color
        return Chart {
            ForEach(p, id: \.date) { x in
                LineMark(x: .value("Date", x.date), y: .value(metric.rawValue, x.value)).foregroundStyle(color).lineStyle(.init(lineWidth: 3, lineCap: .round))
                PointMark(x: .value("Date", x.date), y: .value(metric.rawValue, x.value)).foregroundStyle(color).symbolSize(46)
            }
            if let touched { RuleMark(x: .value("Date", touched)).foregroundStyle(Tint.inkSoft.opacity(0.4)).lineStyle(.init(lineWidth: 1)) }
        }
        .chartYScale(domain: (lo - pad)...(hi + pad)).chartXSelection(value: $touched)
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))).foregroundStyle(Tint.inkSoft) } }
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Tint.line); AxisValueLabel().foregroundStyle(Tint.inkSoft) } }
        .chartPlotStyle { $0.padding(.leading, 10) }.dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 230)
        .accessibilityElement().accessibilityLabel("Courbe : \(metric.rawValue)").accessibilityValue("\(p.count) mesures, de \(metric.text(p[0].value)) à \(metric.text(p.last!.value))")
    }
}

/// Champs de mesure communs à la naissance et au suivi.
struct MeasureFields: View {
    @Binding var weight: String; @Binding var length: String; @Binding var head: String
    static func problem(_ w: String, _ l: String, _ h: String) -> String? {
        if !w.isEmpty, InfantInput.grams(w) == nil { return "Indiquez un poids entre 0,3 et 30 kg, par exemple 3,25." }
        if !l.isEmpty, InfantInput.millimeters(l, InfantBounds.millimeters) == nil { return "Indiquez une taille entre 20 et 130 cm." }
        if !h.isEmpty, InfantInput.millimeters(h, InfantBounds.headMm) == nil { return "Indiquez un tour de tête entre 15 et 60 cm." }
        return nil
    }
    var body: some View {
        row("Poids", "3,25", "kg", $weight, "babyWeight"); row("Taille", "50", "cm", $length, "babyLength"); row("Tour de tête", "35", "cm", $head, "babyHead")
        if let p = Self.problem(weight, length, head) { CareError(text: p) }
    }
    private func row(_ t: String, _ p: String, _ u: String, _ v: Binding<String>, _ id: String) -> some View { HStack { Text(t); Spacer(); TextField(p, text: v).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.title3.weight(.semibold)).frame(maxWidth: 110).accessibilityLabel(t).accessibilityIdentifier(id); Text(u).inkSoft() } }
}

private struct GrowthEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: Child, target: GrowthEntry?
    @State private var date: Date
    @State private var weight: String
    @State private var length: String
    @State private var head: String
    @State private var note: String
    init(child: Child, target: GrowthEntry?) {
        self.child = child; self.target = target; _date = State(initialValue: target?.date ?? AppModel.current?.now ?? .now); _note = State(initialValue: target?.note ?? "")
        _weight = State(initialValue: target?.grams.map(InfantInput.kilos) ?? ""); _length = State(initialValue: target?.millimeters.map(InfantInput.centimeters) ?? ""); _head = State(initialValue: target?.headMm.map(InfantInput.centimeters) ?? "")
    }
    var body: some View {
        CareSheet(title: "Mesure", ready: MeasureFields.problem(weight, length, head) == nil && !(weight + length + head).isEmpty, save: save, delete: target.map { t in { context.delete(t); context.commit(model, "Mesure supprimée") } }) {
            Section { DatePicker("Date", selection: $date, in: min(date, child.birth.date(hour: 0))...max(model.now, date), displayedComponents: .date) }
            Section { MeasureFields(weight: $weight, length: $length, head: $head) } footer: { Text("Une seule valeur suffit.") }
            Section { CareNote(text: $note) }
        }
    }
    private func save() -> Bool {
        let g = target ?? GrowthEntry(child: child.uid, date: date); g.date = date; g.grams = InfantInput.grams(weight); g.millimeters = InfantInput.millimeters(length, InfantBounds.millimeters); g.headMm = InfantInput.millimeters(head, InfantBounds.headMm); g.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if target == nil { context.insert(g) }; return context.commit(model, "Mesure enregistrée")
    }
}
