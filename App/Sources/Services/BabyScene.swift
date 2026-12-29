import RealityKit
import SwiftUI
import TiBaBaCore

/// Choix d’apparence du bébé 3D. Purement illustratifs et gardés sur l’iPhone.
struct BabyLook: Equatable {
    enum Skin: String, CaseIterable, Identifiable { case rose, sand = "sable", amber = "ambre", brown = "brun", ebony = "ebene"
        var id: String { rawValue }
        var title: String { switch self { case .rose: "Rosée"; case .sand: "Sable"; case .amber: "Ambrée"; case .brown: "Brune"; case .ebony: "Ébène" } }
        /// Multiplie la texture d’origine.
        var tint: UIColor { let h: UInt32 = switch self { case .rose: 0xFFFFFF; case .sand: 0xF2DEC8; case .amber: 0xCFB495; case .brown: 0x967C66; case .ebony: 0x644E40 }; return UIColor(hex: h) }
        var swatch: Color { let h: UInt32 = switch self { case .rose: 0xF1B7A4; case .sand: 0xE3B48F; case .amber: 0xC08A64; case .brown: 0x8A5A42; case .ebony: 0x5A372B }; return Color(hex: h) }
    }
    enum Iris: String, CaseIterable, Identifiable { case slate = "ardoise", brown = "brun", hazel = "noisette", green = "vert"
        var id: String { rawValue }
        var title: String { switch self { case .slate: "Ardoise"; case .brown: "Bruns"; case .hazel: "Noisette"; case .green: "Verts" } }
        var color: UIColor { let h: UInt32 = switch self { case .slate: 0x4A5563; case .brown: 0x4A2C1C; case .hazel: 0x7C5A2E; case .green: 0x4F6B45 }; return UIColor(hex: h) }
    }
    enum Hair: String, CaseIterable, Identifiable { case brown = "chatain", dark = "noir", blond, red = "roux", none = "aucun"
        var id: String { rawValue }
        var title: String { switch self { case .brown: "Châtain"; case .dark: "Noir"; case .blond: "Blond"; case .red: "Roux"; case .none: "Aucun" } }
        var color: UIColor { let h: UInt32 = switch self { case .brown, .none: 0x5B3A28; case .dark: 0x1C1412; case .blond: 0xC79F63; case .red: 0xA4532A }; return UIColor(hex: h) }
    }
    enum Light: String, CaseIterable, Identifiable { case soft = "douce", dawn = "aube", night = "nuit"
        var id: String { rawValue }
        var title: String { switch self { case .soft: "Douce"; case .dawn: "Aube"; case .night: "Nuit" } }
        /// Couleur et intensité des quatre lampes : principale, contre-jour, remplissage, bas.
        var lamps: [(UInt32, Float)] { switch self { case .soft: [(0xFFF0E6, 2600), (0xFF9F8C, 2400), (0xD9A2D8, 1300), (0xFFC7BA, 500)]; case .dawn: [(0xFFD9A8, 3100), (0xFF7F5C, 3000), (0xFFB4A0, 1100), (0xFFC08A, 700)]; case .night: [(0xB9C2FF, 1500), (0x8E7BE0, 2300), (0x6C8CE0, 1100), (0x9FA8FF, 300)] } }
        var veil: Color { switch self { case .soft: Color(hex: 0x3B1A35).opacity(0.18); case .dawn: Color(hex: 0xB0542E).opacity(0.22); case .night: Color(hex: 0x141034).opacity(0.62) } }
    }
    var skin = Skin.rose, iris = Iris.slate, hair = Hair.brown, light = Light.soft
}

