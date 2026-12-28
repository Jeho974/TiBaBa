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
| `Widgets` | Trois widgets et l’activité en direct des contractions. |

Le projet Xcode est généré par XcodeGen depuis `project.yml`.

## MVVM
- **Modèle** : `TiBaBaCore` (valeurs immuables) et SwiftData (données durables).
- **Vue-modèle** : `AppModel` (jour courant, navigation, verrouillage, publication vers les widgets), `BabyScene` (scène 3D), et des types purs pour la logique d’écran : `DatingDraft`, `JournalInput`, `LiveKicks`, `ContractionSummary`.
- **Vue** : SwiftUI, avec `@Query` pour lire SwiftData.

Un écran sans logique propre n’a pas de vue-modèle dédié : la logique est dans le moteur, où elle se teste.

## Dates
`Day` est un jour civil sans heure ni fuseau. Tous les termes se calculent en jours entiers depuis `origin`, premier jour théorique des dernières règles. Le changement d’heure ou un voyage ne décale donc jamais le terme.

- Terme français : `origin + 287` jours (41 SA). Option 40 SA : `origin + 280`.
- Conception : `origin + 14`. Semaines de grossesse : SA − 2.
- Mois : mois civils depuis la conception.

## Données
- Base SwiftData locale, dans un dossier protégé (`completeUnlessOpen`). CloudKit est désactivé explicitement.
- Schéma versionné (`SchemaV1`, `SchemaV2`, `TiBaBaMigrations`). `SchemaV2` ajoute `ScanMeasure` et `SavedItem` sans toucher aux modèles existants.
- Restauration : `Backup.validate()`, puis un seul enregistrement. En cas d’échec, le contexte est abandonné et l’interface reconstruite sur un neuf (`AppModel.renewContext`). Ne pas utiliser `rollback()` après des suppressions en cascade, ni un second contexte : les deux font planter SwiftData sous iOS 26.5. Le format 2 lit les fichiers du format 1.
- Verrouillage : `Shield` affiche une fenêtre au-dessus de toute l’app, feuilles comprises.
- Séance de mouvements et contraction en cours sont gardées dans `UserDefaults`, pour survivre à la fermeture de l’app.
- Les widgets lisent un seul fichier du groupe d’apps. Sans groupe signé, l’app fonctionne et les widgets invitent à l’ouvrir.

## 3D
Douze modèles USDZ originaux, sculptés par `Tools/sculpt.py`. RealityKit les charge à la demande et les garde en mémoire. Si le chargement échoue, l’illustration 2D prend le relais.

## Partage entre deux parents (étudié, non livré)
La version 1.0 propose l’espace du deuxième parent sur le même iPhone et l’envoi volontaire d’un résumé. La synchronisation demande un compte développeur Apple payant et un conteneur CloudKit : elle n’est pas activée.

Chemin retenu :
1. SwiftData ne gère pas le partage entre deux comptes iCloud. Utiliser `CKShare` directement, dans une zone privée `Famille`.
2. Partager par catégorie : datation et rendez-vous d’abord. Journal et photos restent privés, sauf choix explicite.
3. Enregistrements identifiés par `uid`, date de modification et marqueur de suppression. Le changement le plus récent l’emporte, sauf pour les notes, conservées en double en cas de conflit.
4. Invitation par `UICloudSharingController`, deuxième parent en lecture seule par défaut.
5. Chiffrer les champs sensibles avec `encryptedValues`.
6. Prérequis : identifiant d’équipe, conteneur `iCloud.fr.tibaba.app`, droits iCloud et notifications distantes, ajout d’un `uid` à tous les modèles (nouveau schéma).
