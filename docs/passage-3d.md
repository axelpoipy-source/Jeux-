# Passage du jeu en 3D (décision d'Axel, 29/12)

« On va passer le jeu complet en 3D », dans un style « cartoon pour adultes » : reflets, ombres, ciel, beaucoup de détails, animations propres, aucun pixel, aucune saccade, et pour chaque chose une forme de contact à la forme du modèle, jamais un cube.

## Le principe

Toutes les règles du jeu restent celles de la carte à plat (16 unités = 1 mètre). Cette carte vit sur un calque qu'on ne dessine plus ; `scripts/vue3d/` montre la même chose en 3D. On l'ouvre par `-- vue3d`, par `?vue3d` dans l'adresse, ou par `forcer_3d = true` dans un test. Elle est éteinte par défaut tant qu'Axel ne l'a pas validée.

| Fichier | Rôle |
| --- | --- |
| `vue_3d.gd` | la caméra, la lumière, le ciel, les morceaux de terrain, qui est montré |
| `terrain_3d.gd` | un morceau : sol, eau, herbe, décor immobile |
| `decor_3d.gd` | tout le décor immobile, une espèce = un seul tracé, trois niveaux de détail |
| `acteur_3d.gd` | ce qui vit ou change : gens, bêtes, feux, bâtiments, chantiers |
| `demarche_3d.gd` | la marche des gens, continue de la flânerie au sprint |
| `echine_3d.gd` | le dos des bêtes, qui suit leurs virages |
| `batis_3d.gd` | clôtures, portes, champs, ponts, plan qu'on tient |
| `formes_3d.gd` | les contours vrais : ce qu'on voit est ce qu'on touche |

Réglages : `data/vue3d.json`. Longueur des pas : `data/vue3d_allures.json`. Contours : `data/vue3d_empreintes.json`.

## Les modèles

Faits par code dans `outils/modeles3d/`, un fichier par famille (`flore`, `faune`, `gens`, `roches`, `prehistoire`, `village`, `divers`), chacun s'appelle `python <famille>.py dossier [noms]` ; copier ensuite les `.glb` dans `assets/modeles/`. Un modèle qui porte l'identifiant d'un objet, de son espèce ou de sa catégorie est pris tout seul ; sinon « modeles » de `data/vue3d.json`. Suffixes : `_moyen` et `_loin` (moins de détail), `_f` (fruits), `2` (variante), `_e1` et `_e2` (à moitié plein, plein).

Après tout changement d'un modèle fixe : `python empreintes.py`. Après un changement de geste : `python gens.py`.

## Règles d'Axel

- Aucun pixel, aucun flou, jamais de points à la place d'une transparence : une feuille qui cache le héros disparaît entière.
- Une seule ombre par personne ; près d'un feu, celle du feu l'emporte.
- Un pas vaut un pas : longueur de pas d'une vraie personne à cette vitesse, pieds qui ne glissent pas, passage de la marche à la course qui prend son temps.
- Une bête tourne en avançant, la tête d'abord, ralentit avant un demi-tour, ne pivote jamais sur place en courant.
- Rien ne traverse rien.

## Vérifier

`tests/test_formes_3d.gd` ; images : `tests/capture_3d.gd` (« camp » pose un campement entier) ; film : `outils/film3d.gd`.

## Ce qui reste

Voir `docs/dette.md`, « Passage en 3D ».
