import Foundation

public enum CareCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case consultation, ultrasound, lab, prevention, preparation, admin, personal
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .consultation: "Consultation"
        case .ultrasound: "Échographie"
        case .lab: "Bilan et dépistage"
        case .prevention: "Prévention"
        case .preparation: "Préparation"
        case .admin: "Démarche"
        case .personal: "Personnel"
        }
    }
}

/// Étape du suivi français, avec une période conseillée calculée depuis la datation.
public struct CareStep: Identifiable, Equatable, Sendable {
    public let id: String, category: CareCategory, title: String, summary: String, detail: String
    public let window: ClosedRange<Day>
    public let reference: String
    /// Vrai lorsque l’étape ne concerne pas toutes les grossesses.
    public let conditional: Bool

    public enum Phase: Sendable { case upcoming, current, past }
    public func phase(on day: Day) -> Phase { day < window.lowerBound ? .upcoming : day > window.upperBound ? .past : .current }
}

public enum CarePlan {
    /// Suivi d’une grossesse sans complication. Les grossesses multiples ou à risque ont un suivi renforcé, fixé par l’équipe médicale.
    public static func steps(for p: Pregnancy, reunion: Bool = false) -> [CareStep] {
        let caisse = reunion ? "CGSS" : "CPAM"
        func w(_ a: Int, _ b: Int) -> ClosedRange<Day> { p.day(weeks: a)...p.day(weeks: b, days: 6) }
        func month(_ m: Int) -> ClosedRange<Day> { p.start(ofMonth: m)...max(p.start(ofMonth: m), m == 9 ? p.dueDate : p.start(ofMonth: m + 1) - 1) }
        func s(_ id: String, _ c: CareCategory, _ t: String, _ win: ClosedRange<Day>, _ sum: String, _ d: String, _ r: String, _ cond: Bool = false) -> CareStep {
            .init(id: id, category: c, title: t, summary: sum, detail: d, window: win, reference: r, conditional: cond)
        }
        var out: [CareStep] = [
            s("c1", .consultation, "Première consultation prénatale", w(5, 14), "Avant la fin du 3e mois, avec un médecin ou une sage-femme.", "C’est le point de départ du suivi : antécédents, examen, prescription du premier bilan sanguin et information sur les dépistages. La déclaration de grossesse est établie à cette occasion. Préparez vos questions et la liste de vos traitements ; n’arrêtez jamais un médicament sans avis.", "examens"),
            s("lab1", .lab, "Premier bilan sanguin et urinaire", w(6, 14), "Groupe sanguin, toxoplasmose, rubéole, syphilis…", "Le bilan recherche notamment le groupe sanguin et les anticorps irréguliers, l’immunité contre la toxoplasmose et la rubéole, la syphilis et l’hépatite B. Le dépistage du VIH est proposé, ainsi qu’un frottis si vous n’êtes pas à jour. Si vous n’êtes pas immunisée contre la toxoplasmose, un contrôle est répété chaque mois. Votre professionnel adapte la liste à votre situation.", "suivi"),
            s("glycemie", .lab, "Glycémie à jeun du 1er trimestre", w(6, 14), "Proposée en présence de facteurs de risque de diabète.", "Un dosage de la glycémie à jeun est proposé en début de grossesse aux femmes qui ont au moins un facteur de risque de diabète gestationnel.", "diabete", true),
            s("declaration", .admin, "Déclarer la grossesse", w(7, 14), "Avant la fin du 3e mois, à la \(caisse) et à la CAF.", "Le professionnel qui réalise la première consultation peut transmettre la déclaration en ligne. Sinon, envoyez les volets papier à votre caisse d’assurance maladie (\(caisse)) et à la CAF. Cette déclaration ouvre vos droits au suivi, au congé maternité et aux prestations familiales.", "demarches"),
            s("echo1", .ultrasound, "Échographie du 1er trimestre", w(11, 13), "Entre 11 SA et 13 SA + 6 jours.", "Elle précise la date de début de grossesse, le nombre de bébés et l’anatomie précoce. La clarté nucale est mesurée si vous souhaitez le dépistage de la trisomie 21. Les deux premières échographies sont remboursées à 70 % jusqu’à la fin du 5e mois ; votre complémentaire peut couvrir le reste.", "examens"),
            s("t21", .lab, "Dépistage combiné de la trisomie 21", w(11, 13), "Facultatif : c’est votre choix.", "Il associe l’âge, une prise de sang et la clarté nucale mesurée à l’échographie. Le résultat est une probabilité, pas un diagnostic. Selon ce résultat, un test ADN sur prise de sang ou un examen diagnostique peut être proposé. Votre accord écrit est demandé à chaque étape. Vous êtes libre d’accepter ou de refuser chaque étape.", "t21", true),
            s("epp", .preparation, "Entretien prénatal précoce", p.start(ofMonth: 4)...p.day(weeks: 27), "Obligatoire, dès le 4e mois, seule ou en couple.", "Un temps d’échange avec une sage-femme ou un médecin, distinct des consultations : vos attentes, vos inquiétudes, votre logement, votre travail, votre projet de naissance. Il est pris en charge à 100 %.", "parentalite"),
            s("dents", .prevention, "Examen bucco-dentaire", p.start(ofMonth: 4)...p.dueDate.adding(months: 6), "Du 4e mois de grossesse au 6e mois après la naissance.", "Les gencives sont plus fragiles pendant la grossesse. L’Assurance Maladie vous adresse une invitation pour cet examen de prévention, sans avance de frais. Présentez votre carte Vitale et le bon de prise en charge au chirurgien-dentiste.", "dents"),
        ]
        let consults: [(Int, String)] = [
            (4, "Résultats du premier bilan, tension, poids et bien-être. L’occasion d’organiser l’entretien prénatal précoce et l’échographie suivante."),
            (5, "Mesure de la hauteur utérine, écoute du cœur du bébé, tension, analyse d’urines. Parlez de vos premiers mouvements ressentis."),
            (6, "La consultation s’accompagne d’un bilan sanguin. À partir du 1er jour du 6e mois, vos frais médicaux sont pris en charge à 100\u{00A0}% au titre de la maternité."),
            (7, "Croissance du bébé, tension, sommeil et confort. Un bon moment pour commencer les séances de préparation."),
            (8, "Point sur la position du bébé et sur les modalités de l’accouchement. La consultation d’anesthésie se programme en parallèle."),
            (9, "Dernière consultation avant la naissance : col, position, projet de naissance, conduite à tenir en cas de contractions ou de perte des eaux."),
        ]
        for (i, (m, d)) in consults.enumerated() {
            out.append(s("c\(i + 2)", .consultation, "\(i + 2)e consultation prénatale", month(m), "Au cours du \(m)e mois.", d, "examens"))
        }
        out += [
            s("echo2", .ultrasound, "Échographie du 2e trimestre", w(20, 25), "Le plus souvent vers 22 SA.", "Elle étudie en détail l’anatomie et la croissance du bébé, le placenta et le liquide amniotique. Si vous ne souhaitez pas connaître le sexe, dites-le dès le début de l’examen.", "examens"),
            s("hgpo", .lab, "Dépistage du diabète gestationnel", w(24, 28), "Proposé en présence de facteurs de risque.", "L’hyperglycémie provoquée par voie orale comprend trois prises de sang : à jeun, puis une et deux heures après avoir bu 75 g de glucose. Prévoyez environ deux heures au laboratoire.", "diabete", true),
            s("lab6", .lab, "Bilan sanguin du 6e mois", month(6), "Numération sanguine et contrôles.", "Il recherche notamment une anémie. Selon votre groupe sanguin, les anticorps irréguliers sont contrôlés. Votre professionnel vous prescrit les examens adaptés.", "mensuel"),
            s("coqueluche", .prevention, "Vaccin contre la coqueluche", w(20, 36), "À chaque grossesse, de préférence entre 20 et 36 SA.", "Les anticorps que vous produisez passent au bébé et le protègent pendant ses premières semaines. Le vaccin est recommandé à chaque grossesse, même si vous étiez à jour avant.", "vaccins"),
            s("grippe", .prevention, "Vaccins contre la grippe et le Covid-19", p.origin...p.dueDate, "En saison, à tout moment de la grossesse.", "Ces deux vaccins sont recommandés pendant la campagne, quel que soit le terme : la grossesse augmente le risque de complications, et vos anticorps protègent aussi le bébé. Ils peuvent être faits le même jour. \(reunion ? "À La Réunion, les dates de campagne diffèrent de l’Hexagone : demandez-les à votre sage-femme ou à votre pharmacien." : "La campagne a lieu à l’automne et en hiver.")", "vaccinsspf"),
            s("vrs", .prevention, "Protection contre la bronchiolite", w(32, 36), "Vaccin VRS pendant la campagne, ou anticorps pour le bébé.", "Pendant la campagne saisonnière, un vaccin peut vous être proposé entre 32 et 36 SA pour protéger votre bébé. L’autre possibilité est un traitement par anticorps donné au bébé après la naissance. Il faut au moins deux semaines entre ce vaccin et celui contre la coqueluche. \(reunion ? "À La Réunion, les dates de campagne diffèrent de l’Hexagone : demandez-les à votre sage-femme." : "Demandez les dates de campagne à votre sage-femme.")", "vaccins", true),
            s("prepa", .preparation, "Séances de préparation à la naissance", p.start(ofMonth: 7)...p.dueDate, "Sept séances prises en charge à 100 %.", "Respiration, accouchement, allaitement ou biberon, retour à la maison : choisissez une approche qui vous convient. Réservez tôt, car les places partent vite. Le deuxième parent est le bienvenu.", "parentalite"),
            s("prime", .admin, "Prime à la naissance", month(6).lowerBound...month(7).upperBound, "Demande au 6e mois, versement avant la fin du mois suivant, sous conditions de ressources.", "La grossesse doit être déclarée. Faites ensuite la demande en ligne sur caf.fr, que vous soyez déjà allocataire ou non. En cas de naissances multiples, une prime est versée par enfant à naître. Montant et plafonds changent chaque année : consultez caf.fr.", "prime"),
            s("echo3", .ultrasound, "Échographie du 3e trimestre", w(30, 35), "Le plus souvent vers 32 SA.", "Elle vérifie la croissance du bébé, sa position et l’emplacement du placenta. Elle est prise en charge à 100 %.", "examens"),
            s("anesthesie", .consultation, "Consultation d’anesthésie", month(8), "Obligatoire, même sans projet de péridurale.", "L’anesthésiste examine votre dossier afin de pouvoir intervenir en sécurité si besoin. Apportez vos résultats et la liste de vos traitements et allergies.", "mensuel"),
            s("strepto", .lab, "Dépistage du streptocoque B", w(35, 38), "Un simple prélèvement vaginal.", "Cette bactérie est fréquente et sans conséquence pour vous. Si elle est présente, un antibiotique est donné pendant l’accouchement pour protéger le bébé.", "mensuel"),
            s("reconnaissance", .admin, "Reconnaissance anticipée", w(15, 40), "Si vous n’êtes pas mariés.", "Le père peut reconnaître l’enfant avant la naissance dans n’importe quelle mairie. Conservez l’acte : il est présenté lors de la déclaration de naissance. Les couples de femmes suivent une démarche différente, chez un notaire, avant la conception.", "reconnaissance", true),
            s("employeur", .admin, "Prévenir l’employeur", w(15, 30), "Informez-le de la grossesse et des dates du congé.", "La loi n’impose pas de date pour annoncer la grossesse, mais l’employeur doit être informé avant le départ en congé maternité, idéalement par courrier avec un certificat médical.", "congemat", true),
            s("paternite", .admin, "Annoncer le congé paternité", (p.dueDate.adding(months: -2))...(p.dueDate.adding(months: -1)), "Au moins un mois avant la date prévue.", "Le deuxième parent indique à son employeur la date prévue d’accouchement et les dates souhaitées. Le congé dure 25 jours, ou 32 jours pour des naissances multiples, dont 4 jours obligatoires juste après le congé de naissance.", "congepat", true),
            s("valise", .preparation, "Préparer le départ à la maternité", w(32, 36), "Valise, trajet et garde des aînés.", "Gardez à portée de main votre dossier médical, votre carte de groupe sanguin, votre carte Vitale et le numéro de la maternité.", "guide"),
            s("retour", .preparation, "Organiser le retour à la maison", w(34, 40), "Sage-femme à domicile, repas, relais.", "Choisissez la sage-femme qui viendra vous voir après la naissance et prévenez-la. Votre maternité ou votre \(caisse) peut vous renseigner sur l’accompagnement à domicile.", "guide"),
            s("naissance", .admin, "Déclarer la naissance", (p.dueDate + 1)...(p.dueDate + 5), "Dans les 5 jours suivant l’accouchement.", "La déclaration est obligatoire, à la mairie du lieu de naissance. Le jour de l’accouchement ne compte pas ; si le dernier jour n’est pas ouvrable, le délai est prolongé. La période affichée suit la date prévue : elle changera avec la naissance.", "naissance"),
            s("entretienpostnatal", .preparation, "Entretien postnatal précoce", (p.dueDate + 22)...(p.dueDate + 56), "Obligatoire, entre la 4e et la 8e semaine après la naissance.", "Un temps d’échange avec une sage-femme ou un médecin, pour parler de votre moral, repérer tôt une dépression et faire le point sur l’aide dont vous avez besoin. Un second entretien peut être proposé entre la 10e et la 14e semaine, notamment après une première naissance.", "examens"),
            s("postnatal", .consultation, "Examen postnatal", (p.dueDate + 42)...(p.dueDate + 56), "Obligatoire, dans les 8 semaines après la naissance.", "Il fait le point sur votre récupération, votre moral, la contraception et la rééducation du périnée. N’attendez pas ce rendez-vous si vous n’allez pas bien.", "examens"),
        ]
        if reunion {
            out.append(s("moustiques", .prevention, "Se protéger des moustiques", p.origin...p.dueDate, "Chikungunya et dengue : une vigilance de chaque jour, à tout terme.", "Utilisez un répulsif adapté à la grossesse, dormez sous moustiquaire, portez des vêtements longs et videz les eaux stagnantes. Consultez sans attendre en cas de fièvre, surtout en fin de grossesse : la transmission au bébé autour de la naissance peut être grave.", "chik"))
        }
        return out.sorted { ($0.window.lowerBound, $0.window.upperBound, $0.id) < ($1.window.lowerBound, $1.window.upperBound, $1.id) }
    }
}
