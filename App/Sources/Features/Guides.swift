import SwiftData
import SwiftUI
import TiBaBaCore

struct NutritionView: View {
    @Query(filter: #Predicate<SavedItem> { $0.kind == "food" }) private var saved: [SavedItem]
    @State private var onlySaved = false
    @State private var search = ""
    @State private var level: Food.Level?
    @State private var open: String?
    private var results: [Food] { (search.isEmpty ? Library.foods : Library.searchFoods(search)).filter { f in (level == nil || f.level == level) && (!onlySaved || saved.contains { $0.key == f.id }) } }
    private var groups: [(String, [Food])] { search.isEmpty ? Dictionary(grouping: results, by: \.group).sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }.map { ($0.key, $0.value) } : [("Résultats", results)] }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                HStack { VStack(alignment: .leading, spacing: 6) { Text("Puis-je en manger ?").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader); Text("Cherchez un aliment, un plat ou une boisson.").inkSoft() }; Spacer(minLength: 0); Image("tool-assiette").resizable().scaledToFit().frame(width: 124).accessibilityHidden(true) }
                HStack(spacing: 8) { ForEach(Food.Level.allCases) { l in
                    Button { withAnimation(.snappy) { level = level == l ? nil : l } } label: { VStack(spacing: 6) { Image(systemName: l.icon).font(.headline).foregroundStyle(level == l ? l.color : .white).frame(width: 34, height: 34).background(level == l ? Tint.surface : l.color, in: .circle); Text(l.short).font(.footnote.weight(.semibold)).foregroundStyle(l.color) }.frame(maxWidth: .infinity).padding(.vertical, 12).background(l.fill, in: .rect(cornerRadius: 20, style: .continuous)).overlay { if level == l { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(l.color, lineWidth: 2) } } }.buttonStyle(PressStyle()).accessibilityLabel(l.title).accessibilityAddTraits(level == l ? .isSelected : [])
                } }.sensoryFeedback(.selection, trigger: level)
                if !saved.isEmpty || onlySaved { Toggle(isOn: $onlySaved.animation(.snappy)) { Label("Mes favoris seulement", systemImage: "bookmark").font(.subheadline.weight(.semibold)).ink() }.tint(Tint.roseFill).frame(minHeight: 44) }
                if results.isEmpty { EmptyState(art: "tool-assiette", title: onlySaved ? "Pas de favori ici" : "Aliment non répertorié", text: "Demandez à votre sage-femme, à votre médecin ou à votre pharmacien. Dans le doute, choisissez bien cuit et bien lavé.") }
                ForEach(groups, id: \.0) { g, list in
                    if !list.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g).font(.display(.title2)).ink().padding(.bottom, 6).accessibilityAddTraits(.isHeader)
                            ForEach(list) { f in row(f) }
                        }
                    }
                }
                Notice(text: "Ces repères sont généraux. Diabète, allergie ou régime particulier : suivez les conseils de votre soignant.")
            }.padding(20)
        }.paper().navigationTitle("Alimentation").navigationBarTitleDisplayMode(.inline).searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Camembert, sushi, café…")
    }
    private func row(_ f: Food) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.snappy) { open = open == f.id ? nil : f.id } } label: {
                HStack(spacing: 12) { Circle().fill(f.level.color).frame(width: 10, height: 10); Text(f.name).font(.headline.weight(.medium)).ink().multilineTextAlignment(.leading); Spacer(); Text(f.level.short).font(.subheadline.weight(.semibold)).foregroundStyle(f.level.color); Image(systemName: "chevron.down").imageScale(.small).inkSoft().rotationEffect(.degrees(open == f.id ? 180 : 0)) }.frame(minHeight: 50).contentShape(.rect)
            }.buttonStyle(.plain).accessibilityHint("Afficher l’explication")
            if open == f.id { VStack(alignment: .leading, spacing: 4) { Text(f.advice).ink().lineSpacing(4); HStack { SourceLink(id: f.ref); Spacer(minLength: 0); SaveButton(kind: "food", key: f.id) } }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(f.level.fill, in: .rect(cornerRadius: 18, style: .continuous)).padding(.bottom, 10).transition(.opacity.combined(with: .move(edge: .top))) }
            Rectangle().fill(Tint.line).frame(height: 1)
        }.clipped()
    }
}

