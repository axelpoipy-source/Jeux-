# Antiquité : de l'âge du bronze à l'âge du fer

Suite du « Pont vers l'Antiquité » (`docs/arbre-prehistoire.md`). Ordre réel (`docs/chronologie.md`), dates en
« il y a … ans » (`il_y_a_ans`). Données : `data/technologies/antiquite.json`, `data/recettes/antiquite.json`,
`data/ressources/antiquite.json`, `data/objets/antiquite.json`. Test : `tests/test_antiquite.gd`. Captures :
`tests/capture_antiquite.gd`.

## Savoirs

| id | Nom | Il y a | Époque | Prérequis | Éclairé par (une fois les prérequis maîtrisés) | Objectifs | Effet |
|---|---|---|---|---|---|---|---|
| `bronze` | Bronze | 5 300 | Âge du bronze | fonte du cuivre | cassitérite extraite | allier au four ; couler une hache | passage d'âge ; **trace** : scories et moules brisés au pied du four |
| `ecriture` | Écriture (Uruk) | 5 200 | Âge du bronze | bronze, grenier | récolte, grenier bâti | graver 3 tablettes | savoirs suivants 25 % moins chers en points de savoir (`modificateurs.prix_savoir`) |
| `briques` | Briques cuites (Mésopotamie, Indus) | 5 000 | Âge du bronze | bronze | pot cuit, maison bâtie | cuire des briques ; bâtir la maison | four de potier : 6 briques par fournée (quand le camp a quatre pots) ; maison de briques (10 places, froid 1, chaleur 2) |
| `lance_bronze` | Lance de bronze (Ur) | 4 600 | Âge du bronze | bronze | hache coulée, bronze allié | couler une pointe | lance de bronze (dégâts 5 au lieu de 3) |
| `armee` | Armée et casernes (Akkad) | 4 300 | Âge du bronze | lance de bronze | lance coulée, ou une attaque subie | bâtir une caserne | caserne, métier de soldat |
| `traites` | Traités (Ebla) | 4 350 | Âge du bronze | écriture | tablette gravée, ou un messager revenu | jurer une alliance | alliances |
| `bornes` | Bornes et frontières (Umma et Lagash) | 4 575 | Âge du bronze | écriture | caserne bâtie, messager revenu ou tablette gravée | planter une borne | terres à tenir entre les cités |
| `poids_mesures` | Poids et mesures (Égypte, Ur, Indus) | 4 600 | Âge du bronze | écriture | tablette gravée, échange | fabriquer une balance | deux offres de plus chez les marchands (étain moins cher, briques acceptées) |
| `lois_ecrites` | Lois écrites (Ur-Nammu, Hammurabi) | 4 100 | Âge du bronze | poids et mesures | tablette gravée, balance | dresser la stèle | stèle des lois (+2 état de la tribu par jour) |
| `soufflet` | Soufflet de forge (tombe de Rekhmirê) | 3 450 | Âge du bronze | bronze | bronze allié, cuir | coudre un soufflet | four de fondeur : 2 cuivres ou 2 bronzes par fournée ; deux soufflets pour le bas fourneau |
| `roue` | Roue (Ljubljana) | 5 150 | Âge du bronze | bronze | arbre abattu, hache de bronze coulée | tailler 2 roues ; bâtir une charrette | charrette (1 bois par jour à bras, 3 avec une vache ou un cheval attelé, 27/12) ; tour de potier (2 pots par fournée) |
| `irrigation` | Irrigation (Sumer) | 5 000 | Âge du bronze | agriculture, bronze | récolte, champ semé | creuser un canal ; récolter 3 fois | canaux de pierre tracés du doigt depuis une rive : champs longés, 2 grains de plus par case et pousse plus courte ; eau courante aux ateliers, bains et fontaines |
| `commerce_etain` | Commerce de l'étain | 4 500 | Âge du bronze | roue, écriture | marchands rencontrés | 3 échanges ; bâtir un comptoir | échanges avec les caravanes ; comptoir au camp |
| `voile` | Voile (Égypte, Mésopotamie) | 5 200 | Âge du bronze | pirogue, tissage, bronze | bord de mer ou de lac | tisser une voile | voile au sac : on navigue 1,7 fois plus vite (`navigation.voile`) |
| `orfevrerie` | Orfèvrerie (Varna, Ur) | 4 600 | Âge du bronze | bronze, parure | pépite d'or extraite (falaise de quartz aurifère, rare) | marteler un torque | bijoux d'or, très prisés des marchands |
| `argent` | Argent (coupellation) | 5 000 | Âge du bronze | bronze | galène extraite (falaise de calcaire) | coupeller 2 fois au four de fondeur (galène, os, bois) | argent, qui paie les marchands au poids |
| `verre` | Verre (Mésopotamie) | 4 500 | Âge du bronze | bronze, poterie | sable ramassé | fondre 2 fois des perles au four | perles de verre (four de fondeur), monnaie d'échange |
| `monnaie` | Monnaie (Lydie) | 2 650 | Âge du fer | orfèvrerie, commerce de l'étain | échange conclu | frapper des pièces ; payer en pièces | pièces d'or (2 g), d'argent (10 g) et de bronze (50 g) : les marchands et le comptoir les acceptent |
| `alphabet` | Alphabet (Phéniciens, Grecs) | 2 800 | **Antiquité classique** | lois écrites, et avoir réduit du fer (`decouverte_aussi`) | échange conclu, tablette gravée | écrire 3 tessons (ostraca) | savoirs appris 15 % plus vite ; bandeau « L'Antiquité classique » |
| `geometrie` | Géométrie (Thalès, Pythagore) | 2 550 | Antiquité classique | alphabet, irrigation | canal creusé, champ semé | tracer 2 plans | chantiers bâtis en 25 % de gestes en moins (`modificateurs.gestes_chantier`) |
| `catapulte` | Catapulte | 2 425 | Antiquité classique | géométrie (et une caserne) | plan tracé, caserne bâtie | en charpenter une pendant un siège | au campement, un engin qui brise le rempart de loin |
| `beton` | Mortier et béton (Rome) | 2 300 | Antiquité classique | géométrie, poterie | plan tracé, pot cuit | cuire la chaux (four à chaux) ; gâcher du mortier | four à chaux, mortier |
| `astronomie` | Astronomie (Ératosthène, Hipparque) | 2 250 | Antiquité classique | géométrie | plan tracé, tesson écrit | dresser un cadran solaire | savoirs appris 10 % plus vite ; cadran (+1 état de la tribu par jour) |
| `eau_courante` | Eau courante (Rome) | 2 150 | Antiquité classique | béton, irrigation | mortier gâché, eau bue | bâtir une fontaine | la fontaine, au bord d'un canal plein : eau potable au camp, +1 état par jour (l'aqueduc a été retiré, Axel, 24/12) |
| `philosophie` | Philosophie (Socrate, Aristote) | 2 450 | Antiquité classique | alphabet, géométrie | tesson écrit, plan tracé | bâtir une agora | savoirs appris 10 % plus vite ; agora (+1 état par jour) |
| `medecine` | Médecine (Hippocrate) | 2 420 | Antiquité classique | alphabet, agriculture | tesson écrit, plan tracé | préparer 3 tisanes | tisanes (eau et santé) |
| `voie_pavee` | Voies pavées (via Appia) | 2 310 | Antiquité classique | géométrie, roue | charrette bâtie, plan tracé | paver une voie | on marche 30 % plus vite à portée du feu (bloc camp `vitesse_pres_du_camp`) |
| `thermes` | Thermes (Rome) | 2 100 | Antiquité classique | eau courante, béton | fontaine bâtie | bâtir des thermes | bain qui soigne ; +2 état par jour |
| `fer` | Fer (Hittites, Levant) | 3 200 | **Âge du fer** | soufflet | hématite extraite | bas fourneau ; loupe de fer ; hache de fer | outils de fer ; bandeau « L'âge du fer » |

