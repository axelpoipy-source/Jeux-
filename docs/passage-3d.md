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
| `expression_3d.gd` | les gestes de la conversation, posés sur n'importe quelle attitude |
| `echine_3d.gd` | le dos des bêtes, qui suit leurs virages ; d'un geste à l'autre, l'écart entre les deux poses qui fond |
| `allure_3d.gd` | l'allure d'une bête à quatre pattes, du pas au galop, attelées et montées comprises |
| `batis_3d.gd` | clôtures, portes, champs, ponts, plan qu'on tient |
| `formes_3d.gd` | les contours vrais : ce qu'on voit est ce qu'on touche |
| `rouage_3d.gd` | ce qui bouge sur un bâtiment (« mobiles »), les cheminées (« foyers »), la bête attelée, la fusée |
| `garde_robe_3d.gd`, `portrait_3d.gd` | habits, coiffes et cheveux cousus sur le corps ; les gens dans les fenêtres |
| `cite_3d.gd`, `chemins_3d.gd`, `plans_3d.gd` | la cité, ses rues peintes dans le sol, ce qu'on projette d'en haut |
| `lignes_3d.gd` | la force qu'on tire du doigt : arbre de transmission, poulies et courroies ; pylônes et leurs fils |
| `vehicules_3d.gd` | chars, cavaliers, engins, navires, trains, marchands à l'étape, bornes, trophées |
| `bataille_3d.gd`, `reperes_3d.gd` | ordres, jauges, brouillard de guerre ; cercles et repères au sol |
| `crue_3d.gd`, `incendie_3d.gd`, `temps_3d.gd` | l'eau qui monte, le feu qui prend, le temps qu'il fait |
| `traces_3d.gd`, `effets_3d.gd` | ce qui vole au travail et reste au sol ; fumées, poussières, gerbes |
| `fosses_3d.gd` | fossés et canaux, creusés d'un trait dans le sol ; l'eau et les margelles des canaux ; leur tracé pâle |
| `mines_3d.gd` | les fosses de mine, creusées dans le sol, leur minerai et leurs déblais |
| `galerie_3d.gd`, `piece_3d.gd` | sous terre, et chez soi |
| `grande_piece_3d.gd` | l'intérieur d'un grand bâtiment, un étage à la fois |

Réglages : `data/vue3d.json`. Longueur des pas : `data/vue3d_allures.json`. Contours : `data/vue3d_empreintes.json`.

## Les modèles

Faits par code dans `outils/modeles3d/`, un fichier par famille (`flore`, `faune`, `volatiles`, `gens`, `habits`, `roches`, `prehistoire`, `village`, `antiquite`, `cites`, `engins`, `navires`, `transports`, `interieurs`, `grotte`, `restes`, `divers`, `mines`), chacun s'appelle `python <famille>.py dossier [noms]` ; copier ensuite les `.glb` dans `assets/modeles/`. Un modèle qui porte l'identifiant d'un objet, de son espèce ou de sa catégorie est pris tout seul ; sinon « modeles » de `data/vue3d.json`. Suffixes : `_moyen` et `_loin` (moins de détail), `_f` (fruits), `2` (variante), `_e1` et `_e2`, `energie` (à moitié plein, plein).

Un bâtiment regarde +z, sa façade à z = -0,2 m, son corps derrière ; un véhicule, un navire ou une bête regardent +z.

Après tout nouveau modèle, dans cet ordre :

1. `alleger.py 2 nom…` pour les corps, les habits (`habit_*`), les pièces et les parois : ôte les triangles qui ne se voient pas (2 mm au plus).
2. `vitres.py` : donne à chaque fenêtre son tirage, elle s'allume ainsi à son heure la nuit.
3. Dans les `.glb.import` : `create_shadow_meshes=false` partout ; `generate_lods=true` seulement pour un modèle sans `_moyen`.
4. L'import (`godot --headless --path . --import`) jusqu'à ce qu'il finisse seul : coupé, il laisse d'anciens modèles en place.
5. `empreintes.py` pour ce qui ne bouge pas. Après un changement de geste : `gens.py`.
6. `outils/lisse/rendus.gd` puis `lisser.py objets` : l'image de la chose dans les fenêtres.

