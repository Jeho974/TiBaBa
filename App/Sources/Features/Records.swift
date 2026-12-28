import SwiftData
import SwiftUI
import TiBaBaCore

extension ScanMeasure {
    /// Valeurs renseignées, dans l’ordre d’un compte rendu.
    var values: [(label: String, text: String)] {
        [("Poids estimé", grams.map { "\($0) g" }), ("Périmètre crânien", headMm.map { "\($0) mm" }), ("Périmètre abdominal", abdomenMm.map { "\($0) mm" }), ("Fémur", femurMm.map { "\($0) mm" })].compactMap { l, v in v.map { (l, $0) } }
    }
}

/// Mesures recopiées depuis un compte rendu. Aucune interprétation ni comparaison à une moyenne.
struct ScansView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let pregnancy: Pregnancy
    @Query(sort: \ScanMeasure.date, order: .reverse) private var scans: [ScanMeasure]
    @State private var adding = false
    @State private var removing: ScanMeasure?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Les mesures de votre bébé").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("Recopiez les chiffres du compte rendu. TiBaBa les garde à part des moyennes affichées ailleurs.").inkSoft().lineSpacing(3)
                Button("Ajouter une échographie") { adding = true }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("addScan")
                ForEach(scans) { s in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack { VStack(alignment: .leading, spacing: 2) { Text(pregnancy.status(on: s.date.day).amenorrhea).font(.display(.title2)).foregroundStyle(Tint.rose); Text(s.date.day.formatted()).font(.subheadline).inkSoft() }; Spacer(); Button { removing = s } label: { Image(systemName: "trash").inkSoft().frame(width: 44, height: 44) }.accessibilityLabel("Supprimer l’échographie du \(s.date.day.formatted())") }
                        ForEach(s.values, id: \.label) { v in HStack { Text(v.label).ink(); Spacer(); Text(v.text).font(.headline.monospacedDigit()).ink() }.accessibilityElement(children: .combine) }
                        if !s.note.isEmpty { Text(s.note).font(.subheadline).inkSoft() }
                    }.padding(18).surface()
                }
                Notice(text: "Le poids estimé à l’échographie comporte une marge d’erreur. Seul le professionnel qui vous suit peut interpréter ces mesures.")
            }.padding(20)
        }.paper().navigationTitle("Échographies").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { ScanEditor(start: model.now) }
        .confirmationDialog("Supprimer ces mesures ?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) { Button("Supprimer", role: .destructive) { if let r = removing { context.delete(r); context.commit(model) } } }
    }
}

private struct ScanEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let start: Date
    @State private var date: Date
    @State private var grams = ""
    @State private var head = ""
    @State private var abdomen = ""
    @State private var femur = ""
    @State private var note = ""
    init(start: Date) { self.start = start; _date = State(initialValue: start) }

    private func value(_ s: String, _ r: ClosedRange<Int>) -> (v: Int?, ok: Bool) { let t = s.trimmingCharacters(in: .whitespaces); if t.isEmpty { return (nil, true) }; let v = Int(t); return (v, v.map(r.contains) ?? false) }
    private var fields: [(v: Int?, ok: Bool)] { [value(grams, 1...8000), value(head, 1...500), value(abdomen, 1...600), value(femur, 1...150)] }
    var body: some View {
        let f = fields, valid = f.allSatisfy(\.ok) && f.contains { $0.v != nil }
        NavigationStack {
            Form { Group {
                Section { DatePicker("Date", selection: $date, in: ...max(start, date), displayedComponents: .date) }
                Section {
                    row("Poids estimé", "g", $grams, "scanGrams"); row("Périmètre crânien", "mm", $head, "scanHead"); row("Périmètre abdominal", "mm", $abdomen, "scanAbdomen"); row("Longueur du fémur", "mm", $femur, "scanFemur")
                } footer: { Text(f.allSatisfy(\.ok) ? "Remplissez ce que vous avez, en nombres entiers." : "Vérifiez l’unité et la valeur : un nombre entier, sans virgule.").foregroundStyle(f.allSatisfy(\.ok) ? Tint.inkSoft : Tint.alert) }
                Section { TextField("Note", text: $note, axis: .vertical) }
            }.listRowBackground(Tint.surface) }
            .scrollContentBackground(.hidden).paper().navigationTitle("Échographie").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") {
                    let s = ScanMeasure(date: date); s.grams = f[0].v; s.headMm = f[1].v; s.abdomenMm = f[2].v; s.femurMm = f[3].v; s.note = note.trimmingCharacters(in: .whitespacesAndNewlines); context.insert(s)
                    if context.commit(model, "Mesures enregistrées") { dismiss() }
                }.disabled(!valid).accessibilityIdentifier("saveScan") }
            }
        }
    }
    private func row(_ t: String, _ unit: String, _ b: Binding<String>, _ id: String) -> some View {
        HStack { Text(t).ink(); Spacer(); TextField("–", text: b).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(minWidth: 60, minHeight: 44).accessibilityLabel("\(t), en \(unit == "g" ? "grammes" : "millimètres")").accessibilityIdentifier(id); Text(unit).inkSoft().accessibilityHidden(true) }
    }
}

