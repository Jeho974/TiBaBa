import SwiftData
import SwiftUI
import TiBaBaCore

@main struct TiBaBaApp: App {
    @State private var model = AppModel()
    private let container: Result<ModelContainer, Error>

    init() {
        // Grands titres en New York, comme le reste de la voix éditoriale.
        if let d = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle).withDesign(.serif)?.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.medium]]) { UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: d, size: 0)] }

#if DEBUG
Trace.watch()
#endif
        let args = ProcessInfo.processInfo.arguments
        // Les essais automatisés partent toujours d’un état vierge et n’écrivent rien de durable.
        if args.contains("-demo") || args.contains("-uitest"), !args.contains("-keepTimers"), let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        if args.contains("-uilock") { UserDefaults.standard.set(true, forKey: Pref.lock) }
        Exports.purge()
        container = Result { try Database.container(inMemory: args.contains("-demo") || args.contains("-uitest")) }
        if case let .success(c) = container, args.contains("-demo") {
            let i = args.firstIndex(of: "-demoWeek").map { args[min($0 + 1, args.count - 1)] }
            let born = args.firstIndex(of: "-demoBorn").flatMap { Int(args[min($0 + 1, args.count - 1)]) }
            MainActor.assumeIsolated { if let born { try? DemoData.fillBorn(ModelContext(c), today: Day(2026, 9, 14), days: born, twins: args.contains("-demoTwins")); return }; try? DemoData.fill(ModelContext(c), today: Day(2026, 9, 14), week: Int(i ?? "") ?? 21) }
        }
    }
    var body: some Scene {
        WindowGroup {
            switch container {
            case let .success(c): StoreView(container: c).environment(model)
            case .failure: DatabaseErrorView()
            }
        }
    }
}

/// Porte l’unique contexte de l’app. `mainContext` n’est pas utilisé : le conteneur le garderait en vie après un échec.
private struct StoreView: View {
    @Environment(AppModel.self) private var model
    let container: ModelContainer
    @State private var context: ModelContext
    init(container: ModelContainer) { self.container = container; _context = State(initialValue: Self.make(container)) }
    private static func make(_ c: ModelContainer) -> ModelContext { let x = ModelContext(c); x.autosaveEnabled = true; return x }
    var body: some View { RootView().modelContext(context).id(ObjectIdentifier(context)).onChange(of: model.contextID) { context = Self.make(container) } }
}

/// La base n’est jamais effacée automatiquement : on explique et on laisse les données en place.
private struct DatabaseErrorView: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "externaldrive.badge.exclamationmark").font(.largeTitle).foregroundStyle(Tint.rose)
            Text("Vos données ne peuvent pas être ouvertes").font(.display(.title2)).ink()
            Text("Rien n’a été supprimé. Déverrouillez votre iPhone, vérifiez l’espace disponible, puis relancez TiBaBa. Si le problème continue, installez la dernière version de l’app.").inkSoft()
        }.multilineTextAlignment(.center).padding(32).frame(maxWidth: .infinity, maxHeight: .infinity).paper()
    }
}
