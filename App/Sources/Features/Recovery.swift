import Charts
import SwiftData
import SwiftUI
import TiBaBaCore

/// Rétablissement de la mère : notes, repères et contacts. Aucun score, aucune prédiction.
struct RecoveryView: View {
    enum Metric: String, CaseIterable, Identifiable { case mood = "Humeur", fatigue = "Fatigue", pain = "Douleurs", sleep = "Sommeil"
        var id: String { rawValue }
        var color: Color { switch self { case .mood: .careC; case .fatigue: Tint.clay; case .pain: .careA; case .sleep: Tint.sage } }
    }
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let profile: Profile
    @Query(sort: \RecoveryEntry.date, order: .reverse) private var entries: [RecoveryEntry]
    @Query(sort: \Child.birthOrdinal, order: .reverse) private var children: [Child]
    @Query private var journeys: [Journey]
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @AppStorage(Pref.careReminders) private var reminders = false
    @State private var target: RecoveryTarget?
    @State private var booking: EditorTarget?
    @State private var metric = Metric.mood
    private var mode: BirthMode { journeys.first.flatMap { BirthMode(rawValue: $0.birthMode) } ?? .unspecified }

    private var birthMode: some View {
        Picker("Naissance", selection: Binding(get: { mode }, set: { journeys.first?.birthMode = $0.rawValue; context.commit(model) })) { ForEach(BirthMode.allCases) { Text($0.title).tag($0) } }.fixedSize().accessibilityIdentifier("birthMode")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) { VStack(alignment: .leading, spacing: 6) { if let b = children.first?.birth, let a = InfantAge(birth: b, on: model.today) { Text("\(a.text) après la naissance").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.mauve) }; Text("Votre corps se remet, à son rythme").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader) }; Image("tool-lotus").resizable().scaledToFit().frame(width: 88).accessibilityHidden(true) }
                    Text("Il n’y a rien à réussir ici. Notez ce qui vous aide, passez le reste.").inkSoft()
                    Button { target = .new } label: { Label("Noter comment je vais", systemImage: "square.and.pencil") }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x7A5796))).accessibilityIdentifier("addRecovery")
                }
                ViewThatFits(in: .horizontal) {
                    HStack { Text("Naissance").font(.headline).ink().fixedSize(); Spacer(minLength: 12); birthMode }
                    VStack(alignment: .leading, spacing: 4) { Text("Naissance").font(.headline).ink(); birthMode }.frame(maxWidth: .infinity, alignment: .leading)
                }.padding(.horizontal, 18).padding(.vertical, 8).surface()
                signs
                if entries.count > 1 { chart }
                visits
                reading
                contacts
                if !entries.isEmpty { history }
                Toggle(isOn: Binding(get: { reminders }, set: { on in if on { Task { reminders = await Reminders.requestAccess(); if !reminders { model.say("Autorisez les notifications dans les réglages de l’iPhone") }; model.publish(context) } } else { reminders = false; model.publish(context) } })) { VStack(alignment: .leading, spacing: 2) { Text("Un petit mot chaque semaine").font(.headline).ink(); Text("Pendant deux mois, avec les étapes du calendrier de l’enfant.").font(.subheadline).inkSoft() } }.tint(Tint.roseFill).padding(18).surface()
            }.padding(20)
        }.paper().navigationTitle("Mon rétablissement").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $target) { RecoveryEditor(target: $0, mode: mode) }.sheet(item: $booking) { AppointmentEditor(target: $0) }
    }
    private var signs: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Appelez sans attendre si").font(.headline).foregroundStyle(Tint.alert)
            ForEach(WarningSign.mother.prefix(4)) { s in Label(s.title, systemImage: "exclamationmark.circle").font(.subheadline).ink() }
            Flow(spacing: 10) { CallButton(number: "15"); NavigationLink(value: ToolRoute.warnings) { Text("Tous les signes") }.buttonStyle(SoftButtonStyle(fill: Tint.surface, text: Tint.alert)) }
            SourceLink(id: "sortie")
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.alertSoft, in: .rect(cornerRadius: 28, style: .continuous))
    }
    private func value(_ e: RecoveryEntry) -> Double? { switch metric { case .mood: e.mood.map(Double.init); case .fatigue: e.fatigue.map(Double.init); case .pain: e.pain.map(Double.init); case .sleep: e.sleepHours } }
    private var chart: some View {
        let p = entries.prefix(60).compactMap { e in value(e).map { (date: e.date, value: $0) } }.reversed() as [(date: Date, value: Double)]
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Au fil des jours")
            Picker("Mesure", selection: $metric.animation(.snappy)) { ForEach(Metric.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            if p.count < 2 { Text("Pas assez de valeurs pour dessiner la courbe.").font(.subheadline).inkSoft() } else {
                Text(metric == .sleep ? "Heures par nuit" : metric == .mood ? "De 1 (difficile) à 5 (rayonnante)" : "De 0 (aucune) à 5 (forte)").font(.caption).inkSoft()
                Chart(p, id: \.date) { x in LineMark(x: .value("Date", x.date), y: .value(metric.rawValue, x.value)).foregroundStyle(metric.color).lineStyle(.init(lineWidth: 3, lineCap: .round)); PointMark(x: .value("Date", x.date), y: .value(metric.rawValue, x.value)).foregroundStyle(metric.color) }
                    .chartYScale(domain: 0...(metric == .sleep ? max(10, (p.map(\.value).max() ?? 10)) : 5.2))
                    .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))).foregroundStyle(Tint.inkSoft) } }
                    .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Tint.line); AxisValueLabel().foregroundStyle(Tint.inkSoft) } }.dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 190)
                    .accessibilityElement().accessibilityLabel("Courbe : \(metric.rawValue)").accessibilityValue("\(p.count) valeurs")
                Text("Ces notes vous aident à raconter vos semaines. TiBaBa ne les interprète pas.").font(.footnote).inkSoft()
            }
        }
    }
    private var visits: some View {
        let b = children.first?.birth ?? model.today
        let list: [(String, String, Day, Day)] = [("Visite de la sage-femme", "Dans la semaine qui suit la sortie", b, b + 7), ("Entretien postnatal", "De la 4e à la 8e semaine, pour parler de vous", b + 28, b + 56), ("Consultation postnatale", "Six à huit semaines après la naissance", b + 42, b + 56), ("Deuxième entretien", "De la 10e à la 14e semaine, si besoin", b + 70, b + 98)]
        return VStack(alignment: .leading, spacing: 4) {
            SectionTitle("Vos rendez-vous")
            ForEach(list, id: \.0) { t, d, from, to in
                let booked = appointments.first { $0.title == t && $0.date.day >= b }
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) { Text(t).font(.headline).ink(); Text(d).font(.subheadline).inkSoft(); Text(booked.map { $0.done ? "Fait" : "Prévu le \($0.date.day.formatted(.dayMonth))" } ?? "Du \(from.formatted(.dayMonth)) au \(to.formatted(.dayMonth))").font(.caption.weight(.semibold)).foregroundStyle(booked == nil ? Tint.mauve : Tint.sage) }
                    Spacer(minLength: 0)
                    Button { booking = booked.map { .edit($0) } ?? .titled(max(from, model.today).date(hour: 9), t, .consultation) } label: { Image(systemName: booked == nil ? "calendar.badge.plus" : "calendar").font(.title3).foregroundStyle(Tint.mauve).frame(width: 44, height: 44) }.accessibilityLabel(booked == nil ? "Prévoir : \(t)" : "Voir : \(t)")
                }.padding(.vertical, 10).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }
            }
            SourceLink(id: "postnatal")
        }
    }
    private var reading: some View {
        let ids = (mode == .cesarean ? ["cesa3", "cesa4"] : ["pp4"]) + ["pp2", "blues", "dpparticle", "pp5", "pp6", "sportapres"]
        return VStack(alignment: .leading, spacing: 0) { SectionTitle("Pour comprendre"); ForEach(ids.compactMap(Library.article)) { ArticleRow(article: $0) } }
    }
    private var contacts: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("Parler à quelqu’un")
            Text("Une tristesse ou une angoisse qui dure n’est pas une faute. Vous pouvez appeler, même « pour rien ».").font(.subheadline).inkSoft()
            ForEach(EmergencyNumber.parents.prefix(1)) { n in contact(n.label, n.detail, n.id) }
            contact("Prévention du suicide", "Jour et nuit, gratuit et confidentiel", "3114")
            if !profile.maternityPhone.isEmpty { contact("Ma maternité", "Le numéro que vous avez enregistré", profile.maternityPhone) }
            SourceLink(id: "dpp")
        }
    }
    private func contact(_ t: String, _ d: String, _ n: String) -> some View { ViewThatFits { HStack { who(t, d); Spacer(minLength: 8); CallButton(number: n) }; VStack(alignment: .leading, spacing: 8) { who(t, d); CallButton(number: n) } } }
    private func who(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).ink(); Text(d).font(.subheadline).inkSoft() } }
    private var history: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Vos notes")
            ForEach(entries.prefix(60)) { e in
                Button { target = .edit(e) } label: { HStack(spacing: 14) { if let m = e.mood { MoodFace(value: m).frame(width: 38) }; VStack(alignment: .leading, spacing: 3) { Text(e.date.day.formatted(.full).capitalizedFirst).font(.headline).ink(); Text(facts(e)).font(.subheadline).inkSoft(); if !e.note.isEmpty { Text(e.note).font(.system(.subheadline, design: .serif)).ink().lineLimit(3) } }.multilineTextAlignment(.leading); Spacer(minLength: 0) }.padding(.vertical, 11).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }.contentShape(.rect) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityIdentifier("recoveryRow")
            }
        }
    }
    private func facts(_ e: RecoveryEntry) -> String { [e.fatigue.map { "Fatigue \($0)/5" }, e.pain.map { "Douleurs \($0)/5" }, e.sleepHours.map { "\(Format.decimal($0, 1)) h de sommeil" }, e.flow.map { "Pertes : \($0.title.lowercased())" }].compactMap { $0 }.joined(separator: " · ") + (e.discomforts.isEmpty ? "" : "\n" + e.discomforts.joined(separator: ", ")) }
}