struct WellbeingView: View {
    @Query(filter: #Predicate<SavedItem> { $0.kind == "article" }) private var saved: [SavedItem]
    @State private var search = ""
    private var sections: [(String, [Article])] { var o: [String] = [], d: [String: [Article]] = [:]; for a in search.isEmpty ? Library.articles : Library.searchArticles(search) { if d[a.section] == nil { o.append(a.section) }; d[a.section, default: []].append(a) }; let mine = search.isEmpty ? Library.articles.filter { a in saved.contains { $0.key == a.id } } : []; return (mine.isEmpty ? [] : [("Mes favoris", mine)]) + o.map { ($0, d[$0]!) } }
    private func fill(_ s: String) -> (Color, Color) { switch s { case "Prévention": (Tint.sageSoft, Tint.sage); case "Bien-être": (Tint.lilac, Tint.mauve); case "Inconforts": (Tint.sand, Tint.clay); default: (Tint.blush, Tint.rose) } }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if search.isEmpty { ZStack(alignment: .bottomLeading) { Image("tool-lotus").resizable().scaledToFit().frame(height: 190).frame(maxWidth: .infinity, alignment: .trailing); Text("Prendre soin\nde vous").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader) } }
                if sections.isEmpty { EmptyState(art: "tool-lotus", title: "Rien sur ce sujet", text: "Essayez un mot plus simple, ou notez la question pour votre prochain rendez-vous.") }
                ForEach(sections, id: \.0) { s, list in
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(s)
                        ScrollView(.horizontal) { HStack(alignment: .top, spacing: 12) { ForEach(list) { a in
                            NavigationLink(value: ToolRoute.article(a)) { VStack(alignment: .leading, spacing: 10) { Image(systemName: a.icon).font(.title2).foregroundStyle(fill(s).1); Spacer(minLength: 14); Text(a.title).font(.display(.title3, .semibold)).ink(); Text(a.summary).font(.footnote).inkSoft().lineLimit(4) }.multilineTextAlignment(.leading).padding(18).frame(width: 208, alignment: .leading).frame(minHeight: 200).background(fill(s).0, in: .rect(cornerRadius: 28, style: .continuous)) }.buttonStyle(PressStyle()).accessibilityElement(children: .combine)
                        } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
                    }
                }
            }.padding(20)
        }.paper().navigationTitle("Bien-être").navigationBarTitleDisplayMode(.inline).searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Sommeil, nausées, douleur…")
    }
}

struct ArticleView: View {
    let article: Article
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: article.icon).font(.system(size: 34)).foregroundStyle(Tint.rose).accessibilityHidden(true)
                Text(article.title).font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text(article.summary).font(.display(.title3, .regular)).inkSoft().lineSpacing(4)
                Rectangle().fill(Tint.rose).frame(width: 44, height: 3)
                ForEach(Array(article.paragraphs.enumerated()), id: \.offset) { _, p in Text(p).font(.system(.body, design: .serif)).ink().lineSpacing(7) }
                SourceLink(id: article.ref)
                Notice(text: "Information générale. Votre médecin ou votre sage-femme connaît votre situation.")
            }.padding(24)
        }.paper().navigationTitle(article.section).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .primaryAction) { SaveButton(kind: "article", key: article.id) } }
    }
}

struct PrematureView: View {
    @Environment(AppModel.self) private var model
    let pregnancy: Pregnancy
    var body: some View {
        let s = pregnancy.status(on: model.today)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Naître avant 37 SA").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("Une naissance est dite prématurée avant 37 semaines d’aménorrhée.").inkSoft()
                VStack(alignment: .leading, spacing: 0) {
                    stage("Avant 28 SA", "Prématurité extrême", 0..<28, s.weeks, Tint.mauve); stage("28 à 31 SA + 6 j", "Grande prématurité", 28..<32, s.weeks, Tint.rose); stage("32 à 36 SA + 6 j", "Prématurité modérée, puis tardive dès 34 SA", 32..<37, s.weeks, Tint.clay); stage("À partir de 37 SA", "Naissance à terme", 37..<60, s.weeks, Tint.sage)
                }
                if let a = Library.articles.first(where: { $0.id == "premature" }) { ForEach(Array(a.paragraphs.enumerated()), id: \.offset) { _, p in Text(p).font(.system(.body, design: .serif)).ink().lineSpacing(7) }; SourceLink(id: a.ref) }
                NavigationLink(value: ToolRoute.warnings) { Label("Voir les signes d’alerte", systemImage: "phone.fill") }.buttonStyle(MainButtonStyle(tint: Tint.alertFill))
            }.padding(24)
        }.paper().navigationTitle("Prématurité").navigationBarTitleDisplayMode(.inline)
    }
    private func stage(_ t: String, _ d: String, _ r: Range<Int>, _ w: Int, _ c: Color) -> some View {
        let on = r.contains(w)
        return HStack(spacing: 16) { RoundedRectangle(cornerRadius: 4).fill(c).frame(width: on ? 12 : 6); VStack(alignment: .leading, spacing: 3) { Text(t).font(.display(.title3)).ink(); Text(d).font(.subheadline).inkSoft(); if on { Text("Vous êtes ici : \(w) SA").font(.caption.weight(.bold)).foregroundStyle(c) } }.padding(.vertical, 14) }.accessibilityElement(children: .combine)
    }
}