Trains, camions et bus (`transports.py`) reprennent les volumes de `outils/assets_vehicules.py` : un nouveau véhicule de la version à plat y a son modèle `train_<id>` tout seul. `python3 transports.py <dossier>` les fait, `python3 transports.py roues` donne la place de leurs roues, à ranger dans `data/vue3d.json` « vehicules » « trains » (« route » : il roule sur la chaussée, « gens » : qui se tient à bord). Une route goudronnée se peint dans `sol_monde.gdshader` (`terrain_3d.battre`, rayon sous -1000), ses traits blancs sont posés par `cite_3d.gd`. Voir de près : `tests/capture_transports.gd` avec « fer|route pres vue3d ».

L'import refait tout et peut prendre plus de 10 Go quand beaucoup de modèles changent : n'importer alors que les fichiers changés dans un petit projet à part, puis copier son `.godot/imported`.

Ce qui bouge sur un bâtiment est un modèle à part (`moulin_vent_ailes`), posé par « mobiles » de `data/vue3d.json`.

La machine à vapeur (`energie.py`) bouge par « mobiles » : « tourne » pour le volant, « piston » et « bielle » pour ce qui le suit (mêmes « rayon » et « long » que dans le modèle). Éteinte, elle s'arrête et ne fume plus. L'arbre, les courroies et les fils se bâtissent dans le jeu (`lignes_3d.gd`, « lignes » de `data/vue3d.json`) : un même matériau (`courroie.gdshader`) fait courir le cuir et tourner l'arbre, sans rien recalculer. Un bâtiment à l'électricité que rien n'alimente garde ses fenêtres noires. Images : `tests/capture_energie_3d.gd`.

## Règles d'Axel

- Aucun pixel, aucun flou, jamais de points à la place d'une transparence : une feuille qui cache le héros disparaît entière.
- Une seule ombre par personne ; près d'un feu, celle du feu l'emporte.
- Un pas vaut un pas : longueur de pas d'une vraie personne à cette vitesse, pieds qui ne glissent pas, passage de la marche à la course qui prend son temps.
- Une bête tourne en avançant, la tête d'abord, ralentit avant un demi-tour, ne pivote jamais sur place en courant.
- Aucun à-coup, aucun retour en arrière, aucune bête figée une image sur deux (Axel, 02/01/2027) : voir « Les bêtes, sans à-coup ».
- Rien ne traverse rien.

## Vérifier

`tests/test_formes_3d.gd` ; images : `tests/capture_3d.gd` (« camp » pose un campement entier) ; film : `outils/film3d.gd`.

`LIEU=` pose ce qu'on veut voir : `camp:moulin_eau fontaine`, `cite:immeuble+courant`, `piece:hutte_herbes+feu`, `grotte:sanctuaire`, `defile:enfant:marche`, `barque:pirogue`, `champ`, `pont`. `METEO=pluie`, `PESE=1` (ce qui coûte des triangles). Une vue : `dx,dy,zoom,jour,lacet,plongée`. Batailles et dangers : `tests/capture_diplomatie.gd` et `capture_perils.gd` avec `vue3d`.

Outils en main et gestes : `tests/capture_gestes_3d.gd`.

`outils/film3d.gd` mène le héros par la manette, jamais en appelant `_marcher` : le jeu le fait déjà avancer, il irait deux fois trop vite et l'image le rattraperait par bonds (Axel, 29/12 : « il y a des gros à-coups »). `SUIVRE=1` écrit sa place à chaque image : un saut de vitesse d'une image à l'autre est un à-coup. `APERCU=60` ne garde qu'une image sur soixante.

## Fluidité

- Rien de ce qui bouge ne se compte à l'horloge (`Time.get_ticks_msec`) : une image lente casserait l'élan. Le héros, son corps et la caméra avancent du même `Cadence.pas(delta)`.
- « allege » de `data/vue3d.json` : un appareil qui peine passe de palier en palier à une image plus légère.
- « devant » : un arbre entre la caméra et le héros s'efface tout entier, en fondu (`decor_3d._degager_la_vue`).
- « heures » : le jour du jeu commence à l'aube, celui des « moments » à minuit.
- Le paysage se bâtit derrière la cinématique (`vue_3d.preparer`).

### Allègement du 30/12 (Axel : « le jeu saccade carrément sur téléphone, il faudrait alléger la chose »)

