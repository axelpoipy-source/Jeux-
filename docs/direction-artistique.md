# Direction artistique

Palettes, banque de fonds, éléments préfabriqués, monde réactif (voir CLAUDE.md §2 et §6). Rédigée par Claude à la demande d'Axel le 2026-12-17. Ce document contient aussi deux livrables de la phase 0 : la liste des segments de fonds et la table des éléments préfabriqués de la tranche 0.

## Image de référence : le campement à l'aube

Un seul humain accroupi près d'un petit feu, à la lisière d'une plaine. Ciel d'aube froid et bleuté qui vire au rose pâle à l'horizon ; collines en silhouettes désaturées ; le feu est la seule tache d'orange de l'image et attire l'œil. Toute nouvelle génération d'assets est comparée à cette image avant intégration (parade contre la dérive artistique, plan §9).

## Grille et échelle

- Tuiles de 32 × 32 px. Un segment de fonds fait 480 px de large (15 tuiles).
- Résolution interne 960 × 540, affichage en échelle entière (×2 en 1920 × 1080). Filtrage « nearest », aucune interpolation (réglé dans `project.godot`).
- Unités et pixels d'art : le monde se mesure en unités (un segment = 480 unités, 15 tuiles de 32, sol à 270) ; la caméra le montre zoomé ×2. Chaque asset est dessiné en **résolution d'art**, deux pixels par unité : un cadre déclaré 32 × 32 dans `data/` est une image de 64 × 64. `Donnees.texture()` rend chaque texture à sa taille logique. L'interface est agrandie ×2 de la même façon : ses icônes gagnent le même détail.
- Production : `outils/generer_assets.py` dessine soit en taille logique (`nouvelle(w, h)`, puis `sauver()` affine l'image : Scale2x pour adoucir courbes et diagonales, contour d'un pixel fin, arête haute éclairée et arête basse ombrée, grain de matière d'un ton voisin dans la rampe), soit directement en pixels fins (`nouvelle_fine(w, h)` ou `outils/art_fin.py` pour le personnage et les grands animaux, dessinés sur un squelette articulé). Les couleurs restent toujours celles de la palette de l'âge.
- Personnage humain : 16 × 24 px dans un cadre de 32 × 32.
- Contour : sombre de la palette (jamais noir pur), 1 px, uniquement sur les éléments interactifs.

## Palettes par âge

### Préhistoire (palette fermée de 36 couleurs)

| Rôle | Couleurs |
|---|---|
| Nuit et ombres | `#1b1a24` `#2e2b3a` |
| Ciel d'aube | `#3d4a6b` `#6d7a9c` `#c9a9a6` `#e8d8c0` |
| Terre et peaux | `#4a3628` `#6b4f36` `#8f6e4c` `#b89770` |
| Sable (désert) | `#9c7a4e` `#c8a468` `#e2c993` |
| Fruits (baies, pommes, cerises) | `#8a2b3d` `#b8556a` : rouges froids tirant sur le cramoisi, bien distincts de l'orange du feu (ajout du 17/12 pour les fruitiers et buissons à baies) |
| Végétation | `#1c2619` `#2f3d2a` `#4d5e35` `#74824a` `#a3a868` `#c4c27e` (éclat des feuillages, ajout du 17/12 pour la végétation détaillée) |
| Aiguilles de conifères | `#26382f` `#415e4a` : verts froids des sapins, mélèzes et genévriers (ajout du 17/12) |
| Eau | `#3e6a78` `#7fa8ad` |
| Ocre rouge (signaux d'interface) | `#5e1820` `#9a2430` `#c8343c` `#e2766a` : rouge d'ocre cramoisi, froid, loin de l'orange du feu ; sert à la croix rouge qui ferme chaque fenêtre (demande d'Axel du 20/12) |
| Pierre et silex | `#7a7670` `#a8a39a` |
| Roche à l'ombre | `#56534f` |
| Lointains (perspective atmosphérique) | `#5a6684` `#8d93ab` roche ombre/lumière, `#566a6e` `#7f8f84` forêts et alpages au loin, `#aeb6cc` neige à l'ombre (ajout du 17/12 : les montagnes lointaines gardent leurs couleurs, de plus en plus fondues dans l'air, au lieu d'aplats bleu-gris) |
| **Feu (réservé)** | `#ff7a1a` `#ffc24a` `#c2381f`, plus `#fff2c2` (cœur pâle) et `#7e2317` (pointes et braises sombres) pour les flammes animées (ajout du 20/12, `data/palettes/feu.json`, réservés aux images qu'elle liste) |

La palette de référence en machine est `data/palettes/prehistoire.json`. Les trois couleurs de feu sont interdites partout ailleurs que sur le feu, les braises et leur lueur (CLAUDE.md §6). Le test de validation des assets le vérifie.

### Âges suivants

Principe : chaque âge garde la structure (ombres, ciel, terre, végétation, eau, pierre, feu réservé) et y ajoute une famille propre à l'âge : bronze et ocres saturés pour l'Antiquité, pigments d'enluminure pour les âges intermédiaires, suies et briques pour l'industrie, couleurs artificielles pour l'ère moderne, lumières froides pour le futurisme. Chaque palette est fixée au début de la tranche de son âge (plan, phase 5). Antiquité fixée le 18/12 (`data/palettes/antiquite.json`) : bronze (cinq tons du brun sombre au doré, jamais orange vif), patine vert-de-gris, lin écru, laine teinte à la guède (bleu) et à la garance (rouge). L'interface de l'âge du bronze est en métal et tissu : laine à carreaux, toile de lin tendue par des agrafes à spirale, cadre et boutons de bronze riveté (`outils/assets_bronze.py`).

## Banque de fonds assemblables

- Ciel fixe (dégradé d'aube, soleil levant, nuages), puis trois couches : `loin` (montagnes, facteur 0,2, sa propre séquence de segments), `milieu` (collines et arbres lointains, facteur 1,0 : ce sont les segments assemblés du monde, alignés sur le sol pour que le fond corresponde toujours au biome joué), `cadrage` (premier plan devant la couche de jeu, facteur 1,2, très sombre et peu dense ; prévu en phase 2).
- Perspective atmosphérique : plus c'est loin, plus c'est clair et bleuté ; les pentes tournées vers le soleil levant (à droite) reçoivent un liseré rosé.
- Lumière : une teinte ambiante d'aube (`data/ambiance/`) assombrit légèrement la scène ; le feu porte sa propre lumière qui vacille (déclarée dans l'objet `feu_camp`).
- La bande de sol jouable n'est pas peinte dans les fonds : elle est construite en tuiles selon la carte de hauteur du biome (CLAUDE.md §5).
- Liaisons : bords compatibles déclarés dans le JSON, et crêtes de même hauteur aux deux bords de chaque segment d'une couche. Les changements de biome passent par un segment de transition dessiné comme une vraie lisière (arbres qui s'espacent et rapetissent, dunes qui montent de la plaine, herbe qui se raréfie). Plus de voile de brume tramé : testé sur téléphone, il faisait une tache transparente (retour d'Axel du 17/12). Au sol, le changement est progressif (demande d'Axel du 17/12) : jusqu'à 960 unités d'une frontière, des plaques du biome voisin apparaissent dans l'herbe ou le sable, de plus en plus nombreuses en approchant (bruit lent, jamais une trame), et une part des plantes et éléments posés vient du biome voisin. Réglages : `data/biomes` « melange ». La terre profonde garde le biome du segment.

### Segments de la tranche 0

| id | Biome | Bord gauche | Bord droit | Ancrages (x en px, type, usage) |
|---|---|---|---|---|
| `plaine_a` | plaine | universel | plaine_b, plaine_vers_collines, riviere_a | 64 sol déco+inter ; 256 sol inter ; 400 canopée déco |
| `plaine_b` | plaine | universel | plaine_a, plaine_vers_collines, riviere_a | 96 sol inter ; 224 sol déco ; 352 sol inter |
| `collines_a` | collines | collines | collines_b, collines_vers_plaine | 80 sol inter ; 240 crête déco ; 416 sol inter |
| `collines_b` | collines | collines | collines_a, collines_vers_plaine | 48 sol déco ; 192 sol inter ; 320 falaise exploration |
| `riviere_a` | rivière | universel | plaine_a, plaine_b | 112 berge inter (point d'eau) ; 240 gué ; 368 berge déco (roseaux) |
| `plaine_vers_collines` | transition | universel | collines_a, collines_b | 128 sol inter ; 352 sol déco |
| `collines_vers_plaine` | transition | collines | plaine_a, plaine_b, riviere_a | 96 sol déco ; 320 sol inter |

Couche lointaine : `loin_montagnes_a`, `loin_montagnes_b`, `loin_plateau_a`, voisins entre eux sans contrainte.

### Segments du monde sans fin (17/12)

| id | Biome | Contenu | Ancrages |
|---|---|---|---|
| `prairie_mare` | plaine | prairie ; mare peu profonde dessinée en code | sol, berges (roseaux) |
| `fleuve_a` | rivière | rivière profonde qui vient de l'horizon, saules et aulnes de berge | berges (point d'eau, roseaux), sol |
| `lac_a` | lac | collines et forêt sur la rive d'en face, l'eau jusqu'au premier plan | berges aux deux bouts |
| `montagne_a`, `montagne_b` | montagne | massif aux sommets enneigés, couloirs d'ombre, sapins sur les flancs | sol, falaise (grotte), source (source chaude), cascade |
| `ocean_a` | océan | pleine mer jusqu'à l'horizon | aucun |

Couche lointaine ajoutée : `loin_sommets_a` et `loin_volcan_a` (montagne ; le volcan aussi en toundra), `loin_ocean_a` (océan, une île à l'horizon). La lueur du cratère utilise `fruit_1` : les couleurs du feu restent réservées au feu. Dessins dans `outils/assets_monde.py`.

Les données correspondantes vivent dans `data/fonds/prehistoire.json` (format de l'annexe B du plan). Le gué de `riviere_a` doit être accessible depuis le camp de départ : c'est un des critères du test de seed.

## Éléments préfabriqués et règle du plan d'interaction

- **Plan de jeu** : élément interactif, collision, action, couleurs pleines, contour, lueur de sélection au survol.
- **Plan décoratif** : même dessin désaturé de 40 % et sans contour, posé sur une couche de fonds ou de cadrage, sans collision.
- Un élément décoratif ne doit jamais ressembler à s'y méprendre à un interactif à portée du joueur : en cas de doute, il va en couche `milieu`.

### Table de référence de la tranche 0

| id | Asset | Plan | Animation | Action | Ressource | Épuisement |
|---|---|---|---|---|---|---|
| `silex_sol` | silex posé | jeu | statique | ramasser | silex ×1 | disparaît ; un autre paraît ailleurs (2 à 5 jours) |
| `arbre` | arbre feuillu | jeu (déco en fond) | boucle 2 f (feuillage) | abattre | bois ×4, branches ×2 | laisse une souche ; un autre pousse ailleurs (8 à 14 jours) |
| `branches_sol` | bois mort | jeu | statique | ramasser | bois ×1 | disparaît ; un autre paraît ailleurs (1 à 3 jours) |
| `buisson_baies` | buisson | jeu (déco en fond) | boucle 2 f ; états plein, cueilli, repousse | cueillir | nourriture ×3 | cueilli d'un coup, disparaît ; un autre pousse ailleurs (1 à 2 jours) |
| `point_eau` | berge de rivière | jeu | boucle 2 f (eau) | boire, remplir | eau | non épuisable |
| `lapin` | lapin | jeu | états idle, marche, fuite | chasser | viande ×1, peau ×1 | réapparition par le seed |
| `feu_camp` | feu de camp | jeu | boucle 3 f (flammes, fumée, braises) | cuisiner, se réchauffer | viande cuite | consomme 1 bois par minute |
| `rocher` | rocher moussu | déco | statique | — | — | — |
| `roseaux` | roseaux | déco | boucle 2 f | — | — | — |
| `fleurs` | fleurs sauvages | déco | statique | — | — | — |

La table de la phase 2 ajoutera les autres objets de l'annexe A du plan (peau sur cadre, cerf, sanglier, lieu d'exploration, tumulus, champignons, pierres plates du gué).

## Animations : trois niveaux de vie

- **Statique** : 1 frame.
- **Boucle légère** : 2 frames à 2 images/s (végétation, eau) ou 3 frames à 6 images/s (feu, fumée, braises).
- **Animé à états** : un état = une animation ; le personnage a idle (2 f), marche (4 à 6 f) et une action par tâche (frapper, cueillir, boire, tailler, 3 f).

## Monde réactif : traces persistantes

Un seul système générique (CLAUDE.md §6) gère toutes les traces. Une trace déclare : un prop ou une tuile altérée, une durée de vie en saisons (ou permanente), un fondu d'effacement en secondes. Exemples de la tranche 0 : cercle de cendres du feu (permanent), souche (jusqu'à la repousse), buisson cueilli, sentier tassé là où l'humain passe souvent (2 saisons).

## Police

Nunito gras (licence SIL Open Font License, fichier `assets/ui/police/OFL_nunito.txt`), avec les accents français. Taille de base 10 unités d'interface, titres 16. Depuis le 17/12 (demande d'Axel : « ne réduis pas la taille de l'écriture mais réduis la taille des pixels »), le jeu est étiré en mode `canvas_items` : le texte est tracé à la résolution réelle de l'écran (pixels fins, lissé), tandis que les sprites restent nets en échelle entière avec filtrage « nearest ». La police pixel Pixelify Sans, trop grossière une fois agrandie, est retirée. Une police libre est un asset, pas un addon ; la licence OFL autorise la vente du jeu.

## Validation visuelle des assets

Avant intégration, chaque asset passe le script de `tests/` :
1. dimensions multiples de la grille (32 px, ou 16 px pour les petits objets) ;
2. toutes les couleurs dans la palette de l'âge ;
3. couleurs de feu uniquement sur les assets marqués `feu` ;
4. fond transparent (aucun pixel semi-transparent hors lueurs déclarées).

Puis comparaison à l'œil avec l'image de référence du campement à l'aube.

## Production des assets

Les assets actuels sont dessinés par Claude, en code, par `outils/generer_assets.py` (palette lue dans `data/palettes/`). Ils sont provisoires mais conformes : `tests/test_assets.gd` les valide. Pour les retoucher à la main, éditer les PNG puis ne plus relancer le générateur sur ces fichiers. Les roches du minage (dix variantes de granite, grès, basalte, calcaire et craie, front de taille, éboulis, bois de cerf, argile, tessons) sont dessinées par `outils/generer_minage.py`, qui réutilise les outils de dessin du générateur principal : une ligne par veine (stérile, pauvre, riche), une colonne par étape d'épuisement, lumière en haut à gauche fondue par une trame 2×2, mousse sur les sommets, éclats au pied.


Décision (annexe C) : les décors de fonds et les props décoratifs peuvent être générés (PixelLab ou Retro Diffusion), puis ramenés à la palette par script ; les personnages, animaux et éléments interactifs sont dessinés ou retouchés à la main, car leur lisibilité porte le jeu. Chaque prompt type est consigné ici, avec la palette en clair, pour pouvoir changer d'outil sans tout regénérer. En attendant les vrais assets, la tranche 0 utilise des formes géométriques simples tirées de la palette.

## Objets posés sur la pente (17/12, retour d'Axel)

Un objet immobile (roche, bloc, arbre, buisson, grotte) n'est plus posé sur le premier pixel de sol sous son centre : il descend jusqu'au point le plus bas du sol sous son assise (80 % de sa largeur pour les roches, 35 % pour les plantes), s'y enfonce d'un pixel (réglable par objet : `ancrage_sol` = {`suivre_pente`, `enfoncement_px`, `assise`}), et `objet_interactif.gd` redessine devant sa base la terre et l'herbe du biome partout où le sol est plus haut que lui, avec quelques brins qui mordent sur la pierre. La base suit donc la pente sans rien flotter dans le vide. La grotte, en arrière-plan, se règle autrement : son seuil se cale sur le point le plus haut du sol sous l'ouverture (`seuil_px`, demi-largeur), et l'ouverture sombre est prolongée sous terre jusqu'au bas du dessin ; le sol, dessiné devant, la coupe donc toujours à sa propre hauteur et l'entrée touche la terre des deux côtés, même en pente. Il existe 20 massifs de grotte (`sprite.variantes`, `outils/art_fin.montagne_grotte` avec une graine par variante : pics, forme et taille de l'entrée, buissons devant) ; chaque grotte en prend un selon la graine du monde. L'entrée reste petite et discrète, sans liseré clair. La cascade suit la même règle (arrière-plan, vasque prolongée sous terre).

