# Avancement

État au 29 décembre 2026, version 2.0.0 publiée.

## Les seize évolutions de la 2.0
| Évolution | État |
|---|---|
| Bébé en 3D, 42 semaines | 42 modèles USDZ animés, chargés à la demande, image de secours |
| Animations du bébé | Activables, pause, retour au départ ; arrêtées par « Réduire les animations » |
| Apparence du bébé | Teinte, yeux, duvet et lumière, facultatifs, présentés comme esthétiques |
| Organes et anatomie | 9 systèmes, 50 étapes sourcées, transparence, isolement, comparaison |
| Galerie d’échographies | 18 repères pédagogiques dessinés pour l’app, séparés des échographies personnelles |
| Tailles comparées | 63 objets : fruits, légumes, animaux |
| Histoires du jour | Composées chaque jour à partir des contenus sourcés, une par thème |
| Conseils | 294, un par jour de grossesse |
| Bibliothèque | 241 articles, recherche, filtres, favoris, temps de lecture, source et statut de validation |
| Déclaration de naissance | Confirmation manuelle, archive, jumeaux, annulation |
| Rétablissement de la mère | Notes, graphiques, rendez-vous, signes qui doivent faire appeler |
| Allaitement et biberons | Minuteur par sein, tirage, biberon, historique, export |
| Changes | Saisie en deux touches, résumé sur 24 heures |
| Sommeil de bébé | Minuteur et historique, règles de couchage |
| Croissance | Mesures et courbes, sans percentile |
| Vaccins et examens | Calendrier français 2026, vingt examens, rendez-vous |

## Vérifications
| Élément | Vérification |
|---|---|
| Moteur, contenus, migration, sauvegarde | 73 tests sous Linux |
| Compilation, installation et lancement (iOS 26, simulateur) | `ios-ci.yml` |
| Application et parcours, iOS 26 | `ios-tests.yml` : 43 tests unitaires et 35 parcours, aucun échec |
| Application et parcours, iOS 18 | `ios-compat.yml` : 43 tests unitaires et 35 parcours, aucun échec |
| Choix de la teinte en très grand texte, iOS 26 | `testSkinChoiceInLargeText`, ajouté après la 2.0.0 : 80 choix sur 80 |
| Ouverture des organes répétée, iOS 18 | 123 sur 123 depuis la correction d’un arrêt de l’app (deux arrêts sur environ 80 avant) |
| Chargements 3D en rafale, iOS 18 | 600 scènes de suite sans arrêt, aucune ne reste en mémoire. L’ancien code s’est arrêté lors d’une série sur deux : l’essai détecte le défaut, mais pas à coup sûr |
| Passage d’une base 1.0.2 à la 2.0 sans perte | `testMigrationFrom102KeepsEverything` |
| Écrans en clair, sombre, petit écran et grand texte | Captures relues (`ios-screenshots.yml`) |
| Archive et IPA non signés | `ios-release.yml` |

## Performances
Mesurées sur les simulateurs de GitHub, en configuration Debug. Aucun iPhone réel n’a été mesuré. L’IPA grossit de 21 Mo, à cause des modèles 3D et des images.

| Mesure | 1.0.2 | 2.0.0 |
|---|---|---|
| Lancement, moyenne de trois | 4,36 s | 4,34 à 4,87 s selon les passages |
| IPA non signé | 27 Mo | 48 Mo |
| Chargement d’un modèle 3D (6, 12, 24, 40 SA) | non mesuré | 0,09 à 0,15 s |
| Ouverture de l’écran Bébé jusqu’au modèle visible | non mesuré | 1,2 à 2,9 s |
| Mémoire avant puis après les 42 modèles | non mesuré | 147 puis 151 Mo |
| Cinq recherches dans la bibliothèque | sans objet | 0,25 à 0,30 s (0,70 s avant optimisation) |

## Fait, mais à vérifier sur un iPhone réel
Face ID, Santé, Calendrier, appareil photo, réception des notifications, activités en direct et Dynamic Island, Siri, widgets sur l’écran d’accueil, fluidité et chauffe de la 3D. Aucun iPhone n’a été essayé.

## Reste à faire
- **Relecture par un professionnel de santé** des articles, des conseils, des signes d’alerte et des calendriers. Aucune n’a eu lieu.
- **Relecture anatomique** des 42 modèles et des organes par une personne qualifiée. Aucune n’a eu lieu.
- Relire en entier les pages connues seulement par extraits (liste dans `docs/AUDIT.md`) : Ameli, NCBI, Anses et d’autres refusent la lecture automatique.
- Signature et installation (voir README). La voie GitHub Actions signée n’a jamais été exécutée.

## Limites assumées
- Pas d’app Apple Watch ni de synchronisation entre deux parents : hors du périmètre de la 2.0.
- Le bébé 3D est une représentation artistique, pas une image médicale. Ses gestes sont décoratifs.
- Tailles et poids sont des moyennes. La croissance de l’enfant s’affiche sans percentile : la courbe du carnet de santé fait foi.
- Calendrier et Santé ne sont pas réactivés par une restauration : ils dépendent d’autorisations propres à chaque iPhone.
- Les sens des prénoms sont donnés à titre indicatif et n’ont pas été vérifiés un par un.
