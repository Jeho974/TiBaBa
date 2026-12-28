import PhotosUI
import QuickLook
import SwiftData
import SwiftUI
import TiBaBaCore
import UniformTypeIdentifiers

enum EditorTarget: Identifiable {
    case new(Date, CareStep?), titled(Date, String, CareCategory), edit(Appointment)
    var id: String { switch self { case let .new(d, s): "new-\(d.timeIntervalSince1970)-\(s?.id ?? "")"; case let .titled(d, t, _): "titled-\(d.timeIntervalSince1970)-\(t)"; case let .edit(a): a.uid } }
}

/// Fichier choisi mais pas encore enregistré.
struct PendingFile: Identifiable { let id = UUID(); let name: String, data: Data, isImage: Bool }

struct AppointmentEditor: View {
    let target: EditorTarget
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @AppStorage(Pref.reminders) private var reminders = false
    @State private var title = ""
    @State private var date = Date.now
    @State private var category = CareCategory.consultation
    @State private var place = ""
    @State private var notes = ""
    @State private var reminder: Int? = 1440
    @State private var stepID: String?
    @State private var kept: [Attachment] = []
    @State private var pending: [PendingFile] = []
    @State private var photos: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var confirm = false
    @State private var preview: URL?
    @State private var error: String?

    /// Les valeurs sont prêtes dès le premier affichage.
    init(target: EditorTarget) {
        self.target = target
        switch target {
        case let .new(d, s):
            _date = State(initialValue: d)
            if let s { _title = State(initialValue: s.title); _category = State(initialValue: s.category); _stepID = State(initialValue: s.id) }
        case let .titled(d, t, c): _date = State(initialValue: d); _title = State(initialValue: t); _category = State(initialValue: c)
        case let .edit(a):
            _title = State(initialValue: a.title); _date = State(initialValue: a.date); _category = State(initialValue: a.kind)
            _place = State(initialValue: a.place); _notes = State(initialValue: a.notes); _reminder = State(initialValue: a.reminder)
            _stepID = State(initialValue: a.stepID); _kept = State(initialValue: a.attachments)
        }
    }

    private var existing: Appointment? { if case let .edit(a) = target { a } else { nil } }