- **Six paliers de qualité** (`data/vue3d.json` « allege ») : un téléphone part du cinquième, un ordinateur du troisième, puis `vue_3d._alleger` descend en 1,6 s si l'image tarde et ne remonte qu'après 14 s sans peine, sans revenir où il a peiné (gardé dans `user://qualite_3d.json`). « mpx » plafonne les points dessinés, quel que soit l'écran. Voir un palier : `PALIER=4` avec `tests/capture_3d.gd`.
- **Arbres d'horizon** (`nom_fond.glb`, `flore.py dossier fond`) : des masses où le shader peint de vraies feuilles et découpe le bord (`masses_peintes.py`, « houppe » de `feuillage.gdshader`). 250 à 480 triangles au lieu de 1 200.
- **Ce qui ne change pas ne se recalcule pas** : une chose immobile se suit au recensement, une bête lointaine une image sur deux ou quatre, le ciel une sur trois, le tri du décor seulement quand l'œil bouge. Toute nouvelle boucle sur les acteurs passe par `vue._vifs`.
- **Mesurer** : `godot --headless --fixed-fps 60 --path . -s tests/mesure_3d.gd -- palier=4` (`plat` pour la 2D). Le 30/12 : 7 ms à l'arrêt et 9 en marche contre 20 et 23 le matin (2D : 3 et 5) ; de 3,3 millions de triangles à 0,5 ou 0,65.

### Allègement du 02/01/2027, sans toucher au rendu (Axel : « optimise la consommation de ressources du jeu, sans toucher au rendu ni au détail »)

- **La carte à plat ne dessine rien en 3D** : `carte.sans_dessin` (vrai dès `construire` quand `Donnees.lisse`) ne crée ni tuiles, ni nappes, ni parois, ni eau ; seule la logique reste. Un code qui lit une tuile ou un détail du sol passe par `carte._a_un_detail(c)`, jamais par les calques.
- **Un dessin du monde ne se charge pas s'il n'est pas montré** : `Donnees.texture_du_monde(chemin)` rend, en 3D, une image vide aux bonnes mesures (lues dans l'en-tête du fichier). Ce qui est montré dans une fenêtre passe par `Donnees.a_montrer(tex)`, ce dont on lit les points par `Donnees.image_de(tex)` : sinon, l'image est blanche. `FabriqueSprites.creer(decl, true)` pour un corps du monde, sans `true` pour une fenêtre.
- Au départ d'une partie, les images gardées par la carte graphique passent de 615 à environ 125 Mo, la mémoire de calcul de 448 à 346 Mo.
- **Le paquet de l'essai est serré sans rien perdre** (`outils/tasser_essai.py`, appelé par `exporter_essai.sh`) : 280 à 247 Mo, chaque fichier relu et comparé.
- **Comparer deux versions point par point** : `FIGE=1000` avec `tests/capture_3d.gd` prend la photo toujours à la même image du jeu. Deux prises d'une même version diffèrent déjà un peu (jusqu'à 3 % dans une ville, où les gens bougent) : mesurer ce bruit avant de conclure.
- **Où part la mémoire** : `tests/mesure_memoire.gd` (l'argument `fenetres` les ouvre toutes).
- **Ce que l'œil ne voit pas ne se dessine pas** : les touffes du tapis sont choisies par `touffes_3d.gd` (une seule liste par plante pour tous les morceaux, refaite dès que l'œil a bougé d'un pas ou tourné un peu) ; `tapis_3d.gd` ne fait plus que les semer, et prévient par `vue.touffes.perime = true`. Dans `decor_3d.gd`, la septième liste d'une espèce garde les silhouettes hors de l'image : elle reste éteinte tant que l'œil n'a pas assez bougé pour les voir (`_attendre`, la marge tient compte de la taille du modèle, `_tailles`). En pleine prairie, par les yeux : environ 17 % de triangles et un quart de tracés en moins sur ordinateur (9 % et un quart au palier du téléphone), sans travail de plus pour le processeur.
- **Compter ce qui se dessine, et prouver que rien ne manque** : `tests/mesure_dessin.gd` (`palier=`, `graine=`, `case=`) donne triangles et tracés par couche ; avec `pareil=1`, il compare l'image à celle où tout est dessiné, juste après un demi-tour, et au bruit de deux prises identiques. À relancer dès qu'on touche au tri.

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

## Les images des fenêtres et de la cinématique

Elles remplacent les dessins au pixel quand la 3D est ouverte (`assets/lisse/`, 4 points par unité), sans rien changer aux
fenêtres. `outils/lisse/` : `rendus.gd` photographie un modèle, `lisser.py` lisse un dessin d'avant (sa liste SAUF protège ce
qui est refait ailleurs), `marines.gd` (navires dans l'eau), `vehicules.gd` (trains, wagons, camions, bus) puis `transports.py` (leurs paysages), et `icones_navires.py`, `espace.py` (astres, missions ; modèles
photographiés de `outils/modeles3d/espace.py`), `logo.py` (le titre, cinq langues), `figurants.gd` (les gens de la cinématique, « AUTRES » : ceux des autres époques).

