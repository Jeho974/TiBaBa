import SwiftUI
import TiBaBaCore

struct BabyView: View {
    enum Panel: String, CaseIterable, Identifiable { case organs = "Organes", size = "Taille", moves = "Mouvements", scans = "Échographies"
        var id: String { rawValue }
        var icon: String { switch self { case .organs: "lungs"; case .size: "ruler"; case .moves: "hand.raised"; case .scans: "waveform.path.ecg.rectangle" } }
    }
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    let profile: Profile, pregnancy: Pregnancy
    @AppStorage(Pref.skin) private var skin = BabyLook.Skin.rose
    @AppStorage(Pref.iris) private var iris = BabyLook.Iris.slate
    @AppStorage(Pref.hair) private var hair = BabyLook.Hair.brown
    @AppStorage(Pref.light) private var light = BabyLook.Light.soft
    @AppStorage(Pref.motion) private var motion = "oui"
    @AppStorage(Pref.sizes) private var sizes = ""
    @State private var week = 0
    @State private var scene = BabyScene()
    @State private var panel: Panel?
    @State private var illustration = false
    @State private var info = false
    @State private var comparing = false
    @State private var styling = false
    @State private var gallery = false
    @State private var cardHeight: CGFloat = 0
    @State private var stageHeight: CGFloat = 0

    private var current: Int { pregnancy.status(on: model.today).guideWeek }
    private var shown: Int { week == 0 ? (model.babyWeek ?? current) : week }
    private var guide: WeekGuide { Library.week(shown) }
    private var flat: Bool { illustration || scene.failed }
    private var look: BabyLook { BabyLook(skin: skin, iris: iris, hair: hair, light: light) }

