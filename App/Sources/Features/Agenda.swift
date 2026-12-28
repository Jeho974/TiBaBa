import SwiftData
import SwiftUI
import TiBaBaCore

struct AgendaView: View {
    enum Mode: String, CaseIterable { case month = "Mois", week = "Semaine", path = "Parcours" }
    @Environment(AppModel.self) private var model
    @Environment(\.lifeLine) private var life
    let profile: Profile, pregnancy: Pregnancy
    /// Ouvert depuis les outils après la naissance : la pile de navigation existe déjà.
    var embedded = false
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @State private var mode: Mode = .month
    @State private var selected: Day?
    @State private var month: Day?
    @State private var editor: EditorTarget?
    @State private var step: CareStep?

    private var day: Day { selected ?? model.today }
    private var steps: [CareStep] { CarePlan.steps(for: pregnancy, reunion: profile.inReunion) }

    var body: some View {
        if embedded { agenda.navigationBarTitleDisplayMode(.inline) } else { NavigationStack { agenda } }
    }
    private var modes: [Mode] { embedded ? [.month, .week] : Mode.allCases }
    private var agenda: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Picker("Affichage", selection: $mode.animation(.snappy)) { ForEach(modes, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("agendaMode")
                    switch mode {
                    case .month: MonthGrid(month: month ?? model.today, today: model.today, selected: day, pregnancy: pregnancy, appointments: appointments, move: { n in withAnimation(.snappy) { let m = (month ?? model.today).adding(months: n); month = m; let c = m.components; selected = Day(c.year, c.month, 1) } }, pick: { d in withAnimation(.snappy) { selected = d } }); dayList; if !embedded { soon }
                    case .week: week
                    case .path: CarePath(steps: steps, today: model.today, pregnancy: pregnancy, appointments: appointments) { step = $0 }
                    }
                }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 30)
            }
            .paper().navigationTitle("Agenda")
            .toolbar { ToolbarItem(placement: .primaryAction) { Button { editor = .new(day.date(hour: 9), nil) } label: { Image(systemName: "plus") }.accessibilityLabel("Ajouter un rendez-vous").accessibilityIdentifier("addAppointment") } }
            .sheet(item: $editor) { AppointmentEditor(target: $0) }
            .sheet(item: $step) { s in StepSheet(step: s, pregnancy: pregnancy, booked: appointments.first { $0.stepID == s.id }) { next in step = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { editor = next } } }
    }

    private var dayList: some View {
        let list = appointments.filter { $0.date.day == day }, s = life.pregnancy(on: day)?.status(on: day)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(day.formatted(.full).capitalizedFirst).font(.display(.title2)).ink().accessibilityAddTraits(.isHeader)
                if let s { if s.elapsed >= 0, s.elapsed <= 301 { Text("\(s.amenorrhea) · \(s.monthLabel)").font(.subheadline).inkSoft() } } else { Text(life.label(day)).font(.subheadline).inkSoft() }
            }
            if !embedded, day == pregnancy.dueDate { Label("Date prévue d’accouchement", systemImage: "heart.fill").font(.headline).foregroundStyle(Tint.rose).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Tint.blush, in: .rect(cornerRadius: 20, style: .continuous)) }
            if list.isEmpty {
                Button { editor = .new(day.date(hour: 9), nil) } label: { Label("Ajouter un rendez-vous ce jour", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose).frame(maxWidth: .infinity, minHeight: 52).background(Tint.sunken, in: .rect(cornerRadius: 18, style: .continuous)) }.buttonStyle(PressStyle())
            }
            ForEach(list) { a in AppointmentRow(item: a) { editor = .edit(a) } }
        }
    }
    @ViewBuilder private var soon: some View {
        let now = steps.filter { s in s.phase(on: model.today) == .current && !appointments.contains { $0.stepID == s.id } }.prefix(3)
        if !now.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("C’est le moment", action: ("Parcours", { mode = .path }))
                VStack(spacing: 0) {
                    ForEach(Array(now.enumerated()), id: \.element.id) { i, s in
                        if i > 0 { Divider().padding(.leading, 44) }
                        Button { step = s } label: { HStack(spacing: 14) { Image(systemName: s.category.icon).foregroundStyle(s.category.color).frame(width: 30); VStack(alignment: .leading, spacing: 2) { Text(s.title).font(.subheadline.weight(.semibold)).ink(); Text("Jusqu’au \(s.window.upperBound.formatted(.dayMonth))").font(.caption).inkSoft() }.multilineTextAlignment(.leading); Spacer(); Image(systemName: "chevron.right").imageScale(.small).inkSoft() }.padding(.vertical, 13) }.buttonStyle(PressStyle())
                    }
                }.padding(.horizontal, 16).surface()
            }
        }
    }

    private var week: some View {
        let monday = day - (day.isoWeekday - 1)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { withAnimation(.snappy) { selected = monday - 7 } } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Semaine précédente")
                Spacer()
                VStack(spacing: 2) { Text("\(monday.formatted(.dayMonth)) au \((monday + 6).formatted(.dayMonth))").font(.display(.headline)).ink(); Text(pregnancy.status(on: monday).amenorrhea).font(.caption).inkSoft() }
                Spacer()
                Button { withAnimation(.snappy) { selected = monday + 7 } } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Semaine suivante")
            }.foregroundStyle(Tint.rose).padding(.bottom, 10)
            ForEach(0..<7, id: \.self) { i in
                let d = monday + i, list = appointments.filter { $0.date.day == d }
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 2) {
                        Text(["LUN", "MAR", "MER", "JEU", "VEN", "SAM", "DIM"][i]).font(.caption2.weight(.semibold)).foregroundStyle(d == model.today ? .white.opacity(0.9) : Tint.inkSoft)
                        Text("\(d.components.day)").font(.system(.title2, design: .serif, weight: .medium)).foregroundStyle(d == model.today ? .white : Tint.ink)
                    }.frame(width: 54, height: 62).background(d == model.today ? Tint.roseFill : .clear, in: .rect(cornerRadius: 18, style: .continuous)).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityElement(children: .ignore).accessibilityLabel(d.formatted(.full))
                    VStack(spacing: 8) {
                        if list.isEmpty { Button { editor = .new(d.date(hour: 9), nil) } label: { Text("Libre").font(.subheadline).inkSoft().frame(maxWidth: .infinity, minHeight: 60, alignment: .leading) }.buttonStyle(PressStyle()).accessibilityLabel("Ajouter un rendez-vous le \(d.formatted(.dayMonth))") }
                        ForEach(list) { a in AppointmentRow(item: a) { editor = .edit(a) } }
                    }
                }.padding(.vertical, 8)
                if i < 6 { Rectangle().fill(Tint.line).frame(height: 1).padding(.leading, 70) }
            }
        }
    }
}

