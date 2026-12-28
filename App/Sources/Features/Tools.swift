import SwiftData
import SwiftUI
import TiBaBaCore

enum ToolRoute: Hashable {
    case kicks, contractions, checklist(ChecklistKind), names, leave, countdown, warnings, numbers, nutrition, wellbeing, article(Article), premature, partner, sources, scans, dossier
    case stories, gallery, birth, memories, agenda, feeds, diapers, sleep, growth, vaccines, recovery
    var isCare: Bool { switch self { case .feeds, .diapers, .sleep, .growth, .vaccines, .recovery: true; default: false } }
}

struct ToolDestination: View {
    let route: ToolRoute, profile: Profile, pregnancy: Pregnancy
    @Environment(AppModel.self) private var model
    @Environment(\.lifeLine) private var life
    private var parent: Bool { model.phase == .parent }
    private var moment: LibraryMoment { if parent, let b = life.births.max() { return .age(max(0, model.today - b)) }; let s = pregnancy.status(on: model.today); return .week(s.guideWeek, s.days) }
    var body: some View {
        switch route {
        case .kicks: KicksView()
        case .contractions: ContractionsView(profile: profile, pregnancy: pregnancy)
        case let .checklist(k): ChecklistView(kind: k)
        case .names: NamesView()
        case .leave: LeaveView(profile: profile, pregnancy: pregnancy)
        case .countdown: CountdownView(pregnancy: pregnancy)
        case .warnings: WarningsView(profile: profile, parent: parent)
        case .numbers: NumbersView(profile: profile, parent: parent)
        case .nutrition: NutritionView()
        case .wellbeing: LibraryView(moment: moment)
        case let .article(a): ArticleView(article: a)
        case .premature: PrematureView(pregnancy: pregnancy)
        case .partner: PartnerView(profile: profile, pregnancy: pregnancy)
        case .sources: SourcesView()
        case .scans: ScansView(pregnancy: pregnancy)
        case .dossier: DossierView(pregnancy: pregnancy)
        case .stories: StoryLibrary()
        case .gallery: EchoGallery(week: parent ? 0 : pregnancy.status(on: model.today).guideWeek)
        case .birth: BirthView(profile: profile, pregnancy: pregnancy)
        case .memories: MemoriesView()
        case .agenda: AgendaView(profile: profile, pregnancy: pregnancy, embedded: true)
        case .feeds: FeedsView()
        case .diapers: DiapersView()
        case .sleep: BabySleepView()
        case .growth: BabyGrowthView()
        case .vaccines: VaccinesView()
        case .recovery: RecoveryView(profile: profile)
        }
    }
}

