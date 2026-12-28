import SwiftData
import SwiftUI
import TiBaBaCore

/// Navigation après la naissance.
struct ParentTabs: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            Tab("Aujourd’hui", systemImage: "sun.horizon", value: AppTab.today) { ParentToday(profile: profile, pregnancy: pregnancy) }
            Tab("Mon bébé", systemImage: "figure.child", value: AppTab.baby) { ChildHome(profile: profile, pregnancy: pregnancy) }
            Tab("Suivi", systemImage: "waveform.path.ecg", value: AppTab.care) { CareHub(profile: profile, pregnancy: pregnancy) }
            Tab("Journal", systemImage: "book.closed", value: AppTab.journal) { JournalView(profile: profile, pregnancy: pregnancy) }
            Tab("Outils", systemImage: "square.grid.2x2", value: AppTab.tools) { ParentTools(profile: profile, pregnancy: pregnancy) }
        }.tint(Tint.rose).sensoryFeedback(.selection, trigger: model.tab)
    }
}

/// Ce qui vient de se passer, tenu à jour par quatre requêtes limitées à une ligne.
private struct NowBoard: View {
    @Environment(AppModel.self) private var model
    let child: Child
    @Query private var feeds: [FeedEntry]
    @Query private var diapers: [DiaperEntry]
    @Query private var sleeps: [SleepEntry]
    private let timers = CareTimers.shared
    init(child: Child, since: Date) {
        self.child = child; let uid = child.uid
        _feeds = Query(filter: #Predicate { $0.child == uid && $0.start >= since }, sort: \.start, order: .reverse); _diapers = Query(filter: #Predicate { $0.child == uid && $0.date >= since }, sort: \.date, order: .reverse); _sleeps = Query(filter: #Predicate { $0.child == uid && $0.end >= since }, sort: \.start, order: .reverse)
    }
    var body: some View {
        TimelineView(.everyMinute) { _ in
            let now = model.now, live = timers[child.uid], day = CareStats.last24h(at: now, feeds: feeds.map(\.sample), diapers: diapers.map(\.sample), sleeps: sleeps.map(\.sample))
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 10) {
                    tile(.feeds, "Repas", live.breast.isEmpty ? feeds.first.map { "\($0.type.title) \(CareStats.ago($0.start, now: now))" } ?? "Rien de noté" : live.breast.running == nil ? "Tétée en pause" : "Tétée en cours", live.breast.isEmpty ? feeds.first { $0.type == .breast }?.lastSide.map { "Prochain côté : \($0 == .left ? "droit" : "gauche")" } : nil, "tool-biberon", Tint.blush, active: !live.breast.isEmpty)
                    tile(.diapers, "Change", diapers.first.map { "\($0.type.title) \(CareStats.ago($0.date, now: now))" } ?? "Rien de noté", nil, "tool-lotus", Tint.sand, active: false)
                    tile(.sleep, "Sommeil", live.sleepStart.map { "Dort depuis \($0.timeText)" } ?? sleeps.first.map { "Réveillé \(CareStats.ago($0.end, now: now))" } ?? "Rien de noté", nil, "tool-lune", Tint.lilac, active: live.sleepStart != nil)
                }
                CareSummary(title: "Dernières 24 heures", stats: [("\(day.feeds + day.bottles)", "repas"), ("\(day.diapers)", day.diapers > 1 ? "changes" : "change"), (CareStats.hours(day.sleep), "de sommeil")])
            }
        }
    }
    private func tile(_ r: ToolRoute, _ t: String, _ a: String, _ b: String?, _ art: String, _ fill: Color, active: Bool) -> some View {
        NavigationLink(value: r) {
            HStack(spacing: 14) {
                Image(art).resizable().scaledToFit().frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.subheadline).inkSoft(); Text(a).font(.headline).ink(); if let b { Text(b).font(.subheadline).foregroundStyle(Tint.rose) } }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: active ? "waveform" : "plus").font(.headline).foregroundStyle(.white).frame(width: 46, height: 46).background(Tint.roseFill, in: .circle).symbolEffect(.variableColor, isActive: active)
            }.padding(12).background(fill, in: .rect(cornerRadius: 26, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("now-\(t)")
    }
}

