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
- Fruitiers et buissons à baies : deux lignes d'images, avec fruits puis cueillis. Une fois récoltés, ils restent en place sans leurs fruits jusqu'à la repousse (`animation_epuise` dans l'épuisement).
- Fruits sur le feuillage uniquement, aux couleurs `fruit_1` et `fruit_2` de la palette (rouges froids, distincts du feu).

## Contenu actuel (145 éléments)

| Catégorie | Espèces (nombre de variantes) |
|---|---|
| arbre (45, on les abat) | chêne (4), hêtre, frêne, érable, bouleau, saule pleureur, peuplier, pin sylvestre, sapin, épicéa, acacia parasol, palmier (3 chacun), tilleul, cyprès, arbre mort (2 chacun) |
| fruitier (20, on cueille fruits ou noix) | pommier, poirier, merisier, prunier, noyer, châtaignier, noisetier, figuier, olivier, palmier dattier |
| baies (20, on cueille des baies) | ronce à mûres, framboisier, myrtillier, sureau, groseillier, églantier, genévrier, arbousier, cassissier, argousier |
| rocher (25) | granit, calcaire, rocher moussu, roche plate, grès, basalte, aiguille rocheuse, galets |
| herbe (18) | graminées, herbes hautes, céréales sauvages, herbe sèche, fougère, joncs et massettes, herbe rase d'altitude |
| buisson (9) | buisson, genêt, bruyère, buisson épineux |
| fleur (6) | blanches, roses, jaunes, bleues, mauves, prairie fleurie |
| bois_mort (4) | tronc couché, souche moussue, branches tombées |