/// Mouvements illustratifs. Fonction pure du temps, testée séparément : ils ne reproduisent pas ceux du bébé réel.
enum BabyMotion {
    /// Avant 7 SA, aucune articulation ne bouge. Les paupières ne s’ouvrent qu’à partir de 26 SA.
    static let eyesFrom = 26
    static func strength(week: Int) -> Float { switch week { case ..<7: 0; case 7: 0.25; case 8...9: 0.5; case 10...15: 1; case 16...30: 0.95; case 31...36: 0.75; default: 0.6 } }
    /// Amplitudes maximales, en degrés, vérifiées pour que les membres ne se traversent pas.
    static let reach: [String: SIMD3<Float>] = [
        "tete": [4, 9, 0], "bras_g": [-7, 0, 3], "bras_d": [-8, 0, 0], "avantbras_g": [-8, 0, 0], "avantbras_d": [6, 0, 0], "main_g": [10, 0, 0], "main_d": [8, 0, 0], "doigts_g": [-25, 0, 0], "doigts_d": [-25, 0, 0],
        "cuisse_g": [-8, 0, 0], "cuisse_d": [-5, 0, 0], "jambe_g": [24, 0, 0], "jambe_d": [16, 0, 0], "pied_g": [14, 0, 0], "pied_d": [12, 0, 0], "torse": [1.5, 0, 0], "paupiere_g": [-24, 0, 0], "paupiere_d": [-24, 0, 0]]
    /// Période en secondes et décalage de chaque articulation : aucun cycle visible à l’œil.
    private static let tempo: [String: (Float, Float)] = ["tete": (17, 0), "torse": (4.2, 0), "bras_g": (11, 2), "avantbras_g": (9, 3), "main_g": (7, 1), "doigts_g": (6, 0), "bras_d": (13, 6), "avantbras_d": (10, 5), "main_d": (8, 4), "doigts_d": (7, 2), "cuisse_g": (12, 7), "jambe_g": (12, 7.6), "pied_g": (6, 3), "cuisse_d": (15, 1), "jambe_d": (15, 1.7), "pied_d": (8, 5)]

    static func smooth(_ x: Float) -> Float { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
    /// Ouverture des yeux, de 0 à 1 : surtout fermés, avec quelques ouvertures lentes.
    static func eyelids(at t: Float, week: Int) -> Float {
        guard week >= eyesFrom else { return 0 }
        let c = t.truncatingRemainder(dividingBy: 14); return smooth((c - 5) / 0.7) * (1 - smooth((c - 9.4) / 0.5)) * (abs(c - 7.4) < 0.16 ? 0.1 : 1)
    }
    /// Rotation, en degrés, à ajouter à la position de repos.
    static func angles(_ joint: String, at time: Double, week: Int) -> SIMD3<Float> {
        guard let r = reach[joint] else { return .zero }
        let t = Float(time.truncatingRemainder(dividingBy: 100_000))
        if joint.hasPrefix("paupiere") { return r * eyelids(at: t, week: week) }
        guard let (period, shift) = tempo[joint] else { return .zero }
        let a = 0.5 - 0.5 * cos(2 * .pi * (t + shift) / period), b = 0.5 - 0.5 * cos(2 * .pi * (t + shift * 2) / (period * 1.618))
        return r * strength(week: week) * (joint == "torse" ? a : smooth(a * 0.65 + b * 0.55 - 0.25))
    }
}

extension Organ {
    /// Première semaine où une forme simplifiée est montrée en 3D. Avant, seul le texte explique ce qui se met en place.
    var modelFrom: Int { switch self { case .brain, .heart, .nerves, .senses: 6; case .lungs, .digestive: 7; case .kidneys, .skeleton: 8; case .muscles: 9 } }
    var icon: String { switch self { case .brain: "brain.head.profile"; case .heart: "heart"; case .lungs: "lungs"; case .digestive: "fork.knife"; case .kidneys: "drop"; case .skeleton: "figure.stand"; case .muscles: "figure.arms.open"; case .nerves: "bolt.horizontal"; case .senses: "ear" } }
    /// Zoom et angle qui montrent l’organe. Le centre est lu dans le modèle.
    var view: (zoom: Float, yaw: Float) { switch self { case .brain: (1.8, 0.9); case .heart: (2.9, 0.5); case .lungs: (2.6, 0.5); case .digestive: (2.1, 0.5); case .kidneys: (2.6, 0.9); case .skeleton, .muscles, .nerves: (1.15, 0.75); case .senses: (1.7, 0.35) } }
}

/// État de la scène 3D, indépendant de la vue pour être testé.
@MainActor @Observable final class BabyScene {
    var yaw: Float = 0.75
    var pitch: Float = 0.05
    var zoom: Float = 1
    /// Point du modèle ramené au centre de la zone libre.
    var focus: SIMD3<Float> = .zero
    /// Part de la hauteur couverte par une carte, de 0 à 0,7.
    var cover: Float = 0
    var surroundings = false
    var headDown = false
    var moving = true
    var organ: Organ?
    /// Montre l’organe seul, sans la silhouette.
    var isolated = false
    var look = BabyLook()
    private(set) var failed = false
    private(set) var loading = false
    /// Vrai tant qu’aucun modèle n’a été affiché : l’illustration le remplace.
    private(set) var empty = true
    /// Mouvement arrêté : « Réduire les animations », ou app en arrière-plan.
    @ObservationIgnored var still = false
    /// Abonnement gardé ici, et non par la vue : la vue et l’abonnement se retiendraient l’un l’autre.
    @ObservationIgnored var updates: EventSubscription?
    @ObservationIgnored let root = Entity()
    @ObservationIgnored let spin = Entity()
    @ObservationIgnored private(set) var stage: Int?
    @ObservationIgnored private var lamps: [DirectionalLight] = []
    @ObservationIgnored private var bodies: [Int: Entity] = [:]
    @ObservationIgnored private var organs: [Int: Entity] = [:]
    @ObservationIgnored private var recent: [Int] = []
    @ObservationIgnored private var rig: Rig?
    @ObservationIgnored private var clock = 0.0
    @ObservationIgnored private var blend: Float = 0
    /// Trois semaines en mémoire suffisent pour aller et venir sans attente.
    static let cacheSize = 3
    var cached: Int { bodies.count }