struct ParentToday: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @Query(sort: \RecoveryEntry.date, order: .reverse) private var recovery: [RecoveryEntry]
    @Query private var journeys: [Journey]
    @State private var settings = false
    @State private var scrolled = false
    @State private var mood: RecoveryTarget?
    @State private var booking: EditorTarget?
    private var greeting: String { let h = Calendar.current.component(.hour, from: model.now), hi = h < 18 && h > 4 ? "Bonjour" : "Bonsoir"; return profile.parentName.isEmpty ? hi : "\(hi) \(profile.parentName)" }
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.todayPath) {
            ScrollView {
                VStack(spacing: 0) {
                    WithChild(switcher: false) { hero($0) }
                    VStack(alignment: .leading, spacing: 30) {
                        WithChild { c in
                            StoryRow(stories: Stories.daily(ageDays: model.today - c.birth))
                            NowBoard(child: c, since: (model.today - 4).date(hour: 0)).id(c.uid)
                            registry(c)
                            next(c)
                        }
                        you
                        Notice(text: "TiBaBa informe et accompagne, sans remplacer un professionnel de santé. En cas de doute pour bébé ou pour vous, appelez le 15.")
                    }
                    .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 30)
                    .background(Tint.paper, in: .rect(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)).offset(y: -34).padding(.bottom, -34)
                }
            }
            .ignoresSafeArea(edges: .top).background(alignment: .top) { Color(hex: 0x8C4A63).frame(height: 320).ignoresSafeArea() }.paper()
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 60 } action: { _, v in withAnimation(.easeOut(duration: 0.2)) { scrolled = v } }
            .overlay(alignment: .top) { Rectangle().fill(.bar).ignoresSafeArea(edges: .top).frame(height: 0).opacity(scrolled ? 1 : 0).accessibilityHidden(true) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
            .sheet(isPresented: $settings) { SettingsView(profile: profile) }
            .sheet(item: $mood) { RecoveryEditor(target: $0, mode: journeys.first.flatMap { BirthMode(rawValue: $0.birthMode) } ?? .unspecified) }
        }
        .sheet(item: $booking) { AppointmentEditor(target: $0) }
    }
    private func hero(_ c: Child) -> some View {
        let age = c.age(on: model.today)
        return ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0x8C4A63), Color(hex: 0xA8557A), Color(hex: 0x7A5796)], startPoint: .topLeading, endPoint: .bottomTrailing); Drift()
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) { Text(greeting).font(.display(.title2)).accessibilityAddTraits(.isHeader); Text(model.today.formatted(.full).capitalizedFirst).font(.subheadline).opacity(0.95) }
                    Spacer()
                    Button { settings = true } label: { Image(systemName: "gearshape").font(.title3).frame(width: 46, height: 46).glassIfAvailable(Circle()).environment(\.colorScheme, .dark) }.accessibilityLabel("Réglages").accessibilityIdentifier("settings")
                }.padding(.top, 62)
                Button { model.tab = .baby } label: {
                    VStack(spacing: 10) {
                        ChildPhoto(data: c.photo, size: 150).overlay { Circle().stroke(.white.opacity(0.85), lineWidth: 4) }
                        Text(c.title).font(.system(size: 40, weight: .medium, design: .serif)).minimumScaleFactor(0.6).lineLimit(1)
                        Text(age.map { $0.days == 0 ? $0.text : $0.text } ?? "").font(.title3.weight(.semibold)).accessibilityIdentifier("childAge")
                        if let k = c.corrected(on: model.today) { Text("Âge corrigé : \(k.text)").font(.subheadline) }
                    }
                }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("childHero")
            }.foregroundStyle(.white).padding(.horizontal, 20).padding(.bottom, 62)
        }
    }
    /// Rappel de la déclaration à la mairie, pendant les dix premiers jours.
    @ViewBuilder private func registry(_ c: Child) -> some View {
        let limit = BirthRules.registryDeadline(c.birth)
        if model.today <= limit {
            VStack(alignment: .leading, spacing: 8) {
                Text("Déclarer la naissance à la mairie").font(.display(.title3, .semibold)).ink()
                Text("Au plus tard le \(limit.formatted(.full)), à la mairie du lieu de naissance. Si ce jour est férié, le délai va jusqu’au premier jour ouvré suivant.").font(.subheadline).ink().lineSpacing(3)
                SourceLink(id: "naissance")
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.sand, in: .rect(cornerRadius: 28, style: .continuous))
        }
    }
    @ViewBuilder private func next(_ c: Child) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("À venir", action: ("Agenda", { model.todayPath.append(ToolRoute.agenda) }))
            if let a = appointments.first(where: { !$0.done && $0.date >= model.now }) {
                Button { model.todayPath.append(ToolRoute.agenda) } label: { HStack(spacing: 14) { Image(systemName: a.kind.icon).font(.title2).foregroundStyle(a.kind.color).frame(width: 40); VStack(alignment: .leading, spacing: 2) { Text(a.title).font(.headline).ink(); Text("\(a.date.day.formatted(.dayMonth)) à \(a.date.timeText)").font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(minLength: 0) }.padding(18).surface() }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("nextAppointment")
            }
            if let m = VaccineCalendar.next(birth: c.birth, on: model.today) {
                NavigationLink(value: ToolRoute.vaccines) { HStack(spacing: 14) { Image(systemName: "syringe").font(.title2).foregroundStyle(Tint.sage).frame(width: 40); VStack(alignment: .leading, spacing: 2) { Text("Vaccins \(VaccineCalendar.ageTitle(m) == "16 à 18 mois" ? "entre 16 et 18 mois" : "à \(VaccineCalendar.ageTitle(m))")").font(.headline).ink(); Text("Dès le \(VaccineCalendar.date(m, birth: c.birth).formatted())").font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(minLength: 0); Image(systemName: "chevron.right").inkSoft() }.padding(18).background(Tint.sageSoft, in: .rect(cornerRadius: 26, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("nextVaccine")
            }
        }
    }
    private var you: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Et vous ?", action: ("Mon suivi", { model.todayPath.append(ToolRoute.recovery) }))
            if let r = recovery.first, r.date.day == model.today { Button { mood = .edit(r) } label: { HStack(spacing: 14) { if let m = r.mood { MoodFace(value: m).frame(width: 44) }; Text("C’est noté pour aujourd’hui. Toucher pour compléter.").font(.subheadline).ink().multilineTextAlignment(.leading); Spacer(minLength: 0) } }.buttonStyle(PressStyle()) }
            else { HStack(alignment: .top, spacing: 6) { ForEach(1..<6) { i in Button { mood = .mood(i) } label: { VStack(spacing: 7) { MoodFace(value: i).frame(maxWidth: 50); Text(MoodFace.names[i - 1]).font(.caption2.weight(.medium)).inkSoft().lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xLarge) }.frame(maxWidth: .infinity) }.buttonStyle(PressStyle()).accessibilityLabel(MoodFace.names[i - 1]).accessibilityIdentifier("mood\(i)") } } }
        }.padding(20).background(Tint.lilac.opacity(0.55), in: .rect(cornerRadius: 30, style: .continuous))
    }
}