L'âge du fer est une nouvelle époque (`branches.json` « epoques ») : le fer ne s'apprend qu'une fois la moitié
des savoirs de l'âge du bronze maîtrisés (3 sur 5). Il reste dans l'onglet Antiquité (même habillage).

`eclairee_si_prerequis` : l'idée ne germe qu'une fois les prérequis maîtrisés. Sans cela, une récolte du
Néolithique éclairerait l'écriture et ouvrirait l'onglet Antiquité avant le bronze.

## Compléter l'âge du bronze (23/12)

Demande d'Axel : la préhistoire est finie, on passe à l'âge du bronze. Le dernier essai allait du bronze à l'Antiquité
classique en 48 secondes, sans fer. Désormais :

- la voie de l'écriture passe par les poids et mesures puis les lois : bronze → écriture → poids et mesures → lois
  écrites → alphabet ; chaque savoir garde un seul parent ;
- l'alphabet, qui ouvre l'Antiquité classique, attend d'avoir réduit du fer : l'âge du fer ne se saute plus ;
- le fer demande un soufflet et un premier bronze fondu (`decouverte_aussi`, Axel, 26/12) : bronze → soufflet → fer, et le bas fourneau se bâtit avec deux soufflets ;
- les marchands n'ont aucune offre avant le commerce (`sans_savoir.technologie`). Une offre d'argent sans condition
  cachait la rencontre : le commerce de l'étain, donc la monnaie, ne pouvaient plus se découvrir.

Dessins faits par code, dans le style PixelLab : `outils/assets_age_bronze.py`. Test : `tests/test_age_bronze.gd`.
Images : `tests/capture_age_bronze.gd`. 

Deuxième partie (23/12) : la vie quotidienne de l'âge du bronze.

