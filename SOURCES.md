# Sources

Contrôle des contenus : 28 décembre 2026. Priorité aux organismes publics français.

## Méthode
Relecture du 27 décembre 2026, pour la version 1.0.1 :

- **Lues directement** : pages Service-Public (examens, prise en charge, prime, naissance, reconnaissance, congés), HAS (trisomie 21, activité physique ; passages utiles des recommandations de 2005 et des argumentaires de 2011 et 2020), Manger Bouger, Santé.fr, ARS La Réunion (moustiques), Santé publique France (vaccination ; passages utiles du guide de grossesse).
- **Non lues directement** : Ameli, le calendrier vaccinal du ministère, l’Anses, PubMed et la page « Chikungunya et grossesse » de l’ARS refusent la lecture automatique. Ces faits restent contrôlés à partir d’extraits de recherche.

Pour la 2.0.0, les contenus de l’après-naissance, les vaccins, les organes et les nouveaux articles ont été contrôlés le 28 décembre 2026. La colonne « Lecture » dit si la page a été lue directement. Le détail par contenu est dans `docs/AUDIT.md`, régénéré par `Tools/content/audit.py`.

**Une relecture par une sage-femme ou un médecin reste recommandée avant une diffusion publique.**

## Références

| Identifiant | Organisme | Page | Lecture | Sert à |
|---|---|---|---|---|
| `examens` | Service-Public.gouv.fr | [Grossesse : examens médicaux](https://www.service-public.gouv.fr/particuliers/vosdroits/F963) | directe | articles, conseils, galerie, écrans |
| `suivi` | Ameli | [Le programme de suivi et la première consultation](https://www.ameli.fr/assure/sante/themes/grossesse/grossesse-programme-de-suivi-et-premiere-consultation) | extraits | articles, conseils, écrans |
| `mensuel` | Ameli | [Suivi mensuel à partir du 4e mois](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/consultation-suivi-mensuel) | extraits | articles, écrans |
| `demarches` | Ameli | [Grossesse : démarches et accompagnement](https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/grossesse) | extraits | articles, conseils, écrans |
| `guide` | Ameli | [Le guide des futurs parents avant la naissance](https://www.ameli.fr/sites/default/files/Documents/Le%20guide%20des%20futurs%20parents%20avant%20la%20naissance.pdf) | extraits | articles, conseils, écrans |
| `prise100` | Service-Public.gouv.fr | [Femme enceinte : prise en charge à 100 %](https://www.service-public.gouv.fr/particuliers/vosdroits/F164) | directe | articles, conseils |
| `parentalite` | Ameli | [Préparation à la naissance et à la parentalité](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/preparation-parentalite) | extraits | articles, conseils, écrans |
| `dents` | Ameli | [Un rendez-vous chez le dentiste pendant la maternité](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse/femme-enceinte-soins-dentaire-mtdents) | extraits | articles, conseils, écrans |
| `terme` | Santé.fr | [Déterminer l’âge de la grossesse et la date de l’accouchement](https://www.sante.fr/determiner-lage-de-la-grossesse-et-la-date-de-laccouchement-en-mois-ou-sa) | directe | articles, conseils, écrans |
| `t21` | HAS | [Le dépistage de la trisomie 21](https://www.has-sante.fr/upload/docs/application/pdf/2019-01/depistage_trisomie.pdf) | directe | articles, conseils, écrans |
| `diabete` | Ameli | [Dépistage du diabète gestationnel](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/diabete-gestationnel/depistage-diabete-gestationnel) | extraits | articles, conseils, écrans |
| `vaccins` | Ministère de la Santé | [Le calendrier des vaccinations](https://sante.gouv.fr/le-calendrier-des-vaccinations) | extraits | articles, écrans |
| `has2005` | HAS | [Comment mieux informer les femmes enceintes ?](https://www.has-sante.fr/upload/docs/application/pdf/femmes_enceintes_recos.pdf) | directe | articles, conseils, organes, écrans |
| `has2022` | HAS | [L’activité physique pendant la grossesse (2022)](https://www.has-sante.fr/upload/docs/application/pdf/2022-11/ap_fiche_grossesse.pdf) | directe | articles, conseils |
| `prematurite` | HAS | [Prématurité : définitions (argumentaire, 2020)](https://www.has-sante.fr/upload/docs/application/pdf/2020-03/reco299_argumentaire_reperage_tnd_mel_v2.pdf) | directe | articles, conseils |
| `cholestase` | HAS | [Situations pathologiques de la grossesse (argumentaire, 2011)](https://www.has-sante.fr/upload/docs/application/pdf/2011-06/situations_pathologiques_pouvant_relever_de_lhospitalisation_a_domicile_au_cours_de_lante_et_post-partum_-_argumentaire_-_90_pages.pdf) | directe | articles, conseils, écrans |
| `vaccinsspf` | Santé publique France | [Carte vaccination 2026 : femmes enceintes](https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00006980.pdf) | directe | articles, conseils, écrans |
| `congemat` | Service-Public.gouv.fr | [Congé de maternité d’une salariée](https://www.service-public.gouv.fr/particuliers/vosdroits/F2265) | directe | articles, conseils, écrans |
| `congepat` | Service-Public.gouv.fr | [Congé de paternité et d’accueil de l’enfant](https://www.service-public.gouv.fr/particuliers/vosdroits/F3156) | directe | articles, conseils, écrans |
| `prime` | Service-Public.gouv.fr | [Paje : prime à la naissance](https://www.service-public.gouv.fr/particuliers/vosdroits/F2550) | directe | articles, conseils, écrans |
| `naissance` | Service-Public.gouv.fr | [Déclaration de naissance](https://www.service-public.gouv.fr/particuliers/vosdroits/F961) | directe | articles, conseils, écrans |
| `reconnaissance` | Service-Public.gouv.fr | [Reconnaissance d’un enfant](https://www.service-public.gouv.fr/particuliers/vosdroits/F887) | directe | articles, conseils, écrans |
| `maternite` | Ameli | [La durée du congé maternité d’une salariée](https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/duree-du-conge-maternite/conge-maternite-salariee) | extraits | articles, conseils |
| `paternite` | Ameli | [Congé de paternité et d’accueil de l’enfant](https://www.ameli.fr/assure/droits-demarches/famille/maternite-paternite-adoption/conge-paternite-accueil-enfant) | extraits | articles, écrans |
| `supplementaire` | Service-Public.gouv.fr | [Congé supplémentaire de naissance](https://www.service-public.gouv.fr/particuliers/actualites/A18939) | directe | articles, écrans |
| `parent` | Service-Public.gouv.fr | [Je deviens parent](https://www.service-public.gouv.fr/particuliers/vosdroits/F16225) | directe | articles, conseils, écrans |
| `aliments` | Ameli | [Aliments à éviter et précautions d’hygiène](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse-alimentation/les-aliments-eviter-et-les-precautions-d-hygiene-pendant-la-grossesse) | extraits | articles, aliments |
| `alimentation` | Ameli | [Adapter son alimentation pendant la grossesse](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/grossesse-en-bonne-sante/grossesse-alimentation/alimentation-grossesse) | extraits | articles, conseils, aliments, écrans |
| `manger` | Manger Bouger · Santé publique France | [Quels aliments éviter, quelles précautions prendre ?](https://www.mangerbouger.fr/manger-mieux/a-tout-age-et-a-chaque-etape-de-la-vie/les-recommandations-et-conseils-avant-pendant-et-apres-la-grossesse/quels-aliments-eviter-et-quelles-precautions-prendre-quand-on-est-enceinte) | directe | articles, aliments |
| `toxo` | Ameli | [Toxoplasmose : gestes de prévention](https://www.ameli.fr/assure/sante/themes/toxoplasmose/prevention) | extraits | articles, conseils, aliments |
| `infections` | Ameli | [Les infections bactériennes pendant la grossesse](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/infections/infections-bacteriennes) | extraits | articles, conseils, écrans |
| `complements` | Anses | [Compléments alimentaires et grossesse](https://www.anses.fr/fr/article/complements-alimentaires-destines-aux-femmes-enceintes) | extraits | articles, conseils, aliments |
| `bienetre` | Santé publique France | [De la grossesse à l’arrivée du bébé avec sérénité](https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00006707.pdf) | directe | articles, conseils, aliments, écrans |
| `nausees` | Ameli | [Nausées et vomissements : que faire ?](https://www.ameli.fr/assure/sante/themes/nausees-et-vomissements-pendant-la-grossesse/nausees-vomissements-que-faire) | extraits | articles, conseils, aliments, écrans |
| `psy` | Ameli | [Grossesse : bouleversement émotionnel, anxiété et dépression](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/grossesse-sante-psychique/troubles-psychiques-grossesse) | extraits | articles, conseils, écrans |
| `preeclampsie` | Ameli | [Pré-éclampsie : symptômes et diagnostic](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/preeclampsie/diagnostic-evolution) | extraits | articles, conseils, écrans |
| `saignements` | Ameli | [Saignements des 2e et 3e trimestres](https://www.ameli.fr/assure/sante/devenir-parent/grossesse/difficultes-et-maladies-pendant-la-grossesse/saignements-gynecologiques-grossesse/saignements-lors-du-deuxieme-et-du-troisieme-trimestre-de-la-grossesse) | extraits | articles, écrans |
| `accouchement` | Ameli | [Comment se déroule un accouchement ?](https://www.ameli.fr/assure/sante/devenir-parent/accouchement-nouveau-ne-et-retour-la-maison/accouchement) | extraits | articles, conseils, écrans |
| `chik` | ARS La Réunion | [Chikungunya et grossesse](https://www.lareunion.ars.sante.fr/chikungunya-et-grossesse-des-risques-connaitre-pour-mieux-se-proteger) | extraits | articles, écrans |
| `moustiques` | ARS La Réunion | [Se protéger des maladies transmises par les moustiques](https://www.lareunion.ars.sante.fr/recommandations-la-population-4) | directe | articles, conseils, écrans |
| `premiersjours` | 1000 premiers jours · Santé publique France | [Grossesse et premiers mois](https://www.1000-premiers-jours.fr) | directe | articles, conseils, aliments, écrans |
| `vaccins26` | Santé publique France | [2026, calendrier simplifié des vaccinations](https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00006840.pdf) | directe | articles, vaccins, écrans |
| `vaccinsenfant` | Santé.fr | [Vaccination des nourrissons et des enfants jusqu’à 10 ans](https://www.sante.fr/vaccination-nourrissons-et-enfants-de-la-naissance-10-ans) | directe | articles |
| `examensenfant` | Service-Public.gouv.fr | [Suivi médical de l’enfant et de l’adolescent](https://www.service-public.gouv.fr/particuliers/vosdroits/F967) | directe | articles, conseils, écrans |
| `sortie` | HAS | [Sortie de maternité : préparez votre retour à la maison](https://www.has-sante.fr/upload/docs/application/pdf/2014-02/document_dinformation.pdf) | directe | articles, conseils, écrans |
| `postnatal` | Santé.fr | [Le suivi médical après l’accouchement](https://www.sante.fr/le-suivi-medical-apres-laccouchement) | directe | articles, écrans |
| `epnp` | HAS | [Périnatalité : fiche pédagogique maternité (2025)](https://www.has-sante.fr/upload/docs/application/pdf/2025-03/fiche_pedagogique_6e_cycle_perinatalite_maternite.pdf) | directe | articles |
| `dpp` | Santé.fr | [Dépression post-partum : un accompagnement possible](https://www.sante.fr/depression-post-partum-un-accompagnement-possible) | directe | articles, écrans |
| `allaitement` | Santé publique France | [Le guide de l’allaitement maternel](https://www.santepubliquefrance.fr/sites/default/files/cadic_files/documents/spf00004499.pdf) | directe | articles, conseils, écrans |
| `biberon` | Santé.fr | [Comment préparer un biberon ?](https://www.sante.fr/comment-preparer-un-biberon) | directe | articles, écrans |
| `eaubiberon` | Santé.fr | [Quelle eau choisir pour le biberon ?](https://www.sante.fr/quelle-eau-choisir-pour-le-biberon) | directe | articles |
| `selles` | Santé.fr | [Décryptage des selles de 0 à 6 mois](https://www.sante.fr/son-petit-ventre-decryptage-des-selles-de-0-6-mois) | directe | articles, organes, écrans |
| `pleurs` | Santé.fr | [Pleurs du bébé](https://www.sante.fr/pleurs-du-bebe) | directe | articles |
| `coliques` | Santé.fr | [Colique du nourrisson](https://www.sante.fr/colique-du-nourrisson) | directe | articles |
| `jaunisse` | Santé.fr | [Jaunisse du nourrisson](https://www.sante.fr/jaunisse-du-nourrisson) | directe | articles, écrans |
| `fievreenfant` | Santé.fr | [Fièvre de l’enfant](https://www.sante.fr/fievre-de-lenfant) | directe | articles, écrans |
| `cordon` | Santé.fr | [Soin du cordon ombilical après la naissance](https://www.sante.fr/soin-du-cordon-ombilical-apres-la-naissance) | directe | articles, écrans |
| `bain` | Santé.fr | [L’hygiène corporelle de bébé](https://www.sante.fr/lhygiene-corporelle-de-bebe) | extraits | articles |
| `couchage` | HAS | [Déformations crâniennes et mort inattendue du nourrisson (2020)](https://www.has-sante.fr/upload/docs/application/pdf/2020-02/reco276_fiche_memo_deformatons_craniennes_min_cd_2020_02_05_v11_fev.pdf) | directe | articles, conseils, écrans |
| `dodo` | Santé.fr | [Coucher votre bébé avec confort et sécurité](https://www.sante.fr/comment-coucher-votre-bebe-pour-lui-assurer-confort-et-securite) | directe | articles, écrans |
| `diversification` | Manger Bouger · Santé publique France | [Le petit guide de la diversification](https://www.mangerbouger.fr/content/show/1500/file/Brochure-SPF-Mangerbougerfr.pdf) | directe | articles |
| `carnet` | Santé.fr | [Le carnet de santé de l’enfant](https://www.sante.fr/le-carnet-de-sante-de-lenfant-1) | directe | articles, écrans |
| `hemorroides` | Santé.fr | [Hémorroïdes](https://www.sante.fr/hemorroides) | directe | articles |
| `mois8` | Santé.fr · CNGOF | [La consultation du 8e mois](https://www.sante.fr/grossesse-la-consultation-de-8eme-mois) | directe | articles |
| `cesarienne` | HAS | [Césarienne programmée : information (2012)](https://www.has-sante.fr/upload/docs/application/pdf/2012-03/indications_cesarienne_programmee_-_fiche_de_synthese_-_information.pdf) | directe | articles |
| `declenchement` | HAS | [Déclenchement artificiel du travail : information](https://www.has-sante.fr/upload/docs/application/pdf/2012-09/declenchement_artificiel_du_travail_-_fiche_dinformation.pdf) | directe | articles, conseils |
| `accnormal` | HAS | [Accouchement normal : accompagnement de la physiologie](https://www.has-sante.fr/jcms/c_2820336/fr/accouchement-normal-accompagnement-de-la-physiologie-et-interventions-medicales) | directe | articles, conseils |
| `peridurale` | HAS · SFAR | [Prise en charge de la douleur de l’accouchement (2025)](https://www.has-sante.fr/jcms/p_3519414/fr/prise-en-charge-de-la-douleur-de-l-accouchement-analgesie-perimedullaire-et-alternatives-medicamenteuses) | directe | articles |
| `jumeaux` | CNGOF | [Recommandations sur les grossesses gémellaires (2026)](https://cngof.fr/app/uploads/2026/05/RPC-Grossesses-gemellaires-2026.pdf) | extraits | articles |
| `paje` | Service-Public.gouv.fr | [Prestation d’accueil du jeune enfant](https://www.service-public.gouv.fr/particuliers/vosdroits/F13218) | directe | articles |
| `prepare` | Service-Public.gouv.fr | [Prestation partagée d’éducation de l’enfant](https://www.service-public.gouv.fr/particuliers/vosdroits/F32485) | directe | articles, conseils |
| `licenciement` | Service-Public.gouv.fr | [Licenciement d’une salariée enceinte ou en congé](https://www.service-public.gouv.fr/particuliers/vosdroits/F2856) | extraits | articles |
| `reveler` | Service-Public.gouv.fr | [Une salariée doit-elle révéler sa grossesse ?](https://www.service-public.gouv.fr/particuliers/vosdroits/F1144) | extraits | articles |
| `violences` | Service-Public.gouv.fr | [Violences conjugales](https://www.service-public.gouv.fr/particuliers/vosdroits/F12544) | extraits | articles |
| `siegeauto` | Sécurité routière | [Bien installer son enfant en voiture](https://www.securite-routiere.gouv.fr/sites/default/files/2024-11/depliant_siege_auto.pdf) | extraits | articles |
| `cyclone` | Météo-France | [La Réunion : conseils en cas de vigilance](https://vigilance.meteofrance.fr/fr/la-reunion) | extraits | articles |
| `arsmere` | ARS La Réunion | [Feuille de route Santé de la mère et de l’enfant 2026-2027](https://www.lareunion.ars.sante.fr/system/files/2026-06/FR%20SANTE%20MERE%20ENFANT%202026-2027.pdf) | directe | articles |
| `pmi` | Département de La Réunion | [La protection maternelle et infantile](https://www.departement974.fr/sites/default/files/depliant-pmi-actions.pdf) | directe | articles |
| `msd` | Manuel MSD | [Stades du développement du fœtus](https://www.msdmanuals.com/fr/accueil/probl%C3%A8mes-de-sant%C3%A9-de-la-femme/grossesse-normale/stades-du-d%C3%A9veloppement-f%C5%93tal) | extraits | articles, organes |
| `chcoeur` | Embryology.ch | [Universités suisses, cloisonnement du cœur](https://www.embryology.ch/fr/organogenese/systeme-cardiovasculaire/cloisonnement-du-coeur/) | directe | organes |
| `chnaissance` | Embryology.ch | [Universités suisses, modifications à la naissance](https://www.embryology.ch/fr/organogenese/systeme-respiratoire/modifications-naissance/) | directe | organes |
| `chintestin` | Embryology.ch | [Universités suisses, intestin moyen](https://www.embryology.ch/fr/organogenese/systeme-digestif/intestin-moyen/) | directe | organes |
| `chrein` | Embryology.ch | [Universités suisses, système urinaire](https://www.embryology.ch/fr/organogenese/systeme-urinaire/preambule/) | directe | organes |
| `chcerveau` | Embryology.ch | [Universités suisses, développement du télencéphale](https://www.embryology.ch/fr/organogenese/systeme-nerveux/developpement-du-telencephale/) | directe | organes |
| `embryo68` | NCBI Bookshelf | [Embryologie, semaines 6 à 8](https://www.ncbi.nlm.nih.gov/books/NBK563181/) | extraits | articles, organes |
| `embryotube` | NCBI Bookshelf | [Embryologie, tube neural](https://www.ncbi.nlm.nih.gov/books/NBK542285/) | extraits | articles, organes |
| `embryopoumon` | NCBI Bookshelf | [Embryologie, poumons](https://www.ncbi.nlm.nih.gov/books/NBK544372/) | extraits | articles, organes |
| `embryorein` | NCBI Bookshelf | [Embryologie, reins](https://www.ncbi.nlm.nih.gov/books/NBK547747/) | extraits | articles, organes |
| `plis` | PubMed Central | [Formation des plis du cerveau](https://pmc.ncbi.nlm.nih.gov/articles/PMC12106832/) | extraits | articles, organes |
| `audition` | PubMed Central | [Développement de l’audition avant la naissance](https://pmc.ncbi.nlm.nih.gov/articles/PMC10116668/) | extraits | articles, conseils, organes |
| `intestin` | PubMed Central | [Développement de l’intestin moyen](https://pmc.ncbi.nlm.nih.gov/articles/PMC6549455/) | extraits | organes |

## Repères chiffrés vérifiés
- Terme : 41 SA, soit 287 jours après le premier jour des dernières règles.
- Suivi : 7 consultations et 3 échographies. Prise en charge à 100 % à partir du 6e mois.
- Déclaration de grossesse avant la fin du 3e mois. Entretien prénatal précoce obligatoire.
- Trisomie 21 : dépistage entre 11 SA et 13 SA + 6 j.
- Diabète gestationnel : test entre 24 et 28 SA en présence d’un facteur de risque.
- Vaccins : coqueluche de 20 à 36 SA, virus respiratoire syncytial de 32 à 36 SA en saison.
- Congé maternité : 16, 26, 34 ou 46 semaines selon la situation.
- Congé de paternité : 25 jours, 32 en cas de naissances multiples, dont 4 obligatoires.
- Congé supplémentaire de naissance : 1 ou 2 mois par parent depuis le 1er juillet 2026.
- Déclaration de naissance : 5 jours.
- Vaccins contre la grippe et le Covid-19 : recommandés en saison, à tout terme (Santé publique France, 2026).
- Entretien postnatal précoce : obligatoire, de la 4e à la 8e semaine. Examen postnatal : dans les 8 semaines.
- Mouvements du bébé : une diminution doit faire consulter ; le compte systématique n’est pas recommandé (HAS, 2005, grade A).
- Caféine : 200 mg par jour au plus.

- Fièvre : avis médical au-dessus de 38 °C pendant la grossesse (Ameli, « Quand consulter et comment calmer la toux ? »).
- Aliments enrichis en phytostérols : déconseillés sans avis médical (Anses, Manger Bouger).
- Prématurité : avant 37 SA. Extrême avant 28 SA, grande de 28 à moins de 32 SA, modérée de 32 à moins de 34 SA, tardive de 34 à moins de 37 SA (HAS). L’OMS regroupe les deux dernières.

## Après la naissance
- Vaccins : calendrier 2026, schéma général, applicable à La Réunion. Aucun rattrapage calculé.
- Examens de l’enfant : vingt examens obligatoires jusqu’à 16 ans.
- Couchage : sur le dos, matelas ferme, lit à barreaux, turbulette, rien d’autre, 18 à 20 °C, chambre des parents six mois.
- Fièvre avant 3 mois : consultation le jour même.
- Entretien postnatal : de la 4e à la 8e semaine. Consultation : six à huit semaines après la naissance.
- **Courbes de croissance** : non intégrées. La licence de réutilisation des courbes du carnet de santé n’a pas pu être vérifiée.

## Modèles 3D, organes et échographies
Images originales produites par script dans Blender, sans photographie, scanner ni modèle tiers. Elles montrent des proportions moyennes et simplifiées. **Aucun anatomiste, échographiste ou obstétricien ne les a validées.** Les animations sont artistiques.

## Croissance
- **Poids** : équation de Hadlock et coll., *Radiology*, 1991 ([résumé](https://pubmed.ncbi.nlm.nih.gov/1887021/)) : ln(poids) = 0,578 + 0,332 × SA − 0,00354 × SA². De 35 g à 10 SA à 3 619 g à 40 SA, avec un écart-type de 12,7 %. Les valeurs de 41 et 42 SA sont des arrondis prudents.
- **Taille** : ordres de grandeur usuels, non rattachés à une publication unique. Longueur tête-fesses jusqu’à 19 SA, tête-talons ensuite.

## Moins solidement établi
Le développement semaine par semaine s’appuie sur des repères d’embryologie courants. Les dates d’apparition d’un sens ou d’un mouvement varient selon les auteurs et les grossesses.

## Prénoms
Les origines et significations suivent les étymologies généralement admises. Elles sont données à titre indicatif.