/// Fiche de l’enfant : naissance, croissance, repères de son âge et souvenirs.
struct ChildHome: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @State private var edit: Child?
    @State private var path = NavigationPath()
    var body: some View {
        NavigationStack(path: $path) {
            ScrollView { VStack(alignment: .leading, spacing: 28) { WithChild { c in content(c) } }.padding(20).padding(.bottom, 10) }
                .paper().navigationTitle("Mon bébé")
                .toolbar { ToolbarItem(placement: .primaryAction) { WithChild(switcher: false) { c in Button { edit = c } label: { Image(systemName: "pencil") }.accessibilityLabel("Modifier la fiche").accessibilityIdentifier("editChild") } } }
                .navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
                .sheet(item: $edit) { ChildEditor(child: $0) }
        }
    }
    @ViewBuilder private func content(_ c: Child) -> some View {
        let days = model.today - c.birth
        VStack(spacing: 12) {
            ChildPhoto(data: c.photo, size: 170)
            Text(c.title).font(.display(.largeTitle)).ink().accessibilityIdentifier("childName")
            Text(c.age(on: model.today)?.text ?? "").font(.title3.weight(.semibold)).foregroundStyle(Tint.rose)
            if let k = c.corrected(on: model.today) { Text("Âge corrigé : \(k.text)").font(.subheadline).inkSoft() }
            Text(["Né\(c.sex == "f" ? "e" : c.sex == "m" ? "" : "·e") le \(c.birth.formatted())", c.birthTime.map { "à \($0)" }].compactMap { $0 }.joined(separator: " ")).font(.subheadline).inkSoft()
            if !c.info.isEmpty { Text(c.info).font(.system(.body, design: .serif)).ink().multilineTextAlignment(.center) }
        }.frame(maxWidth: .infinity)
        if c.grams != nil || c.millimeters != nil || c.headMm != nil { CareSummary(title: "À la naissance", stats: [c.grams.map { (InfantInput.kilos($0) + " kg", "poids") }, c.millimeters.map { (InfantInput.centimeters($0) + " cm", "taille") }, c.headMm.map { (InfantInput.centimeters($0) + " cm", "tour de tête") }].compactMap { $0 }) }
        VStack(alignment: .leading, spacing: 4) { SectionTitle("Son suivi"); RouteLine(title: "Croissance", detail: "Poids, taille et tour de tête", art: "tool-sablier", route: .growth); RouteLine(title: "Vaccins et examens", detail: "Le calendrier de son âge", art: "tool-calendrier", route: .vaccines) }
        let near = Library.articles.filter { $0.fits(ageWeeks: days / 7) && ($0.theme == .newborn || $0.section == "Allaitement" || $0.section == "Biberons") }
        if !near.isEmpty { VStack(alignment: .leading, spacing: 0) { SectionTitle("À son âge", action: ("Tout voir", { path.append(ToolRoute.wellbeing) })); ForEach(near.enumerated().filter { ($0.offset + days / 7) % max(1, near.count / 5) == 0 }.prefix(5).map(\.element)) { ArticleRow(article: $0) } } }
        NavigationLink(value: ToolRoute.memories) { HStack(spacing: 10) { VStack(alignment: .leading, spacing: 6) { Text("Avant la rencontre").font(.display(.title2)).ink(); Text("Votre grossesse, ses photos et ses pages.").font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(minLength: 0); Image("tool-carnet").resizable().scaledToFit().frame(width: 92) }.padding(20).background(LinearGradient(colors: [Tint.blush, Tint.lilac], startPoint: .leading, endPoint: .trailing), in: .rect(cornerRadius: 30, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("memories")
    }
}
struct RouteLine: View {
    let title: String, detail: String, art: String, route: ToolRoute
    var body: some View { NavigationLink(value: route) { HStack(spacing: 16) { Image(art).resizable().scaledToFit().frame(width: 58, height: 58); VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline).ink(); Text(detail).font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(); Image(systemName: "chevron.right").imageScale(.small).inkSoft() }.padding(.vertical, 7).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1).padding(.leading, 74) } }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("route-" + title) }
}

