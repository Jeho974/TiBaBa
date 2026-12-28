import ActivityKit
import SwiftUI
import TiBaBaCore
import WidgetKit

@main struct TiBaBaWidgets: WidgetBundle {
    var body: some Widget { TermWidget(); SizeWidget(); AppointmentWidget(); ContractionLive() }
}

struct Entry: TimelineEntry { let date: Date, snapshot: WidgetSnapshot?; var status: Pregnancy.Status? { snapshot?.pregnancy.status(on: Day(date)) } }

struct Provider: TimelineProvider {
    /// Exemple fictif montré dans la galerie de widgets.
    static var sample: WidgetSnapshot { .init(pregnancy: Pregnancy(dating: .lastPeriod(Day(.now) - 150, cycle: 28)), nextAppointmentTitle: "Échographie", nextAppointmentDate: (Day(.now) + 6).date(hour: 9, minute: 30)) }
    func placeholder(in c: Context) -> Entry { Entry(date: .now, snapshot: Self.sample) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now, snapshot: c.isPreview ? Self.sample : SharedStore.read())) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let s = SharedStore.read(), today = Day(.now)
        completion(Timeline(entries: [Entry(date: .now, snapshot: s)] + (1...7).map { Entry(date: (today + $0).date(hour: 0), snapshot: s) }, policy: .atEnd))
    }
}

private let womb = LinearGradient(colors: [Color(hex: 0xF0A79C), Color(hex: 0xC2587C), Color(hex: 0x6E3560)], startPoint: .topLeading, endPoint: .bottomTrailing)
private struct Missing: View { var body: some View { VStack(spacing: 6) { Image(systemName: "heart").font(.title2); Text("Ouvrez TiBaBa pour commencer").font(.caption).multilineTextAlignment(.center) }.foregroundStyle(Tint.rose).containerBackground(Tint.paper, for: .widget) } }

struct TermWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "terme", provider: Provider()) { TermView(entry: $0) }.configurationDisplayName("Mon terme").description("Semaine en cours et progression.").supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]) }
}
private struct TermView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    var body: some View {
        if let s = entry.status {
            switch family {
            case .accessoryInline: Text("\(s.amenorrhea) · J\(s.daysRemaining >= 0 ? "−" : "+")\(abs(s.daysRemaining))")
            case .accessoryCircular: Gauge(value: s.progress) { Text("SA") } currentValueLabel: { Text("\(s.weeks)").font(.system(.title2, design: .serif)) }.gaugeStyle(.accessoryCircular).containerBackground(.clear, for: .widget).accessibilityLabel("\(s.weeks) semaines d’aménorrhée")
            case .accessoryRectangular: VStack(alignment: .leading, spacing: 3) { Text(s.amenorrhea).font(.system(.headline, design: .serif)); ProgressView(value: s.progress); Text(left(s)).font(.caption) }.containerBackground(.clear, for: .widget)
            case .systemMedium:
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(s.monthLabel).font(.caption.weight(.semibold)).opacity(0.9); Text(s.amenorrhea).font(.system(.title, design: .serif, weight: .medium)).minimumScaleFactor(0.6).lineLimit(1); Spacer(minLength: 0); bar(s); Text(left(s)).font(.caption)
                    }
                    BabyImage(week: s.weeks).frame(width: 136).padding(.vertical, -6)
                }.foregroundStyle(.white).containerBackground(womb, for: .widget)
            default:
                ZStack(alignment: .bottomLeading) {
                    BabyImage(week: s.weeks).frame(height: 104).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).offset(x: 12, y: -12)
                    VStack(alignment: .leading, spacing: 4) { Text(s.amenorrhea).font(.system(.title3, design: .serif, weight: .semibold)).minimumScaleFactor(0.7).lineLimit(1); bar(s); Text(left(s)).font(.caption2) }
                }.foregroundStyle(.white).shadow(color: Color(hex: 0x4A1D38).opacity(0.4), radius: 3).containerBackground(womb, for: .widget)
            }
        } else { Missing() }
    }
    private func left(_ s: Pregnancy.Status) -> String { s.daysRemaining >= 0 ? "Encore \(Format.plural(s.daysRemaining, "jour"))" : "\(Format.plural(-s.daysRemaining, "jour")) après le terme" }
    private func bar(_ s: Pregnancy.Status) -> some View { GeometryReader { g in Capsule().fill(.white.opacity(0.32)).overlay(alignment: .leading) { Capsule().fill(.white).frame(width: g.size.width * s.progress) } }.frame(height: 5).accessibilityHidden(true) }
}

