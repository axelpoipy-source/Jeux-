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

## Contenu actuel (27 éléments)

| Catégorie | Variantes |
|---|---|
| arbre | chêne, pin, bouleau, saule, palmier dattier, acacia parasol, arbre mort |
| rocher | rocher, rocher moussu, roche plate, bloc de grès, aiguille rocheuse, éboulis |
| herbe | graminées, herbes hautes, herbe sèche, fougère, joncs et massettes |
| buisson | buisson, genêt, ronces, buisson épineux |
| fleur | fleurs blanches, roses, jaunes |
| bois_mort | tronc couché, souche moussue |
