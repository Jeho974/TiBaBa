import WidgetKit
import SwiftUI
struct E: TimelineEntry { let date: Date }
struct P: TimelineProvider {
    func placeholder(in c: Context) -> E { E(date: .now) }
    func getSnapshot(in c: Context, completion: @escaping (E) -> Void) { completion(E(date: .now)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<E>) -> Void) { completion(Timeline(entries: [E(date: .now)], policy: .never)) }
}
@main struct TiBaBaWidgets: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "w", provider: P()) { _ in Text("TiBaBa").containerBackground(.clear, for: .widget) } } }
