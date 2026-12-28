import SwiftUI
import TiBaBaCore

extension Font {
    /// Titres : New York, la sérif d’Apple, pour une voix éditoriale et douce.
    static func display(_ style: Font.TextStyle, _ weight: Font.Weight = .medium) -> Font { .system(style, design: .serif).weight(weight) }
}

extension View {
    func paper() -> some View { background(Tint.paper.ignoresSafeArea()) }
    /// Surface principale. Rayon 26, ombre teintée très légère, filet en mode sombre.
    func surface(_ radius: CGFloat = 26, fill: Color = Tint.surface) -> some View {
        background(fill, in: .rect(cornerRadius: radius, style: .continuous))
            .shadow(color: Color(light: 0x7B3F55, dark: 0x000000).opacity(0.07), radius: 16, y: 6)
    }
    func ink() -> some View { foregroundStyle(Tint.ink) }
    func inkSoft() -> some View { foregroundStyle(Tint.inkSoft) }
    /// Apparition douce, supprimée si l’utilisateur réduit les animations.
    func rise(_ index: Int = 0) -> some View { modifier(Rise(index: index)) }
    @ViewBuilder func glassIfAvailable(_ shape: some Shape = Capsule()) -> some View {
        if #available(iOS 26, *) { glassEffect(.regular, in: AnyShape(shape)) } else { background(.ultraThinMaterial, in: AnyShape(shape)) }
    }
}

private struct Rise: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content.opacity(shown || reduce ? 1 : 0).offset(y: shown || reduce ? 0 : 18)
            .onAppear { withAnimation(.spring(duration: 0.7, bounce: 0.18).delay(Double(index) * 0.06)) { shown = true } }
    }
}

struct MainButtonStyle: ButtonStyle {
    var tint = Tint.roseFill
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(.white).multilineTextAlignment(.center).padding(.vertical, 16).padding(.horizontal, 24).frame(maxWidth: .infinity, minHeight: 54)
            .background(tint.gradient, in: .rect(cornerRadius: 20, style: .continuous)).opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1).animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
struct SoftButtonStyle: ButtonStyle {
    var fill = Tint.blush, text = Tint.rose
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.semibold)).foregroundStyle(text).padding(.vertical, 11).padding(.horizontal, 18).frame(minHeight: 44)
            .background(fill, in: .capsule).scaleEffect(configuration.isPressed ? 0.96 : 1).animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.scaleEffect(configuration.isPressed ? 0.975 : 1).animation(.snappy(duration: 0.22), value: configuration.isPressed).contentShape(.rect) }
}

struct SectionTitle: View {
    let text: String; var action: (String, () -> Void)?
    init(_ text: String, action: (String, () -> Void)? = nil) { self.text = text; self.action = action }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.display(.title2)).ink().accessibilityAddTraits(.isHeader)
            Spacer()
            if let action { Button(action: action.1) { Text(action.0).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(.rect) } }
        }
    }
}

struct Tag: View {
    let text: String; var icon: String?; var fill = Tint.blush; var color = Tint.rose
    var body: some View {
        HStack(spacing: 5) { if let icon { Image(systemName: icon).imageScale(.small) }; Text(text) }
            .font(.caption.weight(.semibold)).foregroundStyle(color).padding(.horizontal, 10).padding(.vertical, 5).background(fill, in: .capsule)
    }
}

/// Lien vers la source officielle d’un contenu.
struct SourceLink: View {
    let id: String
    var body: some View {
        if let r = Reference.get(id) {
            Link(destination: r.url) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "checkmark.seal").imageScale(.small)
                    Text("\(r.publisher) : \(r.title)").multilineTextAlignment(.leading)
                    Image(systemName: "arrow.up.right").imageScale(.small)
                }.font(.footnote).foregroundStyle(Tint.inkSoft).frame(minHeight: 44)
            }.accessibilityHint("Ouvre la source dans le navigateur")
        }
    }
}

struct EmptyState: View {
    let art: String, title: String, text: String; var button: (String, () -> Void)?
    var body: some View {
        VStack(spacing: 12) {
            Image(art).resizable().scaledToFit().frame(height: 120).accessibilityHidden(true)
            Text(title).font(.display(.title3)).ink().multilineTextAlignment(.center)
            Text(text).font(.subheadline).inkSoft().multilineTextAlignment(.center)
            if let button { Button(button.0, action: button.1).buttonStyle(SoftButtonStyle()).padding(.top, 6) }
        }.padding(28).frame(maxWidth: .infinity)
    }
}

