# TiBaBa : consignes pour les agents

App iOS native pour la grossesse, la naissance et les premiers mois, en français, hors ligne et sans collecte. Lire `HANDOFF.md` avant de reprendre le travail, `PROGRESS.md` pour l’état réel.

## Commandes
- Moteur, sous Linux ou macOS : `swift test --package-path Packages/TiBaBaCore`
- Projet Xcode (non versionné) : `xcodegen generate`, puis ouvrir `TiBaBa.xcodeproj`
- Contenus : modifier `Tools/content/*.txt`, puis `python3 Tools/content/build_content.py`. Ne jamais modifier les JSON à la main.
- Audit des sources : `python3 Tools/content/audit.py` après tout changement de contenu.
- Images 3D : `python3 Tools/props.py nom`, `python3 Tools/build_weeks.py` et `python3 Tools/build_organs.py` (demandent `bpy`).

## Règles
- **Médical et administratif** : aucune affirmation sans source officielle. Chaque contenu porte un identifiant de `Sources.swift`, consigné dans `SOURCES.md`. Ne rien inventer.
- **Jamais dans le dépôt** : donnée réelle, photo, certificat, profil, clé, jeton. Les essais utilisent `DemoData.swift`.
- Une taille ou un poids affiché est une moyenne, et l’écran doit le dire.
- Pas de dépendance externe, de requête réseau, de publicité ou de mesure d’audience.
- Toute évolution de `Models.swift` crée un nouveau `SchemaVn` et une étape de migration. Ne jamais modifier `SchemaV1` après la version 1.0.0.
- Aucun changement d’étape de vie sans action explicite. Aucun score, objectif ou diagnostic sur la mère ou l’enfant.
- Rien sur bébé hors de l’app (widget, écran verrouillé) sans `Pref.careOnLock`. Jamais de prénom.
- Une base illisible n’est jamais effacée automatiquement.
- Texte sur fond : contraste d’au moins 4,5:1, vérifié par `testTextContrast`.
- Vérifier les écrans en clair, en sombre, sur petit écran et en grand texte (`ios-screenshots.yml`) avant de conclure.
