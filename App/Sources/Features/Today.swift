import SwiftData
import SwiftUI
import TiBaBaCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @Query(sort: \ScanMeasure.date, order: .reverse) private var scans: [ScanMeasure]
    @AppStorage(Pref.sizes) private var sizes = ""
    @State private var settings = false
    @State private var scrolled = false

    private var status: Pregnancy.Status { pregnancy.status(on: model.today) }
    private var guide: WeekGuide { Library.week(status.guideWeek) }
    private var next: Appointment? { appointments.first { !$0.done && $0.date >= model.now } }

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.todayPath) {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: 30) {
                        if BirthRules.suggests(pregnancy, on: model.today) { arrival.rise(0) }
                        StoryRow(stories: Stories.daily(for: status)).rise(0)
                        appointment.rise(0)
                        quick.rise(1)
                        size.rise(2)
                        duo.rise(3)
                        if let tip = Library.tip(for: status) { TipQuote(tip: tip).rise(4) }
                        journey.rise(5)
                        Notice(text: "TiBaBa informe et accompagne, sans remplacer un professionnel de santé. En cas de doute, appelez votre maternité ou le 15.")
                    }
                    .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 30)
                    .background(Tint.paper, in: .rect(topLeadingRadius: 34, topTrailingRadius: 34, style: .continuous)).offset(y: -34).padding(.bottom, -34)
                }
            }
            .ignoresSafeArea(edges: .top).background(alignment: .top) { Color(hex: 0x7C3557).frame(height: 320).ignoresSafeArea() }.paper()
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 60 } action: { _, v in withAnimation(.easeOut(duration: 0.2)) { scrolled = v } }
            .overlay(alignment: .top) { Rectangle().fill(.bar).ignoresSafeArea(edges: .top).frame(height: 0).opacity(scrolled ? 1 : 0).accessibilityHidden(true) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Int.self) { WeekView(profile: profile, pregnancy: pregnancy, week: $0) }
            .navigationDestination(for: ToolRoute.self) { ToolDestination(route: $0, profile: profile, pregnancy: pregnancy) }
        }
        .sheet(isPresented: $settings) { SettingsView(profile: profile) }
    }

    /// Proposée à partir de 36 SA, jamais déduite de la date prévue.
    private var arrival: some View {
        NavigationLink(value: ToolRoute.birth) { HStack(spacing: 14) { Image("tool-pieds").resizable().scaledToFit().frame(width: 64); VStack(alignment: .leading, spacing: 3) { Text("Bébé est né ?").font(.display(.title3, .semibold)).ink(); Text("Dites-le quand vous voulez : l’app s’adapte.").font(.subheadline).inkSoft() }.multilineTextAlignment(.leading); Spacer(minLength: 0); Image(systemName: "chevron.right").foregroundStyle(Tint.rose) }.padding(14).background(Tint.blush, in: .rect(cornerRadius: 26, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("birthCard")
    }
    private var remaining: String { let d = status.daysRemaining; return d > 0 ? "\(Format.plural(d, "jour")) avant la date prévue" : d == 0 ? "C’est la date prévue" : "\(Format.plural(-d, "jour")) après la date prévue" }
    private var greeting: String {
        let h = Calendar.current.component(.hour, from: model.now), hi = h < 18 ? "Bonjour" : "Bonsoir"
        return profile.parentName.isEmpty ? hi : "\(hi) \(profile.parentName)"
    }

    private var hero: some View {
        ZStack(alignment: .top) {
            WombGlow(); Drift()
            LinearGradient(colors: [.black.opacity(0.34), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.26))
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(greeting).font(.display(.title2)).accessibilityAddTraits(.isHeader)
                        Text(model.today.formatted(.full).capitalizedFirst).font(.subheadline).opacity(0.9)
                    }
                    Spacer()
                    Button { settings = true } label: { Image(systemName: "gearshape").font(.title3).frame(width: 46, height: 46).glassIfAvailable(Circle()).environment(\.colorScheme, .dark) }.accessibilityLabel("Réglages").accessibilityIdentifier("settings")
                }.padding(.horizontal, 20).padding(.top, 62)
                ZStack {
                    ProgressRing(progress: status.progress).padding(8)
                    Button { model.babyWeek = nil; model.tab = .baby } label: { Floating { BabyImage(week: status.weeks) }.padding(22) }.buttonStyle(PressStyle()).accessibilityLabel("Voir \(profile.babyLabel) en 3D")
                }.frame(height: 246).padding(.horizontal, 20)
                NavigationLink(value: status.guideWeek) {
                    VStack(spacing: 6) {
                        Text(status.amenorrhea).font(.system(size: 46, weight: .medium, design: .serif)).minimumScaleFactor(0.6).lineLimit(1).contentTransition(.numericText())
                        Text("\(status.gestation) · \(status.monthLabel) · \(status.trimester.title)").font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                        Text(remaining).font(.subheadline.weight(.semibold))
                        HStack(spacing: 6) { Text(guide.title); Image(systemName: "chevron.right").imageScale(.small) }.font(.display(.headline)).padding(.top, 2)
                    }
                }.buttonStyle(PressStyle()).accessibilityIdentifier("weekLink")
                    .accessibilityLabel("\(status.weeks) semaines d’aménorrhée et \(status.days) jours, \(status.monthLabel), \(status.trimester.title). \(remaining). Ouvrir la semaine : \(guide.title)")
            }.foregroundStyle(.white).shadow(color: Color(hex: 0x4A1D38).opacity(0.5), radius: 8).padding(.bottom, 62)
        }
    }

    @ViewBuilder private var size: some View {
        let g = Growth.at(week: status.guideWeek), c = SizeGuide.pick(SizeGuide.kinds(sizes), week: status.guideWeek)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    if let c {
                        Text("Grand comme").font(.subheadline).inkSoft()
                        Text(c.name).font(.display(.title)).ink().fixedSize(horizontal: false, vertical: true)
                    } else { Text("Encore invisible").font(.display(.title)).ink(); Text("La grossesse se compte depuis vos dernières règles.").font(.subheadline).inkSoft() }
                }
                Spacer(minLength: 0)
                if let c { Image(c.art).resizable().scaledToFit().frame(width: 138, height: 138).accessibilityHidden(true) }
            }
            if let l = g.lengthText {
                HStack(alignment: .top, spacing: 0) {
                    measure(l, g.measure.label)
                    if let w = g.weightText { Rectangle().fill(Tint.line).frame(width: 1, height: 44).padding(.horizontal, 18); measure(w, "poids moyen") }
                    Spacer(minLength: 0)
                }
                Text("Moyennes à \(g.week) SA, et non des mesures de votre bébé.").font(.caption).inkSoft()
                if let s = scans.first, let v = s.grams { NavigationLink(value: ToolRoute.scans) { HStack { Text("À l’échographie du \(s.date.day.formatted(.dayMonth)) : \(v)\u{00A0}g\u{00A0}estimés").font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading); Image(systemName: "chevron.right").imageScale(.small) }.foregroundStyle(Tint.mauve).frame(minHeight: 44) }.buttonStyle(PressStyle()) }
            }
        }
    }
    private func measure(_ v: String, _ l: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(v).font(.display(.title2, .semibold)).foregroundStyle(Tint.rose); Text(l).font(.caption).inkSoft() }.accessibilityElement(children: .combine) }

    private var duo: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Cette semaine", action: ("Tout lire", { model.todayPath.append(status.guideWeek) }))
            HStack(alignment: .top, spacing: 12) {
                story("Bébé", guide.baby, Tint.blush, Tint.rose)
                story("Vous", guide.body, Tint.lilac, Tint.mauve).padding(.top, 26)
            }
        }
    }
    private func story(_ t: String, _ x: String, _ fill: Color, _ color: Color) -> some View {
        NavigationLink(value: status.guideWeek) {
            VStack(alignment: .leading, spacing: 10) { Text(t).font(.display(.title3, .semibold)).foregroundStyle(color); Text(x).font(.subheadline).ink().multilineTextAlignment(.leading).lineSpacing(3) }
                .padding(18).frame(maxWidth: .infinity, alignment: .topLeading).background(fill, in: .rect(cornerRadius: 26, style: .continuous))
        }.buttonStyle(PressStyle())
    }

    private var appointment: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("Prochain rendez-vous", action: ("Agenda", { model.tab = .agenda }))
            if let a = next {
                let days = a.date.day - model.today, soon = days == 0 ? "Aujourd’hui" : days == 1 ? "Demain" : "Dans \(days) j"
                Button { model.tab = .agenda } label: {
                    HStack(spacing: 16) {
                        VStack(spacing: 0) { Text("\(a.date.day.components.day)").font(.system(.largeTitle, design: .serif, weight: .semibold)); Text(a.date.day.formatted(.short).split(separator: " ").last.map(String.init) ?? "").font(.caption.weight(.semibold)) }.foregroundStyle(a.kind.color).frame(minWidth: 58)
                        VStack(alignment: .leading, spacing: 4) {
                            if typeSize.isAccessibilitySize { Text(soon).font(.caption.weight(.semibold)).foregroundStyle(a.kind.color) }
                            Text(a.title).font(.headline).ink().multilineTextAlignment(.leading)
                            Text([a.date.timeText, a.place].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).inkSoft().multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        if !typeSize.isAccessibilitySize { Text(soon).font(.caption.weight(.semibold)).foregroundStyle(a.kind.color) }
                    }.padding(18).surface()
                }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("nextAppointment")
            } else {
                Button { model.tab = .agenda } label: { HStack { Text("Rien de prévu. Voir les étapes conseillées").font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.right") }.foregroundStyle(Tint.rose).padding(18).background(Tint.blush, in: .rect(cornerRadius: 22, style: .continuous)) }.buttonStyle(PressStyle())
            }
        }
    }

    private var quick: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("À portée de main")
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    shortcut("Alertes", "tool-cloche", .warnings); shortcut(profile.partnerName.isEmpty ? "2e parent" : profile.partnerName, "tool-coeurs", .partner); shortcut("Alimentation", "tool-assiette", .nutrition); shortcut("Consultation", "tool-bulle", .dossier)
                    shortcut("Mouvements", "tool-pieds", .kicks); shortcut("Contractions", "tool-chrono", .contractions); shortcut("Valise", "tool-valise", .checklist(.bag)); shortcut("Prénoms", "tool-cubes", .names)
                }.padding(.horizontal, 20)
            }.scrollIndicators(.hidden).padding(.horizontal, -20)
        }
    }
    private func shortcut(_ t: String, _ art: String, _ r: ToolRoute) -> some View {
        NavigationLink(value: r) { VStack(spacing: 4) { Image(art).resizable().scaledToFit().frame(width: 72, height: 72); Text(t).font(.footnote.weight(.medium)).ink().lineLimit(1) }.frame(minWidth: 76) }.buttonStyle(PressStyle()).accessibilityIdentifier("quick-" + art)
    }

    private var journey: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionTitle("Le chemin parcouru")
            let left = status.daysRemaining
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(abs(left))").font(.system(size: 54, weight: .medium, design: .serif)).foregroundStyle(Tint.mauve)
                Text(left > 1 ? "jours avant\nla date prévue" : left == 1 ? "jour avant\nla date prévue" : left == 0 ? "jour J :\nc’est aujourd’hui" : "jours après\nla date prévue").font(.subheadline).inkSoft()
                Spacer(); Text("\(Int((status.progress * 100).rounded())) %").font(.display(.title3, .semibold)).ink()
            }.accessibilityElement(children: .combine)
            TrimesterPath(pregnancy: pregnancy, status: status)
            Text("Date prévue d’accouchement : \(pregnancy.dueDate.formatted())").font(.subheadline).inkSoft()
        }
    }
}