    var body: some View {
        NavigationStack {
            Form { Group {
                Section {
                    TextField("Intitulé", text: $title, axis: .vertical).font(.display(.title2)).accessibilityIdentifier("apptTitle")
                    ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(CareCategory.allCases) { c in
                        Button { category = c } label: { Label(c.title, systemImage: c.icon).font(.footnote.weight(.semibold)).foregroundStyle(category == c ? .white : c.color).padding(.horizontal, 13).frame(minHeight: 44).background(category == c ? AnyShapeStyle(Tint.roseFill) : AnyShapeStyle(c.fill), in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(category == c ? .isSelected : [])
                    } } }.scrollIndicators(.hidden)
                }
                Section {
                    DatePicker("Date et heure", selection: $date)
                    TextField("Lieu", text: $place).textContentType(.fullStreetAddress).accessibilityIdentifier("apptPlace")
                    Picker("Rappel", selection: $reminder) { Text("Aucun").tag(Int?.none); Text("1 heure avant").tag(Int?.some(60)); Text("La veille").tag(Int?.some(1440)); Text("2 jours avant").tag(Int?.some(2880)); Text("1 semaine avant").tag(Int?.some(10080)) }
                        .onChange(of: reminder) { _, v in if v != nil, !reminders { Task { reminders = await Reminders.requestAccess() } } }
                } footer: { if reminder != nil, !reminders { Text("Les notifications sont désactivées. Activez-les dans les réglages de TiBaBa pour recevoir ce rappel.") } }
                Section("Notes et questions") { TextField("À demander, à apporter…", text: $notes, axis: .vertical).lineLimit(3...10).accessibilityIdentifier("apptNotes") }
                Section("Documents") {
                    ForEach(kept) { a in fileRow(a.name, a.isImage) { show(a.name, a.data) } delete: { kept.removeAll { $0 === a } } }
                    ForEach(pending) { f in fileRow(f.name, f.isImage) { show(f.name, f.data) } delete: { pending.removeAll { $0.id == f.id } } }
                    PhotosPicker(selection: $photos, maxSelectionCount: 5, matching: .images) { Label("Ajouter une photo", systemImage: "photo.badge.plus") }
                    Button { importing = true } label: { Label("Ajouter un fichier", systemImage: "doc.badge.plus") }
                }
                if let error { Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Tint.alert) } }
                if existing != nil { Section { Button("Supprimer ce rendez-vous", role: .destructive) { confirm = true }.foregroundStyle(Tint.alert) } }
            }.listRowBackground(Tint.surface) }
            .scrollContentBackground(.hidden).paper()
            .navigationTitle("Rendez-vous").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("saveAppointment") }
            }
            .onChange(of: photos) { _, items in Task { for i in items { if let d = try? await i.loadTransferable(type: Data.self), let small = Images.compress(d) { pending.append(.init(name: "Photo \(kept.count + pending.count + 1).jpg", data: small, isImage: true)) } else { error = "Une photo n’a pas pu être lue." } }; photos = [] } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image, .plainText], allowsMultipleSelection: true, onCompletion: importFiles)
            .quickLookPreview($preview)
            .confirmationDialog("Supprimer ce rendez-vous ?", isPresented: $confirm, titleVisibility: .visible) { Button("Supprimer", role: .destructive, action: remove) } message: { Text("Ses notes et ses documents seront aussi supprimés.") }
        }
    }
    private func fileRow(_ name: String, _ image: Bool, open: @escaping () -> Void, delete: @escaping () -> Void) -> some View {
        HStack { Button(action: open) { Label(name, systemImage: image ? "photo" : "doc.text").lineLimit(1) }.buttonStyle(.borderless); Spacer(); Button(role: .destructive, action: delete) { Image(systemName: "xmark.circle.fill").inkSoft().frame(width: 44, height: 44) }.buttonStyle(.borderless).accessibilityLabel("Retirer \(name)") }
    }
    private func importFiles(_ r: Result<[URL], Error>) {
        guard case let .success(urls) = r else { error = "Le fichier n’a pas pu être ouvert."; return }
        for u in urls {
            let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
            if let s = try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize, s > 25_000_000 { error = "« \(u.lastPathComponent) » dépasse 25 Mo."; continue }
            guard let d = try? Data(contentsOf: u) else { error = "« \(u.lastPathComponent) » n’a pas pu être lu."; continue }
            pending.append(.init(name: u.lastPathComponent, data: d, isImage: UTType(filenameExtension: u.pathExtension)?.conforms(to: .image) == true))
        }
    }
    private func show(_ name: String, _ data: Data) {
        do { preview = try Exports.write(data, name: name) } catch { self.error = "Aperçu impossible." }
    }
    private func save() {
        let a = existing ?? Appointment(title: "", date: date, category: category)
        a.title = title.trimmingCharacters(in: .whitespacesAndNewlines); a.date = date; a.category = category.rawValue; a.place = place.trimmingCharacters(in: .whitespaces); a.notes = notes; a.reminder = reminder; a.stepID = stepID
        if existing == nil { context.insert(a) }
        for x in a.attachments where !kept.contains(where: { $0 === x }) { context.delete(x) }
        for f in pending { let x = Attachment(name: f.name, data: f.data, isImage: f.isImage); context.insert(x); x.appointment = a }
        do {
            var copied = true; do { try CalendarSync.shared.save(a) } catch { copied = false }
            try context.save(); model.publish(context); model.say(copied ? "Rendez-vous enregistré" : "Enregistré ici, mais pas dans Calendrier"); dismiss()
        } catch { if context.deletedModelsArray.isEmpty { context.rollback() }; self.error = "Enregistrement impossible. Vérifiez l’espace disponible." }
    }
    private func remove() {
        guard let a = existing else { return }
        CalendarSync.shared.remove(a); context.delete(a); if context.commit(model, "Rendez-vous supprimé") { model.publish(context); dismiss() }
    }
}

enum Images {
    /// Redimensionne et retire les métadonnées (dont la position GPS) avant l’enregistrement.
    static func compress(_ data: Data, side: CGFloat = 2000) -> Data? {
        guard let i = UIImage(data: data), i.size.width > 0 else { return nil }
        let k = min(1, side / max(i.size.width, i.size.height)), s = CGSize(width: i.size.width * k, height: i.size.height * k)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: s, format: f).jpegData(withCompressionQuality: 0.84) { _ in i.draw(in: CGRect(origin: .zero, size: s)) }
    }
}