    /// Squelette du modèle affiché : pose de repos et noms courts des articulations.
    struct Rig { let model: ModelEntity, rest: [Transform], names: [String] }

    func reset() { yaw = 0.75; pitch = 0.05; zoom = 1; focus = .zero }
    /// Cadre l’organe choisi, ou tout le corps tant qu’il est trop petit pour être montré.
    func frame() {
        guard let organ, (stage ?? 0) >= organ.modelFrom, let e = inside?.findEntity(named: organ.rawValue) else { reset(); return }
        yaw = organ.view.yaw; pitch = 0.05; zoom = organ.view.zoom; focus = e.visualBounds(relativeTo: spin).center
    }
    private var inside: Entity? { spin.children.first { $0.name == "organes" } }
    func rotate(dx: Float, dy: Float) { yaw += dx; pitch = min(1.1, max(-1.1, pitch + dy)) }

    /// Taille affichée : le bébé grandit nettement sans devenir illisible au début.
    static func scale(week: Int) -> Float { 0.62 + 0.38 * Float(min(40, max(5, week)) - 5) / 35 }

    /// Hauteur visible à la distance du bébé, et débord du rendu autour de sa zone pour ne jamais couper le modèle.
    static let distance: Float = 3.7, half: Float = tan(17 * .pi / 180), span = 2 * distance * half, bleed: Float = 1.6
    func setUp() {
        guard lamps.isEmpty else { return }
        for from in [SIMD3<Float>(-2.2, 2.6, 3), [3, 0.8, -1.4], [-2.6, -1.2, -1.6], [0.6, -2, 2.4]] { let l = DirectionalLight(); l.shadow = nil; l.look(at: .zero, from: from, relativeTo: nil); root.addChild(l); lamps.append(l) }
        let cam = PerspectiveCamera(); cam.camera.fieldOfViewInDegrees = 2 * atan(Self.half * Self.bleed) * 180 / .pi; cam.position = [0, 0, Self.distance]; root.addChild(cam); root.addChild(spin); relight()
    }
    private func relight() { for (l, v) in zip(lamps, look.light.lamps) { l.light.color = UIColor(hex: v.0); l.light.intensity = v.1 } }

    static func file(_ name: String, week: Int) -> URL? { Bundle.main.url(forResource: String(format: "\(name)-%02d", week), withExtension: "usdz") }

