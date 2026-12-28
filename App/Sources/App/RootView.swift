import LocalAuthentication
import SwiftData
import SwiftUI
import TiBaBaCore

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Query private var profiles: [Profile]
    @Query private var journeys: [Journey]
    @Query private var archives: [PregnancyArchive]
    @Query private var children: [Child]
    @AppStorage(Pref.appearance) private var appearance = "system"
    @AppStorage(Pref.lock) private var lock = false

    private var stage: Phase { children.isEmpty ? .pregnancy : journeys.first?.stage ?? .pregnancy }
    private var life: LifeLine { LifeLine(current: stage == .pregnancy ? profiles.first?.pregnancy : nil, past: archives.compactMap { a in a.pregnancy.map { .init(pregnancy: $0, ended: a.ended) } }, births: children.map(\.birth)) }
    private var covered: Bool { model.locked || (phase != .active && lock) }

    var body: some View {
        ZStack {
            if let p = profiles.first, let preg = p.pregnancy { if stage == .parent { ParentTabs(profile: p, pregnancy: preg) } else { MainTabs(profile: p, pregnancy: preg) } } else { OnboardingView() }
            if covered { PrivacyCover() }
            // Repère pour l’essai automatisé d’une restauration en échec.
            if model.demo, model.contextID > 0 { Text("Contexte neuf").font(.caption2).opacity(0.02).accessibilityIdentifier("contextRenewed").allowsHitTesting(false) }
        }
        .overlay(alignment: .top) { if let t = model.toast { Toast(text: t).padding(.top, 8).transition(.move(edge: .top).combined(with: .opacity)) } }
        .tint(Tint.rose)
        .environment(\.lifeLine, life)
        .onChange(of: stage, initial: true) { _, s in model.enter(s) }
        .preferredColorScheme(model.night ? .dark : appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .onOpenURL { model.open($0) }
        .task { do { try Database.seedChecklists(context) } catch { model.say("Les listes n’ont pas pu être préparées") }; model.publish(context) }
        .task {
            // Essai automatisé : restaure une sauvegarde pendant que l’app est affichée.
            let args = ProcessInfo.processInfo.arguments; guard model.demo, model.contextID == 0, args.contains("-uirestore") || args.contains("-uirestorefail") else { return }
            try? await Task.sleep(for: .seconds(3))
            do { var b = try Database.backup(context); b.parentName = "Restauration"; try Database.restore(b, into: context) { if args.contains("-uirestorefail") { throw CancellationError() } }; model.publish(context); model.say("Sauvegarde restaurée") } catch { model.renewContext(); model.say("La restauration a échoué") }
        }
        .accessibilityHidden(covered)
        .onAppear { model.active = phase == .active; Shield.update(covered, model: model, appearance: appearance) }
        .onChange(of: covered) { _, c in Shield.update(c, model: model, appearance: appearance) }
        .onChange(of: phase) { _, new in
            model.active = new == .active
            if new == .active { Exports.purge(olderThan: 3600); model.refreshDay(); model.publish(context); Shield.update(covered, model: model, appearance: appearance) }
            if new == .background, lock { model.locked = true; model.unlockAsked = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in model.refreshDay(); model.publish(context) }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange).receive(on: RunLoop.main)) { _ in model.refreshDay(); model.publish(context) }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            Tab("Aujourd’hui", systemImage: "sun.horizon", value: AppTab.today) { TodayView(profile: profile, pregnancy: pregnancy) }
            Tab("Agenda", systemImage: "calendar", value: AppTab.agenda) { AgendaView(profile: profile, pregnancy: pregnancy) }
            Tab("Bébé", systemImage: "figure.child", value: AppTab.baby) { BabyView(profile: profile, pregnancy: pregnancy) }
            Tab("Journal", systemImage: "book.closed", value: AppTab.journal) { JournalView(profile: profile, pregnancy: pregnancy) }
            Tab("Outils", systemImage: "square.grid.2x2", value: AppTab.tools) { ToolsView(profile: profile, pregnancy: pregnancy) }
        }
        .tint(model.tab == .baby ? Color(hex: 0xF2A3BC) : Tint.rose)
        .sensoryFeedback(.selection, trigger: model.tab)
    }
}

/// Fenêtre placée au-dessus de tout, y compris des feuilles ouvertes (réglages, page du journal, photo),
/// qu’une simple vue de recouvrement laisserait visibles.
@MainActor enum Shield {
    private static var window: UIWindow?
    static func update(_ on: Bool, model: AppModel, appearance: String) {
        guard on else { window?.isHidden = true; window = nil; return }
        if window == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            let w = UIWindow(windowScene: scene); w.windowLevel = .alert + 1
            w.rootViewController = UIHostingController(rootView: ShieldView().environment(model).tint(Tint.rose).environment(\.locale, Locale(identifier: "fr_FR")))
            w.rootViewController?.view.accessibilityViewIsModal = true; window = w
        }
        window?.overrideUserInterfaceStyle = appearance == "light" ? .light : appearance == "dark" ? .dark : .unspecified
        window?.isHidden = false
        if model.locked { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
    }
}
private struct ShieldView: View {
    @Environment(AppModel.self) private var model
    var body: some View { if model.locked { LockView() } else { PrivacyCover() } }
}

private struct PrivacyCover: View { var body: some View { ZStack { Tint.paper; Image("Logo").resizable().scaledToFit().frame(width: 120) }.ignoresSafeArea() } }

struct LockView: View {
    @Environment(AppModel.self) private var model
    @State private var message: String?
    var body: some View {
        ZStack {
            Tint.paper.ignoresSafeArea()
            VStack(spacing: 18) {
                Image("Logo").resizable().scaledToFit().frame(width: 130).accessibilityHidden(true)
                Text("Votre espace est protégé").font(.display(.title2)).ink()
                if let message { Text(message).font(.subheadline).inkSoft().multilineTextAlignment(.center) }
                Button("Déverrouiller") { unlock() }.buttonStyle(MainButtonStyle()).padding(.top, 8)
            }.padding(36)
        }
        .onAppear(perform: ask).onChange(of: model.active) { ask() }
    }
    /// Une seule demande automatique par retour dans l’app ; ensuite, le bouton.
    private func ask() { guard model.active, !model.unlockAsked else { return }; model.unlockAsked = true; unlock() }
    private func unlock() {
        if ProcessInfo.processInfo.arguments.contains("-uilock") { return }
        let c = LAContext(); var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { message = "Définissez un code sur votre iPhone pour protéger TiBaBa."; if e?.code == LAError.passcodeNotSet.rawValue { model.locked = false }; return }
        c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Accéder à votre espace TiBaBa") { ok, _ in Task { @MainActor in if ok { withAnimation { model.locked = false } } else { message = "Touchez le bouton pour réessayer." } } }
    }
}