/// Tous les suivis, en gros boutons faciles à atteindre d’une main.
struct CareHub: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.carePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    WithChild { c in NowBoard(child: c, since: (model.today - 4).date(hour: 0)).id(c.uid) }
                    VStack(alignment: .leading, spacing: 4) { SectionTitle("Bébé"); RouteLine(title: "Croissance", detail: "Poids, taille et tour de tête", art: "tool-sablier", route: .growth); RouteLine(title: "Vaccins et examens", detail: "Le calendrier de son âge", art: "tool-calendrier", route: .vaccines) }
                    VStack(alignment: .leading, spacing: 4) { SectionTitle("Vous"); RouteLine(title: "Mon rétablissement", detail: "Humeur, sommeil, douleurs, rendez-vous", art: "tool-lotus", route: .recovery) }
                }.padding(20)
            }.paper().navigationTitle("Suivi").navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
        }
    }
}

struct ParentTools: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.toolPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    NavigationLink(value: ToolRoute.warnings) {
                        HStack(spacing: 14) { Image(systemName: "phone.fill").font(.title3).foregroundStyle(.white).frame(width: 46, height: 46).background(Tint.alertFill, in: .circle); VStack(alignment: .leading, spacing: 2) { Text("Quand appeler ?").font(.headline).ink(); Text("Signes d’alerte pour bébé et pour vous").font(.subheadline).inkSoft() }; Spacer(); Image(systemName: "chevron.right").foregroundStyle(Tint.alert) }.multilineTextAlignment(.leading).padding(14).background(Tint.alertSoft, in: .rect(cornerRadius: 24, style: .continuous))
                    }.buttonStyle(PressStyle()).accessibilityIdentifier("warnings")
                    VStack(alignment: .leading, spacing: 4) { SectionTitle("S’organiser"); RouteLine(title: "Agenda", detail: "Rendez-vous et documents", art: "tool-calendrier", route: .agenda); RouteLine(title: "Démarches", detail: "Mairie, CAF, assurance maladie", art: "tool-dossier", route: .checklist(.admin)); RouteLine(title: "Congés", detail: "Maternité, paternité, naissance", art: "tool-sablier", route: .leave); RouteLine(title: "Pour bébé", detail: "Votre liste d’achats", art: "tool-biberon", route: .checklist(.shopping)); RouteLine(title: "Questions", detail: "À poser au prochain rendez-vous", art: "tool-bulle", route: .checklist(.questions)); RouteLine(title: "Numéros utiles", detail: "Urgences, écoute et maternité", art: "tool-telephone", route: .numbers) }
                    VStack(alignment: .leading, spacing: 4) { SectionTitle("Comprendre"); RouteLine(title: "Bibliothèque", detail: "\(Library.articles.count) articles sourcés", art: "tool-carnet", route: .wellbeing); RouteLine(title: "Histoires", detail: "Gardées et déjà lues", art: "tool-coeurs", route: .stories) }
                    VStack(alignment: .leading, spacing: 4) { SectionTitle("Souvenirs"); RouteLine(title: "Ma grossesse", detail: "Photos, journal et rendez-vous", art: "tool-appareil", route: .memories); RouteLine(title: "Échographies", detail: "Les mesures de vos comptes rendus", art: "tool-parchemin", route: .scans); RouteLine(title: "Prénoms", detail: "Vos coups de cœur", art: "tool-cubes", route: .names) }
                }.padding(20)
            }.paper().navigationTitle("Outils").navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
        }
    }
}