struct SizeWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "taille", provider: Provider()) { SizeView(entry: $0) }.configurationDisplayName("Taille de bébé").description("Une comparaison qui change chaque semaine.").supportedFamilies([.systemSmall]) }
}
private struct SizeView: View {
    let entry: Entry
    var body: some View {
        if let s = entry.status {
            let g = Growth.at(week: s.weeks)
            VStack(alignment: .leading, spacing: 2) {
                if let c = SizeGuide.pick(entry.snapshot?.sizes ?? SizeKind.allCases, week: s.weeks) { Image(c.art).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity); Text(c.name.prefix(1).uppercased() + c.name.dropFirst()).font(.system(.headline, design: .serif)).foregroundStyle(Tint.ink).lineLimit(2).minimumScaleFactor(0.8); Text([g.lengthText, "en moyenne"].compactMap { $0 }.joined(separator: " ")).font(.caption2).foregroundStyle(Tint.inkSoft) }
                else { Text("Encore invisible").font(.system(.headline, design: .serif)).foregroundStyle(Tint.ink) }
            }.widgetURL(URL(string: "tibaba://bebe")).containerBackground(Tint.sand, for: .widget)
        } else { Missing() }
    }
}

struct AppointmentWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "rendezvous", provider: Provider()) { NextView(entry: $0) }.configurationDisplayName("Prochain rendez-vous").description("Date et heure du prochain rendez-vous.").supportedFamilies([.systemSmall, .accessoryRectangular]) }
}
private struct NextView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    var body: some View {
        if let snap = entry.snapshot {
            let d = snap.nextAppointmentDate.flatMap { $0 >= entry.date ? $0 : nil }, title = snap.hideDetails ? "Rendez-vous" : snap.nextAppointmentTitle ?? "Rendez-vous"
            Group {
                if let d {
                    let day = Day(d), n = day - Day(entry.date), when = n == 0 ? "Aujourd’hui" : n == 1 ? "Demain" : "Dans \(n) jours"
                    if family == .accessoryRectangular { VStack(alignment: .leading) { Text(title).font(.headline).lineLimit(1); Text(when); Text(day.formatted(.dayMonth) + ", " + time(d)).font(.caption) } }
                    else { VStack(alignment: .leading, spacing: 2) { Text(when).font(.caption.weight(.semibold)).foregroundStyle(Tint.rose); Text("\(day.components.day)").font(.system(size: 44, weight: .medium, design: .serif)).foregroundStyle(Tint.ink); Text(day.formatted(.dayMonth).split(separator: " ").last.map(String.init) ?? "").font(.subheadline).foregroundStyle(Tint.ink); Spacer(minLength: 0); Text(title).font(.caption.weight(.semibold)).foregroundStyle(Tint.ink).lineLimit(2); Text(time(d)).font(.caption2).foregroundStyle(Tint.inkSoft) }.frame(maxWidth: .infinity, alignment: .leading) }
                } else { Text("Aucun rendez-vous prévu").font(.system(.subheadline, design: .serif)).foregroundStyle(Tint.ink) }
            }.widgetURL(URL(string: "tibaba://agenda")).containerBackground(Tint.surface, for: .widget)
        } else { Missing() }
    }
    private func time(_ d: Date) -> String { d.formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR"))) }
}

struct ContractionLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ContractionAttributes.self) { c in
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) { Text(c.state.runningSince == nil ? "Entre deux contractions" : "Contraction en cours").font(.subheadline); timer(c.state).font(.system(.largeTitle, design: .serif).monospacedDigit()) }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) { Text(Format.plural(c.state.count, "contraction")).font(.headline); if let i = c.state.averageInterval { Text("toutes les \(Format.duration(i))").font(.caption) } }
            }.foregroundStyle(.white).padding(18).activityBackgroundTint(Color(hex: 0x6E3560)).activitySystemActionForegroundColor(.white).widgetURL(URL(string: "tibaba://contractions"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "waveform.path").font(.title2).foregroundStyle(Color(hex: 0xF2A3BC)).padding(.leading, 6) }
                DynamicIslandExpandedRegion(.center) { VStack { Text(c.state.runningSince == nil ? "Repos" : "Contraction").font(.caption); timer(c.state).font(.system(.title, design: .serif).monospacedDigit()).multilineTextAlignment(.center) } }
                DynamicIslandExpandedRegion(.trailing) { Text("\(c.state.count)").font(.title2.weight(.semibold)).padding(.trailing, 6) }
                DynamicIslandExpandedRegion(.bottom) { if let i = c.state.averageInterval, let d = c.state.averageDuration { Text("Durée \(Format.duration(d)) · intervalle \(Format.duration(i))").font(.caption) } }
            } compactLeading: { Image(systemName: "waveform.path").foregroundStyle(Color(hex: 0xF2A3BC)) } compactTrailing: { timer(c.state).font(.caption.monospacedDigit()).frame(maxWidth: 46) } minimal: { Text("\(c.state.count)").foregroundStyle(Color(hex: 0xF2A3BC)) }.widgetURL(URL(string: "tibaba://contractions"))
        }
    }
    @ViewBuilder private func timer(_ s: ContractionAttributes.ContentState) -> some View { if let d = s.runningSince ?? s.lastEnd { Text(d, style: .timer) } else { Text("0:00") } }
}
