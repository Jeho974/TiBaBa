import SwiftData
import SwiftUI
import TiBaBaCore

/// Session en cours, gardée sur disque : fermer l’app ne fait rien perdre.
struct LiveKicks: Codable, Equatable {
    var start: Date, times: [Date]
    static let key = "liveKicks"
    static func load(_ d: UserDefaults = .standard) -> LiveKicks? { d.data(forKey: key).flatMap { try? JSONDecoder().decode(Self.self, from: $0) } }
    static func store(_ v: LiveKicks?, _ d: UserDefaults = .standard) { if let v, let x = try? JSONEncoder().encode(v) { d.set(x, forKey: key) } else { d.removeObject(forKey: key) } }
}

struct KicksView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query(sort: \KickSession.start, order: .reverse) private var history: [KickSession]
    @State private var live = LiveKicks.load()
    @State private var pulse = 0
    @State private var removing: KickSession?

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    VStack(spacing: 6) {
                        Text(live.map { Format.clock(t.date.timeIntervalSince($0.start)) } ?? "Prête quand vous l’êtes").font(live == nil ? .display(.title3) : .system(.title, design: .rounded, weight: .medium).monospacedDigit()).inkSoft()
                    }
                }
                Button(action: tap) {
                    ZStack {
                        ForEach(0..<3) { i in Circle().fill(Tint.rose.opacity(0.10)).scaleEffect(1 + CGFloat(i) * 0.14) }
                        Circle().fill(RadialGradient(colors: [Color(hex: 0xF7BFC0), Color(hex: 0xC2587C)], center: .init(x: 0.35, y: 0.28), startRadius: 0, endRadius: 210))
                        VStack(spacing: 0) {
                            Image("tool-pieds").resizable().scaledToFit().frame(height: 70)
                            Text("\(live?.times.count ?? 0)").font(.system(size: 70, weight: .medium, design: .serif)).contentTransition(.numericText()).foregroundStyle(.white)
                            Text(live == nil ? "Toucher au premier coup" : "Toucher à chaque coup").font(.footnote.weight(.semibold)).multilineTextAlignment(.center).frame(width: 150).dynamicTypeSize(...DynamicTypeSize.xxLarge).foregroundStyle(.white)
                        }.shadow(color: Color(hex: 0x6E2A48).opacity(0.55), radius: 5)
                    }.frame(width: 250, height: 250).padding(.vertical, 34).phaseAnimator([1.0, 1.05, 1.0], trigger: pulse) { v, s in v.scaleEffect(s) } animation: { _ in .spring(duration: 0.22, bounce: 0.5) }
                }.buttonStyle(PressStyle()).sensoryFeedback(.impact(weight: .medium), trigger: pulse).accessibilityLabel("Compter un mouvement").accessibilityValue("\(live?.times.count ?? 0)").accessibilityIdentifier("kick")
                if let l = live {
                    HStack(spacing: 12) {
                        Button("Annuler le dernier") { withAnimation(.snappy) { undo() } }.buttonStyle(SoftButtonStyle()).disabled(l.times.isEmpty)
                        Button("Terminer") { finish() }.buttonStyle(SoftButtonStyle(fill: Tint.roseFill, text: .white)).accessibilityIdentifier("kickEnd")
                    }
                }
                Notice(text: "Apprenez à connaître son rythme. S’il bouge nettement moins que d’habitude, ou plus du tout, n’attendez pas : appelez votre maternité, même la nuit.", icon: "phone")
                Text("Ce compteur est facultatif. La Haute Autorité de santé ne recommande pas de compter systématiquement les mouvements : ce qui compte, c’est un changement par rapport aux jours précédents. Un bon score ne doit jamais vous retenir d’appeler.").font(.footnote).inkSoft()
                SourceLink(id: "has2005")
                if !history.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionTitle("Vos séances")
                        ForEach(history) { s in
                            let k = KickSummary(times: s.times, start: s.start, end: s.end)
                            HStack(spacing: 14) {
                                Text("\(k.count)").font(.system(.title, design: .serif, weight: .medium)).foregroundStyle(Tint.rose).frame(minWidth: 40)
                                VStack(alignment: .leading, spacing: 6) { Text("\(s.start.day.formatted(.dayMonth)) à \(s.start.timeText)").font(.subheadline.weight(.semibold)).ink(); KickLine(session: s); Text(Format.duration(k.duration)).font(.caption).inkSoft() }.frame(maxWidth: .infinity, alignment: .leading)
                                Button { removing = s } label: { Image(systemName: "trash").imageScale(.small).inkSoft().frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Supprimer la séance")
                            }.padding(.vertical, 4)
                        }
                    }
                }
            }.padding(20)
        }.paper().navigationTitle("Mouvements").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Supprimer cette séance ?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) { Button("Supprimer", role: .destructive) { if let r = removing { context.delete(r); context.commit(model) } } }
    }
    private func tap() { withAnimation(.snappy) { if live == nil { live = .init(start: .now, times: [.now]) } else { live?.times.append(.now) } }; pulse += 1; LiveKicks.store(live) }
    private func undo() { _ = live?.times.popLast(); if live?.times.isEmpty == true { live = nil }; LiveKicks.store(live) }
    private func finish() {
        guard let l = live else { return }
        context.insert(KickSession(start: l.start, end: .now, times: l.times))
        do { try context.save(); withAnimation { live = nil }; LiveKicks.store(nil); model.say("Séance enregistrée") } catch { context.rollback(); model.say("Enregistrement impossible. La séance continue.") }
    }
}
/// Chaque coup placé sur la durée de la séance.
private struct KickLine: View {
    let session: KickSession
    var body: some View {
        Canvas { c, s in
            let d = max(1, session.end.timeIntervalSince(session.start)); var p = Path(); p.move(to: .init(x: 0, y: s.height / 2)); p.addLine(to: .init(x: s.width, y: s.height / 2)); c.stroke(p, with: .color(Tint.line), lineWidth: 2)
            for t in session.times { let x = CGFloat(t.timeIntervalSince(session.start) / d) * (s.width - 7); c.fill(Path(ellipseIn: CGRect(x: x, y: s.height / 2 - 3.5, width: 7, height: 7)), with: .color(Tint.rose)) }
        }.frame(height: 10).accessibilityHidden(true)
    }
}

