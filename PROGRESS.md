# Avancement

État au 28 décembre 2026, version 1.0.2 (branche de travail ; dernière version publiée : 1.0.1).

## Fait et vérifié
| Élément | Vérification |
|---|---|
| Moteur de datation, congés, croissance, contenus | 51 tests sous Linux |
| Compilation, installation et lancement (iOS 26.5, simulateur) | `ios-ci.yml` |
| iOS 18 (simulateur) : 25 tests unitaires et 19 parcours | `ios-compat.yml` |
| Persistance, sauvegarde, effacement, PDF, rappels, contrastes, liens | 25 tests unitaires de l’app |
| Parcours principaux et audit d’accessibilité | 19 tests d’interface |
| Écrans en clair, sombre, petit écran et grand texte | Captures relues une à une |
| Archive et IPA non signés | `ios-release.yml` |
| Release `v1.0.1` publiée | IPA et archive retéléchargés, empreintes conformes |

## Fait, mais à vérifier sur un iPhone réel
Face ID, Santé, Calendrier, appareil photo, réception des notifications, activité en direct et Dynamic Island, Siri, widgets sur l’écran d’accueil, fluidité de la 3D. Les simulateurs iOS 18 et iOS 26.5 ont été essayés, aucun iPhone.

## Reste à faire
- **Relecture par un professionnel de santé** avant toute diffusion publique.
- Relire en entier les pages d’Ameli, de l’Anses, le calendrier vaccinal du ministère et la page « Chikungunya et grossesse » de l’ARS : ces sites refusent la lecture automatique (voir `SOURCES.md`).
- **Audit du 28 décembre 2026, points non traités** : revue spécialisée des modèles 3D et revue clinique (personnes qualifiées requises), partage entre deux iPhone (compte Apple Developer payant), mode après la naissance et mode pause (à concevoir).
- Signature et installation (voir README). La voie GitHub Actions signée n’a jamais été exécutée.
- Synchronisation avec le deuxième parent : étudiée dans `ARCHITECTURE.md`, non activée. Elle demande un compte Apple Developer payant. Aujourd’hui, le partage se fait par un résumé envoyé à la main.
- En très grand texte, le bouton « Mes questions » de l’écran Consultation se coupe sur trois lignes.

## Limites assumées
- Le bébé 3D est une représentation artistique, pas une image médicale.
- Tailles et poids sont des moyennes. Le développement semaine par semaine n’est pas rattaché à une source officielle unique.
- Calendrier et Santé ne sont pas réactivés par une restauration : ils dépendent d’autorisations propres à chaque iPhone.
- Les sens des prénoms sont donnés à titre indicatif et n’ont pas été vérifiés un par un.