struct AppointmentRow: View {
    let item: Appointment; let tap: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 0) {
            Button(action: tap) {
                HStack(spacing: 14) {
                    Image(systemName: item.kind.icon).font(.title3).foregroundStyle(item.kind.color).frame(width: 46, height: 46).background(item.kind.fill, in: .rect(cornerRadius: 15, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.headline).ink().strikethrough(item.done, color: Tint.inkSoft)
                        Text([item.date.timeText, item.place].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).inkSoft()
                        if !item.attachments.isEmpty { Label(Format.plural(item.attachments.count, "document"), systemImage: "paperclip").font(.caption).inkSoft() }
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.padding(.leading, 14).padding(.vertical, 14)
            }.buttonStyle(PressStyle())
            Button { withAnimation(.snappy) { item.done.toggle() }; context.commit(model); model.publish(context) } label: { Image(systemName: item.done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(item.done ? Tint.sage : Tint.inkSoft).frame(width: 56, height: 56).contentTransition(.symbolEffect(.replace)) }
                .buttonStyle(.plain).accessibilityLabel(item.done ? "Marquer à faire" : "Marquer comme fait").sensoryFeedback(.success, trigger: item.done)
        }.surface(22).opacity(item.done ? 0.75 : 1)
    }
}

/// Mois avec le terme en SA devant chaque semaine.
private struct MonthGrid: View {
    @Environment(\.lifeLine) private var life
    let month: Day, today: Day, selected: Day, pregnancy: Pregnancy, appointments: [Appointment], move: (Int) -> Void, pick: (Day) -> Void
    var body: some View {
        let c = month.components, first = Day(c.year, c.month, 1), start = first - (first.isoWeekday - 1), rows = (first.isoWeekday - 1 + Day.daysIn(month: c.month, year: c.year) + 6) / 7
        let marks = Dictionary(grouping: appointments, by: { $0.date.day })
        VStack(spacing: 8) {
            HStack {
                Text(first.formatted(.monthYear).capitalizedFirst).font(.display(.title)).ink().contentTransition(.opacity)
                Spacer()
                Button { move(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Mois précédent").accessibilityIdentifier("prevMonth")
                Button { move(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Mois suivant").accessibilityIdentifier("nextMonth")
            }.foregroundStyle(Tint.rose).font(.headline)
            Grid(horizontalSpacing: 0, verticalSpacing: 4) {
                GridRow { Text("SA").foregroundStyle(Tint.mauve); ForEach(["L", "M", "M", "J", "V", "S", "D"].indices, id: \.self) { Text(["L", "M", "M", "J", "V", "S", "D"][$0]).frame(maxWidth: .infinity) } }.font(.caption.weight(.semibold)).inkSoft().accessibilityHidden(true)
                ForEach(0..<rows, id: \.self) { r in
                    GridRow {
                        let w = (life.pregnancy(on: start + r * 7) ?? pregnancy).status(on: start + r * 7), show = (0...301).contains(w.elapsed) && life.pregnancy(on: start + r * 7) != nil
                        Text(show ? "\(w.weeks)" : "").font(.caption.weight(.semibold)).foregroundStyle(Tint.mauve).frame(width: 30, height: 30).background(show ? Tint.lilac : .clear, in: .circle).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityHidden(true)
                        ForEach(0..<7, id: \.self) { i in cell(start + r * 7 + i, inMonth: (start + r * 7 + i).components.month == c.month, marks: marks) }
                    }
                }
            }
        }
        .contentShape(.rect).gesture(DragGesture(minimumDistance: 30).onEnded { g in if abs(g.translation.width) > abs(g.translation.height) * 1.5 { move(g.translation.width < 0 ? 1 : -1) } })
        .sensoryFeedback(.selection, trigger: selected)
    }
    private func cell(_ d: Day, inMonth: Bool, marks: [Day: [Appointment]]) -> some View {
        let list = marks[d] ?? [], on = d == selected, due = d == pregnancy.dueDate && life.current != nil
        return Button { pick(d) } label: {
            VStack(spacing: 3) {
                ZStack {
                    if due { Image(systemName: "heart.fill").font(.system(size: 36)).foregroundStyle(on ? Tint.roseFill : Tint.blush) }
                    else if on { Circle().fill(Tint.roseFill).frame(width: 38, height: 38) }
                    else if d == today { Circle().stroke(Tint.rose, lineWidth: 2).frame(width: 38, height: 38) }
                    Text("\(d.components.day)").font(.system(.body, design: .rounded, weight: on || d == today ? .bold : .regular)).foregroundStyle(on ? .white : d == today ? Tint.rose : Tint.ink)
                }.frame(height: 40)
                HStack(spacing: 3) { ForEach(list.prefix(3)) { a in Circle().fill(a.kind.color).frame(width: 5, height: 5) } }.frame(height: 6)
            }.frame(maxWidth: .infinity, minHeight: 50).opacity(inMonth ? 1 : 0.32).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityLabel(d.formatted(.full) + (due ? ", date prévue d’accouchement" : "") + (list.isEmpty ? "" : ", " + Format.plural(list.count, "rendez-vous", "rendez-vous"))).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Frise des étapes du suivi médical et administratif.
private struct CarePath: View {
    let steps: [CareStep], today: Day, pregnancy: Pregnancy, appointments: [Appointment], open: (CareStep) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Votre suivi, étape par étape").font(.display(.title2)).ink().accessibilityAddTraits(.isHeader)
            Text("Fenêtres calculées à partir de votre terme. Votre soignant peut les adapter.").font(.subheadline).inkSoft().padding(.top, 4).padding(.bottom, 20)
            ForEach(Array(steps.enumerated()), id: \.element.id) { i, s in
                let phase = s.phase(on: today), booked = appointments.first { $0.stepID == s.id }
                Button { open(s) } label: {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 0) {
                            Rectangle().fill(i == 0 ? .clear : phase == .upcoming ? Tint.line : Tint.rose.opacity(0.5)).frame(width: 3, height: 12)
                            Image(systemName: booked?.done == true ? "checkmark" : s.category.icon).font(.footnote.weight(.semibold)).foregroundStyle(phase == .current ? .white : s.category.color).frame(width: 38, height: 38).background(phase == .current ? Tint.roseFill : s.category.fill, in: .circle)
                            Rectangle().fill(i == steps.count - 1 ? .clear : phase == .past ? Tint.rose.opacity(0.5) : Tint.line).frame(width: 3).frame(maxHeight: .infinity)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(range(s)).font(.caption.weight(.semibold)).foregroundStyle(phase == .current ? Tint.rose : Tint.inkSoft)
                            Text(s.title).font(.display(.title3)).ink()
                            Text(s.summary).font(.subheadline).inkSoft()
                            HStack(spacing: 6) {
                                if let b = booked { Tag(text: b.done ? "Fait" : "Prévu le \(b.date.day.formatted(.dayMonth))", icon: b.done ? "checkmark" : "calendar", fill: Tint.sageSoft, color: Tint.sage) } else if phase == .current { Tag(text: "En ce moment") }
                                if s.conditional { Tag(text: "Selon votre situation", fill: Tint.sand, color: Tint.clay) }
                            }.padding(.top, 2)
                        }.multilineTextAlignment(.leading).padding(.top, 10).padding(.bottom, 26).opacity(phase == .past && booked == nil ? 0.86 : 1)
                        Spacer(minLength: 0)
                    }.fixedSize(horizontal: false, vertical: true)
                }.buttonStyle(PressStyle()).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
            }
        }
    }
    private func range(_ s: CareStep) -> String {
        let a = s.window.lowerBound, b = s.window.upperBound
        return a == b ? a.formatted(.dayMonth) : "Du \(a.formatted(.dayMonth)) au \(b.formatted(.dayMonth))"
    }
}

private struct StepSheet: View {
    let step: CareStep, pregnancy: Pregnancy, booked: Appointment?, edit: (EditorTarget) -> Void
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Tag(text: step.category.title, icon: step.category.icon, fill: step.category.fill, color: step.category.color)
                Text(step.title).font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Entre le \(step.window.lowerBound.formatted()) et le \(step.window.upperBound.formatted())").font(.headline).foregroundStyle(Tint.rose)
                    Text("Soit de \(pregnancy.status(on: step.window.lowerBound).amenorrhea) à \(pregnancy.status(on: step.window.upperBound).amenorrhea)").font(.subheadline).inkSoft()
                }
                Text(step.detail).ink().lineSpacing(5)
                if step.conditional { Notice(text: "Cette étape dépend de votre situation. Votre médecin ou sage-femme vous dira si elle vous concerne.") }
                SourceLink(id: step.reference)
                Button(booked == nil ? "Ajouter à mon agenda" : "Voir mon rendez-vous") {
                    if let booked { edit(.edit(booked)) } else { edit(.new(max(step.window.lowerBound, model.today).date(hour: 9), step)) }
                }.buttonStyle(MainButtonStyle())
            }.padding(24).padding(.top, 10)
        }.paper().presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
}
