import PhotosUI
import SwiftData
import SwiftUI
import TiBaBaCore

/// Saisie d’un nouveau-né, partagée par la déclaration et la modification.
struct NewbornDraft: Identifiable, Equatable {
    let id = UUID()
    var name = "", sex = "", weight = "", length = "", head = "", info = "", timed = false, time = Date.now, photo: Data?
    var problem: String? { MeasureFields.problem(weight, length, head) }
    var minutes: Int? { let c = Calendar.current.dateComponents([.hour, .minute], from: time); return timed ? (c.hour ?? 0) * 60 + (c.minute ?? 0) : nil }
    var newborn: Birth.Newborn { .init(name: name, sex: sex, grams: InfantInput.grams(weight), millimeters: InfantInput.millimeters(length, InfantBounds.millimeters), headMm: InfantInput.millimeters(head, InfantBounds.headMm), minutes: minutes, info: info.trimmingCharacters(in: .whitespacesAndNewlines), photo: photo) }
}
private struct NewbornFields: View {
    @Binding var draft: NewbornDraft
    var index: String = ""
    @Environment(AppModel.self) private var model
    @State private var pick: PhotosPickerItem?
    var body: some View {
        Section {
            HStack(spacing: 16) {
                PhotosPicker(selection: $pick, matching: .images) { ChildPhoto(data: draft.photo, size: 76).overlay(alignment: .bottomTrailing) { Image(systemName: "camera.fill").font(.caption).foregroundStyle(.white).frame(width: 28, height: 28).background(Tint.roseFill, in: .circle) } }.buttonStyle(.plain).accessibilityLabel(draft.photo == nil ? "Ajouter une photo" : "Changer la photo")
                TextField("Prénom, si vous voulez", text: $draft.name).font(.display(.title3)).accessibilityLabel("Prénom").accessibilityIdentifier("babyName" + index)
            }
            Picker("Sexe", selection: $draft.sex) { Text("Non précisé").tag(""); Text("Fille").tag("f"); Text("Garçon").tag("m") }
            Toggle("Heure de naissance", isOn: $draft.timed.animation()).tint(Tint.roseFill)
            if draft.timed { DatePicker("Heure", selection: $draft.time, displayedComponents: .hourAndMinute) }
        }
        Section { MeasureFields(weight: $draft.weight, length: $draft.length, head: $draft.head); TextField("Informations à garder", text: $draft.info, axis: .vertical).lineLimit(1...4) } footer: { Text("Tout est facultatif, et modifiable plus tard.") }
        .onChange(of: pick) { _, i in guard let i else { return }; Task { if let d = try? await i.loadTransferable(type: Data.self), let c = Images.compress(d, side: 1200) { draft.photo = c } else { model.say("La photo n’a pas pu être lue") }; pick = nil } }
    }
}
struct ChildPhoto: View {
    let data: Data?, size: CGFloat
    var body: some View { Group { if let data, let i = UIImage(data: data) { Image(uiImage: i).resizable().scaledToFill() } else { ZStack { Tint.blush; Image("tool-pieds").resizable().scaledToFit().padding(size * 0.14) } } }.frame(width: size, height: size).clipShape(.circle).accessibilityHidden(true) }
}