struct Toast: View {
    let text: String
    var body: some View { Text(text).font(.subheadline.weight(.semibold)).ink().padding(.horizontal, 20).padding(.vertical, 13).glassIfAvailable().shadow(color: .black.opacity(0.12), radius: 14, y: 6).accessibilityHidden(true) }
}

/// Visage dessiné, de 1 (difficile) à 5 (rayonnante).
struct MoodFace: View {
    let value: Int; var selected = true
    static let names = ["Difficile", "Fragile", "Calme", "Bien", "Rayonnante"]
    static let colors = [Color(hex: 0x9FA8D8), Color(hex: 0xC3A9DC), Color(hex: 0xEBCFA6), Color(hex: 0xF3AFA8), Color(hex: 0xF08FA8)]
    var body: some View {
        Canvas { c, s in
            let r = CGRect(origin: .zero, size: s).insetBy(dx: 1, dy: 1), w = s.width
            c.fill(Path(ellipseIn: r), with: .linearGradient(Gradient(colors: [Self.colors[value - 1].opacity(0.75), Self.colors[value - 1]]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            let ink = GraphicsContext.Shading.color(Color(hex: 0x4A2238)), st = StrokeStyle(lineWidth: w * 0.055, lineCap: .round)
            for x in [0.34, 0.66] {
                var p = Path()
                if value >= 4 { p.addArc(center: CGPoint(x: w * x, y: w * 0.45), radius: w * 0.065, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false) }
                else if value == 3 { p.move(to: CGPoint(x: w * (x - 0.06), y: w * 0.43)); p.addLine(to: CGPoint(x: w * (x + 0.06), y: w * 0.43)) }
                else { p.addArc(center: CGPoint(x: w * x, y: w * 0.41), radius: w * 0.06, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false) }
                c.stroke(p, with: ink, style: st)
            }
            let bend = [-0.10, -0.05, 0.0, 0.10, 0.17][value - 1]; var m = Path()
            m.move(to: CGPoint(x: w * 0.36, y: w * (0.64 - bend * 0.3))); m.addQuadCurve(to: CGPoint(x: w * 0.64, y: w * (0.64 - bend * 0.3)), control: CGPoint(x: w * 0.5, y: w * (0.64 + bend * 1.6)))
            c.stroke(m, with: ink, style: st)
        }.aspectRatio(1, contentMode: .fit).saturation(selected ? 1 : 0.35).opacity(selected ? 1 : 0.6).accessibilityHidden(true)
    }
}

/// Choix sur 5 niveaux, dessiné comme une rangée de perles.
struct LevelPicker: View {
    let title: String; @Binding var value: Int?; var low = "Aucune", high = "Forte"; var tint = Tint.rose
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(title).font(.subheadline.weight(.semibold)).ink(); Spacer(); Text(label).font(.caption).inkSoft() }
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { i in
                    Button { withAnimation(.snappy) { value = value == i ? nil : i } } label: {
                        Capsule().fill(value.map { i <= $0 && $0 > 0 } == true ? tint : (value == i ? tint.opacity(0.35) : Tint.track)).frame(height: 14 + CGFloat(i) * 4).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityLabel("\(title), niveau \(i) sur 5").accessibilityAddTraits(value == i ? .isSelected : [])
                }
            }.sensoryFeedback(.selection, trigger: value)
        }
    }
    private var label: String { guard let value else { return "Non renseigné" }; return value == 0 ? low : value == 5 ? high : "\(value) sur 5" }
}

struct Notice: View {
    let text: String; var icon = "info.circle"
    var body: some View {
        Label { Text(text).font(.footnote).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: icon) }.inkSoft().padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Tint.sunken, in: .rect(cornerRadius: 16, style: .continuous))
    }
}

/// Disposition fluide pour les étiquettes.
struct Flow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(proposal.width ?? 320, subviews).size }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, place(b.width, subviews).points) { v.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .init(width: min(b.width, v.sizeThatFits(.unspecified).width), height: nil)) }
    }
    private func place(_ width: CGFloat, _ s: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, pts: [CGPoint] = []
        for v in s { let d = v.sizeThatFits(.init(width: width, height: nil)); if x > 0, x + d.width > width { x = 0; y += row + spacing; row = 0 }; pts.append(.init(x: x, y: y)); x += d.width + spacing; row = max(row, d.height) }
        return (CGSize(width: width, height: y + row), pts)
    }
}