| Savoir | Parent | Il y a | Effet |
|---|---|---|---|
| Araire | irrigation | 4 800 ans (Kalibangan) | champs : 3 grains par case au lieu de 2, terre bêchée plus vite |
| Bains et égouts | briques | 4 600 ans (Mohenjo-Daro) | grand bain : santé, la tribu va mieux chaque jour |
| Pain au levain | araire | 4 500 ans (Gizeh) | four à pain (tâche Cuisine) : 2 farines + 1 bois → 3 pains |
| Disque du ciel | orfèvrerie | 3 600 ans (Nebra) | savoirs suivants 5 % moins chers |

Durée (joueur automatique qui vise l'alphabet, 23/12, savoirs jusqu'au bronze donnés au départ) : 11, 18, 20, 20, 22 et
28 minutes du bronze à l'alphabet sur six graines, sans mort. Le soufflet, obligatoire pour le fer, vient à l'idée dès
qu'il y a du cuir (« decouverte ») : tout objet fabriqué qu'exige un savoir obligatoire en porte une
(`tests/test_age_bronze.gd`).

## Commerce de l'étain

L'étain réel est rare et lointain ; le jeu le fait chercher dans les graviers des torrents de montagne, loin du départ (prospection à la batée, voir `docs/arbre-prehistoire.md`), et ajoute le commerce :

- **Caravanes de marchands** (3 dessins) placées par la graine, rares (`generation.json` « caravanes » : un
  morceau élu par territoire de 9 x 9, chance 0,7, à plus de 4 morceaux du départ). Elles n'existent qu'une
  fois le bronze maîtrisé (`visible_si`, générique : `scripts/objet_carte.gd`).
- Avant le savoir : on les aborde, personne ne sait échanger (`camp.sans_savoir`), ce qui éclaire le commerce.
- Pendant l'apprentissage et après : échanges (première offre que le stock permet) : 3 peaux + 1 pot → 2
  cassitérites ; 2 cuirs + 2 viandes séchées → 2 cassitérites ; 4 viandes séchées → 1 cuivre.
- **Prix au poids** (Axel, 23/12 : « Au début la monnaie sera de l'or de l'argent et du bronze », « Les prix seront
  fixés en poids ») : `data/commerce.json` donne la valeur de chaque chose en grammes d'argent (10 g d'or = 100 g
  d'argent = 5 kg de bronze) et les offres des marchands. La fenêtre montre ces métaux en grammes ou en kilos :
  on y choisit une marchandise, puis chaque prix dit ce qu'on donne, ce qu'on en a et ce qu'on reçoit
  (`scripts/fenetre_echange.gd`, Axel, 24/12 ; un prix battu par un autre est caché). Au
  bronze on paie en métal pesé ; les pièces viennent avec la monnaie. L'or et l'argent ne sont pas marqués sur la
  carte (rareté voulue par Axel) ; les marchands en vendent, au double de leur valeur, et ce troc fait découvrir
  l'orfèvrerie et la coupellation. Vérifier : `tests/test_commerce.gd`.
- **Comptoir** au camp (maîtrise) : les marchands viennent au camp, à un moins bon prix (3 peaux + 1 pot → 1
  cassitérite ; 2 cuirs + 3 viandes séchées → 1 cuivre). Il coûte une tablette d'argile : l'écriture sert aux
  contrats.

## Fer

Falaises d'hématite (`flanc_fer`, grès rouge à rognons gris acier) : communes (une par territoire de 10 x 10,
dès 4 morceaux du départ), stériles d'apparence tant que le bronze n'est pas maîtrisé. Bas fourneau : 3
hématites + 6 bois → 1 fer (la loupe). Hache de fer (abat en 0,18 du temps, rendement triple), pic de fer
(meilleur outil de mineur, teneur minimale 0,05).

## Trace du passage d'âge

Générique : un savoir peut déclarer `effets.place_objet` (objet, `pres_de`, écart). À la maîtrise, l'objet est
posé sur la carte près du bâtiment nommé (ou du feu, ou du héros), sur une place libre tirée de la graine, et
gardé dans la sauvegarde. Le bronze pose `scories_fondeur` (2 dessins) au pied du four de fondeur ; on peut
l'examiner.

## Dessins

PixelLab (`outils/pixellab/antiquite_pl.py`, 3 appels « pro » à plusieurs candidats, 170 générations) puis
`outils/assets_antiquite.py` : couleurs ramenées à la palette de l'âge + une famille PixelLab de 64 teintes
(`data/palettes/antiquite_pixellab.json`, aucune proche du feu), bâtiments trop grands réduits. Falaises
d'hématite et d'or (quartz veiné), icônes 20 x 20 et ressources au sol de la voile, du verre, de l'or et des pièces 20 x 20 dessinées en pixels dans le même outil. Le four de fondeur est redessiné.

## À venir (ordre réel)

Port, navire marchand et trière : faits le 24/12 (`docs/marine.md`). Ensuite, les âges intermédiaires.
L'habillage de l'interface change avec l'alphabet : cadre de marbre, terre cuite, méandre grec (étape « alphabet » de branches.json).
