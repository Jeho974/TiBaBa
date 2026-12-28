import SwiftData
import SwiftUI
import TiBaBaCore

/// Saisie de la datation, partagée par l’accueil et les réglages.
struct DatingDraft: Equatable {
    var kind: Dating.Kind = .lastPeriod
    var date = (Day(.now) - 49).date()
    var cycle = 28
    var weeks = 12, days = 0
    var embryoAge = 5
    var babies = 1
    var convention: TermConvention = .french

    init() {}
    init(_ p: Pregnancy) {
        kind = p.dating.kind; babies = p.babies; convention = p.convention
        switch p.dating {
        case let .lastPeriod(d, c): date = d.date(); cycle = c
        case let .conception(d), let .dueDate(d): date = d.date()
        case let .ultrasound(d, w, j): date = d.date(); weeks = w; days = j
        case let .ivf(d, a): date = d.date(); embryoAge = a
        }
    }
    var pregnancy: Pregnancy {
        let d = Day(date)
        let dating: Dating = switch kind {
        case .lastPeriod: .lastPeriod(d, cycle: cycle)
        case .conception: .conception(d)
        case .dueDate: .dueDate(d)
        case .ultrasound: .ultrasound(d, weeks: weeks, days: days)
        case .ivf: .ivf(transfer: d, embryoAge: embryoAge)
        }
        return Pregnancy(dating: dating, convention: convention, babies: babies)
    }
}

