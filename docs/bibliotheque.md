# Bibliothèque d'éléments

La bibliothèque rassemble les éléments où le jeu pioche pour construire ses paysages : arbres, rochers, herbes, buissons, fleurs, bois morts. Planche de toutes les variantes : `outils/planche_bibliotheque.png`.

## Où sont les choses

- Dessins : `outils/bibliotheque.py` (une fonction de dessin par variante, liste `ELEMENTS`).
- Images : `assets/bibliotheque/<catégorie>/<id>.png` (2 images d'animation pour ce qui bouge au vent).
- Déclarations : `data/objets/bibliotheque.json`, généré par le script, avec pour chaque élément sa `categorie` et ses `biomes`. Les arbres sont interactifs (on les abat, ils laissent une souche) ; le reste est du décor.

## S'en servir pour construire un monde

Dans une règle de `data/peuplement/`, on demande une catégorie au lieu d'un objet :

```json
{"categorie": "rocher", "poids": 2}
```

Au chargement, la catégorie est remplacée par toutes ses variantes compatibles avec les biomes de la règle ; le seed tire ensuite la variante posée. Un grès apparaît donc dans le désert et un rocher moussu en forêt, sans rien écrire de plus.

## Ajouter une variante

1. Écrire sa fonction de dessin dans `outils/bibliotheque.py` (palette de l'âge uniquement, tailles multiples de 4).
2. L'ajouter à `ELEMENTS` : identifiant, catégorie, nom, taille, biomes, dessin, animé ou non.
3. Lancer `python3 outils/bibliotheque.py`, puis les tests (`tests/lancer_tests.sh`).

## Règles de dessin

- Arbres : on trace d'abord le tronc et les branches, puis chaque masse de feuilles est centrée sur un bout de branche. Jamais de feuillage qui flotte.
- Fruitiers et buissons à baies : deux lignes d'images, avec fruits puis cueillis. Une fois récolté, l'arbre fruitier reste en place sans ses fruits (`animation_epuise`) ; le buisson disparaît et repousse ailleurs (`data/repousse.json`, Axel, 23/12). Hors saison, les deux se montrent sans fruits ; le buisson se prend quand même, pour ses branches.
- Fruits sur le feuillage uniquement, aux couleurs `fruit_1` et `fruit_2` de la palette (rouges froids, distincts du feu).

## Pas de doublons

Le script compare chaque nouvelle variante aux éléments déjà retenus de sa catégorie (silhouette recadrée, couleurs, taille). Une variante presque identique à une autre est écartée et la liste des écartés s'affiche (seuil `SEUIL_DOUBLON`). Les espèces qui se ressemblaient trop (érable, tilleul, orme, charme, aulne face au chêne ; cyprès face au peuplier ; épicéa face au sapin…) ont été retirées. Les anciens arbres, rochers et herbes de la tranche 0 ont été remplacés par la bibliothèque.

## Contenu actuel

Lancer le script pour le décompte exact (174 éléments au 17/12) : arbres (chêne, hêtre, frêne, bouleau, bouleau nain, saule pleureur, peuplier, pin sylvestre, sapin, mélèze, cèdre, if, acacia, baobab, dragonnier, palmier, arbre mort), fruitiers (pommier, poirier, merisier, prunier, noyer, châtaignier, noisetier, figuier, olivier, dattier), buissons à baies (mûres, framboises, myrtilles, sureau, groseilles, églantier, genévrier, arbousier, cassis, argousier), champignons comestibles à cueillir (cèpe, girolle, coulemelle, pleurote, morille), rochers (granit, calcaire, moussu, lierre, lichens, roche plate, grès, basalte, aiguille, galets), herbes, céréales sauvages, fougères, joncs, plantes d'eau (iris, papyrus, prêle, roseaux à plumet), plantes du désert (cactus cierge, cactus raquette, aloès, agave, euphorbe, palmier nain), buissons (genêt, bruyère, houx, épineux), fleurs (coquelicots, pissenlits, edelweiss, lavande, orchidée…), termitières, fourmilières, bois morts.