    var body: some View {
        ZStack {
            ZStack { WombGlow().overlay(light.veil); Drift() }.ignoresSafeArea()
            Group {
                if flat { Floating { BabyImage(week: shown) }.padding(36).padding(.bottom, 60) } else { Floating { BabyStage(scene: scene, week: shown).background { if scene.empty { BabyImage(week: shown).padding(36).transition(.opacity) } } } }
            }.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stageHeight = $0 }.padding(.top, 40).padding(.bottom, 200).accessibilityElement().accessibilityLabel("Illustration du bébé à \(shown) semaines d’aménorrhée").accessibilityHint("Glissez pour tourner, écartez deux doigts pour zoomer").accessibilityAdjustableAction { scene.rotate(dx: $0 == .increment ? 0.5 : -0.5, dy: 0) }.accessibilityValue(flat ? "Illustration" : scene.empty ? "Chargement" : "Modèle en 3D").accessibilityIdentifier("babyStage")
            VStack(spacing: 0) {
                top
                Spacer(minLength: 8)
                if let panel { card(panel).padding(.horizontal, 16).padding(.bottom, 10).transition(.move(edge: .bottom).combined(with: .opacity)) }
                if shown != current { Button { withAnimation(.snappy) { week = current } } label: { Label("Revenir à \(current) SA", systemImage: "arrow.uturn.backward").font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 44).glassIfAvailable(Capsule()).environment(\.colorScheme, .dark) }.buttonStyle(PressStyle()).accessibilityIdentifier("backToCurrent").transition(.opacity) }
                bottom
            }
        }
        .onAppear { week = model.babyWeek ?? (week == 0 ? current : week); model.babyWeek = nil; scene.look = look; scene.moving = motion == "oui" }
        .onChange(of: look) { scene.look = look }.onChange(of: motion) { scene.moving = motion == "oui" }.task(id: model.babyPanel) { await openRequested() }
        .onChange(of: cover, initial: true) { scene.cover = cover }
        .sheet(isPresented: $info) { about.tint(Tint.rose).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $comparing) { WeekCompare(left: shown < current ? shown : max(5, current - 8), right: max(shown, current)).tint(Tint.rose) }
        .sheet(isPresented: $styling) { StyleSheet(scene: scene, week: shown, illustration: $illustration).tint(Tint.rose).presentationDetents([.medium, .large]).presentationBackgroundInteraction(.enabled(upThrough: .medium)) }
        .sheet(isPresented: $gallery) { NavigationStack { EchoGallery(week: shown).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { gallery = false }.accessibilityIdentifier("closeGallery") } } }.tint(Tint.rose) }
    }
    /// Ouverture directe depuis un lien interne. La demande n’est effacée qu’au moment d’être servie :
    /// si l’écran est recréé entre-temps, le nouvel écran la reprend.
    private func openRequested() async {
        guard let p = model.babyPanel else { return }
        // iOS ignore une feuille demandée avant que la fenêtre soit affichée.
        if ["organes", "galerie", "apparence"].contains(p) { do { try await Task.sleep(for: .seconds(0.6)) } catch { return } }
        model.babyPanel = nil
        switch p { case "organes": if panel != .organs { select(.organs) }; case "galerie": gallery = true; case "apparence": styling = true; case "taille": select(.size); default: select(.moves) }
    }

    private var top: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(shown) SA").font(.system(size: 42, weight: .medium, design: .serif)).contentTransition(.numericText(value: Double(shown)))
                Text(sizeText).font(.subheadline.weight(.medium)).opacity(0.94)
                if Growth.at(week: shown).lengthText != nil { Text("en moyenne").font(.caption).opacity(0.94) }
            }.shadow(color: Color(hex: 0x3B1A35).opacity(0.7), radius: 5).accessibilityElement(children: .combine)
            Spacer()
            VStack(spacing: 10) {
                Button { info = true } label: { bubble("info", "À propos") }.accessibilityLabel("À propos de cette représentation")
                Button { styling = true } label: { bubble("paintpalette", "Apparence") }.accessibilityLabel("Apparence et affichage").accessibilityIdentifier("babyMenu")
                Button { comparing = true } label: { bubble("square.split.2x1", "Comparer") }.accessibilityLabel("Comparer deux semaines").accessibilityIdentifier("compareWeeks")
            }
        }.foregroundStyle(.white).padding(.horizontal, 20).padding(.top, 8)
    }
    private var sizeText: String { let g = Growth.at(week: shown); return [g.lengthText, g.weightText].compactMap { $0 }.joined(separator: typeSize.isAccessibilitySize ? "\n" : " · ").nonEmpty ?? "Un point minuscule" }
    private func bubble(_ icon: String, _ title: String) -> some View {
        VStack(spacing: 3) { Image(systemName: icon).font(.headline).frame(width: 44, height: 44).glassIfAvailable(Circle()).environment(\.colorScheme, .dark); Text(title).font(.caption2.weight(.semibold)).lineLimit(1).shadow(color: .black.opacity(0.75), radius: 3).dynamicTypeSize(...DynamicTypeSize.xLarge) }.foregroundStyle(.white).frame(minWidth: 60).contentShape(.rect)
    }

    private func select(_ p: Panel) {
        if p == .scans { gallery = true; return }
        let closing = panel == p
        // L’organe d’abord : la carte ne doit jamais s’ouvrir vide.
        if closing || p != .organs { pick(nil) } else { pick(scene.organ ?? .brain) }
        withAnimation(.smooth) { panel = closing ? nil : p }
    }
    /// Le bébé, ou l’organe, reste visible au-dessus de la carte.
    private var cover: Float { panel == nil || stageHeight == 0 ? 0 : Float(min(0.6, (cardHeight + 10) / stageHeight)) }
    private func pick(_ o: Organ?) { scene.organ = o; scene.isolated = false }

    @ViewBuilder private func card(_ p: Panel) -> some View {
        let ink = Color(hex: 0x3E2338)
        CardScroll(limit: typeSize.isAccessibilitySize ? 240 : 210) {
            VStack(alignment: .leading, spacing: 10) {
                switch p {
                case .organs: if let o = scene.organ { OrganCard(organ: o, week: shown, guide: guide, scene: scene, flat: flat) { w in withAnimation(.snappy) { week = w } } }
                case .size: SizeCard(week: shown, stored: $sizes)
                default:
                    Text("Ses mouvements").font(.display(.headline)).accessibilityAddTraits(.isHeader); Text(guide.moves).font(.subheadline).lineSpacing(3)
                    if !flat, shown >= 7 {
                        Button { motion = motion == "oui" ? "non" : "oui" } label: { Label(motion == "oui" ? "Mettre en pause" : "Animer", systemImage: motion == "oui" ? "pause.fill" : "play.fill") }.buttonStyle(SoftButtonStyle(fill: Color(hex: 0xF6DCDA), text: Color(hex: 0x9E4063))).disabled(reduce).accessibilityIdentifier("toggleMotion")
                        Text(reduce ? "« Réduire les animations » est actif sur votre iPhone : le modèle reste immobile." : "Animation illustrative : ce ne sont pas les gestes de votre bébé.").font(.caption)
                    }
                }
            }.foregroundStyle(ink).frame(maxWidth: .infinity, alignment: .leading).environment(\.colorScheme, .light)
        }.padding(18).background(Color(hex: 0xFFF6F1), in: .rect(cornerRadius: 24, style: .continuous))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
    }

    private var bottom: some View {
        VStack(spacing: 14) {
            if panel == .organs {
                ScrollViewReader { r in
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            Button { select(.organs) } label: { Image(systemName: "xmark").font(.headline).foregroundStyle(.white).frame(width: 48, height: 58).background(.white.opacity(0.16), in: .rect(cornerRadius: 18, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityLabel("Fermer les organes").accessibilityIdentifier("closeOrgans")
                            ForEach(Organ.allCases) { o in chip(o.title, o.icon, scene.organ == o, width: 92) { withAnimation(.smooth) { pick(o); r.scrollTo(o.id, anchor: .center) } }.id(o.id).accessibilityIdentifier("organ-" + o.rawValue) }
                        }.padding(.horizontal, 16)
                    }.scrollIndicators(.hidden)
                }
            } else {
                HStack(spacing: 8) { ForEach(Panel.allCases) { p in chip(p.rawValue, p.icon, panel == p, width: nil) { select(p) }.accessibilityIdentifier("panel-" + p.rawValue) } }.padding(.horizontal, 16)
            }
            WeekDial(week: Binding(get: { shown }, set: { week = $0 }), current: current)
        }.padding(.top, 14).padding(.bottom, 12)
    }
    private func chip(_ t: String, _ icon: String, _ on: Bool, width: CGFloat?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) { Image(systemName: icon).font(.title3).frame(height: 26); Text(t).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }.dynamicTypeSize(...DynamicTypeSize.xxLarge).padding(.horizontal, 4).foregroundStyle(on ? Color(hex: 0x7C3557) : .white).frame(minWidth: width, maxWidth: width == nil ? .infinity : nil, minHeight: 58).background(on ? Color(hex: 0xFFF1EA) : .white.opacity(0.16), in: .rect(cornerRadius: 18, style: .continuous))
        }.buttonStyle(PressStyle()).accessibilityLabel(t).accessibilityAddTraits(on ? .isSelected : [])
    }

    private var about: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Une illustration, pas une image médicale").font(.display(.title2)).ink()
                Text("TiBaBa contient \(BabyArt.stages.count) modèles, un pour chaque semaine de référence. Ils ont été sculptés pour l’app, sans utiliser d’image médicale réelle.").ink()
                Text("La position, la couleur, le visage, les organes et les proportions sont simplifiés. Les mouvements sont animés pour illustrer : ce ne sont pas ceux de votre bébé. Seule une échographie renseigne sur lui.").ink()
                Text("Ces modèles n’ont pas encore été relus par un spécialiste de l’anatomie fœtale.").ink()
                Text("Tailles et poids sont des moyennes. Un bébé plus petit ou plus grand peut être en parfaite santé.").inkSoft()
                Text("Glissez pour tourner, écartez deux doigts pour zoomer.").inkSoft()
                SourceLink(id: "premiersjours")
            }.padding(26)
        }.paper()
    }
}

