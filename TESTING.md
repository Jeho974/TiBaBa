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
| Accueil, onglets, semaine, rendez-vous, journal, mouvements, contractions, listes, prénoms, recherche, effacement | `FlowTests` |
| Descriptions VoiceOver, zones tactiles, très grand texte, temps de lancement | `FlowTests` |

L’app ne fait aucune requête réseau : tous les parcours sont donc des essais hors ligne.

## Workflows

| Fichier | Déclenchement | Produit |
|---|---|---|
| `ios-ci.yml` | push, pull request | Tests du moteur sous Linux, compilation, installation et lancement |
| `ios-tests.yml` | push, pull request | Tests unitaires et parcours, rapports `.xcresult` |
| `ios-screenshots.yml` | push sur l’interface | Captures en clair, sombre, petit écran et grand texte |
| `ios-release.yml` | tag `v*.*.*`, manuel | Archive, IPA non signé, release |

## Arguments de lancement
- `-demo` : données fictives en mémoire, date fixée au 14 septembre 2026. `-demoWeek 34` choisit la semaine.
- `-uitest` : base vierge en mémoire, sans verrouillage.
- `-open agenda` : ouvre un écran (voir `AppModel.open`).

## Non testé automatiquement
À vérifier sur un iPhone réel : Face ID, Santé, Calendrier, appareil photo, réception d’une notification, activité en direct, Siri et fluidité 3D.
