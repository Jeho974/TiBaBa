# Design

## Idée
Une présence calme et chaude : la lueur du ventre maternel pour les moments d’émotion, un papier crème pour lire et noter. Le logo est un croissant qui enveloppe un cœur.

## Couleurs
Définies dans `Shared/Palette.swift`, chacune avec sa version sombre.

| Nom | Clair | Sombre | Usage |
|---|---|---|---|
| paper | FBF4EF | 1A1118 | Fond |
| surface | FFFFFF | 281B25 | Éléments posés sur le fond |
| ink / inkSoft | 3E2338 / 755A6C | FBEFEF / C9AEBE | Textes |
| rose, blush | 9E4063, F6DCDA | F2A3BC, 4A2A3A | Actions, bébé |
| mauve, lilac | 745190, E9DDF1 | CDB0E6, 3A2B47 | Vous, deuxième parent |
| clay, sand | 8C5035, EEDFD0 | E9B08F, 3B2D2B | Conseils, démarches |
| sage | 476B51 | A6D0AF | Fait, conseillé |
| alert | B3261E | FF9C92 | Urgence, réservé à cet usage |

Tout couple texte et fond atteint 4,5:1. `testTextContrast` le vérifie dans les deux modes.

## Typographie
New York (sérif d’Apple) pour les titres, les nombres et les récits. San Francisco pour les commandes. Toutes deux suivent la taille de texte choisie dans iOS, sauf quelques nombres décoratifs.

## Principes
- Un écran, une composition : anneau de semaines, frise, courbe, molette, face à face. Pas de grille de cartes identiques.
- Les commandes fréquentes sont à portée du pouce.
- Une phrase courte plutôt qu’un pictogramme obscur.
- Le rouge n’apparaît que pour l’urgence et la suppression.

## Après la naissance
- Les gestes répétés tiennent dans de grands boutons (au moins 100 points de haut), utilisables d’une main.
- Le bouton lune rend tout l’écran sombre pour la nuit, sans changer le réglage de l’app.
- Trois couleurs de données (`careA`, `careB`, `careC`), les mêmes dans tous les graphiques, toujours nommées en légende.
- Aucun objectif, score ni comparaison : l’app dit ce qui a été noté.

## Histoires
Plein écran, une idée par page. Elles n’avancent jamais seules : on touche pour continuer.

## Mouvement et retours tactiles
Flottement lent du bébé, particules, apparition en cascade. « Réduire les animations » les supprime. Vibration à la sélection, au coup compté et à la tâche faite.

## Images
Toutes les illustrations sont originales, produites par script dans Blender : 42 stades de bébé (`sculpt.py`, `rig.py`, `build_weeks.py`), organes (`build_organs.py`), échographies de synthèse (`echo.py`), fruits, légumes, animaux, objets, logo et icône (`props.py`). Aucune ressource ne provient d’une autre app. Les pictogrammes d’interface sont les SF Symbols d’Apple.