/// Contenu qui défile seulement s’il dépasse une part raisonnable de l’écran, en grand texte par exemple.
struct CardScroll<Content: View>: View {
    var limit: CGFloat = 250
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 0
    var body: some View {
        ScrollView { content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 } }
            .scrollIndicators(height > limit ? .visible : .hidden).scrollDisabled(height <= limit).frame(height: height == 0 ? limit : min(height, limit))
    }
}

private struct OrganCard: View {
    let organ: Organ, week: Int, guide: WeekGuide
    let scene: BabyScene
    let flat: Bool
    let go: (Int) -> Void
    private var stages: [OrganStage] { Anatomy.stages(organ) }
    private var index: Int { stages.lastIndex { $0.from <= week } ?? 0 }
    private var weekly: String { switch organ { case .brain, .nerves: guide.brain; case .senses: guide.senses; default: guide.organs } }
    var body: some View {
        let s = stages[index], rose = Color(hex: 0x9E4063)
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) { Text(organ.title).font(.caption.weight(.semibold)).foregroundStyle(rose); Text(s.title).font(.display(.headline)).accessibilityAddTraits(.isHeader).accessibilityIdentifier("organStage") }
            Spacer(minLength: 8)
            if !flat, week >= organ.modelFrom { Button { withAnimation { scene.isolated.toggle() } } label: { Label(scene.isolated ? "Avec le corps" : "Isoler", systemImage: scene.isolated ? "person.fill" : "scope").font(.footnote.weight(.semibold)).foregroundStyle(rose).frame(minHeight: 44) }.accessibilityIdentifier("isolateOrgan") }
        }
        Text(s.text).font(.subheadline).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        Text("À \(week) SA : \(weekly)").font(.footnote).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        if !flat, week < organ.modelFrom { Text("À ce stade, l’organe est trop petit et trop changeant pour être montré en 3D.").font(.footnote.weight(.semibold)) }
        HStack {
            step("chevron.left", "Étape précédente", index > 0) { go(stages[index - 1].from) }
            Spacer(); Text("Étape \(index + 1) sur \(stages.count)").font(.caption.weight(.semibold)); Spacer()
            step("chevron.right", "Étape suivante", index + 1 < stages.count) { go(stages[index + 1].from) }
        }
        Text("Schéma simplifié. Les repères varient d’un bébé à l’autre.").font(.caption)
        SourceLink(id: s.ref)
    }
    private func step(_ icon: String, _ label: String, _ on: Bool, _ action: @escaping () -> Void) -> some View { Button(action: action) { Image(systemName: icon).font(.headline).foregroundStyle(Color(hex: 0x9E4063).opacity(on ? 1 : 0.3)).frame(width: 44, height: 44).contentShape(.rect) }.disabled(!on).accessibilityLabel(label).accessibilityIdentifier(icon == "chevron.left" ? "organPrevious" : "organNext") }
}