    func load(week: Int) async {
        let s = BabyArt.stage(for: week)
        if stage != s || spin.children.isEmpty {
            stage = s
            if bodies[s] == nil {
                loading = true; defer { if stage == s { loading = false } }
                guard let e = await model("bebe", week: s) else { if stage == s { failed = true }; return }
                if bodies[s] == nil { Self.polish(e); bodies[s] = e }
            }
            guard stage == s, let e = bodies[s] else { return }
            failed = false; keep(s)
            for c in Array(spin.children) { c.removeFromParent() }
            rig = Self.rig(in: e); blend = 0; dress(body: e); spin.addChild(e); loading = false; empty = false
        }
        await loadOrgans(); dress(); if organ != nil { frame() }; apply(week: week)
    }
    /// Lecture directe, sur le fil principal. La lecture asynchrone de RealityKit libère sa demande sur un autre fil
    /// pendant que le moteur la parcourt : sur iOS 18, l’app s’arrêtait parfois (AssetManager::updateLoadRequests).
    private func model(_ name: String, week: Int) async -> Entity? {
        guard let url = Self.file(name, week: week) else { return nil }
        // Laisse d’abord l’illustration et la carte s’afficher. Une semaine déjà dépassée, ou lue entre-temps, n’est pas relue.
        try? await Task.sleep(for: .milliseconds(30))
        guard stage == week else { return nil }
        if let ready = name == "bebe" ? bodies[week] : organs[week] { return ready }
        return try? Entity.load(contentsOf: url)
    }
    private func keep(_ s: Int) {
        recent.removeAll { $0 == s }; recent.append(s)
        while recent.count > Self.cacheSize { let old = recent.removeFirst(); bodies[old] = nil; organs[old] = nil }
    }
    /// Les organes ne sont chargés que lorsqu’on les demande.
    func loadOrgans() async {
        guard let organ, let s = stage, s >= organ.modelFrom else { return }
        if organs[s] == nil, let e = await model("organes", week: s), organs[s] == nil { e.name = "organes"; organs[s] = e }
        guard stage == s, let e = organs[s], e.parent == nil else { return }
        spin.addChild(e)
    }

    /// Applique l’apparence, la transparence et l’organe choisi.
    func dress(body incoming: Entity? = nil) {
        relight()
        let body = incoming ?? spin.children.first { $0.name != "organes" }, inside = self.inside
        let shown = organ.map { (stage ?? 0) >= $0.modelFrom } ?? false
        inside?.isEnabled = shown
        if let inside, let organ { for o in Organ.allCases { inside.findEntity(named: o.rawValue)?.isEnabled = o == organ } }
        for n in ["placenta", "cordon"] { body?.findEntity(named: n)?.isEnabled = surroundings && !shown }
        body?.isEnabled = !(shown && isolated)
        if let m = rig?.model { Self.paint(m, look: look, clear: shown) }
    }
    private static func strands(_ p: PhysicallyBasedMaterial) -> PhysicallyBasedMaterial.Texture? { if case let .transparent(o) = p.blending, let t = o.texture { return t }; return p.baseColor.texture }
    static func paint(_ e: ModelEntity, look: BabyLook, clear: Bool) {
        guard var m = e.model else { return }
        for i in m.materials.indices {
            guard var p = m.materials[i] as? PhysicallyBasedMaterial else { continue }
            switch i {
            case 0: p.baseColor.tint = look.skin.tint; p.emissiveIntensity = look.skin == .rose ? 0.10 : 0.04; p.blending = clear ? .transparent(opacity: 0.20) : .opaque
            case 2: p.baseColor.tint = look.iris.color; p.blending = clear ? .transparent(opacity: 0.1) : .opaque
            case 4:
                // Sans seuil ni mat, la coque transparente garderait un reflet visible sur les peaux foncées.
                p.opacityThreshold = 0.08; p.specular = 0.0; p.roughness = 1.0; p.baseColor.tint = look.hair.color; p.blending = .transparent(opacity: .init(scale: clear || look.hair == .none ? 0 : 1, texture: strands(p)))
            default: p.blending = clear ? .transparent(opacity: 0.1) : .opaque
            }
            m.materials[i] = p
        }
        e.model = m
    }

    func apply(week: Int, animated: Bool = true) {
        var t = Transform(); t.rotation = simd_quatf(angle: pitch, axis: [1, 0, 0]) * simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: headDown ? .pi : 0, axis: [0, 0, 1])
        let k = Self.scale(week: week) * zoom * (1 - cover * 0.75)
        t.scale = .init(repeating: k); t.translation = [0, cover / 2 * Self.span, 0] - t.rotation.act(focus) * k
        if animated { spin.move(to: t, relativeTo: spin.parent, duration: 0.35, timingFunction: .easeOut) } else { spin.transform = t }
    }