struct ToolsView: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \CheckItem.order) private var items: [CheckItem]
    @Query private var favorites: [FavoriteName]

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.toolPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    urgent
                    HStack(spacing: 12) {
                        hero("Mouvements", "Compter les coups", "tool-pieds", .kicks, Tint.blush)
                        hero("Contractions", "Chronométrer", "tool-chrono", .contractions, Tint.lilac)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        SectionTitle("Ma consultation")
                        line("Résumé à montrer", "Questions, mesures et symptômes notés", "tool-bulle", .dossier)
                        line("Échographies", "Les mesures de votre compte rendu", "tool-parchemin", .scans)
                    }
                    partner
                    prepare
                    names
                    VStack(alignment: .leading, spacing: 4) {
                        SectionTitle("Comprendre")
                        line("Alimentation", "Oui, prudence ou à éviter", "tool-assiette", .nutrition)
                        line("Bibliothèque", "\(Library.articles.count) articles sourcés", "tool-lotus", .wellbeing)
                        line("Lire une échographie", "Galerie d’images de synthèse", "tool-appareil", .gallery)
                        line("Prématurité", "Repères et signes à connaître", "tool-biberon", .premature)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        SectionTitle("S’organiser")
                        line("Démarches", progressText(.admin), "tool-dossier", .checklist(.admin))
                        line("Congés", "Maternité, paternité, naissance", "tool-calendrier", .leave)
                        line("Personnes à prévenir", progressText(.people), "tool-enveloppe", .checklist(.people))
                        if BirthRules.canDeclare(pregnancy, on: model.today) { line("Bébé est né", "Passer à la vie avec bébé", "tool-pieds", .birth) }
                        line("Compte à rebours", "\(max(0, pregnancy.status(on: model.today).daysRemaining)) jours", "tool-sablier", .countdown)
                    }
                }.padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 30)
            }
            .paper().navigationTitle("Outils")
            .navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
        }
    }
    private var urgent: some View {
        NavigationLink(value: ToolRoute.warnings) {
            HStack(spacing: 14) {
                Image(systemName: "phone.fill").font(.title3).foregroundStyle(.white).frame(width: 46, height: 46).background(Tint.alertFill, in: .circle)
                VStack(alignment: .leading, spacing: 2) { Text("Quand appeler ?").font(.headline).ink(); Text("Signes d’alerte et numéros utiles").font(.subheadline).inkSoft() }
                Spacer(); Image(systemName: "chevron.right").foregroundStyle(Tint.alert)
            }.multilineTextAlignment(.leading).padding(14).background(Tint.alertSoft, in: .rect(cornerRadius: 24, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityIdentifier("warnings")
    }
    private func hero(_ t: String, _ d: String, _ art: String, _ r: ToolRoute, _ fill: Color) -> some View {
        NavigationLink(value: r) {
            VStack(alignment: .leading, spacing: 2) {
                Image(art).resizable().scaledToFit().frame(height: 118).frame(maxWidth: .infinity)
                Text(t).font(.display(.title3, .semibold)).ink().lineLimit(1).minimumScaleFactor(0.7); Text(d).font(.footnote).inkSoft()
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(fill, in: .rect(cornerRadius: 30, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier(art)
    }
    private var prepare: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Préparer l’arrivée")
            ScrollView(.horizontal) {
                HStack(spacing: 22) {
                    dial(.bag, "tool-valise"); dial(.shopping, "tool-biberon"); dial(.room, "tool-lune"); dial(.birthplan, "tool-parchemin")
                }.padding(.horizontal, 20)
            }.scrollIndicators(.hidden).padding(.horizontal, -20)
        }
    }
    private func ratio(_ k: ChecklistKind) -> (done: Int, all: Int) { let l = items.filter { $0.list == k.rawValue }; return (l.filter(\.done).count, l.count) }
    private func progressText(_ k: ChecklistKind) -> String { let r = ratio(k); return r.all == 0 ? "À commencer" : "\(r.done) sur \(r.all)" }
    @ScaledMetric(relativeTo: .footnote) private var dialWidth = 112.0
    private func dial(_ k: ChecklistKind, _ art: String) -> some View {
        let r = ratio(k), f = r.all == 0 ? 0 : Double(r.done) / Double(r.all)
        return NavigationLink(value: ToolRoute.checklist(k)) {
            VStack(spacing: 8) {
                ZStack { Circle().stroke(Tint.line, lineWidth: 5); Circle().trim(from: 0, to: f).stroke(Tint.rose, style: .init(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)); Image(art).resizable().scaledToFit().padding(15) }.frame(width: 108, height: 108).padding(3)
                Text(k.title).font(.footnote.weight(.semibold)).ink().multilineTextAlignment(.center).lineLimit(2, reservesSpace: true).frame(width: min(dialWidth, 190))
                Text("\(r.done) sur \(r.all)").font(.caption).inkSoft()
            }
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier(k.rawValue)
    }
    private var names: some View {
        NavigationLink(value: ToolRoute.names) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Trouver son prénom").font(.display(.title2)).ink()
                    Text(favorites.isEmpty ? "Origines, sens et coups de cœur" : favorites.sorted { $0.rating > $1.rating }.prefix(3).map(\.name).joined(separator: ", ")).font(.subheadline).inkSoft()
                }.multilineTextAlignment(.leading)
                Spacer(minLength: 0); Image("tool-cubes").resizable().scaledToFit().frame(width: 124)
            }.padding(.leading, 22).padding(.trailing, 10).padding(.vertical, 12).background(LinearGradient(colors: [Tint.sand, Tint.blush], startPoint: .leading, endPoint: .trailing), in: .rect(cornerRadius: 30, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("names")
    }
    private func line(_ t: String, _ d: String, _ art: String, _ r: ToolRoute) -> some View {
        NavigationLink(value: r) {
            HStack(spacing: 16) {
                Image(art).resizable().scaledToFit().frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).ink(); Text(d).font(.subheadline).inkSoft() }.multilineTextAlignment(.leading)
                Spacer(); Image(systemName: "chevron.right").imageScale(.small).inkSoft()
            }.padding(.vertical, 7).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1).padding(.leading, 74) }
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier(art)
    }
    private var partner: some View {
        NavigationLink(value: ToolRoute.partner) {
            VStack(spacing: 6) {
                Image("tool-coeurs").resizable().scaledToFit().frame(height: 84)
                Text(profile.partnerName.isEmpty ? "L’espace du deuxième parent" : "L’espace \(profile.partnerName.withDe)").font(.display(.title2)).foregroundStyle(.white)
                Text("Quoi dire, quoi faire, quoi préparer.").font(.subheadline).foregroundStyle(.white.opacity(0.92))
            }.multilineTextAlignment(.center).padding(18).frame(maxWidth: .infinity).background(LinearGradient(colors: [Color(hex: 0x6E4A86), Color(hex: 0xA8476A)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 34, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("partnerSpace")
    }
}
