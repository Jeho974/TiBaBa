import LocalAuthentication
import SwiftData
import SwiftUI
import TiBaBaCore

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Query private var profiles: [Profile]
    @AppStorage(Pref.appearance) private var appearance = "system"
    @AppStorage(Pref.lock) private var lock = false

    var body: some View {
        ZStack {
            if let p = profiles.first, let preg = p.pregnancy { MainTabs(profile: p, pregnancy: preg) } else { OnboardingView() }
            if model.locked { LockView() } else if phase != .active, lock { PrivacyCover() }
        }
        .overlay(alignment: .top) { if let t = model.toast { Toast(text: t).padding(.top, 8).transition(.move(edge: .top).combined(with: .opacity)) } }
        .tint(Tint.rose)
        .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .onOpenURL { model.open($0) }
        .task { try? Database.seedChecklists(context); model.publish(context) }
        .onChange(of: phase) { _, new in
            if new == .active { model.refreshDay(); model.publish(context) }
            if new == .background, lock { model.locked = true }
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
        }.onAppear(perform: unlock)
    }
    private func unlock() {
        let c = LAContext(); var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { message = "Définissez un code sur votre iPhone pour protéger TiBaBa."; if e?.code == LAError.passcodeNotSet.rawValue { model.locked = false }; return }
        c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Accéder à votre suivi de grossesse") { ok, _ in Task { @MainActor in if ok { withAnimation { model.locked = false } } else { message = "Touchez le bouton pour réessayer." } } }
    }
}