extension CareCategory {
    var icon: String { switch self { case .consultation: "stethoscope"; case .ultrasound: "waveform.path.ecg.rectangle"; case .lab: "testtube.2"; case .prevention: "shield.lefthalf.filled"; case .preparation: "figure.mind.and.body"; case .admin: "folder"; case .personal: "star" } }
    var color: Color { switch self { case .consultation: Tint.rose; case .ultrasound: Tint.mauve; case .lab: Tint.clay; case .prevention: Tint.sage; case .preparation: Tint.mauve; case .admin: Tint.clay; case .personal: Tint.rose } }
    var fill: Color { switch self { case .consultation, .personal: Tint.blush; case .ultrasound, .preparation: Tint.lilac; case .lab, .admin: Tint.sand; case .prevention: Tint.sageSoft } }
}
extension Food.Level {
    var color: Color { switch self { case .ok: Tint.sage; case .care: Tint.clay; case .avoid: Tint.alert } }
    var fill: Color { switch self { case .ok: Tint.sageSoft; case .care: Tint.sand; case .avoid: Tint.alertSoft } }
    var icon: String { switch self { case .ok: "checkmark"; case .care: "exclamationmark"; case .avoid: "xmark" } }
}
extension Date {
    var timeText: String { formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR"))) }
    var day: Day { Day(self) }
}

/// Lueur organique du ventre maternel, utilisée derrière le bébé.
struct WombGlow: View {
    /// Fins vaisseaux en transparence. Types explicites : l’expression d’origine dépassait les capacités de certaines versions de Xcode.
    private static func vessels(_ c: inout GraphicsContext, size s: CGSize, width w: CGFloat) {
        var rng = Seeded(seed: 11)
        let reach: CGFloat = w * 0.62 * 1.25, step: CGFloat = w * 0.07
        for i in 0..<16 {
            let a: Double = Double(i) / 16 * 2 * Double.pi
            var pt = CGPoint(x: s.width / 2 + CGFloat(cos(a)) * reach, y: s.height * 0.46 + CGFloat(sin(a)) * reach)
            var p = Path(); p.move(to: pt)
            var dir: Double = a + Double.pi
            for _ in 0..<6 {
                dir += Double.random(in: -0.55...0.55, using: &rng)
                let n = CGPoint(x: pt.x + CGFloat(cos(dir)) * step, y: pt.y + CGFloat(sin(dir)) * step)
                let mid = CGPoint(x: (pt.x + n.x) / 2 + 8, y: (pt.y + n.y) / 2 - 6)
                p.addQuadCurve(to: n, control: mid); pt = n
            }
            c.stroke(p, with: .color(Color(hex: 0x8E2F4E).opacity(0.22)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                RadialGradient(colors: [Color(hex: 0xFFD9C9), Color(hex: 0xF3A79B), Color(hex: 0xC9647A), Color(hex: 0x7C3557), Color(hex: 0x3B1A35)], center: .init(x: 0.5, y: 0.46), startRadius: 0, endRadius: w * 0.98)
                Canvas { c, s in Self.vessels(&c, size: s, width: w) }.blur(radius: 1.6)
            }
        }.accessibilityHidden(true)
    }
}
struct Seeded: RandomNumberGenerator { var seed: UInt64; mutating func next() -> UInt64 { seed = seed &* 6364136223846793005 &+ 1442695040888963407; var x = seed; x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33; return x } }

/// Particules lentes, comme en suspension. Immobiles si les animations sont réduites.
struct Drift: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduce)) { t in
            Canvas { c, s in
                var rng = Seeded(seed: 5); let time = reduce ? 0 : t.date.timeIntervalSinceReferenceDate
                for _ in 0..<26 {
                    let x = Double.random(in: 0...1, using: &rng), y = Double.random(in: 0...1, using: &rng), r = Double.random(in: 1.2...4.2, using: &rng), v = Double.random(in: 0.004...0.014, using: &rng)
                    let yy = (y - time * v).truncatingRemainder(dividingBy: 1), py = (yy < 0 ? yy + 1 : yy) * s.height, px = x * s.width + sin(time * 0.3 + y * 9) * 9
                    c.fill(Path(ellipseIn: CGRect(x: px, y: py, width: r, height: r)), with: .color(.white.opacity(0.10 + 0.26 * x)))
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
