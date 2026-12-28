import RealityKit
import SwiftUI
import TiBaBaCore

struct BabyView: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @State private var week = 0
    @State private var scene = BabyScene()
    @State private var focus: Focus?
    @State private var illustration = false
    @State private var info = false
    @State private var comparing = false

    enum Focus: String, CaseIterable, Identifiable { case brain = "Cerveau", senses = "Sens", organs = "Organes", moves = "Mouvements"
        var id: String { rawValue }
        var icon: String { switch self { case .brain: "brain.head.profile"; case .senses: "ear"; case .organs: "lungs"; case .moves: "hand.raised" } }
        /// Zone observée : décalage vertical et zoom.
        var view: (y: Float, zoom: Float, yaw: Float) { switch self { case .brain: (0.48, 1.55, 1.1); case .senses: (0.33, 1.9, 0.4); case .organs: (-0.18, 1.5, 0.95); case .moves: (-0.10, 1.6, 0.45) } }
    }
    private var current: Int { pregnancy.status(on: model.today).guideWeek }
    private var shown: Int { week == 0 ? (model.babyWeek ?? current) : week }
    private var guide: WeekGuide { Library.week(shown) }
    private var flat: Bool { illustration || scene.failed || BabyArt.stage(for: shown) == nil }

    var body: some View {
        ZStack {
            ZStack { WombGlow().overlay(Color(hex: 0x3B1A35).opacity(0.18)); Drift() }.ignoresSafeArea()
            Group {
                if flat { Floating { BabyImage(week: shown) }.padding(36).padding(.bottom, 60) } else { Floating { BabyStage(scene: scene, week: shown) } }
            }.padding(.top, 40).padding(.bottom, 210).accessibilityElement().accessibilityLabel("Illustration du bébé à \(shown) semaines d’aménorrhée").accessibilityIdentifier("babyStage")
            VStack(spacing: 0) {
                top
                Spacer()
                if let focus { caption(focus).padding(.horizontal, 16).padding(.bottom, 10).transition(.move(edge: .bottom).combined(with: .opacity)) }
                if shown != current { Button { withAnimation(.snappy) { week = current } } label: { Label("Revenir à \(current) SA", systemImage: "arrow.uturn.backward").font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 44).glassIfAvailable(Capsule()).environment(\.colorScheme, .dark) }.buttonStyle(PressStyle()).accessibilityIdentifier("backToCurrent").transition(.opacity) }
                bottom
            }
        }
        .onAppear { week = model.babyWeek ?? (week == 0 ? current : week); model.babyWeek = nil }
        .sheet(isPresented: $info) { about.tint(Tint.rose).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $comparing) { WeekCompare(left: shown < current ? shown : max(5, current - 8), right: max(shown, current)).tint(Tint.rose) }
    }

    private var top: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(shown) SA").font(.system(size: 42, weight: .medium, design: .serif)).contentTransition(.numericText(value: Double(shown)))
                Text(sizeText).font(.subheadline.weight(.medium)).opacity(0.94)
                if Growth.at(week: shown).lengthText != nil { Text("en moyenne").font(.caption).opacity(0.94) }
            }.accessibilityElement(children: .combine)
            Spacer()
            VStack(spacing: 10) {
                Button { info = true } label: { bubble("info", "À propos") }.accessibilityLabel("À propos de cette représentation")
                if BabyArt.stage(for: shown) != nil, !scene.failed {
                    Menu {
                        Button(illustration ? "Afficher en 3D" : "Afficher l’illustration", systemImage: illustration ? "rotate.3d" : "photo") { withAnimation { illustration.toggle() } }
                        if !flat {
                            Button(scene.surroundings ? "Masquer le placenta et le cordon" : "Afficher le placenta et le cordon", systemImage: "circle.circle") { scene.surroundings.toggle() }
                            Button(scene.headDown ? "Placer la tête en haut" : "Placer la tête en bas", systemImage: "arrow.up.arrow.down") { scene.headDown.toggle() }
                            Button("Recentrer", systemImage: "arrow.counterclockwise") { focus = nil; scene.reset() }
                        }
                    } label: { bubble("slider.horizontal.3", "Affichage") }.tint(Tint.rose).accessibilityLabel("Affichage").accessibilityIdentifier("babyMenu")
                }
                Button { comparing = true } label: { bubble("square.split.2x1", "Comparer") }.accessibilityLabel("Comparer deux semaines").accessibilityIdentifier("compareWeeks")
            }
        }.foregroundStyle(.white).padding(.horizontal, 20).padding(.top, 8)
    }
    private var sizeText: String { let g = Growth.at(week: shown); return [g.lengthText, g.weightText].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? "Un point minuscule" }
    private func bubble(_ icon: String, _ title: String) -> some View {
        VStack(spacing: 3) { Image(systemName: icon).font(.headline).frame(width: 44, height: 44).glassIfAvailable(Circle()).environment(\.colorScheme, .dark); Text(title).font(.caption2.weight(.semibold)).lineLimit(1).shadow(color: .black.opacity(0.75), radius: 3).dynamicTypeSize(...DynamicTypeSize.xLarge) }.foregroundStyle(.white).frame(minWidth: 60).contentShape(.rect)
    }

    private func caption(_ f: Focus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(f.rawValue).font(.display(.headline)); Text(text(f)).font(.subheadline).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }.foregroundStyle(Color(hex: 0x3E2338)).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Color(hex: 0xFFF6F1).opacity(0.95), in: .rect(cornerRadius: 24, style: .continuous)).id(f)
    }
    private func text(_ f: Focus) -> String { switch f { case .brain: guide.brain; case .senses: guide.senses; case .organs: guide.organs; case .moves: guide.moves } }

    private var bottom: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(Focus.allCases) { f in
                    Button { withAnimation(.smooth) { focus = focus == f ? nil : f }; scene.look(at: focus) } label: {
                        VStack(spacing: 4) { Image(systemName: f.icon).font(.title3).frame(height: 26); Text(f.rawValue).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(focus == f ? Color(hex: 0x7C3557) : .white).frame(maxWidth: .infinity, minHeight: 58).background(focus == f ? Color(hex: 0xFFF1EA) : .white.opacity(0.16), in: .rect(cornerRadius: 18, style: .continuous))
                    }.buttonStyle(PressStyle()).accessibilityAddTraits(focus == f ? .isSelected : [])
                }
            }.padding(.horizontal, 16)
            WeekDial(week: Binding(get: { shown }, set: { week = $0 }), current: current)
        }.padding(.top, 14).padding(.bottom, 12)
    }

    private var about: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Une illustration, pas une image médicale").font(.display(.title2)).ink()
                Text("Ce modèle a été sculpté pour TiBaBa. Il montre les grandes étapes du développement avec \(BabyArt.stages.count) formes : la plus proche de la semaine choisie est affichée.").ink()
                Text("La position, la couleur, le visage et les proportions sont illustratifs. Seule une échographie renseigne sur votre bébé.").ink()
                Text("Tailles et poids sont des moyennes. Un bébé plus petit ou plus grand peut être en parfaite santé.").inkSoft()
                Text("Glissez pour tourner, écartez deux doigts pour zoomer.").inkSoft()
            }.padding(26)
        }.paper()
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