/// Comparaison de taille et choix des familles : fruits, légumes, animaux.
private struct SizeCard: View {
    let week: Int
    @Binding var stored: String
    var body: some View {
        let g = Growth.at(week: week)
        if let i = SizeGuide.pick(SizeGuide.kinds(stored), week: week), let l = g.lengthText {
            HStack(spacing: 14) {
                Image(i.art).resizable().scaledToFit().frame(width: 92, height: 92).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) { Text("À peu près comme \(i.name)").font(.display(.headline)); Text("Bébé : \(l), \(g.measure.label)").font(.subheadline); Text("Repère : \(i.length)").font(.footnote) }
            }.accessibilityElement(children: .combine).accessibilityIdentifier("sizeCard")
        } else { Text("Encore trop petit pour être comparé").font(.display(.headline)) }
        SizePicker(stored: $stored)
        Text("Longueurs approximatives, pour imaginer. Ce n’est pas une mesure de votre bébé.").font(.caption)
    }
}
struct SizePicker: View {
    @Binding var stored: String
    var body: some View {
        let on = SizeGuide.kinds(stored)
        Flow(spacing: 8) { ForEach(SizeKind.allCases) { k in
            let sel = on.contains(k)
            Button { let n = sel ? on.filter { $0 != k } : SizeKind.allCases.filter { on.contains($0) || $0 == k }; withAnimation(.snappy) { stored = n.map(\.rawValue).joined(separator: ",") } } label: { HStack(spacing: 6) { Image(systemName: sel ? "checkmark" : "plus"); Text(k.title).lineLimit(1).fixedSize() }.font(.footnote.weight(.semibold)).foregroundStyle(sel ? .white : Tint.rose).padding(.horizontal, 12).frame(minHeight: 44).background(sel ? Tint.roseFill : Tint.blush, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(sel ? .isSelected : []).accessibilityIdentifier("size-" + k.rawValue)
        } }
    }
}

/// Apparence du bébé 3D : choix esthétiques, gardés sur l’iPhone.
private struct StyleSheet: View {
    @Bindable var scene: BabyScene
    let week: Int
    @Binding var illustration: Bool
    @AppStorage(Pref.skin) private var skin = BabyLook.Skin.rose
    @AppStorage(Pref.iris) private var iris = BabyLook.Iris.slate
    @AppStorage(Pref.hair) private var hair = BabyLook.Hair.brown
    @AppStorage(Pref.light) private var light = BabyLook.Light.soft
    @AppStorage(Pref.motion) private var motion = "oui"
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !scene.failed { Picker("Affichage", selection: $illustration.animation()) { Text("Modèle 3D").tag(false); Text("Illustration").tag(true) }.pickerStyle(.segmented).accessibilityIdentifier("displayMode") }
                    if !illustration, !scene.failed {
                        block("Teinte de peau") { ForEach(BabyLook.Skin.allCases) { v in dot(v.title, v.swatch, skin == v) { skin = v }.accessibilityIdentifier("skin-" + v.rawValue) } }.disabled(week < 6)
                        if week >= BabyMotion.eyesFrom { block("Couleur des yeux") { ForEach(BabyLook.Iris.allCases) { v in dot(v.title, Color(uiColor: v.color), iris == v) { iris = v } } } }
                        if week >= 28 { block("Duvet") { ForEach(BabyLook.Hair.allCases) { v in dot(v.title, v == .none ? Tint.track : Color(uiColor: v.color), hair == v) { hair = v } } } }
                        VStack(alignment: .leading, spacing: 10) { Text("Lumière").font(.headline).ink(); Picker("Lumière", selection: $light) { ForEach(BabyLook.Light.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented) }
                        VStack(spacing: 0) {
                            Toggle("Mouvements", isOn: Binding(get: { motion == "oui" }, set: { motion = $0 ? "oui" : "non" })).frame(minHeight: 48).disabled(week < 7)
                            Divider(); Toggle("Placenta et cordon", isOn: $scene.surroundings).frame(minHeight: 48).disabled(week < 6).accessibilityIdentifier("surroundings")
                            Divider(); Toggle("Tête en bas", isOn: $scene.headDown).frame(minHeight: 48)
                        }.ink().tint(Tint.roseFill)
                        Button { scene.reset() } label: { Label("Recentrer", systemImage: "arrow.counterclockwise") }.buttonStyle(SoftButtonStyle()).accessibilityIdentifier("recenter")
                        Notice(text: "Ces choix sont esthétiques. Ils ne prédisent ni la couleur de peau, ni les yeux, ni les cheveux de votre bébé.\(week < BabyMotion.eyesFrom ? " Les yeux s’ouvrent dans l’app à partir de 26 SA, et le duvet apparaît à 28 SA." : "")")
                    }
                }.padding(22)
            }.paper().navigationTitle("Apparence").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() }.accessibilityIdentifier("closeStyle") } }
        }
    }
    private func block(_ t: String, @ViewBuilder _ c: () -> some View) -> some View { VStack(alignment: .leading, spacing: 10) { Text(t).font(.headline).ink(); Flow(spacing: 10) { c() } } }
    private func dot(_ t: String, _ c: Color, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { VStack(spacing: 5) { Circle().fill(c).frame(width: 42, height: 42).padding(4).overlay { Circle().stroke(on ? Tint.rose : Tint.line, lineWidth: on ? 3 : 1) }; Text(t).font(.caption).fontWeight(on ? .bold : .regular).ink().lineLimit(1) }.frame(minWidth: 58) }.buttonStyle(PressStyle()).accessibilityLabel(t).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Deux semaines côte à côte, avec leurs moyennes.
private struct WeekCompare: View {
    @Environment(\.dismiss) private var dismiss
    @State var left: Int
    @State var right: Int
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 12) { column($left, "gauche"); column($right, "droite") }
                    Notice(text: "Illustrations et moyennes, à titre de repère. La taille des dessins n’est pas à l’échelle.")
                }.padding(20)
            }.paper().navigationTitle("Comparer").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
    private func column(_ w: Binding<Int>, _ side: String) -> some View {
        let v = w.wrappedValue, g = Growth.at(week: v)
        return VStack(spacing: 12) {
            ZStack { WombGlow(); BabyImage(week: v).padding(14) }.frame(height: 210).clipShape(.rect(cornerRadius: 26, style: .continuous)).accessibilityHidden(true)
            Picker("Semaine à \(side)", selection: w) { ForEach(1...42, id: \.self) { Text("\($0) SA").tag($0) } }.pickerStyle(.menu).frame(minHeight: 44)
            Text(g.lengthText.map { "\($0) \(g.measure.label)" } ?? "Un point minuscule").font(.subheadline.weight(.semibold)).ink()
            if let t = g.weightText { Text(t).font(.subheadline).ink() }
            Text(Library.week(v).baby).font(.subheadline).inkSoft().lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
    }
}

