import Charts
import SwiftData
import SwiftUI
import TiBaBaCore

extension EnvironmentValues { @Entry var lifeLine = LifeLine(current: nil) }

/// Donne l’enfant affiché à un écran, et permet d’en changer s’il y en a plusieurs.
struct WithChild<Content: View>: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query(sort: [SortDescriptor(\Child.birthOrdinal, order: .reverse), SortDescriptor(\Child.order)]) private var children: [Child]
    @Query private var journeys: [Journey]
    var switcher = true
    @ViewBuilder let content: (Child) -> Content
    private var active: Child? { children.first { $0.uid == journeys.first?.activeChild } ?? children.first }
    var body: some View {
        if let c = active {
            if switcher, children.count > 1 {
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(children) { k in
                    let on = k.uid == c.uid
                    Button { withAnimation(.snappy) { journeys.first?.activeChild = k.uid }; if context.commit(model) { model.publish(context) } } label: { Text(k.title).font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Tint.ink).padding(.horizontal, 16).frame(minHeight: 44).background(on ? Tint.roseFill : Tint.surface, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("child-\(k.order)")
                } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
            }
            content(c)
        } else { EmptyState(art: "tool-biberon", title: "Aucun enfant enregistré", text: "Déclarez une naissance ou ajoutez un enfant depuis les réglages.") }
    }
}

/// Écran de soin : un seul défilement, un titre, l’enfant choisi.
struct CareScreen<Content: View>: View {
    @Environment(AppModel.self) private var model
    let title: String
    @ViewBuilder let content: (Child) -> Content
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 26) { TimelineView(.everyMinute) { _ in VStack(alignment: .leading, spacing: 26) { WithChild(content: content) } } }.padding(20).padding(.bottom, 10) }
            .paper().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .primaryAction) { Button { withAnimation { model.night.toggle() } } label: { Image(systemName: model.night ? "moon.fill" : "moon") }.accessibilityLabel(model.night ? "Quitter le mode nuit" : "Mode nuit, écran sombre").accessibilityIdentifier("nightMode") } }
    }
}

/// Un jour, une valeur, une catégorie : histogramme commun aux repas, aux changes et au sommeil.
struct DayBar: Identifiable { let day: Day, value: Double, kind: String; var id: String { "\(day.ordinal)-\(kind)" } }
struct DayBars: View {
    let bars: [DayBar], kinds: [(String, Color)], unit: String
    var digits = 0
    var body: some View {
        let days = Array(Set(bars.map(\.day))).sorted(), total = bars.reduce(0) { $0 + $1.value }, lab = max(1, Int((Double(days.count) / 7).rounded(.up)))
        VStack(alignment: .leading, spacing: 10) {
            if kinds.count > 1 { Flow(spacing: 14) { ForEach(kinds, id: \.0) { n, c in HStack(spacing: 6) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 12, height: 12); Text(n).font(.caption).inkSoft() } } } }
            Chart(bars) { b in BarMark(x: .value("Jour", String(b.day.ordinal)), y: .value(unit, b.value), width: .ratio(0.62)).foregroundStyle(by: .value("Type", b.kind)).cornerRadius(4) }
                .chartForegroundStyleScale(domain: kinds.map(\.0), range: kinds.map(\.1)).chartLegend(.hidden)
                .chartXScale(domain: days.map { String($0.ordinal) })
                .chartXAxis { AxisMarks(values: days.enumerated().filter { (days.count - 1 - $0.offset) % lab == 0 }.map { String($0.element.ordinal) }) { v in AxisValueLabel { if let s = v.as(String.self), let o = Int(s) { Text(label(Day(ordinal: o), count: days.count)).font(.caption2).foregroundStyle(Tint.inkSoft) } } } }
                .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Tint.line); AxisValueLabel().foregroundStyle(Tint.inkSoft) } }
                .chartYScale(domain: .automatic(includesZero: true)).frame(height: 180)
                .accessibilityElement().accessibilityLabel("Graphique sur \(Format.plural(days.count, "jour"))").accessibilityValue("En moyenne \(Format.decimal(total / Double(max(1, days.count)), 1)) \(unit) par jour")
        }
    }
    private func label(_ d: Day, count: Int) -> String { count <= 7 ? ["L", "M", "M", "J", "V", "S", "D"][d.isoWeekday - 1] : "\(d.components.day)/\(d.components.month)" }
}