## Voir son personnage, ne rien traverser

- Un bâtiment entre la caméra et le héros pâlit (`acteur_3d.degager_la_vue`, « decor » « devant » « bati_reste »).
- Deux navires gardent de l'eau entre leurs coques, à la mesure de leur longueur (`flotte.gd` `_derriere`, `_ancrages`, `_contourner`).

## Les bêtes, sans à-coup

Axel, 02/01/2027 : « les animations des animaux doivent être plus fluides », « des à-coups, comme des retours en arrière ».
- **Une seule allure continue** : `outils/modeles3d/faune.py` (« train ») écrit douze tours « va_00 »… du pas lent au grand galop, tous au même instant de la foulée, 48 images chacun ; `allure_3d.gd` glisse de l'un au suivant selon la vitesse vraie, et la cadence suit le chemin parcouru. Entre deux allures on ne fait que passer (« passages »). Les pieds quittent et touchent le sol à la vitesse du sol.
- **Refaire les gestes sans refaire les corps** : `python3 faune.py ../../assets/modeles gestes [noms]`, `volatiles.py` de même ; les `.glb.import` de ces modèles gardent `animation/fps=60`.
- **À chaque image** : au loin, la bête du jeu ne vit qu'une image sur deux, ou toutes les 0,4 s ; celle qu'on voit continue sur sa lancée entre-temps (`_suivre_le_jeu`). Calculée une image sur deux, elle se montre quand même à chacune (`_montrer`, `glisser`).
- **Tout ce qui la déplace est une vitesse, jamais un saut** : tronc, voisine, retard passent par `_gene` et `_tire`, limités en élan (« cote » de « betes », `data/vue3d.json`), et jamais vers l'arrière. Ne jamais ajouter directement à `_ici` ni à `position`.
- Lancée puis arrêtée, elle ne fait pas demi-tour pour un mètre de trop : c'est la bête du jeu qui la rejoint.
- Vérifier : `tests/test_betes_fluides.gd` (à-coup, recul, images figées, de 8 à 46 m).

## Dormir, porter la torche, les bêtes et le décor

