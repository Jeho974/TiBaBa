# Architecture

## Vue d’ensemble

| Élément | Rôle |
|---|---|
| `Packages/TiBaBaCore` | Swift pur, sans UIKit : calculs, plan de suivi, contenus, recherche, export. Testé aussi sous Linux. |
| `Shared` | Couleurs, illustrations, instantané partagé et attributs de l’activité en direct. Commun à l’app et aux widgets. |
| `App/Sources/Data` | Modèles SwiftData, migrations, sauvegarde, effacement, données fictives. |
| `App/Sources/Services` | Notifications, EventKit, HealthKit, PDF, ActivityKit, App Intents. |
| `App/Sources/Design` | Composants visuels. |
| `App/Sources/Features` | Un fichier par domaine. |
| `Widgets` | Quatre widgets et deux activités en direct (contractions, soins). |

Le projet Xcode est généré par XcodeGen depuis `project.yml`.

## MVVM
- **Modèle** : `TiBaBaCore` (valeurs immuables) et SwiftData (données durables).
- **Vue-modèle** : `AppModel` (jour courant, navigation, verrouillage, publication vers les widgets), `BabyScene` (scène 3D), et des types purs pour la logique d’écran : `DatingDraft`, `JournalInput`, `LiveKicks`, `ContractionSummary`.
- **Vue** : SwiftUI, avec `@Query` pour lire SwiftData.

Un écran sans logique propre n’a pas de vue-modèle dédié : la logique est dans le moteur, où elle se teste.

## Étapes de vie
`Journey.stage` vaut `pregnancy` ou `parent`. `RootView` choisit `MainTabs` ou `ParentTabs` et prévient `AppModel.enter`. Rien ne change d’étape sans une action de la personne : `BirthRules` sert à proposer et à refuser une date impossible, jamais à conclure.

- `Birth.declare` archive la grossesse (`PregnancyArchive`), crée les enfants et change d’étape en un enregistrement. `Birth.undo` ne supprime que les enfants nés de cette déclaration. `Birth.startPregnancy` garde enfants et archives.
- Le journal, les photos et les rendez-vous ne sont ni copiés ni déplacés. `LifeLine` dit à quelle grossesse ou à quel âge correspond un jour.
- Les soins portent l’`uid` de l’enfant, sans relation SwiftData : les requêtes restent simples et bornées dans le temps.
- `CareTimers` garde les chronomètres en dates absolues dans `UserDefaults`. Fermer l’app, changer de jour ou de fuseau ne fausse pas la durée.
- `CareStats.split` répartit un sommeil qui passe minuit, avec la durée réelle des jours de changement d’heure.

## Dates
`Day` est un jour civil sans heure ni fuseau. Tous les termes se calculent en jours entiers depuis `origin`, premier jour théorique des dernières règles. Le changement d’heure ou un voyage ne décale donc jamais le terme.

- Terme français : `origin + 287` jours (41 SA). Option 40 SA : `origin + 280`.
- Conception : `origin + 14`. Semaines de grossesse : SA − 2.
- Mois : mois civils depuis la conception.

## Données
- Base SwiftData locale, dans un dossier protégé (`completeUnlessOpen`). CloudKit est désactivé explicitement.
- Schéma versionné (`SchemaV1`, `SchemaV2`, `TiBaBaMigrations`). `SchemaV2` ajoute `ScanMeasure` et `SavedItem`, `SchemaV3` ajoute `Child`, `Journey`, `PregnancyArchive` et les soins, sans toucher aux modèles existants.
- Restauration : `Backup.validate()`, puis un seul enregistrement. En cas d’échec, le contexte est abandonné et l’interface reconstruite sur un neuf (`AppModel.renewContext`). Ne pas utiliser `rollback()` après des suppressions en cascade, ni un second contexte : les deux font planter SwiftData sous iOS 26.5. Le format 3 lit les formats 1 et 2.
- Verrouillage : `Shield` affiche une fenêtre au-dessus de toute l’app, feuilles comprises.
- Séance de mouvements et contraction en cours sont gardées dans `UserDefaults`, pour survivre à la fermeture de l’app.
- Les widgets lisent un seul fichier du groupe d’apps. Sans groupe signé, l’app fonctionne et les widgets invitent à l’ouvrir.

## 3D
42 modèles USDZ originaux, un par semaine, sculptés par `Tools/sculpt.py`, munis d’un squelette par `Tools/rig.py` et exportés par `Tools/build_weeks.py`, qui répare aussi la texture de peau (`Tools/mend_skin.py`). 37 modèles d’organes (6 à 42 SA) viennent de `Tools/build_organs.py`.

- `BabyScene` charge un modèle à la demande et garde les trois derniers. La lecture est directe, sur le fil principal : la lecture asynchrone de RealityKit arrêtait parfois l’app sur iOS 18. Si le chargement échoue, l’illustration 2D prend le relais.
- Les mouvements sont calculés par `BabyMotion`, une fonction pure de la semaine et du temps, puis appliqués aux articulations. Ils sont bornés et testés.
- La teinte, les yeux, les cheveux et la lumière modifient les matériaux : aucun fichier supplémentaire.

## Contenus
Les textes sont dans `Tools/content`. `build_content.py` contrôle et produit les JSON, `audit.py` régénère le tableau de `SOURCES.md` et `docs/AUDIT.md`. Ni l’un ni l’autre n’accepte une référence inconnue.

## Partage entre deux parents (étudié, non livré)
La version 1.0 propose l’espace du deuxième parent sur le même iPhone et l’envoi volontaire d’un résumé. La synchronisation demande un compte développeur Apple payant et un conteneur CloudKit : elle n’est pas activée.

Chemin retenu :
1. SwiftData ne gère pas le partage entre deux comptes iCloud. Utiliser `CKShare` directement, dans une zone privée `Famille`.
2. Partager par catégorie : datation et rendez-vous d’abord. Journal et photos restent privés, sauf choix explicite.
3. Enregistrements identifiés par `uid`, date de modification et marqueur de suppression. Le changement le plus récent l’emporte, sauf pour les notes, conservées en double en cas de conflit.
4. Invitation par `UICloudSharingController`, deuxième parent en lecture seule par défaut.
5. Chiffrer les champs sensibles avec `encryptedValues`.
6. Prérequis : identifiant d’équipe, conteneur `iCloud.fr.tibaba.app`, droits iCloud et notifications distantes, ajout d’un `uid` à tous les modèles (nouveau schéma).