struct ContractionsView: View {
    static let key = "liveContraction"
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \Contraction.start, order: .reverse) private var all: [Contraction]
    @State private var running = UserDefaults.standard.object(forKey: ContractionsView.key) as? Date
    @State private var clear = false

    /// Réévalué chaque minute, pour qu’une série terminée cesse d’alerter même si l’écran reste ouvert.
    var body: some View { TimelineView(.everyMinute) { _ in content(ContractionSummary(all.map(\.sample), week: pregnancy.status(on: model.today).weeks, now: running == nil ? model.now : nil)) } }

    private func content(_ s: ContractionSummary) -> some View {
        ScrollView {
            VStack(spacing: 26) {
                TimelineView(.animation(minimumInterval: 0.1, paused: running == nil)) { t in wave(t.date) }
                Button(running == nil ? "La contraction commence" : "Elle est passée") { toggle() }.buttonStyle(MainButtonStyle(tint: running == nil ? Tint.roseFill : Color(hex: 0x7A5796))).sensoryFeedback(.impact(weight: .heavy), trigger: running).accessibilityIdentifier("contraction")
                if s.advice == .ended { Notice(text: s.message, icon: "checkmark.circle") }
                else if s.count > 0 {
                    HStack(alignment: .top) {
                        stat("\(s.count)", s.count > 1 ? "dans la série" : "enregistrée"); Spacer(); stat(Format.duration(s.averageDuration), "durée moyenne"); Spacer(); stat(s.averageInterval.map { Format.duration($0) } ?? "–", "intervalle moyen")
                    }.padding(.horizontal, 6)
                    if s.advice == .observe, s.count < 2 || pregnancy.status(on: model.today).weeks >= 37 { Notice(text: s.message) }
                    else {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(s.message).font(.headline).ink()
                            NavigationLink(value: ToolRoute.numbers) { Label("Appeler", systemImage: "phone.fill") }.buttonStyle(SoftButtonStyle(fill: Tint.alertFill, text: .white))
                        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Tint.alertSoft, in: .rect(cornerRadius: 24, style: .continuous))
                    }
                } else { Notice(text: "Touchez au début et à la fin de chaque contraction. TiBaBa calcule la durée et l’intervalle, sans remplacer l’avis de la maternité.") }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Quel que soit le rythme, appelez sans attendre").font(.headline).ink()
                    Text("Perte de liquide, saignement, fièvre, bébé qui bouge moins ou douleur qui ne s’arrête pas entre deux contractions.").font(.subheadline).ink().lineSpacing(3)
                    NavigationLink(value: ToolRoute.numbers) { Label("Mes numéros", systemImage: "phone") }.buttonStyle(SoftButtonStyle())
                    SourceLink(id: "accouchement")
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).surface()
                if !all.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        SectionTitle("Historique", action: ("Tout effacer", { clear = true }))
                        ForEach(Array(all.enumerated()), id: \.element.persistentModelID) { i, c in
                            HStack(spacing: 14) {
                                Text(c.start.timeText).font(.headline.monospacedDigit()).ink().frame(minWidth: 56, alignment: .leading)
                                Capsule().fill(Tint.mauve.gradient).frame(width: min(120, max(14, c.sample.duration * 1.4)), height: 12).accessibilityHidden(true)
                                Text(Format.duration(c.sample.duration)).font(.subheadline).ink()
                                Spacer(minLength: 0)
                                if i + 1 < all.count, c.start.timeIntervalSince(all[i + 1].start) <= ContractionSummary.pause { Text("+ " + Format.duration(c.start.timeIntervalSince(all[i + 1].start))).font(.caption).inkSoft() } else { Text("Début de série, \(c.start.day.formatted(.dayMonth))").font(.caption.weight(.semibold)).foregroundStyle(Tint.mauve) }
                                Button { context.delete(c); context.commit(model); live() } label: { Image(systemName: "xmark").imageScale(.small).inkSoft().frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Supprimer la contraction de \(c.start.timeText)")
                            }
                        }
                    }
                }
            }.padding(20)
        }.paper().navigationTitle("Contractions").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Effacer tout l’historique ?", isPresented: $clear, titleVisibility: .visible) { Button("Tout effacer", role: .destructive) { for c in all { context.delete(c) }; context.commit(model); ContractionActivityController.end() } }
    }
    private func wave(_ now: Date) -> some View {
        let t = running.map { max(0, now.timeIntervalSince($0)) } ?? 0, power = running == nil ? 0.12 : min(1, 0.3 + sin(min(t, 60) / 60 * .pi) * 0.7)
        return ZStack {
            Canvas { c, s in
                for k in 0..<3 {
                    var p = Path(); p.move(to: .init(x: 0, y: s.height))
                    for x in stride(from: 0.0, through: s.width, by: 4) { let u = x / s.width, e = exp(-pow((u - 0.5) * 3.2, 2)); p.addLine(to: .init(x: x, y: s.height * (0.82 - 0.62 * power * e * (1 - Double(k) * 0.16)) + sin(u * 9 + t * 1.6 + Double(k)) * 6)) }
                    p.addLine(to: .init(x: s.width, y: s.height)); p.closeSubpath(); c.fill(p, with: .linearGradient(Gradient(colors: [Tint.mauve.opacity(0.34), Tint.rose.opacity(0.10)]), startPoint: .zero, endPoint: .init(x: 0, y: s.height)))
                }
            }.accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(running == nil ? (all.first.map { "Dernière à \($0.start.timeText)" } ?? "Respirez") : "Respirez lentement").font(.display(.title3)).inkSoft()
                Text(Format.clock(t)).font(.system(size: 66, weight: .medium, design: .serif).monospacedDigit()).ink()
            }.padding(.bottom, 60)
        }.frame(height: 250).clipShape(.rect(cornerRadius: 34, style: .continuous)).background(Tint.lilac.opacity(0.5), in: .rect(cornerRadius: 34, style: .continuous))
    }
    private func stat(_ v: String, _ l: String) -> some View { VStack(spacing: 2) { Text(v).font(.display(.title2, .semibold)).foregroundStyle(Tint.mauve).lineLimit(1).minimumScaleFactor(0.6); Text(l).font(.caption).inkSoft() }.accessibilityElement(children: .combine) }
    private func toggle() {
        if let r = running {
            context.insert(Contraction(start: r, end: .now)); guard context.commit(model) else { return }
            withAnimation(.smooth) { running = nil }; UserDefaults.standard.removeObject(forKey: Self.key)
        } else { withAnimation(.smooth) { running = .now }; UserDefaults.standard.set(running, forKey: Self.key) }
        live()
    }
    private func live() { let list = ((try? context.fetch(FetchDescriptor<Contraction>())) ?? []).map(\.sample); if list.isEmpty, running == nil { ContractionActivityController.end() } else { ContractionActivityController.update(runningSince: running, samples: list) } }
}