/// État de la scène 3D, indépendant de la vue pour être testé.
@MainActor @Observable final class BabyScene {
    var yaw: Float = 0.75
    var pitch: Float = 0.05
    var zoom: Float = 1
    var lift: Float = 0
    var surroundings = false
    var headDown = false
    var failed = false
    @ObservationIgnored let root = Entity()
    @ObservationIgnored let spin = Entity()
    @ObservationIgnored var stage: Int?
    @ObservationIgnored private var cache: [Int: Entity] = [:]

    func reset() { yaw = 0.75; pitch = 0.05; zoom = 1; lift = 0 }
    func look(at f: BabyView.Focus?) { guard let f else { reset(); return }; let v = f.view; yaw = v.yaw; pitch = 0.05; zoom = v.zoom; lift = headDown ? -v.y : v.y }
    func rotate(dx: Float, dy: Float) { yaw += dx; pitch = min(1.1, max(-1.1, pitch + dy)) }

    /// Taille affichée : le bébé grandit nettement sans devenir illisible au début.
    static func scale(week: Int) -> Float { 0.62 + 0.38 * Float(min(40, max(5, week)) - 5) / 35 }

    func load(week: Int) async {
        guard let s = BabyArt.stage(for: week) else { return }
        if stage != s {
            stage = s
            if cache[s] == nil {
                guard let url = Bundle.main.url(forResource: String(format: "bebe-%02d", s), withExtension: "usdz"), let e = try? await Entity(contentsOf: url) else { failed = true; return }
                Self.polish(e); cache[s] = e
            }
            guard stage == s, let e = cache[s] else { return }
            for c in Array(spin.children) { c.removeFromParent() }
            spin.addChild(e)
        }
        apply(week: week)
    }
    func apply(week: Int, animated: Bool = true) {
        for name in ["placenta", "cordon"] { spin.findEntity(named: name)?.isEnabled = surroundings }
        var t = Transform(); t.rotation = simd_quatf(angle: pitch, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: headDown ? .pi : 0, axis: [0, 0, 1])
        t.scale = .init(repeating: Self.scale(week: week) * zoom); t.translation = [0, -lift * zoom * Self.scale(week: week), 0]
        if animated { spin.move(to: t, relativeTo: spin.parent, duration: 0.35, timingFunction: .easeOut) } else { spin.transform = t }
    }
    /// Matière : peau satinée et tiède, sans aspect plastique.
    private static func polish(_ e: Entity) {
        if var m = e.components[ModelComponent.self] {
            m.materials = m.materials.map { mat in
                guard var p = mat as? PhysicallyBasedMaterial else { return mat }
                p.roughness = 0.52; p.metallic = .init(floatLiteral: 0); p.specular = 0.35
                p.emissiveColor = .init(color: .init(red: 0.95, green: 0.42, blue: 0.34, alpha: 1), texture: p.baseColor.texture); p.emissiveIntensity = 0.10
                return p
            }
            e.components.set(m)
        }
        e.children.forEach(polish)
    }
}

