import PhotosUI
import SwiftData
import SwiftUI
import TiBaBaCore

enum JournalTarget: Identifiable { case new, mood(Int), edit(JournalEntry)
    var id: String { switch self { case .new: "new"; case let .mood(m): "mood\(m)"; case let .edit(e): "edit\(e.persistentModelID.hashValue)" } }
}

struct JournalEditor: View {
    let target: JournalTarget
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @FocusState private var field: String?
    @State private var date = Date.now
    @State private var mood: Int?
    @State private var energy: Int?
    @State private var fatigue: Int?
    @State private var nausea: Int?
    @State private var pain: Int?
    @State private var symptoms: Set<String> = []
    @State private var note = ""
    @State private var memory = false
    @State private var weight = ""
    @State private var sys = ""
    @State private var dia = ""
    @State private var sleep: Double?
    @State private var added: [(id: UUID, data: Data, kind: String)] = []
    @State private var kept: [Photo] = []
    @State private var picks: [PhotosPickerItem] = []
    @State private var kind = "belly"
    @State private var camera = false
    @State private var confirm = false
    @State private var error: String?
    @State private var loaded = false
    @State private var details = false

    static let known = ["Mal de dos", "Jambes lourdes", "Crampes", "Brûlures d’estomac", "Constipation", "Maux de tête", "Essoufflement", "Insomnie", "Ballonnements", "Vertiges", "Gonflement", "Tiraillements", "Envies fréquentes d’uriner"]
    private var existing: JournalEntry? { if case let .edit(e) = target { e } else { nil } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    HStack(alignment: .top, spacing: 6) { ForEach(1..<6) { i in Button { withAnimation(.bouncy) { mood = mood == i ? nil : i } } label: { VStack(spacing: 6) { MoodFace(value: i, selected: mood == nil || mood == i).scaleEffect(mood == i ? 1.12 : 1); Text(MoodFace.names[i - 1]).font(.caption2.weight(mood == i ? .bold : .regular)).ink().lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xLarge) }.frame(maxWidth: .infinity) }.buttonStyle(PressStyle()).accessibilityLabel(MoodFace.names[i - 1]).accessibilityAddTraits(mood == i ? .isSelected : []) } }.sensoryFeedback(.selection, trigger: mood)
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Racontez votre journée…", text: $note, axis: .vertical).font(.system(.title3, design: .serif)).lineSpacing(6).lineLimit(4...14).accessibilityIdentifier("entryNote")
                        Divider()
                        Toggle(isOn: $memory) { Label("Garder comme souvenir", systemImage: memory ? "bookmark.fill" : "bookmark").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose) }.tint(Tint.roseFill)
                    }.padding(18).surface()
                    photosBlock
                    VStack(alignment: .leading, spacing: 14) {
                        SectionTitle("Mesures")
                        HStack(alignment: .top, spacing: 12) {
                            number("Poids", "kg", $weight, .decimalPad, "entryWeight")
                            VStack(alignment: .leading, spacing: 6) { Text("Tension").font(.caption.weight(.semibold)).inkSoft(); HStack(spacing: 4) { TextField("120", text: $sys).keyboardType(.numberPad).accessibilityLabel("Tension maximale"); Text("/").inkSoft(); TextField("80", text: $dia).keyboardType(.numberPad).accessibilityLabel("Tension minimale") }.font(.system(.title2, design: .serif)); Text("mmHg").font(.caption).inkSoft() }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Tint.lilac, in: .rect(cornerRadius: 20, style: .continuous))
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Text("Sommeil").font(.subheadline.weight(.semibold)).ink(); Spacer(); Text(sleep.map { "\(Format.decimal($0, 1)) h" } ?? "Non renseigné").font(.subheadline).inkSoft().contentTransition(.numericText()); if sleep != nil { Button { sleep = nil } label: { Image(systemName: "xmark.circle.fill").inkSoft().frame(width: 34, height: 34) }.accessibilityLabel("Effacer le sommeil") } }
                            Slider(value: Binding(get: { sleep ?? 7 }, set: { sleep = $0 }), in: 0...14, step: 0.5) { Text("Heures de sommeil") }.tint(sleep == nil ? Tint.track : Tint.mauve)
                        }
                        if let e = checked.problem { Label(e, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Tint.alert).accessibilityIdentifier("entryError") }
                    }
                    Button { withAnimation(.snappy) { details.toggle() } } label: { HStack { Text(details ? "Masquer ressentis et symptômes" : "Ajouter ressentis et symptômes").font(.subheadline.weight(.semibold)); Spacer(); Image(systemName: "chevron.down").rotationEffect(.degrees(details ? 180 : 0)) }.foregroundStyle(Tint.rose).frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityIdentifier("entryDetails")
                    if details {
                    VStack(alignment: .leading, spacing: 18) {
                        SectionTitle("Ressentis")
                        LevelPicker(title: "Énergie", value: $energy, low: "À plat", high: "Au top", tint: Tint.sage); LevelPicker(title: "Fatigue", value: $fatigue, tint: Tint.clay); LevelPicker(title: "Nausées", value: $nausea, low: "Aucune", high: "Fortes", tint: Tint.mauve); LevelPicker(title: "Douleurs", value: $pain, low: "Aucune", high: "Fortes")
                        if (pain ?? 0) >= 4 { Button { dismiss(); model.show(.warnings) } label: { Notice(text: "Une douleur forte ou qui dure doit être signalée. Voir quand appeler.", icon: "phone") }.buttonStyle(PressStyle()) }
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        SectionTitle("Symptômes")
                        Flow { ForEach(Self.known, id: \.self) { s in let on = symptoms.contains(s); Button { withAnimation(.snappy) { if on { symptoms.remove(s) } else { symptoms.insert(s) } } } label: { Text(s).font(.subheadline.weight(.medium)).foregroundStyle(on ? .white : Tint.ink).padding(.horizontal, 14).frame(minHeight: 44).background(on ? Tint.roseFill : Tint.surface, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : []) } }.sensoryFeedback(.selection, trigger: symptoms)
                    }
                    }
                    if let error { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Tint.alert) }
                    if existing != nil { Button("Supprimer cette page", role: .destructive) { confirm = true }.frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Tint.alert) }
                }.padding(20).padding(.bottom, 30)
            }.scrollDismissesKeyboard(.interactively).paper()
            .navigationTitle(date.day.formatted(.dayMonth)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .principal) { DatePicker("Date", selection: $date, in: ...max(model.now, date), displayedComponents: .date).labelsHidden() }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save).disabled(isEmpty || checked.problem != nil).accessibilityIdentifier("saveEntry") }
            }
            .onAppear(perform: load)
            .onChange(of: picks) { _, items in guard !items.isEmpty else { return }; Task { for i in items { if let d = try? await i.loadTransferable(type: Data.self), let c = Images.compress(d) { added.append((UUID(), c, kind)) } else { error = "Une photo n’a pas pu être lue." } }; picks = [] } }
            .fullScreenCover(isPresented: $camera) { CameraView { if let i = $0, let d = i.jpegData(compressionQuality: 0.95), let c = Images.compress(d) { added.append((UUID(), c, kind)) }; camera = false }.ignoresSafeArea() }
            .confirmationDialog("Supprimer cette page ?", isPresented: $confirm, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { if let e = existing { dismiss(); context.delete(e); context.commit(model) } } } message: { Text("Ses photos seront aussi supprimées.") }
        }
    }

    private var photosBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Photos").font(.display(.title2)).ink(); Spacer(); Picker("Type de photo", selection: $kind) { Text("Ventre").tag("belly"); Text("Échographie").tag("scan"); Text("Souvenir").tag("memory") }.labelsHidden() }
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    PhotosPicker(selection: $picks, maxSelectionCount: 6, matching: .images) { tile("photo.badge.plus", "Photothèque") }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { tile("camera", "Appareil") } }
                    ForEach(added, id: \.id) { p in thumb(p.data) { added.removeAll { $0.id == p.id } } }
                    ForEach(kept) { p in thumb(p.data) { kept.removeAll { $0 === p } } }
                }
            }.scrollIndicators(.hidden)
        }
    }
    private func tile(_ i: String, _ t: String) -> some View { VStack(spacing: 8) { Image(systemName: i).font(.title2); Text(t).font(.caption.weight(.semibold)) }.foregroundStyle(Tint.rose).frame(width: 104, height: 124).background(Tint.blush, in: .rect(cornerRadius: 20, style: .continuous)) }
    private func thumb(_ d: Data, remove: @escaping () -> Void) -> some View {
        Group { if let i = UIImage(data: d) { Image(uiImage: i).resizable().scaledToFill() } else { Tint.sunken } }.frame(width: 104, height: 124).clipShape(.rect(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .topTrailing) { Button(action: remove) { Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.white, .black.opacity(0.5)).frame(width: 44, height: 44) }.accessibilityLabel("Retirer la photo") }
    }
    private func number(_ t: String, _ unit: String, _ b: Binding<String>, _ k: UIKeyboardType, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 6) { Text(t).font(.caption.weight(.semibold)).inkSoft(); TextField("62,5", text: b).keyboardType(k).font(.system(.title2, design: .serif)).focused($field, equals: id).accessibilityLabel(t).accessibilityIdentifier(id); Text(unit).font(.caption).inkSoft() }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Tint.blush, in: .rect(cornerRadius: 20, style: .continuous)).onTapGesture { field = id }
    }
    private var checked: JournalInput { JournalInput(weight: weight, systolic: sys, diastolic: dia) }
    private var isEmpty: Bool { mood == nil && energy == nil && fatigue == nil && nausea == nil && pain == nil && sleep == nil && symptoms.isEmpty && note.isEmpty && weight.isEmpty && sys.isEmpty && dia.isEmpty && added.isEmpty && kept.isEmpty }

    private func load() {
        guard !loaded else { return }; loaded = true; date = model.now
        if case let .mood(m) = target { mood = m }
        guard let e = existing else { return }
        date = e.date; mood = e.mood; energy = e.energy; fatigue = e.fatigue; nausea = e.nausea; pain = e.pain; symptoms = Set(e.symptoms); note = e.note; memory = e.isMemory; sleep = e.sleepHours; kept = e.photos
        details = e.energy != nil || e.fatigue != nil || e.nausea != nil || e.pain != nil || !e.symptoms.isEmpty
        weight = e.weightKg.map { Format.decimal($0, 1) } ?? ""; sys = e.systolic.map(String.init) ?? ""; dia = e.diastolic.map(String.init) ?? ""
    }
    private func save() {
        let c = checked; guard c.problem == nil else { return }
        let e = existing ?? JournalEntry(date: date); e.date = date; e.mood = mood; e.energy = energy; e.fatigue = fatigue; e.nausea = nausea; e.pain = pain; e.symptoms = Self.known.filter(symptoms.contains); e.note = note.trimmingCharacters(in: .whitespacesAndNewlines); e.isMemory = memory; e.sleepHours = sleep
        let health = e.weightKg != c.kg || e.systolic != c.sys || e.diastolic != c.dia
        e.weightKg = c.kg; e.systolic = c.sys; e.diastolic = c.dia
        if existing == nil { context.insert(e) }
        for p in e.photos where !kept.contains(where: { $0 === p }) { context.delete(p) }
        for p in added { let x = Photo(kind: p.kind, date: date, data: p.data); context.insert(x); x.entry = e }
        do {
            try context.save(); model.say("Page enregistrée"); dismiss()
            if health, HealthSync.enabled { Task { do { try await HealthSync.save(weightKg: c.kg, systolic: c.sys, diastolic: c.dia, date: e.date) } catch { model.say("Enregistré ici, mais pas dans Santé") } } }
        } catch { if context.deletedModelsArray.isEmpty { context.rollback() }; self.error = "Enregistrement impossible. Vérifiez l’espace disponible." }
    }
}

/// Lecture et contrôle des mesures saisies. Bornes de vraisemblance, sans jugement médical.
struct JournalInput {
    let kg: Double?, sys: Int?, dia: Int?, problem: String?
    init(weight: String, systolic: String, diastolic: String) {
        let w = weight.trimmingCharacters(in: .whitespaces), a = systolic.trimmingCharacters(in: .whitespaces), b = diastolic.trimmingCharacters(in: .whitespaces)
        kg = Double(w.replacingOccurrences(of: ",", with: ".")); sys = Int(a); dia = Int(b)
        if !w.isEmpty, kg.map({ (30...250).contains($0) }) != true { problem = "Indiquez un poids entre 30 et 250 kg." }
        else if a.isEmpty != b.isEmpty { problem = "Indiquez les deux valeurs de la tension." }
        else if !a.isEmpty, !(sys.map { (60...260).contains($0) } == true && dia.map { (30...160).contains($0) } == true && sys! > dia!) { problem = "Vérifiez la tension, par exemple 120 / 80." }
        else { problem = nil }
    }
}

struct CameraView: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void
    func makeCoordinator() -> C { C(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    final class C: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void; init(_ d: @escaping (UIImage?) -> Void) { done = d }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
    }
}
