# TiBaBa : consignes pour les agents

App iOS native de suivi de grossesse, en français, hors ligne et sans collecte. Lire `HANDOFF.md` avant de reprendre le travail, `PROGRESS.md` pour l’état réel.

## Commandes
- Moteur, sous Linux ou macOS : `swift test --package-path Packages/TiBaBaCore`
- Projet Xcode (non versionné) : `xcodegen generate`, puis ouvrir `TiBaBa.xcodeproj`
- Contenus : modifier `Tools/content/*.txt`, puis `python3 Tools/content/build_content.py`. Ne jamais modifier les JSON à la main.
- Images 3D : `python3 Tools/props.py nom` et `python3 Tools/build_baby.py` (demande `bpy`).

## Règles
- **Médical et administratif** : aucune affirmation sans source officielle. Chaque contenu porte un identifiant de `Sources.swift`, consigné dans `SOURCES.md`. Ne rien inventer.
- **Jamais dans le dépôt** : donnée réelle, photo, certificat, profil, clé, jeton. Les essais utilisent `DemoData.swift`.
- Une taille ou un poids affiché est une moyenne, et l’écran doit le dire.
- Pas de dépendance externe, de requête réseau, de publicité ou de mesure d’audience.
- Toute évolution de `Models.swift` crée un nouveau `SchemaVn` et une étape de migration. Ne jamais modifier `SchemaV1` après la version 1.0.0.
- Une base illisible n’est jamais effacée automatiquement.
- Texte sur fond : contraste d’au moins 4,5:1, vérifié par `testTextContrast`.
- Vérifier les écrans en clair, en sombre, sur petit écran et en grand texte (`ios-screenshots.yml`) avant de conclure.