struct DatingForm: View {
    @Binding var draft: DatingDraft
    let today: Day
    private var label: String { switch draft.kind { case .lastPeriod: "Premier jour des règles"; case .conception: "Date de conception"; case .dueDate: "Date prévue"; case .ultrasound: "Date de l’échographie"; case .ivf: "Date du transfert" } }
    private var range: ClosedRange<Date> { draft.kind == .dueDate ? (today - 21).date()...(today + 290).date(hour: 23) : (today - 300).date(hour: 0)...today.date(hour: 23, minute: 59) }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Flow {
                ForEach(Dating.Kind.allCases) { k in
                    Button { withAnimation(.snappy) { draft.kind = k; draft.date = switch k { case .dueDate: (today + 140).date(); case .lastPeriod: (today - 49).date(); case .conception: (today - 35).date(); case .ivf: (today - 21).date(); case .ultrasound: today.date() } } } label: {
                        Text(short(k)).font(.subheadline.weight(.semibold)).foregroundStyle(draft.kind == k ? .white : Tint.ink).padding(.horizontal, 16).frame(minHeight: 44).background(draft.kind == k ? Tint.roseFill : Tint.surface, in: .capsule)
                    }.buttonStyle(PressStyle()).accessibilityAddTraits(draft.kind == k ? .isSelected : [])
                }
            }
            VStack(spacing: 0) {
                DatePicker(label, selection: $draft.date, in: range, displayedComponents: .date).padding(.vertical, 10).accessibilityIdentifier("datingDate")
                if draft.kind == .lastPeriod { Divider(); Stepper("Cycle habituel : \(draft.cycle) jours", value: $draft.cycle, in: 21...45).padding(.vertical, 10) }
                if draft.kind == .ultrasound { Divider(); Stepper("Terme : \(draft.weeks) SA", value: $draft.weeks, in: 4...42).padding(.vertical, 10); Divider(); Stepper("et \(Format.plural(draft.days, "jour"))", value: $draft.days, in: 0...6).padding(.vertical, 10) }
                if draft.kind == .ivf { Divider(); Stepper("Embryon de \(Format.plural(draft.embryoAge, "jour"))", value: $draft.embryoAge, in: 0...7).padding(.vertical, 10) }
                Divider()
                HStack { Text("Grossesse"); Spacer(); Picker("Grossesse", selection: $draft.babies) { Text("Un bébé").tag(1); Text("Jumeaux").tag(2); Text("Triplés ou plus").tag(3) }.labelsHidden() }.frame(minHeight: 52)
            }.ink().padding(.horizontal, 18).padding(.vertical, 6).surface()
            if let e = draft.pregnancy.validate(on: today) { Label(e.message, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Tint.alert).accessibilityIdentifier("datingError") }
        }.sensoryFeedback(.selection, trigger: draft.kind)
    }
    private func short(_ k: Dating.Kind) -> String { switch k { case .lastPeriod: "Dernières règles"; case .conception: "Conception"; case .dueDate: "Terme connu"; case .ultrasound: "Échographie"; case .ivf: "FIV" } }
}

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var step = 0
    @State private var born = false
    @State private var draft = DatingDraft()
    @State private var mom = ""; @State private var partner = ""; @State private var baby = ""; @State private var sex = ""
    @State private var reunion = true
    @AppStorage(Pref.reminders) private var reminders = false
    @FocusState private var focus: Bool

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                if step > 0 { header }
                switch step {
                case 0: welcome
                case 1: dating
                case 2: reveal
                case 3: family
                default: finish
                }
            }
        }.animation(reduce ? nil : .smooth(duration: 0.5), value: step).sensoryFeedback(.impact(weight: .light), trigger: step)
            .sheet(isPresented: $born) { ChildEditor(child: nil) }
    }

    @ViewBuilder private var backdrop: some View {
        if step == 0 || step == 2 { ZStack { WombGlow(); Drift() }.ignoresSafeArea() } else { Tint.paper.ignoresSafeArea() }
    }
    private var header: some View {
        HStack {
            Button { step -= 1 } label: { Image(systemName: "chevron.left").font(.headline).frame(width: 44, height: 44).contentShape(.rect) }.accessibilityLabel("Retour")
            Spacer()
            HStack(spacing: 6) { ForEach(1..<5) { i in Capsule().fill(step == 2 ? Color.white.opacity(i <= step ? 1 : 0.35) : (i <= step ? Tint.rose : Tint.line)).frame(width: i == step ? 26 : 8, height: 8) } }.accessibilityElement().accessibilityLabel("Étape \(step) sur 4")
            Spacer(); Color.clear.frame(width: 44, height: 44)
        }.foregroundStyle(step == 2 ? .white : Tint.ink).padding(.horizontal, 12)
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) { Image("Logo").resizable().scaledToFit().frame(height: 44); Text("TiBaBa").font(.display(.title, .semibold)) }.foregroundStyle(.white).padding(.top, 24).accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Floating { BabyImage(week: 32) }.frame(maxHeight: 400).padding(.horizontal, 24)
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Text("Neuf mois,\nune rencontre").font(.system(size: 40, weight: .medium, design: .serif)).multilineTextAlignment(.center).minimumScaleFactor(0.7)
                Text("Suivez votre bébé semaine après semaine. Tout reste sur votre iPhone.").font(.body).multilineTextAlignment(.center).opacity(0.92)
                Button("Commencer") { step = 1 }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x8E3A5C))).padding(.top, 10).accessibilityIdentifier("start")
                Button("Bébé est déjà né") { born = true }.font(.headline).frame(minHeight: 44).accessibilityIdentifier("alreadyBorn")
            }.foregroundStyle(.white).padding(.horizontal, 28).padding(.bottom, 24)
        }
    }
    private var dating: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Où en êtes-vous ?").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("Choisissez l’information dont vous êtes la plus sûre. Vous pourrez la corriger après l’échographie.").inkSoft()
                DatingForm(draft: $draft, today: model.today)
            }.padding(24)
        }.safeAreaInset(edge: .bottom) { Button("Découvrir mon terme") { step = 2 }.buttonStyle(MainButtonStyle()).disabled(draft.pregnancy.validate(on: model.today) != nil).padding(.horizontal, 24).padding(.vertical, 12).background(Tint.paper).accessibilityIdentifier("next1") }
    }
    private var reveal: some View {
        let p = draft.pregnancy, s = p.status(on: model.today)
        return VStack(spacing: 14) {
            Spacer(minLength: 0)
            Floating { BabyImage(week: s.weeks) }.frame(maxHeight: 340).padding(.horizontal, 40)
            Text("Vous êtes à").font(.title3).opacity(0.9)
            Text(s.amenorrhea).font(.system(size: 50, weight: .medium, design: .serif)).minimumScaleFactor(0.6).lineLimit(1).accessibilityLabel("\(s.weeks) semaines d’aménorrhée et \(s.days) jours")
            Text("La rencontre est prévue vers le\n\(p.dueDate.formatted())").font(.display(.title3)).multilineTextAlignment(.center)
            Text("SA : semaines d’aménorrhée, comptées depuis le début des dernières règles. C’est l’unité utilisée par votre sage-femme.").font(.footnote).multilineTextAlignment(.center).opacity(0.88).padding(.top, 4)
            Spacer(minLength: 0)
            Button("Continuer") { step = 3 }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x8E3A5C))).accessibilityIdentifier("next2")
        }.foregroundStyle(.white).padding(.horizontal, 28).padding(.bottom, 24)
    }
    private var family: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Faisons connaissance").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("Tout est facultatif et modifiable plus tard.").inkSoft()
                VStack(spacing: 0) {
                    field("Votre prénom ou surnom", $mom, "mom"); Divider(); field("Prénom du deuxième parent", $partner, "partner"); Divider(); field("Prénom ou surnom du bébé", $baby, "baby")
                }.padding(.horizontal, 18).surface()
                VStack(alignment: .leading, spacing: 10) {
                    Text("Bébé est").font(.headline).ink()
                    HStack(spacing: 8) { ForEach([("", "Une surprise"), ("f", "Une fille"), ("m", "Un garçon")], id: \.0) { v, t in
                        Button { sex = v } label: { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(sex == v ? .white : Tint.ink).frame(maxWidth: .infinity, minHeight: 48).background(sex == v ? Tint.roseFill : Tint.surface, in: .rect(cornerRadius: 16, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityAddTraits(sex == v ? .isSelected : [])
                    } }
                }
                Toggle(isOn: $reunion) { VStack(alignment: .leading, spacing: 3) { Text("Je vis à La Réunion").font(.headline).ink(); Text("Adapte les démarches (CGSS) et la prévention contre les moustiques.").font(.footnote).inkSoft() } }.padding(18).surface()
            }.padding(24)
        }.scrollDismissesKeyboard(.interactively).safeAreaInset(edge: .bottom) { Button("Continuer") { focus = false; step = 4 }.buttonStyle(MainButtonStyle()).padding(.horizontal, 24).padding(.vertical, 12).background(Tint.paper).accessibilityIdentifier("next3") }
    }
    private func field(_ t: String, _ b: Binding<String>, _ id: String) -> some View { TextField(t, text: b).textInputAutocapitalization(.words).autocorrectionDisabled().focused($focus).frame(minHeight: 54).accessibilityIdentifier(id) }

    private var finish: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Dernière étape").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
            Toggle(isOn: Binding(get: { reminders }, set: { on in if on { Task { reminders = await Reminders.requestAccess() } } else { reminders = false } })) {
                VStack(alignment: .leading, spacing: 3) { Text("Me prévenir").font(.headline).ink(); Text("Rendez-vous et nouvelle semaine. Les messages restent discrets.").font(.footnote).inkSoft() }
            }.padding(18).surface()
            VStack(alignment: .leading, spacing: 16) {
                promise("lock", "Vos données restent sur cet iPhone", "Aucun compte, aucune publicité, aucun suivi.")
                promise("stethoscope", "TiBaBa informe, sans remplacer un soignant", "Au moindre doute, appelez votre maternité ou le 15.")
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading).surface(fill: Tint.sunken)
            Spacer()
            Button("Entrer dans TiBaBa") { create() }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("finish")
        }.padding(24)
    }
    private func promise(_ icon: String, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 14) { Image(systemName: icon).font(.title3).foregroundStyle(Tint.rose).frame(width: 28); VStack(alignment: .leading, spacing: 3) { Text(t).font(.subheadline.weight(.semibold)).ink(); Text(d).font(.footnote).inkSoft() } }.accessibilityElement(children: .combine)
    }
    private func create() {
        let p = Profile(); p.parentName = mom.trimmingCharacters(in: .whitespaces); p.partnerName = partner.trimmingCharacters(in: .whitespaces); p.babyName = baby.trimmingCharacters(in: .whitespaces); p.babySex = sex; p.inReunion = reunion; p.pregnancy = draft.pregnancy
        context.insert(p)
        do { try context.save(); try Database.seedChecklists(context); model.publish(context) } catch { context.delete(p); model.say("Enregistrement impossible. Réessayez.") }
    }
}

/// Flottement lent, comme dans le liquide amniotique.
struct Floating<C: View>: View {
    @ViewBuilder var content: C
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        content.offset(y: up ? -9 : 7).rotationEffect(.degrees(up ? 1.6 : -1.4)).scaleEffect(up ? 1.012 : 0.996)
            .onAppear { if !reduce { withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) { up = true } } }
    }
}