Rien n'est posé l'un sur l'autre (17/12, retour d'Axel) : à la génération, les parties pleines de deux éléments encombrants (presque tout le cadre d'un rocher, le pied d'une plante) gardent un écart, et deux éléments identiques ne se touchent jamais (cadres entiers + `ecart_identiques_px`, dans `data/monde/generation.json`). Si le tirage pose un doublon contre son jumeau, on tire une autre variante de la même règle de peuplement ; s'il n'y en a pas, le second est retiré. Plusieurs éléments pareils peuvent exister, à distance. `tests/test_voisins.gd` le vérifie.

## Montagnes et ciel (17/12)

- Les montagnes (fonds de montagne et chaînes lointaines) sont dessinées en pixels fins par `art_fin.plan_montagnes` : chaque pic a une face éclairée (soleil à droite) et une face à l'ombre de part et d'autre d'une arête qui serpente, des ravines interrompues qui rayonnent du sommet, de la neige (qui descend plus bas dans les ravines), des alpages puis une forêt de conifères. Quatre teintes de distance (`brume`, `loin`, `milieu`, `proche`) font la perspective atmosphérique.
- Entre deux biomes, la chaîne lointaine s'enfonce entière sous l'horizon (décalée vers le bas) au lieu d'être tranchée à l'horizontale.
- Le ciel (bandes et soleil) est fixe : il est à l'infini. Les nuages et voiles d'altitude sont sur une couche à part (`nuages` dans `data/fonds`) qui défile très lentement, sans couture.