/// Déclaration de naissance. Toujours volontaire : l’app ne la déduit jamais de la date prévue.
struct BirthView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @State private var date = Date.now
    @State private var mode = BirthMode.unspecified
    @State private var babies: [NewbornDraft] = []
    @State private var confirm = false
    @State private var error: String?
    private var problem: String? { BirthRules.accepts(date.day, pregnancy: pregnancy, today: model.today) ? babies.compactMap(\.problem).first : "La date ne correspond pas à la grossesse enregistrée. Vérifiez la date ou la datation." }
    var body: some View {
        Form { Group {
            Section {
                VStack(spacing: 8) { Image("tool-pieds").resizable().scaledToFit().frame(height: 110).accessibilityHidden(true); Text("Bébé est né ?").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); Text("TiBaBa vous accompagne maintenant tous les deux. Votre grossesse est archivée avec ses souvenirs, rien n’est effacé.").inkSoft().multilineTextAlignment(.center) }.frame(maxWidth: .infinity)
                DatePicker("Date de naissance", selection: $date, in: (pregnancy.origin + 22 * 7).date(hour: 0)...max(model.now, (pregnancy.origin + 22 * 7).date(hour: 1)), displayedComponents: .date).accessibilityIdentifier("birthDate")
                Picker("Accouchement", selection: $mode) { ForEach(BirthMode.allCases) { Text($0.title).tag($0) } }
            }
            ForEach($babies) { $b in
                if babies.count > 1 { Section { HStack { Text("Bébé \((babies.firstIndex { $0.id == b.id } ?? 0) + 1)").font(.display(.title2)).ink(); Spacer(); Button("Retirer", role: .destructive) { withAnimation { babies.removeAll { $0.id == b.id } } }.foregroundStyle(Tint.alert) } } }
                NewbornFields(draft: $b, index: babies.first?.id == b.id ? "" : "2")
            }
            Section {
                if babies.count < 5 { Button { withAnimation { babies.append(.init()) } } label: { Label("Ajouter un autre bébé", systemImage: "plus") }.accessibilityIdentifier("addBaby") }
                if let e = error ?? problem { CareError(text: e) }
                Button("Accueillir bébé") { confirm = true }.buttonStyle(MainButtonStyle()).disabled(problem != nil).listRowInsets(.init(top: 8, leading: 0, bottom: 8, trailing: 0)).accessibilityIdentifier("declareBirth").confirmationDialog("Passer à la vie avec bébé ?", isPresented: $confirm, titleVisibility: .visible) { Button("Oui, bébé est né", action: declare) } message: { Text("Les notifications de grossesse s’arrêtent. Vous pourrez revenir en arrière dans les réglages.") }
            } footer: { Text("Une naissance avant terme, une hospitalisation ou un deuil peuvent rendre cette étape difficile. Rien ne presse : l’app reste comme elle est tant que vous ne validez pas.") }
        }.listRowBackground(Tint.surface) }
        .scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively).paper().navigationTitle("Naissance").navigationBarTitleDisplayMode(.inline)
        .onAppear { if babies.isEmpty { date = model.now; babies = (0..<max(1, pregnancy.babies)).map { i in var n = NewbornDraft(); if i == 0 { n.name = profile.babyName; n.sex = profile.babySex }; return n } } }
    }
    private func declare() {
        do {
            let c = try Birth.declare(babies.map(\.newborn), on: date.day, mode: mode, profile: profile, today: model.today, context: context); let name = c[0].name
            guard context.commit(model) else { return }
            ContractionActivityController.end(); dismiss(); model.toolPath = .init(); model.todayPath = .init(); model.tab = .today; model.publish(context); model.say(c.count > 1 ? "Bienvenue à tous" : name.isEmpty ? "Bienvenue à bébé" : "Bienvenue, \(name)")
        } catch { context.rollback(); self.error = error.localizedDescription }
    }
}

/// Ajoute un enfant déjà né, ou modifie sa fiche.
struct ChildEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let child: Child?
    @State private var draft: NewbornDraft
    @State private var date: Date
    @State private var preterm: Bool
    @State private var due: Date
    @State private var confirm = false
    init(child: Child?) {
        self.child = child; let now = AppModel.current?.now ?? .now; var d = NewbornDraft()
        if let c = child { d.name = c.name; d.sex = c.sex; d.weight = c.grams.map(InfantInput.kilos) ?? ""; d.length = c.millimeters.map(InfantInput.centimeters) ?? ""; d.head = c.headMm.map(InfantInput.centimeters) ?? ""; d.info = c.info; d.photo = c.photo; if let m = c.birthMinutes { d.timed = true; d.time = Day(now).date(hour: m / 60, minute: m % 60) } }
        _draft = State(initialValue: d); let b = child?.birth ?? Day(now); _date = State(initialValue: b.date()); _preterm = State(initialValue: child?.due != nil); _due = State(initialValue: (child?.due ?? b + 30).date())
    }
    var body: some View {
        NavigationStack {
            Form { Group {
                Section { DatePicker("Date de naissance", selection: $date, in: ...max(model.now, date), displayedComponents: .date); Toggle("Je connais la date prévue", isOn: $preterm.animation()).tint(Tint.roseFill); if preterm { DatePicker("Date prévue", selection: $due, displayedComponents: .date) } } footer: { Text("La date prévue sert à calculer l’âge corrigé si bébé est né avant 37 SA.") }
                NewbornFields(draft: $draft)
                if child != nil { Section { Button("Supprimer cet enfant et ses soins", role: .destructive) { confirm = true }.foregroundStyle(Tint.alert).accessibilityIdentifier("deleteChild").confirmationDialog("Supprimer \(child?.title ?? "") ?", isPresented: $confirm, titleVisibility: .visible) { Button("Supprimer définitivement", role: .destructive, action: remove) } message: { Text("Ses repas, changes, sommeils, mesures et vaccins seront supprimés. Le journal et les photos de grossesse restent.") } } }
            }.listRowBackground(Tint.surface) }
            .scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively).paper().navigationTitle(child?.title ?? "Ajouter un enfant").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: save).disabled(draft.problem != nil).accessibilityIdentifier("saveChild") } }
        }.tint(Tint.rose)
    }
    private func save() {
        let n = draft.newborn, c = child ?? Child(name: "", birth: date.day)
        c.name = n.name.trimmingCharacters(in: .whitespacesAndNewlines); c.sex = n.sex; c.birth = date.day; c.birthMinutes = n.minutes; c.due = preterm ? due.day : nil; c.grams = n.grams; c.millimeters = n.millimeters; c.headMm = n.headMm; c.info = n.info; c.photo = n.photo
        if child == nil {
            // Première ouverture avec un bébé déjà né : pas de grossesse à suivre.
            if (try? context.fetchCount(FetchDescriptor<Profile>())) == 0 { let p = Profile(); p.pregnancy = Pregnancy(dating: .dueDate(c.due ?? c.birth)); context.insert(p); if (try? context.fetchCount(FetchDescriptor<CheckItem>())) == 0 { Database.insertChecklists(context) }; if let j = try? Birth.journey(context) { j.stage = .parent } }
            c.order = (try? context.fetchCount(FetchDescriptor<Child>())) ?? 0; context.insert(c); if let j = try? Birth.journey(context), j.activeChild.isEmpty { j.activeChild = c.uid } }
        if context.commit(model, "Fiche enregistrée") { model.publish(context); dismiss() }
    }
    private func remove() { guard let child else { return }; dismiss(); do { try Birth.remove(child, context: context); if context.commit(model, "Fiche supprimée") { model.publish(context) } } catch { model.renewContext(); model.say("La suppression a échoué") } }
}

