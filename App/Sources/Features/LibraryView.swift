import SwiftData
import SwiftUI
import TiBaBaCore

/// Bibliothèque : recherche, thèmes, période, durée de lecture et favoris.
struct LibraryView: View {
    @ScaledMetric(relativeTo: .title3) private var cardWidth: CGFloat = 208
    enum Length: String, CaseIterable, Identifiable { case any = "Toutes", short = "1 min", medium = "2 min et plus"; var id: String { rawValue } }
    let moment: LibraryMoment
    var start: String?
    @Query(filter: #Predicate<SavedItem> { $0.kind == "article" }) private var saved: [SavedItem]
    @State private var search = ""
    @State private var section: String?
    @State private var now = false
    @State private var favorites = false
    @State private var length = Length.any
    private static let sections: [(String, Int)] = { var o: [String] = [], n: [String: Int] = [:]; for a in Library.articles { if n[a.section] == nil { o.append(a.section) }; n[a.section, default: 0] += 1 }; return o.map { ($0, n[$0]!) } }()
    private var filtering: Bool { !search.isEmpty || section != nil || now || favorites || length != .any }
    private var results: [Article] {
        let keys = favorites ? Set(saved.map(\.key)) : []
        return (search.isEmpty ? Library.articles : Library.searchArticles(search)).filter { a in
            (section == nil || a.section == section) && (!now || moment.fits(a)) && (!favorites || keys.contains(a.id)) && (length == .any || (length == .short) == (a.minutes < 2))
        }
    }
    var body: some View {
        let list = filtering ? results : []
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                if search.isEmpty {
                    HStack(spacing: 8) { VStack(alignment: .leading, spacing: 6) { Text("La bibliothèque").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); Text("\(Library.articles.count) articles courts, chacun avec ses sources.").inkSoft() }; Spacer(minLength: 0); Image("tool-carnet").resizable().scaledToFit().frame(width: 96).accessibilityHidden(true) }
                }
                ScrollView(.horizontal) { HStack(spacing: 8) {
                    chip(moment.title, now) { now.toggle() }.accessibilityIdentifier("filterNow"); chip("Favoris", favorites) { favorites.toggle() }.accessibilityIdentifier("filterFavorites")
                    Menu { Picker("Thème", selection: $section) { Text("Tous les thèmes").tag(String?.none); ForEach(Self.sections, id: \.0) { Text($0.0).tag(String?.some($0.0)) } } } label: { pill(section ?? "Thème", section != nil, "chevron.down") }.accessibilityIdentifier("filterSection")
                    Menu { Picker("Lecture", selection: $length) { ForEach(Length.allCases) { Text($0.rawValue).tag($0) } } } label: { pill(length == .any ? "Durée" : length.rawValue, length != .any, "chevron.down") }
                    if filtering { chip("Tout effacer", false) { section = nil; now = false; favorites = false; length = .any; search = "" } }
                }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
                if filtering {
                    Text(Format.plural(list.count, "article")).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).accessibilityIdentifier("articleCount")
                    if list.isEmpty { EmptyState(art: "tool-lotus", title: favorites ? "Pas encore de favori" : "Rien sur ce sujet", text: favorites ? "Touchez le signet dans un article pour le garder ici." : "Essayez un mot plus simple, ou notez la question pour votre prochain rendez-vous.") }
                    LazyVStack(alignment: .leading, spacing: 0) { ForEach(list) { ArticleRow(article: $0) } }
                } else { home }
            }.padding(20)
        }.paper().navigationTitle("Bibliothèque").navigationBarTitleDisplayMode(.inline).searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Sommeil, congé, vaccin…")
        .onAppear { if let start, section == nil { section = start } }
    }
    @ViewBuilder private var home: some View {
        let mine = Library.articles.filter { moment.fits($0) }, picks = Array(mine.enumerated().filter { ($0.offset + moment.seed) % max(1, mine.count / 8) == 0 }.prefix(8).map(\.element))
        if !picks.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(moment.title)
                ScrollView(.horizontal) { HStack(alignment: .top, spacing: 12) { ForEach(picks) { a in
                    NavigationLink(value: ToolRoute.article(a)) { VStack(alignment: .leading, spacing: 10) { Image(systemName: a.icon).font(.title2).foregroundStyle(a.theme.accent); Spacer(minLength: 10); Text(a.title).font(.display(.title3, .semibold)).ink(); Text(a.summary).font(.footnote).inkSoft().lineLimit(4); Text("\(a.minutes) min").font(.caption.weight(.semibold)).foregroundStyle(a.theme.accent) }.multilineTextAlignment(.leading).padding(18).frame(width: min(290, cardWidth), alignment: .leading).frame(minHeight: 200).background(a.theme.fill, in: .rect(cornerRadius: 28, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine)
                } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
            }
        }
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle("Tous les thèmes")
            ForEach(Self.sections, id: \.0) { s, n in
                Button { withAnimation(.snappy) { section = s } } label: { HStack { Text(s).font(.headline).ink().multilineTextAlignment(.leading); Spacer(); Text("\(n)").font(.subheadline).inkSoft(); Image(systemName: "chevron.right").imageScale(.small).inkSoft() }.frame(minHeight: 50).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }.contentShape(.rect) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("section-" + s)
            }
        }
    }
    private func chip(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View { Button { withAnimation(.snappy) { action() } } label: { pill(t, on, nil) }.buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : []) }
    private func pill(_ t: String, _ on: Bool, _ icon: String?) -> some View { HStack(spacing: 5) { Text(t); if let icon { Image(systemName: icon).imageScale(.small) } }.font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Tint.ink).padding(.horizontal, 15).frame(minHeight: 44).background(on ? Tint.roseFill : Tint.surface, in: .capsule) }
}