struct CallButton: View {
    let number: String; var label: String?
    @Environment(\.openURL) private var open
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { if let u = URL(string: "tel:" + number.filter { $0.isNumber || $0 == "+" }) { open(u) { if !$0 { model.say("Cet appareil ne peut pas appeler. Composez le \(number).") } } } } label: { Label(label ?? number, systemImage: "phone.fill").font(.headline).foregroundStyle(.white).padding(.horizontal, 18).frame(minHeight: 46).background(Tint.alertFill, in: .capsule) }.buttonStyle(PressStyle()).accessibilityLabel("Appeler \(label ?? number)")
    }
}

struct WarningsView: View {
    let profile: Profile
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Un doute suffit pour appeler").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                    Text("Vous ne dérangez jamais. La maternité répond jour et nuit.").inkSoft()
                    Flow(spacing: 10) { if !profile.maternityPhone.isEmpty { CallButton(number: profile.maternityPhone, label: "Ma maternité") }; CallButton(number: "15"); NavigationLink(value: ToolRoute.numbers) { Text("Tous les numéros") }.buttonStyle(SoftButtonStyle(fill: Tint.alertSoft, text: Tint.alert)) }
                }
                group(.emergency, "Appelez le 15 maintenant", Tint.alert, Tint.alertSoft); group(.maternity, "Appelez votre maternité, sans attendre", Tint.rose, Tint.blush); group(.soon, "Prenez un avis dans la journée", Tint.clay, Tint.sand)
                Notice(text: "Cette liste ne peut pas tout prévoir. Si quelque chose vous inquiète, appelez.")
            }.padding(20)
        }.paper().navigationTitle("Quand appeler ?").navigationBarTitleDisplayMode(.inline)
    }
    private func group(_ u: WarningSign.Urgency, _ t: String, _ c: Color, _ fill: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(t).font(.display(.title2)).foregroundStyle(c).accessibilityAddTraits(.isHeader).padding(.bottom, 12)
            ForEach(WarningSign.all.filter { $0.urgency == u }) { w in
                DisclosureGroup { VStack(alignment: .leading, spacing: 4) { Text(w.detail).ink().lineSpacing(4).frame(maxWidth: .infinity, alignment: .leading); SourceLink(id: w.reference) }.padding(.top, 8) } label: { Text(w.title).font(.headline).ink().multilineTextAlignment(.leading).padding(.vertical, 6) }.tint(c).padding(16).background(fill, in: .rect(cornerRadius: 20, style: .continuous)).padding(.bottom, 8)
            }
        }
    }
}

struct NumbersView: View {
    @Environment(AppModel.self) private var model
    @Bindable var profile: Profile
    @Environment(\.modelContext) private var context
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Ma maternité").font(.display(.title2)).ink()
                    HStack { TextField("Numéro de votre maternité", text: $profile.maternityPhone).keyboardType(.phonePad).textContentType(.telephoneNumber).font(.title3).frame(minHeight: 48).accessibilityIdentifier("maternityPhone").onChange(of: profile.maternityPhone) { context.commit(model) }; if !profile.maternityPhone.isEmpty { CallButton(number: profile.maternityPhone, label: "Appeler") } }
                    Text("Demandez-le dès l’inscription. Il reste sur votre iPhone.").font(.footnote).inkSoft()
                }.padding(20).background(Tint.blush, in: .rect(cornerRadius: 28, style: .continuous))
                VStack(spacing: 0) { ForEach(EmergencyNumber.national) { n in
                    HStack(spacing: 14) { VStack(alignment: .leading, spacing: 2) { Text(n.label).font(.headline).ink(); Text(n.detail).font(.subheadline).inkSoft() }; Spacer(minLength: 8); if n.id == "114" { Link(destination: URL(string: "sms:114")!) { Text("SMS 114").font(.headline).foregroundStyle(Tint.alert).frame(minHeight: 46) } } else { CallButton(number: n.id) } }.padding(.vertical, 12).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }
                } }
                Notice(text: "En cas d’urgence vitale, à La Réunion comme dans l’Hexagone, composez le 15 ou le 112.")
            }.padding(20)
        }.scrollDismissesKeyboard(.interactively).paper().navigationTitle("Numéros utiles").navigationBarTitleDisplayMode(.inline)
    }
}