/// Commence une nouvelle grossesse après une naissance, sans perdre la précédente.
struct NewPregnancyView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let profile: Profile
    @State private var draft = DatingDraft()
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 22) {
            Text("Une nouvelle grossesse").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
            Text("Vos enfants, leurs soins et la grossesse précédente restent enregistrés. Les listes repartent à zéro.").inkSoft()
            DatingForm(draft: $draft, today: model.today)
            Button("Commencer") {
                do { try Birth.startPregnancy(draft.pregnancy, profile: profile, context: context); if context.commit(model) { dismiss(); model.tab = .today; model.toolPath = .init(); model.todayPath = .init(); model.publish(context); model.say("Nouvelle grossesse enregistrée") } } catch { model.renewContext(); model.say("L’enregistrement a échoué") }
            }.buttonStyle(MainButtonStyle()).disabled(draft.pregnancy.validate(on: model.today) != nil).accessibilityIdentifier("startPregnancy")
        }.padding(20) }.paper().navigationTitle("Nouvelle grossesse").navigationBarTitleDisplayMode(.inline)
    }
}

/// Souvenirs d’une grossesse terminée.
struct MemoriesView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \PregnancyArchive.endedOrdinal, order: .reverse) private var archives: [PregnancyArchive]
    @Query(sort: \Photo.date) private var photos: [Photo]
    @Query(sort: \JournalEntry.date) private var entries: [JournalEntry]
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    var body: some View {
        ScrollView { LazyVStack(alignment: .leading, spacing: 34) {
            if archives.isEmpty { EmptyState(art: "tool-carnet", title: "Aucune grossesse archivée", text: "Elle apparaîtra ici après la déclaration de naissance.") }
            ForEach(archives) { a in if let p = a.pregnancy {
                let span = p.origin...max(p.origin, a.ended), pics = photos.filter { span.contains($0.date.day) }, pages = entries.filter { span.contains($0.date.day) }, visits = appointments.filter { span.contains($0.date.day) }, checks = a.list, end = p.status(on: a.ended)
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) { Text(a.babyName.isEmpty ? "Votre grossesse" : "En attendant \(a.babyName)").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); Text("Du \(p.origin.formatted()) au \(a.ended.formatted())\nTerme atteint : \(end.amenorrhea)").inkSoft() }
                    if !pics.isEmpty { ScrollView(.horizontal) { LazyHStack(spacing: 10) { ForEach(pics) { x in VStack(alignment: .leading, spacing: 4) { ZStack { Tint.sunken; if let i = UIImage(data: x.data) { Image(uiImage: i).resizable().scaledToFill() } }.frame(width: 150, height: 200).clipShape(.rect(cornerRadius: 20, style: .continuous)).accessibilityLabel(x.caption.isEmpty ? "Photo" : x.caption); Text(p.status(on: x.date.day).amenorrhea).font(.caption).inkSoft() } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20) }
                    CareSummary(title: "Tout est resté en place", stats: [("\(pages.count)", pages.count > 1 ? "pages de journal" : "page de journal"), ("\(pics.count)", pics.count > 1 ? "photos" : "photo"), ("\(visits.count)", "rendez-vous")].filter { $0.0 != "0" }, color: Tint.mauve)
                    Button { model.tab = .journal } label: { Label("Ouvrir le journal et l’album", systemImage: "book.closed") }.buttonStyle(SoftButtonStyle())
                    NavigationLink(value: ToolRoute.agenda) { Label("Revoir les rendez-vous et documents", systemImage: "calendar") }.buttonStyle(SoftButtonStyle())
                    let done = checks.filter(\.done)
                    if !done.isEmpty { DisclosureGroup { VStack(alignment: .leading, spacing: 8) { ForEach(Array(done.enumerated()), id: \.offset) { _, c in Label(c.title, systemImage: "checkmark").font(.subheadline).ink() } }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8) } label: { Text("Ce que vous aviez préparé (\(done.count))").font(.headline).ink().multilineTextAlignment(.leading) }.tint(Tint.rose).padding(18).surface() }
                }
            } }
        }.padding(20) }.paper().navigationTitle("Souvenirs").navigationBarTitleDisplayMode(.inline)
    }
}