/// Moment de vie qui sert à proposer les bons articles.
enum LibraryMoment: Hashable {
    case week(Int, Int), age(Int)
    var title: String { switch self { case let .week(w, _): "À \(w) SA"; case .age: "En ce moment" } }
    var seed: Int { switch self { case let .week(w, d): w * 7 + d; case let .age(d): d } }
    func fits(_ a: Article) -> Bool { switch self { case let .week(w, _): a.fits(week: w); case let .age(d): a.fits(ageWeeks: d / 7) } }
}
extension StoryTheme { var accent: Color { switch self { case .baby, .newborn, .care: Tint.rose; case .mother, .wellbeing, .partner: Tint.mauve; case .food, .prepare, .admin: Tint.clay; case .prevention: Tint.sage } } }

struct ArticleRow: View {
    let article: Article
    var body: some View {
        NavigationLink(value: ToolRoute.article(article)) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: article.icon).font(.body).foregroundStyle(article.theme.accent).frame(width: 42, height: 42).background(article.theme.fill, in: .circle)
                VStack(alignment: .leading, spacing: 3) { Text(article.title).font(.headline).ink(); Text(article.summary).font(.subheadline).inkSoft().lineLimit(2); Text("\(article.section) · \(article.minutes) min").font(.caption.weight(.semibold)).foregroundStyle(article.theme.accent) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }.padding(.vertical, 12).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1).padding(.leading, 56) }.contentShape(.rect)
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("article-" + article.id)
    }
}

struct ArticleView: View {
    let article: Article
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: article.icon).font(.system(size: 34)).foregroundStyle(article.theme.accent).accessibilityHidden(true)
                Text(article.title).font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Flow(spacing: 14) { Label("\(article.minutes) min de lecture", systemImage: "clock"); Label(article.periodText, systemImage: "calendar") }.font(.footnote).inkSoft()
                Text(article.summary).font(.display(.title3, .regular)).inkSoft().lineSpacing(4)
                Rectangle().fill(article.theme.accent).frame(width: 44, height: 3)
                ForEach(Array(article.paragraphs.enumerated()), id: \.offset) { _, p in Text(p).font(.system(.body, design: .serif)).ink().lineSpacing(7) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(article.refs.count > 1 ? "Sources" : "Source").font(.headline).ink()
                    ForEach(article.refs, id: \.self) { SourceLink(id: $0) }
                    Text("Sources contrôlées le \(date). \(article.validation).").font(.footnote).inkSoft().accessibilityIdentifier("articleValidation")
                    if article.refs.contains(where: { Reference.get($0)?.readInFull == false }) { Text("Une des sources n’a pu être contrôlée que sur des extraits.").font(.footnote).inkSoft() }
                }
                Notice(text: "Information générale. Votre médecin ou votre sage-femme connaît votre situation.")
                let near = Library.related(to: article)
                if !near.isEmpty { VStack(alignment: .leading, spacing: 0) { SectionTitle("À lire aussi"); ForEach(near) { ArticleRow(article: $0) } } }
            }.padding(24)
        }.paper().navigationTitle(article.section).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .primaryAction) { SaveButton(kind: "article", key: article.id) } }
    }
    private var date: String { let p = article.checked.split(separator: "-").compactMap { Int($0) }; return p.count == 3 ? Day(p[0], p[1], p[2]).formatted() : article.checked }
}