struct BabyStage: View {
    let scene: BabyScene, week: Int
    @State private var last: CGSize = .zero
    @State private var pinch: Float?
    var body: some View {
        RealityView { content in
            content.camera = .virtual
            let cam = PerspectiveCamera(); cam.camera.fieldOfViewInDegrees = 34; cam.position = [0, 0, 3.7]; scene.root.addChild(cam)
            func light(_ from: SIMD3<Float>, _ power: Float, _ color: UIColor) { let l = DirectionalLight(); l.light.intensity = power; l.light.color = color; l.shadow = nil; l.look(at: .zero, from: from, relativeTo: nil); scene.root.addChild(l) }
            light([-2.2, 2.6, 3], 2600, UIColor(hex: 0xFFF0E6)); light([3, 0.8, -1.4], 2400, UIColor(hex: 0xFF9F8C)); light([-2.6, -1.2, -1.6], 1300, UIColor(hex: 0xD9A2D8)); light([0.6, -2, 2.4], 500, UIColor(hex: 0xFFC7BA))
            scene.root.addChild(scene.spin); content.add(scene.root)
        }
        .task(id: week) { await scene.load(week: week) }
        .onChange(of: [scene.yaw, scene.pitch, scene.zoom, scene.lift]) { scene.apply(week: week, animated: last == .zero && pinch == nil) }
        .onChange(of: scene.surroundings) { scene.apply(week: week) }.onChange(of: scene.headDown) { scene.lift = -scene.lift; scene.apply(week: week) }
        .gesture(DragGesture(minimumDistance: 4).onChanged { g in scene.rotate(dx: Float(g.translation.width - last.width) * 0.009, dy: Float(g.translation.height - last.height) * 0.006); last = g.translation }.onEnded { _ in last = .zero })
        .simultaneousGesture(MagnifyGesture().onChanged { g in if pinch == nil { pinch = scene.zoom }; scene.zoom = min(2.6, max(0.7, (pinch ?? 1) * Float(g.magnification))) }.onEnded { _ in pinch = nil })
        .accessibilityAdjustableAction { scene.rotate(dx: $0 == .increment ? 0.5 : -0.5, dy: 0) }
    }
}