enum RecoveryTarget: Identifiable { case new, mood(Int), edit(RecoveryEntry); var id: String { switch self { case .new: "new"; case let .mood(m): "mood\(m)"; case let .edit(e): "\(e.persistentModelID.hashValue)" } } }

struct RecoveryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    let target: RecoveryTarget, mode: BirthMode
    @State private var date: Date
    @State private var mood: Int?
    @State private var fatigue: Int?
    @State private var pain: Int?
    @State private var sleep: Double?
    @State private var flow: Bleeding?
    @State private var chosen: Set<String>
    @State private var note: String
    private var existing: RecoveryEntry? { if case let .edit(e) = target { e } else { nil } }
    init(target: RecoveryTarget, mode: BirthMode) {
        self.target = target; self.mode = mode; let e: RecoveryEntry? = { if case let .edit(e) = target { e } else { nil } }(), m: Int? = { if case let .mood(m) = target { m } else { nil } }()
        _date = State(initialValue: e?.date ?? AppModel.current?.now ?? .now); _mood = State(initialValue: e?.mood ?? m); _fatigue = State(initialValue: e?.fatigue); _pain = State(initialValue: e?.pain); _sleep = State(initialValue: e?.sleepHours); _flow = State(initialValue: e?.flow); _chosen = State(initialValue: Set(e?.discomforts ?? [])); _note = State(initialValue: e?.note ?? "")
    }
    private var known: [String] {
        let base = ["Seins tendus", "Mamelons douloureux", "Tranchées", "Constipation", "Hémorroïdes", "Mal de dos", "Fuites urinaires", "Transpiration", "Maux de tête"]
        let own = (mode == .cesarean ? ["Cicatrice sensible", "Gêne pour se lever"] : mode == .vaginal ? ["Périnée douloureux", "Points sensibles"] : ["Cicatrice sensible", "Périnée douloureux"]) + base
        return own + chosen.filter { !own.contains($0) }.sorted()
    }
    private var empty: Bool { mood == nil && fatigue == nil && pain == nil && sleep == nil && flow == nil && chosen.isEmpty && note.isEmpty }
    var body: some View {
        CareSheet(title: "Ma note", ready: !empty, save: save, delete: existing.map { e in { context.delete(e); context.commit(model, "Note supprimée") } }) {
            Section {
                DatePicker("Jour", selection: $date, in: ...max(model.now, date), displayedComponents: .date)
                HStack(spacing: 6) { ForEach(1..<6) { i in Button { withAnimation(.bouncy) { mood = mood == i ? nil : i } } label: { VStack(spacing: 4) { MoodFace(value: i, selected: mood == nil || mood == i); Text(MoodFace.names[i - 1]).font(.caption2).lineLimit(1).minimumScaleFactor(0.6).ink().dynamicTypeSize(...DynamicTypeSize.xLarge) }.frame(maxWidth: .infinity) }.buttonStyle(.plain).accessibilityLabel(MoodFace.names[i - 1]).accessibilityAddTraits(mood == i ? .isSelected : []).accessibilityIdentifier("recoveryMood\(i)") } }.padding(.vertical, 4)
            }
            Section {
                LevelPicker(title: "Fatigue", value: $fatigue, tint: Tint.clay); LevelPicker(title: "Douleurs", value: $pain, low: "Aucune", high: "Fortes")
                HStack { Stepper(value: Binding(get: { sleep ?? 5 }, set: { sleep = $0 }), in: 0...14, step: 0.5) { LabeledContent("Sommeil", value: sleep.map { Format.decimal($0, 1) + " h" } ?? "Non noté") } }
            }
            Section {
                Picker("Pertes de sang", selection: $flow) { Text("Non noté").tag(Bleeding?.none); ForEach(Bleeding.allCases) { Text($0.title).tag(Bleeding?.some($0)) } }.accessibilityIdentifier("bleeding")
                if flow == .heavy || (pain ?? 0) >= 4 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(flow == .heavy ? "Plusieurs grandes serviettes imbibées en deux heures, un malaise ou une difficulté à respirer : appelez le 15 maintenant." : "Une douleur forte, qui augmente ou qui s’accompagne de fièvre demande un avis le jour même.").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.alert)
                        Button { dismiss(); model.show(.warnings) } label: { Label("Quand appeler ?", systemImage: "phone.fill") }.buttonStyle(SoftButtonStyle(fill: Tint.alertSoft, text: Tint.alert))
                    }.accessibilityIdentifier("recoveryAlert")
                }
            }
            Section("Inconforts") { Flow { ForEach(known, id: \.self) { s in let on = chosen.contains(s); Button { if on { chosen.remove(s) } else { chosen.insert(s) } } label: { Text(s).font(.subheadline.weight(.medium)).foregroundStyle(on ? .white : Tint.ink).padding(.horizontal, 14).frame(minHeight: 44).background(on ? Tint.roseFill : Tint.sunken, in: .capsule) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) } } }
            Section { CareNote(text: $note) }
        }
    }
    private func save() -> Bool {
        let e = existing ?? RecoveryEntry(date: date); e.date = date; e.mood = mood; e.fatigue = fatigue; e.pain = pain; e.sleepHours = sleep; e.flow = flow; e.discomforts = known.filter(chosen.contains); e.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if existing == nil { context.insert(e) }; return context.commit(model, "C’est noté")
    }
}