- Le dormeur a ses « z » d'un trait lisse au-dessus de sa vraie tête (`signes_3d._ronfler`, `Sommeil.dessiner_lisse`) ; dans une hutte, on ne le voit plus et la hutte reste entière. Voir : `tests/capture_dormir.gd -- dossier vue3d [hutte]`.
- La torche se tient haut, bras levé, flamme droite, dès qu'aucun geste n'occupe la main : `data/vue3d.json` « mains » « torche » (direction du bras, de l'avant-bras et du bois).
- Une bête s'écarte des troncs selon le temps passé, jamais selon le nombre d'images : sur un appareil lent, elle n'entre plus dans un arbre (`acteur_3d._gene`).

## La matière et les gestes (1er janvier, retours d'Axel sur l'essai)
- **Écorce** : `outils/modeles3d/ecorces_peintes.py` peint les couches de `ecorces.png` (13 essences, 14 calciné, 15 braises dans les fentes) ; `flore.py` (« ECORCES », `ecorcer`) dit laquelle par UV2, `argile.gdshader` la pose. Une nouvelle essence : une couche, une ligne.
- **Pierres cassées** : `outils/modeles3d/cassure.py` taille par plans ; les galets ronds ne sont qu'au bord de l'eau (`vue_3d._au_bord_de_l_eau`).
- **Arbre abattu** : `arbre_tombant.gd` dit où il bascule, `decor_3d.gd` le couche du côté libre. **Arbre brûlé** : `flammes.json` « en_3d » et « devient », deux objets de `prehistoire.json` ; jamais un feu de camp.
- **Gestes du corps** : `outils/modeles3d/gestes_corps.py` (saut, nage, coucher, lever). On nage dès que l'eau est au ventre (`vue_3d.NAGE_M`).
- **Eau qui coule** : `rivieres.courant` donne le sens, `vue_3d.courant` la vitesse (pente, largeur : `data/vue3d.json` « courant »), `terrain_3d._courants` la porte aux sommets, `eau.gdshader` déplace rides et écume. Le nageur est emporté. L'image de l'écran lue par un shader a déjà reçu le ton AgX : la défaire par `vrai()`, sinon tout y vire au noir.
- Vérifier : `tests/test_gestes_3d.gd` ; films : `tests/capture_gens_3d.gd` (arbre, chute, brule, marche, course, pierres, saut, nage, dormir, hutte, riviere).

## Entrer dans les grands bâtiments (1er janvier, Axel : la tour jardin « ça devrait être une tour avec des escaliers et plein d'appartements »)

- **Plans** : `outils/modeles3d/plans_interieurs.py` décrit 45 bâtiments (69 étages différents : murs, portes, meubles, cage d'escalier, places des gens), vérifie que chaque meuble et chaque porte s'atteint à pied, et écrit `data/carte/plans_interieurs.json`. `grands_interieurs.py` et `mobilier.py` en tirent `piece_<plan>.glb` et `mob_<meuble>.glb`. Changer un plan : relancer le premier, puis les modèles, puis l'import.
- **Un étage = une pièce** : chacun a son rang dans `gen.interieurs` (« plan », « etage », « bas »), ouvert par `scripts/etages.gd`. Seulement en relief (`gen.en_relief`) ; à plat, l'ancienne pièce unique reste. Demander la pièce par `gen.piece(rang)`, jamais par `interieurs.json`, qui ne sait rien des étages.
- **Escalier** : on marche dessus. Au milieu du palier, on passe d'un rang à l'autre et `vue3d.glisser_d_etage` décale caméra et corps du même pas : rien ne saute à l'œil. Ascenseur : `scripts/fenetre_ascenseur.gd`. Au toucher, `etages.vers` cherche le chemin par les portes.
- **Chez soi dans une tour** : l'appartement du joueur est un des logements d'un étage ; on ne meuble que là.
- **Ce que la cité a bâti** : `scripts/portes_cite.gd` pose une porte sur le bâtiment fini le plus proche ; on visite, on ne s'installe pas.
- **Les gens** : « places » du plan dit où l'on se tient et comment (« GENS » de `plans_interieurs.py`) : « debout », « travaille », « chaise » (sur un siège), « table » (attablé). « assis » est par terre, sur les talons, jamais sur un meuble. Un siège a son dessus à 0,48 m.
- **Dessin** : `bati_dedans.gdshader` coupe net les murs (tranche brune), les façades tournées vers l'œil disparaissent, le vide autour est d'une seule teinte (`vide_etage`). De 70 000 à 165 000 triangles, 9 à 17 tracés.
- Vérifier : `tests/test_etages.gd` ; images : `tests/capture_etages.gd` (« tous » : chaque étage).

## Relief, physique, lumière (1er janvier, retours d'Axel)

- **Relief** : `scripts/relief.gd` ajoute collines et falaises au terrain de la carte à plat : `lire(x, y)` rend les mètres ajoutés, 1 sur une paroi, et la part d'éboulis au pied. Près d'une rivière il s'efface. Les choses tombées sur une paroi sont rangées à son pied (`au_pied`), et quelques blocs y sont posés (« tombes »). La roche des parois suit la géologie du pays (`data/vue3d.json` « roche_du_pays ») et se peint en bancs dans `sol_monde.gdshader`. Une pente ralentit ou presse le pas (`vue_3d.effort`).
- **Bâtir en pente** : `moulins_3d.gd` taille une terrasse sous chaque bâtiment ; le sol revient à sa pente quand il disparaît.
- **Physique** : `physique_3d.gd` fait voler, rebondir, rouler, couler ou flotter les morceaux d'un rocher cassé ou d'un arbre abattu ; on bouscule du pied ce qui traîne, sans jamais perdre la chose que l'on va ramasser. Rien n'y décide d'une règle du jeu.
- **Lumière** : `ambiance_3d.gd`. L'ombre des nuages est un seul réglage lu par tous les shaders du dehors (« nuee »). Les rayons ne paraissent qu'au soleil bas, par temps clair, là où il y a des arbres ; papillons au printemps et en été sans neige ; feuilles mortes en automne.
- **Hiver** : les tiges peintes tombent avec les feuilles, restent les petites branches en volume (`ramilles`, `flore.py`), qui se retirent une à une quand la caméra est contre l'arbre.

## Par ses yeux, et caméra libre (1er janvier, retours d'Axel)

- **En survie, rien d'autre que ses yeux** (Axel, 2 janvier) : `regard_3d.obligatoire()` ; en créatif, touche O ou tuile « Première personne ». `regard_3d.gd` pose la caméra à la place du crâne ; la tête se replie dans le col (`_cacher_sa_tete`, une forme invisible garde leur ombre). Souris capturée sur PC (Alt la rend), doigt qui glisse sur téléphone. Le corps fait face au regard, et rien ne tourne le regard à la place du joueur. Il dort : ses paupières se ferment. Un test qui pose `forcer_3d` reste vu du dehors, sauf s'il pose `regard.impose`.
- **La visée** (Axel, 2 janvier : plus de présélection, une touche pour interagir, le clic gauche porte l'outil là où vise le point du milieu) : `visee_3d.gd`, réglages `data/vue3d.json` « yeux » « visee ». `vu()` dit ce que montre le milieu de l'écran, `cible()` ce qui est à portée ; `hud._selection` et `partie.objet_a_portee` ne connaissent plus que cela à la première personne. `appuyer("main")` est la touche E ou le bouton main, `appuyer("outil")` le clic gauche ou le bouton de l'outil ; tenus, ils recommencent sur ce qu'on vise alors, jamais sur ce qui est à côté. Le héros ne marche jamais seul vers une chose ni ne poursuit une bête. Les bâtiments et les roches se visent au triangle près (leur maillage dans un petit espace physique à part), un arbre par son tronc puis sa ramure, un buisson par un œuf, une petite chose par une boîte large d'au moins « petit_m ».
- **Bâtir, tracer, déconstruire** se font du regard, sans sortir de ses yeux : le plan se tient sous le point du milieu, la clôture suit le regard tant qu'on tient le clic, E valide, clic droit renonce. Houe en main, la case visée se dessine au sol.
- **Caméra libre** : touche N ou tuile « Caméra libre », en créatif et dehors. Elle va jusqu'à « haut_m », le paysage se charge autour d'elle (`vue.ici()`), le personnage attend.
- **Plafonds** : `plafond_3d.gd`, montrés seulement à qui regarde de l'intérieur : plats à poutres, ou ronds (chaume, peaux) selon la pièce ; la porte y ouvre sur le plein jour, la bouche d'une grotte aussi (`acteur_3d._ouvrir_sur_le_jour`).
- Ce que les shaders retirent près de la caméra se règle sur « devant_l_oeil » et « heros_vu » : à la première personne, rien ne pâlit devant l'œil.

## Un monde plein (2 janvier, Axel : « le monde fait très vide »)

- **Le tapis** : `tapis_3d.gd`, un par morceau de sol, monté après l'herbe rase. Hautes herbes, fleurs, fougères, laîches et coussins poussent par nappes (un bruit tiré de la graine par nappe) ; rien dans l'eau, sur un chemin, une terre dégagée, une paroi, ni sur la place d'une chose posée. Réglages « tapis » de `data/vue3d.json` : une nappe est une ligne (milieux, modèles, longueur, seuil, densité). Modèles `outils/modeles3d/tapis.py` (un modèle fin, un `_loin`), matière « tapis » peinte par `herbe.gdshader` : UV2.x à 1 garde la couleur du modèle (pétale, épi). Le shader passe lui-même chaque touffe du modèle fin au simple (« pres », COLOR.a = 0,5). Un MultiMesh sans `use_colors` multiplie les couleurs du modèle par n'importe quoi : les fleurs brillaient comme des braises.
- **Les vols** : `vols_3d.gd`, réglages « vols » : passereaux au ras de l'herbe, nuées, grues en V, rapaces. Du décor seulement.
- **Les vraies choses** (fourrés, rochers, baies, hardes) : `data/peuplement/vivant.json`, mondes de version 8. Une bête de plus coûte vingt fois plus qu'une fleur.
- Coût mesuré le 2 janvier (`tests/mesure_3d.gd`, palier 4) : processeur 8,2 → 8,3 ms par image en marchant, 6,5 → 6,2 ms à l'arrêt ; triangles en pleine prairie 0,57 → 0,86 million, pour la carte graphique.
- On joue par les yeux du personnage : regarder toute plante du tapis à un mètre, pas seulement du dehors (les épis y faisaient des losanges flottants).

## Arbres à branches, rien ne se fond dans rien (2 janvier, retours d'Axel)

- **Un arbre a son bois** (« il faut des branches, pas juste un tronc et des feuilles posées dans le vide ») : `outils/modeles3d/flore.py`, `PORTS` dit le port de chaque espèce (hauteur du fût, charpentières, angle, houppier), `charpente()` fait les branches, les feuilles pendent à leurs bouts. Les premières branches laissent passer debout. L'aulne blanc est l'objet `cypres_chauve` (nom gardé pour les parties commencées), son modèle `aulne_blanc`.
- **Empreintes** : après `empreintes.py`, ne garder que les choses qui bloquent le pas ; meubles (`mob_*`) et escaliers n'y entrent pas.
- **Qui laisse la place** : `vue.leger(def)` : 0 un bâtiment, 1 un arbre ou un gros bloc, 2 une pierre ou un buisson. Le plus léger s'écarte (`formes_3d.gd` `ecart`, `_bousculer`), même si le bâtiment arrive après lui. L'herbe s'arrête au pied de ce qui est plein (`terrain_3d.gd` `herber`, `formes.perce`).
- **Dans la pente** : `data/vue3d.json` « pierres » « suivent_la_pente », les catégories qui se couchent sur le sol (`vue.pose_de`).
- **Le lointain net** : les peintures du sol et des roches ont un second motif, plus large, qui prend le relais au loin (`sol_monde`, `argile`) ; `lissage.gdshader` raffermit sans grain ; filtrage anisotrope de niveau 3.
- **Cadence** : en 3D, un pas trop long se borne (`cadence.gd`), la caméra suit par un ressort exact ; une touche dont le relâcher s'est perdu est lâchée (`lacher_les_touches`). Marche et course : 0,3 s au plus, `data/vue3d.json` « demarche ».
- Vérifier : `tests/test_accords_3d.gd`, `tests/test_gestes_3d.gd`.

## Mer, plages et rivières qui coulent (2 janvier, demandes d'Axel)

- **La houle** : `vagues.gdshaderinc` (ce qu'on voit) et `houle_3d.gd` (ce qui flotte, la nage) portent la même formule, à changer ensemble. Tout part de `gen.au_large(x, y)` : vers le large, mètres de la ligne d'eau. Sur une plage, une nappe monte sur le sable, le mouille et se retire ; l'horizon est prolongé par `vue_3d._prolonger_la_mer`.
- **Le niveau des rivières** : `rivieres.gd` descend chaque rivière de la source à la mer en gardant le plus bas de ce qu'elle a traversé ; les derniers mètres suivent « estuaire_pente ». `vallees.gd` creuse la terre jusqu'à ce niveau et tient les lacs plats ; une forte pente se coupe en marches (`Vallees.marche`).
- **L'écoulement** : `terrain_3d.profondeur_de` tire profondeur et vitesse du débit et de la pente (formule de Manning), `_courants` fait contourner les rochers et les rives (corrections de pression), l'écume naît où l'eau va plus vite que ses propres vagues (nombre de Froude) et le courant l'emporte. La pluie et la saison montent et pressent l'eau par l'uniforme global `debit`.
- **Les bruits se lisent en mètres** (`x / case_u`) : lus en unités, ils changent à chaque sommet et la rive part en dents de scie. Le bord de l'eau est fait par le shader (COLOR.g), le sol plonge dessous un peu avant.
- **Deux morceaux voisins** se calculent avec un rang de plus (`_ourlet`) : même pente au bord, pas de pli.
- Une variable passée au fragment doit valoir partout quelque chose de juste, même là où elle ne sert pas : elle se mélange d'un sommet à l'autre (un faux banc de sable barrait les embouchures).
- Vérifier : `tests/test_eau_douce_3d.gd`, `tests/capture_plage.gd` (graine 7 ou 11).