## Échelle de référence (17/12)

Convention commune à tous les dessins : **1 m = 16 unités du monde = 32 pixels fins**. L'humain adulte mesure environ 1,6 m, soit **26 unités (52 pixels fins)** ; un enfant de 8 ans environ 1,2 m (19 unités). Les tailles réelles s'appliquent sans tricher pour tout ce qui est plus petit que 6 m ; au-delà, on compresse un peu pour garder le ciel visible (hauteur à l'écran = 6 m + 0,6 × (hauteur réelle − 6 m)), sans jamais passer sous 3,5 fois l'humain pour un grand arbre.

| Élément | Taille réelle | Unités du monde (hauteur) |
|---|---|---|
| Herbes, fleurs, champignons | 0,1 à 0,6 m | 2 à 10 |
| Buissons, buissons à baies | 0,8 à 2 m | 13 à 32 |
| Jeune arbre, arbuste fruitier | 3 à 5 m | 48 à 80 |
| Arbre adulte (chêne, hêtre, pin, acacia, baobab) | 8 à 20 m | 115 à 150 (compressés) |
| Galet, pierre à ramasser | 0,1 à 0,3 m | 2 à 5 |
| Rocher, bloc | 0,5 à 2 m | 8 à 32 |
| Lapin, oiseau au sol | 0,2 à 0,3 m | 8 à 11 (grossis pour rester visibles sur un téléphone) |
| Loup, renard | 0,6 à 0,8 m au garrot | 10 à 13 |
| Cerf, cheval, aurochs | 1,2 à 1,8 m au garrot | 19 à 29 |
| Mammouth | 3 à 3,5 m au garrot | 48 à 56 |
| Hutte, abri | 2 à 3 m | 32 à 48 |

Depuis PixelLab, l'homme mesure 30 unités (environ 17 unités par mètre). La hauteur debout de chaque bête et de chaque oiseau, tête, cornes et bois compris, est déclarée dans `HAUTEUR` (`outils/pixellab/integrer_faune.py`, `oiseaux_pl.py`) ; `tests/test_poissons_eau.gd` surveille celle des oiseaux.

Les tailles de cadre des sprites dans `data/` suivent ce tableau ; un test vérifie les hauteurs par catégorie (à ajouter avec le redessin de la bibliothèque).

## Vue de dessus (prototype du 17/12, demande d'Axel)

Vue 3/4 : le sol est vu d'au-dessus, tout ce qui se tient debout (arbres, rochers, bêtes, personnages, feu) est dessiné de face comme avant, posé par son pied et trié selon sa position verticale à l'écran (plus bas = devant). Les dessins de la vue de côté servent donc tels quels ; chaque élément porte une ombre ovale au sol, et l'objet visé s'éclaircit avec un anneau en pointillés autour de son ombre.

**Tuiles de terrain** (`outils/carte_tuiles.py` → `assets/tiles/carte/`). Une case fait 16 unités, soit 32 × 32 pixels d'art. Chaque terrain a une planche de 16 masques (les quatre coins couverts ou non) × 16 cases d'une texture périodique de 128 px : la case est choisie selon sa position, si bien que le sol n'a pas de couture et ne se répète que tous les 8 m. Les terrains s'empilent de l'eau profonde à la neige ; chacun recouvre ceux d'en dessous avec un bord organique qui passe toujours par le milieu de l'arête commune, ce qui raccorde n'importe quelle combinaison de voisins.

**Relief en 3/4.** Le bord bas d'un terrain montre sa tranche (berge de terre sous le sable, falaise sombre sous la roche, congère sous la neige), son bord haut une arête éclairée ; le sable et la berge dessinent un liseré d'écume sur l'eau. Des éclats scintillent sur l'eau (deux traits qui s'allument tour à tour).

**Eau, neige et feux (24/12, critique validée par Axel).** L'eau n'est plus une planche de tuiles : `eau.gdshader` la peint par morceau, du bord clair à l'eau sombre (`eau_2`, `eau_1`, `eau_3` `#315872`, `eau_4` `#28446a`), avec un ourlet d'écume `neige_1`. La rive passe où le niveau s'annule (`generateur_carte._rivage`, réglages `generation.json` « rivage ») et `carte.eau_a` lit la même courbe. La neige est blanc bleuté (`neige_1` `#eef3fb`, `neige_2` `#d3dcec`, `neige_ombre`) : l'hiver, `saison.gdshader` en couvre le sol par plaques (« tapis_neige » de chaque terrain) et tous les feuillages selon leur clarté. Tous les feux ont la même lueur (`flammes.json` « lueur », `scripts/lueur.gd`, teinte `feu_lueur` réservée à leur lumière). Les sols de grotte restent en valeurs proches, sans contour, pour que les objets ressortent.

**Couleurs.** Uniquement la palette de l'âge, sans semi-transparence dans les tuiles. Herbe : `vegetation_2` à `vegetation_5` ; forêt : `vegetation_0` à `vegetation_2` et terre ; steppe : `vegetation_4` et sables ; eau : voir plus haut ; roche : `pierre_1`, `pierre_2`, `roche_ombre` ; neige : `ciel_4`, `neige_ombre`.

**À venir pour la vue de dessus.** Personnage vu de dos et de face pour marcher vers le haut et vers le bas (il ne se tourne pour l'instant qu'à gauche et à droite), entrées de grotte posées au pied des massifs, flancs de montagne à miner vus de dessus, poissons sous la surface, oiseaux en vol au-dessus de la carte.