extension String { var nonEmpty: String? { isEmpty ? nil : self } }

/// Molette de semaines, à manipuler du pouce.
struct WeekDial: View {
    @Binding var week: Int
    let current: Int
    @State private var position: Int?
    var body: some View {
        GeometryReader { g in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(1...42, id: \.self) { w in
                        Button { withAnimation(.snappy) { position = w } } label: {
                            VStack(spacing: 6) {
                                Capsule().fill(.white.opacity(w == week ? 1 : 0.5)).frame(width: w == week ? 4 : 2, height: w == week ? 30 : w % 5 == 0 ? 20 : 13).frame(height: 30, alignment: .bottom)
                                Text("\(w)").font(w == week ? .headline : .caption).foregroundStyle(.white.opacity(w == week ? 1 : 0.75)).fixedSize()
                                Circle().fill(w == current ? Color(hex: 0xFFE3D6) : .clear).frame(width: 5, height: 5)
                            }.frame(width: 44).contentShape(.rect)
                        }.buttonStyle(.plain).id(w)
                    }
                }.scrollTargetLayout()
            }
            .scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned).scrollPosition(id: $position, anchor: .center).contentMargins(.horizontal, (g.size.width - 44) / 2, for: .scrollContent)
        }
        .frame(height: 68)
        .onAppear { position = week }
        .onChange(of: position) { _, n in if let n, n != week { withAnimation(.snappy) { week = n } } }
        .onChange(of: week) { _, n in if position != n { position = n } }
        .sensoryFeedback(.selection, trigger: week)
        .accessibilityElement().accessibilityLabel("Semaine affichée").accessibilityValue("\(week) semaines d’aménorrhée")
        .accessibilityAdjustableAction { d in week = min(42, max(1, week + (d == .increment ? 1 : -1))) }
        .accessibilityIdentifier("weekDial")
    }
}