struct CountdownView: View {
    @Environment(AppModel.self) private var model
    let pregnancy: Pregnancy
    var body: some View {
        let s = pregnancy.status(on: model.today), left = s.daysRemaining
        ScrollView {
            VStack(spacing: 26) {
                VStack(spacing: 6) {
                    Image("tool-sablier").resizable().scaledToFit().frame(height: 170).accessibilityHidden(true)
                    Text("\(abs(left))").font(.system(size: 96, weight: .medium, design: .serif)).foregroundStyle(Tint.rose).minimumScaleFactor(0.6)
                    Text(left > 0 ? "\(left == 1 ? "jour" : "jours") avant la date prévue" : left == 0 ? "C’est le jour prévu" : "jours après la date prévue").font(.display(.title3)).ink()
                    if left > 6 { Text("Soit \(Format.plural(left / 7, "semaine"))" + (left % 7 > 0 ? " et \(Format.plural(left % 7, "jour"))" : "")).font(.subheadline).inkSoft() }
                }.accessibilityElement(children: .combine)
                ShareLink(item: left >= 0 ? "Plus que \(Format.plural(left, "jour")) avant la rencontre." : "Bébé se fait désirer !") { Label("Partager le compte à rebours", systemImage: "square.and.arrow.up") }.buttonStyle(SoftButtonStyle())
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("Les grands jalons").padding(.bottom, 10)
                    ForEach(Milestone.all(for: pregnancy)) { m in
                        let past = m.day <= model.today
                        HStack(alignment: .top, spacing: 14) { Image(systemName: past ? "checkmark.circle.fill" : "circle").foregroundStyle(past ? Tint.sage : Tint.inkSoft).font(.title3); VStack(alignment: .leading, spacing: 2) { Text(m.title).font(.headline).ink(); Text(m.detail).font(.subheadline).inkSoft(); Text(past ? m.day.formatted() : "\(m.day.formatted()) · dans \(Format.plural(m.day - model.today, "jour"))").font(.caption.weight(.semibold)).foregroundStyle(past ? Tint.inkSoft : Tint.rose) }; Spacer(minLength: 0) }.padding(.vertical, 11).accessibilityElement(children: .combine)
                    }
                }
                Notice(text: "Peu de bébés naissent exactement le jour prévu : c’est un repère, pas un rendez-vous.")
            }.padding(20)
        }.paper().navigationTitle("Compte à rebours").navigationBarTitleDisplayMode(.inline)
    }
}

