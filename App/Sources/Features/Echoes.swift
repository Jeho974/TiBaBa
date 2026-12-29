import SwiftUI
import TiBaBaCore

/// Galerie pédagogique d’images de synthèse. Elle ne contient jamais les échographies personnelles, rangées dans « Mes échographies ».
struct EchoGallery: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var week = 0
    @State private var trimester: Trimester?
    @State private var kind = ""
    @State private var onlyWeek = false
    @State private var open: EchoPlate?
    private let columns = [GridItem(.adaptive(minimum: 158), spacing: 12, alignment: .top)]
    private var near: Int { EchoPlate.all.map(\.week).min { abs($0 - week) < abs($1 - week) } ?? 22 }
    private var plates: [EchoPlate] { EchoPlate.all.filter { p in (trimester == nil || p.trimester == trimester) && (kind.isEmpty || p.kind == kind) && (!onlyWeek || p.week == near) } }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Comprendre une échographie").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Notice(text: "Images de synthèse, dessinées pour TiBaBa. Aucune ne vient d’une vraie patiente. Elles aident à se repérer, pas à interpréter vos propres images.", icon: "wand.and.stars")
                ScrollView(.horizontal) { HStack(spacing: 8) {
                    filter("Tout", trimester == nil && kind.isEmpty && !onlyWeek) { trimester = nil; kind = ""; onlyWeek = false }
                    if week > 0 { filter("Vers \(near) SA", onlyWeek) { onlyWeek.toggle(); trimester = nil } }
                    ForEach(Trimester.allCases) { t in filter(t.title, trimester == t) { trimester = trimester == t ? nil : t; onlyWeek = false } }
                    filter("2D", kind == "2D") { kind = kind == "2D" ? "" : "2D" }; filter("3D", kind == "3D") { kind = kind == "3D" ? "" : "3D" }
                }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
                if plates.isEmpty { EmptyState(art: "tool-parchemin", title: "Aucune image", text: "Essayez un autre filtre.") }
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(plates) { p in
                        Button { open = p } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image("echo-" + p.id).resizable().scaledToFill().frame(height: 128).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 18, style: .continuous))
                                Text(p.title).font(.subheadline.weight(.semibold)).ink().lineLimit(typeSize.isAccessibilitySize ? 4 : 2, reservesSpace: !typeSize.isAccessibilitySize); Text("\(p.week) SA · \(p.kind)").font(.caption).inkSoft()
                            }.multilineTextAlignment(.leading).contentShape(.rect)
                        }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityLabel("\(p.title), \(p.week) SA, image de synthèse \(p.kind)").accessibilityIdentifier("echo-" + p.id)
                    }
                }
                SourceLink(id: "examens")
            }.padding(20)
        }.paper().navigationTitle("Galerie").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $open) { EchoDetail(plate: $0, all: plates) }
    }
    private func filter(_ t: String, _ on: Bool, _ action: @escaping () -> Void) -> some View { Button { withAnimation(.snappy) { action() } } label: { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? .white : Tint.ink).padding(.horizontal, 15).frame(minHeight: 44).background(on ? Tint.roseFill : Tint.surface, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : []) }
}

/// Image en plein écran : zoom, repères numérotés et explications.
struct EchoDetail: View {
    @Environment(\.dismiss) private var dismiss
    @State var plate: EchoPlate
    let all: [EchoPlate]
    @State private var marks = true
    @State private var zoom = 1.0
    @State private var base = 1.0
    @State private var offset = CGSize.zero
    @State private var start = CGSize.zero
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: 0x120B10).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    picture.padding(.top, 58)
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) { Text("\(plate.week) SA · \(plate.trimester.title) · \(plate.kind)").font(.subheadline.weight(.semibold)).foregroundStyle(Color(hex: 0xF2A3BC)); Text(plate.title).font(.display(.title)).accessibilityAddTraits(.isHeader) }
                        HStack { Toggle("Repères", isOn: $marks.animation()).toggleStyle(.button).buttonStyle(.bordered).tint(Color(hex: 0xF2A3BC)).accessibilityIdentifier("echoMarks"); if zoom > 1 { Button("Taille réelle") { withAnimation(.snappy) { rest() } }.buttonStyle(.bordered).tint(.white) }; Spacer(); arrow(-1, "chevron.left", "Image précédente"); arrow(1, "chevron.right", "Image suivante") }
                        if marks { VStack(alignment: .leading, spacing: 8) { ForEach(Array(plate.marks.enumerated()), id: \.offset) { i, m in HStack(spacing: 10) { number(i + 1); Text(m.label).font(.headline) }.accessibilityElement(children: .combine) } } }
                        Text(plate.text).font(.system(.body, design: .serif)).lineSpacing(6)
                        Text(plate.limits).font(.subheadline).foregroundStyle(.white.opacity(0.85)).lineSpacing(3)
                        Text("Image de synthèse simplifiée, sans valeur de diagnostic. Une image réelle dépend de l’appareil, de la position du bébé et du corps de la mère.").font(.footnote).foregroundStyle(.white.opacity(0.8))
                    }.padding(.horizontal, 22).padding(.bottom, 40)
                }
            }.scrollDisabled(zoom > 1)
            Button { dismiss() } label: { Image(systemName: "xmark").font(.headline).frame(width: 46, height: 46).background(.white.opacity(0.16), in: .circle) }.padding(.horizontal, 16).padding(.top, 6).accessibilityLabel("Fermer").accessibilityIdentifier("closeEcho")
        }.foregroundStyle(.white).environment(\.colorScheme, .dark).onChange(of: plate) { rest() }
    }
    private var picture: some View {
        Image("echo-" + plate.id).resizable().scaledToFit().overlay { if marks { GeometryReader { g in ForEach(Array(plate.marks.enumerated()), id: \.offset) { i, m in number(i + 1).scaleEffect(1 / zoom).position(x: g.size.width * m.x, y: g.size.height * m.y) } } } }
            .scaleEffect(zoom).offset(offset).frame(maxWidth: .infinity).clipped().contentShape(.rect)
            .gesture(MagnifyGesture().onChanged { zoom = min(4, max(1, base * $0.magnification)) }.onEnded { _ in base = zoom; if zoom == 1 { rest() } })
            .simultaneousGesture(DragGesture().onChanged { g in offset = CGSize(width: start.width + g.translation.width, height: start.height + g.translation.height) }.onEnded { _ in start = offset }, isEnabled: zoom > 1)
            .onTapGesture(count: 2) { withAnimation(.snappy) { if zoom > 1 { rest() } else { zoom = 2.2; base = 2.2 } } }
            .accessibilityElement().accessibilityLabel("Image de synthèse : \(plate.title)").accessibilityAddTraits(.isImage)
    }
    private func rest() { zoom = 1; base = 1; offset = .zero; start = .zero }
    private func number(_ i: Int) -> some View { Text("\(i)").font(.system(size: 13, weight: .bold)).foregroundStyle(Color(hex: 0x3E2338)).frame(width: 24, height: 24).background(Color(hex: 0xFFD9C9), in: .circle).overlay { Circle().stroke(Color(hex: 0x3E2338).opacity(0.6), lineWidth: 1) } }
    private func arrow(_ d: Int, _ icon: String, _ label: String) -> some View {
        let i = (all.firstIndex(of: plate) ?? 0) + d, ok = all.indices.contains(i)
        return Button { if ok { withAnimation(.smooth) { plate = all[i] } } } label: { Image(systemName: icon).font(.headline).frame(width: 44, height: 44).opacity(ok ? 1 : 0.3) }.disabled(!ok).accessibilityLabel(label)
    }
}
