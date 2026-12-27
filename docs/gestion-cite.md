# Du campement à la cité

Demandes d'Axel du 23/12 : « il y a un moment où on passe à de la gestion de cité, et plus juste un
personnage qui se balade et qui construit trois petits bâtiments » ; une cité autonome, avec des ouvriers
et des paysans ; une transition en trois temps.

## Les trois étapes

1. **Préhistoire** : on joue son personnage, chaque bâtiment se pose à la main. Rien ne change.
2. **Antiquité, dès le bronze maîtrisé** (fait, 23/12) : on garde son personnage, mais la construction passe
   par une vue d'en haut, « un peu comme si on était un dieu ». La cité vit seule.
3. **Moyen Âge** (fait, 23/12 ; moment supposé, à confirmer avec Axel) : on gouverne sans personnage incarné.
   Commence à la charrue lourde, dans une ville d'au moins 1 000 habitants ; pour le déplacer, changer `savoir` et
   `habitants_min` dans `data/regne.json`.

## Étape 2 en jeu

- **Naissance** : le bronze maîtrisé et le feu de la tribu allumé, une vingtaine d'habitants s'installent, avec
  leurs vivres ; rien n'est tracé d'avance, c'est au joueur de dessiner la première rue. Une
  partie déjà passée au bronze reçoit sa cité en la rouvrant.
- **Habitants** : comptés, pas nommés. La tribu (les membres nommés) reste à part et mange aussi le grain de la
  cité quand le sien manque. Ceux qui n'ont pas de place au camp dorment dans les maisons de la cité ; au-delà de dix
  membres, les nouveau-nés grandissent parmi les habitants. Quelques dizaines de passants au plus se voient dans les rues, les champs et
  sur les chantiers.
- **Bouton Bâtiments (touche B)** : la caméra s'élève. On se promène en tirant le sol ou avec les touches de
  marche, on zoome à la molette ou à deux doigts. La barre du bas donne les habitants, les places, les
  jours de vivres, les matières, et une phrase dit ce qui freine la cité.
- **Quartiers** : Maisons, Champs, Ateliers. On dessine une rue, les bâtiments s'installent le long.
  Les parcelles vertes ou claires seront bâties, les rouges non, et une phrase dit pourquoi (déjà pris, eau, bâtiment…).
  Un simple toucher pose une seule parcelle. Ce qui attend ses bâtisseurs garde son cadre et son signe, vu d'en haut.
  Quand la cité manque d'une matière, les bâtisseurs la prennent dans la réserve de la tribu (Axel, 26/12) : la barre dit quoi déposer au camp.
  Les Ateliers viennent avec le savoir des briques. « Retirer » demande un second toucher pour ce qui est bâti. Les arbres sont abattus quand le chantier commence.
- **Bâtiments** : la fenêtre d'avant, pour les grands bâtiments ; ils se posent dans toute la cité (le plan paraît à la première place libre près de ce qu'on regarde,
  arbres et rochers sont rasés) et les
  bâtisseurs les montent d'abord, avec les matières de la cité puis celles de la tribu.
- **Métiers** : paysans, bâtisseurs, bûcherons, carriers, artisans (ateliers, plus bas), scribes (écriture). La cité se
  répartit seule ; le joueur peut fixer un nombre, « auto » le rend.
