import SwiftData
import SwiftUI
import TiBaBaCore

struct VaccinesView: View { var body: some View { CareScreen(title: "Vaccins et examens") { VaccinesContent(child: $0).id($0.uid) } } }

private struct DoseTarget: Identifiable { let key: String, title: String; var id: String { key } }

private struct VaccinesContent: View {
    enum Page: String, CaseIterable { case vaccines = "Vaccins", exams = "Examens", special = "Particuliers" }
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @AppStorage(Pref.careReminders) private var reminders = false
    let child: Child
    @Query private var doses: [VaccineDose]
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @State private var page = Page.vaccines
    @State private var target: DoseTarget?
    @State private var booking: EditorTarget?
    @State private var info: Vaccine?
    init(child: Child) { self.child = child; let uid = child.uid; _doses = Query(filter: #Predicate { $0.child == uid }, sort: \.date) }
    private var done: [String: VaccineDose] { Dictionary(doses.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a }) }

    var body: some View {
        let noted = done, next = VaccineCalendar.next(birth: child.birth, on: model.today)
        VStack(alignment: .leading, spacing: 8) {
            Text(child.age(on: model.today)?.text ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.sage)
            Text(next.map { "Prochaine étape : \(VaccineCalendar.ageTitle($0))" } ?? "Prochaines étapes avec votre médecin").font(.display(.title)).ink().accessibilityAddTraits(.isHeader)
            if let next { Text("À partir du \(VaccineCalendar.date(next, birth: child.birth).formatted())").inkSoft() }
            if let a = appointments.first(where: { !$0.done && $0.date >= model.now && $0.kind == .prevention }) { Label("\(a.title), le \(a.date.day.formatted(.dayMonth)) à \(a.date.timeText)", systemImage: "calendar").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.sage).padding(.top, 4) }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Tint.sageSoft, in: .rect(cornerRadius: 30, style: .continuous))
        Picker("Affichage", selection: $page.animation(.snappy)) { ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("vaccinePage")
        switch page {
        case .vaccines:
            VStack(alignment: .leading, spacing: 0) { ForEach(VaccineCalendar.months, id: \.self) { m in step(m, noted, current: m == next) } }
            Notice(text: "Schéma général, pour un enfant dont la vaccination commence à l’heure. Un retard ou une situation particulière ? Votre médecin, votre sage-femme ou la PMI adapte le calendrier : TiBaBa ne calcule pas de rattrapage.")
        case .exams: exams(noted)
        case .special:
            Text("Ces vaccins dépendent de l’âge, de la santé, de la saison ou du lieu de vie. Parlez-en au médecin ou à la PMI.").inkSoft()
            ForEach(VaccineCalendar.vaccines.filter { $0.months.isEmpty }) { v in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) { Text(v.name).font(.display(.title3, .semibold)).ink(); Spacer(); check(v.id + "-1", v.name, noted) }
                    Text(v.protects).font(.subheadline).inkSoft(); Text(v.note).font(.subheadline).ink().lineSpacing(3); SourceLink(id: v.ref)
                }.padding(18).surface()
            }
        }
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(get: { reminders }, set: { on in if on { Task { reminders = await Reminders.requestAccess(); if !reminders { model.say("Autorisez les notifications dans les réglages de l’iPhone") }; model.publish(context) } } else { reminders = false; model.publish(context) } })) { VStack(alignment: .leading, spacing: 2) { Text("Me prévenir une semaine avant").font(.headline).ink(); Text("Message neutre, sans détail médical.").font(.subheadline).inkSoft() } }.tint(Tint.roseFill).accessibilityIdentifier("careReminders")
            ShareLink(item: VaccineCalendar.exportText(name: child.name, birth: child.birth, done: noted.mapValues { (date: $0.date.day, note: $0.note) })) { Label("Exporter le relevé", systemImage: "square.and.arrow.up") }.buttonStyle(SoftButtonStyle(fill: Tint.sageSoft, text: Tint.sage))
        }.padding(18).surface()
        VStack(alignment: .leading, spacing: 4) { Text(VaccineCalendar.edition).font(.footnote).inkSoft(); SourceLink(id: "vaccins26"); SourceLink(id: "examensenfant") }
        Color.clear.frame(height: 0).sheet(item: $target) { DoseEditor(child: child, key: $0.key, title: $0.title, target: noted[$0.key]) }.sheet(item: $booking) { AppointmentEditor(target: $0) }.sheet(item: $info) { VaccineInfo(vaccine: $0) }
    }

    private func step(_ m: Int, _ noted: [String: VaccineDose], current: Bool) -> some View {
        let due = VaccineCalendar.due(month: m), all = due.allSatisfy { noted[$0.id] != nil }, date = VaccineCalendar.date(m, birth: child.birth)
        return HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) { Image(systemName: all ? "checkmark" : "syringe").font(.footnote.weight(.semibold)).foregroundStyle(current || all ? .white : Tint.sage).frame(width: 36, height: 36).background(current || all ? Color(hex: 0x476B51) : Tint.sageSoft, in: .circle); Rectangle().fill(Tint.sageSoft).frame(width: 3).frame(maxHeight: .infinity) }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) { Text(VaccineCalendar.ageTitle(m).capitalizedFirst).font(.display(.title2)).ink().accessibilityAddTraits(.isHeader); Text("\(date > model.today ? "Dès le" : "Depuis le") \(date.formatted())").font(.subheadline).inkSoft().fixedSize(horizontal: false, vertical: true) }
                ForEach(due) { d in if let v = VaccineCalendar.vaccine(d.vaccine) {
                    HStack(alignment: .top, spacing: 8) {
                        Button { info = v } label: { VStack(alignment: .leading, spacing: 3) { Text(v.name + (v.months.count > 1 ? ", dose \(d.dose)" : "")).font(.headline).ink(); Text(v.kind.title + (noted[d.id].map { " · fait le \($0.date.day.formatted(.short))" } ?? "")).font(.footnote.weight(.semibold)).foregroundStyle(v.kind == .required ? Tint.rose : Tint.sage) }.multilineTextAlignment(.leading).frame(minHeight: 44) }.buttonStyle(PressStyle()).accessibilityHint("Voir ce que protège ce vaccin")
                        Spacer(minLength: 0); check(d.id, v.name, noted)
                    }
                } }
                if !all { Button { booking = .titled(max(date, model.today).date(hour: 9), "Vaccins, \(VaccineCalendar.ageTitle(m))", .prevention) } label: { Label("Prévoir un rendez-vous", systemImage: "calendar.badge.plus") }.buttonStyle(SoftButtonStyle(fill: Tint.sageSoft, text: Tint.sage)) }
            }.padding(.bottom, 26)
        }.fixedSize(horizontal: false, vertical: true)
    }
    private func check(_ key: String, _ title: String, _ noted: [String: VaccineDose]) -> some View {
        let on = noted[key] != nil
        return Button { target = .init(key: key, title: title) } label: { Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? Tint.sage : Tint.inkSoft).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(PressStyle()).accessibilityLabel(on ? "\(title), noté. Modifier" : "Noter \(title) comme fait").accessibilityIdentifier("dose-" + key)
    }
    @ViewBuilder private func exams(_ noted: [String: VaccineDose]) -> some View {
        Text("Vingt examens suivent la croissance et le développement jusqu’à 16 ans.").inkSoft()
        VStack(spacing: 0) { ForEach(VaccineCalendar.exams) { e in
            let from = child.birth + e.fromDay, to = child.birth + e.toDay, now = (from...to).contains(model.today), key = "exam:" + e.id
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.title).font(.headline).ink(); Text("\(e.window) · vers le \(from.formatted(.short))").font(.footnote.weight(.semibold)).foregroundStyle(now ? Tint.rose : Tint.inkSoft); Text(e.detail).font(.subheadline).inkSoft()
                    if let d = noted[key] { Text("Fait le \(d.date.day.formatted())").font(.footnote.weight(.semibold)).foregroundStyle(Tint.sage) } else if now { Button { booking = .titled(model.today.date(hour: 9), e.title, .consultation) } label: { Label("Prévoir un rendez-vous", systemImage: "calendar.badge.plus") }.buttonStyle(SoftButtonStyle()) }
                }
                Spacer(minLength: 0); check(key, e.title, noted)
            }.padding(.vertical, 12).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }
        } }
    }
}
private struct VaccineInfo: View {
    let vaccine: Vaccine
    var body: some View { ScrollView { VStack(alignment: .leading, spacing: 14) { Tag(text: vaccine.kind.title, fill: Tint.sageSoft, color: Tint.sage); Text(vaccine.name).font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); Text("Protège contre").font(.subheadline.weight(.semibold)).inkSoft(); Text(vaccine.protects).font(.title3).ink(); Text(vaccine.note).ink().lineSpacing(4); if !vaccine.months.isEmpty { Text("Âges : " + vaccine.months.map(VaccineCalendar.ageTitle).joined(separator: ", ")).inkSoft() }; SourceLink(id: vaccine.ref) }.padding(26).frame(maxWidth: .infinity, alignment: .leading) }.paper().presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
}
private struct DoseEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    let child: Child, key: String, title: String, target: VaccineDose?
    @State private var date: Date
    @State private var note: String
    init(child: Child, key: String, title: String, target: VaccineDose?) { self.child = child; self.key = key; self.title = title; self.target = target; _date = State(initialValue: target?.date ?? AppModel.current?.now ?? .now); _note = State(initialValue: target?.note ?? "") }
    var body: some View {
        CareSheet(title: title, save: save, delete: target.map { t in { context.delete(t); context.commit(model, "Retiré du suivi") } }) {
            Section { DatePicker("Fait le", selection: $date, in: min(date, child.birth.date(hour: 0))...max(model.now, date), displayedComponents: .date) } footer: { Text("Le carnet de santé reste la référence : vérifiez que l’acte y est inscrit.") }
            Section { CareNote(text: $note) }
        }
    }
    private func save() -> Bool {
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let target { target.date = date; target.note = n } else { context.insert(VaccineDose(child: child.uid, key: key, date: date, note: n)) }
        return context.commit(model, "Noté comme fait")
    }
}