/// Résumé à montrer ou à envoyer avant une consultation : uniquement ce qui a été saisi.
struct Dossier {
    struct Part: Equatable { let title: String, lines: [String] }
    static func parts(pregnancy: Pregnancy, today: Day, journal: [JournalEntry], scans: [ScanMeasure], questions: [CheckItem]) -> [Part] {
        let recent = journal.filter { let d = today - $0.date.day; return (0..<28).contains(d) }.sorted { $0.date > $1.date }
        func day(_ d: Date) -> String { d.day.formatted(.short) }
        let s = pregnancy.status(on: today)
        var counts: [String: Int] = [:]; for e in recent { for x in e.symptoms { counts[x, default: 0] += 1 } }
        let all: [Part] = [
            .init(title: "Grossesse", lines: ["\(s.amenorrhea), terme prévu le \(pregnancy.dueDate.formatted())", "Datation : \(pregnancy.dating.kind.title.lowercased())"]),
            .init(title: "Mes questions", lines: questions.filter { !$0.done }.map(\.title)),
            .init(title: "Poids, 28 derniers jours", lines: recent.compactMap { e in e.weightKg.map { "\(day(e.date)) : \(Format.decimal($0, 1)) kg" } }),
            .init(title: "Tension, 28 derniers jours", lines: recent.compactMap { e in guard let a = e.systolic, let b = e.diastolic else { return nil }; return "\(day(e.date)) : \(a) / \(b) mmHg" }),
            .init(title: "Symptômes notés, 28 derniers jours", lines: counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { "\($0.key) : \(Format.plural($0.value, "jour"))" }),
            .init(title: "Échographies", lines: scans.sorted { $0.date > $1.date }.map { x in day(x.date) + " : " + x.values.map { "\($0.label.lowercased()) \($0.text)" }.joined(separator: ", ") }),
        ]
        return all.filter { !$0.lines.isEmpty }
    }
    static func text(_ p: [Part]) -> String { (["Résumé pour ma consultation"] + p.map { "\($0.title)\n" + $0.lines.map { "• " + $0 }.joined(separator: "\n") } + ["Notes personnelles saisies dans TiBaBa, sans interprétation."]).joined(separator: "\n\n") }
}

struct DossierView: View {
    @Environment(AppModel.self) private var model
    let pregnancy: Pregnancy
    @Query private var journal: [JournalEntry]
    @Query private var scans: [ScanMeasure]
    @Query(filter: #Predicate<CheckItem> { $0.list == "questions" }, sort: \.order) private var questions: [CheckItem]
    var body: some View {
        let p = Dossier.parts(pregnancy: pregnancy, today: model.today, journal: journal, scans: scans, questions: questions)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Ma prochaine consultation").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("Ce que vous avez noté, réuni au même endroit. À montrer sur votre iPhone, ou à envoyer si vous le souhaitez.").inkSoft().lineSpacing(3)
                HStack(spacing: 10) {
                    NavigationLink(value: ToolRoute.checklist(.questions)) { Label("Mes questions", systemImage: "square.and.pencil") }.buttonStyle(SoftButtonStyle())
                    ShareLink(item: Dossier.text(p)) { Label("Envoyer", systemImage: "square.and.arrow.up") }.buttonStyle(SoftButtonStyle()).accessibilityIdentifier("shareDossier")
                }
                ForEach(p, id: \.title) { x in VStack(alignment: .leading, spacing: 8) { Text(x.title).font(.display(.title3, .semibold)).foregroundStyle(Tint.rose).accessibilityAddTraits(.isHeader); ForEach(x.lines, id: \.self) { Text($0).ink().lineSpacing(3) } }.frame(maxWidth: .infinity, alignment: .leading).padding(18).surface() }
                Notice(text: "Ce résumé reprend vos notes, sans les interpréter. Un signe inquiétant se signale tout de suite, sans attendre le rendez-vous.")
            }.padding(20)
        }.paper().navigationTitle("Consultation").navigationBarTitleDisplayMode(.inline)
    }
}

/// Signet d’un aliment ou d’un article.
struct SaveButton: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let kind: String, key: String
    @Query private var items: [SavedItem]
    init(kind: String, key: String) { self.kind = kind; self.key = key; _items = Query(filter: #Predicate { $0.kind == kind && $0.key == key }) }
    var body: some View {
        let on = !items.isEmpty
        Button { if on { items.forEach(context.delete) } else { context.insert(SavedItem(kind: kind, key: key)) }; context.commit(model) } label: { Image(systemName: on ? "bookmark.fill" : "bookmark").foregroundStyle(Tint.rose).frame(width: 44, height: 44).contentShape(.rect) }
            .buttonStyle(.plain).accessibilityLabel(on ? "Retirer des favoris" : "Ajouter aux favoris").accessibilityIdentifier("save-\(key)").sensoryFeedback(.selection, trigger: on)
    }
}
