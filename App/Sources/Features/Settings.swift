import SwiftData
import SwiftUI
import TiBaBaCore
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var profile: Profile
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var model
    @AppStorage(Pref.lock) private var lock = false
    @AppStorage(Pref.discreet) private var discreet = false
    @AppStorage(Pref.appearance) private var appearance = "system"
    @AppStorage(Pref.reminders) private var reminders = false
    @AppStorage(Pref.weekly) private var weekly = true
    @AppStorage(Pref.calendar) private var calendar = false
    @AppStorage(Pref.health) private var health = false
    @AppStorage(Pref.careOnLock) private var careOnLock = false
    @AppStorage(Pref.careReminders) private var careReminders = false
    @AppStorage(Pref.sizes) private var sizes = ""
    @Query(sort: [SortDescriptor(\Child.birthOrdinal, order: .reverse), SortDescriptor(\Child.order)]) private var children: [Child]
    @State private var child: Child?
    @State private var adding = false
    @State private var undo = false
    private var parent: Bool { model.phase == .parent }
    @State private var importing = false
    @State private var erase = false
    @State private var restore: Backup?
    @State private var error: String?
    @State private var refused: String?

    var body: some View {
        NavigationStack {
            Form { Group {
                Section {
                    TextField("Votre prénom ou surnom", text: $profile.parentName).accessibilityIdentifier("setMom"); TextField("Deuxième parent", text: $profile.partnerName); if !parent { TextField("Prénom ou surnom du bébé", text: $profile.babyName)
                    Picker("Bébé est", selection: $profile.babySex) { Text("Une surprise").tag(""); Text("Une fille").tag("f"); Text("Un garçon").tag("m") } }
                    Toggle("Je vis à La Réunion", isOn: $profile.inReunion)
                } header: { header("Votre famille") }
                if !children.isEmpty || parent {
                    Section {
                        ForEach(children) { c in Button { child = c } label: { HStack(spacing: 12) { ChildPhoto(data: c.photo, size: 40); Text(c.title).ink(); Spacer(); Text(c.age(on: model.today)?.text ?? "").inkSoft() } }.accessibilityIdentifier("settingsChild-\(c.order)") }
                        Button { adding = true } label: { Label("Ajouter un enfant", systemImage: "plus") }.accessibilityIdentifier("addChild")
                        if parent { NavigationLink("Nouvelle grossesse") { NewPregnancyView(profile: profile) }.accessibilityIdentifier("newPregnancy"); if children.contains(where: { !$0.archive.isEmpty }) { Button("Annuler la déclaration de naissance", role: .destructive) { undo = true }.foregroundStyle(Tint.alert).accessibilityIdentifier("undoBirth").confirmationDialog("Revenir à la grossesse ?", isPresented: $undo, titleVisibility: .visible) { Button("Annuler la déclaration", role: .destructive, action: undoBirth) } message: { Text(undoText) } } }
                    } header: { header("Mes enfants") }
                }
                if !parent { Section {
                    NavigationLink { RedateView(profile: profile) } label: { LabeledContent("Datation", value: profile.pregnancy.map { "Terme le \($0.dueDate.formatted(.short))" } ?? "À compléter") }.accessibilityIdentifier("redate")
                    NavigationLink("Numéro de la maternité") { NumbersView(profile: profile) }
                } header: { header("Grossesse") }
                Section { SizePicker(stored: $sizes).padding(.vertical, 4).onChange(of: sizes) { model.publish(context) } } header: { header("Comparer sa taille à") } footer: { Text("Sans choix, les trois familles alternent d’une semaine à l’autre.") } }
                Section {
                    Toggle("Rappels", isOn: Binding(get: { reminders }, set: { on in if on { Task { reminders = await Reminders.requestAccess(); if !reminders { refused = "les notifications" }; model.publish(context) } } else { reminders = false; model.publish(context) } }))
                    if reminders, !parent { Toggle("Chaque nouvelle semaine", isOn: $weekly).onChange(of: weekly) { model.publish(context) } }
                    if reminders, parent { Toggle("Calendrier de l’enfant", isOn: $careReminders).onChange(of: careReminders) { model.publish(context) } }
                } header: { header("Notifications") } footer: { Text("Les messages n’affichent ni diagnostic ni détail médical.") }
                Section {
                    Toggle("Verrouiller avec Face ID ou le code", isOn: $lock); Toggle("Widgets discrets", isOn: $discreet).onChange(of: discreet) { model.publish(context) }
                    if parent { Toggle("Soins de bébé sur l’écran verrouillé", isOn: $careOnLock).onChange(of: careOnLock) { if !careOnLock { CareActivityController.end() }; model.publish(context) }.accessibilityIdentifier("careOnLock") }
                } header: { header("Confidentialité") } footer: { Text("Les widgets discrets masquent l’intitulé de vos rendez-vous." + (parent ? " Les heures des repas, changes et sommeils n’apparaissent dans les widgets et la Dynamic Island que si vous l’acceptez ici." : "")) }
                Section { Picker("Apparence", selection: $appearance) { Text("Auto").tag("system"); Text("Clair").tag("light"); Text("Sombre").tag("dark") }.pickerStyle(.segmented) } header: { header("Apparence") }
                Section {
                    Toggle("Copier mes rendez-vous dans Calendrier", isOn: Binding(get: { calendar }, set: { on in if on { Task { calendar = await CalendarSync.shared.requestAccess(); if calendar { copyAll() } else { refused = "le calendrier" } } } else { calendar = false } }))
                    if HealthSync.available { Toggle("Enregistrer poids et tension dans Santé", isOn: Binding(get: { health }, set: { on in if on { Task { health = await HealthSync.requestAccess(); if !health { refused = "Santé" } } } else { health = false } })) }
                } header: { header("Apps Apple") }
                Section {
                    ShareLink(item: ExportFile(kind: .json, context: context), preview: SharePreview("Sauvegarde TiBaBa")) { Label("Sauvegarder toutes mes données", systemImage: "square.and.arrow.up") }
                    ShareLink(item: ExportFile(kind: .csv, context: context), preview: SharePreview("Journal TiBaBa")) { Label("Exporter le journal en tableau", systemImage: "tablecells") }
                    if !children.isEmpty { ShareLink(item: ExportFile(kind: .care, context: context), preview: SharePreview("Soins de bébé")) { Label("Exporter les soins en tableau", systemImage: "tablecells") } }
                    Button { importing = true } label: { Label("Restaurer une sauvegarde", systemImage: "arrow.down.doc") }
                    Button(role: .destructive) { erase = true } label: { Label("Effacer toutes mes données", systemImage: "trash").foregroundStyle(Tint.alert) }.accessibilityIdentifier("eraseAll").confirmationDialog("Effacer toutes vos données ?", isPresented: $erase, titleVisibility: .visible) { Button("Tout effacer", role: .destructive, action: eraseAll) } message: { Text("Journal, photos, rendez-vous, enfants, soins, listes et réglages seront supprimés de cet iPhone. Cette action est définitive.") }
                } header: { header("Vos données") } footer: { Text("La sauvegarde contient tout : suivi, journal, photos, documents et réglages. Elle est lisible par toute personne qui a le fichier : gardez-la dans un endroit sûr.") }
                if let error { Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Tint.alert) } }
                Section {
                    NavigationLink("Politique de confidentialité") { PrivacyView() }; NavigationLink("Sources") { SourcesView() }
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                } header: { header("À propos") } footer: { Text("TiBaBa n’est pas un dispositif médical. Elle informe et organise, sans établir de diagnostic.") }
            }.listRowBackground(Tint.surface) }
            .scrollContentBackground(.hidden).paper().navigationTitle("Réglages").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() }.accessibilityIdentifier("closeSettings") } }
            .onDisappear { if profile.modelContext != nil { context.commit(model); model.publish(context) } }
            .sheet(item: $child) { ChildEditor(child: $0) }.sheet(isPresented: $adding) { ChildEditor(child: nil) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json], onCompletion: read)
            .alert("Remplacer vos données actuelles ?", isPresented: Binding(get: { restore != nil }, set: { if !$0 { restore = nil } }), presenting: restore) { b in Button("Remplacer", role: .destructive) { apply(b) }; Button("Annuler", role: .cancel) {} } message: { b in Text("Sauvegarde du \(b.exportedAt.day.formatted()) : \(b.contents). Ce que contient l’app aujourd’hui sera remplacé.\(b.isPartial ? " Ce fichier vient d’une ancienne version : il ne contient ni photos, ni documents, et ceux de l’app seront supprimés." : "")") }
            .alert("Accès refusé", isPresented: Binding(get: { refused != nil }, set: { if !$0 { refused = nil } })) { Button("Ouvrir les réglages iOS") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }; Button("Plus tard", role: .cancel) {} } message: { Text("Autorisez \(refused ?? "") pour TiBaBa dans les réglages de l’iPhone.") }
        }
    }
    private func header(_ t: String) -> some View { Text(t).font(.display(.headline)).ink().textCase(nil) }
    private var undoText: String {
        let n = children.filter { $0.archive == Birth.lastArchive(children) }.reduce(0) { $0 + ((try? Birth.careCount(context, child: $1.uid)) ?? 0) }
        return "La fiche créée à la naissance sera supprimée" + (n > 0 ? ", avec \(Format.plural(n, "soin noté", "soins notés"))" : "") + ". Le journal, les photos et les rendez-vous ne changent pas."
    }
    private func undoBirth() { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { do { try Birth.undo(context); if context.commit(model, "Retour à la grossesse") { model.publish(context) } } catch { model.renewContext(); model.say("L’annulation a échoué") } } }
    private func copyAll() { let now = Date.now; for a in (try? context.fetch(FetchDescriptor<Appointment>(predicate: #Predicate { $0.date >= now }))) ?? [] { do { try CalendarSync.shared.save(a) } catch { model.say("Un rendez-vous n’a pas pu être copié dans Calendrier") } }; context.commit(model) }
    private func read(_ r: Result<URL, Error>) {
        guard case let .success(u) = r else { error = "Le fichier n’a pas pu être ouvert."; return }
        let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
        do { restore = try Backup.read(Data(contentsOf: u)); error = nil } catch Backup.ReadError.newerVersion { error = "Cette sauvegarde vient d’une version plus récente de TiBaBa. Mettez l’app à jour." } catch let Backup.ReadError.invalid(what) { error = "Cette sauvegarde est abîmée (\(what)). Rien n’a été modifié." } catch { self.error = "Ce fichier n’est pas une sauvegarde TiBaBa lisible. Rien n’a été modifié." }
    }
    private func apply(_ b: Backup) { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { do { try Database.restore(b, into: context); if UserDefaults.standard.bool(forKey: Pref.reminders) { Task { if await !Reminders.requestAccess() { UserDefaults.standard.set(false, forKey: Pref.reminders) }; model.publish(context) } }; model.publish(context); model.say("Sauvegarde restaurée") } catch { model.renewContext(); model.say("La restauration a échoué. Vos données n’ont pas changé.") } } }
    private func eraseAll() { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Wipe.run(context: context, model: model) } }
}

/// Efface la base, les préférences, les fichiers temporaires, les rappels et l’activité en direct.
@MainActor enum Wipe {
    static func run(context: ModelContext, model: AppModel) {
        do {
            try Database.eraseAll(context); try Database.seedChecklists(context)
            if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
            for f in (try? FileManager.default.contentsOfDirectory(at: .temporaryDirectory, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
            Reminders.removeAll(); ContractionActivityController.end(); CareTimers.shared.reload(); CareActivityController.end()
            model.tab = .today; model.toolPath = .init(); model.todayPath = .init(); model.carePath = .init(); model.publish(context); model.say("Toutes vos données ont été effacées")
        } catch { context.autosaveEnabled = false; model.renewContext(); model.say("L’effacement a échoué. Réessayez.") }
    }
}

struct RedateView: View {
    @Bindable var profile: Profile
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var draft = DatingDraft()
    @State private var loaded = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Votre médecin a corrigé le terme ? Indiquez la nouvelle référence : tout le suivi se recalcule, votre journal ne change pas.").inkSoft().lineSpacing(3)
                DatingForm(draft: $draft, today: model.today)
                VStack(alignment: .leading, spacing: 8) { Text("Durée de référence").font(.headline).ink(); Picker("Durée de référence", selection: $draft.convention) { ForEach(TermConvention.allCases) { Text($0 == .french ? "41 SA" : "40 SA").tag($0) } }.pickerStyle(.segmented); Text("En France, le terme est fixé à 41 SA. Beaucoup d’apps étrangères comptent 40 SA.").font(.footnote).inkSoft() }
                if draft.pregnancy.validate(on: model.today) == nil {
                    let s = draft.pregnancy.status(on: model.today)
                    VStack(alignment: .leading, spacing: 4) { Text(s.amenorrhea).font(.display(.largeTitle)).foregroundStyle(Tint.rose); Text("Terme le \(draft.pregnancy.dueDate.formatted())").ink(); if let old = profile.pregnancy, old.dueDate != draft.pregnancy.dueDate { let d = draft.pregnancy.dueDate - old.dueDate; Text("\(Format.plural(abs(d), "jour")) plus \(d > 0 ? "tard" : "tôt") que la datation actuelle").font(.subheadline).inkSoft() } }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.blush, in: .rect(cornerRadius: 26, style: .continuous))
                }
                Button("Enregistrer") { profile.redate(to: draft.pregnancy); if context.commit(model, "Datation mise à jour") { model.publish(context); dismiss() } }.buttonStyle(MainButtonStyle()).disabled(draft.pregnancy.validate(on: model.today) != nil || draft.pregnancy == profile.pregnancy).accessibilityIdentifier("saveDating")
                if !profile.history.isEmpty { VStack(alignment: .leading, spacing: 10) { SectionTitle("Datations précédentes"); ForEach(Array(profile.history.enumerated()), id: \.offset) { _, p in VStack(alignment: .leading, spacing: 2) { Text(p.dating.kind.title).font(.headline).ink(); Text("Terme le \(p.dueDate.formatted())").font(.subheadline).inkSoft() } } } }
                SourceLink(id: "terme")
            }.padding(20)
        }.paper().navigationTitle("Datation").navigationBarTitleDisplayMode(.inline).onAppear { if !loaded, let p = profile.pregnancy { draft = DatingDraft(p); loaded = true } }
    }
}

