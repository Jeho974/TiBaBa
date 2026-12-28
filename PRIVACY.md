# Confidentialité

**TiBaBa ne collecte rien.** L’app n’a ni compte, ni serveur, ni publicité, ni mesure d’audience, ni dépendance externe. Elle n’émet aucune requête réseau : seuls les liens que vous ouvrez passent par votre navigateur.

| Donnée | Où | Protection |
|---|---|---|
| Datation, rendez-vous, journal, listes, prénoms | Base locale | Chiffrement iOS lorsque l’iPhone est verrouillé |
| Photos et documents | Base locale | Idem. Photos redimensionnées, position GPS retirée |
| Terme et prochain rendez-vous pour les widgets | Fichier du groupe d’apps | Lisible après le premier déverrouillage. Mode discret disponible |
| Enfants, soins, croissance, vaccins, rétablissement | Base locale | Chiffrement iOS lorsque l’iPhone est verrouillé |
| Âge de bébé et, avec votre accord, heures des derniers soins pour les widgets | Fichier du groupe d’apps | Jamais le prénom, ni les quantités, ni les notes |
| Tétée ou sommeil en cours | Préférences locales | Effacé à la fin |
| Séance ou contraction en cours | Préférences locales | Effacée à la fin |

## Autorisations
Demandées uniquement à l’activation de la fonction : notifications, Calendrier, Santé, appareil photo, Face ID. La photothèque passe par le sélecteur Apple, sans accès général.

## Notifications et écran verrouillé
Les notifications ne contiennent aucun intitulé de rendez-vous. Après la naissance, les rappels restent neutres : ni prénom, ni nom de vaccin. L’activité en direct des soins n’existe que si « Soins de bébé sur l’écran verrouillé » est activé ; ce réglage est éteint au départ. Le raccourci Siri « Mon terme » exige un iPhone déverrouillé.

## Sauvegardes et exports
La base peut faire partie de la sauvegarde de l’iPhone, selon vos réglages Apple. Les exports JSON, CSV et PDF sont en clair : gardez-les dans un endroit sûr. Depuis la 1.0.2, la sauvegarde JSON contient aussi les photos et les documents ; depuis la 2.0, les enfants et leurs soins. Les copies préparées pour un partage sont chiffrées par iOS, puis effacées de l’app au retour après une heure ou au lancement suivant.

## Effacement
Un enfant et ses soins peuvent être supprimés séparément. « Effacer toutes mes données » supprime la base, les préférences, les fichiers temporaires, les rappels et l’activité en direct. Les éléments copiés dans Calendrier ou Santé se suppriment dans ces apps.

## Dépôt public
Les tests et les captures utilisent des données fictives. Aucune photographie réelle n’est présente.
