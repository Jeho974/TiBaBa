import SwiftUI
import TiBaBaCore

/// Une semaine racontée comme un court chapitre.
struct WeekView: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @State var week: Int
    @AppStorage(Pref.sizes) private var sizes = ""
    private var g: WeekGuide { Library.week(week) }
    private var steps: [CareStep] {
        let span = pregnancy.start(ofWeek: week)...(pregnancy.start(ofWeek: week) + 6)
        return CarePlan.steps(for: pregnancy, reunion: profile.inReunion).filter { $0.window.overlaps(span) && $0.window.upperBound - $0.window.lowerBound < 120 }
    }
    private var current: Int { pregnancy.status(on: model.today).guideWeek }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    cover.id("top")
                    development
                    moments
                    mother
                    practical
                    follow
                    partner
                    VStack(alignment: .leading, spacing: 4) { Text("Sources principales").font(.headline).ink(); SourceLink(id: "premiersjours"); SourceLink(id: "bienetre"); SourceLink(id: "has2005"); Text("Tailles et poids : ordres de grandeur issus de courbes de référence. Rythmes et ressentis varient d’une grossesse à l’autre.").font(.caption).inkSoft() }
                }.padding(.horizontal, 22).padding(.bottom, 40)
            }
            .onChange(of: week) { withAnimation { proxy.scrollTo("top", anchor: .top) } }
        }
        .paper().safeAreaInset(edge: .bottom) { pager }
        .navigationTitle("\(week) SA").navigationBarTitleDisplayMode(.inline).toolbar(.hidden, for: .tabBar)
    }

    private var cover: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Text("\(week)").font(.system(size: 210, weight: .light, design: .serif)).foregroundStyle(Tint.blush).minimumScaleFactor(0.5).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
                BabyImage(week: week).frame(width: 220, height: 220)
            }.frame(height: 230)
            HStack(spacing: 8) { Tag(text: week == current ? "Votre semaine" : Trimester(week: week).title); Text("du \(pregnancy.start(ofWeek: week).formatted(.short)) au \((pregnancy.start(ofWeek: week) + 6).formatted(.short))").font(.footnote).inkSoft() }
            Text(g.title).font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
            Text(g.baby).font(.system(.title3, design: .serif)).ink().lineSpacing(6)
            let s = Growth.at(week: week)
            if let l = s.lengthText {
                Text([l + " " + s.measure.label, s.weightText.map { $0 + " environ" }].compactMap { $0 }.joined(separator: ", ")).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose)
                Text("Moyennes, à titre de repère.").font(.caption).inkSoft()
                if let i = SizeGuide.pick(SizeGuide.kinds(sizes), week: week) {
                    HStack(spacing: 14) { Image(i.art).resizable().scaledToFit().frame(width: 74, height: 74).accessibilityHidden(true); VStack(alignment: .leading, spacing: 3) { Text("À peu près comme \(i.name)").font(.display(.headline)).ink(); Text("Repère : \(i.length)").font(.footnote).inkSoft() }; Spacer(minLength: 0) }
                        .padding(12).background(Tint.sand, in: .rect(cornerRadius: 24, style: .continuous)).accessibilityElement(children: .combine).accessibilityIdentifier("weekSize")
                }
            }
        }.padding(.top, 4)
    }
    private var development: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("À l’intérieur").font(.display(.title2)).ink().padding(.bottom, 14)
            line("Organes", "lungs", g.organs); line("Cerveau", "brain.head.profile", g.brain); line("Sens", "ear", g.senses, last: true)
        }
    }
    private func line(_ t: String, _ i: String, _ x: String, last: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 0) { Image(systemName: i).font(.body).foregroundStyle(Tint.mauve).frame(width: 42, height: 42).background(Tint.lilac, in: .circle); if !last { Rectangle().fill(Tint.lilac).frame(width: 2).frame(maxHeight: .infinity) } }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) { Text(t).font(.headline).ink(); Text(x).ink().opacity(0.88).lineSpacing(4) }.padding(.top, 9).padding(.bottom, last ? 0 : 20)
        }.fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
    }
    private var moments: some View {
        HStack(alignment: .center, spacing: 18) {
            Image("tool-pieds").resizable().scaledToFit().frame(width: 84).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) { Text("Ses mouvements").font(.display(.title3)).ink(); Text(g.moves).font(.subheadline).ink().lineSpacing(3) }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.blush, in: .rect(cornerRadius: 30, style: .continuous)).accessibilityElement(children: .combine)
    }
    private var mother: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(profile.parentName.isEmpty ? "De votre côté" : "Et vous, \(profile.parentName) ?").font(.display(.title2)).ink()
            Text(g.body).lineSpacing(5).ink()
            VStack(alignment: .leading, spacing: 6) { Text("Vous pouvez ressentir").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.clay); Text(g.symptoms).lineSpacing(4).ink() }
            Text("« \(g.mood) »").font(.system(.title3, design: .serif)).italic().foregroundStyle(Tint.mauve).lineSpacing(5).padding(.leading, 18).overlay(alignment: .leading) { Capsule().fill(Tint.mauve.opacity(0.4)).frame(width: 3) }
        }
    }
    private var practical: some View {
        VStack(spacing: 12) {
            tip("Le bon geste", g.tip, Tint.sageSoft, Tint.sage); tip("Dans l’assiette", g.food, Tint.sand, Tint.clay)
        }
    }
    private func tip(_ t: String, _ x: String, _ f: Color, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) { Text(t).font(.headline).foregroundStyle(c); Text(x).ink().lineSpacing(4) }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(f, in: .rect(cornerRadius: 24, style: .continuous)).accessibilityElement(children: .combine)
    }
    @ViewBuilder private var follow: some View {
        if !steps.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Examens et démarches").font(.display(.title2)).ink()
                ForEach(steps) { s in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: s.category.icon).foregroundStyle(s.category.color).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) { Text(s.title).font(.subheadline.weight(.semibold)).ink(); Text(s.conditional ? s.summary + " Selon votre situation." : s.summary).font(.footnote).inkSoft() }
                    }.accessibilityElement(children: .combine)
                }
                Button("Organiser dans l’agenda") { model.tab = .agenda }.buttonStyle(SoftButtonStyle())
            }
        }
    }
    private var partner: some View {
        HStack(alignment: .top, spacing: 16) {
            Image("tool-coeurs").resizable().scaledToFit().frame(width: 76).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) { Text(profile.partnerName.isEmpty ? "Pour le deuxième parent" : "Pour \(profile.partnerName)").font(.display(.title3)).ink(); Text(g.partner).ink().lineSpacing(4) }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.lilac, in: .rect(cornerRadius: 30, style: .continuous)).accessibilityElement(children: .combine)
    }
    private var pager: some View {
        HStack {
            Button { withAnimation { week -= 1 } } label: { Label("\(week - 1) SA", systemImage: "chevron.left") }.disabled(week == 1).opacity(week == 1 ? 0 : 1).accessibilityLabel("Semaine précédente")
            Spacer()
            if week != current { Button("Ma semaine") { withAnimation { week = current } } }
            Spacer()
            Button { withAnimation { week += 1 } } label: { HStack { Text("\(week + 1) SA"); Image(systemName: "chevron.right") } }.disabled(week == 42).opacity(week == 42 ? 0 : 1).accessibilityLabel("Semaine suivante").accessibilityIdentifier("nextWeek")
        }.font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).frame(minHeight: 48).padding(.horizontal, 22).glassIfAvailable(Capsule()).padding(.horizontal, 20).padding(.bottom, 4)
    }
}
