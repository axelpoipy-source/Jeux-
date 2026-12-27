# Arbre technologique — Préhistoire

Les 16 technologies de la préhistoire et le pont vers l'Antiquité (voir CLAUDE.md §2). Rédigé par Claude à la demande d'Axel le 2026-12-17. Les données jouables vivent dans `data/technologies/prehistoire.json` au format de l'annexe B du plan ; ce document en est la référence de conception. Les coûts et durées sont des valeurs de départ, à recalibrer en phase 3.

## Règles communes

- **Depuis le 21/12 (décision d'Axel) : points de savoir.** Les règles ci-dessous (coût, temps du chercheur, objectifs qui bloquent) sont remplacées : un savoir dont le parent est maîtrisé apparaît comme un « ? » et s'achète avec des points de savoir gagnés en découvrant ; il est maîtrisé tout de suite. Coûts, durées et objectifs des tableaux restent comme plan d'origine (les objectifs deviennent des premiers essais proposés). Voir `docs/gdd.md`, « Arbre de technologie masqué ».
- **Cachée** : invisible, même son nom. **Éclairée** : un déclencheur concret du monde la révèle (silhouette et nom dans l'arbre). **En apprentissage** : le joueur paie le coût et un membre de la tribu s'y consacre ; les objectifs concrets s'affichent. **Maîtrisée** : tous les objectifs remplis ; la fiche de savoir s'ouvre et les effets s'appliquent.
- Une technologie ne peut passer en apprentissage que si son prérequis est maîtrisé. Elle peut être éclairée avant.
- Depuis le 20/12 (demande d'Axel) : un seul prérequis par technologie, son parent dans l'arbre, et plus de quota d'époque. Les données (`data/technologies/*.json`) font foi pour les parents ; les tableaux ci-dessous gardent le plan d'origine (voir `docs/gdd.md`, « Chronologie réelle »).
- `temps_chercheur` est en secondes de jeu à vitesse normale, pour un chercheur. En tranche 0 (un seul humain), l'étude avance en arrière-plan pendant que le joueur remplit les objectifs.
- Chaque maîtrise laisse une trace persistante dans le camp (monde réactif, CLAUDE.md §6).

## Vue d'ensemble

| # | id | Nom | Branche | Prérequis | Nomadisme | Tranche |
|---|---|---|---|---|---|---|
| 1 | `taille_silex` | Taille du silex | outils | aucun | | 0 |
| 2 | `maitrise_feu` | Maîtrise du feu | feu | taille_silex | | 0 |
| 3 | `emmanchement` | Emmanchement | outils | taille_silex | | 2 |
| 4 | `sagaie_propulseur` | Sagaie et propulseur | chasse | emmanchement | | 2 |
| 5 | `travail_peaux` | Travail des peaux | artisanat | taille_silex | | 2 |
| 6 | `aiguille_os` | Aiguille en os | artisanat | travail_peaux | | 2 |
| 7 | `fumage_sechage` | Fumage et séchage | alimentation | maitrise_feu | semi-nomade (1/2) | 2 |
| 8 | `abri_construit` | Abri construit | habitat | travail_peaux, emmanchement | semi-nomade (2/2) | 2 |
| 9 | `pigments_ocre` | Pigments et ocre | savoir | maitrise_feu | | 2 |
| 10 | `rites_funeraires` | Rites funéraires | savoir | pigments_ocre | | 2 |
| 11 | `arc` | Arc | chasse | sagaie_propulseur | | 2 |
| 12 | `vannerie` | Vannerie | artisanat | taille_silex | | 2 |
| 13 | `pierre_polie` | Pierre polie | outils | emmanchement | | 2 |
| 14 | `agriculture` | Agriculture | alimentation | vannerie, pierre_polie | sédentaire (1/2) | 2 |
| 15 | `elevage` | Élevage | alimentation | sagaie_propulseur, abri_construit | | 2 |
| 16 | `poterie` | Poterie | feu | maitrise_feu, vannerie | sédentaire (2/2), pont | 2 |

État des données au 18/12 (audit de cohérence) : cette vue d'ensemble est le plan d'origine. Les données comptent aujourd'hui 40 savoirs (sections Mines, Artisanat et Campement ci-dessous, plus abri de branches, pêche, peinture pariétale, vêtements légers, radeau, pirogue, pont). Écarts restants : `pigments_ocre` est couvert par `broyage_ocre` et `peinture_rupestre` ; `rites_funeraires` est dans `data/technologies/camp.json` (100 000 ans, Qafzeh et Skhul ; prérequis `broyage_ocre`, qui remplace `pigments_ocre` ; tumulus bâti au camp) ; `abri_construit` dépend de l'abri de branches et du travail des peaux (pas de l'emmanchement) ; l'arc dépend de l'emmanchement et des cordes (voir plus bas).

Le plan autorise à couper une technologie sur deux en cas de débordement de la phase 2. Ordre de coupe proposé, du moins au plus essentiel : arc, élevage, pierre polie, rites funéraires.

## Fiches technologiques

### 1. Taille du silex — `taille_silex`
- **Déclencheur** : ramasser un premier silex au sol.
- **Coût** : 1 silex, 30 s (le silex qu'on vient de ramasser : la toute première recherche se lance aussitôt, demande d'Axel du 18/12 sur un début plus rapide).
- **Objectifs** : produire un lot de 3 éclats tranchants.
- **Effets** : débloque l'éclat tranchant (outil), l'action « tailler » ; vitesse de dépeçage et de coupe accrue. Trace : éclats de débitage autour du camp.
- **Fiche de savoir** : la fracture conchoïdale du silex, roche à grain très fin sans plan de clivage.

### 2. Maîtrise du feu — `maitrise_feu`
- **Déclencheur** : allumer un premier feu de camp (événement `feu_allume`, recette « Allumer un feu » : 3 bois et 1 silex, disponible dès le départ).
- **Coût** : 10 bois, 60 s.
- **Objectifs** : allumer un feu ; cuisiner un repas.
- **Effets** : débloque le foyer et la cuisson ; la viande cuite nourrit davantage et rend moins malade. Trace : cercle de cendres persistant.
- **Fiche de savoir** : le triangle du feu et la percussion silex contre pyrite ; la cuisson rend les protéines et l'amidon plus digestes.

### 3. Emmanchement — `emmanchement`
- **Déclencheur** : posséder à la fois éclats tranchants et branches.
- **Coût** : 2 éclats, 3 branches, 1 résine, 60 s.
- **Objectifs** : fabriquer 2 outils emmanchés ; abattre un arbre avec.
- **Effets** : hache emmanchée (abattage deux fois plus rapide). Trace : souches nettement coupées.
- **Fiche de savoir** : les colles préhistoriques, résine et goudron de bouleau obtenu par chauffage sans air.

### 4. Sagaie et propulseur — `sagaie_propulseur`
- **Déclencheur** : rater la chasse d'un cerf (l'animal fuit hors de portée).
- **Coût** : 4 branches, 2 éclats, 90 s.
- **Objectifs** : abattre un cerf à distance.
- **Effets** : chasse à distance du gros gibier. Trace : râtelier de sagaies au camp.
- **Fiche de savoir** : le propulseur allonge le bras et augmente la vitesse du projectile par effet de levier.

### 5. Travail des peaux — `travail_peaux`
- **Déclencheur** : obtenir une première peau à la chasse.
- **Coût** : 2 peaux, 60 s.
- **Objectifs** : sécher une peau sur cadre ; produire 2 cuirs.
- **Effets** : cadre de séchage (objet interactif de l'annexe A), cuir. Trace : cadres à peau au camp.
- **Fiche de savoir** : le tannage par la fumée et les tanins végétaux stabilise le collagène.

### 6. Aiguille en os — `aiguille_os`
- **Déclencheur** : un membre de la tribu a froid (premier hiver).
- **Coût** : 2 os, 1 éclat, 60 s.
- **Objectifs** : coudre un vêtement.
- **Effets** : vêtements cousus, besoin de chaleur moins exigeant en hiver, santé accrue. Trace : vêtements visibles sur les personnages.
- **Fiche de savoir** : le chas de l'aiguille et l'ajustement des vêtements, condition de la vie en climat glaciaire.

### 7. Fumage et séchage — `fumage_sechage`
- **Déclencheur** : de la viande se gâte dans les réserves.
- **Coût** : 5 bois, 3 viandes, 90 s.
- **Objectifs** : constituer un stock de 5 viandes conservées.
- **Effets** : la viande conservée se garde très longtemps (45 jours, contre 2,5 crue ; décision d'Axel du 24/12, tout aliment se dégrade) ; condition 1/2 du semi-nomadisme. Trace : claies de séchage.
- **Fiche de savoir** : retirer l'eau d'un aliment prive les bactéries et moisissures de ce dont elles ont besoin.

### 8. Abri construit — `abri_construit`
- **Déclencheur** : un membre tombe malade après une nuit de pluie.
- **Coût** : 10 bois, 4 cuirs, 120 s.
- **Objectifs** : construire un prototype de hutte.
- **Effets** : hutte (confort, santé) ; condition 2/2 du semi-nomadisme. Trace : huttes ; leur armature reste quand le camp est abandonné.
- **Fiche de savoir** : structure porteuse, couverture et isolation ; les huttes en os de mammouth de Mezhyrich.

### 9. Pigments et ocre — `pigments_ocre`
- **Déclencheur** : explorer une caverne.
- **Coût** : 3 ocres, 60 s.
- **Objectifs** : chauffer l'ocre jaune pour obtenir du rouge ; orner une paroi.
- **Effets** : peintures (bonheur) ; la caverne ornée devient un lieu de rassemblement. Trace : mains peintes sur la paroi.
- **Fiche de savoir** : les oxydes de fer ; chauffer la goethite jaune la transforme en hématite rouge.

### 10. Rites funéraires — `rites_funeraires`
- **Déclencheur** : premier décès dans la tribu.
- **Coût** : 2 ocres, 5 pierres, 60 s.
- **Objectifs** : creuser une tombe à l'ocre (ocre, pierres, os).
- **Effets** : tombe à l'ocre (on s'y recueille ; le tumulus vient bien plus tard, avec les mégalithes) ; le deuil pèse moins sur le bonheur. Trace : la tombe, permanente.
- **Fiche de savoir** : les premières sépultures et ce qu'elles disent de la pensée symbolique.

### 11. Arc — `arc`
- **Déclencheur** : apercevoir un oiseau qui s'envole hors de portée de la sagaie.
- **Coût** : 3 branches, 1 tendon, 120 s.
- **Objectifs** : abattre un petit gibier rapide (lapin ou oiseau).
- **Effets** : chasse du petit gibier à grande distance. Trace : cible d'entraînement.
- **Fiche de savoir** : l'arc stocke l'énergie élastique du bois et la rend à la flèche.

### 12. Vannerie — `vannerie`
- **Déclencheur** : cueillir des roseaux au bord de l'eau.
- **Coût** : 6 roseaux, 60 s.
- **Objectifs** : tresser 2 paniers.
- **Effets** : panier (capacité de cueillette doublée). Trace : paniers au camp.
- **Fiche de savoir** : le tressage, armature et trame ; les empreintes de vannerie de Pavlov.

### 13. Pierre polie — `pierre_polie`
- **Déclencheur** : une hache taillée se brise.
- **Coût** : 2 pierres dures, 1 grès, 120 s.
- **Objectifs** : polir une hache ; défricher 3 arbres.
- **Effets** : hache polie (abattage rapide, ne se brise plus), défrichement possible, meule. Trace : polissoir au camp.
- **Fiche de savoir** : l'abrasion lente par le grès et l'eau rend le tranchant plus résistant aux chocs.

### 14. Agriculture — `agriculture`
- **Déclencheur** : des graines cueillies germent près du camp.
- **Coût** : 10 graines, 180 s.
- **Objectifs** : semer un champ ; réussir une récolte.
- **Effets** : terre bêchée à la houe puis semée, en zone libre (`data/champs.json`, rien ne pousse l'hiver) ; condition 1/2 de la sédentarisation. Trace : champ et sillons.
- **Fiche de savoir** : la domestication involontaire des céréales, dont on gardait les épis qui ne perdaient pas leurs grains.

### 15. Élevage — `elevage`
- **Déclencheur** : un jeune animal suit la tribu après une chasse.
- **Coût** : 5 nourritures, 4 bois, 180 s.
- **Objectifs** : apprivoiser une bête, la mener dans un enclos ; obtenir une naissance dans l'enclos.
- **Effets** : chèvres sauvages, sangliers et aurochs s'apprivoisent en leur donnant ce qu'ils aiment, puis suivent leur maître ; barrières tressées et portillon que le joueur trace lui-même (Axel, 24/12) ; chèvres, cochons et vaches y broutent, donnent du lait (`traite`), des petits, de la viande et des peaux. Règles : `data/elevage.json`.
- **Fiche de savoir** : la domestication sélectionne la docilité ; le chien d'abord, puis chèvre et mouton.

### 16. Poterie — `poterie`
- **Déclencheur** : un panier enduit d'argile oublié près du feu durcit.
- **Coût** : 5 argiles, 10 bois, 180 s.
- **Objectifs** : cuire un lot de 3 pots ; réussir une cuisson sans casse.
- **Effets** : pots (stockage de l'eau et des grains, cuisson bouillie) ; condition 2/2 de la sédentarisation ; four de potier ; étape 1 du pont. Trace : tessons et four.
- **Fiche de savoir** : au-delà d'environ 600 °C l'argile perd son eau de structure et devient céramique, de façon irréversible.

## Branche Mines (ajoutée le 17/12, demande d'Axel)

Trois technologies de plus, hors des 16 du plan, pour le minage (voir `docs/gdd.md`, « Minage et outils ») :

| id | Nom | Prérequis | Date | Déclencheur | Objectifs | Effet |
|---|---|---|---|---|---|---|
| `broyage_ocre` | Broyage et lavage de l'ocre | taille_silex | 100 ka | perdre une veine d'ocre trop pauvre | laver 2 lots de gravats d'ocre | les veines d'ocre pauvres donnent des gravats à laver |
| `extraction_miniere` | Extraction minière | taille_silex | 43 ka | casser une roche | tailler un pic de pierre ; extraire 3 minerais | pic de pierre |
| `puits_silex` | Minières à silex | extraction_miniere | 6,5 ka | ramasser un bois de cerf tombé | tailler un pic en bois de cerf ; extraire 5 minerais | pic en bois de cerf |

La poterie (`data/technologies/minage.json`) et le filon de cuivre du pont sont en jeu depuis le 17/12 : le filon est un flanc de montagne (`flanc_cuivre`) dont le gisement de malachite porte `apparait_si` poterie maîtrisée. Depuis l'audit de cohérence du 18/12, la poterie exige aussi la vannerie, comme prévu dans la vue d'ensemble ; elle s'éclaire toujours en prenant de l'argile.

## Artisanat (ajouté le 17/12, demande d'Axel)

Données : `data/technologies/artisanat.json`. Les ids reprennent ceux de la vue d'ensemble quand ils existaient (emmanchement, sagaie_propulseur, fumage_sechage, arc, vannerie, pierre_polie).

| id | Nom | Branche | Date (ans) | Prérequis | Recettes ouvertes |
|---|---|---|---|---|---|
| `emmanchement` | Emmanchement | outils | 300 000 | taille_silex, maitrise_feu | colle de bouleau ou de pin, lance (débloque le gros gibier) |
| `cordes_fibres` | Cordes de fibres | vetements | 100 000 | maitrise_feu (23/12 : plus de bronze sans feu ; avant taille_silex) | cordelette |
| `parure` | Parure | art | 75 000 | cordes_fibres | collier |
| `arc` | Arc | chasse | 64 000 | emmanchement, cordes_fibres | arc, flèches (à part) |
| `art_mobilier` | Art mobilier | art | 40 000 | parure | flûte, statuette |
| `fumage_sechage` | Fumage et séchage | feu | 30 000 | maitrise_feu | viande séchée |
| `vannerie` | Vannerie | outils | 27 000 | cordes_fibres | panier, filet, hameçon |
| `sagaie_propulseur` | Sagaie et propulseur | chasse | 20 000 | emmanchement | propulseur |
| `moisson_sauvage` | Moisson des céréales sauvages | outils | 12 500 | vannerie, emmanchement | faucille |
| `pierre_polie` | Pierre polie | outils | 10 000 | emmanchement | hache polie |

Recettes rattachées à des savoirs existants : biface (taille du silex maîtrisée), épieu et torche (feu maîtrisé), racloir (travail des peaux), litière (abri de branches), lampe à graisse (peinture pariétale).

Contradiction signalée : la vue d'ensemble faisait dépendre l'arc de la sagaie et du propulseur. Or l'arc (indices vers 64 ka) est plus ancien que le propulseur (vers 20 ka). La chronologie réelle l'emporte : l'arc dépend de l'emmanchement et des cordes.

## Pont vers l'Antiquité

1. **Poterie maîtrisée** (technologie clé de la préhistoire). Le four de potier atteint les hautes températures.
2. **Filon de cuivre trouvé en exploration** : un lieu d'exploration de montagne, placé par le seed à distance du camp de départ. Il n'apparaît qu'une fois la poterie maîtrisée, pour garder l'ordre des trois étapes. Le joueur doit y mener une expédition et rapporter de la malachite.
3. **Bronze maîtrisé** (technologie d'entrée de l'Antiquité). Éclairé par le retour de la malachite au camp. Objectifs : réduire le minerai dans le four ; couler un premier outil. Sa maîtrise déclenche la célébration du passage d'âge.

**Jouable depuis le 18/12 (vue de dessus).** Données : `data/technologies/antiquite.json`, `data/recettes/antiquite.json`, `data/ressources/antiquite.json`. Le chemin réel est plus long que les trois étapes et le jeu le suit :

| Étape | Ce que fait le joueur | Données |
|---|---|---|
| Poterie maîtrisée | la malachite apparaît dans le filon de cuivre (`flanc_cuivre`, loin du départ) | `apparait_si` poterie |
| Fonte du cuivre (7 000 ans) | four de fondeur bâti ; malachite + bois → cuivre | `data/objets/camp.json` |
| Étain | prospection des torrents de montagne (demande d'Axel du 20/12) : des bancs de graviers à cassitérite (`graviers_etain`) sur la berge d'une rivière en haute colline, au pied des massifs, loin du départ (6 morceaux au moins, un torrent par territoire de 14 x 14 morceaux). Ils paraissent ordinaires tant que la fonte du cuivre n'est pas maîtrisée ; la maîtrise dit où chercher (message et astuce « L'étain des torrents ») et fait venir l'idée de la batée (bois et éclats), qu'il faut tenir en main pour laver le gravier. Un banc lavé se reforme après les crues (trois jours). | `data/carte/generation.json` « filon_etain », `data/objets/minage.json`, recette `creuser_batee` |
| Bronze (5 300 ans, entrée de l'Antiquité) | éclairé par la cassitérite extraite ; s'apprend une fois la fonte du cuivre maîtrisée (son seul parent) ; objectifs : allier cuivre et étain au four, couler une hache dans un moule d'argile | `bronze_allie`, `hache_bronze_coulee` |
| Passage d'âge | bandeau de célébration ; toute l'interface passe au métal et au tissu | `branches.json` « entree_id », « celebration », « interface.textures » |

Contradiction signalée : ce document fait éclairer le bronze par le retour de la malachite. Le jeu a ajouté entre-temps la fonte du cuivre (éclairée par la malachite) ; le bronze à l'étain demande en plus de l'étain, que la chronologie réelle impose. Le bronze s'éclaire donc à la première cassitérite extraite. L'ancienne approximation « le bronze n'exige que le cuivre » (`docs/dette.md`) est levée.

Outils de bronze (bronze maîtrisé, coulés à l'atelier) : hache (abat 4 fois plus vite qu'à mains nues, rendement double), pic (meilleur outil de mineur, sépare les veines fines), faucille (moisson triple).

La suite (écriture, roue, irrigation, commerce de l'étain, fer) et la trace du passage d'âge sur la carte : `docs/antiquite.md`.

## Savoirs du campement (ajout du 18/12, demande d'Axel)

Chaque bâtiment du campement passe par l'arbre, à sa date réelle (`data/technologies/camp.json`, bâtiments dans `data/objets/camp.json`, recettes dans `data/recettes/camp.json`). Les bâtiments déjà liés à un savoir existant (tas de bois et foyer de pierres : maîtrise du feu ; cadre à tanner : travail des peaux ; aire de taille : taille du silex ; séchoir : fumage et séchage ; paroi peinte : peinture rupestre ; four de potier : poterie ; habitats existants) n'ont pas de savoir propre.

| id | Nom | Il y a | Prérequis | Éclairé par | Débloque |
|---|---|---|---|---|---|
| `rites_funeraires` | Rites funéraires (Qafzeh, Skhul) | 100 000 | broyage_ocre | premier décès | tombe à l'ocre (réconforte la tribu) |
| `hutte_herbes` | Hutte d'herbes (Ohalo II) | 23 000 | abri_branches, cordes_fibres | manque de logement | hutte d'herbes (3 places) |
| `fosse_stockage` | Fosse de réserve (Mezhyrich) | 15 000 | abri_branches | vivres gâtés | fosse de réserve |
| `hutte_mammouth` | Hutte en os de mammouth | 15 000 | abri_construit | gros gibier chassé | hutte en os (6 places, chaude) |
| `trou_eau` | Trou d'eau (Clovis) | 13 500 | maitrise_feu | feu de la tribu, eau lointaine | trou d'eau bordé de pierres (la tribu y boit) |
| `agriculture` | Agriculture (Croissant fertile) | 11 500 | moisson_sauvage | céréales cueillies | champ |
| `grenier` | Grenier (Dhra') | 11 300 | moisson_sauvage | vivres gâtés, céréales | grenier |
| `puits` | Puits (Mylouthkia) | 10 500 | agriculture | eau lointaine, maison bâtie | puits |
| `elevage` | Élevage (Zagros) | 10 500 | agriculture | gibier chassé | enclos |
| `nasse` | Nasse et barrage à poissons | 9 000 | vannerie, peche | poisson pêché | nasse, fumoir |
| `tissage` | Tissage (Nahal Hemar) | 9 000 | cordes_fibres, agriculture | cordelette tressée | métier à tisser |
| `fonte_cuivre` | Fonte du cuivre (Belovode) | 7 000 | poterie | malachite extraite | four de fondeur |
| `palissade` | Palissade | 7 000 | maison_torchis | maison bâtie | palissade |
| `megalithes` | Mégalithes (Carnac) | 6 500 | maison_torchis, pierre_polie | tribu de 6 | menhir |

Écart signalé : le tableau du début de ce document donne à l'agriculture les prérequis vannerie et pierre polie ; or la pierre polie (10 000 ans) est plus récente que les premiers champs (11 500 ans). Les données suivent l'ordre réel : agriculture après la moisson sauvage seulement. À trancher.

## Vêtements selon le climat (ajout du 18/12, demande d'Axel)

Trois paliers, chacun à sa date réelle, éclairés par ce que la tribu ressent (`data/besoins.json`, `climat`) :

| id | Nom | Il y a | Prérequis | Éclairé par | Débloque |
|---|---|---|---|---|---|
| `cape_fourrure` | Cape de fourrure (grotte des Contrebandiers, Maroc) | 120 000 | travail_peaux | froid ressenti | cape de fourrure (froid 1 : collines, hiver doux) |
| `vetements_legers` | Vêtements légers (fibres de lin de Dzudzuana) | 34 000 | travail_peaux | chaleur ressentie | tunique légère (chaleur 2 : désert) |
| `aiguille_os` | Aiguille en os (Denisova) | 45 000 | **cape_fourrure** | froid ressenti | vêtement chaud cousu (froid 2 : toundra, montagne, hiver) |
| `chien` | Le premier chien | 15 000 | sagaie_propulseur | prédateur effrayé | un loup nourri de viande, en main et sans courir, devient un chien : il avertit, garde, ralentit le gibier |

Écart avec la fiche 6 ci-dessus : l'aiguille en os demande désormais la cape de fourrure (on se couvre d'une peau avant de savoir coudre). Chacun enfile, parmi les vêtements du stock, celui qui le protège le mieux du climat du moment (`Etat.vetement_porte`) ; le héros et la tribu ont une feuille PixelLab par tenue (pagne, cape, fourrure cousue, tunique légère).
