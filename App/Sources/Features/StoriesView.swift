import SwiftData
import SwiftUI
import TiBaBaCore

/// Rangée d’histoires du jour. Un cercle plein de couleur signale une histoire pas encore lue.
struct StoryRow: View {
    let stories: [Story]
    @Environment(AppModel.self) private var model
    @Query private var viewed: [ViewedStory]
    @State private var open: Story?
    var body: some View {
        let seen = Set(viewed.map(\.key))
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Vos histoires du jour").font(.display(.title2)).ink().accessibilityAddTraits(.isHeader); Spacer()
                NavigationLink(value: ToolRoute.stories) { Text("Gardées").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).frame(minWidth: 44, minHeight: 44, alignment: .trailing) }.accessibilityLabel("Histoires gardées et déjà lues").accessibilityIdentifier("storyLibrary")
            }
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(stories.enumerated()), id: \.element.id) { i, s in
                        let new = !seen.contains(s.id)
                        Button { open = s } label: {
                            VStack(spacing: 8) {
                                StoryArt(name: s.pages[0].art, week: s.week).padding(11).frame(width: 78, height: 78).background(s.theme.fill, in: .circle).padding(5)
                                    .overlay { Circle().stroke(new ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xF0A79C), Color(hex: 0xA8476A), Color(hex: 0x7A5796)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Tint.line), lineWidth: new ? 3 : 1.5) }
                                Text(s.theme.title).font(.caption.weight(.semibold)).ink().lineLimit(1).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            }.frame(minWidth: 90)
                        }.buttonStyle(PressStyle()).accessibilityElement(children: .ignore).accessibilityLabel("\(s.theme.title) : \(s.title)").accessibilityValue(new ? "Nouvelle" : "Déjà lue").accessibilityAddTraits(.isButton).accessibilityIdentifier("story-\(i)")
                    }
                }.padding(.horizontal, 20).padding(.vertical, 2)
            }.scrollIndicators(.hidden).padding(.horizontal, -20)
        }
        .fullScreenCover(item: $open) { StoryPlayer(stories: stories, story: $0) }
    }
}

struct StoryArt: View {
    let name: String, week: Int
    var body: some View { if name == "semaine" { BabyImage(week: week) } else { Image(name).resizable().scaledToFit().accessibilityHidden(true) } }
}
extension StoryTheme {
    var fill: Color { switch self { case .baby, .newborn, .care: Tint.blush; case .mother, .wellbeing, .partner: Tint.lilac; case .food, .prepare, .admin: Tint.sand; case .prevention: Tint.sageSoft } }
    var colors: [Color] { switch self {
        case .baby, .newborn, .care: [Color(hex: 0x8E3A5C), Color(hex: 0x4A1D38)]
        case .mother, .wellbeing, .partner: [Color(hex: 0x6E4A86), Color(hex: 0x33204A)]
        case .food, .prepare, .admin: [Color(hex: 0x8C5035), Color(hex: 0x45241F)]
        case .prevention: [Color(hex: 0x3F6350), Color(hex: 0x1D332B)] } }
}

