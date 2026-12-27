# Caravanes de commerce et de guerre

Demande d'Axel (24/12) : sur les routes entre les villes, envoyer et recevoir des caravanes commerciales ou de guerre ; il leur faut un pont pour traverser l'eau. Les navires et le port sont un autre moyen de la même mécanique (« par » : mer).

## Ce que fait le joueur

- Dans la fenêtre d'un voisin, « Envoyer une caravane » (savoir : commerce de l'étain) : il choisit ce qui part (bois, argile, pierre, brique, vivres), ce qui revient (leur spécialité, cuivre, étain, bronze, puis argent et fer), le nombre de chars et l'escorte.
- Un visage souriant marque ce que ce voisin cherche (payé moitié plus cher) ; sa propre spécialité s'y vend à moitié prix. Une bonne entente améliore les prix.
- S'il manque un pont, la fenêtre le dit et « Montrer où » pose une croix sur la carte. Un gué ne suffit pas à un char.
- Piller ou soumettre un voisin suit la même route : l'armée non plus ne passe pas l'eau sans pont.
- Les voisins bien disposés envoient aussi leurs caravanes ; un pont ouvre donc leur commerce.
- Un ennemi, lui, vient même sans pont ni route (Axel, 27/12 : « il doit pouvoir venir ») : à gué, ou sur des radeaux si l'eau est profonde (alors les trois quarts de sa troupe), toujours sans chars ni béliers. Une cité que seuls de tels voisins menacent est attaquée deux fois moins volontiers. C'est le moyen « eau » (`scripts/traversee.gd`, `data/caravanes.json` « traversee »).

## Le voyage

- Le chemin préfère les routes, contourne les maisons, les murs et la rive, et passe par les portes d'une palissade.
- La première caravane ouvre une piste, qui reste au sol, sur la carte, et sans arbre au milieu.
- Sur un long trajet, des brigands peuvent arrêter la caravane : l'escorte les repousse, sinon une part du chargement est perdue. La fenêtre annonce « route sûre », « incertaine » ou « dangereuse ».
- Un pont détruit arrête la caravane devant l'eau jusqu'à ce qu'il soit rebâti.

## Ce qui roule, selon l'époque

| Époque | Commerce | Guerre |
|---|---|---|
| Bronze | char à bœufs à roues pleines | char à deux roues et cheval (savoir : roue) |
| Antiquité (monnaie) | chariot à rayons, amphores | le même, avec un bélier couvert de peaux (fer) |
| Moyen Âge (charrue lourde) | chariot bâché, cheval | le même |

## Pour ajouter un moyen de transport

Un porteur s'inscrit dans `caravanes.porteurs[id]` et répond à `propose`, `itineraire`, `refus`, `peut_venir`, `vitesse`, `charge` et `montrer` (détail en tête de `scripts/caravanes.gd`). Il déclare son nom et son icône dans `data/caravanes.json` « moyens ». Le choix paraît seul dans la fenêtre dès que deux moyens sont possibles.
