# TiBaBa

Application iPhone qui accompagne la grossesse, la naissance et les premiers mois, entièrement en français. Elle fonctionne hors ligne, sans compte, sans publicité et sans collecte de données.

> TiBaBa informe et organise. Ce n’est pas un dispositif médical et elle ne remplace pas un professionnel de santé. En cas de doute, appelez votre maternité ou le 15.

![Accueil de grossesse, bébé en 3D, organes et guide de la semaine](docs/captures/1.jpg)
![Accueil après la naissance, tétée en cours, croissance et vaccins](docs/captures/2.jpg)

_Captures du simulateur, avec des données fictives._

## Ce que fait l’app

- **Aujourd’hui** : terme en semaines et en jours, taille moyenne de bébé, conseil, prochain rendez-vous, chemin parcouru.
- **Bébé en 3D** : 42 semaines à tourner et agrandir, mouvements, organes, apparence au choix, galerie d’échographies de synthèse.
- **Histoires et bibliothèque** : 294 conseils et 241 articles sourcés.
- **Guide de 1 à 42 SA** : bébé, vous, nutrition, examens, démarches, deuxième parent.
- **Agenda** : mois, semaine et parcours de suivi français, avec les démarches CGSS pour La Réunion.
- **Journal** : humeur, notes, photos, mesures, symptômes, courbes, album PDF.
- **Outils** : mouvements, contractions, valise, achats, projet de naissance, prénoms, congés, signes d’alerte.
- **Après la naissance** : repas, changes, sommeil, croissance, vaccins, rétablissement de la mère, pour un ou plusieurs enfants.
- **iPhone** : widgets, activité en direct, Siri, Face ID, Calendrier, Santé, notifications.

iOS 18 ou plus récent. Swift, SwiftUI, SwiftData, RealityKit et Swift Charts, sans dépendance externe.

## Compiler

Il faut un Mac avec Xcode 26 et [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open TiBaBa.xcodeproj
```

Le moteur de calcul se teste aussi sous Linux : `swift test --package-path Packages/TiBaBaCore`.

Pour parcourir l’app avec des données fictives, ajoutez l’argument de lancement `-demo`, ou `-demo -demoBorn 18` pour la vie avec un bébé de 18 jours.

## Signer et installer

Le fichier `NON-SIGNE.ipa` des releases **ne s’installe pas directement sur un iPhone** : iOS refuse toute app non signée.

### Depuis un Mac, avec un compte Apple gratuit
1. Générez le projet et ouvrez-le dans Xcode.
2. Dans *Signing & Capabilities*, choisissez votre équipe pour `TiBaBa` et `TiBaBaWidgets`.
3. Dans `project.yml`, remplacez `fr.tibaba.app`, `fr.tibaba.app.widgets` et `group.fr.tibaba.app` par des identifiants à vous, puis relancez `xcodegen generate`. Le groupe figure aussi dans `Shared/SharedStore.swift`.
4. Si Xcode refuse une capacité avec un compte gratuit, retirez-la. Sans Santé, l’app fonctionne et seule cette synchronisation disparaît.
5. Branchez l’iPhone, activez le mode développeur, puis lancez l’app.

Avec un compte gratuit, la signature expire au bout de 7 jours. Il faut alors relancer l’installation.

### Avec GitHub Actions et le programme Apple Developer (payant)
1. Créez les identifiants de l’app et du widget, un certificat *Apple Distribution* et deux profils *Ad Hoc*.
2. Dans le dépôt, créez l’environnement protégé `signature-ios`, avec approbation obligatoire et limité aux tags `v*`.
3. Ajoutez-y les secrets `IOS_CERTIFICATE_P12`, `IOS_PROFILE_APP` et `IOS_PROFILE_WIDGETS` (fichiers en base64), `IOS_CERTIFICATE_PASSWORD`, `APPLE_TEAM_ID` et `IOS_IPA_PASSPHRASE` (phrase longue de votre choix).
4. Créez la variable de dépôt `SIGNING_ENABLED` avec la valeur `true`, puis lancez *iOS Release*.
5. Téléchargez l’artefact et déchiffrez-le :

```sh
openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -in TiBaBa-signe.ipa.enc -out TiBaBa.ipa
```

L’IPA signé est chiffré parce que les artefacts d’un dépôt public sont téléchargeables par tout compte GitHub et qu’il contient les identifiants de vos appareils. Cette voie n’a pas encore été essayée, faute de certificat.

Ne déposez jamais un certificat, un profil ou une clé dans le dépôt.

## Documentation

[Architecture](ARCHITECTURE.md) · [Design](DESIGN.md) · [Tests](TESTING.md) · [Sources médicales](SOURCES.md) · [Audit des contenus](docs/AUDIT.md) · [Confidentialité](PRIVACY.md) · [Versions](CHANGELOG.md) · [Avancement](PROGRESS.md) · [Reprise](HANDOFF.md)
