# Port, navires et pêche

Demande d'Axel (24/12) : de grands bateaux d'époque, de guerre ou de commerce, pour aller d'une ville à l'autre quand l'eau les sépare ; des canons sur le côté si l'âge le permet ; un port qui peut être loin de la ville mais relié par une route ; et de petits bateaux de pêche. Tout est réglé dans `data/marine.json`.

## Ce que fait le joueur

- **Bâtir le port** (savoir « Port et barques de pêche ») depuis la vue d'en haut, au bord d'une eau assez grande, même loin de la ville. L'entrepôt reste au sec, seul le ponton avance sur l'eau.
- **Le relier** par une route tracée au doigt : de terre avant les voies pavées, pavée ensuite. Tant que rien ne le relie, il ne sert à rien, et la fenêtre le dit.
- **Mettre un navire en chantier** dans la fenêtre du port. Il se monte sur la cale, puis gagne son mouillage. Il lui faut des marins, un métier de la cité.
- **Pêcher** : les barques sortent seules, relèvent leurs filets et rapportent des vivres.
- **Commercer ou faire la guerre par la mer** : même fenêtre que les caravanes, « par la mer » au lieu de la route. Un navire de commerce compte pour la soute, un navire de guerre pour les soldats.
- **Armer de canons** la caraque et le galion, avec du bronze, du bois et de la poudre noire.

## Les navires

| Navire | Rôle | Savoir | Canons |
|---|---|---|---|
| Barque de pêche | pêche | Port et barques de pêche | non |
| Navire marchand | commerce | Navire marchand | non |
| Trière | guerre | Trière de guerre | non, un éperon |
| Cogue | commerce | Cogue et nef | non |
| Nef de guerre | guerre | Cogue et nef | non, des archers |
| Caraque | commerce | Canons de bord | 10 |
| Galion de guerre | guerre | Canons de bord | 28 |

## Ce qui vient du large

- Les voisins bien disposés envoient leurs navires marchands, avec le navire de leur époque.
- Des pirates peuvent arrêter nos marchands ; l'escorte et les canons les repoussent.
- Un voisin hostile peut attaquer par la mer dès la trière. L'attaque suit les règles des dangers de la cité : annoncée, à la mesure de la cité, jamais mortelle, jamais en créatif. Nos navires au port la défendent. On peut perdre un navire de guerre, jamais le dernier ; qui n'a pas de quoi se battre peut perdre une barque.

## Les gens et les naufrages

Axel, 24/12 : « Les personnes sur le bateau sont pas cohérentes avec ceux sur terre », « quand un bateau coule j'aimerais une animation par bateau, voir plusieurs », « on dirait que les bateaux flottent dans les airs ».

- **À bord, ce sont les gens du jeu** : leurs feuilles, leur taille, leurs teintures, et l'habit de l'époque où l'on vit. L'équipage est une planche à part, posée sur le navire (`sprites/marine/equipages/`).
- **Chaque navire a trois façons de couler** : par la proue, par la poupe, chaviré ou brisé en deux. Il dérive, tourne, puis sombre en neuf secondes. L'équipage saute et nage, l'eau bouillonne, des planches, des tonneaux et des pans de voile remontent. Ce qui a passé la surface se voit à travers l'eau.
- **Qui coule** : un navire ennemi quand notre flotte gagne devant le port, l'un des nôtres dans une défaite, des pirates battus.
- **Dans la fenêtre du port**, les navires sont vus d'en haut comme dans le jeu, la coque dans l'eau, avec écume et sillage ; jamais d'horizon derrière eux.

## Dans le code

- `scripts/marine.gd` : la logique. Il s'inscrit comme moyen de transport « mer » dans `caravanes.porteurs`.
- `scripts/flotte.gd` et `scripts/navire.gd` : ce qu'on voit sur l'eau. Rien n'y est décidé.
- `scripts/fenetre_port.gd` : la fenêtre, faite des pièces de `scripts/fenetre_voisins.gd`.
- `outils/assets_marine.py` : les navires modelés en volume et peints dans tous les caps, l'entrepôt, les tableaux de la fenêtre. Il écrit aussi `data/marine_planches.json`.

- `scripts/naufrage.gd` et `outils/assets_naufrages.py` : les naufrages. Les images viennent des mêmes modèles, vraiment basculés ; à relancer dès qu'un navire change (deux minutes). Réglages : `data/marine.json` « naufrage ».

Ajouter un navire : une ligne dans `data/marine.json` « navires », son modèle dans `NAVIRES` de l'outil, ses façons de couler dans `FACONS`, puis relancer les deux outils. Aucun code de jeu.

Vérifier : `tests/test_marine.gd`, `tests/test_port_rives.gd` ; `tests/capture_marine.gd` (dossier, puis `tactile` pour le téléphone, `mer` pour les voyages et la bataille) ; `tests/capture_naufrages.gd` (images ou film).
