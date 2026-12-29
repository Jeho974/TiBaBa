# Tests

## Lancer
```sh
swift test --package-path Packages/TiBaBaCore          # moteur, Linux ou macOS
xcodegen generate
xcodebuild test -scheme TiBaBa -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGN_IDENTITY=-
```

## Couverture

| Domaine | Où |
|---|---|
| Datation, terme, mois, trimestres, FIV, cycles longs, années bissextiles, fuseaux | `EngineTests` |
| Congés, contractions, mouvements, export JSON et CSV, fichier illisible ou trop récent | `EngineTests` |
| Contenus complets, sources existantes, recherche | `ContentTests` |
| Persistance, migration, base illisible, suppressions en cascade, sauvegarde et restauration, effacement, PDF, volume | `DataTests` |
| Rappels, mesures saisies, liens profonds, illustrations présentes, photos sans GPS, contrastes | `LogicTests` |
| Âge, âge corrigé, soins sur 24 heures, minuit et changement d’heure, chronomètres, vaccins, 294 conseils distincts, articles et références | `ParentTests`, `ContentTests` |
| Migration depuis la 1.0.2, naissance, annulation, jumeaux, grossesse suivante, sauvegarde au format 3 | `DataTests` |
| 42 modèles animés, bornes des mouvements, organes, apparence, navigation après la naissance | `LogicTests` |
| Naissance et annulation, tétée après fermeture de l’app, biberon, change, sommeil, croissance, vaccin, rétablissement, histoires, organes, jumeaux | `FlowTests` |
| Accueil, onglets, semaine, rendez-vous, journal, mouvements, contractions, listes, prénoms, recherche, effacement | `FlowTests` |
| Descriptions VoiceOver, zones tactiles, très grand texte, temps de lancement | `FlowTests` |

L’app ne fait aucune requête réseau : tous les parcours sont donc des essais hors ligne.

## Workflows

| Fichier | Déclenchement | Produit |
|---|---|---|
| `ios-ci.yml` | push, pull request | Tests du moteur sous Linux, compilation, installation et lancement |
| `ios-tests.yml` | push, pull request | Tests unitaires et parcours, rapports `.xcresult` |
| `ios-compat.yml` | manuel, ou changement de version | Tests unitaires et parcours sur iOS 18. `only` et `repeat` répètent un essai instable |
| `ios-screenshots.yml` | push sur l’interface | Captures en clair, sombre, petit écran et grand texte |
| `ios-release.yml` | tag `v*.*.*`, manuel | Archive, IPA non signé, release |

## Arguments de lancement
- `-demo` : données fictives en mémoire, date fixée au 14 septembre 2026. `-demoWeek 34` choisit la semaine.
- `-demoBorn 18` : bébé né il y a 18 jours. `-demoTwins` ajoute un jumeau.
- `-keepTimers` : garde les chronomètres d’un lancement à l’autre.
- `-uitest` : base vierge en mémoire, sans verrouillage.
- `-open agenda` : ouvre un écran (voir `AppModel.open`).

## Non testé automatiquement
À vérifier sur un iPhone réel : Face ID, Santé, Calendrier, appareil photo, réception d’une notification, activités en direct, Dynamic Island, widgets de l’écran verrouillé, Siri et fluidité 3D.

## Incident connu
Le 27 décembre 2026, une exécution des parcours d’interface s’est figée jusqu’à la limite de 60 minutes, sans journal exploitable. La même version de l’app est passée ensuite en entier (14 sur 14). La cause n’est pas établie. Chaque parcours a désormais une limite de durée, pour que le rapport nomme un éventuel blocage.

Un message « Fatal error » de SwiftData fait échouer les tests, même s’il survient après le dernier. Il révélait, pendant la 1.0.2, un arrêt brutal après une restauration.