struct TipQuote: View {
    let tip: DailyTip
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Le conseil du jour").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.clay)
            Text(tip.text).font(.display(.title3, .regular)).ink().lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            SourceLink(id: tip.ref)
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(Tint.sand, in: .rect(topLeadingRadius: 6, bottomLeadingRadius: 30, bottomTrailingRadius: 30, topTrailingRadius: 30, style: .continuous))
    }
}

/// Anneau de progression : un trait par semaine, comme un cadran de naissance.
struct ProgressRing: View {
    let progress: Double
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Ticks(progress: shown).onAppear { if reduce { shown = progress } else { withAnimation(.smooth(duration: 1.6).delay(0.2)) { shown = progress } } }.onChange(of: progress) { shown = progress }
            .accessibilityElement().accessibilityLabel("Progression de la grossesse").accessibilityValue("\(Int(progress * 100)) pour cent")
    }
    private struct Ticks: View, Animatable {
        var progress: Double
        var animatableData: Double { get { progress } set { progress = newValue } }
        var body: some View {
            Canvas { c, s in
                let r = min(s.width, s.height) / 2 - 8, o = CGPoint(x: s.width / 2, y: s.height / 2)
                for i in 0...41 {
                    let f = Double(i) / 41, a = (140 + 260 * f) * .pi / 180, on = f <= progress, big = i == 15 || i == 28
                    let len: CGFloat = big ? 15 : on ? 11 : 7
                    var p = Path(); p.move(to: CGPoint(x: o.x + cos(a) * r, y: o.y + sin(a) * r)); p.addLine(to: CGPoint(x: o.x + cos(a) * (r - len), y: o.y + sin(a) * (r - len)))
                    c.stroke(p, with: .color(.white.opacity(on ? 0.95 : 0.34)), style: .init(lineWidth: on ? 3.4 : 2.2, lineCap: .round))
                }
                let a = (140 + 260 * progress) * .pi / 180, d = CGPoint(x: o.x + cos(a) * (r + 1), y: o.y + sin(a) * (r + 1))
                c.fill(Path(ellipseIn: CGRect(x: d.x - 7, y: d.y - 7, width: 14, height: 14)), with: .color(Color(hex: 0xFFE3D6)))
            }
        }
    }
}