- **Croissance** : il faut de l'eau, des vivres d'avance et des toits ; un plafond par savoir (150 au bronze,
  400 avec l'écriture, 800 avec les lois, 1 500 avec l'alphabet, 3 000 avec l'eau courante, 6 000 avec les thermes).
  Sans vivres, les habitants s'en vont peu à peu.
- **Marcher** (ou Échap) ramène au personnage. On peut traverser la ville à pied.

## Étape 3 en jeu

- **Le règne** : on gouverne vu d'en haut, « Marcher » laisse la place à « Expéditions » et « Gouverner ».
  Celui qu'on dirigeait devient le souverain et vit près du feu. Échap ouvre les réglages. Le guide se tait.
- **Se promener** (remarque 13 de la longue partie, 24/12) : la fenêtre « Gouverner » fait descendre le souverain à pied dans
  sa ville. Le règne continue ; le bouton « Bâtiments » ramène en haut (`regne.se_promener`, `promenade`).
- **Habits** : la cité offre une fois au premier souverain la cotte, le manteau doublé et le chaperon (`regne.json`
  « atours »), que ses héritiers gardent ; roi, reine et empereurs montrent une couronne (« coiffe » du titre).
- **Titre** : chef, puis roi ou reine à 2 000 habitants, empereur ou impératrice à 4 000, maire à la révolution industrielle.
  Il fixe le nombre de décrets et d'expéditions à la fois, et ne se perd pas.
- **Lignée** : un souverain vieillit d'un an par journée, meurt entre 42 et 62 ans (jamais avant 10 ans de règne). Le plus
  jeune adulte de la tribu prend sa place aussitôt, et le joueur peut en préférer un autre. Chacun a un caractère qui aide
  la cité. Ses quatre dernières années, une phrase prévient que la succession approche. Sans héritier, un enfant de la cité se présente : la vieillesse ne fait jamais perdre la partie.
- **Décrets** : moissons, grands travaux, fêtes, écoles. Chacun donne et coûte.
- **Expéditions** : chasse, cueillette, rivage, mines, caravane, terres inconnues. Des habitants partent avec leurs vivres et
  rapportent à la réserve de la tribu ce que le personnage allait chercher ; leurs trouvailles éclairent les savoirs. L'or et
  l'argent restent très rares.
- **Toucher d'en haut** un four, une réserve, un marchand ou un membre de la tribu ouvre sa fenêtre.

## Les dangers (24/12)

Demande d'Axel : « mettre en péril la cité ». Ses limites : des crues seulement au bord d'une eau « qui a un débit » (jamais un lac ni la mer), des incendies « gérables », des maladies qui gagnent des cités entières. Les hivers durs sont une proposition de Claude, acceptée avec la liste.

- Un seul danger à la fois, toujours annoncé. Répit de 3 jours (18 minutes) après la naissance de la cité, puis 2,5 à 4 jours entre deux ; rien sous 60 habitants, rien en mode créatif. La saison pèse sur le tirage, qui vient de la graine.
- Un cartouche sous les icônes du haut dit le danger et où il en est ; le toucher ouvre sa fenêtre : ce qui protège, ce qu'on peut ordonner, « Y aller ».

| Danger | Ce qui arrive | Ce qui protège | Ce qu'on ordonne |
|---|---|---|---|
| Crue | L'eau monte une minute après l'alerte et couvre ce qui est à moins de 110 à 150 unités de la rivière, sous l'orage puis la pluie ; vivres gâtés, trois maisons de torchis emportées au plus. Le limon grossit ensuite la récolte. | Bâtir plus loin (une vague marque les parcelles exposées pendant le tracé), la brique, l'irrigation | Une digue, qui reste pour toujours |
| Incendie | Une maison brûle et peut gagner ses voisines : trois bâtiments perdus au plus | Un puits ou une rive proche, un canal, la brique, la pluie | La chaîne de seaux (ou toucher la maison en feu, d'en haut ou à pied), un seau par villageois dans la réserve ; sinon, abattre la cabane, perdue avec son contenu |
| Maladie | Jusqu'à un tiers de malades (plus si l'on s'entasse), qui ne travaillent plus ; environ 9 % de morts si l'on ne fait rien | Bains, thermes, fontaine, médecine, assez de maisons | Quarantaine, soins aux plantes |
| Hiver dur | Récolte presque divisée par deux, bois brûlé pour se chauffer ; sans bois, quelques morts | Du bois d'avance, la brique | Rationner les vivres |

Mesure (24/12, compte de la cité seul, 3 graines, 20 jours soit 2 h, sans aucun geste du joueur contre les dangers) : 602, 605 et 795 habitants avec les dangers, 674, 676 et 795 sans. Ils ralentissent donc la cité d'environ un dixième au plus et ne l'arrêtent pas.

Un cinquième danger, l'attaque d'un voisin hostile, dépend de la diplomatie : `docs/diplomatie.md`.

## Où c'est écrit

`data/cite.json` (tous les nombres, métiers, quartiers, textes), `scripts/cite.gd` (compte et dessin),
`scripts/rues.gd`, `scripts/passant.gd`, `scripts/vue_cite.gd` (vue d'en haut, fenêtre des métiers). L'état est dans
`Etat.cite`, sauvegardé avec la partie. Troisième étape : `data/regne.json`,
`scripts/regne.gd`, `scripts/fenetre_regne.gd`, état dans `Etat.cite["regne"]`. Vérifier : `tests/test_cite.gd`,
`tests/test_regne.gd`, `tests/capture_cite.gd`, `tests/capture_regne.gd`.
- Dangers : `data/perils.json`, `scripts/perils.gd` (compte et ordres), `scripts/crue.gd` et `assets/shaders/crue.gdshader` (eau, digue), `scripts/feux_cite.gd` (flammes, ruines, malades), `scripts/alerte_peril.gd`, `scripts/fenetre_perils.gd` ; dessins `outils/assets_perils.py` ; état `Etat.cite["perils"]`. Vérifier : `tests/test_perils.gd`, `tests/capture_perils.gd`.

## Allure de la cité

Une vraie ville ancienne, mais rien de tracé d'avance (Axel, 24/12). Le joueur dessine une rue du doigt, droite, courbe
ou en boucle ; les maisons s'installent des deux côtés, là où le terrain le permet (`cite.decouper`), serrées par îlots
que coupent un passage ou une cour murée, plus ou moins en retrait. Une rue en boucle garde une place au milieu, avec un
arbre et des étals. La graine ne fait que varier : deux traits ne donnent jamais la même ville, et allonger un trait ne
déplace pas ce qui était montré. Un simple toucher pose un seul bâtiment. L'emprise de chacun suit la taille visible de
son dessin (« boite », `cite.taille_boite`). Réglages « trace » de chaque quartier et « rues » dans `data/cite.json`.

Aucun quadrillage dans la vue du ciel (Axel, 24/12) : ce qui attend ses bâtisseurs, ce qu'on trace et ce qu'on déplace se
voit en silhouette. « Déplacer » prend une maison, un champ ou un atelier, fini ou non, et le pose où l'on veut, jamais
sur un autre (`cite.deplacer`). Un grand bâtiment fini ne bouge pas (règle du 23/12). Un bâtiment déplacé retient sa place d'origine (« o », « og » du lot) : ramené tout près, il s'y recale et l'accepte toujours, sauf l'eau ou quelqu'un dessus. Pendant le geste, la barre du haut dit ce qui gêne (`data/cite.json` « refus »).

**Route pavée** (Axel, 24/12) : avec les voies pavées, elle se tire d'un point à un autre (`scripts/routes_cite.gd`,
« route » dans `data/cite.json`). Ses bouts s'accrochent aux rues, aux routes, au feu et aux villages voisins ; elle
contourne ce qui gêne, s'arrête devant l'eau profonde. Les bâtisseurs la posent, une pierre tous les deux pas. On y
marche 30 % plus vite, les habitants s'y promènent, un marchand et ses chevaux y vont et viennent (convois de
`monde_vivant.gd`). La petite dalle qu'on posait seule est reprise au chargement et ses matières rendues.

Les maisons de briques ont six allures, celles de torchis et les huttes trois, les champs quatre (« dessins ») ; deux
voisines n'ont jamais la même. Au pied des murs, ce que les gens posent dehors (« devants ») : jarres, bois, banc,
paniers, arbuste, linge. Dessins : `outils/assets_age_bronze.py` (`maison_cite`) et `outils/assets_cite.py`.

**Au Moyen Âge** (remarque 6 de la longue partie, 24/12), dès la charrue lourde, les maisons à colombages et à toits
pentus prennent la place des maisons de briques, une à une et sans loger moins de monde : toute la ville en cinq journées de
jeu, une demi-heure (« chantiers » « refonte » de `data/cite.json`). Sept allures (`outils/assets_maisons_medievales.py`).
Les voisins suivent, avec leur retard (`data/monde_vivant.json`, paliers « colombages »). On peut aussi en bâtir une à la main et y entrer.

Un quartier tracé avant le 24/12 garde sa place et ses rues droites (« pas », « pas_avant_u ») ; il gagne les nouvelles allures et
les devantures. Les passants (40 au plus) sortent des maisons proches de ce qu'on regarde (« autour_u »).

## Rythme voulu

Une journée dure 6 minutes. Mesuré le 24/12 par le joueur automatique (`tests/joueur_auto.gd`, départ au bronze,
8 parties de 2 h 30 à 3 h, au plus une mort) : 100 habitants entre 21 et 31 minutes, 500 entre 50 et 63, 1 000 entre
65 et 94, le règne entre 69 et 104 minutes, 5 000 habitants entre 108 et 138 minutes. Avant l'alphabet, qui demande
d'avoir réduit du fer, la cité attend à 800 habitants. Une fois gouvernée, elle apprend une fois et demie plus vite
(`data/regne.json` « effets_regne ») : sans cela, une partie sur quatre restait à 1 500 habitants jusqu'à la fin.
Une des 8 parties est restée à 800 habitants, faute de peaux (chasse corrigée depuis : bas fourneau en 13 minutes). Au
plafond, la barre d'en haut dit donc le geste qui manque (« plafond_geste »). Sans rien tracer, la cité s'arrête vers
50 habitants, sans mourir. Le conseil « trace des champs » ne vient que si les champs tracés ne suffisent pas.

## Des ateliers et des bâtiments qui servent la cité (24/12, remarques 1, 7, 8, 9 et 11 cochées par Axel)

- **Chaque atelier fait ce qu'il montre** (`data/cite.json` « fabrique ») : le potier briques et pots, le tisserand l'étoffe, le tailleur les outils, le tanneur le cuir. Depuis le 27/12, la peau et la laine viennent des bêtes des paysans, et la forge remplace l'aire de taille dès le fer. Le cuir va à la réserve de la tribu, jusqu'à 10 : le passage au fer ne dépend plus de la chasse. Un atelier sur deux est un four, dans l'ordre du « tour » ; une vieille cité bâtit d'abord ce qui lui manque.
- **Les biens servent** (« biens ») : les habitants les usent, et tant qu'il en reste, pots, étoffe et outils aident les vivres, les arrivées et les chantiers. Le surplus se vend par caravane.
- **« cite_effets »**, sur un bâtiment (bloc « camp ») ou un objet gardé par la tribu, multiplie ce que fait la cité (`cite.apport`), une fois par sorte : agora (arrivées), horloge (travail), cadran, moulins, four à pain, araire, soc, collier d'épaule (vivres), grenier (vivres gardés), haut fourneau (matières, chantiers), charrette (bûcherons, caravanes), balance (prix). Un nouvel effet demande sa ligne « cite_… » dans `data/camp.json` « usages ».
