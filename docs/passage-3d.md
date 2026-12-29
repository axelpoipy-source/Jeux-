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
| `mains_3d.gd` | ce qu'on tient : poing fermé, outil, arc et flèche, panier qui pend, torche |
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

Outils en main et gestes : `tests/capture_gestes_3d.gd`.

`outils/film3d.gd` mène le héros par la manette, jamais en appelant `_marcher` : le jeu le fait déjà avancer, il irait deux fois trop vite et l'image le rattraperait par bonds (Axel, 29/12 : « il y a des gros à-coups »). `SUIVRE=1` écrit sa place à chaque image : un saut de vitesse d'une image à l'autre est un à-coup. `APERCU=60` ne garde qu'une image sur soixante.

## Fluidité

- Rien de ce qui bouge ne se compte à l'horloge (`Time.get_ticks_msec`) : une image lente casserait l'élan. Le héros, son corps et la caméra avancent du même `Cadence.pas(delta)`.
- « allege » de `data/vue3d.json` : un appareil qui peine passe de palier en palier à une image plus légère.
- « devant » : un arbre entre la caméra et le héros s'efface tout entier, en fondu (`decor_3d._degager_la_vue`).
- « heures » : le jour du jeu commence à l'aube, celui des « moments » à minuit.
- Le paysage se bâtit derrière la cinématique (`vue_3d.preparer`).

## Version d'essai

Exporter le préréglage Web avec `custom_features="essai3d"` : la 3D s'ouvre seule et la sauvegarde est à part (`user://essai_3d.json`). Le `.pck` passe 100 Mo, limite d'un fichier sur GitHub : le couper en morceaux de 40 Mo que la page recolle (`outils/couper_essai.py`). Elle va dans `essai-3d/`, jamais à la racine.

## Ce qui reste

Voir `docs/dette.md`, « Passage en 3D ».

## Les feuilles (29/12, Axel : « elles sont pas belles du tout, elles sont pas détaillées »)

Chaque feuille est dessinée avec ses nervures, ses dents et sa tige : `outils/modeles3d/feuilles_peintes.py` peint la
planche `assets/modeles/feuilles.png` (14 rameaux, 8 feuilles seules). Une espèce choisit son rameau dans `SORTES`
(`flore.py`) ; les tas, les lits, le lierre et l'abri prennent une feuille seule (`feuilles(…, sorte="f_chene")`). Un modèle
sans feuille peinte n'a pas de seconde place de texture (UV2) : rien ne change pour lui. Leurs bords, comme ceux de l'herbe,
sont adoucis sur l'image finie par `lissage.gdshader` (`vue_3d._lisser`), car le lissage du moteur ne les voit pas.