/// Trois collines pour trois trimestres.
struct TrimesterPath: View {
    let pregnancy: Pregnancy, status: Pregnancy.Status
    var body: some View {
        VStack(spacing: 6) {
            Canvas { c, s in
                func pt(_ f: Double) -> CGPoint { CGPoint(x: s.width * f, y: s.height * (0.74 - 0.42 * abs(sin(f * .pi * 3)) - 0.12 * f)) }
                var all = Path(), done = Path(); all.move(to: pt(0)); done.move(to: pt(0))
                for i in 1...160 { let f = Double(i) / 160; all.addLine(to: pt(f)); if f <= status.progress { done.addLine(to: pt(f)) } }
                var area = done; area.addLine(to: CGPoint(x: s.width * status.progress, y: s.height)); area.addLine(to: CGPoint(x: 0, y: s.height)); area.closeSubpath()
                c.fill(area, with: .linearGradient(Gradient(colors: [Tint.mauve.opacity(0.32), Tint.mauve.opacity(0.02)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
                c.stroke(all, with: .color(Tint.line), style: .init(lineWidth: 4, lineCap: .round)); c.stroke(done, with: .color(Tint.mauve), style: .init(lineWidth: 5, lineCap: .round, lineJoin: .round))
                let p = pt(status.progress); c.fill(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)), with: .color(Tint.surface)); c.stroke(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(Tint.mauve), lineWidth: 5)
            }.frame(height: 96)
            HStack { ForEach(Trimester.allCases) { t in Text(t.title).font(.caption.weight(t == status.trimester ? .bold : .regular)).foregroundStyle(t == status.trimester ? Tint.mauve : Tint.inkSoft).frame(maxWidth: .infinity) } }
        }.accessibilityHidden(true)
    }
}