struct LeaveView: View {
    @Environment(AppModel.self) private var model
    @Bindable var profile: Profile; let pregnancy: Pregnancy
    @Environment(\.modelContext) private var context
    @State private var shift = 0
    var body: some View {
        let range = MaternityLeave.shiftRange(childrenAlready: profile.childrenAlready, babies: pregnancy.babies), m = MaternityLeave(dueDate: pregnancy.dueDate, childrenAlready: profile.childrenAlready, babies: pregnancy.babies, shift: shift), p = PaternityLeave(birth: pregnancy.dueDate, babies: pregnancy.babies)
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Congé maternité").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                    LeaveBar(m: m)
                    HStack(alignment: .top) { date("Début", m.start); Spacer(); date("Terme", m.due); Spacer(); date("Fin", m.end) }
                    VStack(spacing: 0) {
                        Stepper(value: $profile.childrenAlready, in: 0...10) { VStack(alignment: .leading) { Text("Enfants déjà à charge").ink(); Text("\(profile.childrenAlready)").font(.headline).foregroundStyle(Tint.rose) } }.padding(.vertical, 12).onChange(of: profile.childrenAlready) { context.commit(model); shift = 0 }
                        Divider()
                        Stepper(value: $shift.animation(.snappy), in: range) { VStack(alignment: .leading) { Text("Semaines déplacées").ink(); Text(shift == 0 ? "Aucune" : shift > 0 ? "\(Format.plural(shift, "semaine")) après la naissance" : "\(Format.plural(-shift, "semaine")) avant la naissance").font(.headline).foregroundStyle(Tint.rose) } }.padding(.vertical, 12)
                    }.padding(.horizontal, 18).surface()
                    Text("Calcul pour une salariée du secteur privé, \(pregnancy.babies > 1 ? "grossesse multiple" : "un bébé"). Reporter des semaines après la naissance demande l’accord de votre médecin ou sage-femme. Votre convention collective peut prévoir davantage.").font(.footnote).inkSoft()
                    SourceLink(id: "congemat")
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text("Congé du deuxième parent").font(.display(.title)).ink().accessibilityAddTraits(.isHeader)
                    row("\(p.birthLeaveDays)", "jours ouvrables", "Congé de naissance, payé par l’employeur."); row("\(p.mandatoryDays)", "jours obligatoires", "À prendre juste après le congé de naissance."); row("\(p.optionalDays)", "jours au choix", "En une ou deux fois, d’au moins 5 jours chacune, avant le \(p.deadline.formatted()) si bébé naît à la date prévue.")
                    Text("Prévenez l’employeur au plus tard le \(p.notifyBy.formatted()), un mois avant la date prévue.").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.mauve)
                    SourceLink(id: "congepat")
                }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(Tint.lilac, in: .rect(cornerRadius: 32, style: .continuous))
                VStack(alignment: .leading, spacing: 12) {
                    Text("Congé supplémentaire de naissance").font(.display(.title)).ink().accessibilityAddTraits(.isHeader)
                    Text("Depuis le 1er juillet 2026, chaque parent peut prendre un ou deux mois de plus, ensemble ou à tour de rôle, après le congé maternité ou paternité.").ink().lineSpacing(4)
                    Text("Pour les salariés du privé, il est indemnisé à 70 % du salaire plafonné le premier mois, puis à 60 % le second. Il commence au plus tard neuf mois après la naissance. L’employeur est prévenu un mois avant, ou quinze jours si ce congé suit directement le congé de paternité.").ink().lineSpacing(4)
                    SourceLink(id: "supplementaire")
                }
                Notice(text: "Estimation à confirmer avec votre employeur et votre caisse (\(profile.inReunion ? "CGSS de La Réunion" : "CPAM")). Les règles diffèrent pour les fonctionnaires et les indépendantes.")
            }.padding(20)
        }.paper().navigationTitle("Congés").navigationBarTitleDisplayMode(.inline)
    }
    private func date(_ t: String, _ d: Day) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(.caption).inkSoft(); Text(d.formatted(.short)).font(.display(.title3, .semibold)).ink(); Text(String(d.components.year)).font(.caption).inkSoft() }.accessibilityElement(children: .combine) }
    private func row(_ n: String, _ t: String, _ d: String) -> some View { HStack(alignment: .firstTextBaseline, spacing: 14) { Text(n).font(.system(size: 40, weight: .medium, design: .serif)).foregroundStyle(Tint.mauve).frame(minWidth: 52, alignment: .leading); VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).ink(); Text(d).font(.subheadline).inkSoft() } }.accessibilityElement(children: .combine) }
}
private struct LeaveBar: View {
    let m: MaternityLeave
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(m.totalWeeks) semaines").font(.system(size: 44, weight: .medium, design: .serif)).foregroundStyle(Tint.rose)
            GeometryReader { g in HStack(spacing: 4) {
                Text("\(m.prenatalWeeks) avant").frame(width: max(64, g.size.width * CGFloat(m.prenatalWeeks) / CGFloat(m.totalWeeks))).frame(maxHeight: .infinity).background(Color(hex: 0x7A5796))
                Text("\(m.postnatalWeeks) après").frame(maxWidth: .infinity, maxHeight: .infinity).background(Tint.roseFill)
            }.font(.subheadline.weight(.semibold)).foregroundStyle(.white).clipShape(.rect(cornerRadius: 16, style: .continuous)) }.frame(height: 52)
        }.accessibilityElement(children: .combine)
    }
}

struct SourcesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("D’où viennent ces informations").font(.display(.largeTitle)).ink().accessibilityAddTraits(.isHeader)
                Text("TiBaBa s’appuie sur des organismes publics français. Les textes sont rédigés pour l’app, puis reliés à leur source. Les tailles et poids sont des moyennes issues de courbes de croissance fœtale : ils n’ont pas valeur de mesure.").inkSoft().lineSpacing(4)
                Notice(text: "\(Reference.edition) Ils n’ont pas encore été relus par un professionnel de santé : en cas de différence, suivez votre soignant.", icon: "calendar")
                ForEach(Dictionary(grouping: Reference.all, by: \.publisher).sorted { $0.key < $1.key }, id: \.key) { k, v in VStack(alignment: .leading, spacing: 2) { Text(k).font(.display(.title3)).ink(); ForEach(v) { r in Link(destination: r.url) { HStack { Text(r.title).font(.subheadline).multilineTextAlignment(.leading); Spacer(); Image(systemName: "arrow.up.right").imageScale(.small) }.foregroundStyle(Tint.rose).frame(minHeight: 44) } } }.padding(18).surface() }
            }.padding(20)
        }.paper().navigationTitle("Sources").navigationBarTitleDisplayMode(.inline)
    }
}
