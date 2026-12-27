# Avancement

État au 27 décembre 2026, version 1.0.0.

## Fait et vérifié
| Élément | Vérification |
|---|---|
| Moteur de datation, congés, croissance, contenus | 45 tests sous Linux |
| Compilation, installation et lancement (iOS 26.5, simulateur) | `ios-ci.yml` |
| Persistance, sauvegarde, effacement, PDF, rappels, contrastes, liens | Tests unitaires de l’app |
| Parcours principaux et audit d’accessibilité sur dix écrans | 14 tests d’interface |
| Écrans en clair, sombre, petit écran et grand texte | Captures relues une à une |
| Archive et IPA non signés | `ios-release.yml` |

## Fait, mais à vérifier sur un iPhone réel
Face ID, Santé, Calendrier, appareil photo, réception des notifications, activité en direct et Dynamic Island, Siri, widgets sur l’écran d’accueil, fluidité de la 3D. L’app cible iOS 18, mais seul iOS 26.5 a été essayé.

## Reste à faire
- **Publier la release** : le tag `v1.0.0` n’est pas encore posé, car la session de développement ne pouvait pousser que sur sa branche. Sur GitHub, *Releases*, *Draft a new release*, créer le tag `v1.0.0` sur la branche `claude/gracious-volta-rpkpwy`, puis publier : `ios-release.yml` y ajoute l’archive et l’IPA.
- Fusionner la branche dans `main`, qui ne contient que le premier commit.
- **Relecture par un professionnel de santé** avant toute diffusion publique.
- Relire en entier les pages d’Ameli, de la HAS et de Service-Public : elles n’étaient pas accessibles pendant le développement, seuls des extraits de recherche l’étaient (voir `SOURCES.md`).
- Signature et installation (voir README). La voie GitHub Actions signée n’a jamais été exécutée.
- Synchronisation avec le deuxième parent : étudiée dans `ARCHITECTURE.md`, non activée. Elle demande un compte Apple Developer payant. Aujourd’hui, le partage se fait par un résumé envoyé à la main.

## Limites assumées
- Le bébé 3D est une représentation artistique, pas une image médicale.
- Tailles et poids sont des moyennes. Le développement semaine par semaine n’est pas rattaché à une source officielle unique.
- L’export ne contient ni photos ni documents. L’album PDF conserve les photos.
- Les sens des prénoms sont donnés à titre indicatif et n’ont pas été vérifiés un par un.
