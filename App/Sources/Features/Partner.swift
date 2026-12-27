import SwiftData
import SwiftUI
import TiBaBaCore

/// Espace du deuxième parent, sur le même iPhone. Le partage passe par un message que l’on choisit d’envoyer.
struct PartnerView: View {
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \Appointment.date) private var appointments: [Appointment]
    @Query(filter: #Predicate<CheckItem> { $0.list == "partner" }, sort: \.order) private var tasks: [CheckItem]

    private var status: Pregnancy.Status { pregnancy.status(on: model.today) }
    private var mom: String { profile.parentName.isEmpty ? "la future maman" : profile.parentName }

    var body: some View {
        let g = Library.week(status.guideWeek)
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Image("tool-coeurs").resizable().scaledToFit().frame(height: 128).frame(maxWidth: .infinity)
                    Text(profile.partnerName.isEmpty ? "Bienvenue" : "Bonjour \(profile.partnerName)").font(.display(.largeTitle)).accessibilityAddTraits(.isHeader)
                    Text("\(status.weeks) SA. \(g.partner)").font(.system(.title3, design: .serif)).lineSpacing(6)
                }.foregroundStyle(.white).padding(24).frame(maxWidth: .infinity, alignment: .leading).background(LinearGradient(colors: [Color(hex: 0x6E4A86), Color(hex: 0xA8476A)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 34, style: .continuous))
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("Ce qu’elle vit")
                    Text(g.body).ink().lineSpacing(5); Text(g.mood).inkSoft().lineSpacing(5)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("Ce qui aide vraiment")
                    ForEach(help, id: \.0) { icon, t, d in HStack(alignment: .top, spacing: 16) { Image(systemName: icon).font(.title2).foregroundStyle(Tint.mauve).frame(width: 34); VStack(alignment: .leading, spacing: 3) { Text(t).font(.headline).ink(); Text(d).font(.subheadline).inkSoft() } }.padding(.vertical, 5).accessibilityElement(children: .combine) }
                }
                next
                NavigationLink(value: ToolRoute.checklist(.partner)) {
                    HStack { VStack(alignment: .leading, spacing: 4) { Text("Ma liste de parent").font(.display(.title2)).ink(); Text("\(tasks.filter(\.done).count) sur \(tasks.count)").font(.subheadline).inkSoft() }; Spacer(); Image(systemName: "arrow.right").foregroundStyle(Tint.mauve) }.padding(20).background(Tint.lilac, in: .rect(cornerRadius: 28, style: .continuous))
                }.buttonStyle(PressStyle()).accessibilityIdentifier("partnerList")
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle("Bon à savoir")
                    link("Mon congé", "calendar", .leave); link("Reconnaître le début du travail", "waveform.path.ecg", .article(Library.articles.first { $0.id == "travail" } ?? Library.articles[0])); link("Quand appeler ?", "phone", .warnings); link("La valise", "suitcase", .checklist(.bag))
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle("Rester au courant")
                    Text("Envoyez un résumé de la semaine au deuxième parent. Rien ne part sans vous.").font(.subheadline).inkSoft()
                    ShareLink(item: summary(g)) { Label("Envoyer le résumé", systemImage: "paperplane") }.buttonStyle(MainButtonStyle(tint: Color(hex: 0x7A5796)))
                }
            }.padding(20)
        }.paper().navigationTitle("Deuxième parent").navigationBarTitleDisplayMode(.inline)
    }
    private var help: [(String, String, String)] {
        switch status.trimester {
        case .first: [("moon.zzz", "Protéger son sommeil", "Prendre le relais le soir, sans attendre qu’elle le demande."), ("wind", "Éloigner les odeurs", "Cuisiner léger, aérer, proposer de petites portions."), ("ear", "Écouter sans résoudre", "« Tu veux une idée, ou juste que je t’écoute ? »")]
        case .second: [("hand.raised", "Poser la main sur le ventre", "Les mouvements se sentent souvent de l’extérieur à partir du milieu de la grossesse."), ("person.2", "Venir aux rendez-vous", "L’échographie du deuxième trimestre est un beau moment à partager."), ("bag", "Prendre en charge un dossier", "Congés, mode de garde, chambre : choisissez-en un, jusqu’au bout.")]
        case .third: [("car", "Connaître le trajet", "Itinéraire, parking, entrée de nuit : faites-le une fois à blanc."), ("suitcase", "Savoir où est la valise", "Et ce qu’il y a dedans."), ("phone", "Rester joignable", "Numéro de la maternité enregistré, téléphone chargé.")]
        }
    }
    @ViewBuilder private var next: some View {
        let list = appointments.filter { !$0.done && $0.date >= model.now }.prefix(2)
        if !list.isEmpty { VStack(alignment: .leading, spacing: 10) { SectionTitle("Y aller ensemble", action: ("Agenda", { model.tab = .agenda })); ForEach(list) { a in HStack { VStack(alignment: .leading, spacing: 2) { Text(a.title).font(.headline).ink(); Text("\(a.date.day.formatted(.full).capitalizedFirst), \(a.date.timeText)").font(.subheadline).inkSoft() }; Spacer(minLength: 0) }.padding(.leading, 16).overlay(alignment: .leading) { Capsule().fill(a.kind.color).frame(width: 4) }.padding(.vertical, 4) } } }
    }
    private func link(_ t: String, _ i: String, _ r: ToolRoute) -> some View { NavigationLink(value: r) { HStack(spacing: 14) { Image(systemName: i).foregroundStyle(Tint.mauve).frame(width: 28); Text(t).ink(); Spacer(); Image(systemName: "chevron.right").imageScale(.small).inkSoft() }.frame(minHeight: 50).overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) } }.buttonStyle(PressStyle()) }
    private func summary(_ g: WeekGuide) -> String {
        var t = "Des nouvelles de \(profile.babyLabel) : \(status.amenorrhea).\n\n\(g.baby)\n\nPour toi cette semaine : \(g.partner)"
        if let a = appointments.first(where: { !$0.done && $0.date >= model.now }) { t += "\n\nProchain rendez-vous : \(a.title), \(a.date.day.formatted(.full)) à \(a.date.timeText)." }
        return t
    }
}
