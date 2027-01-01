# Trains, camions et bus

Demande d'Axel (01/01/2027) : des trains pour acheminer des matières ou commercer, des locomotives et des wagons de
toute sorte, des gares, et des gares routières pour les camions et les bus.

Tout le contenu est dans `data/transports.json`. Code : `scripts/transports.gd` (ce qui est porté, payé, vendu),
`voies_ferrees.gd` (les trains), `transport_routier.gd` (les camions et les bus), `fenetre_transports.gd` (la fenêtre).

## Comment on s'en sert

1. Bâtir une **gare** (chemin de fer) ou une **gare routière** (moteur à explosion).
2. Tirer du doigt des rails ou une route jusqu'à un **arrêt** : houillère, haut fourneau, puits de pétrole, quai de
   marchandises, autre gare, arrêt de bus, ville voisine.
3. La ligne s'ouvre avec une première rame offerte. Toucher la gare pour la composer : ajouter ou retirer des
   wagons, changer de machine, choisir ce qu'on charge, ce qu'on vend et ce qu'on rapporte, arrêter la ligne.

Ce qu'on retire va au dépôt et en ressort sans rien payer. Une machine sans carburant ou sans courant reste à quai, et
la fenêtre dit pourquoi.

## Les machines, dans l'ordre de l'histoire

| Machine | Savoir | Tire | Il lui faut |
|---|---|---|---|
| Locomotive à vapeur | chemin de fer | 5 wagons | houille |
| Locomotive électrique | électricité | 7 | courant |
| Locomotive diesel | moteur à explosion | 8 | pétrole |
| Train à grande vitesse | transistor | 5 voitures à lui | courant |

Wagons : tombereau, ranchers, couvert, bestiaux, voyageurs, postal (télégraphe), citerne (pétrole), voiture en acier et
frigorifique (électricité), porte-conteneurs et voiture à grande vitesse (transistor).

Camions : bâché, benne, ridelles, citerne, bétaillère, frigorifique (aluminium), semi-remorque (transistor). Autobus d'un
arrêt à l'autre, autocar jusque chez les voisins.

## Ce que ça rapporte

- **Une mine, un puits** : ses mineurs sortent plus, le surplus attend sur le quai (120 au plus) et n'arrive à la cité
  que si un train ou un camion vient le chercher. Le haut fourneau reçoit son minerai et sa houille de la même façon.
  Cela remplace l'ancien « +50 % » que donnait une voie même sans wagon utile.
- **Le quai de marchandises**, posé loin de la ville : bois, pierre, argile, minerai, houille ou vivres, selon ce qui
  l'entoure. On choisit une seule chose à la fois.
- **Un voisin** : on lui vend une matière, on rapporte la sienne pour la même valeur, au prix des caravanes. Livrer
  toujours la même chose le lasse ; l'envie revient en un jour et demi. La cité garde toujours un quart de son stock.
- **Les voyageurs** attirent des habitants, la poste fait mieux vendre, les bus font gagner du temps aux ouvriers.

## Choix faits à la place d'Axel

- La première rame d'une ligne est offerte, pour que les voies déjà posées roulent comme avant.
- Dès les premiers moteurs, les routes tirées par le joueur se couvrent de goudron, sans rien coûter. Les rues entre
  les maisons gardent leurs pavés.
- Un seul train par groupe de voies reliées : il sert les lignes à tour de rôle. Il faut une voie à part pour deux trains
  en même temps.
- Camions et trains laissent passer les gens ; les camions attendent le train au passage à niveau.

## Vérifier

`tests/test_transports.gd`, `tests/test_chemin_de_fer.gd`, `tests/capture_transports.gd`. Dessins :
`outils/assets_train.py` (et `assets_vehicules.py`), `outils/assets_gares_route.py`.