/// Fichier d’export produit au moment du partage.
struct ExportFile: Transferable {
    enum Kind { case json, csv, care }
    let kind: Kind, context: ModelContext
    static var transferRepresentation: some TransferRepresentation { FileRepresentation(exportedContentType: .data) { SentTransferredFile(try await $0.write()) } }
    @MainActor func write() throws -> URL {
        let b = try Database.backup(context), day = Day(.now).formatted(.iso)
        if kind == .care { return try Exports.write(Data(b.careCSV().utf8), name: "TiBaBa-soins-\(day).csv") }
        return try Exports.write(kind == .json ? b.json() : Data(b.journalCSV().utf8), name: kind == .json ? "TiBaBa-sauvegarde-\(day).json" : "TiBaBa-journal-\(day).csv")
    }
}

struct PrivacyView: View {
    private let parts: [(String, String)] = [
        ("Tout reste sur votre iPhone", "TiBaBa n’a ni compte, ni serveur, ni publicité, ni outil de mesure d’audience. Vos données ne sont transmises à personne, pas même à nous."),
        ("Ce que l’app enregistre", "Ce que vous saisissez : datation, prénoms, rendez-vous, journal, photos, listes et, après la naissance, les soins de bébé et votre rétablissement. Ces fichiers sont chiffrés par iOS lorsque l’iPhone est verrouillé."),
        ("Les autorisations", "Notifications, Calendrier, Santé et appareil photo ne sont demandés que lorsque vous activez la fonction. Vous pouvez les retirer dans les réglages de l’iPhone. Les photos choisies sont copiées dans l’app, sans leur position GPS."),
        ("Sauvegardes", "Si vous sauvegardez votre iPhone avec iCloud ou un ordinateur, les données de TiBaBa peuvent en faire partie, selon vos réglages Apple."),
        ("Écran verrouillé", "Le prénom de l’enfant n’est jamais transmis aux widgets. Les heures des derniers soins n’y apparaissent que si vous l’acceptez dans les réglages."),
        ("Partage", "Les exports, l’album et les résumés partent uniquement vers la personne ou l’app que vous choisissez. Les copies préparées pour un partage sont effacées de l’app ensuite."),
        ("Liens", "Ouvrir une source affiche un site officiel dans votre navigateur. Ce site applique ses propres règles."),
        ("Effacer", "Réglages, « Effacer toutes mes données » supprime tout de l’app. Les éléments déjà copiés dans Calendrier ou Santé se suppriment dans ces apps.")]
    var body: some View { ScrollView { VStack(alignment: .leading, spacing: 24) { Text("Votre intimité, chez vous").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); ForEach(parts, id: \.0) { t, d in VStack(alignment: .leading, spacing: 6) { Text(t).font(.display(.title3, .semibold)).foregroundStyle(Tint.rose); Text(d).ink().lineSpacing(5) } } }.padding(24) }.paper().navigationTitle("Confidentialité").navigationBarTitleDisplayMode(.inline) }
}