    /// Fait avancer les mouvements. À l’arrêt, le bébé revient doucement à sa position initiale.
    func tick(_ dt: Double, still: Bool) {
        guard let rig, let s = stage else { return }
        let run = moving && !still && organ == nil, goal: Float = run ? 1 : 0
        if blend == goal, goal == 0 { return }
        if run { clock += min(dt, 0.1) }
        blend = goal > blend ? min(1, blend + Float(dt) / 1.2) : max(0, blend - Float(dt) / 0.8)
        rig.model.jointTransforms = Self.pose(rig, at: clock, week: s, blend: BabyMotion.smooth(blend))
    }
    static func pose(_ rig: Rig, at time: Double, week: Int, blend: Float) -> [Transform] {
        var out = rig.rest
        for (i, n) in rig.names.enumerated() {
            let a = BabyMotion.angles(n, at: time, week: week) * blend * .pi / 180; if a == .zero { continue }
            out[i].rotation = rig.rest[i].rotation * simd_quatf(angle: a.y, axis: [0, 1, 0]) * simd_quatf(angle: a.x, axis: [1, 0, 0]) * simd_quatf(angle: a.z, axis: [0, 0, 1])
        }
        return out
    }
    static func rig(in e: Entity) -> Rig? {
        if let m = e as? ModelEntity, !m.jointNames.isEmpty { return Rig(model: m, rest: m.jointTransforms, names: m.jointNames.map { $0.split(separator: "/").last.map(String.init) ?? $0 }) }
        for c in e.children { if let r = rig(in: c) { return r } }
        return nil
    }
    /// Matière : peau satinée et tiède, sans aspect plastique.
    private static func polish(_ e: Entity) {
        if var m = e.components[ModelComponent.self] {
            m.materials = m.materials.enumerated().map { i, mat in
                guard var p = mat as? PhysicallyBasedMaterial else { return mat }
                let wet = m.materials.count >= 4 && (1...3).contains(i)
                p.roughness = wet ? 0.15 : 0.52; p.metallic = .init(floatLiteral: 0); p.specular = wet ? 0.6 : 0.35
                if !wet, i == 0 { p.emissiveColor = .init(color: .init(red: 0.95, green: 0.42, blue: 0.34, alpha: 1), texture: p.baseColor.texture); p.emissiveIntensity = 0.10 }
                return p
            }
            e.components.set(m)
        }
        e.children.forEach(polish)
    }
}

struct BabyStage: View {
    let scene: BabyScene, week: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var last: CGSize = .zero
    @State private var pinch: Float?
    var body: some View {
        GeometryReader { g in RealityView { content in
            content.camera = .virtual
            scene.setUp(); content.add(scene.root)
            scene.updates = content.subscribe(to: SceneEvents.Update.self) { [weak scene] e in MainActor.assumeIsolated { if let scene { scene.tick(e.deltaTime, still: scene.still) } } }
        }.frame(width: g.size.width, height: g.size.height * CGFloat(BabyScene.bleed)).position(x: g.size.width / 2, y: g.size.height / 2) }
        .overlay { if scene.loading { ProgressView().tint(.white).controlSize(.large) } }
        .onChange(of: reduce || phase != .active, initial: true) { _, s in scene.still = s }
        .task(id: week) { await scene.load(week: week) }
        .task(id: scene.organ) { if scene.stage != nil { await scene.loadOrgans(); scene.dress(); scene.frame(); scene.apply(week: week) } }
        .onChange(of: scene.look) { scene.dress() }.onChange(of: scene.isolated) { scene.dress() }
        .onChange(of: scene.cover) { scene.apply(week: week) }
        .onChange(of: [scene.yaw, scene.pitch, scene.zoom]) { scene.apply(week: week, animated: last == .zero && pinch == nil) }
        .onChange(of: scene.surroundings) { scene.dress() }.onChange(of: scene.headDown) { scene.apply(week: week) }
        .gesture(DragGesture(minimumDistance: 4).onChanged { g in scene.rotate(dx: Float(g.translation.width - last.width) * 0.009, dy: Float(g.translation.height - last.height) * 0.006); last = g.translation }.onEnded { _ in last = .zero })
        .simultaneousGesture(MagnifyGesture().onChanged { g in if pinch == nil { pinch = scene.zoom }; scene.zoom = min(3.5, max(0.7, (pinch ?? 1) * Float(g.magnification))) }.onEnded { _ in pinch = nil })
    }
}
