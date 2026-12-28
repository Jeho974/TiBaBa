import Foundation

/// Référence officielle citée dans l’application. La liste complète et les dates de contrôle sont dans SOURCES.md.
public struct Reference: Identifiable, Hashable, Sendable {
    public let id: String, publisher: String, title: String, url: URL
    init(_ id: String, _ p: String, _ t: String, _ u: String) { self.id = id; publisher = p; title = t; url = URL(string: u)! }

    /// Date de la dernière vérification des contenus, à changer avec SOURCES.md.
    public static let edition = "Contenus vérifiés le 27 décembre 2026 sur les sources ci-dessous, certaines sur extraits seulement."
    public static let all: [Reference] = [
        .init("examens", "Service-Public.gouv.fr", "Grossesse : examens médicaux", "https://www.service-public.gouv.fr/particuliers/vosdroits/F963"),
        .init("suivi", "Ameli", "Le programme de suivi et la première consultation", "https://www.ameli.fr/assure/sante/themes/grossesse/grossesse-programme-de-suivi-et-premiere-consultation"),
        .init("mensuel", "Ameli", "Suivi mensuel à partir du 4e mois", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/consultation-suivi-mensuel"),
        .init("demarches", "Ameli", "Grossesse : démarches et accompagnement", "https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/grossesse"),
        .init("guide", "Ameli", "Le guide des futurs parents avant la naissance", "https://www.ameli.fr/sites/default/files/Documents/Le%20guide%20des%20futurs%20parents%20avant%20la%20naissance.pdf"),
        .init("prise100", "Service-Public.gouv.fr", "Femme enceinte : prise en charge à 100 %", "https://www.service-public.gouv.fr/particuliers/vosdroits/F164"),
        .init("parentalite", "Ameli", "Préparation à la naissance et à la parentalité", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/preparation-parentalite"),
        .init("dents", "Ameli", "Un rendez-vous chez le dentiste pendant la maternité", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/femme-enceinte-soins-dentaire-mtdents"),
        .init("terme", "Santé.fr", "Déterminer l’âge de la grossesse et la date de l’accouchement", "https://www.sante.fr/determiner-lage-de-la-grossesse-et-la-date-de-laccouchement-en-mois-ou-sa"),
        .init("t21", "HAS", "Le dépistage de la trisomie 21", "https://www.has-sante.fr/upload/docs/application/pdf/2019-01/depistage_trisomie.pdf"),
        .init("diabete", "Ameli", "Dépistage du diabète gestationnel", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/diabete-gestationnel/depistage-diabete-gestationnel"),
        .init("vaccins", "Ministère de la Santé", "Calendrier des vaccinations 2026", "https://sante.gouv.fr/IMG/pdf/calendrier_vaccinal-2026_a4_92p_v10.pdf"),
        .init("has2005", "HAS", "Comment mieux informer les femmes enceintes ?", "https://www.has-sante.fr/upload/docs/application/pdf/femmes_enceintes_recos.pdf"),
        .init("has2022", "HAS", "L’activité physique pendant la grossesse (2022)", "https://www.has-sante.fr/upload/docs/application/pdf/2022-11/ap_fiche_grossesse.pdf"),
        .init("prematurite", "HAS", "Prématurité : définitions (argumentaire, 2020)", "https://www.has-sante.fr/upload/docs/application/pdf/2020-03/reco299_argumentaire_reperage_tnd_mel_v2.pdf"),
        .init("cholestase", "HAS", "Situations pathologiques de la grossesse (argumentaire, 2011)", "https://www.has-sante.fr/upload/docs/application/pdf/2011-06/situations_pathologiques_pouvant_relever_de_lhospitalisation_a_domicile_au_cours_de_lante_et_post-partum_-_argumentaire_-_90_pages.pdf"),
        .init("vaccinsspf", "Santé publique France", "Carte vaccination 2026 : femmes enceintes", "https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00006980.pdf"),
        .init("congemat", "Service-Public.gouv.fr", "Congé de maternité d’une salariée", "https://www.service-public.gouv.fr/particuliers/vosdroits/F2265"),
        .init("congepat", "Service-Public.gouv.fr", "Congé de paternité et d’accueil de l’enfant", "https://www.service-public.gouv.fr/particuliers/vosdroits/F3156"),
        .init("prime", "Service-Public.gouv.fr", "Paje : prime à la naissance", "https://www.service-public.gouv.fr/particuliers/vosdroits/F2550"),
        .init("naissance", "Service-Public.gouv.fr", "Déclaration de naissance", "https://www.service-public.gouv.fr/particuliers/vosdroits/F961"),
        .init("reconnaissance", "Service-Public.gouv.fr", "Reconnaissance d’un enfant", "https://www.service-public.gouv.fr/particuliers/vosdroits/F887"),
        .init("maternite", "Ameli", "La durée du congé maternité d’une salariée", "https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/duree-du-conge-maternite/conge-maternite-salariee"),
        .init("paternite", "Ameli", "Congé de paternité et d’accueil de l’enfant", "https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/conge-paternite-accueil-enfant"),
        .init("supplementaire", "Service-Public.gouv.fr", "Congé supplémentaire de naissance", "https://www.service-public.gouv.fr/particuliers/actualites/A18939"),
        .init("parent", "Service-Public.gouv.fr", "Je deviens parent", "https://www.service-public.gouv.fr/particuliers/vosdroits/F16225"),
        .init("aliments", "Ameli", "Aliments à éviter et précautions d’hygiène", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse-alimentation/les-aliments-eviter-et-les-precautions-d-hygiene-pendant-la-grossesse"),
        .init("alimentation", "Ameli", "Adapter son alimentation pendant la grossesse", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse-alimentation/alimentation-grossesse"),
        .init("manger", "Manger Bouger · Santé publique France", "Quels aliments éviter, quelles précautions prendre ?", "https://www.mangerbouger.fr/manger-mieux/a-tout-age-et-a-chaque-etape-de-la-vie/les-recommandations-et-conseils-avant-pendant-et-apres-la-grossesse/quels-aliments-eviter-et-quelles-precautions-prendre-quand-on-est-enceinte"),
        .init("toxo", "Ameli", "Toxoplasmose : gestes de prévention", "https://www.ameli.fr/assure/sante/themes/toxoplasmose/prevention"),
        .init("infections", "Ameli", "Les infections bactériennes pendant la grossesse", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/infections/infections-bacteriennes"),
        .init("complements", "Anses", "Compléments alimentaires et grossesse", "https://www.anses.fr/fr/article/complements-alimentaires-destines-aux-femmes-enceintes"),
        .init("bienetre", "Santé publique France", "De la grossesse à l’arrivée du bébé avec sérénité", "https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00006707.pdf"),
        .init("nausees", "Ameli", "Nausées et vomissements : que faire ?", "https://www.ameli.fr/assure/sante/themes/nausees-et-vomissements-pendant-la-grossesse/nausees-vomissements-que-faire"),
        .init("psy", "Ameli", "Grossesse : bouleversement émotionnel, anxiété et dépression", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/grossesse-sante-psychique/troubles-psychiques-grossesse"),
        .init("preeclampsie", "Ameli", "Pré-éclampsie : symptômes et diagnostic", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/preeclampsie/diagnostic-evolution"),
        .init("saignements", "Ameli", "Saignements des 2e et 3e trimestres", "https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/saignements-gynecologiques-grossesse/saignements-lors-du-deuxieme-et-du-troisieme-trimestre-de-la-grossesse"),
        .init("accouchement", "Ameli", "Comment se déroule un accouchement ?", "https://www.ameli.fr/assure/sante/devenir-parent/accouchement-nouveau-ne-et-retour-la-maison/accouchement"),
        .init("chik", "ARS La Réunion", "Chikungunya et grossesse", "https://www.lareunion.ars.sante.fr/chikungunya-et-grossesse-des-risques-connaitre-pour-mieux-se-proteger"),
        .init("moustiques", "ARS La Réunion", "Se protéger des maladies transmises par les moustiques", "https://www.lareunion.ars.sante.fr/recommandations-la-population-4"),
        .init("premiersjours", "1000 premiers jours · Santé publique France", "Grossesse et premiers mois", "https://www.1000-premiers-jours.fr"),
    ]
    public static func get(_ id: String) -> Reference? { all.first { $0.id == id } }
}