struct CareStat: View {
    let value: String, label: String; var color = Tint.rose
    var body: some View { VStack(alignment: .leading, spacing: 2) { Text(value).font(.display(.title2, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6); Text(label).font(.caption).inkSoft().fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) }
}
/// Résumé des dernières 24 heures.
struct CareSummary: View {
    let title: String, stats: [(String, String)]; var color = Tint.rose
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.subheadline.weight(.semibold)).inkSoft()
            let l = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
            l { ForEach(stats, id: \.1) { CareStat(value: $0.0, label: $0.1, color: color) } }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).surface()
    }
}

/// Historique groupé par jour. Toucher une ligne la modifie.
struct CareHistory<Item: Identifiable, Row: View>: View {
    @Environment(AppModel.self) private var model
    let items: [Item], date: (Item) -> Date, edit: (Item) -> Void, older: (() -> Void)?
    @ViewBuilder let row: (Item) -> Row
    private var groups: [(Day, [Item])] { Dictionary(grouping: items) { date($0).day }.sorted { $0.key > $1.key }.map { ($0.key, $0.value.sorted { date($0) > date($1) }) } }
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 18) {
            SectionTitle("Historique")
            if items.isEmpty { Text("Rien de noté pour l’instant.").font(.subheadline).inkSoft() }
            ForEach(groups, id: \.0) { d, list in
                VStack(alignment: .leading, spacing: 0) {
                    Text(d == model.today ? "Aujourd’hui" : d == model.today - 1 ? "Hier" : d.formatted(.full).capitalizedFirst).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).padding(.bottom, 4)
                    ForEach(list) { i in Button { edit(i) } label: { HStack(spacing: 14) { Text(date(i).timeText).font(.headline.monospacedDigit()).ink().frame(minWidth: 58, alignment: .leading); row(i); Spacer(minLength: 0); Image(systemName: "pencil").imageScale(.small).inkSoft() }.frame(minHeight: 52).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }.contentShape(.rect) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityHint("Modifier").accessibilityIdentifier("careRow") }
                }
            }
            if let older { Button("Voir plus ancien", action: older).buttonStyle(SoftButtonStyle()).frame(maxWidth: .infinity) }
        }
    }
}

/// Feuille de saisie commune : annuler, enregistrer, supprimer.
struct CareSheet<Content: View>: View {
    let title: String; var ready = true
    let save: () -> Bool; var delete: (() -> Void)?
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            Form { Group { content; if delete != nil { Section { Button("Supprimer", role: .destructive) { confirm = true }.foregroundStyle(Tint.alert).accessibilityIdentifier("deleteCare") } } }.listRowBackground(Tint.surface) }
                .scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively).paper().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { if save() { dismiss() } }.disabled(!ready).accessibilityIdentifier("saveCare") } }
                .confirmationDialog("Supprimer cette note ?", isPresented: $confirm, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { dismiss(); delete?() } }
        }.tint(Tint.rose).presentationDetents([.large])
    }
}
struct CareNote: View { @Binding var text: String; var body: some View { TextField("Note facultative", text: $text, axis: .vertical).lineLimit(1...5).accessibilityIdentifier("careNote") } }
struct CareError: View { let text: String; var body: some View { Label(text, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Tint.alert).accessibilityIdentifier("careError") } }

extension Color {
    /// Couleurs de données, distinctes en clair et en sombre.
    static let careA = Color(light: 0xA8476A, dark: 0xF2A3BC), careB = Color(light: 0xD9A05B, dark: 0xE9C08F), careC = Color(light: 0x745190, dark: 0xB79BE0)
}