/// Lecteur plein écran : on touche à droite pour avancer, à gauche pour revenir. Rien n’avance tout seul.
struct StoryPlayer: View {
    let stories: [Story]
    @State var story: Story
    @State private var page = 0
    @State private var article: Article?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(AppModel.self) private var model
    private var index: Int { stories.firstIndex { $0.id == story.id } ?? 0 }
    private var last: Bool { page == story.pages.count - 1 }
    var body: some View {
        let p = story.pages[min(page, story.pages.count - 1)]
        ZStack {
            LinearGradient(colors: story.theme.colors, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            GeometryReader { g in
                HStack(spacing: 0) { Color.clear.contentShape(.rect).frame(width: g.size.width * 0.32).onTapGesture { back() }; Color.clear.contentShape(.rect).onTapGesture { forward() } }
            }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) { ForEach(story.pages.indices, id: \.self) { i in Capsule().fill(.white.opacity(i <= page ? 1 : 0.32)).frame(height: 4) } }.accessibilityElement().accessibilityLabel("Page \(page + 1) sur \(story.pages.count)").accessibilityIdentifier("storyProgress")
                HStack(spacing: 4) {
                    Text(story.theme.title).font(.subheadline.weight(.semibold)); Spacer()
                    StorySave(key: story.id)
                    ShareLink(item: story.shareText) { Image(systemName: "square.and.arrow.up").font(.headline).frame(width: 44, height: 44) }.accessibilityLabel("Partager cette histoire")
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44) }.accessibilityLabel("Fermer").accessibilityIdentifier("closeStory")
                }.padding(.top, 8)
                ViewThatFits(in: .vertical) { content(p); ScrollView { content(p) } }.frame(maxHeight: .infinity)
                if last {
                    VStack(alignment: .leading, spacing: 6) {
                        if let id = story.article, let a = Library.article(id) { Button { article = a } label: { Label("Lire l’article complet", systemImage: "text.page") }.buttonStyle(SoftButtonStyle(fill: .white, text: story.theme.colors[0])).accessibilityIdentifier("storyArticle") }
                        if let r = Reference.get(story.ref) { Link(destination: r.url) { Label("\(r.publisher) : \(r.title)", systemImage: "checkmark.seal").font(.footnote).multilineTextAlignment(.leading).frame(minHeight: 44) } }
                    }.transition(.opacity)
                }
                HStack { nav("chevron.left", "Page précédente", page > 0 || index > 0, back).accessibilityIdentifier("storyBack"); Spacer(); Text("Histoire \(index + 1) sur \(stories.count)").font(.caption.weight(.semibold)).opacity(0.85); Spacer(); nav(last && index == stories.count - 1 ? "checkmark" : "chevron.right", last && index == stories.count - 1 ? "Terminer" : "Page suivante", true, forward).accessibilityIdentifier("storyNext") }.padding(.top, 8)
            }.padding(.horizontal, 20).padding(.vertical, 12)
        }
        .foregroundStyle(.white).environment(\.colorScheme, .dark).sensoryFeedback(.selection, trigger: page)
        .gesture(DragGesture(minimumDistance: 40).onEnded { g in if g.translation.height > 90, abs(g.translation.height) > abs(g.translation.width) { dismiss() } else if abs(g.translation.width) > 50 { if g.translation.width < 0 { forward() } else { back() } } })
        .task(id: story.id) { mark() }
        .sheet(item: $article) { a in NavigationStack { ArticleView(article: a).navigationDestination(for: ToolRoute.self) { if case let .article(b) = $0 { ArticleView(article: b) } }.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { article = nil } } } }.tint(Tint.rose) }
    }
    private func content(_ p: StoryPage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            StoryArt(name: p.art, week: story.week).frame(height: page == 0 ? 220 : 130).frame(maxWidth: .infinity).padding(.vertical, 10)
            if !p.title.isEmpty { Text(p.title).font(.display(page == 0 ? .largeTitle : .title)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
            Text(p.text).font(.system(.title3, design: .serif)).lineSpacing(7).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).id("\(story.id)-\(page)").transition(.opacity).allowsHitTesting(false)
    }
    private func nav(_ icon: String, _ label: String, _ on: Bool, _ action: @escaping () -> Void) -> some View { Button(action: action) { Image(systemName: icon).font(.headline).frame(width: 50, height: 50).background(.white.opacity(on ? 0.18 : 0.06), in: .circle).opacity(on ? 1 : 0.4) }.disabled(!on).accessibilityLabel(label) }
    private func move(_ f: () -> Void) { if reduce { f() } else { withAnimation(.smooth(duration: 0.3)) { f() } } }
    private func forward() { if !last { move { page += 1 } } else if index + 1 < stories.count { move { story = stories[index + 1]; page = 0 } } else { dismiss() } }
    private func back() { if page > 0 { move { page -= 1 } } else if index > 0 { move { story = stories[index - 1]; page = 0 } } }
    private func mark() {
        let key = story.id
        if let v = try? context.fetch(FetchDescriptor<ViewedStory>(predicate: #Predicate { $0.key == key })).first { v.date = model.now } else { context.insert(ViewedStory(key: key, date: model.now)) }
        context.commit(model)
    }
}
private struct StorySave: View {
    let key: String
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query private var items: [SavedItem]
    init(key: String) { self.key = key; _items = Query(filter: #Predicate { $0.kind == "story" && $0.key == key }) }
    var body: some View {
        let on = !items.isEmpty
        Button { if on { items.forEach(context.delete) } else { context.insert(SavedItem(kind: "story", key: key)) }; context.commit(model) } label: { Image(systemName: on ? "bookmark.fill" : "bookmark").font(.headline).frame(width: 44, height: 44) }.accessibilityLabel(on ? "Retirer des histoires gardées" : "Garder cette histoire").accessibilityIdentifier("saveStory").sensoryFeedback(.selection, trigger: on)
    }
}

/// Histoires gardées et historique de lecture.
struct StoryLibrary: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query(filter: #Predicate<SavedItem> { $0.kind == "story" }, sort: \.addedAt, order: .reverse) private var saved: [SavedItem]
    @Query(sort: \ViewedStory.date, order: .reverse) private var viewed: [ViewedStory]
    @State private var open: Story?
    @State private var clear = false
    var body: some View {
        let kept = saved.compactMap { Stories.resolve($0.key) }, history = viewed.prefix(60).compactMap { v in Stories.resolve(v.key).map { (v.date, $0) } }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                Text("Vos histoires").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                if kept.isEmpty { EmptyState(art: "tool-coeurs", title: "Rien de gardé pour l’instant", text: "Touchez le signet pendant une histoire pour la retrouver ici.") }
                else { VStack(alignment: .leading, spacing: 6) { SectionTitle("Gardées"); ForEach(kept) { s in row(s, "", kept) } } }
                if !history.isEmpty { VStack(alignment: .leading, spacing: 6) { SectionTitle("Déjà lues", action: ("Effacer", { clear = true })); ForEach(history, id: \.1.id) { d, s in row(s, d.day == model.today ? "Aujourd’hui" : d.day.formatted(.dayMonth), history.map(\.1)) } } }
            }.padding(20)
        }.paper().navigationTitle("Histoires").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $open) { StoryPlayer(stories: [$0], story: $0) }
        .confirmationDialog("Effacer l’historique ?", isPresented: $clear, titleVisibility: .visible) { Button("Effacer", role: .destructive) { viewed.forEach(context.delete); context.commit(model) } } message: { Text("Les histoires gardées restent en place.") }
    }
    private func row(_ s: Story, _ detail: String, _ all: [Story]) -> some View {
        Button { open = s } label: {
            HStack(spacing: 14) { StoryArt(name: s.pages[0].art, week: s.week).padding(6).frame(width: 56, height: 56).background(s.theme.fill, in: .circle); VStack(alignment: .leading, spacing: 2) { Text(s.title).font(.headline).ink(); Text([s.theme.title, detail].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(minLength: 0) }.frame(minHeight: 64)
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine)
    }
}
