# Reprendre le travail

À lire avec `CLAUDE.md` (règles et commandes) et `PROGRESS.md` (état réel).

## En cinq minutes
1. Lire `ARCHITECTURE.md` pour la carte du code.
2. Lancer `swift test --package-path Packages/TiBaBaCore` : aucun Mac n’est nécessaire.
3. Sans Mac, vérifier la syntaxe de l’app avec `swiftc -frontend -parse` sur les fichiers de `App`, `Shared` et `Widgets`. Les erreurs de types n’apparaissent que dans `ios-ci.yml`.
4. Pousser, puis lire les journaux de *iOS CI*, *iOS Tests* et *iOS Screenshots*.

## Regarder les captures sans télécharger les artefacts
Le journal de *iOS Screenshots* contient chaque image réduite : une ligne `@@IMG nom base64`. Il suffit de décoder ces lignes en JPEG. Les originaux sont dans les artefacts du workflow.

## Pièges connus
- Une classe `@Observable` et `@State` demandent une variable par ligne.
- `ImageRenderer` doit rester sur le fil principal (`AlbumPDF.swift`).
- Une nouvelle poussée annule les workflows en cours sur la branche. Ajouter `[skip ci]` pour un changement de documentation.
- Dans un dépôt public, les artefacts sont téléchargeables par tout compte GitHub. N’y déposer aucun fichier signé en clair.
- RealityKit masque les faces vues de dos. `Tools/build_baby.py` refuse donc un maillage retourné : sans ce contrôle, l’app montre l’intérieur du modèle.

- iOS ignore une feuille demandée avant l’affichage de la fenêtre : `present{}` attend 0,6 s.
- RealityKit rend les teintes en valeurs linéaires : les tests comparent donc des valeurs linéaires.
- Un travail « cancelled » sans étape lancée signifie qu’aucun Mac n’était libre. Relancer avec `gh api -X POST repos/Jeho974/TiBaBa/actions/runs/ID/rerun-failed-jobs`.
- Après une modification de `Tools/content`, lancer `build_content.py` puis `audit.py` : le second refait le tableau de `SOURCES.md` et `docs/AUDIT.md`.
- Ne pas revenir à `Entity(contentsOf:)` asynchrone. Sur iOS 18, RealityKit libère sa demande pendant que le moteur la parcourt (`AssetManager::updateLoadRequests`) et l’app s’arrête, environ une fois sur quarante à l’ouverture des organes. `testRapidLoadingInALiveScene` le provoque parfois, et vérifie qu’une scène fermée quitte la mémoire ; `ios-compat.yml` accepte `only` et `repeat`, et `Tools/ci/crash.py` résume le rapport de plantage.
- Bébé 3D : la semaine et l’organe se chargent en parallèle. `loadOrgans` revérifie le cache après l’attente, sinon deux modèles d’organes s’affichent, dont un non filtré. Le cadrage au-dessus de la carte dépend de `BabyScene.cover`.
- Sur un simulateur neuf, la première ouverture de l’app est très lente : 30,6 s mesurées sur l’accueil, sans 3D, puis 7 à 10 s. Le bébé 3D n’ajoute que 1,2 à 2,3 s. Une capture prise trop tôt montre donc une app figée. Attendre que la charge baisse ne sert à rien : elle reste élevée.
- Un nombre et son unité sont liés par une espace insécable, ajoutée par `build_content.py` et `CareStats`. Un essai qui compare ces textes doit en tenir compte.

## Suite possible
Voir la section « Reste à faire » de `PROGRESS.md`.

## Publier une version
1. Mettre à jour `MARKETING_VERSION` dans `project.yml` et `CHANGELOG.md`, lancer *iOS 18*, regarder les captures, puis fusionner dans `main`.
2. Le commit visé par le tag ne doit pas contenir `[skip ci]` : pour la 1.0.1, il en portait un et la publication n’a pas démarré.
3. Sur GitHub, créer la release avec le tag `vX.Y.Z` sur `main`, son titre et ses notes. Une session cloud ne peut ni pousser de tag, ni modifier une release.
4. `ios-release.yml` y ajoute l’IPA non signé, l’archive et les empreintes. S’il n’a pas démarré, le lancer à la main sur le tag.
