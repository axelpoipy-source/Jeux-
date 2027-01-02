# Dette technique et approximations volontaires

Consigner ici toute approximation volontaire (voir CLAUDE.md §8). Une ligne par entrée.
| Date | Élément | Approximation | À faire |
|------|---------|---------------|---------|
| 2026-12-16 | `project.godot` | Godot 4.4 retenu par décision (Axel a délégué le choix). | Vérifier à la première ouverture dans l'éditeur. |
| 2026-12-17 | Pont vers l'Antiquité | ~~Le bronze n'exige que le cuivre ; l'étain est ignoré.~~ Levé le 18/12 : cassitérite minée dans un granite loin du départ. | Commerce de l'étain plus tard dans l'Antiquité. |
| 2026-12-17 | Coûts et durées de l'arbre | Valeurs de départ non mesurées. | Recalibrer en phase 3 sur les playtests. |
| 2026-12-17 | Palettes des âges suivants | Seule la palette de la préhistoire est fixée. | Fixer chaque palette au début de la tranche de son âge. |
| 2026-12-17 | Assets | Sprites et fonds provisoires dessinés en code (`outils/generer_assets.py`). | Remplacer par du pixel art fait main (Claude, pack ou artiste) avant la sortie. |
| 2026-12-17 | Étude | Le temps d'étude d'une technologie avance en arrière-plan : le seul humain n'est pas immobilisé. | Affecter un chercheur quand la tribu aura plusieurs membres (phase 2). |
| 2026-12-17 | Objectifs JSON | Les objectifs sont des objets `{id, libelle, evenement, quantite}` et non de simples chaînes comme dans l'annexe B. | Mettre l'annexe B à jour si Axel valide ce format. |
| 2026-12-17 | Temps | Pas de saisons ni de cycle jour-nuit ; repousses et traces comptées en secondes. | Saisons et jour-nuit en phase 2 (monde réactif). |
| 2026-12-17 | Tribu | Les membres autonomes boivent, mangent et flânent près du camp, mais ne travaillent pas seuls. | Tâches assignables (cueillir, couper, chasser) en phase 2. |
| 2026-12-17 | Faune | Les lapins ne réapparaissent pas ; ils errent sans fuir. | Réapparition par le seed et état « fuite » en phase 2. |
| 2026-12-17 | Fonds | Pas de couche de cadrage au premier plan. | L'ajouter en phase 2 avec la banque de fonds étendue. |
| 2026-12-17 | Exports | Préréglages Windows, Linux, Web et Android écrits mais jamais exportés ici (modèles d'export non installés) ; Android sans clé de signature. | Tester chaque export ; créer la clé de signature Play Store (à garder hors du dépôt). |
| 2026-12-17 | Audio | Aucun son. | Première passe audio en phase 3. |
| 2026-12-17 | Écrans mobiles | Mise à l'échelle entière : sur certains téléphones, bandes noires autour de l'image. | Étudier une échelle adaptée au mobile qui reste nette (phase 4, démo). |
| 2026-12-17 | Tribu | La gestion collective (état de la tribu, bilan par jour) s'active quand la tribu allume son feu (demande d'Axel), avant les niveaux de nomadisme du GDD. Le feu de la tribu ne peut être ni déplacé ni rallumé ailleurs. | Raccorder aux niveaux itinérant / semi-nomade / sédentaire : lever le camp (le feu laisse ses pierres et ses cendres) et le refonder ailleurs. |
| 2026-12-17 | Fonds | Jointures sans brume : si deux segments déclarés incompatibles se suivent, la liaison est nette. | Ajouter les segments de transition manquants (collines, rivière) pour que chaque changement de biome ait sa lisière dessinée. |
| 2026-12-17 | Faune | Gros gibier non chassable tant que la sagaie (déblocage `chasse_distance`) n'est pas dans les données ; aucun animal dangereux (sanglier qui charge, loup) ; pas de troupeaux qui se déplacent ensemble ; sprites des grands animaux simples (tête qui flotte un peu en broutant). | Ajouter la sagaie à l'arbre en phase 2, comportements « agressif » et « troupeau », retouche des sprites. |
| 2026-12-17 | Climat | Pas encore de banquise ni de saisons : le froid n'existe que sur les collines. Les vêtements ne se voient pas sur les personnages ; ils restent au stock et ne s'usent pas. | Biome banquise et hiver avec le monde sans fin ; sprites vêtus ; usure des vêtements. |
| 2026-12-17 | Assets | Les anciens arbres, buissons, rochers et herbes de la tranche 0 sont remplacés par la bibliothèque ; leurs fonctions de dessin restent dans `outils/generer_assets.py` et recréeraient des fichiers orphelins si on le relance. | Retirer ces fonctions du générateur. |
| 2026-12-17 | Saisons | Les arbres gardent leurs feuilles en hiver (enneigées) ; l'âge des personnages avance d'un an par journée (choix d'Axel du 20/12, voir le GDD), pas au rythme du calendrier des saisons. | Branches nues en hiver ; unifier l'année. |
| 2026-12-17 | Météo | Pas de son (pluie, tonnerre) ; la pluie ne remplit pas les points d'eau ; s'abriter n'existe pas encore (pas de huttes) ; le feu de foudre est un feu de camp ordinaire. | Sons d'ambiance ; abris avec les huttes ; mares qui se remplissent. |
| 2026-12-17 | Oiseaux | Les oiseaux sont du décor : pas de chasse à la fronde ; pas de vols migrateurs ; le héron n'est pas lié à la position exacte de l'eau. Le poisson n'a pas d'ombre sous l'eau. | Fronde et chasse aux oiseaux ; vols en V aux changements de saison. |
| 2026-12-17 | Interface | Les messages importants (technologie éclairée, foudre) ne sont plus qu'un compteur sur la bulle : un joueur novice peut les manquer. | Fait en partie (20/12) : le guide de début de partie (la Main des Anciens) dit quoi faire et pointe les boutons ; reste à mettre en valeur la bulle au-delà du guide. |
| 2026-12-17 | Prédateurs | On ne peut pas encore tuer un prédateur (il faudra la sagaie) ; pas d'animation d'attaque ni de flash quand l'homme est mordu ; les membres autonomes ne fuient pas d'eux-mêmes. | Sagaie, animation de morsure, réflexe de fuite vers le feu. |
| 2026-12-17 | Grottes | La peinture n'a pas encore d'effet de jeu au-delà de la fiche (moral, transmission du savoir). | Effet sur le moral de la tribu quand le besoin « bonheur » existera. |
| 2026-12-17 | Biomes | Le monde ne fait encore que 21 segments : avec neuf biomes, tous ne paraissent pas dans chaque partie. La toundra jouxte la prairie (pas encore de gradient de climat). Les transitions ont une petite marche dans les lointains. Mammouth et buffle aux sprites simples. | Monde sans fin en zones climatiques ; retouche des transitions et des grands animaux. |
| 2026-12-17 | Vent | Le vent plie le sprite entier en cisaillement (pied fixe) : les feuilles ne frémissent pas une à une. Le sens du vent ne change qu'à chaque période de météo. | Feuillages animés à la nouvelle résolution ; girouette, fumée du feu couchée par le vent. |
| 2026-12-17 | Poissons | Dessins provisoires (seront redessinés en 960×540) ; pas de saut hors de l'eau ; on pêche depuis la rive sans viser un poisson précis. | Sauts, bancs de sardines, pêche à la ligne. |
| 2026-12-17 | Lointain | La bande lointaine est calculée au lancement pour la largeur d'écran du moment : après un redimensionnement, les biomes lointains sont un peu décalés. | La recalculer au changement de taille. |
| 2026-12-17 | Monde sans fin | Les continents explorés restent tous en mémoire (rien n'est déchargé) ; la bande lointaine déborde d'un écran aux bouts du monde chargé et se superpose à celle du continent suivant quand il naît. | Décharger les continents lointains (en gardant l'état de leurs objets) si la mémoire devient un problème sur mobile. |
| 2026-12-17 | Eau | Les embarcations ne s'usent pas, ne se perdent pas et servent à tous les membres à la fois ; pas d'animation de pagaie ; pas de tempête en mer. | Embarcation portée par un membre, usure, tempêtes. |
| 2026-12-17 | Montagne | Pas de cols ni de passages impraticables : la pente reste franchissable partout. Les cascades et sources chaudes ne laissent pas de trace dans le sol. | Cols et escalade quand le minage et les outils seront en place. |
| 2026-12-17 | Résolution 960×540 | Arbres, buissons, rochers, fonds, oiseaux, poissons, petits animaux et icônes ne sont pas redessinés à la main : ils sont affinés automatiquement (Scale2x, contour fin, modelé, grain). Seuls le personnage et les 14 grands animaux sont dessinés en pixels fins. Bois, cornes et crinières des animaux restent des calques agrandis. Parallax2D (Godot 4.4) ignore le zoom de la caméra : `monde.gd` lui donne le coin de la vue à la main. | Redessiner en natif le feuillage (bibliothèque) et les fonds par biome ; bois et cornes fins ; vérifier Parallax2D aux versions suivantes de Godot. |
| 2026-12-17 | Minage | Les outils de mineur ne s'usent pas et ne se voient pas dans la main du personnage ; le meilleur outil en stock sert d'office (pas de choix). Pas encore de cuivre ni d'abattage au feu. Le flanc rocheux a un pied plat posé sur une pente. Sprites dessinés à l'échelle logique (480×270). | Usure et casse des outils ; outil visible au geste ; malachite après la poterie (pont) ; redessin en 960×540 avec `outils/generer_minage.py`. |
| 2026-12-17 | Poterie et cuivre | La poterie n'exige que le feu (pas de vannerie) et s'éclaire en prenant de l'argile ; les pots ne servent encore à rien ; la malachite n'a pas d'usage tant que le bronze n'existe pas. Rareté du cuivre compressée (20 fois plus rare que l'ocre au lieu de mille). | Vannerie en prérequis ; pots pour stocker l'eau et les graines ; technologie bronze (four, réduction, coulée) et passage d'âge. |
| 2026-12-17 | Profondeur | La lisière entre deux biomes est un mélange de colonnes en miroir : elle reste un peu artificielle entre forêt et côte. Les montagnes ne projettent pas d'ombre sur leurs voisines ; la forêt lointaine (loin_foret_a) garde ses cimes en boules. Le sol est interpolé en cubique monotone : les objets posés suivent les mêmes hauteurs. | Lisière dessinée par paire de biomes ; ombres portées entre plans ; forêt lointaine redessinée comme les montagnes. |
| 2026-12-17 | Bâtiments | Seul le membre dirigé ouvre la façade ; les autres membres se voient à travers le mur quand ils sont dedans. Pas d'assombrissement du dehors quand on est dedans, pas de porte animée, pas d'étage. Un arbre ou un rocher posé au même endroit reste devant l'intérieur (rien n'empêche de bâtir dessus). Le prérequis « emmanchement » de la hutte (docs/arbre-prehistoire.md) n'est pas encore dans les données : la hutte demande l'abri de branches et le travail des peaux. La hutte ne se démonte pas encore pour suivre le camp (nomadisme). | Ombre du dehors, membres masqués par la façade, démontage de la hutte au déménagement, emmanchement. |
| 2026-12-17 | Boire | Le point où boire est invisible (demande d'Axel) : il n'y a pas de reflet ni d'éclat pour montrer qu'on peut toucher l'eau ; on boit à chaque rive mais pas au milieu d'un gué très large. | Petit reflet animé à la surface quand on approche ; boire n'importe où le long de la rive. |
| 2026-12-17 | Caméra | Le rendu reste au pixel près : à vitesse constante, le défilement avance d'un ou deux pixels selon l'image, ce qui reste perceptible sur un grand écran. | Décalage sous-pixel du rendu final (viewport rendu avec une marge et décalé d'une fraction de pixel). |
| 2026-12-22 | Restes du redessin PixelLab | Gardés à la main : radeau et pirogue (PixelLab les dessine en biais), 9 taches de sol et l'herbier (damier entre les deux variantes de Wang), eau, chauves-souris, moulins animés, cheval bâté, cascade et source chaude (hors carte), icônes de symboles (croix, zoom, flèches), cadres ornés. Ressources de l'atelier : un seul dessin PixelLab par ressource, les autres aspects en miroir, chacun sur son carré de cuir. | Relancer avec un meilleur prompt quand le crédit revient (mi-janvier). |
| 2026-12-17 | Dessins PixelLab | Héros, aurochs, cerf, biche, loup et 4 arbres phares générés par PixelLab (IA) puis ramenés à la palette (`outils/integrer_pixellab.py`, bruts et demandes dans `outils/pixellab/`). Le héros n'est qu'une des trois variantes adultes tirées au sort. | Décider si le joueur incarne toujours le chasseur ; vérifier les conditions de licence commerciale de l'abonnement PixelLab avant la sortie. |
| 2026-12-17 | Arbres PixelLab | Arbres phares statiques (pas d'image de balancement au vent). | Ajouter une seconde image de balancement si le reste de la forêt bouge. |
| 2026-12-17 | Végétation détaillée | Toute la végétation de la bibliothèque est dessinée en pixels fins (`outils/vegetation_fine.py`), mais par procédé : pas de retouche à la main. La brise ne déplace que le haut des feuillages d'un pixel. Rochers, bois morts, coquillages et termitières restent affinés automatiquement. Les arbres à l'échelle réelle (115-150 u) ont une zone d'action aussi large que leur houppier. Quelques variantes trop proches sont écartées par le contrôle anti-doublon (sapin_3, palmier_2, eglantier_2). | Retouche manuelle ou PixelLab des arbres phares ; zone d'action réduite au tronc ; rochers en pixels fins. |
| 2026-12-17 | Sac à dos et outils | L'équipement est celui du personnage dirigé et vaut pour toute la tribu (pas d'équipement par membre). L'outil ne s'use pas ; la limite de poids (21/12) est celle du meneur, pas de chaque membre. Les vêtements restent portés d'office, sans emplacement dans le sac. | Équipement par membre ; usure ; emplacement de vêtement. |

## Êtres vivants détaillés (fil « Redessiner personnages et animaux », 17/12)
- Les animaux, la tribu (hors héros) sont dessinés par outils/faune.py et outils/etres.py (moteur outils/art_detail.py). Le héros, l'aurochs, le cerf, la biche et le loup viennent de PixelLab : le style du moteur est aligné (contour nuit_1, modelé en 5 tons) mais reste plus simple.
- Oiseaux en vol : les ailes en battement sont vues de profil « un peu par-dessous » ; le plané montre les ailes levées en V. À reprendre si un vol plus naturel est voulu.
- Les tenues de la tribu suivent les vêtements du stock (pagne, vêtement chaud, vêtement léger), mais le héros PixelLab n'a qu'une feuille : sa tenue ne change pas encore.

## Atelier de fabrication (17/12)
- Les produits sans dessin « au_sol » (outils, vêtements, pot, radeau, pirogue) s'affichent sur la peau et dans le livre avec leur petite icône et un « ×n » : à dessiner en grand comme les matières premières.
- Sur un écran presque carré (5:4, 4:3), la fenêtre de l'atelier déborde à droite : le bout de la peau et le bouton du livre sont coupés. Tout reste jouable en 16:9 et plus large ; à rétrécir ou décaler si l'on vise les tablettes.

| 2026-12-17 | Fond PixelLab | Deux plans lointains PixelLab : montagnes et forêt de conifères (forêt, montagne), plaine vallonnée avec rivière (plaine, rivière), agrandi x3 car l'outil plafonne à 400 px : pixels plus gros que ceux des personnages. Ciel retiré par couleur ; la neige encadrée de roche est gardée, mais un liseré de neige en bord de versant peut manquer. Raccord sans couture par une copie retournée : la paire A|B est assemblée en un seul motif répété (monde.gd). Le lointain est tiré par continent (plus par biome) pour que plaine et rivières gardent le même horizon. Le marais n'a pas le fond de plaine (pas encore de fond PixelLab dédié). | Générer des plans séparés (montagnes, collines, forêt) par biome quand les générations le permettent ; retoucher les sommets. |
| 2026-12-17 | Course et gestes | Course au clavier (Maj + direction) et au toucher (double appui) ; pas d'appui prolongé loin du personnage. Gestes PixelLab propres au chasseur ; les autres membres de la tribu gardent leur geste unique. Lance : le geste est un lancer, la lance disparaît. | Appui prolongé pour courir si le double appui gêne ; gestes pour les autres variantes. |
| 2026-12-17 | Artisanat | Les herbes, joncs, palmiers nains et céréales à cueillir reprennent les dessins décoratifs de la bibliothèque (pas de version désaturée distincte). Le hameçon dépend de la vannerie (27 ka) faute de savoir dédié. La viande séchée ne se distingue pas encore par la conservation, car rien ne se gâte. Le racloir agit à la chasse (+1 peau) plutôt qu'au tannage, car la fabrication à l'atelier est immédiate. | Dessins interactifs dédiés, gâchis des réserves (qui rendra le séchage utile), savoir « pêche à la ligne ». |

## Carte vue de dessus (version principale depuis le 18/12)
- La vue de côté est retirée du jeu (scène principale `carte.tscn`, `partie.tscn` exclue des exports), mais son moteur reste dans le dépôt : `partie_carte.gd` hérite de `partie.gd` (qui précharge `monde.tscn`), et une partie des tests (recettes, inventaire, eau, minage, seeds) tourne encore sur la vue de côté. À élaguer : déplacer la logique commune de `partie.gd` dans un script sans monde latéral, porter ces tests sur la carte, puis supprimer `monde.gd`, `generateur_monde.gd`, les segments de fonds et leurs assets.
- Le personnage et les bêtes n'ont que des feuilles de profil : vers le haut ou le bas, ils marchent de profil. Feuilles de face et de dos à dessiner (ou PixelLab le mois prochain).
## Carte vue de dessus (prototype, 17/12)
- Personnages de face et de dos (18/12) : dessinés par le moteur procédural (`outils/etres_face.py`, budget PixelLab de décembre épuisé), plus simples que le profil PixelLab du héros. Quatre vues seulement (face, dos, profil gauche/droite) : en diagonale on garde la vue la plus proche, pas de 3/4. Vues de face/dos : repos, marche, course, ramasser, cueillir, cueillir en hauteur, frapper (abattre, miner, tailler, chasser), boire ; les autres gestes (pêcher au harpon, lancer, ramer, dormir) se jouent de profil. L'outil en main est un galet générique. La vue de face est retournée comme le profil (la bandoulière change d'épaule). Les bêtes restent de profil. À refaire avec PixelLab (personnage 4 directions) quand le budget le permet.
- Écartés de la carte faute de version vue de dessus : cascade, source chaude, oiseaux en vol, héron, étranger fixe de la vue de côté (remplacé par les nomades errants, 18/12). Les recrues suivent le meneur en file jusqu'au feu de la tribu, puis restent immobiles au camp : leur vie autonome sur la carte (boire, manger, errer autour du feu) reste à faire.
- Nomades : un groupe déchargé avec son morceau réapparaît à sa place d'origine quand on revient (comme les hardes) ; ils ne parlent pas, ne commercent pas et ne campent pas. Un nomade enfant n'est jamais recruté. Les campements abandonnés n'ont qu'un aspect par disposition (3 dispositions) et ne varient pas selon le biome.
- Traces persistantes sur la carte (18/12) : le même système générique `traces.gd` pose ses traces à plat (souches, cendres, éboulis, front de taille, foyer, éclats, tessons, corps, pas, flaques ; dessins vus de dessus par `outils/assets_traces_carte.py`, déclarés dans data/traces/ « sprite_carte », « variantes_carte »). Toutes les traces vivent dans un seul calque, même loin du personnage (pas de déchargement par morceau) : les traces de pas et les flaques sont plafonnées (« max »), les autres sont rares. La souche est la même quelle que soit l'essence et la taille de l'arbre (4 dessins) ; la peinture rupestre n'a pas de trace vue de dessus (la paroi de la grotte ne se voit pas) ; le passage d'âge ne déclare pas encore de trace. Les bêtes ne laissent pas d'empreintes ; les pas sont tournés d'un quart de tour au plus près du sens de la marche (pas de diagonale, pour garder les pixels sur la grille).
- Sol (18/12) : la texture de chaque terrain se répète tous les 8 x 8 cases (128 unités), cassée par les nappes (bruit lent) et les détails (hachage) ; les nappes n'ont pas de tranche ni d'arête en 3/4, et les détails ne se posent que sur les cases entièrement couvertes par un terrain. Les nappes et détails ne changent pas avec les saisons (hors teinte du sol).
- Météo de la carte : pluie, neige, brouillard et orage visibles (`scripts/meteo_carte.gd`), flaques sous la pluie forte (data/carte/generation.json « flaques ») qui sèchent en quelques minutes, pas dans la neige tombée, le sable et la boue (« traces_pas »). Le vent ne courbe pas les plantes : le décor est figé à la demande d'Axel (performances). Les flaques ne servent pas à boire et ne se forment pas dans le désert.
- Eau (18/12) : pont de rondins (voir « Pont » du 24/12), radeau sur les lacs, pirogue sur les lacs et la mer, dès qu'on en a une au sac avec une pagaie (pas de mise à l'eau ni d'usure). Le héros et les membres de la tribu rament à genoux (ligne « ramer » des feuilles : outils/anim_pagaie.py pour le héros, outils/anim_pagaie_tribu.py pour la tribu PixelLab, corps repris de « boire ») ; chaque membre a sa propre embarcation sous lui. Les nomades errants n'ont pas l'occasion de ramer. La pagaie n'est exigée que sur la carte, pas dans l'ancienne vue de côté. Rameur vu de profil, même en allant vers le haut ou le bas. Les bêtes ne prennent pas les ponts. Le départ peut tomber sur une terre bordée de fleuves (on ne vérifie pas qu'elle est assez grande).
- Poissons : silhouettes de profil vues à travers l'eau (pas de feuille vue de dessus) ; ils nagent sans fuir vraiment. Grottes : une butte rocheuse percée d'une bouche, trois dispositions (l'intérieur : voir « Intérieur des grottes »).
- Minage sur la carte (18/12) : les rochers du décor se cassent avec le modèle de data/carte/generation.json « rochers_minables » ; leur image ne montre pas les veines (pas de lignes de minerai). Le geste au percuteur reprend la ligne « tailler » (accroupi), les pics sont la pioche PixelLab recolorée (outils/anim_minage.py) : la forme de la tête reste celle d'une pioche.
- Carcasses : trois espèces seulement, dessinées en code, sans charognards ni décomposition.
- Patauger : seules les petites rivières à gué enfoncent jusqu'aux genoux ; pas d'éclaboussures à la course.
- Faune : une harde par espèce et par territoire de 2 x 2 morceaux, tirée morceau par morceau (deux hardes peuvent se trouver de part et d'autre d'une limite de territoire) ; l'écart entre solitaires n'est vérifié qu'à l'intérieur d'un morceau. Les hardes ne migrent pas d'une saison à l'autre.
- La géologie du minage (filons) se lit encore selon la seule abscisse x de la roche.
- Collisions simples : un disque aplati au pied des arbres et rochers, l'eau d'après les quatre coins de la case lissés (à quelques pixels près du bord dessiné). Le personnage glisse le long des obstacles mais ne cherche pas de chemin : toucher un point derrière une forêt dense peut l'arrêter contre un tronc.
- La température et l'humidité changent sur quelques kilomètres : désert et toundra peuvent se trouver à une heure de marche l'un de l'autre. À régler en jouant (`data/carte/generation.json`, fréquences des bruits).

## Campement et tâches des villageois (18/12, carte vue de dessus)
- Les villageois ne cherchent pas de chemin : coincés contre un tronc ou l'eau, ils oublient leur cible 40 s et en prennent une autre. Une tâche sans cible atteignable (pas de branches, pas d'outil pour abattre) les laisse flâner autour du feu.
- La récolte d'un villageois entre directement dans la réserve du camp ; le retour au feu toutes les 4 récoltes est une mise en scène (pas de charge portée).
- Les outils sont ceux du stock pour toute la tribu (pas d'outil par villageois) : un seul biface suffit pour que tous abattent.
- Les gestes des villageois reprennent l'animation de leur feuille de profil (pas de geste dédié au bâtir, au tannage, au tissage).
- Bâtiments dessinés par procédé (`outils/assets_camp.py`), une seule image chacun (le foyer de pierres a 3 images de flammes) ; pas d'intérieur où entrer, pas de version décorative désaturée.
- Le sanctuaire (âge du bronze) attend que l'Antiquité soit ouverte ; le four de fondeur donne du cuivre mais rien ne s'en sert encore.
- Le placement refuse tout chevauchement de dessins avec un bâtiment, un arbre ou un rocher : en forêt dense, il faut chercher une clairière (pas encore d'abattage automatique pour faire place).
- Assises des bâtiments (sol tassé, touffes au pied des murs, sentiers vers le feu, `generation.json` « assises ») : dessins par procédé (`outils/assets_assises_carte.py`), pas PixelLab. L'assise suit le terrain de la case au centre du bâtiment (pas de plaque à cheval sur deux terrains) ; elle disparaît avec le bâtiment au lieu de laisser une aire abandonnée ; les sentiers relient chaque bâtiment au feu le plus proche en courbe douce, sans contourner les autres bâtiments ni les arbres (ils passent dessous, au ras du sol).

## Cohérence d'ensemble (audit du 18/12)
- Vue de dessus (corrigé le 18/12) : poissons, grottes, bords d'eau, pont, radeau, pirogue et filon de cuivre sont sur la carte (tests/test_savoirs_carte.gd) ; pêche, nasse, radeau, pirogue, pont, peinture pariétale et le pont vers le bronze sont donc atteignables.
- Le radeau, la pirogue et la malachite n'ont pas encore d'usage (navigation et bronze à venir). Le pot sert de creuset au four de fondeur, mais pas encore à stocker l'eau ou à cuire une bouillie.
- Les clés « debloque » des savoirs sont pour la plupart de simples libellés : seules « abattre », « chasser » et « chasse_distance » sont lues par le jeu ; les recettes sont liées à leur savoir par « requiert ».
- Le lion des cavernes ne vit plus en savane (félin des steppes froides) : la savane n'a plus que la hyène comme prédateur, en attendant un lion de savane dessiné.
- Rites funéraires : la tombe à l'ocre et le tumulus réconfortent la tribu (bonus d'état du jour) mais le deuil ne pèse pas encore sur le bonheur (pas de bonheur dans les besoins).
- Arbre des savoirs : habillages de la préhistoire (peau blanchie, médaillons d'os) et de l'âge du bronze (lin, médaillons de bronze, 18/12) ; les âges suivants reprennent le dernier habillage déclaré. Le coût affiché à droite d'un savoir éclairé suppose qu'il n'a pas encore de branche fille visible, ce qui est vrai par construction (un savoir n'est deviné qu'après la maîtrise de son parent).

## Cueillette : baies, fruits, grains et légumes (18/12)
- Chaque plante donne sa propre ressource (mûres, noisettes, orge sauvage…), rangée dans une famille (« baies », « fruits », « noix », « cereales », « legumineuses », « legumes ») : les coûts et les listes du camp qui nomment une famille acceptent tous ses membres. Les anciennes ressources génériques restent pour les sauvegardes et les coûts.
- Les plantes ne poussent que dans leurs biomes (l'olivier sauvage dans les collines et aux marges sèches du désert, l'argousier sur les pentes, en montagne, dans la toundra, sur les dunes et les graviers des rivières).
- Les aliments n'ont pas encore de recette propre (farine, bouillie, huile d'olive, vin) : ils nourrissent, désaltèrent (melon tsamma, raisin) ou soignent (vitamines), et comptent pour les repas variés. L'olive reste peu nourrissante tant qu'aucun savoir ne la prépare.
- Le gland du chêne, le fruit du baobab et la noix de kigelia ne sont pas cueillables : ces arbres s'abattent (un objet n'a qu'une action).
- Le riz sauvage asiatique et le sorgho africain se côtoient avec les plantes d'Europe : le monde est un assemblage de biomes, pas une carte réelle.
- Plantes d'Amérique (27/12) : cactus, agaves et cyprès chauves sont devenus euphorbes, aloès et aulnes blancs (`outils/assets_plantes_ancien_monde.py`). Les identifiants gardent l'ancien nom (`cactus_colonne`, `figuier_barbarie`, `agave`, `cypres_chauve`), pour ne pas décaler les mondes sauvegardés. Les anciennes images restent dans le dépôt, sans usage.
## Sommeil et lit de feuilles (18/12)
- Le lit se pose à la place la plus dégagée à trois écarts au plus du personnage : au cœur d'un bois très serré, un feuillage peut encore en couvrir une partie (environ 1 essai sur 15) ; la flèche du guide y mène quand on tombe de sommeil.
- Dormir dure quelques secondes (6 s au lit de feuilles) et remplit la jauge, de jour comme de nuit : la nuit ne passe pas plus vite pendant le sommeil.
- Pas de dessin « allongé » dans les feuilles des personnages : le dormeur est l'image de repos tournée d'un quart de tour, posée sur le lit.
- Le dormeur (23/12) est tiré du geste « ramasser » (ou « boire ») de chaque personnage, basculé image par image, et les lits de feuilles sont recousus à taille d'homme à partir du dessin PixelLab (`outils/assets_sommeil.py`, crédit PixelLab épuisé) : une seule pose, il ne se retourne pas. À refaire avec PixelLab quand le crédit revient.
- Un villageois fatigué sans lit à portée s'allonge où il est (récupère 60 %) ; le joueur, lui, a besoin d'un lit. Deux villageois peuvent dormir sur le même lit.
- Une fois la tribu gérée en commun (feu de la tribu), la jauge de sommeil suit l'état de la tribu comme les autres besoins : on ne gère plus le sommeil de chacun.
- La date du lit de feuilles (1,8 million d'années, *Homo erectus* dormant au sol) est une estimation ; les plus vieilles couches conservées ont 200 000 ans. `docs/arbre-prehistoire.md` ne le liste pas encore.
- 2026-12-18 (PixelLab, lot 1) : héros PixelLab ~30 unités de haut (1,85 m) contre 26 pour la tribu procédurale ; cadre 40x40. Geste « frapper » : PixelLab dessine une hache à double lame d'allure métallique, lame repeinte en silex par `integrer_heros.py` (à redessiner). Sols PixelLab : couleurs accordées par appariement de clarté, donc des teintes intermédiaires hors des 53 couleurs de la palette ; marais encore trop chargé ; eau gardée procédurale. Tribu, enfants et nomades restent procéduraux jusqu'au lot suivant.
| 2026-12-18 | Prédateurs (vue de dessus) | Réactivés en douceur (data/carte/generation.json « predateurs ») : un au plus par territoire de 3x3 morceaux, rien à moins de 900 unités du départ. La torche équipée protège le meneur et ceux qui marchent près de lui (l'équipement est commun à la tribu) ; elle ne s'use pas et n'éclaire pas encore. Les bêtes ne sont pas sauvegardées : un prédateur effrayé revient à sa place quand son morceau est rechargé. Les villageois autonomes ne fuient pas d'eux-mêmes ; pas d'animation de morsure. Les prédateurs ne chassent pas encore le gibier. | Torche lumineuse qui se consume ; réflexe de fuite vers le feu ; morsure animée ; chasse du gibier par les prédateurs ; sagaie pour les abattre. |
- Fenêtres : seul l'habillage de la préhistoire existe (cuir tressé, disques d'os). Les âges suivants reprennent le dernier habillage déclaré jusqu'à ce que leur palette et leur « interface » soient dessinées. Les cartes de bâtiments du camp restent pâlies quand on ne peut pas les bâtir (choix de lisibilité de l'état, pas de l'habillage).
- Fenêtres : habillages de la préhistoire (cuir tressé, disques d'os) et de l'âge du bronze (laine teinte, bronze riveté). Les âges suivants reprennent le dernier habillage déclaré jusqu'à ce que leur palette et leur « interface » soient dessinées. Les cartes de bâtiments du camp restent pâlies quand on ne peut pas les bâtir (choix de lisibilité de l'état, pas de l'habillage).

## Passage à l'âge du bronze (18/12)
- L'étain se mine dans un seul granite par très grand territoire ; en vrai, il venait surtout des graviers de rivière (étain alluvial) et du commerce lointain. Pas de lavage des sables ni de commerce pour l'instant.
- Le bronze est coulé à l'atelier (moule d'argile compté dans la recette) et non au four de fondeur ; l'alliage, lui, se fait bien au four. Le four fait la première transformation possible : avec cuivre et étain au stock, il allie plutôt que de fondre la malachite.
- La falaise de granite reprend la forme de la falaise de basalte, repeinte (pas de dessin propre) ; les grains de cassitérite sont les rognons de silex recolorés.
- Le passage d'âge est célébré par un bandeau et un message, sans trace persistante sur la carte (le système existe en vue de dessus, mais le passage d'âge n'en déclare pas) ni fête de la tribu.
- Un seul savoir d'Antiquité pour l'instant (le bronze) : roue, écriture, irrigation, fer restent à faire. L'onglet Antiquité de l'arbre est donc presque vide.
- Palette de l'Antiquité : famille bronze, patine, lin, guède et garance ajoutée à celle de la préhistoire ; seuls les assets qu'elle liste peuvent l'employer. Le décor de la carte reste dans la palette préhistorique.
- L'habillage par âge remplace les images de l'interface une à une (« interface.textures ») : les icônes de boutons (sac, arbre, livre…) restent celles de la préhistoire.

## Effets visuels des actions (18/12)
- Un seul système (`scripts/effets.gd`, `data/effets.json`) : petites particules d'un pixel d'art, volontairement discrètes (demande d'Axel : « c'est du détail »).
- Les coups sont rythmés par une cadence fixe (`cadence_s`), pas par l'image d'impact de l'animation : un éclat peut tomber un rien avant ou après le geste.
- Les particules passent devant tout (feuillage compris) ; elles ne sont pas triées en profondeur avec les objets.
- Les villageois autonomes ont les mêmes effets que le joueur ; les nomades et les bêtes n'ont que la poussière de fuite, les éclaboussures et la buée.
- La buée du souffle se place d'après la taille de l'image (pas de point « museau » déclaré par espèce).

## Saisons, météo et cuisine sur la carte (18/12)
- La météo de la carte (`scripts/meteo_carte.gd`) prolonge celle de la vue de côté (`scripts/meteo.gd`) : même temps tiré de la graine, mêmes réglages ; seul le dessin vu d'en haut change. Le vent ne courbe pas encore les plantes de la carte (pas de souplesse posée sur leurs sprites).
- L'hiver blanchit la carte par échange de couleurs de la palette (`couleurs_carte` de l'hiver dans `data/saisons.json`) : pas de vraie couche de neige qui s'accumule ou fond ; les pas s'y impriment une fois la neige tombée (traces persistantes). Les zones chaudes (désert, savane) sont épargnées grâce à un masque d'une case sur deux autour du personnage : à leur lisière, la limite reste en marches de 32 unités.
- Neige et saisons (23/12) : le temps des biomes froids se règle par saison entière (`meteo_remplace_saisons`) : neige au printemps et en automne, pluie l'été, sans mois de transition. Au cœur le plus froid de la toundra, les plaques de neige tassée du sol restent toute l'année, comme des névés.
- Le froid ressenti = biome + saison + pluie ou neige − abri le plus proche (feu, grotte, hutte, source chaude). Le feu ne retire qu'un niveau : sous la neige, aux collines ou en montagne, il faut aussi un vêtement chaud. Au-delà de 2 niveaux, la santé baisse (`data/besoins.json`, « degats »).
- Posées sur la peau, des ressources d'une même famille valent le coût de la famille (2 grains d'engrain = « 2 céréales ») ; mais le prélèvement prend dans le sac les membres les moins nourrissants, pas forcément ceux posés.
- Les plats cuisinés (farine, galette, bouillie, soupe) n'ont qu'une icône : pas d'image posée sur la peau de l'atelier ni de geste « moudre » dédié. La meule et le pot ne se voient pas dans les mains.
- Bouillie et soupe exigent un pot ; en vrai, on faisait aussi bouillir de l'eau avec des pierres chauffées dans une peau, bien avant la poterie : pas modélisé.

## Début de partie rapide (18/12)
- Le chronométrage (`tests/test_debut_rapide.gd`) est celui d'un joueur qui connaît le chemin et ne combine jamais à l'aveugle ; il ne mange ni ne boit (besoins remis à plein) et contourne l'eau par petits détours. Un vrai premier joueur mettra plus longtemps : l'objectif de 10 minutes n'est vérifié qu'en ordre de grandeur.
- Les objets du départ (`depart.autour`) sont des objets posés (comme le premier inconnu) : ils s'ajoutent au peuplement de la graine sans le remplacer et sont sauvegardés avec les objets du joueur.
- La vérification des recettes pressenties tourne une fois par seconde de jeu sur toutes les recettes à bloc `decouverte` (six aujourd'hui) ; à revoir si elles deviennent des centaines.
- Cadres de fenêtres « cuits » sur le processeur (Hud.cuire_9_tranches) : la répétition des tranches par la carte graphique zébrait les grandes fenêtres dans Chrome sur Android. Les boutons et les cases gardent la répétition matérielle (petits, pas de défaut constaté) ; à cuire aussi si un téléphone en montre.
- Arbres PixelLab (18/12, lot 2a) : les 59 arbres de la bibliothèque sont dessinés par PixelLab (`outils/pixellab/arbres_pro.py`), image fixe, sans souche ni version abattue dessinée par PixelLab ; les fruitiers, buissons à baies et arbres phares de profil (`arbres_phares.json`) restent à l'ancien style. Tailles prises sur le dessin (un peu plus petites que l'échelle de référence pour les plus grands, 256 px au plus). À faire : fruitiers et buissons, souches.
- Tribu PixelLab (18/12, lot 2b) : homme, femme et enfant redessinés en trois tenues avec 8 gestes (repos, marche, course, ramasser, cueillir, cueillir en haut, frapper, boire) en face, dos et profil. Les autres gestes (lancer, pêcher) reprennent « frapper » ou « ramasser » ; le geste « ramer » des recrues est ajouté par outils/anim_pagaie_tribu.py (pagaie dessinée par-dessus la pose à genoux de « boire »). Le héros n'a toujours qu'une tenue (sa feuille ne change pas avec les vêtements). Les anciennes feuilles humain_b/c et enfant restent dans assets/ (plus déclarées) : à supprimer avec le moteur latéral.
- Nature et faune PixelLab (18/12 soir, lot 3) : toute la bibliothèque (447 éléments, 3-4 variantes par espèce) et les 17 bêtes sont dessinées par PixelLab. Les objets des lots « pro » remplissent leur cadre : certains rochers et fleurs sont plus grands que l'échelle de référence (ex. granit ~80 px au lieu de 64). Aspect « cueilli » : baies et fruitiers redessinés sans fruits (edit-image-pixen) ; céréales = bas des tiges ; champignons et légumes = restes génériques. Bêtes : 14 sur 17 ont aussi face et dos (lot 4) ; ours, lion des cavernes et mammouth restent de profil (crédit épuisé) ; le lion des cavernes a une crinière et paraît de trois quarts face ; la biche est tachetée comme un faon ; l'aurochs ressemble à un bison. À refaire quand le budget revient.

## Sons (18/12)

- Aucun hurlement de loup retenu par Axel (deux tours d'écoute). Pas de ritournelles (découverte, maîtrise, arrivée, deuil) pour l'instant. Le tonnerre ne gronde que si la météo de la carte tire un orage.
- Les quatre morceaux de musique sont assemblés à partir des enregistrements validés (tambours, flûte, tambour sur cadre) par `outils/sons_cc0/musique.py` ; Axel n'a pas encore écouté l'assemblage lui-même.
- Les aperçus Freesound utilisés sont des mp3 128 kb/s ; pour la version vendue, retélécharger les originaux (compte Freesound) et relancer `outils/sons_cc0/traiter.py`.

## Flancs de montagne et blocs à miner sur la carte (18/12)
- Les flancs (granite, basalte, grès), les blocs et la craie à miner ont un dessin vu de dessus en 3/4 (`outils/assets_flancs_carte.py`) : prismes de roche serrés, dessus éclairé à lichens, faces à joints, colonnes ou lits, éboulis au pied. Trois ou quatre dessins par roche, choisis par la graine, retournés au hasard. Dessinés par procédé, sans retouche à la main ni PixelLab.
- Chaque coup de pic entame les blocs de devant (une image par étape) ; la roche fraîche est plus claire. Les veines (ocre, silex, malachite, cassitérite) sont sur la face avant seulement, pas sur le dessus.
- Le filon de cuivre reprend les dessins du flanc de basalte (il doit avoir l'air ordinaire) ; le granite à étain a ses trois dessins.
- L'emprise au sol reste un disque au pied (data/carte/generation.json « solides ») : on peut passer derrière la partie haute d'un flanc, qui devient translucide. On ne grimpe pas sur les flancs et ils ne font pas de falaise continue : la montagne reste un sol rocheux semé d'escarpements.

## Antiquité (18/12, fil « Faire avancer l'âge du bronze »)

- Les caravanes de la carte restent immobiles ; celles qui font halte au camp (une fois le commerce maîtrisé)
  apparaissent et repartent sans qu'on les voie marcher.
- Le héros choisit son échange dans une fenêtre ; un villageois au comptoir prend la première offre possible.
- Canaux (24/12) : l'eau ne connaît ni pente ni débit, un seul canal arrose autant qu'on veut ; il passe sous une palissade sans la gêner ; il ne part que d'une eau douce (rivière, fleuve, lac), jamais d'un puits. Les villes voisines ont une fontaine sans canal dessiné. Les champs de la cité profitent d'un canal qui les longe (`data/cite.json`), les maisons non.
- Les convois de marchands (marchand + chevaux de bât) errent autour de leur lieu de départ : ils ne vont pas
  d'une ville à l'autre. Le cheval de bât est le cheval sauvage repeint et bâté, de profil seulement.

- Âge du bronze complété (23/12) : la maison de briques, la stèle, la balance et le soufflet sont dessinés par code
  faute de crédit PixelLab. Le soufflet à planches est d'une forme plus tardive que les soufflets de peau foulés au pied
  de la tombe de Rekhmirê. La balance n'agit pas elle-même : c'est le savoir maîtrisé qui améliore les offres.
- Âge du bronze, deuxième partie (23/12) : l'araire est tiré à la main dans le jeu (pas de bœufs attelés) et c'est le
  savoir maîtrisé qui agit sur le champ, comme le soc. Le grand bain est étanché à l'argile, faute de bitume dans le
  jeu (à Mohenjo-Daro : plâtre de gypse et bitume). Aucun égout n'est dessiné hors du bassin.
- La monnaie (2 650 ans) descend du commerce de l'étain et peut encore s'apprendre avant le fer.

## Version Android (18/12)
- L'APK de test est fait sans Gradle (modèle Android précompilé de Godot) : il vise l'API 35 et ne peut pas devenir un AAB pour le Play Store. Il faudra l'export Gradle avec le vrai SDK Android (voir `docs/android.md`).
- APK signé avec une clé de test (dossier partagé `builds/android/cle-test/`), pas la clé d'envoi définitive du Play Store.
- Pas d'essai sur téléphone ni émulateur depuis la session cloud : l'APK est vérifié (signature, icônes, bibliothèques arm64 et armv7), le jeu au doigt a été éprouvé par la version web sur téléphone.
- Pas de rendu Vulkan (Mobile) : le rendu Compatibilité reste, comme sur PC et web.
- Végétation et biomes (18/12 soir, demande d'Axel « la végétation doit être en accord avec le biome ») : une règle de peuplement commune à plusieurs biomes posait n'importe laquelle de ses variantes dans chacun (chêne dans le désert, sapin en plaine). Le générateur de la carte filtre désormais par biome de la case (`objets_permis`, réglages `vegetation_biomes` / `vegetation_en_plus` / `vegetation_exclus` de generation.json, test `test_vegetation_biome`). Les étiquettes « biomes » de la bibliothèque restent celles de la vue de côté (« riviere », « transition ») : à revoir espèce par espèce dans outils/bibliotheque.py.
- Joueur automatique d'équilibrage (`tests/joueur_auto.gd`, 18/12 soir) : il ne cherche pas de chemin (détours au hasard quand il bute, comme `test_debut_rapide`) ; il lit dans les données quel geste ou quelle recette fait avancer un objectif, l'équivalent de ce que l'interface montre au joueur, mais il trouve les recettes inconnues en combinant sur la peau, guidé par les ressources de la recette visée (un joueur qui lit l'objectif devine les ingrédients, pas les quantités). Il ne se bat pas, ne gère ni vêtements ni échanges des marchands, et pose ses bâtiments à l'endroit proposé par le camp. Ses chiffres mesurent l'équilibre pour un joueur appliqué, pas pour un débutant.
- Géologie de la carte (18/12 nuit, Axel « et pour les pierres et tout le reste ») : socle par province carrée de 48 cases (`geologie_carte`), sans lien avec les filons de minerais de `data/minage.json` (encore calculés à la manière de la vue de côté). Les frontières de province sont droites (invisibles en pratique, seules les roches changent). À terme : provinces par bruit et filons rattachés au socle.

- Habillage médiéval : la frise des fenêtres reste un zigzag sobre ; une frise enluminée (rinceaux d'or et de vermillon) serait plus riche.
- Équilibrage du 19/12 (joueur automatique) : ration de la tribu ramenée à 45 par adulte et 22 par enfant (contre 90/45), rayon de travail des villageois porté à 520 unités, souche à amadouviers à 2 amadou par geste, idée qui vient seule (bloc « decouverte ») pour l'abri de branches, le vêtement léger et le pic de pierre. Les villageois vident encore les buissons proches du camp sans en replanter : la famine peut revenir avec une grande tribu tant que la cueillette ne repousse pas plus vite ou que l'agriculture n'est pas là.
- Fenêtre des bâtiments de production (19/12, `scripts/fenetre_poste.gd`) : le monde est en pause pendant qu'elle est ouverte, et le geste y dure la durée d'usage × 0,5 bornée à 1-3 s (`data/camp.json`, `fenetre_poste`). La faim et le temps n'avancent donc pas pendant un « Tout ». Le champ (rien à apporter) n'a toujours pas de limite de récolte en dehors de la saison.
- Test complet du 19/12 soir (joueur automatique) : cinq plantes de data/objets/artisanat.json (céréales sauvages, joncs, herbes hautes, herbes de savane, palmier nain) pointaient vers des images renommées par le redessin PixelLab et étaient invisibles sur la carte ; elles reprennent l'image de la bibliothèque (test_assets vérifie désormais toute image nommée dans data/). La cueillette des villageois ne rapporte plus que ce qui se mange (« aliments » dans data/camp.json) ; les herbes et fibres restent au meneur. Le bûcheron s'arrête à 60 bois en réserve (« assez »). Le percuteur coûte un galet au lieu de 2 silex.
- Gestes d'outils (20/12, refaits le 23/12, demande d'Axel « une animation pour la lance et tous les outils ») : PixelLab étant à zéro, chaque geste est composé (`scripts/outillage.gd`, `data/outils_en_main.json` « mouvements ») avec cinq attitudes sans outil déjà présentes dans les feuilles (debout, grand pas, bras levé, bras tendu, penché) et l'outil dessiné dans la main, sur toute la course du coup. Restes : un seul bras travaille (à l'arc, la corde se tend sans que l'autre main la tire ; pas de prise à deux mains sur la hache ou le pic) ; la main est parfois décalée d'un ou deux pixels ; héros en tenue légère de profil et tribu en cape de fourrure ne lèvent pas le bras (l'outil seul fait la course). La lampe et la torche n'ont pas de geste : entrer dans une grotte est immédiat. À remplacer par des animations « frapper à mains vides » PixelLab quand le crédit revient. Les villageois jouent les mêmes gestes avec le meilleur outil de la barre ; sans outil, ils gardent l'ancien geste dessiné.
- Héros en tenue légère, de profil : les rangées « cueillir_haut » et « boire » de `sprites/heros_pl_vetement_leger.png` sont vides (personnage invisible le temps du geste). Constaté le 20/12, antérieur à l'outil en main ; à régénérer.
- Feux et flammes (20/12, demande d'Axel « refait avec PixelLab le feu et l'animation des flammes ») : le crédit PixelLab du mois était épuisé (2 014/2 000). Les flammes (8 images en boucle) et les bases des foyers sont dessinées par `outils/assets_feu.py` (champ de chaleur rongé par un bruit qui monte). À refaire avec PixelLab dès que le crédit revient : même nom de feuille, même cadre, rien à coder (`data/flammes.json`). Les flammes ne suivent pas le travail des fours (elles brûlent tant que le four existe) ; la lumière des feux éclaire aussi en plein jour (déjà le cas avant). L'arbre en feu n'est pas sauvegardé : une partie rechargée pendant l'incendie le retrouve intact.
- Pistes « À chercher » et feuilles (20/12, demande d'Axel « tout est trop compliqué à trouver », « c'est difficile de trouver des feuilles ») : les pistes sont déduites des données (`scripts/pistes.gd`, `data/pistes.json`) ; les lieux sont les biomes des règles de peuplement, pas ceux de la partie en cours (on ne dit pas « à 200 pas au nord »). Les objets posés hors peuplement (flancs de montagne) ont leurs lieux écrits à la main dans `data/pistes.json`. Les buissons feuillus (buisson, genêt, houx, saule arctique) gardent la même image quand on les a dégarnis : il leur faudrait une image « dégarni » (PixelLab quand le crédit revient).

## Prospection de l'étain dans les torrents (20/12)

- Le geste de lavage à la batée (« laver ») fait tourner la batée devant le personnage accroupi ; le corps, lui, reste immobile (crédit PixelLab épuisé).
- Les bancs de graviers sont posés au centre d'une case de berge : ils ne suivent pas exactement la courbe du courant.
- `flanc_etain` (granite à cassitérite) n'est plus posé sur la carte mais reste déclaré pour les anciennes parties sauvegardées ; à retirer quand on cassera la compatibilité des sauvegardes.

## Croix rouge de fermeture (20/12)

- Une seule croix (disque d'os, croix d'ocre rouge, `outils/assets_fermer.py`) pour tous les âges : un âge peut la remplacer par la sienne via `ages[].interface.textures` (`ui/fermer_croix.png`), aucune variante bronze/fer/médiévale n'est encore dessinée.
- La fenêtre de défaite n'a pas de croix (on n'en sort qu'en choisissant comment repartir).
| 2026-12-22 | Dessins des objets (peau, livre, sac) | 88 objets refaits au lot 15 par planches de neuf (une génération PixelLab la planche, solde épuisé). Moins justes que les autres : le radeau (deux rondins et une perche), le harpon (pointe en os alors que sa fiche parle de silex), la vesce (fleurs bleues), la batée (terre cuite plutôt que bois). Les icônes de 20 px et les outils tenus en main sont des réductions du même dessin. | Reprendre ces quatre dessins quand des générations reviennent, puis relancer `outils/dessins_objets.py` et `outils/outils_en_main.py`. |
| 2026-12-22 | Paysage | Les morceaux de carte se génèrent sans se voir : les pierres restent à 16 unités de leur bord, et moins d'une sur cent passe encore devant la ramure d'un arbre du morceau voisin. Une partie commencée avant garde ses anciens biomes (montagne contre désert), mais profite des nouveaux sols et du rangement par plans. | Prévoir les éléments du bord des morceaux voisins si cela se voit. |
| 2026-12-20 | Atelier (fabriquer en lot) | Les cases de choix à droite de la peau en montrent 4 au plus. Un lot se fait d'un coup (la fenêtre de l'atelier met le jeu en pause) ; une recette qui pose un objet dans le monde (feu, abri, pont) reste à l'unité. | Faire défiler les choix s'il y en a plus de 4. |
| 2026-12-20 | Guide | (21/12 : le guide va maintenant jusqu'au premier bronze.) Ses textes sont en français seulement. La flèche vise l'objet le plus proche à vol d'oiseau, sans chercher de chemin (un objet de l'autre côté d'une rivière peut être montré). | Étendre les étapes dans data/tutoriel.json (poterie, cuivre) si les joueurs se perdent ; chemin à pied si la flèche trompe. |
| 2026-12-20 | Arbre (un seul parent par savoir) | Quelques parents sautent une époque faute de savoir plus proche qui ait du sens : alphabet et monnaie descendent de l'écriture et du commerce de l'étain sans passer par le fer. La charrue lourde, elle, descend du moulin à eau depuis le 23/12 : elle s'apprenait 6 à 12 minutes après le bronze, avant l'alphabet (joueur automatique, 5 parties). L'éclairement par les événements retient le joueur en pratique. | Revoir si le joueur automatique montre des sauts gênants. |
| 2026-12-21 | Âges des sauvegardes | Une sauvegarde d'avant le 20/12 n'enregistre pas la durée d'une année : on la reconnaît à son fondateur qui paraîtrait plus jeune que l'âge de départ, et on la recale sur 96 s par an. Si le fondateur est mort et que le premier membre est un enfant né en jeu, une partie récente pourrait être recalée à tort (enfants vieillis). | Rien tant que la durée d'une année ne change plus ; les nouvelles sauvegardes enregistrent leur durée. |
| 2026-12-21 | Points de savoir | Le bloc `apprentissage` des savoirs garde `cout` et `temps_chercheur`, qui ne servent plus, et `objectifs`, qui ne bloque plus rien (premiers essais pour le guide et le joueur automatique). L'état « en_apprentissage » reste reconnu dans les recettes (`requiert.etats`) et les vieilles sauvegardes. Le barème des points (1 par première fois, 2 pour un filon, une grotte, un premier feu, un nouveau venu) est un premier réglage. | Élaguer `cout`/`temps_chercheur` des données ; renommer `objectifs` en `premiers_essais` ; régler le barème avec le joueur automatique. L’étain des torrents n’est pas trouvé en 2 h par le joueur automatique : guider vers les torrents de montagne si les joueurs s’y perdent aussi. |
| 2026-12-21 | test_seeds | Le test des graines porte sur l'ancien monde latéral, plus joué : 60 graines par défaut au lieu de 300, déterminisme vérifié sur les 20 premières (9 min 20 → environ 2 min). | Le retirer avec l'ancien moteur. |

## Carte du monde (21/12)

- La carte assemblée à l'ouverture se limite à `vue_max_morceaux` morceaux autour du personnage (24, soit ~1 150 cases de côté) : un explorateur qui irait plus loin ne verrait pas ses terres lointaines sans y retourner. À lever si besoin par un assemblage à la demande pendant le défilement.
- Carte détaillée (23/12) : les symboles semés suivent le terrain, pas les vrais arbres ni rochers un par un (un bois abattu reste boisé sur la carte). Une route n'est retenue qu'à l'ouverture de la carte, autour du personnage. Après avoir rouvert une très longue partie, la carte se redessine en tâche de fond quelques secondes ; l'ouvrir aussitôt la fait attendre (environ 1 s pour 200 morceaux sur la machine de test).
- Repères du joueur (23/12) : à plusieurs, chacun reçoit ceux de l'hôte en entrant puis garde les siens pour lui ; ceux d'un invité ne sont pas sauvegardés. Pas de nom à écrire, huit symboles seulement. Sous terre, ceux du dehors ne montrent pas la sortie.
- Portraits de la tribu (23/12) : ils reprennent les dessins du monde, donc deux villageois de même silhouette, de même tenue et sans teintes choisies ont le même visage. De très loin, les repères du joueur, dessinés par-dessus, peuvent en cacher.
- Distances au bord de la carte (23/12) : quand trop de repères se serrent dans un coin, celles qui n'ont pas de place libre ne s'écrivent pas ; dézoomer ou glisser les montre.
- Pas de pincement à deux doigts dans la fenêtre de la carte (galets − / + à la place).
| 2026-12-22 | Chantiers pièce par pièce | Chaque ressource déposée ajoute sa pièce (data/chantiers.json). Les pièces visibles sont découpées dans le dessin final ; la charpente et les noyaux de pierre ou d'argile, cachés à la fin, sont dessinés par `outils/assets_chantiers.py`, pas par PixelLab. Les coûts de dix bâtiments ont changé pour contenir ce qu'on voit (paille, peaux, pierres de bordure) ; un plan déjà commencé avant la mise à jour demande les matières en plus. Un bâtiment à plusieurs dessins (charrette, horloge, four à chaux, cadran, haut fourneau, champ de légumes) se bâtit toujours avec le premier. | Charpentes PixelLab pour l'abri et les huttes ; pièces pour les autres dessins d'un même bâtiment. |
| 2026-12-21 | Interface discrète (barre, réservoirs, petit nom) | Les petites icônes du haut et leur disque de cuir, les réservoirs des besoins et le cartouche du petit nom gardent le style de la préhistoire à tous les âges (les fenêtres, elles, changent d'habillage). Le nom qui apparaît au survol d'un objet de la carte est son nom de données, en minuscules (« chêne »). Plusieurs membres peuvent porter le même prénom (data/population.json « noms »). | Déclarer des variantes par âge dans « interface.textures » ; vérifier les noms d'objets ; tirer les prénoms sans doublon. |
| 2026-12-24 | Sons des dangers | Dans une partie à plusieurs, seul l'hôte entend une maison céder ou le feu gagner une maison voisine. | Faire partir ces deux sons du dessin de la ruine et du feu, vu par tous. |
## Monde vivant (21/12)

- Les voisins (tribus, hameaux, villages, villes) réutilisent les bâtiments du camp du joueur (tente, maisons de torchis et de briques, agora, thermes, fontaine…) : il n'y a pas encore de maisons propres aux âges suivants (maison romaine à tuiles, maison médiévale à colombages). Une ville antique ou médiévale est donc faite de maisons de briques à toit plat autour de ses monuments. À dessiner (PixelLab quand le crédit revient) puis à brancher par un palier « remplace » dans data/monde_vivant.json, sans code.
- Les voisins ne font que vivre sous les yeux du joueur : on les salue, on échange au comptoir et avec les marchands, mais ils ne recrutent pas, ne se battent pas, ne cèdent pas de savoir. Leurs ouvriers font le geste d'abattre sans faire tomber l'arbre.
- Une route est une courbe douce tirée de la graine entre deux établissements ; elle ne cherche pas de chemin : une route qui croiserait un lac, la mer ou un grand fleuve n'est pas tracée (les petites rivières se passent à gué). Elle peut passer sous un arbre.
- Les convois de marchands ne sont pas sauvegardés : leur place sur la route se recalcule depuis l'heure du jeu quand ils réapparaissent hors de vue.
- La carte qui se dévoile (autre fil) ne montre pas encore les établissements ni les routes.

## Jouer à plusieurs (21/12)

- La mise en relation passe par quatre services publics gratuits à la fois : PeerJS (qui met parfois plusieurs minutes à répondre, et raccroche dès qu'un message n'a pas la forme exacte des siens : OFFER, ANSWER, CANDIDATE) et trois messageries MQTT ouvertes à tous, faites pour des essais (HiveMQ, EMQX, Mosquitto). Aucun n'est garanti. Pour un jeu vendu, il faudra un service à nous.
- Sur ces messageries publiques, tout est chiffré avec le code du lien et le nom des appareils n'y est qu'une empreinte ; qui a le lien peut entrer dans la partie et connaître l'adresse internet des joueurs, comme pour toute liaison directe.
- Quand aucun chemin direct n'existe (4G, deux box), la partie passe par des relais TURN gratuits et sans compte : ceux de PeerJS et Open Relay (20 Go par mois partagés entre tous leurs utilisateurs). Ils peuvent être saturés ou s'arrêter. Essayé avec un relais local, liaison directe interdite ; les vrais relais ne sont pas joignables depuis l'atelier de développement. Rechange si besoin : Cloudflare Realtime TURN, qui demande un compte et un petit service à nous pour les clés.
- « Chercher autour » reconnaît le même wifi à l'adresse publique (IPv4) commune. Avec le partage de connexion d'un téléphone ou un réseau sans IPv4, la partie peut ne pas apparaître ; chez certains opérateurs, des inconnus partagent la même adresse (d'où l'accord de l'hôte). Trois parties visibles au plus par wifi.
- L'invité agit par l'hôte : un geste sur le monde (ramasser, chasser, bâtir) attend sa réponse, soit un léger retard selon le réseau. Les gestes de sac sont joués tout de suite chez l'invité, puis l'état de l'hôte fait foi : un dépôt fait dans la seconde où une réserve vient d'être posée peut être refusé.
- Les bêtes à moins de 360 unités d'un invité sont celles de l'hôte ; au-delà, chacun simule les siennes. Les habitants et convois des villages voisins et la météo locale restent simulés à part chez chacun.
- Tant qu'il n'y a pas de feu de tribu, les villageois suivent le personnage de l'hôte, même ceux qu'un invité a recrutés.
- La torche d'un joueur ne creuse pas la nuit sur l'écran des autres.
- Le guide de début de partie n'est pas montré aux invités.
- Un navigateur jette ce qui dépasse sa case de réception (64 Ko par défaut) : elle est portée à 4 Mo (`project.godot`, `max_channel_in_buffer_kb`). Un monde plus lourd, une fois compressé, ne passerait pas.
- Un joueur dont le personnage meurt reprend un villageois adulte libre, sinon un nouveau venu arrive : la défaite de la tribu ne peut pas survenir tant qu'un joueur est là.
- L'hôte est reconnu sur le navigateur qui a ouvert la partie : s'il ouvre son lien dans un autre navigateur, il y est traité en ami et attend l'hôte.
- Un nouvel invité ajoute un membre à la tribu de l'hôte, qui y reste après son départ.
- Dans un navigateur, un onglet caché ralentit ou s'arrête : la partie s'arrête pour tous si l'hôte change d'application ; elle reprend seule à son retour.
- « Chercher autour » passe par les trois messageries publiques seulement (PeerJS refuse ces messages) ; les vraies messageries n'ont pas pu être essayées depuis l'atelier de développement. Quelqu'un qui partage la même adresse internet pourrait, en s'en donnant la peine, lire ces échanges, code de la partie compris.

## Intérieur des grottes (21/12)

- Les galeries vivent dans la même grille que le monde, très loin au sud (`rang_morceau` 1300, une grotte tous les 8 morceaux, dans l'ordre des visites). Marcher jusque-là par la surface demanderait plus de deux heures en ligne droite ; rien ne l'empêche, on tomberait sur de la roche.
- La lumière (torche, sortie, puits de jour) traverse la roche : pas d'ombres portées, pour rester fluide sur téléphone. L'ours couché dans sa salle est à la tanière : voir plus bas.
- La torche ne s'use pas. Aucun son propre aux grottes (gouttes, écho) : tout nouveau son attend l'accord d'Axel ; le vent, les oiseaux et les grillons s'y taisent.
- Avec un feu de tribu, le personnage dirigé entre seul ; sans camp, ceux qui le suivent de près entrent avec lui.
- Le joueur automatique entre, déclenche la découverte et ressort aussitôt : l'équilibrage ne mesure pas ce qu'on ramasse dans les galeries (silex, ocre, os, parfois du cuivre).
- Dessins faits par script (`outils/assets_grotte.py`), le crédit PixelLab étant épuisé : à redessiner avec lui quand il reviendra, mêmes fichiers, mêmes cadres.

## Feuilles au sol (21/12)

- Les tas de feuilles (`generation.json` « feuilles_au_pied ») sont les mêmes en toute saison : il n'y en a pas davantage en automne, et l'hiver ne les recouvre pas de neige.
- Un arbre abattu laisse son tas de feuilles, qui continue de se regarnir après cueillette.

## Poids du sac et réserves (21/12)

- Toutes les zones de stockage partagent une seule réserve : on ne choisit pas ce qui va dans le grenier ou la fosse, et ce que l'un conserve l'est partout au camp.
- Si la réserve est vide de vivres, la tribu mange dans le sac du meneur même quand il est loin (sinon une longue exploration affamerait tout le monde d'un coup).
- Le sac suit le personnage dirigé : changer de meneur le lui passe, où qu'il soit.
- Une production du camp ou un vieux sac peut dépasser la capacité de la réserve : rien n'est jeté.
- Aucune bête ne vient prendre les vivres d'un ballot posé à terre.

## Nourriture qui se dégrade (24/12)

- Les durées (`data/conservation.json`) sont en journées de jeu et choisies pour l'équilibre, pas tirées de sources aliment par aliment ; l'ordre entre les aliments, lui, est réaliste.
- La réserve étant commune, chaque aliment y profite du meilleur bâtiment du camp, sans compter la place : une fosse suffit pour toute la viande.
- Ni la saison ni le froid ne jouent ; la nourriture gâtée disparaît (pas de vivres pourris à jeter, pas de maladie).
- Les vivres propres à la cité (récolte de ses champs) sont un simple nombre et ne se gâtent pas.
- Peau à provisions, remise et ballot sont dessinés par procédé (`outils/assets_reserve.py`), pas par PixelLab ; la fosse et le grenier ne montrent pas leur remplissage.
- Les poids sont des estimations de poids réels, sans source citée objet par objet ; le radeau et la pirogue sont très allégés (une vraie pirogue pèse plus de 100 kg).

## Fuite des bêtes au bord de l'eau (21/12)

- Les bêtes terrestres ne nagent pas : acculées, elles longent la rive ou filent à côté du poursuivant. Un cerf réel traverserait une rivière à la nage (il faudrait une animation de nage).
- La bête ne regarde que `fuite.vue_px` devant elle (`generation.json`), ce n'est pas un vrai calcul de chemin : dans une crique très profonde, elle peut faire quelques allers-retours avant de trouver la sortie.

## Chasse selon la taille (21/12)

- Les blessures d'une bête encore debout sont oubliées si l'on s'en éloigne assez pour que son morceau de carte se décharge, ou à la sauvegarde. Sa dépouille, elle, est gardée (une journée de jeu).
- Le butin d'un mammouth (30 viandes) reste loin de sa vraie proportion avec un lapin : à l'échelle, ce serait des milliers. Il arrive d'un coup à la fin du dépeçage.
- Chasse et combat naturels (23/12) : la bête qui tombe est son dessin de profil basculé sur le flanc et aplati ; pas de vraies images de chute, de coup de tête, de morsure ni de bond (PixelLab épuisé). La charge et le bond reprennent la course. Aucun son nouveau (Axel valide chaque son).
- Les flèches et sagaies plantées ne restent pas dans la bête et ne se ramassent pas. Le vent ne porte pas l'odeur du chasseur.
- Les bêtes ne se méfient que des joueurs, pas des villageois qui chassent seuls. Les villageois mordus ne fuient pas et ne se défendent pas d'eux-mêmes contre un prédateur.
- La vue de côté (plus jouée) garde l'ancienne règle : une arme quelconque suffit.

## Création du personnage (21/12)
- Les teintes du joueur (`data/apparence.json`) sont posées par un shader qui remplace les couleurs du dessin ; les cheveux sont repérés par `outils/pixellab/cles_apparence.py` (à relancer après toute régénération des feuilles `heros_pl*`, `tribu_pl_homme*`, `tribu_pl_femme*`). Sur quelques images accroupies de côté, un peu de cuir près des cheveux prend leur teinte.
- Seuls le meneur du départ et sa sauvegarde ont une apparence choisie : les recrues gardent leurs dessins, et les enfants n'héritent pas encore des teintes de leurs parents.
- Le héros en cape de fourrure n'a pas de marche de profil (ligne vide dans la feuille PixelLab) : elle reprend les images de la course (`data/population.json`, à refaire après `integrer_tenues.py`).
- À la toute première partie, l'écran de création n'a pas de croix rouge : il n'y a encore rien derrière. Ouvert depuis une partie ou une défaite, il en a une.
- Cinématique d'ouverture (22/12) : elle dure plus d'une minute même si le monde est prêt avant (« Passer » mène à la scène du titre, puis « Démarrer »), et elle est rejouée à chaque nouvelle partie. Décors peints par code (PixelLab épuisé) ; les âges industriel, moderne et futur n'ont pas encore de palette officielle : `data/palettes/cinematique.json` ne vaut que pour ces images. Si l'appareil saccade pendant que le monde se construit, l'image ralentit mais la voix non : la phrase suivante attend.

- **Cinématique PixelLab.** Des palmiers poussent dans la vallée de l'aube : fantaisie de PixelLab, à reprendre si Axel veut une flore d'Europe glaciaire. Fluidité sur un vrai téléphone non mesurée. Dans la bataille, les rangs marchent en soulevant des tranches de la peinture : de très près, on devine les coupes.
- **Voix provisoire pour l'héroïne.** Les phrases accordées au féminin n'ont pas encore été dites par Bass (générations gratuites d'ElevenLabs saturées le 22/12). Pour ne pas mêler deux conteurs, toute la version femme est lue par la voix libre Supertonic 3 (n° 9), en `assets/audio/voix/<phrase>_femme.ogg`. Quand la prise de Bass existe : remplacer les sept phrases accordées, supprimer les `_femme` des phrases communes et leurs durées, remettre la mention de Bass dans « credit ».
- **BLOQUANT POUR LA VENTE (Steam, Play Store, itch.io payant) : la voix du conteur.** Les prises de Bass viennent de la formule gratuite d'ElevenLabs, qui interdit tout usage commercial. Prendre la formule payante plus tard ne régularise pas ces prises : il faut réenregistrer toutes les phrases (homme et femme, et les quatre autres langues, `assets/audio/voix/<langue>/`) pendant l'abonnement, ou relancer `outils/voix_cinematique.py` (voix gratuite, vente permise). Changer alors « credit » dans `data/cinematique.json`, le titre de la page dans `export_presets.cfg` et `assets/audio/SOURCES.md`. Le jeu en ligne gratuit garde la mention « elevenlabs.io ».
- Cinématique épique (22/12) : une trentaine de grands décors sont chargés d'un coup au début (mémoire rendue à la fin). Fluidité pas mesurée sur un vrai téléphone. Dans les villes, les habits sont le manteau de la tribu repeint : on devine encore sa capuche.

## Retours du critique (22/12)
- Frontière du froid : seul le sol passe par taches d'herbe sèche (`generation.json`, nappes « frange_* ») ; les plantes et les arbres changent encore d'un biome à l'autre sans espèces de transition (taïga à prévoir).
- Icônes du haut au doigt (`ui/barre/grand/`) : les petites icônes doublées en arrondissant leurs diagonales, pas encore redessinées pour cette taille.
- Nouveau départ (22/12) : renoncer à une nouvelle partie rebâtit le monde d'avant depuis sa sauvegarde (quelques secondes sur téléphone) ; après une défaite, plus de retour possible à la fenêtre de défaite une fois la nouvelle partie demandée. La grotte du départ peut remplacer quelques plantes de la graine, et des arbres qui la cachaient. La version femme de la cinématique (textes, ancienne voix Supertonic) est gardée mais plus jouée.
- Son de la cinématique (22/12) : un limiteur sur le bus général empêche la saturation sur PC et Android ; sur le web, Godot joue les sons sans passer par ses effets : seule la baisse de la musique finale y agit.
- Pierre verte (`outils/pixellab/roches_pl.py malachite`) : les croûtes vertes sont peintes par script sur les roches PixelLab, pas redessinées une à une.
- Pièces de l'atelier (`outils/pixellab/atelier_detoure.py`) : détourées par script de leur bout de cuir. Le biface reprend le dessin du racloir, le racloir et le percuteur viennent de l'éclat et de la pierre tournés et reteintés : trois vrais dessins restent à faire.
- Le poids porté passe toujours de 40 à 30 quand la tribu se fixe (les compagnons ne suivent plus) : le surplus va à la réserve, un message le dit, rien ne le montre d'avance.
- Barre d'inventaire (22/12) : au repos et en marche, la place de la main est déduite du bord de la silhouette (`outils/outils_en_main.py`, « repos »), à un ou deux pixels près ; ce qui n'est pas un outil est montré par son icône. Les dessins `ui/emplacement_main.png`, `ui/emplacement_ceinture.png` et `ui/barre/manger.png` ne servent plus.
- Arbre des savoirs en longueur (22/12) : un savoir d'un nouvel âge qui découle d'une branche de côté de l'âge d'avant (boussole après l'astronomie) n'y est pas relié par un trait, seulement posé en tête de son âge.
- Foyer éteint (22/12) : les braises laissées par la foudre au pied d'un arbre sont un foyer ordinaire, cerclé de pierres ; elles restent donc elles aussi une fois éteintes. Un dessin de braises sans pierres serait plus naturel.

## Petites phrases au lieu de signes (22/12)
- Les refus (`Etat.refuser`), « Rapproche-toi » et « Ton sac est plein » s'écrivent sur la carte. Les autres messages d'`Etat.dire` (la météo change, une bête charge, un compagnon a faim…) ne s'affichent toujours nulle part.
- Un savoir encore caché n'est pas nommé par le refus : seul l'indice de l'objet est dit (« Il faudrait un outil tranchant. »), pour ne pas dévoiler l'arbre.
- « Rapproche-toi » et « Ton sac est plein » s'écrivent sur la carte (`hud.phrase_au_point`, `hud.phrase_au_dessus`). Les autres refus (outil manquant, « Rien à portée »…) passent encore par `Etat.dire`, qu'aucun écran n'affiche plus : le joueur ne voit que le bouton qui tremble.

## Résine des pins (22/12)
- La colle de résine de pin est attestée vers 50 000 ans (Fossellone, Sant'Agostino), bien après le goudron de bouleau (200 000 ans) ; le jeu ouvre les deux avec l'emmanchement (300 000 ans), pour ne pas bloquer un départ sans bouleau. La fiche de savoir donne les vraies dates.
- La vraie colle mêle souvent la résine à du charbon ou à de la cire : la recette ne demande que la résine. La résine coule aussi vite en hiver qu'en été.
- Un villageois au bois n'entaille pas et peut abattre un pin déjà entaillé.
- Résine, icône et marques sont dessinées par code (`outils/assets_resine.py`), PixelLab étant à zéro le 22/12 : à refaire quand le crédit revient.
- Fluidité de la cinématique (22/12) : sur un téléphone très lent, les premières secondes (le monde se construit) restent autour de 30 images par seconde, et la musique finale se décode sous un noir d'une demi-seconde à une seconde. Mesuré dans Chromium au processeur bridé, pas sur un vrai téléphone.
- Place des bâtiments (22/12) : autour du feu, 9 à 25 % des places conviennent à une hutte au départ (presque aucune avant), mesuré sur 6 graines ; en forêt dense il faut encore abattre un arbre ou deux. Un bâtiment posé derrière un arbre peut être en partie caché par son feuillage. Réglages : `data/camp.json` « placement ».

## L'eau au camp (22/12)
- Le trou d'eau se creuse partout où un bâtiment tient, même au désert ou sur la roche : ni la profondeur de la nappe ni la saison sèche ne comptent.
- Sa date (13 500 ans, puits de Clovis) est celle de la plus vieille trace retenue ; le geste est sans doute bien plus ancien, d'où un seul prérequis, le feu, et un prix d'un point.
- Une rive à moins de 1 440 unités du feu suffit toujours à la tribu : le trou d'eau n'est vital que pour un camp plus loin, ailleurs il évite surtout l'aller-retour à la rivière.
- Boire est un geste montré : la soif de la tribu reste comptée en commun, une gorgée manquée ne coûte rien.
- Dessin fait par code (`outils/assets_trou_eau.py`), PixelLab étant à zéro.
- Les villageois marchent toujours en ligne droite, sans chercher de chemin : coincés 2 s contre un rocher, ils renoncent et font autre chose (`camp.json`, « pietine_s » ; avant, ils y piétinaient sans fin). Sur 12 graines, un villageois sur une seule n'a pas atteint le trou d'eau en quatre minutes de jeu ; la tribu a quand même son eau.

- Atelier (22/12) : le sol d'herbe et la peau sont peints par code (`outils/atelier_prairie.py`, avec les plantes et cailloux déjà dessinés par PixelLab), PixelLab étant à zéro. Axel les veut par PixelLab : dès que le crédit revient, lancer `python3 outils/pixellab/commandes/lot16_atelier.py demander` (4 générations) puis `… integrer <essai de peau> <essai de sol>` après avoir choisi. Depuis le 23/12, dix autres sols (un par biome) sont peints de la même façon par `outils/atelier_sols.py` : à refaire aussi, un par génération. Les trois boutons (fabriquer, reprendre, livre) sont aussi dessinés par code (`outils/assets_boutons_atelier.py`), autour du silex et du percuteur de PixelLab.
- Personnages incrustés dans la cinématique (22/12) : la lumière est calculée d'après la silhouette (`incruste.gdshader`), pas d'après un vrai volume ; les dessins restent ceux du jeu. La profondeur du sol est une règle unique (une unité en hauteur vaut 4,5 en travers), pas la perspective exacte de chaque décor. Soldats et foule des batailles, peints dans le décor, gardent leur pas sur place.

## Tanières d'ours (22 et 23/12)
- L'ours couché (`ours_pl_couche.png`) est monté par `outils/assets_taniere.py` à partir de sa planche PixelLab, la terre battue devant l'entrée est peinte par code : à refaire avec PixelLab quand le crédit revient. `outils/pixellab/integrer_faune.py` réécrit la déclaration de l'ours : y remettre ensuite la vue « couche ».
- L'ours n'a pas d'animation pour se lever ou sortir : il reparaît au seuil. Pas de grognement sonore (tout nouveau son attend l'accord d'Axel) : une phrase le dit.
- La bête est faite de deux objets, un dehors et un dans sa salle, qui suivent l'heure et la saison : un ours qu'on fait fuir devant l'entrée en fin de nuit peut déjà être couché au fond quand on entre au matin.
- Il ne défend sa tanière que contre les joueurs : un villageois qui passe devant n'est pas chargé (la nuit, l'ours sorti chasse tout le monde, comme avant).
- Ancienne partie : une grotte déjà visitée avant le 23/12 garde ce qu'elle avait (avec ou sans ours au fond), sans signe devant ; un camp bâti sur place l'emporte. Les creux sous arbres et rochers du 22/12 disparaissent.
- Un ours sans place pour une grotte alentour n'est pas posé.
- La piste de l'ours s'arrête au bord de son morceau de carte (4 à 6 groupes de pas au plus) et des plantes peuvent en cacher une partie ; environ 1 grotte sur 30 n'en a pas, faute de terre ferme autour. Dans une ancienne partie, ces grottes apparaissent aussi, sauf sur un camp bâti.
- Filons de fer, d'or et d'argent (23/12) : faute de crédit PixelLab, ce sont les roches du lot 6 reteintes (`outils/pixellab/roches_pl.py` REPEINTES), pas des dessins propres à chaque roche ; le fer est la roche grise tachée de rouille (ROUILLE). Les anciennes falaises de côté (`sprites/roches/flanc_hematite.png`, `flanc_or.png`, `flanc_argent.png`) ne servent plus que de repli dans `data/objets/antiquite.json`.
- Harpon en main, un poisson au large, hors de portée depuis la berge, est quand même visé : le personnage s'approche puis dit qu'il ne peut pas passer.
- Flèche du guide au loin (23/12) : elle cherche la ressource jusqu'à 6 morceaux (environ 2 300 unités) ; au-delà, elle ne montre rien. Un détour par l'eau est compté, pas les montagnes.
- Flèche du guide qui contourne l'eau (23/12) : le chemin se cherche sur une grille de 64 unités (« detour_pas_px »), sans compter les ponts, les falaises ni les arbres ; sans passage trouvé en 9 000 cases, elle va tout droit.
- Prix au poids (23/12) : 10 g d'or = 100 g d'argent = 5 kg de bronze. Le rapport or/argent est celui de la Mésopotamie ; le bronze vaut environ deux fois plus que dans l'histoire, pour rester payable en lingots. On paie par lots entiers (une pépite, un lingot), sans rendre la monnaie.

## La cité (23/12, étape 2 : `docs/gestion-cite.md`)
- La troisième étape (gouverner sans personnage, titres, héritiers, expéditions) n'est pas faite.
- À plusieurs, un invité voit la cité de l'hôte et peut y tracer, retirer et régler les métiers ; mais ses passants ne sont pas les mêmes que chez l'hôte, et seul l'hôte gouverne (décrets, expéditions, succession) : l'invité garde son personnage.
- Les saisons ne changent pas la récolte des champs de la cité (moyenne sur l'année), sauf pendant un hiver dur.
- Les cours, étals et devantures de la cité sont un décor : on ne les touche pas. Les quartiers tracés avant le 24/12 restent en rangées droites tant qu'on ne les retrace pas.
- Les artisans de la cité ne font que des briques ; l'atelier dessiné (four, métier à tisser, aire de taille) ne change rien à ce qu'ils produisent.
- Les matières de la cité sont à part de la réserve de la tribu : le joueur ne peut pas y puiser à pied.
- Les maisons de la cité n'abritent pas le personnage du froid et n'ouvrent aucune fenêtre ; les bêtes traversent encore les champs.
- Les passants suivent leurs rues ; pour changer de quartier ils passent tout droit et peuvent frôler une maison ou un arbre.
- Une route ne passe pas l'eau profonde : pas encore de pont. Un gué se franchit, sans dalles dessinées dans l'eau.
- Une maison au sud de sa rue lui tourne le dos (un seul côté dessiné) : ses habitants sortent au bord de la rue.
- Seuls les marchands de la route s'arrêtent pour échanger ; relier un village ne change pas encore ses prix.
- Rythme (croissance, récoltes, coûts, règne) mesuré par le joueur automatique (8 parties, 24/12, `docs/gestion-cite.md`), pas encore par une personne. Le bas fourneau, exigé par l'alphabet, demande du cuir, donc de la chasse : qui ne chasse pas laisse sa cité à 800 habitants.
- Gouverner (troisième étape) : les expéditions ne se voient pas partir ni rentrer, une phrase le dit ; leur butin est tiré de la graine, pas des filons de la carte.
- Gouverner : les matières de la cité et celles de la tribu restent séparées, l'atelier ne se sert que des secondes.
- Gouverner : les liens de parenté ne sont pas suivis, les héritiers sont les plus jeunes adultes de la tribu. Durée des règnes mesurée par le joueur automatique (deux souverains en 3 h 30) ; effets des décrets réglés par calcul.
- Deux modèles de maison seulement (torchis, briques) plus la hutte : une grande ville montre beaucoup de maisons semblables.

## Dangers de la cité (24/12, `data/perils.json`)
- Fréquence et effets réglés par calcul (`docs/gestion-cite.md`), pas encore par une vraie partie.
- Les dangers ne touchent que les parcelles de la cité et ses habitants comptés : ni les bâtiments posés à la main, ni les membres nommés de la tribu. Au bord de l'eau, le camp voit passer la crue sans dommage.
- La hauteur du terrain n'existe pas sur la carte : la crue s'étend selon la distance à la rivière, et la digue suit la rive à distance égale.
- Les porteurs de seau vont droit au point d'eau, sans contourner les arbres ; sans point d'eau à portée, ils puisent chez une voisine. L'eau d'une crue s'arrête à dix unités sur les pieds, même au plus profond. Pas de son propre à la crue ni à la maladie (tout nouveau son attend l'accord d'Axel) ; un incendie reprend le crépitement du feu de camp.
- Dessins faits par script (signes, ruines tirées des maisons), à refaire peut-être avec PixelLab.

## Choisir ce que l'on ramasse (23/12)
- Une plante qui donne deux choses (orties : légume et fibres) est prise en entier dès qu'une des deux est cochée. Un chapitre entier coché vaut aussi pour ce qu'on n'a pas encore trouvé.
- Le choix règle la main du joueur (cueillir, abattre, miner) ; chasser et pêcher dépendent toujours de l'outil en main, et les villageois suivent leur tâche. Un arbre qui donne bois et feuilles est abattu dès que l'un des deux est coché, hache en main. Toucher un objet précis le prend toujours.
- L'icône du bouton est dessinée par code (`outils/assets_hud_discret.py`).

## Fabriquer dans la fenêtre des bâtiments (23/12)
- Le pot et la viande séchée se font encore au simple feu, au même prix qu'au four de potier (avant la roue) et au séchoir : un débutant n'est pas bloqué, et la tribu peut y travailler seule dans ces bâtiments.
- La fenêtre d'un feu le montre sans ses flammes.
- Les villageois ne font pas d'eux-mêmes les recettes d'un feu, ni les outils coulés ou forgés : le joueur les choisit.

## Calendrier (23/12)
- Un mois ne dure que 4 journées (une saison en dure 12), alors qu'un personnage vieillit d'un an par journée (choix d'Axel du 20/12) : l'an du calendrier et l'âge des gens ne comptent pas la même chose.
- L'année est un numéro qui part de 1, pas une date réelle : les savoirs couvrent des centaines de milliers d'années, une vraie date sauterait à chaque découverte.

## Défilement sans micro-saccades (23/12)
- Il reste de rares images longues, une fois chacune (20 à 50 ms sur PC, davantage sur téléphone) : la première apparition d'une espèce (ses dessins se préparent d'un coup), certaines zones de troupeaux à calculer, l'approche d'une grotte.
- Écrans dont l'agrandissement n'est pas entier (1536x864) : le défilement est régulier au pixel près, mais les pixels d'art gardent des tailles inégales, comme avant.
- Mesuré sans carte graphique ni vrai téléphone : le nombre d'images par seconde du navigateur reste à juger en jouant.
- Version web : le calcul d'une image reste lourd (une dizaine de ms au milieu du décor, mesuré dans un navigateur sans carte graphique) ; `scripts/cadence.gd` rend le rythme régulier plutôt que rapide. Sous 45 images par seconde (`data/reglages.json` « cadence »), il ne ralentit pas davantage : les images restent alors irrégulières.
- `cadence.gd` essayé à 120, 144 et 165 Hz avec une horloge simulée seulement. Pour savoir ce qui se passe chez un joueur : Réglages, « Fluidité ».
- Hors de l'écran, bêtes et poissons vivent par pas de 0,4 s (`carte.PAS_AU_LOIN`) : leurs trajets y sont plus grossiers.
## Flèches de l'arc (23/12)
- Seul l'arc use ses traits : le propulseur garde des sagaies qui ne s'épuisent pas (sa fiche dit « propulseur et sagaies »). Pour le changer : un bloc « munition » et une ressource sagaie, sans code.
- Une flèche plantée dans une bête qui s'enfuit pour de bon est perdue ; elle ne se voit pas sur la bête.
- À plusieurs sur une grosse bête, seule la flèche du meneur est comptée.
- Un chasseur de la tribu reprend seul sa flèche manquée (elle revient à la réserve sans qu'on le voie se baisser), et ne taille pas de flèches : sans arc utilisable ni autre arme dans la barre, il attend.
- Le fagot est tiré du dessin de l'arc déjà fait par PixelLab ; la flèche plantée est dessinée par code (`outils/assets_fleches.py`).
## Déconstruire (23/12)
- Défaire un bâtiment est immédiat (un peu de poussière) : personne ne vient le démonter pièce par pièce.
- Les parcelles de la cité (maisons, champs) rendent toutes leurs matières, un bâtiment du camp la moitié des solides.
- Les lits de feuilles, litières et feux de camp isolés ne se déconstruisent pas.
## Tenue du personnage (23/12)

- Le personnage montre un seul vêtement à la fois (celui qui protège le mieux) : la cape par-dessus la fourrure, le collier, le panier et les lunettes ne se voient que dans leur emplacement. Il faudrait des calques dessinés pour chaque geste.
- Le collier, le torque et les lunettes portés n'ont encore aucun effet.
- Pas de chaussures ni de coiffe : aucun emplacement « pieds » tant qu'aucun objet ne s'y porte.
- La fenêtre n'habille que le personnage dirigé ; changer de personnage lui passe la tenue avec le sac.
## Dégager le sol (23/12)
- Le bâton à fouir est dessiné par code (`outils/assets_baton_fouir.py`), faute de crédit PixelLab ; il se tient d'une seule main, comme les autres outils. Son bruit est celui du pic, déjà validé.
- Un rocher déchaussé donne deux pierres, jamais son silex ou son ocre : pour le minerai, il faut le pic.
- Rien ne repousse là où l'on a dégagé. Les villageois ne dégagent pas d'eux-mêmes.
- Dans la cité vue d'en haut, tracer un quartier écarte déjà la nature ; un bâtiment posé un à un, lui, demande d'avoir dégagé à pied.

## Mode créatif (23/12)
- Chaque chose posée est gardée une par une dans la sauvegarde (`carte.places`) et regardée souvent : plusieurs milliers d'objets posés au même endroit ralentiraient le jeu. À ranger par morceau de carte si le besoin s'en fait sentir.
- On pose sur la carte et on efface ; on ne change ni le sol, ni l'eau, ni le relief.
- La fin du jeu n'est pas là : trois époques au choix, celles dont l'habillage existe. Le choix d'une époque change l'interface et permet la cité, il ne cache aucun objet.
- Figer l'heure ou la saison ne fige que le ciel : les jours continuent de se compter, les plantes de repousser.
- Les oiseaux, bêtes et voyageurs posés vivent leur vie : ils bougent, fuient, et ne restent pas là où on les a mis.
- À plusieurs, l'hôte choisit le mode ; un invité pose et efface chez lui par le même chemin que les autres gestes, vérifié entre deux programmes sur une même machine (`tests/test_ensemble_creatif.gd`), pas encore entre deux vrais appareils.
- La vue de la cité d'en haut garde ses propres outils : la gomme n'y est pas proposée.
- Cueillir ou ramasser n'épuise rien ; ce qu'on abat, casse ou chasse disparaît pour de bon et ne revient pas ailleurs.
- Chez soi, les meubles suivent les mêmes règles de place qu'en survie (porte libre) ; une flamme n'y met jamais le feu à l'abri.

## Intérieur des habitations (23/12)
- Pièces et meubles sont dessinés par code (`outils/assets_interieurs.py`), faute de crédit PixelLab ; chaque habitation a une seule disposition.
- Un villageois autonome se repose toujours caché dans la hutte : on ne le voit pas dans la pièce.
- Feu dans l'abri (24/12) : on ne peut pas l'éteindre, il ne gagne pas ce qui est autour, sans fumée ni son propre. La lampe y met le feu comme le foyer (choix de Claude). Râtelier et outils pendus dessinés par code ; les villageois ne s'en servent pas. Non essayé à deux appareils.
- Pas de son propre à la porte ni aux meubles : tout son attend l'accord d'Axel.
- Héros en tunique légère (23/12) : de profil, « boire » reprend la rangée « action » et « cueillir en hauteur » la
  rangée « cueillir », faute de dessin PixelLab (les rangées étaient vides : il disparaissait). À dessiner quand le
  crédit revient, puis rendre leurs lignes 7 et 5 dans `data/population.json`.
- Rythme des savoirs (23/12) : prix de l'Antiquité classique (11), du Moyen Âge (17) et de la Renaissance (22) réglés sur le seul joueur automatique (tribu de 10) : de l'alphabet à l'imprimerie en 63 minutes sur la graine 4 ; sur la graine 1, trois savoirs partent encore à la minute de l'alphabet, puis un toutes les 1 à 7 minutes. Pas mesuré avec une petite tribu.

## Ce qu'on ramasse revient ailleurs (23/12)

- Rien ne revient à moins d'un écran du joueur ni à moins de 80 unités d'un bâtiment : qui reste longtemps au même endroit voit les ressources revenir en couronne autour de lui.
- Un arbre revient adulte, sans passer par la jeune pousse (aucun dessin de jeune plant).
- Le guide, quand il cherche une ressource loin des morceaux de carte chargés, ne connaît que ce qui naît de la graine, pas ce qui est revenu.
- Les choses des grottes, les poissons et les graviers d'étain gardent leur ancienne règle.

### Champs bêchés à la houe (24/12, demande d'Axel)
- La terre et les huit cultures sont dessinées par `outils/assets_champs.py`, la houe par `outils/assets_houe.py` (crédit PixelLab épuisé) : à refaire avec PixelLab.
- Le geste de bêcher reprend celui de l'action (le corps) avec la houe qui se lève et retombe ; pas d'image du corps propre à ce geste.
- La terre ne s'épuise pas et l'eau proche ne compte pas ; le riz ne se sème pas (il lui faudrait une rizière).
- Un grain sème trois cases et une case donne deux grains au moins : réglé par calcul (`data/champs.json`), pas par une longue partie.
- Les champs de la cité restent des parcelles tracées d'en haut (`data/cite.json`), avec leur dessin d'avant.
- Les villageois moissonnent et ressèment, ils ne bêchent pas de terre neuve : la forme du champ appartient au joueur.

- Pont (24/12) : ses pièces d'un mètre, dans seize sens, sont dessinées par `outils/assets_pont.py` (crédit PixelLab épuisé), à refaire avec PixelLab quand il revient. On le bâtit depuis notre rive seulement. Seuls le personnage et la tribu font le détour pour le prendre ; bêtes, passants et convois le passent s'il est sur leur route mais ne le cherchent pas. Un seul pont par trajet : personne n'en enchaîne deux de lui-même. La flèche du guide l'ignore. Une palissade fermée par un fleuve le reste même si un pont l'enjambe. Toujours en rondins, même aux âges suivants (pas encore de pont de pierre).

## Voisins et guerre (24/12)

- Caserne, blasons et icônes dessinés par code (`outils/assets_guerre.py`, `outils/assets_voisins.py`) : à refaire avec PixelLab quand le crédit revient.
- Rapports de force réglés par le calcul et les tests, pas encore par une vraie partie longue.
- Équipement des soldats (24/12) : casques et cuirasses sont dessinés par code et suivent la tête, à refaire avec PixelLab en janvier. Le bouclier porté montre le blason de la cité, pas la pièce de bois du sac. Les armes ne s'usent pas. Un homme choisi à la main redevient « un parmi son escouade » quand l'armée grandit. Le héros ne porte pas encore ces pièces.
- Butin de guerre (24/12) : chiffres réglés par calcul (`data/diplomatie.json` « butin », « formation_jour »), pas sur une vraie longue partie ; les bêtes prises paraissent dans l'enclos, on ne les voit pas marcher avec la troupe.
- Bataille sur la carte (25/12, `data/combat.json`) : 40 hommes montrés par camp au plus, un homme en représente plusieurs au-delà. Équilibre réglé par simulation (24 soldats et le peuple : victoire sans ordre contre 26, défaite contre 34, une sur deux contre 34 bien commandés), pas en vraie longue partie. Un invité voit les hommes glisser d'une position reçue à l'autre, et ses ordres passent par l'hôte. Ni cavalerie ni chars.
- Campagnes (25/12) : chances, faim, sape et paix réglées par calcul, pas en vraie longue partie. On choisit l'allure, pas le tracé de la route. La cité n'est elle-même jamais assiégée, seulement attaquée.
- Brouillard de guerre (25/12) : l'ennemi, lui, connaît toujours nos positions ; arbres et bâtiments n'arrêtent pas le regard, seul un rempart le fait (chez nous, on voit par-dessus le nôtre) ; le tri entre archers, épées et lances noté par l'espion peut différer un peu le jour de la bataille ; il ne se montre que quand on commande la bataille.
- Terrain, chef, récompenses (26/12) : les buttes ne paraissent que pendant un siège, devant les murs ennemis, et jamais devant notre cité ; un promeneur ne les voit pas. Le chef est un personnage à part, pas un habitant ni un membre de la tribu, et il n'a pas de visage à lui. Le triomphe est une annonce, on ne voit pas de défilé. Le cri reprend le son de la charge, le reste est muet. L'armée qui rentre sans qu'on ait choisi ramène les vivres. Équilibre réglé par calcul. Dessins par code (`outils/assets_gloire.py`), à refaire avec PixelLab.
- Guerre chez l'ennemi (25/12) : une seule bataille à la fois, une attaque de la cité met l'autre en pause ; un invité ne peut pas rejoindre l'armée sur la carte ; un village brûlé se relève à la fin de la guerre ; le bélier et la porte de siège sont dessinés par `outils/assets_siege.py`, à refaire avec PixelLab ; l'ennemi n'a pas de bélier, il abat nos pieux à la main. Si une rivière coupe la cité en deux, nos soldats peuvent rester de l'autre côté. Équilibre réglé par simulation.
- Espions (25/12) : notre espion ne se voit pas chez l'ennemi, l'inconnu en ville ne se voit pas chez un invité ; risques et durées réglés par calcul, pas en longue partie. L'attaque ennemie ne vise jamais seulement nos champs.
- Aucun son propre (cor, choc des lances) : chaque son attend l'accord d'Axel.
## Bêtes, os, silex, embarcations et moulins redessinés (24/12)

- Faits sans PixelLab (crédit à zéro). Aurochs et biche : dessins PixelLab retouchés au pixel (`outils/betes_retouche.py`). Carcasses, silex, moulins et embarcations : modelés en volume (`outils/relief.py`).
- Le lion des cavernes garde sa crinière (choix d'Axel, 24/12) : à redessiner sans crinière avec PixelLab quand le crédit revient. L'essai en volume, plus lisse, reste dans `outils/betes_relief.py`, non posé.
- `outils/pixellab/integrer_faune.py` réécrit toutes les bêtes : après lui, relancer `outils/betes_retouche.py`, sinon le gaur et les bois de la biche reviennent.
- L'embarcation est toujours vue de profil, même quand on monte ou descend ; seul le sillage suit la vraie direction. La voile se gonfle toujours vers l'avant, sans tenir compte du vent.
- Le barreur garde l'image de repos du rameur, la pagaie en main : pas de geste propre à la barre.
- Un morceau de carte sur trois porte des ossements, un tas au plus (`data/carte/generation.json` « rares ») : ils sont plus rares aussi dans les parties déjà commencées.

## Bâtiments à l'échelle (24/12)

- Les grands bâtiments (thermes, agora, grand bain, tour d'horloge, haut fourneau) sont des dessins agrandis puis affinés, pas redessinés : leurs pierres sont un peu plus grosses que celles des maisons. À refaire en natif quand le crédit PixelLab revient.
- Les habitations restent resserrées par rapport à la réalité (une maison de 6 m en ferait 108 de large) : sans cela, trois maisons rempliraient l'écran d'un téléphone.
- Dans une partie déjà commencée, les bâtiments grandissent sur place : deux maisons posées très près peuvent se toucher.
- L'écart entre les maisons de la cité doit suivre la taille des dessins (branche claude/project-thread-1sye70, à fusionner avant celle-ci) ; les quartiers déjà bâtis gardent leur écart et se serrent.

## Eau, neige et plantes (24/12)

- Une partie d'avant garde ses plantes (cactus et baobabs près du départ compris) : seules les nouvelles parties ont les climats séparés. L'eau, la neige et les feux changent partout.
- La rive d'une partie d'avant se déplace de 8 unités au plus (elle s'arrondit) : un objet posé juste au bord peut avoir les pieds dans l'eau.
- La neige se pose sur le haut des bâtiments et des rochers d'après leur silhouette : un pilier ou un mur haut en reçoit comme un toit.
- À la frontière d'un pays chaud, la neige s'arrête par plaques : un arbre peut y être à moitié blanc.

## Élevage (24/12)

- La confiance d'une bête sauvage à demi apprivoisée s'oublie quand son morceau de carte se décharge.
- Ni moutons, ni poules, ni chevaux : aucun dessin sauvage de départ, et le crédit de dessin est épuisé.
- Les petits sont tirés des adultes (réduits, sans cornes, robe claire), pas dessinés à part.
- L'enclos des tribus voisines reste l'ancien bloc tout fait (objet « enclos »), que le joueur ne peut plus bâtir.
- L'herbe d'un enclos se compte à sa surface : ni usure du pré, ni différence entre herbe et sable.

## Palissade (24/12)

- Les passants de la cité font le détour par une porte (`enceinte.detour`) ; sans aucune porte, ils restent de leur côté.
- Les marchands attendent devant la porte d'une palissade fermée (`enceinte.devant_les_portes`), et la route y mène. Une caravane déjà installée au camp quand le tour se ferme finit sa journée dedans.
- La bête affamée ne se montre que chez l'hôte ; un invité ne la voit pas, il lit seulement ce qu'elle a pris. Les bêtes qui volent (loup, hyène) reprennent les dessins existants et n'ont pas de son à elles.
- Rien ne se plante dans l'eau, gué compris (Axel, 24/12), sauf la grille d'eau (Axel, 27/12), qui ferme le tour où passe une rivière à gué. L'eau profonde, elle, ferme l'enceinte.
- Une palissade ne s'use pas, ne brûle pas et ne s'escalade pas. Les assaillants l'abattent (25/12) ; après la bataille, nos gens la relèvent d'un coup et sans bois.
- Chaque section est un objet de la carte : un tour compte 30 à 60 sections, plusieurs milliers ralentiraient le jeu.
- Le tour proposé suit les bâtiments du camp ; quand la cité grandit au-delà, le joueur retrace lui-même un tour plus large.
- Une ancienne palissade d'avant le 24/12 devient trois sections raccordées, à la même place.

## Atelier après la préhistoire (24/12)

- Sols, surfaces de travail, cadres et écuelles sont peints par code (`outils/atelier_ages.py`), en attendant le crédit PixelLab.
- Après l'imprimerie, l'atelier reste celui du Moyen Âge (même habillage) ; les âges suivants n'en ont pas encore.
- `ui/<époque>/atelier_lin*.png` et `ui/medieval/atelier_parchemin.png` ne servent plus ; leurs générateurs (`assets_bronze.py`, `assets_antiquite.py`) les écrivent encore.
## Une tenue par époque (24/12)

- Habits redessinés par code sur les personnages existants (`outils/assets_tenues_epoque.py`), faute de crédit PixelLab : visages, coiffures et silhouettes ne changent pas. Sur quelques images de course ou à genoux, une main ou une épaule prend une teinte voisine.
- Deux coupes par époque : légère (rien sur le dos ou tunique légère) et chaude (cape ou fourrure cousue). La cape et la fourrure ne se distinguent donc plus sur le corps après la préhistoire.
- L'habit d'époque ne se fabrique pas et ne protège de rien : il suit les savoirs. Le livre et le sac montrent toujours les vêtements de la préhistoire.
- Quatre tenues (bronze, fer, Antiquité classique, Moyen Âge) ; celle du Moyen Âge sert aussi après l'imprimerie.
- Les gens peints dans une image fixe (caravanes de marchands) gardent leur dessin.

## De vraies choses à porter (24/12)

- Un seul habit se voit à la fois sur le personnage (celui qui couvre le mieux le climat), plus le couvre-chef. La gourde, le collier et la hotte ne se voient que dans la fenêtre du sac.
- Au Moyen Âge, le bonnet peint sur les personnages dépasse un peu sous les lunettes.
- Mouton et laine (27/12) : le mouflon et le mouton sont tirés de la feuille du bouquetin, par code (`outils/assets_elevage.py`), et le mouton n'a pas encore de cri (il en faut un validé par deux agents). La laine s'arrache tous les deux jours, bien plus vite qu'en vrai (une fois l'an). Le mouflon prend la place d'une harde de bouquetins sur deux (objet « cousin »), sans règle de peuplement à lui, pour que les mondes commencés gardent leurs bêtes.
- Les villageois ne boivent pas à une gourde ; ils portent ce que le joueur leur laisse.
- Objets et couvre-chefs dessinés par code (`outils/assets_vetements.py`), faute de crédit PixelLab.

## Ville du Moyen Âge (24/12)

- Maisons à colombages et couronne dessinées par code (`outils/assets_maisons_medievales.py`, `outils/assets_vetements.py`), faute de crédit PixelLab.
- Seules les maisons changent : huttes de la tribu, champs et ateliers de la cité gardent leur allure antique.
- Les coiffes des habitants se voient mais ne protègent de rien et ne se prennent pas ; les enfants restent tête nue, les gens des villages voisins aussi.
- Une maison où quelqu'un de la tribu se tient attend qu'il s'en aille pour être refaite.
- La promenade du souverain n'est pas gardée : une partie rechargée reprend vue d'en haut.

## Caravanes (24/12)

- Les marchands du monde vivant (ânes qui vont d'un village à l'autre) passent encore les gués à pied : la règle du pont vaut pour les caravanes envoyées ou reçues par la cité.
- Chars et bélier sont dessinés par code (`outils/assets_caravanes.py`), à refaire avec PixelLab.
- Les décors en tête de la page d'un voisin sont ceux de la cinématique : deux villes peuvent montrer le même.
- Aucun son (roues, sabots) : à proposer à Axel.
- Prix, danger et vitesse réglés par calcul, pas par une vraie partie.
- Un voisin sur une île ou derrière une eau de plus de 30 m reste hors de portée par la terre : ce sera l'affaire des navires.
- Dans un tournant serré, un char et sa bête se chevauchent un instant.

## Port et navires (24/12)

- Navires, entrepôt, tableaux de la fenêtre et icônes sont dessinés par code (`outils/assets_marine.py`), à refaire avec PixelLab quand le crédit revient.
- Aucun son (vagues, rames, canons) : à proposer à Axel.
- Prix, vitesse, pêche et force réglés par calcul, pas par une vraie partie.
- Un voyage se joue d'une rive à l'autre par le chemin d'eau le plus sûr : ni vent, ni tempête, ni naufrage hors d'un combat.
- Un navire qui coule se tourne d'abord vers l'un des caps dessinés (deux par façon de couler) ; les naufrages n'ont aucun son. Les nageurs s'éloignent puis disparaissent : personne ne les recueille.
- Un équipage est immobile à bord ; avant le bronze (mode créatif), il porte déjà l'habit du bronze.
- Sous un pont, les navires serrent leurs voiles mais leur mât reste dressé, dessiné sous le tablier.
- Un seul port par cité. Un invité en réseau ne voit pas la flotte, comme le reste de la cité.

## Grands biomes (24/12)

- Les pays sont environ trois fois plus longs à traverser (une minute de marche au lieu de vingt secondes), dans les nouvelles parties seulement ; une partie commencée avant garde son monde.
- Les plantes et les bêtes propres à un seul pays (dattes, renne, canneberge, riz sauvage…) sont donc plus loin du départ. Ce qui fait avancer reste proche : eau, silex, argile, résine, ocre, cuivre, étain, fer.
- La forêt a pris au marais sa moitié la moins humide : elle restait une bande étroite.
- Une tanière d'ours peut être à 250 cases du départ (150 avant).

## Équilibrage après la longue partie (24/12)

- L'usure de la tribu est réglée par calcul et par le joueur automatique, qui meuble peu et varie peu ses repas : à revoir avec le ressenti d'Axel.
- Le tanneur de la cité prend des vivres et de l'écorce (du bois) au lieu de vraies bêtes : la cité ne compte pas de troupeau.
- Une araire, un soc ou un collier vaut pour tous les champs de la cité : c'est un modèle que l'on copie, pas un par paysan.
- L'étoffe et les outils de la cité sont tirés de dessins existants (`outils/assets_biens.py`) ; on ne peut pas les fabriquer soi-même.
- Deux peaux ne donnent plus qu'un bronze chez le marchand (choix d'Axel) : c'est six fois moins que leur poids en argent, exprès, pour que la fonte serve.

## Réseau des rivières (24/12)

- Mondes de version 5 et plus : toute rivière descend jusqu'à la mer et se joint aux autres. Un monde commencé avant garde les siennes.
- Un petit creux d'eau salée (moins de 12 points du réseau) ne compte pas comme une mer : la rivière le traverse et continue.
- Une rivière peut franchir une légère bosse du relief ; rien ne le montre, la carte n'ayant pas de pentes.
- Un pays très loin de toute mer n'a que des lacs.
- Pas de courant : l'eau ne montre pas encore dans quel sens elle coule.

## Ère moderne (26/12)

- Une ligne électrique ne perd rien en route et porte n'importe quelle force ; l'arbre de transmission, lui, frotte.
- Le solaire ne dépend que de l'heure : ni les nuages ni la saison ne l'affaiblissent. Les accumulateurs ne s'usent pas.
- Un arbre de transmission court dehors, sur des colonnes, d'un atelier à l'autre ; en vrai, il restait le plus souvent sous le toit de chaque usine.
- Une rue qu'une seule ligne touche s'allume en entier, sans poteau le long des maisons.
- Chalcopyrite et bauxite ne se trouvent pas à pied, seulement par une expédition.
- Tracteur, biplan et radio ne bougent pas : on les voit posés, on n'en conduit aucun.
- Quelques bâtiments modernes n'ont pas de son (centre de calcul, usine de puces, champ solaire, fusion).
- Tenues moderne et futur tirées des corps d'origine : les cheveux longs restent, le pardessus et le blouson gardent le capuchon de l'habit chaud, la combinaison garde un bas de tunique un peu évasé.
- Espace (26/12) : on ne marche ni sur la Lune ni sur Mars, tout se joue dans la fenêtre du ciel et sur le pas de tir. Décollage muet, comme les bâtiments.
- Les durées du futur sont comptées pour le jeu : verdir Mars prend un quart d'heure, pas mille ans (les fiches le disent). « il_y_a_ans » négatif dans `data/technologies/futur.json` : dates inventées, seul leur ordre compte.
- Le centre spatial est unique : deux fusées parties coup sur coup ne se montrent qu'une fois.
## Moyen Âge complété (26/12)

- Bâtiments dessinés par code (`outils/assets_moyen_age.py`) : le crédit PixelLab était épuisé. À comparer avec PixelLab en janvier.
- Les fibres tiennent lieu de lin ; le drap, lui, est de laine depuis le 27/12.
- Le soufre n'a pas de gisement sur la carte : marchands et expédition « Soufrières du volcan » seulement.
- La bombarde est un engin de siège depuis le 27/12 (`data/combat.json` « bombarde »). Celles bâties avant restent et gardent leur défense ; la recette ne se propose plus. Personne ne la sert à l'écran, comme la catapulte.
- L'hôtel-Dieu ne montre pas de malades alités ; son effet passe par `perils.json` « protege ».
- Un seul monastère, château, hôtel de ville, université, cathédrale, halle et hôtel-Dieu par cité.

## Époque industrielle, première tranche (26/12)

- Le souverain garde la cotte et le manteau de son sacre : le joueur l'habille lui-même s'il veut la redingote.
- La redingote portée garde le capuchon de l'habit chaud dont elle est tirée.
- La fumée des usines ne salit rien : ni maladie, ni arbres noircis.
- Le tableau de l'annonce est un décor de la cinématique, un peu plus tardif que 1769.
- Les dessins sont calculés (`outils/assets_industrie.py`), sans PixelLab, dont le crédit est épuisé.
- Les machines des usines ne se voient pas de l'intérieur : on n'y entre pas.

## Époque industrielle, chemin de fer et fin du siècle (27/12)

- La locomotive et le vapeur à roues ont leur bruit (jugé par deux agents, sans écoute), mais les halètements ne suivent pas image par image les bouffées de fumée, et la cloche du départ est celle d'une locomotive américaine.
- Les roues du vapeur ne tournent pas image par image : c'est l'eau brassée derrière elles qui montre le mouvement.
- Un train n'embarque personne à l'écran et ne s'arrête que pour les gens, pas pour les bêtes.
- Tous les savoirs ont un seul parent : le puits de pétrole suit l'acier, la dynamo suit le télégraphe seul.
- L'imprimerie suit le haut fourneau et la pile suit la machine à vapeur (27/12) pour qu'on ne saute aucune entrée d'âge jusqu'à l'électricité ; en vrai, l'imprimerie doit autant au papier (exigé comme geste) et la pile rien à la vapeur.
- Ère moderne et futur (27/12) : une partie commencée avant garde les savoirs déjà appris hors de l'ordre ; seule la suite respecte le nouvel ordre. Les antibiotiques suivent l'usine d'engrais (la grande chimie) et l'énergie nucléaire l'aluminium (les gaines du combustible) : liens simplifiés.
- Le charbon d'un vapeur est payé une fois, à sa construction, pas à chaque voyage.

## Revue des sons (26/12)

- Les 17 sons remplacés ou ajoutés ont été jugés par deux agents sur la page de leur auteur et l'analyse du signal, jamais à l'oreille : l'écoute d'Axel reste le dernier mot.
- Vent : le son en place est trop sourd, mais aucun remplaçant n'a mis les deux agents d'accord (feuilles qui ressemblent à une cascade, hurlement avec des chocs). Gardé.
- `creuser` n'a que deux enregistrements proches, `pas_neige` deux et `debris` un seul : la hauteur tirée au sort fait la variété.
- La toundra garde ses pas dans la neige même l'été ; le cerf brame hors de sa saison.

## Sons du monde (26/12)

- Les 45 sons ajoutés ont été jugés par deux agents sur la page de leur auteur, les mesures et l'image du son, jamais à l'oreille : l'écoute d'Axel reste le dernier mot.
- Sans enregistrement libre qui mette les deux agents d'accord, donc encore muets ou avec leur ancien son : meule du moulin, moulin à eau, peau qu'on tanne, métier à tisser, rumeur de la rue, chantier de la cité, grognement de l'ours, du loup et de la hyène, naufrage, porte qui s'écroule, tambour. Le bélier garde son fracas de bois. Avis dans `outils/sons_cc0/plan_monde.json` « refuses » ; les appels du jeu sont déjà là, il suffit d'y ajouter une prise.
- Le blizzard et le cheval au pas viennent de prises qui se répètent déjà (14,5 s et 6,5 s).
- Les cornes, tambours et cris propres à chaque peuple n'existent pas : un seul cor et une seule acclamation pour tous.
- Époques industrielle, moderne et future : six sons de plus, jugés de la même façon. La filature n'a pas ses métiers à tisser (aucun enregistrement libre) : on entend la machine à vapeur qui les mène. La fonderie d'aluminium et l'usine d'engrais partagent le bruit de l'atelier de machines, le haut fourneau au coke celui des fours. Restent muets, faute de prise audible au téléphone : le centre de calcul, l'usine de puces, le champ solaire, la fusion.

## Défenses et cavalerie (26/12)

- Un cheval confié à l'écurie devient une ressource de la réserve : on ne l'y voit pas et il n'en ressort que dressé. Sous la cité, les paysans en élèvent quelques-uns sans qu'on voie leurs troupeaux. Le cheval d'élevage est le cheval PixelLab reteint, et il n'a pas de selle hors de la guerre.
- La bête attelée à la charrette ne mange plus et reste sur place avec elle. Les chevaux d'une écurie sont comptés dans la réserve : un seul se montre devant, avec deux poulains au plus.
- Le cocher d'un char n'est pas compté comme un soldat, et un char vaut un homme au combat ; son cheval ne mange pas.
- Un cheval ou un char est une chose de la réserve comme une autre : rien n'empêche de le reprendre dans son sac s'il y tient.
- Les gardes devant la caserne sont toujours à pied, même s'ils ont une monture.
- Les cavaliers restent dans la mêlée après leur charge ; pour charger de nouveau, le joueur doit les faire reculer.
- Devant un fossé sans passage, un cavalier attend au bord, à portée de nos flèches : il ne met pas pied à terre et ne comble pas le fossé. Les nôtres non plus : il faut leur laisser un passage.
- Équilibre réglé par des mêlées de six contre six (`tests/test_bataille_reelle.gd`), jamais en longue partie.
- Fossé, tour, écurie et selles sont dessinés par code sur le cheval PixelLab ; à reprendre avec PixelLab.

## Vétérans (27/12)

- Les rangs montent au hasard tiré de la graine, pas d'après ce que chacun a fait dans la bataille.
- Dans la bataille de campagne en fenêtre, les anciens d'en face ne comptent pas ; sur la carte, oui.
- Le bilan d'une attaque ne compte pas les habitants levés qui sont tombés.
- Un assaut où l'ennemi domine sans conclure s'arrête à « duree_s » et compte comme repoussé.
- Une unité dissoute ou refaite peut perdre son surnom.

## Siège plus riche (27/12)

- L'ennemi qui attaque la cité n'a ni échelles, ni bélier, ni catapulte : seuls les nôtres en construisent.
- Ouverte de l'intérieur, la porte s'écroule comme si on l'avait enfoncée ; elle ne pivote pas.
- On grimpe et on redescend du même élan : personne ne se tient sur le rempart, qui n'a pas de chemin de ronde.
- La catapulte ne vise que murs, portes et bâtiments ; ses pierres n'écrasent des hommes que près du point de chute. Ses servants ne se voient pas.
- Sans le joueur sur place, la catapulte ne fait que raccourcir le siège (`data/campagne.json`), les échelles ne comptent pas.
- Aucun bruit à elles : la catapulte reprend celui d'un tir et du bélier. Dessins par code (`outils/assets_siege.py`), à refaire avec PixelLab.
- Équilibre réglé en simulation, pas en longue partie.

## Territoires (27/12)

- Un litige sur une de nos bornes se règle au calcul (nombre, armes, avantage de tenir la place) : on y porte du renfort, on ne le joue pas sur la carte. Prendre la borne d'un voisin, si.
- Les gens du hameau ne se voient pas : une borne, un étendard, des tentes et trois gardes au plus, quel qu'en soit le nombre.
- Ce que rapporte une terre arrive tout seul à l'entrepôt, sans convoi à voir ni à piller.
- La teinte de la carte du monde est une influence calculée par la distance ; elle ne suit pas les rivières.
- Les terres ne bougent pas quand la cité grandit, et un village voisin né plus tard peut s'élever tout près.
- Dessins par code (`outils/assets_territoires.py`), à refaire avec PixelLab. Aucun bruit à elles.
- Équilibre réglé par calcul, pas en longue partie.

## Équilibre des grandes batailles (27/12)

- Les chances annoncées viennent d'un rapport de forces (nombre, armes, rempart, engins), réglé sur plusieurs dizaines de batailles rejouées à la fois au calcul et sur la carte. Elles ignorent le terrain, l'ordre de bataille et la sorte de troupe : on gagne parfois un peu mieux ou un peu moins bien que ce qu'on annonce.
- Une figure vaut plusieurs hommes et ne tombe qu'entière ; à la fin, un tiers des coups reçus par celles qui tiennent debout (`data/combat.json` « coup » « usure ») se compte en hommes perdus. Le nombre affiché pendant la bataille ne les montre pas encore.
- Un défenseur vaut un cinquième de plus dans ses murs, un char ou un cavalier un tiers de moins dans les ruelles d'une place forte.

## Grille d'eau, voisins qui passent l'eau (27/12)

- La grille ne s'ouvre pas : ni barque ni bête ne la passe, et l'eau n'y gagne ni ne perd rien (une crue la traverse sans l'abîmer).
- Sous un pont, elle ne se pose pas : on la trace juste à côté.
- Le rempart d'une ville voisine se barre d'une grille si la rivière à gué fait 24 cases de large au plus ; au-delà il reste ouvert, comme avant (un sur vingt environ).
- Une troupe sans pont vient sans chars ni béliers. Ses radeaux paraissent au bord de l'eau et disparaissent sur l'autre rive ; on ne peut pas les attaquer pendant qu'elle passe.
- Seule l'attaque de la cité passe ainsi l'eau : leurs marchands, nos caravanes et nos armées attendent toujours un pont.
- Fréquence réglée par calcul : contre un voisin hostile, une attaque tous les vingt jours environ s'il passe l'eau, quinze s'il a un pont.
- Dessin par code (`outils/assets_grille.py`), à refaire avec PixelLab. Aucun bruit à elle.

## Vrais usages (27/12)

Suite du rapport « usage dans le jeu, usage à l'époque ». Un commit par sujet : chacun s'annule seul.

- Charbon de bois : il se cuit au pied du four où il sert, sans meule à bâtir ni charbonnier. Le verre, la chaux et les poteries restent au feu de bois, comme à l'époque.
- Forge de la cité : les barres de fer ne sont pas comptées, l'atelier part du minerai des carriers et réduit et forge d'un même geste. Avant le fer, les outils de la cité restent en pierre, comme ils l'étaient en grande partie à l'âge du bronze.
- Pyrite : posée au départ, puis un rognon de silex sur quatre en est une (« cousin »), sans filon à elle. Les kits déjà montés servent toujours.
- Orfèvrerie : le savoir demande le bronze, donc la date des tombes d'Ur (4 600 ans) ; la fiche dit que l'or de Varna est deux mille ans plus ancien.
- Imprimerie : une galène entre et ressort (les lettres resservent), comme le pot de la tisane ; ni presse à encrer ni usure des caractères.
- Lin : les tiges servent aussi de graines à semer ; ni rouissage ni teillage visibles. Il pousse là où fleurissaient quatre touffes de fleurs bleues sur cinq (« cousin »).
- Moteurs : le tracteur et l'avion boivent du pétrole brut (« carburant » de `camp.courant`), sans raffinerie.
- Jarres d'eau : elles sont supposées remplies chaque jour à la rivière, sans corvée d'eau visible.
- Sel : on fait bouillir l'eau de mer dans un moule d'argile perdu ; ni marais salants ni source salée à l'intérieur des terres (le marchand en vend).
- Pressoir : un seul bâtiment pour l'huile et le vin, sans attendre la fermentation. L'huile en réserve ne s'use pas ; elle n'éclaire pas encore les lampes. Le vin sert à la cité et au commerce, il ne se boit pas.
- Riz : il se sème à 96 unités d'une eau douce ou le long d'un canal, sans bassin inondé visible. Dessin par code.
- Plantes ordinaires (Axel, 27/12) : herbes, fleurs, buissons, plantes d'eau et du désert donnent des fibres ou de l'herbe, jamais une ressource à elles (ni lavande à parfum, ni prêle à polir). L'amanite reste un décor : c'est un poison.
- Viande crue (Axel, 27/12) : elle rend malade à chaque fois (« chance » de `data/alimentation.json` « cru »), quand la vraie chance est bien plus faible ; le poisson cru ne rend pas malade. Les vivres d'une armée ne comptent pas la viande crue à part.
- Chien : tiré du dessin du loup, retouché (oreilles, robe) ; un seul loup nourri donne un chien, là où il a fallu des générations. Il avertit et rabat le gibier, il ne chasse pas seul. Aucun aboiement : pas d'enregistrement validé (le moment « aboie » est prêt et muet).
- Poules : achetées au marchand, elles vivent dans leur poulailler et ne se promènent pas. Pas de coq ni de poussins.
- Plumes : une perdrix, un pigeon, une outarde ou un ganga qui s'envole en laisse une fois sur trois. L'empennage reste facultatif, les flèches sans plumes existent toujours.
- Canal de terre : même réseau et même débit que la pierre, il ne perd pas d'eau et ne s'envase pas.
- Trébuchet : une catapulte plus lente et plus forte (`data/combat.json` « trebuchet »), un seul dessin de bras par étape.
- Fonte : affinée au pied du haut fourneau, sans forge d'affinerie à bâtir. Au coke, le puddlage est compris dans le même geste.
- Plomb : fondu à part de la galène ; la coupellation ne le rend pas, puisqu'il part dans la cendre d'os. Les lettres de l'imprimeur ressortent entières.
- Verre : les herbes brûlées tiennent lieu de cendre de plantes ; pas de cendre comme ressource à part.
- Coton : il s'achète seulement, il ne pousse nulle part sur la carte.
- Automobile : elle reste devant son garage, on ne la conduit pas et aucune ne roule encore dans les rues.

## Langues (28/12)

- Traductions anglaise, allemande, chinoise et japonaise faites par Claude, sans relecture par quelqu'un dont c'est la langue.
- Voix du conteur en anglais, allemand, chinois et japonais : une seule prise de Bass par langue, vérifiée par relecture automatique (Whisper), jamais écoutée par quelqu'un dont c'est la langue. Version femme en français seulement (elle n'est pas jouée).
- Une partie gardée garde les noms de personnes et de villes dans la langue où elle a commencé.
- À plusieurs, la langue ne se change pas pendant la partie (rouvrir le jeu couperait la liaison).
- Le français compte jusqu'à deux au singulier, les autres langues à un seulement ; aucune autre règle de pluriel.
- Calendrier : « YR » en anglais et « J » en allemand pour l'année, faute de place.

## Statistiques des essais (28/12)

- Les refus et les causes de mort sont notés dans la langue du joueur (« langue » de la fiche dit laquelle).
- Qui ferme le jeu pendant la cinématique ou l'écran « Qui es-tu ? » ne se voit pas : l'accord n'est demandé qu'à « Commencer ».
- Qui refuse ne se voit pas non plus ; le tableau ne parle que des joueurs d'accord.
- Une partie jouée chez un ami (lien « Rejoindre ») n'est pas comptée.
- Sur PC installé et Android, la dernière minute part au lancement suivant ; dans le navigateur, elle part à la fermeture.
- Une fiche garde 200 étapes au plus : au-delà, celles du milieu de la partie s'effacent.
- La base gratuite s'endort après environ une semaine sans joueur ; il faut la réveiller à la main sur Supabase. Le jeu garde ses fiches et les renvoie ensuite.
- Le tableau lit les noms d'étapes dans un fichier tiré des données le 28/12 : un nouveau savoir s'y montre par son identifiant tant que ce fichier n'est pas refait.

## Passage en 3D (en cours, 29/12)

- Première personne : par une porte ouverte ou la bouche d'une grotte, on voit une lumière de plein jour, pas le vrai paysage (les pièces sont rangées ailleurs dans le monde).
- Première personne : les pas en arrière et de côté jouent la marche avant, le corps tourné vers le regard.
- Relief, physique et lumière des nuages réglés à l'estime, jamais mesurés sur un vrai téléphone.
- 30/12 : la fluidité de la 3D n'est mesurée que sur la machine de travail, sans carte graphique ; à confirmer sur le téléphone et le PC d'Axel (Réglages, « Fluidité »). Le téléchargement reste lourd (environ 280 Mo).
- 3D : jamais mesurée sur un vrai téléphone ni sur le PC d'Axel ; les paliers « allege » sont réglés à l'estime.
- 3D : lancé droit dans un creux entre deux buissons qui se touchent, le héros s'arrête au lieu de chercher un détour.
- 3D : la cinématique garde ses décors peints ; lissés ; tous ses gens, de toutes les époques, sont filmés en 3D (`outils/lisse/figurants.gd`).
- 3D : les cartes, tableaux et bannières des fenêtres sont les dessins d'avant, lissés (`outils/lisse/lisser.py`), pas refaits.

- Première personne en survie (02/01/2027) : la feuille d'un buisson ou d'une ramure se vise par une forme simple (œuf, boîte), pas feuille par feuille ; l'aise des visées (« yeux » « visee ») est réglée à l'estime, jamais mesurée sur le PC ni le téléphone d'Axel. Une flèche tirée sur une bête hors de sa portée vole au sol visé sans la toucher. Le mode créatif garde la vue du dehors et la caméra libre. À plat (jeu en ligne principal), rien ne change.

## Gisements et mines (1/1/2027)

- Seules les nouvelles parties ont des gisements ; un monde commencé garde ses falaises à minerai.
- L'étain reste dans les graviers des torrents (choix d'Axel), sans gisement.
- Les villageois ne descendent pas à la mine : le joueur creuse lui-même. Les mines de la cité (métiers) sont à part.
- Une fosse n'arrête personne, on y descend par toutes ses marches ; rien ne s'éboule et l'eau n'y monte pas.
- En 3D, le sol d'une fosse se refait en 12 étapes, pas à chaque coup de pic, pour ne pas peser sur le téléphone.
- La première galerie s'ouvre en dix coups de pic, sans bois à fournir : les cadres viennent avec elle.

## Bâtiments tournés et moulin à eau en 3D (01/01/2027)

- À plat, un bâtiment tourné en 3D garde son dessin de face ; sa place au sol reste celle qu'il a vue d'en haut, un rectangle qui entoure sa forme tournée : deux bâtiments en biais ne se posent pas bord à bord.
- Un moulin à eau posé loin du courant dans une ancienne partie garde sa place : sa roue ne tourne pas.
- Un village voisin sans rivière à portée n'a pas de moulin à eau en 3D.

## Trains, camions et bus (01/01/2027, `docs/transports.md`)

- Camions, bus et locomotives diesel partagent le moteur du tracteur ; les machines électriques et le train à grande vitesse roulent sans bruit, faute d'enregistrement validé par deux agents.
- Un camion ou un bus ne montre pas ses voyageurs, et personne ne monte ni ne descend à l'arrêt.
- La locomotive électrique lève son pantographe sans fil au-dessus des rails.
- Une ligne de bus n'a qu'une boucle, qui passe par tous les arrêts reliés.
- En 3D, une bête lancée peut se trouver jusqu'à 3 m derrière ou devant sa place dans le jeu, le temps de prendre son élan ou de s'arrêter ; les règles de la chasse suivent la place du jeu.
- Sur la carte à plat, bêtes et véhicules se traversent ; seuls les gens se rangent et font attendre. En 3D, bêtes et gens s'écartent d'un véhicule.
- L'équilibre (quantités, prix, places) est réglé par calcul, pas encore éprouvé dans une longue partie.

## Des habitants qui vivent (01/01/2027)

- Dans une partie à plusieurs, l'invité ne voit pas les causeries et ne peut pas parler aux gens : tout se passe chez l'hôte.
- Les conversations sont muettes : aucune voix, aucun murmure de foule (un enregistrement demande l'accord de deux agents).
- Les maisons que la cité bâtit seule s'ouvrent en 3D (`portes_cite.gd`), jamais à plat.
- Les bouches ne bougent pas : on lit les gestes et les phrases.
- Traductions jamais relues par quelqu'un dont c'est la langue.
- Rythme des causeries et poids de l'humeur réglés à l'estime, pas par une longue partie.

## Intérieur des grands bâtiments (01/01/2027)

- À plat (2D), rien ne change : la tour jardin et l'immeuble gardent leur pièce unique, les autres grands bâtiments ne s'ouvrent pas. Une partie quittée à l'étage y reprend devant la porte.
- Une tour ne montre que des étages d'habitation semblables (deux ou trois plans qui alternent), pas cinquante plans différents.
- Dans un bâtiment bâti par la cité, on visite : pas de meubles à poser, et un poste de travail s'explique sans ouvrir sa fenêtre.
- Dans une partie à plusieurs, l'invité n'ouvre pas les bâtiments de la cité, et n'ouvre les autres qu'après l'hôte.
- Huit étages sur soixante-huit n'ont pas de places prévues pour les gens (écurie, rempart, haut des moulins et de l'horloge, salle des malades) : ils s'y tiennent au hasard.

## Un monde plein (02/01/2027)

- Le tapis de fleurs et de hautes herbes n'existe qu'en 3D : il ne se cueille pas, et la carte à plat ne le montre pas.
- Les oiseaux qui passent au loin ne se chassent pas, ne se posent pas et sont muets.
- Une partie commencée avant reçoit le tapis et les oiseaux, pas les nouveaux fourrés, rochers et troupeaux.
- Fluidité mesurée sans carte graphique, jamais sur le PC ni le téléphone d'Axel.
- Vu en passant, pas corrigé : contre une attaque par la mer, les chances annoncées comptent des soldats sans équipement et nos navires (6,9 contre 1), alors que sur la carte seuls des habitants sans arme se battent ; selon le lieu du port, 49 habitants peuvent perdre contre 11 guerriers (`tests/test_marine.gd`, monde de version 8).

## Fossés et canaux creusés en 3D (02/01/2027)

- Un fossé se creuse case par case, d'un coup chacune : on ne voit pas la terre descendre pelletée après pelletée.
- On descend dans un fossé et on en remonte sans effort particulier ; il ne s'éboule pas et la pluie ne le remplit pas. À plat (2D), il reste un dessin.
- Dans un canal, l'eau scintille sur place : elle ne montre pas son sens comme une rivière.
- La fosse à provisions du camp et le trou d'eau restent des modèles posés sur le sol.
- Creuser refait le sol du morceau touché en une fois : 8 à 40 ms relevés sur la machine de test (sans carte graphique), jamais sur un vrai téléphone.

## Mer, plages et rivières en 3D (02/01/2027)

- L'écoulement est calculé une fois par morceau, au moment où il se bâtit (débit, pente, obstacles) ; ensuite seuls le niveau et la force changent avec la pluie et la saison. Un pilier de pont ou une barque n'y fait donc pas de remous ; un gros rocher, si.
- Le débit n'est pas sauvegardé : il se retrouve d'après le temps des dernières périodes.
- Plages de sable : mondes neufs seulement (version 8). Une partie commencée a les vagues, pas les plages ; les mondes d'avant la version 5 gardent leurs rivières sans réseau, donc sans vallée.
- Une rivière de pente forte tombe de marche en marche (0,7 m) ; il n'y a pas encore de grande cascade d'un seul jet.
- La vue à plat ne change pas : vagues, courant et vallées ne se voient qu'en 3D.
- Fluidité mesurée au processeur seulement (marche au palier 4 : 9,9 ms contre 9,5 avant), jamais sur un vrai téléphone.
