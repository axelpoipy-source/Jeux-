# GDD — L'Aube des Âges

Source de vérité pour les mécaniques (voir CLAUDE.md §2). Rédigé par Claude à la demande d'Axel le 2026-12-17, à partir du CLAUDE.md et du plan de développement. Les valeurs chiffrées sont des valeurs de départ, à recalibrer en playtest (phase 3). Les exemples d'objets, d'animations et de structures JSON sont dans les annexes A et B de `docs/plan-developpement.md`.

## Vision et piliers

Guider une civilisation, d'un seul humain au bord d'une rivière jusqu'à la colonisation d'autres planètes. Trois piliers :

1. **Découvrir plutôt que choisir.** L'arbre est masqué : on ne voit une technologie qu'après qu'un événement concret du monde l'a éclairée, et on ne la maîtrise qu'en la pratiquant.
2. **Survivre, perdre, recommencer plus savant.** La colonie peut disparaître ; ce qu'on a compris survit sous forme de fragments de savoir.
3. **Un monde qui raconte.** Le camp et le paysage montrent l'état de la tribu sans lire un chiffre (critère de fin de la phase 2).

## Boucle de jeu

Temps réel avec pause (barre d'espace) et trois vitesses (×1, ×2, ×4). La boucle courte : **explorer → récolter → produire → découvrir → débloquer**, puis la boucle longue des âges.

### Contrôles (toucher d'abord : PC, Android, navigateur)
- **Toucher ou clic** : toucher un objet proche y envoie le personnage et déclenche l'action ; toucher le sol ne fait pas marcher (décision d'Axel du 18/12 : clavier sur PC, manette sur téléphone). Un objet ne se touche que sur son dessin. Boutons à l'écran (18 unités d'interface à la souris, 28 au doigt) : savoirs, fabriquer, manger, vitesse, menu.
- **Clavier (raccourcis PC)** : flèches ou Q/D pour marcher, Espace (ou E) pour agir et ramasser, C fabriquer, M manger, T savoirs, V vitesse, P pause, Échap menu, F5/F9 sauvegarde rapide. Les touches par défaut sont dans `data/controles.json` ; le joueur les change dans Menu > Commandes (enregistrées dans user://controles.json).
- Ouvrir un panneau met le jeu en pause (confort sur téléphone).
- Écrans plus larges que 16:9 : on montre plus de monde, sans déformer ni changer l'échelle entière.

### Temps
- Une journée dure 6 minutes à ×1 ; une saison dure 12 journées ; une année, 4 saisons (jours et saisons ralentis à la demande d'Axel, 17/12 ; réglages : `data/population.json` tribu.duree_jour_s, `data/saisons.json` duree_jours).
- Le temps se lit sur le cadran des saisons, en haut à gauche (demande d'Axel, 22/12) : quatre quartiers, une aiguille qui fait un tour par an sans à-coup, un petit soleil (une lune la nuit) qui fait le tour du cercle en une journée. Touché, il dit l'effet de la saison et dans combien de jours vient la suivante. Sa matière suit l'âge (os, bronze, fer, marbre, chêne). Son cercle est la journée : la part de la nuit y est bleu profond, le jour garde la matière de l'âge (Axel, 23/12). À sa droite, un petit calendrier donne le jour, le mois et l'année, qui défilent à l'aube (à la préhistoire, des signes peints en brun sur une dalle de pierre ; ensuite, gravés à la main sur la plaque de l'âge) : douze mois de 4 jours, trois par saison ; la partie commence le 1er juin de l'an 1.
- Nuit : visibilité réduite, froid, danger accru hors de portée du feu.

## Ressources

Ressources de la préhistoire : silex, bois, branches, résine, nourriture (baies, viande crue, viande cuite, viande conservée, graines), eau, peau, cuir, os, tendon, ocre, roseau, pierre, argile, malachite. Le camp a un stock commun ; le sac est limité en poids (voir « Poids du sac et réserves du camp »).

## Population et besoins

- **Départ** : un seul humain.
- **Rencontres** : en exploration, un humain isolé ou un petit groupe peut être rencontré (placé par le seed). Il rejoint la tribu si les besoins du camp sont satisfaits ; sinon il repart.
- **Naissances** : à partir de 2 adultes, si eau, nourriture et santé sont au vert : un enfant par couple tous les trois jours de jeu environ, et seulement avec un jour de vivres d'avance une fois au camp (22/12).
- **Âges de la vie** : enfant (ne travaille pas), adulte, ancien (travaille moins, accélère l'apprentissage). Espérance de vie de l'époque : environ 35 ans, avec forte variabilité ; une journée de jeu fait vieillir d'un an (choix d'Axel du 20/12 : environ 10 ans par heure de jeu, un enfant devient adulte en un peu plus d'une heure ; l'âge ne suit donc pas le calendrier des saisons, trop lent pour voir grandir une génération).
- **Besoins**, débloqués par paliers :
  1. Eau potable et nourriture (dès le départ) ; alimentation variée (bonus de santé si au moins 2 sources différentes par jour).
  2. Santé (blessures de chasse, maladie, froid).
  3. Confort et bonheur (abri, vêtements, art, rites), à partir de la phase 2.
  4. Sécurité et intelligence générale, aux âges suivants.
- Un besoin non satisfait se lit d'abord dans le monde (posture, teint, camp négligé), puis dans une barre.
- **Besoins de la tribu, comptés par jour** (demande d'Axel) : tant que le groupe est petit, l'interface montre la santé et les besoins vitaux d'une personne. Une fois la tribu constituée et sédentaire, elle montre l'état de la tribu et ses réserves en jours. Chaque aube, la tribu consomme sa ration (adulte 45, enfant 22 points de nourriture par journée de 6 minutes : une fois et demie ce qu'use le meneur seul, car on travaille au camp) sur le stock commun, en commençant par les aliments les moins nourrissants, et boit si l'eau est à portée du camp. Jour comblé : l'état remonte. Manque : l'état baisse en proportion. À zéro, une personne meurt chaque jour (les plus fragiles d'abord, enfants et anciens) jusqu'à ce que les réserves reviennent. Paramètres dans `data/population.json` (bloc `tribu`). Un trou d'eau (savoir ouvert dès la maîtrise du feu), puis le puits, donnent l'eau au camp même loin d'une rive ; chaque villageois va y boire de temps en temps, un à la fois, ou à la rive proche s'il n'y en a pas (`data/camp.json`, « boire_au_camp »).
- **Climat et vêtements** (demande d'Axel, en place) : chaque biome impose un besoin de chaleur ou de fraîcheur (désert, banquise, montagne). Les vêtements, débloqués par la recherche (travail des peaux, aiguille en os, puis tissages légers), protègent selon le climat : vêtements chauds pour le froid, légers et couvrants pour le désert.
  - **Emplacements** (demande d'Axel du 23/12) : dans la fenêtre du sac, le personnage porte une chose par partie du corps : épaules (cape), corps (vêtement chaud ou léger), cou (collier, torque), dos (panier) et tête. Toucher un vêtement l'enfile, toucher l'emplacement l'enlève. Les protections s'additionnent : la cape sur la fourrure arrête trois niveaux de froid. Une place vide se garnit seule ; ensuite c'est au joueur de se changer, une flèche dans le sac et une phrase le lui rappellent. Les villageois s'habillent seuls avec ce qu'il laisse. Le panier n'aide qu'au dos ou dans la barre.
  - **De quoi garnir chaque emplacement** (demande d'Axel du 24/12), chaque chose à sa date et avec un effet :
    - tête : bonnet de fourrure et chapeau tressé (préhistoire), bonnet de laine (bronze), chapka (fer), pétase (Antiquité classique), chaperon et lunettes (Moyen Âge ; les lunettes baissent un peu le prix des savoirs) ;
    - cou : gourde de peau (3 gorgées), de terre cuite (5), de cuir (8). Boire à la rivière, au trou d'eau ou au puits la remplit ; sa case au bout de la barre (ou X) fait boire. Seul, une gorgée désaltère ; en tribu, où la soif est commune, elle donne un pas plus vif pendant une minute. À la place, le collier ou le torque font monter un peu la vie de la tribu chaque jour ;
    - corps : tunique de laine, tunique à carreaux et pantalon, chiton, cotte ; épaules : manteau de laine, manteau drapé, manteau doublé de fourrure ; dos : hotte d'osier, qui porte plus que le panier.
    - Les étoffes se tissent dans la fenêtre du métier à tisser.
  - Chaque biome déclare un `climat` (désert : chaleur 2 ; collines : froid 1 ; banquise à venir : froid 3). Un niveau non couvert accélère la soif (chaleur) ou la faim (froid), réglages dans `data/besoins.json` (bloc `climat`). Au camp, une tribu exposée sans vêtements pour tous perd de l'état chaque jour.
  - Recherches : travail des peaux (éclairée par la première peau ; tanner au cadre à tanner → cuir ; le cadre, 4 bois et 2 peaux, se dresse même avant le feu de la tribu), puis aiguille en os (éclairée par le premier froid ; vêtement chaud = 2 cuirs + 1 os, protection froid 2) et vêtements légers (éclairée par la première chaleur ; vêtement léger = 1 cuir + 1 éclat, protection chaleur 2). Un vêtement par personne, distribués dans l'ordre de la tribu.

## Arbre de technologie masqué

- **Points de savoir** (décision d'Axel du 21/12 : « retire le temps d'apprentissage », plus de coût en ressources comme les 3 silex, « un système avec des points de savoir »). On les gagne en découvrant : la première fois qu'un évènement du monde survient (premier silex ramassé, premier arbre abattu, première argile, premier filon…), une recette trouvée, un nouveau venu dans la tribu. Refaire la même chose ne rapporte rien, et ce qu'on subit (nuit, blessure, deuil, froid) non plus : c'est la curiosité qui paie. Règles et barème : `data/technologies/branches.json`, « points_savoir ».
- **On suit le cours de l'arbre** (précision d'Axel, 21/12 : « je veux pas que le point soit utilisable n'importe où ») : un savoir n'est visible et achetable que quand son parent est maîtrisé ; il apparaît alors comme un « ? » dans l'arbre (état « éclairé »), avec son prix en points. Impossible d'acheter un savoir plus loin, ni d'un âge pas encore atteint.
- Trois états par technologie : cachée, éclairée (« ? », à découvrir), maîtrisée. L'ancien état « en apprentissage » n'existe plus : une sauvegarde qui en contient le rend en points de savoir.
- **Prix** : le champ « points » du savoir, sinon `prix_par_epoque` selon son époque (1 au Paléolithique inférieur, 2, 3, puis 5 au Néolithique et au bronze, 6 au fer, 11 à l'Antiquité classique, 17 au Moyen Âge, 22 à la Renaissance, 34 aux Temps modernes, 64 à la révolution industrielle, 68 à l'ère moderne, 130 au futur, avant les remises de l'écriture, de l'alphabet… qui se multiplient), plus 1 point tous les `croissance_par_savoirs` (3) savoirs déjà maîtrisés du même âge : chaque idée demande plus de recul que la précédente (Axel, 21/12 au soir : « les savoirs sont trop faciles à avoir », 15 savoirs en 2 minutes). Le compte repart à chaque âge. Fabriquer un objet la première fois rapporte le point de son geste, pas un second pour la recette (`par_recette` 0) ; cueillir et ramasser ne rapportent rien, sauf le premier silex et la première argile. L'écriture rend les savoirs suivants un quart moins chers (`modificateurs.prix_savoir`).
- **Passage d'âge** : un savoir `decouverte_requise` (fonte du cuivre, bronze, fer, argent, orfèvrerie, commerce de l'étain) attend en plus que son matériau soit trouvé (`eclairee_par` : malachite extraite, cassitérite lavée…) ; son « ? » montre l'icône de ce qu'il faut chercher et la fiche dit où (`a_trouver`, `a_trouver_ressource`). Un passage peut aussi attendre un geste (`decouverte_aussi`, tous requis) : le bronze demande d'avoir fondu du cuivre au four de fondeur (critique du 23/12 : on entrait dans l'âge sans four ni métal fondu).
- **Rythme des âges suivants** : un point de pratique vaut le rang de l'âge atteint (`pratique_points_par_age` : 1 à la préhistoire, 2 au bronze, 3 ensuite), car les premières fois s'y font rares et les savoirs coûtent plus (critique du 23/12 : 17 min 30 pour la géométrie).
- **Réserve de points** (23/12) : s'exercer ne rapporte plus rien quand les points en attente valent deux fois le « ? » le plus cher de l'arbre (`pratique_reserve`) ; les découvertes comptent toujours. Sans cela, les points entassés en cherchant le fer payaient d'un coup toute l'Antiquité et le Moyen Âge.
- **Idée** : l'évènement d'éclairement (`eclairee_par`) garde son rôle de message : quand il survient, l'idée vient (« ces tiges plient sans casser… ») et la bulle d'aide range la piste.
- Les objectifs d'apprentissage (`apprentissage.objectifs`) ne bloquent plus rien : ils restent dans les données comme « premiers essais » que le guide et le joueur automatique proposent après l'achat (`docs/dette.md`).
- **Maîtrise** : la fiche de savoir s'ouvre (la science réelle derrière la découverte) et reste consultable dans le livre des savoirs. Elle montre d'abord un résumé de deux ou trois phrases ; « Afficher plus » déroule l'histoire complète. Dans `data/fiches/*.md`, le résumé est la ligne « > » sous le titre (240 signes au plus, vérifié par `test_donnees`).
- Tout est décrit en JSON dans `data/technologies/` ; aucune technologie dans le code.

## De la tribu à la cité (23/12, demande d'Axel)
Trois étapes : un personnage seul (préhistoire) ; dès le bronze, une cité autonome qu'on bâtit depuis une vue d'en haut, en gardant son personnage ; au Moyen Âge, gouverner sans personnage (titres, héritiers, décrets, expéditions). Détail : `docs/gestion-cite.md`.

## Nomadisme

| Niveau | Débloqué par | Effet |
|---|---|---|
| Itinérant | départ | Le camp tient en ce que la tribu porte. Déplacer le camp est instantané mais tout ce qui ne se porte pas est perdu. |
| Semi-nomade | fumage et séchage + abri construit | Le camp peut avoir des structures ; il se démonte en une journée et se réinstalle ailleurs. |
| Sédentaire | agriculture + poterie | Structures permanentes, champs, stocks illimités ; déplacer le camp signifie en fonder un nouveau. |

Un camp abandonné laisse des traces persistantes (cendres, armatures de hutte, tessons).

## Passage d'âge en pont de trois étapes

Technologie clé de l'âge courant → matériau trouvé en exploration → technologie d'entrée de l'âge suivant. Préhistoire : poterie → filon de cuivre → bronze. Le matériau n'apparaît qu'après la première étape, ce qui garantit l'ordre. La maîtrise de la troisième étape déclenche une célébration et change la palette, l'interface et la banque de fonds.

## Exploration et monde latéral

> **En cours de remplacement (17/12, demande d'Axel) :** la vue de côté laisse place à une carte vue de dessus, voir « Carte vue de dessus » plus bas. Cette section décrit la version de côté, encore en ligne tant qu'Axel n'a pas validé le prototype.

- Un monde est un ruban horizontal de segments de fonds de 480 px, assemblés par le seed (CLAUDE.md §5). Tranche 0 : 20 segments, camp de départ au centre.
- Lieux clés placés par le seed : point d'eau près du départ (moins de 3 segments), gué, lieux d'exploration, rencontres, filon de cuivre (loin, à plus de 8 segments du départ).
- Le brouillard couvre ce qui n'a jamais été vu ; ce qui a été vu reste visible.
- **Faune** (demande d'Axel : une grande variété d'animaux selon le biome et l'altitude). Chaque espèce est un objet interactif déclaré dans `data/objets/` et placée par les règles de `data/peuplement/` (biome, type d'ancrage, altitude minimale ou maximale au-dessus du niveau de base). Préhistoire : plaines (lapin, cheval sauvage, aurochs, cerf, biche), forêts (sanglier, cerf, biche, lapin), désert (gazelle, lièvre du désert), hauteurs (bouquetin, marmotte). Une même famille a des races par biome (lapin gris des plaines, lièvre couleur sable du désert, marmotte des alpages).
- Tous les animaux craignent l'homme : alerte à distance, puis fuite. Les petits filent au terrier et s'y cachent un moment ; les grands détalent à l'opposé du chasseur puis se remettent à brouter plus loin. Le petit gibier se chasse dès la taille du silex ; le gros gibier rapide (cerf, cheval, aurochs, gazelle, bouquetin) demande la chasse à distance, ouverte par la sagaie et le propulseur.

## Monde réactif

Chaque événement et chaque technologie maîtrisée laisse une trace (prop ou tuile altérée, durée de vie, fondu). Saisons et cycle jour-nuit teintent les fonds (phase 2). Un seul système générique (CLAUDE.md §6).

## Mode créatif (23/12, demande d'Axel : « comme dans Minecraft »)

Au début d'une partie, on choisit « Survie » (le jeu décrit ici) ou « Créatif ». En créatif : toutes les ressources sans fin, tous les savoirs acquis, bâtiments posés finis d'un geste, arbres, rochers, bêtes et gens à placer, une gomme pour tout effacer ; ni faim, ni soif, ni fatigue, ni blessure, ni attaque. Le joueur règle l'heure, la saison, le ciel, son allure et l'époque. L'ordre de l'histoire ne vaut qu'en survie. Les deux modes ont chacun leur sauvegarde ; on passe de l'un à l'autre dans les Réglages.

## Survie et défaite roguelite

- **Plus d'eau ou plus de nourriture : la vie baisse** (demande d'Axel, 22/12). À zéro, la soif retire 1 de santé par seconde (100 s pour réagir), la faim 0,5 (200 s) ; les deux s'ajoutent. Tant que le manque dure, la santé ne remonte pas (ni repos, ni feu) ; boire ou manger arrête la chute aussitôt. Le cœur tressaute, l'icône de ce qui manque palpite au-dessus de la tête et une phrase au-dessus de la tête le dit. Au feu de la tribu, des réserves vides ou une eau trop loin font baisser l'état de la tribu à vue d'œil (40 ou 60 par journée), sans attendre l'aube ; le cœur reste affiché et dit alors la vie de la tribu. Trois avertissements se suivent au-dessus du personnage : pas assez à manger pour demain, plus rien, puis « l'un de vous mourra à l'aube » (`population.json`, `alertes`). Quand le personnage joué meurt, une fenêtre dit qui est mort, de quoi, et qui on joue maintenant ; un autre membre, une phrase. Réglages : `data/besoins.json` (`a_zero`), `data/population.json` (`perte_manque_jour`).
- Un membre meurt de soif, de faim, de blessure, de maladie ou de vieillesse.
- **Défaite** : le dernier membre meurt. La tentative s'arrête, le bilan s'affiche (durée, technologies maîtrisées, cause de la fin), puis une nouvelle tentative commence sur un nouveau seed (ou le même, au choix).

## Méta-progression : fragments de savoir

- Chaque technologie maîtrisée pendant une tentative laisse un fragment de savoir.
- Dans la tentative suivante, une technologie dont on a le fragment reprend un cran plus loin. Depuis les points de savoir (21/12), la piste retenue : chaque fragment donne des points de savoir de départ (`points_savoir.depart`). Pas encore codé.

## Sauvegarde

Décision (annexe C) : une sauvegarde contient le seed, l'état du camp (membres, stocks, structures, états des technologies, objets épuisés, traces, heure du monde) et, dans un fichier séparé qui survit aux défaites, les fragments de savoir. Le monde n'est jamais sauvegardé tel quel : il est regénéré depuis le seed puis les changements sont réappliqués. Sauvegarde automatique à chaque aube et à la fermeture.

## Événements aléatoires

Décision (annexe C) : pas d'événements aléatoires en tranche 0, pour que la boucle de découverte soit testée seule. En phase 2, des événements tirés par le seed (orage, migration de cerfs, prédateur, inondation), au plus un tous les 2 à 3 jours de jeu, peuvent éclairer des technologies. Ils sont décrits en JSON dans `data/evenements/`. Dans la cité (24/12), crues, incendies, maladies et hivers durs suivent ce rythme : `data/perils.json`, `docs/gestion-cite.md`.

## Victoire : colonisation planétaire

À l'ère futuriste, fonder une colonie autonome sur une autre planète. Le contenu de cette ère est conçu en phase 5.

## Décisions de phase 0 actées

Prises par Claude le 2026-12-17 sur délégation d'Axel (« tu fais tout ») :
- Titre : **L'Aube des Âges** est conservé.
- Événements aléatoires : absents de la tranche 0, présents en phase 2.
- Sauvegarde : seed + état du camp + fragments de savoir (proposition de l'annexe C validée).
- Méta-progression : règle provisoire ci-dessus, à clore en phase 3.
- Assets : fonds et décors générés puis ramenés à la palette ; personnages et interactifs retouchés à la main (voir direction artistique).
- Moteur : Godot 4.4.

## Jour et nuit (en place le 17/12)

- Une journée dure `tribu.duree_jour_s` (population.json) : aube, plein jour, crépuscule, nuit. La teinte de la scène, les étoiles et les lucioles au-dessus de l'eau suivent `data/ambiance/` ; la lumière du feu perce la nuit. Elle dure 6 minutes (demande d'Axel, 17/12 : 2 minutes passaient trop vite). La faim et la soif d'un membre baissent à la seconde, donc au même rythme réel ; la ration de la tribu est comptée par jour et a été triplée en conséquence ; le temps change environ toutes les 43 secondes (0,12 jour). Une saison dure 12 journées (transition de 2 jours), soit 72 minutes : demande d'Axel, 17/12 (les saisons passaient beaucoup trop vite).
- Les objets peuvent ne vivre que la nuit ou le jour (champ `periode`). La nuit sortent chauves-souris (vol en huit) et hiboux. Les événements `nuit_tombee` et `aube_levee` sont émis, pour de futures technologies et événements.

## Saisons (en place le 17/12)

- Quatre saisons de `duree_jours` journées chacune (data/saisons.json) ; une partie commence en été. Printemps : feuillages tendres ; été : chaleur +1, fruits ; automne : feuillages roux, noix ; hiver : neige sur les plantes et le sol, froid +1 partout (le désert est seulement tempéré).
- Les couleurs changent par échange de palette (shader `assets/shaders/saison.gdshader`) : aucun asset n'est redessiné, et les couleurs restent celles de la palette.
- Fruits et baies : été et automne ; noix : automne ; champignons : printemps et automne (champ `saisons_recolte`). Hors saison, la plante se montre sans ses fruits.

## Météo (en place le 17/12)

- Le temps change toutes les `periode_jours` journées (data/meteo.json) : clair, nuageux, pluie, orage, brouillard, neige. Le tirage dérive de la graine et du numéro de période, pondéré par la saison (neige seulement l'hiver, pas de pluie l'hiver, orages surtout l'été) : rien à sauvegarder.
- Le temps dépend du biome (demande d'Axel, 17/12) : chaque biome peut remplacer le temps tiré (`meteo_remplace` dans data/biomes). Au désert, ni pluie ni neige (nuageux ou clair à la place) ; en toundra et en montagne, la pluie et l'orage tombent en neige au printemps et en automne, mais l'été il y pleut (`meteo_remplace_saisons`, demande d'Axel, 23/12) ; seules les neiges éternelles des sommets gardent leur neige l'été ; en savane, la neige devient pluie. Le ciel et le message suivent le biome où se trouve le joueur ; le froid ressenti et l'usure du feu suivent le biome de chaque endroit ; les gouttes et flocons ne tombent qu'au-dessus des biomes qui ont ce temps.
- Pluie et neige : traits et flocons d'un pixel, jamais dans les zones chaudes ; froid +1 hors de ces zones ; un feu se consume deux à trois fois plus vite sous la pluie. Un foyer de pierre ne disparaît jamais (règle d'Axel, 22/12) : à bout de bois il s'éteint, ses pierres et ses cendres restent, et 2 bois le rallument à tout moment, sans kit (`fin_de_vie.eteint`). Éteint, il ne chauffe, n'éclaire, ne cuit ni n'éloigne plus rien. Le grand feu de la tribu et le foyer de cuisine, eux, ne s'éteignent pas.
- Orage : ciel sombre, éclairs ; la foudre peut frapper un arbre proche et y allumer un feu, que l'on peut entretenir (rarement, et jamais les trois premiers jours). C'est un second déclencheur de la maîtrise du feu (`foudre_tombee`).
- Brouillard : les collines lointaines et le plan principal s'effacent sur le ciel, le premier plan reste net (pas de voile tramé).

## Oiseaux et pêche (en place le 17/12)

- Oiseaux au sol (corbeau, perdrix, pigeon ramier, outarde, ganga, héron, chocard), selon le biome : ils picorent, sautillent et s'envolent loin de l'homme qui approche, disparaissent dans le ciel puis reviennent se poser en planant (`craintif.envol`). Rapaces (buse, vautour) qui tournoient haut. Tous sont des éléments de décor, actifs le jour.
- Poissons qui sautent dans la rivière. Technologie « Pêche au harpon » (éclairée en buvant) : tailler un harpon, pêcher deux poissons. Pêcher demande la technologie en apprentissage et un harpon en main (`requiert.outil`, non consommé). Le poisson se grille au feu.

## Aide et astuces : un carnet qui se remplit en essayant (17/12, demandes d'Axel)

Pas de texte sur l'écran de jeu. La bulle en bas à gauche ouvre un carnet d'astuces rangé en rubriques (Survie, Récolte, Outils, Feu, Animaux, Climat, Savoirs). Ce n'est pas un journal : une astuce reste cachée tant que le joueur n'a pas essayé la chose. On n'apprend qu'il faut un outil tranchant qu'après avoir tenté d'abattre un arbre ; l'astuce des branches vient quand on en ramasse une. Déclencheurs : « echec:<action> », « fait:<action> », « signal:<événement> » (`data/astuces.json`). Les astuces découvertes restent d'une tentative à l'autre ; la bulle compte les nouvelles.

## Prédateurs et santé (en place le 17/12)

- Besoin « Santé » (barre rouge) : il remonte doucement et tombe sous les morsures ; à zéro, le membre meurt. En tribu, une morsure entame l'état de la tribu.
- Loup (plaines, collines, forêts), ours des cavernes (forêts), lion des cavernes (plaines), hyène (désert). Ils repèrent l'homme de plus loin la nuit, le traquent et le mordent. Le feu les tient à distance ; toucher le prédateur, arme en main, engage le combat (« Chasse et combat naturels ») ; sans arme, on crie et on agite les bras : il recule. Aucun ne rôde à moins de 720 px du camp de départ.
- **Tanières d'ours** (demandes d'Axel, 22/12, puis 23/12 : « la tanière de l'ours est forcément dans une grotte ») : chaque ours vit dans une vraie grotte où l'on entre, en forêt ou en montagne, rare, avec terre battue, empreintes, poils et os devant. En journée et tout l'hiver, on ne le voit pas dehors : il est couché dans sa salle, tout au fond. Le soir et la nuit, la salle est vide et il rôde devant l'entrée. On peut donc entrer pendant qu'il dort, ou profiter de son absence. Une phrase prévient devant la grotte, puis dans la salle ; trop près de lui, il se dresse, grogne deux secondes et demie, puis charge qui reste, sans poursuivre qui recule, et se recouche. Torche en main, il ne se lève pas ; crier le fait fuir. Pour la trouver (le critique, 23/12 : trois mondes parcourus sans en voir) : chaque territoire de 4 x 4 morceaux qui a de la forêt ou de la montagne en porte presque toujours une ; des traces de pas en partent, et une phrase le dit quand on les croise ; l'astuce « L'ours et sa grotte » nomme les paysages. Les grottes sans signe devant n'ont jamais d'ours, celle du départ non plus. Réglages : `data/carte/generation.json` « tanieres », `comportement.taniere` de l'ours, rôle « tanniere » de `data/carte/grottes.json`.

## Arbre des savoirs en bulles (17/12, demande d'Axel)

- L'écran des savoirs montre un arbre en branches : une bulle par savoir, reliée à son premier prérequis, avec le pictogramme de sa branche (data/technologies/branches.json). Bulle qui pulse : savoir à découvrir (« ? » dont le parent est maîtrisé), avec sous son nom son prix en étincelles de savoir ; bulle pleine : maîtrisé. Le nombre de points à dépenser s'affiche en haut de l'arbre et dans le coin du bouton de l'arbre.
- Toucher une bulle ouvre son détail : l'idée, son prix en points, ce qu'il faut trouver d'abord pour un passage d'âge, le bouton « Apprendre » (grisé, il dit ce qui manque), puis la fiche de savoir une fois maîtrisé.

## Arrière-plan lointain selon le biome (17/12, revu à la demande d'Axel)

Le lointain n'apparaît plus en fondu : il est posé dans le paysage, à l'endroit de chaque biome, et défile avec le décor (couche à 0,2). En marchant vers un désert, on voit les dunes arriver à l'horizon. Entre deux biomes, une chaîne s'abaisse sous l'horizon pendant que l'autre se lève (silhouettes superposées, transition franche acceptée par Axel). Le sol change aussi franchement au milieu des segments de transition.

## Grottes et peinture pariétale (en place le 17/12)

- Une grotte au moins par monde, dans les escarpements des collines. Elle abrite : un niveau de froid en moins, ni pluie ni neige (`abri` dans la définition de l'objet).
- L'explorer éclaire la « Peinture pariétale » (branche Art et croyances, après la maîtrise du feu). On ramasse de l'ocre sur les affleurements ; peindre la paroi (2 ocre, 1 bois pour le charbon) laisse une peinture permanente sur la grotte.

## Onglets par âge (17/12, demande d'Axel)

- L'arbre est tout en longueur (demande d'Axel, 22/12 : « une progression ») : il descend d'un âge au suivant, d'un seul tenant. Au milieu, le tronc, c'est-à-dire la suite de savoirs qui mène au dernier passage d'âge ; les autres pendent de chaque côté sous celui dont ils découlent. À l'ouverture, la vue est là où en est le joueur. Clic ou doigt gardé appuyé : déplacer ; molette, boutons, + / - ou deux doigts : zoomer (crans : branches.json, « vue »). Un glissement n'ouvre jamais de fiche.
- Sous le nom de chaque savoir, appris ou à découvrir, l’arbre montre les images de ce qu’il débloque ; le survol et la fenêtre du savoir le disent en mots (objets, bâtiments, gestes, effets, cité), déduit des données (`scripts/debloque.gd`), et toucher une ligne ouvre sa page du livre. On dépense donc ses points en sachant pour quoi (demande d’Axel, 23/12, qui étend celle du 22/12) ; un savoir encore caché garde son mystère.
- L'arbre des savoirs a un onglet par âge, qui y mène la vue (Préhistoire, Antiquité, Moyen Âge, Temps modernes et industrie, Ère moderne, Futurisme ; data/technologies/branches.json, clé `ages`). Un âge pas encore atteint reste grisé et indique sa technologie d'entrée.

## Savane, marais, toundra (en place le 17/12)

- Savane : chaleur +1, herbes dorées, acacias, baobabs, kigelias, marulas et jujubiers ; gazelles, buffles, lions, hyènes, outardes et vautours.
- Marais : mares, laîches, roseaux, iris, cyprès chauves, aulnes et saules têtards, canneberges ; hérons, sangliers.
- Toundra : froid +2, mousses et lichens, plaques de neige, épicéas rabougris, mélèzes, saules rampants, airelles et camarines, blocs erratiques ; rennes, mammouths, loups, ours.
- Chaque biome s'ouvre depuis la prairie par une transition dessinée (lisière irrégulière). Les règles de peuplement de ces biomes ne piochent que les variantes du biome (`biomes_variantes`).

## Monde sans fin, continents et océans (17/12, demande d'Axel)

- Le monde n'a pas de bord : c'est une suite de continents séparés par des océans, dans les deux sens. Le continent de départ (31 segments, camp au 16e) et ses deux voisins sont générés au lancement ; les suivants naissent quand la caméra ou un membre approche du bout du monde chargé (`continents.rayon_chargement_px`). Longueur des continents (16 à 34 segments) et largeur des océans (3 à 6 segments) sont tirées de la graine et du rang du continent : un continent est le même qu'on y arrive tôt ou tard.
- Chaque continent est bordé de côtes ; la mer a un niveau constant et un fond plat au large. Plage : oyats, coquillages, bois flotté, goélands, rochers à moules.
- Autour du camp de départ (3 segments de chaque côté), seulement plaines et gués ; aucune eau infranchissable à moins de 10 segments : on explore avant de savoir construire.
- La sauvegarde garde les continents explorés (rangs extrêmes), l'état de leurs objets et les ponts construits.

## L'eau et comment la franchir (17/12, demande d'Axel)

| Eau | Où | Franchissement |
|---|---|---|
| Gué | rivière peu profonde (`riviere_a`) | à pied |
| Mare | prairie à mare, marais | à pied |
| Rivière profonde | `fleuve_a` | pont de rondins (recherche, puis menu Bâtiments : on montre l'eau, il va seul d'une rive à l'autre ; 2 bois et 1 fibre par mètre) |
| Lac | `lac_a` | radeau dans le stock (recherche, puis recette : 6 bois, 1 cuir) |
| Mer et océan | entre les continents | pirogue dans le stock (recherche, puis recette près du feu : 10 bois, 2 éclats) ; le radeau ne tient pas la mer |

- Buter sur une eau qu'on ne sait pas franchir l'éclaire : « bord_riviere » éclaire le pont de rondins, « bord_lac » le radeau, « bord_mer » le radeau et la pirogue. Ces savoirs forment la branche « Eau et voyages ».
- **Pont à la mesure de l'eau** (demande d'Axel, 24/12 : « un bâtiment pont qui s'adapte à la longueur à traverser », tant de ressources par mètre). Sur la carte, le pont se choisit parmi les bâtiments : tenu au-dessus de l'eau, il se tend de lui-même entre les deux rives les plus proches, en ruisseau comme en grand fleuve, sur 30 m au plus, et affiche sa longueur et son prix. Le chantier se monte rondin après rondin, depuis notre rive, à mesure qu'on apporte de quoi ; il se déplace (sa longueur change, le surplus revient) et, fini, se déconstruit contre la moitié du bois. Le personnage et la tribu font seuls le détour par le pont quand l'eau barre la route, ou pour garder les pieds au sec si le détour est court. Réglages : `data/carte/generation.json` « pont » ; prix d'un mètre : la recette `construire_pont`.
- Chronologie réelle : radeau vers 50 000 ans (traversée vers l'Australie), pirogue vers 10 000 ans (pirogue de Pesse), pont de rondins vers 5 800 ans (Sweet Track). Le radeau demande la pêche, la pirogue le radeau et le feu.
- Sur un lac ou en mer, l'embarcation se dessine sous le personnage, qui flotte à la surface. Sur la carte vue de dessus (demande d'Axel du 18/12, « comme dans Don't Starve »), il faut aussi une pagaie au sac : elle se taille avec le savoir du radeau (2 bois, 1 éclat) ; sans elle, l'embarcation reste au bord et l'astuce « La pagaie » s'ouvre. Sur l'eau, le personnage rame à genoux près de l'avant du radeau, la pale plonge et fait gicler l'eau ; arrêté, il reste à genoux la pagaie en main. Les animaux ne traversent ni lacs, ni mer, ni rivières profondes (mais empruntent les ponts).
- Poissons par milieu : rivière, lac, marais, mer.

## Montagnes (17/12, demande d'Axel)

- Biome montagne : relief toujours au-dessus de la plaine (`elevation_px`), froid +2, sol de roche, neige au-dessus d'une altitude (`neige.altitude_min_px`), lisière de neige irrégulière. On y monte depuis les collines ou la toundra ; transitions franches acceptées.
- Cascades (on y boit) et sources chaudes (abri contre le froid, comme la grotte, aussi rares en toundra). Faune et oiseaux des hauteurs, grottes dans les escarpements.
- Au loin : chaînes enneigées, et sur certains continents un volcan fumant (chaque continent tire son fond lointain parmi ceux de son biome) ; au large, l'horizon de la mer.

## Commandes (17/12, demande d'Axel)

Espace (ou E) agit et ramasse ; P met en pause. Menu > Commandes liste chaque action avec sa touche : toucher la touche puis presser la nouvelle. Les choix du joueur sont gardés dans `user://controles.json` ; « Touches par défaut » les efface. Aucun texte ne flotte plus au-dessus des objets : l'objet visé brille, le bouton d'action apparaît, et ce qu'on peut en faire (ou ce qui manque) va une fois dans « Aide et astuces ».

## Écran (17/12)

Sur PC le jeu démarre en plein écran. La zone de jeu s'ajuste à l'écran : on prend le multiple entier qui donne une hauteur proche de 540 px (écran 1080p : ×2, 960×540), et la caméra montre le monde zoomé ×2 (270 unités de haut). Police sans lissage, rendue deux fois plus fine : texte net. Décision d'Axel (17/12) : pixels deux fois plus petits (base 960×540), assets redessinés avec plus de détail (fait : voir la direction artistique).

## Vent (17/12, demande d'Axel)

Sans vent, rien ne bouge. Par temps calme, des brises ponctuelles font plier herbes, buissons et arbres, qui reviennent en se balançant un peu. En tempête, le vent établi les tient penchés d'un seul côté, avec des rafales qui accentuent l'inclinaison. La plante plie depuis le pied (shader : déplacement proportionnel à la hauteur), la souplesse dépend de la catégorie (`data/meteo.json`, « vent »).

## Poissons (17/12, demande d'Axel)

Les poissons nagent sous la surface de chaque étendue d'eau, d'une rive à l'autre. Espèces selon le milieu : rivière (truite, saumon, brochet), marais (carpe, tanche, brochet), mer (bar, maquereau, dorade). Les gros poissons donnent deux rations. Réglages : `data/monde/generation.json`, « poissons ».

## Chronologie réelle (exigence d'Axel, 17/12)

Le jeu suit l'ordre réel de l'histoire humaine : on ne brûle pas les étapes. Chaque technologie porte `il_y_a_ans`, la date de sa première trace archéologique ; `tests/test_donnees.gd` refuse un prérequis plus récent que la technologie qu'il ouvre, ou d'un âge plus tardif.

**Un seul parent par savoir** (demande d'Axel, 20/12 : « il faut suivre l'arbre et débloquer celle d'avant pour la suivante ») : chaque technologie n'a qu'un prérequis, le savoir juste avant elle dans l'arbre. Il suffit de le maîtriser pour apprendre la suivante ; plus aucun quota de savoirs d'une époque n'est exigé (`part_requise` vaut 0 dans `data/technologies/branches.json`, « epoques » ; remettre une part le rétablirait). L'ordre réel est tenu par l'arbre lui-même : le parent est toujours plus ancien, choisi dans la même époque ou celle d'avant quand l'histoire le permet (le pont de rondins attend la pierre polie, la hache qui abat les troncs ; la poterie, la vannerie ; l'abri construit, la hutte d'herbes ; tout l'âge du bronze descend du bronze). L'éclairement garde les liens secondaires : l'irrigation n'apparaît qu'en voyant pousser des céréales cultivées, même si son seul parent est le bronze. Toute recette dépend d'un savoir, même allumer un feu (taille du silex) ou cuire (maîtrise du feu, dès l'apprentissage) ; `tests/test_epoques.gd` le vérifie.

**Allumer un feu** (demande d'Axel, 18/12) : on cueille l'amadou sur les souches de bouleau mort (forêt, collines boisées, toundra ; jamais en plaine depuis le 01/01/2027) ; 2 feuilles + 1 amadou font un allume-feu, 1 silex + 1 pyrite + 1 amadou un kit d'allumage qui ne s'use pas. Le feu (« foyer de feu ») coûte 3 bois + 1 allume-feu, kit au sac (`requiert.outil` d'une recette : outil exigé, non consommé ; son icône clignote à l'atelier s'il manque).

## Faune et besoins (17/12, retour d'Axel)

Faune clairsemée : chaque règle de peuplement a une « chance » de s'appliquer à un point d'ancrage. Effrayé, un animal sans terrier a une chance sur deux de fuir le long du chemin ; sinon il s'enfonce dans le décor (remonte vers l'arrière-plan, s'assombrit, passe derrière la végétation) et revient à sa place plus tard : on ne pousse plus devant soi un troupeau. Soif et faim baissent plus lentement (eau 0,18/s, nourriture 0,08/s ; journée de 120 s).

## Minage et outils (demande d'Axel, 17/12)

Dix roches à casser, d'aspect naturel et toutes différentes (contrôle anti-doublons dans `outils/generer_minage.py`) : quatre blocs (granite moucheté, dalle de grès litée, pilier de basalte en prismes, calcaire anguleux à cupules), trois craies (bloc, motte, éboulis) et trois flancs de montagne (granite, falaise de basalte, banc de grès). Chaque pierre a ses biomes et ses minerais possibles. Chaque roche tire de la graine du monde son gisement : stérile, ou veinée d'un minerai (ocre dans la pierre, rognons de silex dans la craie) avec une teneur. Une veine riche se voit nettement, une veine pauvre à peine, une roche stérile pas du tout. Chaque coup détache de la pierre et du minerai ; la roche s'entame en étapes visibles (3 pour un bloc, 4 pour un flanc), puis laisse des éboulis (bloc) ou un front de taille permanent (flanc).

Rendement selon l'outil (le meilleur outil équipé sert, `data/minage.json`) :

| Outil | Savoir | Pierre | Minerai | Teneur minimale séparée | Durée du coup |
|---|---|---|---|---|---|
| Mains nues | — | impossible | | | |
| Percuteur (2 silex) | Taille du silex | 45 % | 45 % | 50 % | × 1,6 |
| Pic de pierre | Extraction minière (43 ka) | 70 % | 70 % | 30 % | × 1,25 |
| Pic en bois de cerf | Minières à silex (6,5 ka) | 90 % | 90 % | 12 % | × 1 |

Une veine plus pauvre que ce que l'outil sait séparer part avec les gravats. La première perte éclaire « Broyage et lavage de l'ocre » (100 ka) : tant qu'il est en apprentissage ou maîtrisé, les veines d'ocre pauvres donnent des gravats d'ocre, que l'on broie et lave au bord de l'eau (3 gravats → 1 ocre). Le silex n'a pas de procédé : seul un meilleur outil récupère les petits rognons. Les bois de cerf tombés se ramassent en forêt et dans la toundra.

**Géologie en filons (demande d'Axel, 17/12).** Les minerais ne sont pas tirés roche par roche : la graine trace des filons, segment par segment (ce qui vaut aussi pour un monde sans fin). Chaque région de six segments reçoit, pour chaque minerai, un facteur de richesse : certaines zones sont riches en ocre, d'autres presque vides. Le long d'un filon, la teneur est maximale au cœur et décroît vers les bords, si bien que des roches voisines partagent le même filon. Une roche ne prend que les minerais que sa nature peut contenir : le silex dans la craie, l'ocre dans la pierre, la malachite dans les flancs de montagne. La rareté suit le réel, compressée pour rester jouable : le silex est très commun dans la craie, l'ocre est commune (le fer forme 5 % de la croûte terrestre), le cuivre est environ 20 fois plus rare que l'ocre dans le jeu (mille fois dans la croûte). Les veines restent discrètes à l'œil : un mince filet rouille, de petits rognons sombres, quelques taches vert-bleu.

**Pont vers le bronze.** L'argile se prend sur les berges et au marais ; elle éclaire la poterie (20 ka), dont l'apprentissage demande de cuire 3 pots au feu. Une fois la poterie maîtrisée, la malachite apparaît : dans un filon riche garanti loin du départ (plus de 8 segments), et rarement ailleurs. Avant, la roche paraît stérile. Le bronze (étape 3) reste à faire.

Ajouter une roche, un minerai, un outil ou un procédé ne demande que du JSON (`data/objets/minage.json`, `data/minage.json`, `data/recettes/minage.json`, `data/technologies/minage.json`).

## Sac à dos et barre d'inventaire (17/12, refait le 22/12, demandes d'Axel)
Le stock est rangé dans un sac à dos (icône en haut à droite, touche E), qui sautille quand il se remplit. Ouvert, il jaillit de son icône : panneau de peau ornementé, une case cousue par ressource, sans texte (le nom de la chose touchée s'affiche en tête).

En bas de l'écran, une barre de 8 cases : **la case choisie est ce que le personnage a en main**, dessiné dans sa main au repos, à la marche et à la course. On choisit à la molette, avec les touches 1 à 8, ou en touchant la case ; une case vide laisse les mains nues. Il n'y a plus d'emplacements « en main » et « à la ceinture » ni de bouton Manger.
- **Choisir ce qu'on ramasse** (demande d'Axel, 23/12) : le panier au-dessus de la main (touche R) ouvre « Que ramasser ? » : tout, ou une ou plusieurs ressources parmi celles qu'on connaît. Elles sont rangées dans les chapitres du livre (`data/livre.json`) ; la case d'une ligne coche le chapitre entier. La main et Espace, appuyés ou tenus, laissent alors le reste ; le bouton montre la ressource choisie. Toucher un objet le prend toujours. `scripts/tri_ramassage.gd`.
- **Se servir de ce qu'on tient** : toucher encore la case choisie, clic droit, ou touche F. Un vivre se mange (rien n'est gâché si on n'en a pas besoin) ; un outil travaille ce qui est à portée ; un matériau se pose sur la peau de l'atelier. Un vivre en main et rien à faire autour : Espace et le bouton d'action le mangent aussi.
- **Outils** : l'outil qui convient, s'il est en main, sert tout seul au geste (la hache quand on coupe un arbre). S'il est dans une autre case, elle clignote ; s'il est au fond du sac, le sac tremble. Le panier, porté au dos, sert dès qu'il est au sac. La torche et la lampe n'éclairent qu'en main.
- **Rangement** : un outil obtenu prend une case libre par la gauche, un vivre par la droite (trois sortes au plus). Barre pleine, un outil prend la place d'un moins bon du même geste, sinon d'un vivre. On glisse une chose du sac vers une case, d'une case à l'autre, ou de la barre vers le sac. Sac ouvert, Ctrl + clic (ou un appui long au doigt) envoie une chose dans une case libre de la barre, et le même geste sur la case la renvoie au sac ; barre pleine, rien n'est chassé et une petite phrase le dit.
- Un villageois qui travaille seul prend les outils de la barre du meneur. Données : `data/inventaire.json` (« barre »), `scripts/barre_inventaire.gd`, bloc `outil` des ressources (`gestes`, `rang`, `porte`).

Le bouton des bâtiments est dans la barre du haut, à côté de l'arbre des savoirs, toujours visible.

Chaque geste outillé exige SON outil, en main (retours d'Axel du 17/12 : un arbre abattu « avec un harpon », une pêche impossible harpon en main) : abattre → biface puis hache polie, chasser → biface, épieu, lance, arc, propulseur…, pêcher → harpon, filet, hameçon, miner → outils de `data/minage.json`. Liste dans `data/inventaire.json` (`gestes_outilles`) ; les outils et leurs effets sont dans `data/ressources/artisanat.json`. Les galets se ramassent à la main et donnent de la pierre (il en faut pour le biface). Au bord de l'eau, le bouton d'action vise d'abord ce qu'on peut faire (pêcher le poisson à portée) avant de boire (`priorite_action`). La chasse se joue en lancer : le héros prend son élan, la lance part de sa main et vole jusqu'à la bête (animation `lancer`, `outils/anim_lancer.py`).

## Annuler, déplacer, déconstruire (23/12, demande d'Axel)

« Il faut la possibilité d'annuler la construction et une option pour la déplacer », « avant qu'elle soit terminée pour le déplacement », « et une option de déconstruction pour les bâtiments construits ».

- **Un chantier** montre deux boutons autour de son « ? » quand on s'en approche (vu d'en haut, quand on le touche) : le déplacer, avec tout ce qui y est déjà bâti, ou l'annuler, et tout ce qui est déposé revient. Une amélioration ne se déplace pas : elle garde la place du bâtiment qu'elle remplace, et l'annuler rend celui-ci.
- **Un bâtiment fini** ne se déplace pas : il se déconstruit, par la carte « Déconstruire » de la fenêtre Bâtiments, ou par « Retirer » vu d'en haut. La moitié des matières solides revient ; terre, feuilles, mortier et semences sont perdus (`data/camp.json`, « deconstruire »).
- Rien ne disparaît au premier toucher : une bulle montre ce qui sera rendu et demande confirmation. Le feu de la tribu et la dernière réserve restent, comme une réserve dont le contenu n'aurait plus de place ailleurs.

## Poids du sac et réserves du camp (21/12, demande d'Axel)

« Rajoute des zones de stockage au campement pour vider son sac et mets une limite de poids au sac. » « Chaque objet a son poids propre. Les feuilles, ça pèse rien. Un caillou, ça pèse un peu plus. »

- **Poids.** Chaque ressource a son poids réel, à peu près (une feuille 10 g, un silex 300 g, un caillou 800 g, une bûche 1 kg, une peau brute 2,5 kg, une meule 12 kg) ; baies, noix et grains se comptent par poignée. Seule entorse : radeau et pirogue (12 et 15 kg), allégés pour pouvoir se porter. Le nom d'une chose dans le sac donne son poids. Le meneur porte 40 kg, 55 avec un panier, et 10 de plus par adulte qui le suit tant que la tribu n'a pas de feu. Un savoir peut agrandir le tout (`capacite_sac`).
- **Sac plein.** La récolte qui ne tient pas est refusée : le sac tremble et ploie au-dessus de la tête. Un trait sous l'icône du sac montre ce qu'il pèse. Une fabrication faite au loin ne se perd jamais : elle surcharge le sac, et l'on marche au ralenti.
- **S'alléger au loin.** Dans le sac, toucher une chose puis le bouton « poser à terre » : elle reste dans un ballot noué, que l'on peut reprendre.
- **Jeter.** À côté, le tas de rebut (demande d'Axel, 23/12) : toucher une chose puis le rebut, ou l'y glisser, choisir combien, confirmer. Ce qui est jeté est perdu ; ce qu'on porte sur soi s'enlève d'abord.
- **Réserves.** Dès que la tribu allume son feu, une peau à provisions s'étale à côté (150 kg). On peut en ajouter (2 peaux, 2 bois), puis bâtir une remise à claies (350) ; la fosse (150) et le grenier (300) stockent aussi. Toutes les zones partagent une seule réserve ; leur dessin se remplit avec elle.
- **La viande crue rend malade** (demande d'Axel, 27/12) : pendant une minute et demie, la santé baisse au lieu de remonter, sans jamais tuer seule ; une tisane guérit. À l'aube, la tribu ne la mange qu'en dernier, et l'état de la tribu s'en ressent. De soi-même, on mange tout autre vivre avant. Réglages : `data/alimentation.json` « cru ».
- **Toute plante sert** (demande d'Axel, 27/12) : herbes, fleurs, buissons, plantes d'eau et du désert se cueillent et donnent des fibres ou de l'herbe, puis reviennent ailleurs ; la main ne les prend qu'après tout le reste (« a_defaut »).
- **La nourriture se dégrade** (demande d'Axel, 24/12), selon ce que c'est et selon où elle est rangée. Dans le sac : viande crue 2,5 jours, poisson cru 2, baies 3 à 4, viande cuite 5, fruits 6 à 12, grains 30, viande séchée 45, noix 60. À terre dans un ballot : 1,6 fois plus vite. Au camp, la remise use un peu moins vite, la fosse trois à quatre fois moins la viande, le poisson, les fruits et les légumes, le grenier cinq fois moins les grains et les noix, la jarre trois fois moins le sec. Chaque récolte vieillit pour elle-même et la plus vieille se mange d'abord ; ranger ou reprendre ne rajeunit rien. La case porte le temps qui reste (« 3 j », puis « 4 min » le dernier jour), du vert au rouge ; la fiche le dit en toutes lettres ; la page du livre dit comment mieux conserver chaque aliment (le ranger, le sécher, le fumer) et combien il tient alors. Réglages : `data/conservation.json` et `camp.conserve` des bâtiments.
- **Fenêtre de la réserve.** Le sac à gauche, la réserve à droite, une jauge chacun ; toucher déplace une chose, Ctrl ou l'appui long toute la pile ; le bouton du milieu vide le sac sauf les outils et les vêtements.
- **Au camp**, fabriquer, bâtir et manger se servent du sac puis de la réserve ; au loin, du sac seul. Les villageois ne touchent qu'à la réserve et y rangent leur récolte ; quand elle est pleine, ils ne rapportent plus que des vivres. Chaque soir la tribu mange d'abord dans la réserve.
- **Anciennes parties.** Un sac trop lourd se vide tout seul dans la première peau à provisions.
- Données : `data/inventaire.json` « portage » (limites, poids), `data/camp.json` « reserve », bloc `camp.stockage` d'un bâtiment (`data/objets/camp.json`).

## Guide du début de partie (20/12, demande d'Axel ; remplace les pages du 17/12)

« La Main des Anciens » (une main négative soufflée à l'ocre, comme sur les parois des grottes ornées) accompagne chaque nouvelle partie. Elle explique le jeu et le but petit à petit, au moment où le joueur en a besoin, et le mène pas à pas dans les premières technologies : faire quelques pas, ramasser du silex, apprendre la taille du silex dans l'arbre des savoirs, tailler des éclats, un biface, monter un kit d'allumage et un allume-feu, allumer un feu, apprendre la maîtrise du feu, rencontrer un autre humain, allumer le feu de la tribu, cuire un repas ; puis elle se tait et laisse la bulle « À chercher » prendre le relais.

- Une carte de cuir orné (l'habillage de l'âge), en haut au centre : la main du guide, l'icône de l'objectif, quelques mots et l'avancement (n/q). À chaque nouvelle étape, le guide parle quelques secondes sous l'objectif (le texte s'adapte au PC ou au téléphone). La carte ne prend pas le doigt : toucher le haut de l'écran fait marcher. Quand les objectifs d'un savoir sont faits mais qu'il mûrit encore, la carte le dit avec les secondes qui restent.
- Une flèche d'ocre flotte au-dessus de la chose à faire : l'objet de la carte le plus proche qui donne la ressource manquante, le bouton de l'arbre ou de l'atelier, l'eau. Hors de vue, elle se tient au bord de l'écran et pointe vers elle. Elle se déduit des données (pistes, recettes, coûts et objectifs des savoirs).
- Des rappels de survie s'ouvrent une fois par partie quand un besoin tombe (soif, faim, sommeil) et à la première nuit, puis se referment quand le besoin est comblé. Le plus vital passe devant (l'eau, puis la faim, puis le sommeil) et un besoin presque vide rouvre son rappel, même déjà montré.
- Une étape « indispensable » (kit d'allumage, allume-feu, feu, feu de la tribu, savoirs de la branche) n'est jamais sautée tant qu'elle n'est pas faite, même si une étape suivante l'est déjà.
- Le guide n'oblige à rien (aucun objectif imposé hormis passer d'âge en âge) : une étape déjà faite est sautée, et la tuile « Guide » des Réglages l'éteint ou le rallume. Son avancement est gardé dans la sauvegarde.

Contenu : `data/tutoriel.json` (« guide » : étapes, rappels, conditions) ; code : `scripts/guide.gd` ; dessins : `outils/assets_guide.py` ; test : `tests/test_guide.gd`.

## Bâtiments où l'on entre (17/12, demande d'Axel)

- Un bâtiment est un objet du monde qui porte un bloc `batiment` (data/objets/batiments.json) : largeur, image d'intérieur, postes de travail et leur position, transparence de la façade. Système générique (`scripts/batiment.gd`) : les âges suivants ajoutent ateliers, forges, usines et leurs machines en données seulement.
- On entre en touchant le bâtiment (ou en marchant dedans) : la façade s'efface et laisse voir l'intérieur. Les postes (couche, foyer, établi, plus tard machines) sont des objets interactifs ordinaires qu'on ne peut utiliser que de l'intérieur ; on ne peut plus toucher le bâtiment lui-même tant qu'on y est. On sort en marchant vers l'extérieur.
- Un bâtiment est un abri (`abri`) : moins de froid, ni pluie ni neige à l'intérieur.
- Évolution de l'habitat, dans l'ordre réel (branche « Habitat ») : abri de branches (~400 000 ans, Terra Amata) → hutte en peaux sur armature (~18 000 ans, Mezhyrich ; elle se construit à la place de l'abri) → maison en torchis (~7 500 ans, maisons longues ; à la place de la hutte, demande de l'argile ramassée sur les berges).
- Postes : couche de feuilles puis de fourrures (repos, santé), foyer intérieur (sert de feu pour cuire et tanner), établi de taille dans la maison (3 éclats par silex, comme l'aire de taille).

## Boire (17/12, demande d'Axel)

- Pas de bassin ni d'objet visible : on touche l'eau elle-même au bord d'une rivière, d'un gué, d'une mare ou d'un lac (point invisible posé par le générateur à chaque rive, `boire` dans data/monde/generation.json), ou une cascade.
- La mer est salée : on ne peut pas la boire. Essayer débloque l'astuce « L'eau de mer ».

## Caméra (17/12, retour d'Axel)

La caméra ne colle plus au personnage : elle le rejoint en douceur (amorti exponentiel), regarde un peu devant lui quand il marche, et glisse vers un autre membre quand on change de sélection. Elle reste arrondie au pixel d'écran, pour garder le décor net. Réglages : `data/controles.json`, « camera ».

Zoom (17/12, demande d'Axel) : Ctrl + molette (la molette seule choisit la case de la barre d'inventaire depuis le 22/12), pincement à deux doigts, pincement du pavé tactile ou touches + et -. Niveaux `camera.zoom.niveaux` (2 = vue normale, 1 = deux fois plus de monde, 3 et 4 = gros plans). Seuls les niveaux qui gardent des pixels d'art entiers à l'écran sont proposés (sur une zone de jeu ×1, le 3 est sauté) ; un pincement zoome librement puis se cale sur le niveau le plus proche au relâché. En zoomant, le buste du personnage garde sa place à l'écran ; au zoom normal le cadrage est celui d'avant. Le ciel et les nuages gardent leur taille à l'écran, les montagnes lointaines rapetissent avec le reste.

## Intérieur des habitations (23/12, demande d'Axel)

« Les bâtiments comme l'abri je veux pouvoir rentrer à l'intérieur et construire comme si c'était ma maison. » On entre en touchant l'habitation ou en marchant dans sa porte. Six habitations ont leur pièce : l'abri de branches est exigu, la maison de briques la plus grande. On y pose lits, nattes, foyer, établi, table, siège, râtelier, panier, jarre et lampe, à l'endroit voulu : rien ne se chevauche, la porte reste libre et l'on peut toujours passer. Un meuble se déplace ou se reprend, et rend alors tout son coût. Dedans, ni pluie ni neige, moins de froid. Une habitation améliorée garde son contenu ; détruite, elle le laisse dans un ballot devant elle. Réglages : `data/carte/interieurs.json`.

Feu dans l'abri en branches (24/12, Axel : l'interdire non, prévenir une première fois, et si on le met, ça prend feu) : foyer et lampe portent une petite flamme dans la fenêtre « Chez soi » ; le premier toucher de la partie prévient, le suivant laisse poser. Quelques secondes après, les murs prennent ; on a le temps de sortir, sinon on est chassé dehors avec des brûlures. L'abri brûle, puis s'effondre en cendres : restent les pierres et les outils du râtelier. Les autres habitations ne craignent pas leur foyer, et rien ne brûle en mode créatif. Réglages : `interieurs.json` « feu », `data/flammes.json` « incendie_batiment ».

Râtelier (24/12, Axel : y stocker des outils) : le toucher ouvre sa fenêtre, six outils y pendent, visibles, sans peser dans le sac.

## Intérieur des grottes (21/12, demande d'Axel)

« Pouvoir rentrer dans les grottes avec une nouvelle carte et des galeries. » L'action sur une entrée de grotte fait passer dessous, par un court fondu au noir. Entrer est presque immédiat (Axel, 22/12) : on touche l'entrée ou on marche droit dans l'ouverture, sans geste ni attente ; les galeries se creusent et se chargent à l'approche. Chaque entrée mène à son propre réseau : une salle d'entrée, six à neuf salles reliées par des galeries sinueuses, une ou deux boucles et des culs-de-sac. Il est tiré de la graine du monde et de l'entrée : on retrouve toujours la même grotte, et ce qu'on y a pris, peint ou miné reste fait.

- **Le noir.** Il fait noir à toute heure. Les mains vides, on ne voit qu'à quelques pas ; la torche ou la lampe à graisse équipée éclaire loin (et aussi la nuit, dehors). La lumière du jour entre par la sortie et par les puits de jour, et baisse avec le soir. La sortie n'est pas un décor : une brèche ouverte dans la roche, pleine de clarté, qui s'étale sur le sol (Axel, 22/12) ; crème le jour, bleutée la nuit.
- **Les salles.** Sanctuaire aux parois peintes par d'autres avant nous, salle de l'ours (seulement dans une grotte habitée), lac souterrain où l'on boit, forêt de stalagmites et de colonnes, puits de jour, parfois un filon de cuivre. Silex, ocre et os dans les culs-de-sac ; chauves-souris qui s'envolent quand on approche.
- **Peindre.** Une paroi lisse reçoit la peinture pariétale de la tribu et la garde.
- **La carte.** Sous terre, le bouton de la carte montre la carte de la grotte, qui se dévoile galerie par galerie.
- **Abri.** Même fraîcheur toute l'année, ni pluie ni neige ; on n'y bâtit pas. On ressort en marchant jusqu'à la lumière.

Réglages : `data/carte/grottes.json` ; objets : `data/objets/grotte.json` ; vérification : `tests/test_interieur_grottes.gd`.

## Grottes dans les flancs de montagne (17/12, demande d'Axel)

L'entrée de grotte n'est plus un bloc posé sur le chemin : c'est un flanc de montagne dessiné en arrière-plan (« derriere » : derrière le décor, les plantes et les personnages), avec la bouche creusée au pied. On l'explore en passant devant. Les éléments immobiles trop proches de l'entrée sont écartés à la génération (« degagement_px »). Le pied s'enfonce sous le sol grâce à l'ancrage générique (« ancrage_sol »).

## Atelier et livre de recettes (17/12, demandes d'Axel)

Fabriquer ouvre l'atelier : une peau tendue par quatre piquets sur le sol en terre (la préhistoire n'a pas de tissu ; une natte, puis une toile, pourront la remplacer aux âges suivants), et le stock sur le côté. Le joueur pose des ressources sur la peau, où il veut : il glisse une ressource du stock et la lâche à l'endroit choisi (souris ou doigt), ou la touche pour en poser une, qui se range d'elle-même. Chaque pièce posée se redéplace librement ; la glisser sur le stock, ou la toucher, la reprend. Puis il combine. L'atelier occupe tout l'écran, quelle que soit sa taille : la terre se répète, la peau s'étire entre ses piquets. Chaque pièce posée est dessinée en grand, avec plusieurs aspects par ressource (`au_sol` dans `data/ressources`, dessins par `outils/atelier_art.py`). Rien ne quitte le stock avant une réussite.

Résultats d'une combinaison (`Partie.combiner`) : exactement le coût d'une recette dont le savoir est atteint → fabrication, et la recette est notée dans le livre ; bonne combinaison au mauvais endroit (cuire loin du feu) → notée, l'icône du lieu clignote, rien n'est consommé ; bonnes ressources en mauvaises quantités → « ? » ; sinon les tas tremblent et rien ne se passe. Une recette dont le savoir n'est pas atteint ne se trouve pas (ordre chronologique).

**Ce qui demande un bâtiment ou un feu se fait dans sa fenêtre** (demande d'Axel, 23/12), plus à l'atelier. Une recette qui déclare « pres_de » un objet du camp apparaît dans la fenêtre de cet objet : repas, pots, colle, épieu, viande séchée et pirogue au feu (feu de camp, feu de la tribu, foyer d'une hutte, foyer de pierres) ; outils de bronze au four de fondeur ; outils de fer et soc au bas fourneau. Le cuir ne vient que du cadre à tanner. Toucher un feu allumé ouvre sa fenêtre ; le bouton main (ou Espace) le nourrit directement, et un feu éteint se rallume d'abord. À l'atelier, poser ces ressources montre où aller. Les lieux de la nature (paroi de grotte, bord de l'eau) gardent l'atelier : `data/controles.json` « lieux », « atelier ».

La fabrication se fait sur la peau, sans fermer l'atelier : les ingrédients glissent les uns vers les autres, un petit nuage de terre, et le produit apparaît à leur place (posé sur la peau si c'est une ressource, qu'on peut aussitôt réutiliser ; sinon son icône y brille et l'ouvrage, feu, hutte ou pont, se construit dans le monde à côté du personnage). Le jeu étant en pause dans l'atelier, le résultat est immédiat (`Partie.combiner(sol, true)`) ; la durée de geste des recettes ne sert qu'hors atelier.

**Recettes pressenties et début rapide** (demande d'Axel, 18/12 : « au bout de 10 minutes max, on a déjà un campement »). Les gestes vitaux du début ne se devinent pas à l'aveugle : une recette qui porte un bloc `decouverte` s'inscrit d'elle-même dans le livre, avec une phrase dans la bulle, dès que son savoir est atteint, que ses `evenements` sont survenus et que le joueur a en main au moins une de chacune de ses `ressources` (`Etat.verifier_intuitions`). Seules les recettes du chemin vers le campement en ont un : éclat, biface, kit d'allumage, allume-feu, feu, feu de la tribu (après le premier feu et la première rencontre), et le lit de feuilles, faisable dès le départ (demande d'Axel du 18/12 : 4 feuilles, sans savoir préalable ; le savoir « Lit de feuilles » s'apprend en étendant le premier, sans point : `appris_par` dans la technologie). La toute première recherche, la taille du silex, ne coûte que le silex qu'on vient de ramasser. Toutes les autres se trouvent toujours en combinant librement sur la peau. Autour du point de départ, la graine pose de quoi faire ces premiers gestes (`data/carte/generation.json`, `depart.autour` : silex, galets, branches, souche à amadou, feuilles sèches), sur la terre ferme et rejoignables à pied ; le premier inconnu aussi est toujours posé du même côté de l'eau. Un joueur qui connaît le chemin allume le feu de la tribu en 2 à 3 minutes de jeu (`tests/test_debut_rapide.gd`).

Le livre de recettes a l'aspect d'un livre relié de cuir : une recette par page (ce qu'on obtient en grand, son nom, les ingrédients dessinés et leur nombre, le lieu), deux pages par double page, la feuille tourne autour de la reliure (coins, glissé du doigt, flèches du clavier). Le bouton d'une page pose ses ingrédients sur la peau. Le livre est sauvegardé et repart vide à chaque tentative. Test : `tests/test_recettes.gd`.

## Artisanat, outils et nouvelles ressources (17/12, demandes d'Axel)

Axel a validé 20 nouvelles recettes, chacune avec une utilité, même décorative, dans l'ordre réel de la préhistoire (`data/recettes/artisanat.json`, savoirs dans `data/technologies/artisanat.json`, tableau complet envoyé à Axel le 17/12).

- **Outils équipés** : le bloc `outil.effets.<geste>` d'une ressource donne un facteur de durée (le meilleur outil équipé l'emporte), un facteur de rendement sur la récolte (arrondi au-dessus) et des bonus (ressources en plus, cumulés). Seuls l'outil en main et le panier porté au dos comptent (`Etat.effet_outils`). Un objet qui demande un outil (« requiert.outil ») accepte aussi tout outil équipé qui sert au même geste : le filet ou l'hameçon remplacent le harpon.
- **Objets posés au camp** : litière d'herbes, flûte en os, statuette. On s'y repose, on y joue, on s'y recueille, et cela soigne.
- **Parure** : un collier offert à un inconnu le décide à rejoindre la tribu même quand le camp va mal (`population.json` « rencontre.cadeau »).
- **Nouvelles ressources** : feuilles (arbres feuillus abattus, tas de feuilles mortes), herbes (prairies, savane), fibres (joncs des berges, palmiers nains), écorce de bouleau (bouleaux abattus), résine (conifères entaillés, voir « Résine des pins »), graisse (gros gibier, sanglier, marmotte), sable (berges, désert), céréales sauvages. Leurs sources sont dans `data/objets/artisanat.json` et `data/peuplement/artisanat.json`.
- **Restes** : un objet épuisé qui reste en place peut donner encore quelque chose (bloc `epuisement.restes`). Le buisson dont on a cueilli les baies donne des branches (demande d'Axel).
- **Disparition et repousse** (demande d'Axel, 23/12) : ce qu'on ramasse ou cueille se prend en un geste et disparaît aussitôt, buissons compris (les branches viennent avec les baies) ; ce que le sac ne peut pas porter reste sur la plante. Une chose semblable revient quelques jours plus tard, jamais au même endroit : même paysage, même sol, à sa saison, hors de la vue des joueurs, loin des bâtiments et des terrains dégagés. Herbes, feuilles et baies : 1 à 2 jours ; silex et galets : 2 à 5 ; arbres : 8 à 14 (la vieille souche pourrit alors) ; rochers : 10 à 18. L'arbre fruitier reste, seuls ses fruits partent. Filons et flancs de montagne ne reviennent jamais. Réglages : `data/repousse.json`.
- **Abri** : il se dresse avec 6 bois et 4 feuilles (demande d'Axel).
- **Résine des pins** (demande d'Axel, 22/12) : sans bouleau autour, la colle était trop dure à obtenir. Dès que l'emmanchement est entrevu, le premier geste du meneur sur un pin, un sapin, un mélèze, un cèdre ou un épicéa, outil tranchant en main, l'entaille et donne 2 résines ; l'arbre reste debout. Le geste suivant l'abat. La sève revient en 5 minutes de jeu (`entaille.recharge_s`). La marque reste sur le tronc : bois clair quand elle est fraîche, perlée de résine quand on peut reprendre. Un symbole contre le tronc montre ce que donnera le prochain geste. 2 résines cuites près du feu font une colle, comme 2 écorces de bouleau. Bloc « entaille » des arbres (`outils/bibliotheque.py`), test `tests/test_resine.gd`.
- La lance (savoir Emmanchement, 300 000 ans) débloque la chasse du gros gibier (`chasse_distance`).

Dessins : icônes dans `outils/icones_ressources.py`, aspects sur la peau dans `outils/atelier_art.py`, objets du monde dans `outils/assets_artisanat.py`. Test : `tests/test_artisanat.gd`.

## Garder la tribu en forme, et rien d'inutile (24/12, remarques cochées par Axel après la longue partie)

- **L'état s'use chaque jour**, davantage quand la tribu est nombreuse, à proportion de son niveau (`data/population.json` « usure ») : comblée mais sans confort, elle se tient vers 85 % seule, 60 % à quatre, 40 % à dix. L'usure seule ne tue personne ; elle réduit la marge quand un vrai manque arrive. Un jour où il manque quelque chose, seul le manque compte.
- **Ce qui la soigne chaque jour** : repas variés, monuments (paroi, tumulus, menhir, stèle, agora, cadran, horloge ; chaque sorte compte une fois), palissade fermée, bains, parures, et **maison meublée** : chaque sorte de meuble déclare son « confort », neuf points au plus pour toutes les maisons.
- **Des bâtiments qui se suivent** : une recette « ameliore » un bâtiment, sur place, quand il y en a un : trou d'eau en puits (on y boit pendant les travaux), séchoir en fumoir. Le foyer de pierres n'est plus proposé (`hors_menu`), la nasse non plus dès le bronze (`cachee_des`) ; ce qui est bâti reste.
- **Chaque outil a son emploi** : racloir pour tanner, hameçon pour les gros poissons (« gros »), filet pour les petits, lance de près et propulseur de loin, balance pour de meilleurs prix chez le marchand et les voisins. Le livre imprimé se vend cher ; le disque du ciel et le plan se posent chez soi.
- Pour la cité (ateliers, moulins, araire…) : `docs/gestion-cite.md`.

## Marche en tribu et feu de la tribu (17/12, demande d'Axel)

- Les membres recrutés en exploration marchent en file derrière celui que le joueur dirige (rang 0 juste derrière, les suivants espacés ; réglages dans `data/population.json` « suite »). Ils boivent seuls si l'eau est proche et mangent sur le stock quand la faim presse.
- Le **feu de la tribu** est un grand foyer cerclé de pierres (recette `allumer_feu_tribu` : bois et pierre, savoir « maîtrise du feu » en apprentissage, au moins 2 membres, un seul par tribu). Il ne s'éteint pas et sert de feu (cuire, tanner, tenir les bêtes à distance).
- Une fois allumé, il fixe le camp : les membres cessent de suivre et vivent autour, et les besoins de la tribu passent au bilan journalier sur le stock commun (événement `tribu.evenement_camp`). C'est le premier point fixe de la tribu, en avance sur le niveau « semi-nomade » du tableau Nomadisme : voir `docs/dette.md`.

## Carte vue de dessus (prototype du 17/12, demande d'Axel)

Axel a demandé de passer d'un ruban vu de côté à une carte en deux dimensions où l'on se déplace en haut, en bas, à gauche et à droite, dans l'esprit d'une vue 3/4 (sol vu d'au-dessus, arbres, rochers, bêtes et personnages debout, triés en profondeur). Le prototype vit sur sa propre branche et dans sa propre version de test ; la version de côté reste en ligne jusqu'à validation.

**Ce qui ne change pas.** Tout le contenu de `data/` (savoirs, recettes, ressources, objets, peuplement, besoins, saisons, astuces), l'interface (sac, atelier sur la peau, livre de recettes, arbre en bulles, aide et astuces), la survie, la graine, la chronologie réelle, l'absence d'objectif imposé hormis passer d'âge en âge.

**Le monde.** Une grille de cases de 16 unités (1 m) ; chaque sommet porte un terrain : eau profonde, eau, sable, berge, marais, steppe, herbe, sol de forêt, toundra, roche, neige (`data/carte/generation.json`). Les terrains viennent de bruits FastNoiseLite tirés de la graine :
- l'altitude dessine continents, mers, collines, montagnes et neiges éternelles ;
- la température (plus froide en altitude) et l'humidité choisissent le biome : toundra, désert, savane, marais, forêt, plaine ;
- les rivières suivent les lignes où un bruit s'annule, les lacs les creux d'un autre ;
- une petite perturbation mêle les biomes voisins près de leur frontière : la transition est progressive, par plaques de plus en plus nombreuses ;
- chaque terre qui touche l'eau devient berge (sable sur la côte et en pays sec, boue ailleurs).

La carte est générée par morceaux de 24 × 24 cases autour du personnage, dans n'importe quel ordre, et oubliée quand on s'éloigne ; ce qui a changé (arbre abattu, silex ramassé) est retenu objet par objet. Le monde est sans fin dans les quatre directions.

**Peuplement.** Les règles de `data/peuplement/` (biome, chance, grappe, objets pondérés, catégories de la bibliothèque) s'appliquent par zone de 8 × 8 cases ; « berge » ne vaut qu'au bord de l'eau, « crête » et « falaise » que sur les hauteurs. Depuis le monde de version 6 (Axel, 01/01/2027), forêt et prairie ne se mélangent plus : aucun arbre, souche ni bois mort en plaine ou sur une colline herbeuse, même au bord de l'eau ; aucune plante des champs en forêt (« milieux » de `generation.json`). On passe de l'une à l'autre par une lisière de buissons, et la forêt se resserre en son coeur. Le départ a toujours une forêt à portée. Les grands éléments (arbres, gros rochers) gardent de la place autour d'eux pour qu'on circule. Quelques objets attendent leur version vue de dessus et sont écartés (`peuplement.exclus`) : grottes, flancs de montagne, oiseaux en vol, poissons, cascade, source chaude.

**Se déplacer.** PC : ZQSD (ou WASD, ou les flèches), huit directions, Maj pour courir (demande d'Axel du 18/12). Téléphone : une manette virtuelle en bas à gauche (demande d'Axel du 18/12) ; plus on la pousse, plus le personnage va vite, et poussée jusqu'au bord il court ; l'autre pouce reste libre pour le bouton d'action en bas à droite. La manette n'apparaît que sur un écran tactile (réglages : `data/controles.json`, « joystick »). Toucher ou cliquer un objet proche (trois fois la portée du personnage) l'y envoie et déclenche l'action ; le sol, lui, ne répond pas (« deplacement_au_clic », coupé à la demande d'Axel). Lacs, grands fleuves et mer arrêtent la marche (radeau, pirogue et ponts viendront les franchir) ; seules les petites rivières se passent à gué, deux fois plus lentement (demande d'Axel du 18/12). Une rivière s'élargit en descendant vers la mer ; devenue fleuve, elle a un chenal profond au milieu. Marais, sable, roche et neige ralentissent. Un arbre ou un rocher bloque le passage par son pied ; un grand élément qui cache le personnage devient translucide, et un liseré clair cerne le personnage ; la nuit, une faible lueur de lune l'accompagne.

**Faune** (demande d'Axel du 18/12). Les espèces qui vivent en troupeau (aurochs, cheval, cerf, biche, renne, mammouth, buffle, gazelle, chèvre sauvage, sanglier : `comportement.troupeau` dans `data/objets/`) apparaissent en harde, se déplacent ensemble autour d'un centre qui dérive, attendent les traînards et fuient ensemble dès que l'une voit le personnage de trop près ; les autres (lapin, lièvre, marmotte) vivent seules, loin des autres bêtes de leur espèce. Chaque bête reste dans le biome où elle est née (en fuyant elle peut en sortir, puis elle y revient). Une bête n'apparaît que si son biome est assez grand autour d'elle (`data/carte/generation.json`, « faune ») : pas de harde dans un bosquet ni de bête sur un îlot de biome. Dans une harde, chaque bête garde autour d'elle un écart qui lui est propre, au repos comme en fuite : elles ne s'entassent pas (« faune.espace », `tests/test_troupeau.gd`).

**Chasse proportionnelle à la taille** (demande d'Axel du 21/12 : « tuer un mammouth avec un caillou n'est pas possible »). L'arme, le nombre de coups, le nombre de chasseurs, le danger et le butin suivent le poids de la bête (`data/chasse.json`, bloc `chasse` des bêtes, bloc `outil.chasse` des armes) :

| Taille | Bêtes | Arme minimale | Chasseurs | Viande |
|---|---|---|---|---|
| petit | lapin, lièvre, marmotte | biface | 1 | 1 |
| moyen | gazelle, chèvre sauvage, sanglier, biche | épieu | 1 | 2 à 3 |
| grand | renne, cerf, cheval | lance, arc ou propulseur | 1 | 4 à 6 |
| très grand | buffle, aurochs | lance, arc ou propulseur | 2 | 9 à 11 |
| colosse | mammouth | lance ou propulseur | 3 | 30 |

Une bête touchée détale avec sa harde, de plus en plus lente ; les plus grosses chargent parfois et blessent le chasseur. S'il manque du monde, le meneur appelle : les adultes de la tribu accourent et le suivent un moment, et chaque chasseur présent ajoute ses blessures aux siennes. Tout se lit en symboles au-dessus de la bête : l'arme à prendre, une silhouette par chasseur qu'il faut, la vigueur qui lui reste. Un villageois chargé de la chasse laisse les très grands et les colosses au meneur.

**Chasse et combat naturels** (Axel, 23/12 : « pas agréable et pas naturel »). Un toucher sur la bête mène toute la chasse, et bouger la manette reprend la main à tout instant. Le chasseur s'approche à pas lents, bondit, et le coup porte au moment où l'arme touche ; l'arc et le propulseur tirent de loin. Immobile ou lent, on s'approche davantage ; en courant, on est entendu de loin. La bête dresse la tête, sursaute, détale, s'essouffle, perd du sang ; on la suit sans rien toucher. Abattue, elle tombe sur le flanc et se dépèce sur place. Une grosse bête gratte le sol avant de charger tout droit : un pas de côté suffit. Loups, hyènes, lions et ours se tapissent avant de bondir, on peut les esquiver, les repousser, les faire fuir ou les abattre. Frappés, ils rendent aussitôt le coup et plus rien n'arrête leur élan : il faut s'écarter ; après une morsure ils reculent un instant, le moment de frapper. Bouton main appuyé ou tenu, un prédateur qui menace passe avant la cueillette, et rien ne se cueille tant qu'il est debout tout près, même s'il recule. Toucher une bête visible de loin suffit pour partir vers elle. Réglages : `data/chasse.json`.

**Flèches** (Axel, 23/12). L'arc et ses flèches sont deux objets. Elles se taillent à l'atelier (1 bois, 2 éclats, 1 fibres : 6 flèches), chaque tir en use une. Celle qui touche se reprend en dépeçant la bête (7 fois sur 10), celle qui manque se plante au-delà et se ramasse (3 fois sur 4, jamais dans l'eau) ; les autres sont brisées. La case de l'arc dit combien il en reste ; à zéro, l'image d'une flèche s'affiche au-dessus de la bête et une phrase le dit. Les chasseurs de la tribu prennent les leurs dans la réserve du camp. Réglages : `data/ressources/artisanat.json`, « arc », « munition ».

**Rencontres rares** (demande d'Axel du 18/12 : « il y avait très peu de monde à cette époque, il était difficile de croiser des semblables »). De petits groupes de nomades (2 à 4, adultes et parfois un enfant, vêtus de peaux) errent lentement sur la carte, sans s'attacher à un biome ; quand le personnage approche, ils s'arrêtent et le regardent. Aborder un adulte suit la règle de rencontre de `data/population.json` (tribu en assez bon état, ou une parure offerte) : il rejoint la tribu et marche derrière celui qu'on dirige jusqu'au feu de la tribu. Des campements abandonnés (foyer froid, abri de perches effondré, os de repas, ballot oublié) se fouillent une fois pour quelques restes (silex, os, peau, cordelette) puis restent sur la carte. Rareté réglée dans `data/carte/generation.json`, « rencontres » : un seul morceau par territoire (11 × 11 morceaux pour les nomades, 8 × 8 pour les campements) peut en recevoir un, avec une probabilité, et jamais près du départ. Sur 1,5 km de côté autour du départ on compte une vingtaine de groupes de nomades et une trentaine de campements.

**Troisième membre au cinquième jour** (demande d'Axel du 23/12). Quand le compteur passe au jour 5, une troisième personne paraît hors de l'écran, marche jusqu'au feu de la tribu (ou jusqu'au meneur s'il n'y en a pas) et la rejoint à coup sûr, même si la tribu va mal. Une seule fois par partie, et seulement si personne d'autre n'est déjà venu en troisième ; si le premier compagnon n'a pas encore été rencontré, elle vient le jour qui suit cette rencontre. Les nomades restent aussi rares ailleurs. Réglages : `data/camp.json` « rencontres.renfort ».

**Lieux et eau sur la carte** (18/12, pour que tous les savoirs restent atteignables). Poissons dans les rivières, lacs, marais et la mer (espèces par milieu, comme la vue de côté), à pêcher au harpon depuis la berge ou le gué. Grottes vues de dessus (butte rocheuse percée d'une bouche) dans les collines et la montagne : on les explore, on y peint la paroi. Buter sur un lac, la mer ou un grand fleuve éclaire radeau, pirogue ou pont ; le pont de rondins se jette au plus court d'une rive à l'autre d'un grand fleuve, le radeau navigue sur les lacs, la pirogue aussi en mer. Un seul filon riche de malachite par grand territoire, loin du départ, qui paraît stérile avant la poterie. Dans une petite rivière à gué, personnages et bêtes ont de l'eau jusqu'aux genoux (demande d'Axel).

**Boire.** Aucun point d'eau dessiné : on boit au bord de n'importe quelle eau douce (rivière, lac), en touchant l'eau ou avec le bouton d'action ; la mer est salée.

**Lumière.** Le cycle du jour teinte toute la carte (`data/ambiance`), le feu porte sa lumière : entière du soir au matin et sous terre, adoucie en plein jour, même sous la pluie, pour ne pas délaver l'herbe (`data/flammes.json` « plein_jour »).

**Sauvegarde.** Fichier séparé (`user://sauvegarde_carte.json`) : graine, état du camp, objets modifiés, objets posés, positions.

## Carte du monde qui se dévoile (21/12, demande d'Axel)

« Faut absolument une carte, qui se développe petit à petit. » Une peau où la tribu trace ce qu'elle a vu : au début, seul le pourtour du départ ; chaque pas du personnage choisi dévoile les cases à une quinzaine de cases autour de lui, avec un bord irrégulier tracé à l'encre (l'inconnu reste la peau nue). Le terrain, son relief et ses rives y sont peints au pixel fin. Les lieux remarquables vus de près (grottes, filons, campements abandonnés, graviers à étain) restent marqués de leur dessin en petit ; le feu de la tribu porte l'icône du camp, les huttes la leur ; chaque membre de la tribu y a son petit portrait rond (demande d'Axel, 23/12 : « au lieu d'avoir un petit point pour les villageois, un truc plus sympa »), le visage de son dessin avec sa tenue et ses teintes ; le personnage choisi est cerclé d'ocre rouge, un compagnon à plusieurs de la couleur de sa plume. Ceux qui sont ensemble se rangent côte à côte, trois visages puis « +4 » ; celui qui est loin se tient au bord, sa distance à côté.

- Ouverture : le bouton de la carte en haut à gauche, sous les jauges (la barre du haut à droite garde peu de boutons), ou la touche K. Fenêtre ornée de cuir, croix rouge, aucun texte hormis le titre.
- Glisser du doigt ou de la souris la parcourt ; molette, galets − / + ou touches + / − zooment ; le galet du milieu revient sur le personnage ; les flèches et ZQSD la font défiler.
- Carte détaillée (23/12, Axel : « il faut que la carte soit bien plus détaillée ») : monts et neiges, forêts de feuillus ou de sapins selon le froid, acacias, palmiers, dunes, roseaux, vagues… semés sur ce qui a été vu, toujours au même endroit. Trois tailles de dessin : plus on zoome, plus on voit de détails, jusqu'aux bâtiments du camp un par un. Les routes vues restent tracées (piste en pointillé, voie pavée en trait plein). L'or et l'argent n'y sont jamais marqués, même vus.
- Peinture : `assets/shaders/carte_monde.gdshader` ; symboles : `outils/carte_symboles.py` (planche et `data/carte/symboles.json`), semés selon `atlas.json` « semis ». Vérifier : `tests/capture_carte_monde.gd`.
- Tout est dans `data/carte/atlas.json` (rayon de vue, frange, teintes et symboles par terrain, lieux, places, zooms) ; la carte vue est gardée dans la sauvegarde (bits par morceau).
- Les autres systèmes posent leurs repères sans toucher à la carte : `atlas.marquer(cle, icone, position)` / `atlas.oublier(cle)` (villages, routes et marchands du monde vivant à venir).

**Repères du joueur** (23/12, demande d'Axel : « pouvoir mettre des points sur la carte et de les afficher à l'écran ou non »). Toucher la carte ouvre huit symboles (ici, important, eau, plantes, gibier, pierre, abri, danger) ; en choisir un pose le repère, dans le connu comme dans l'inconnu. Le premier galet sous la carte en pose un là où l'on se trouve. Toucher un repère le change de symbole, ouvre ou ferme son œil, ou le retire.

- Œil ouvert (au départ), le repère se montre aussi à l'écran de jeu : planté à sa place s'il est en vue, sinon rangé au bord de l'écran, une pointe vers lui et la distance en mètres, à vol d'oiseau (une case du monde fait un mètre). Le dernier galet sous la carte ferme ou rouvre l'œil de tous à la fois, sans oublier le choix de chacun.
- Il ne prend jamais le doigt, pâlit quand on y est, et reste sous le reste de l'interface. Sous terre et dehors ont chacun leurs repères.
- Le jeu n'en pose aucun lui-même : l'or et l'argent restent à trouver. Symboles et réglages : `data/carte/atlas.json` « epingles » ; gardés dans la sauvegarde avec la carte.

## Jouer à plusieurs (21/12, demande d'Axel)

- 2 à 4 joueurs dans le même monde et la même tribu, par un lien web, sur PC et téléphone. L'hôte ouvre « Jouer ensemble » dans les Réglages, touche « Inviter » et envoie le lien. L'ami l'ouvre : un écran « Rejoindre la partie de… », un seul bouton, puis l'état en direct (la première fois il y compose son personnage ; ni cinématique ni monde à soi à construire).
- L'ami attend tout seul : tant que l'hôte n'est pas là, le jeu réessaie et dit qui doit faire quoi. Une liaison coupée se rétablit d'elle-même, avec le même personnage. L'hôte dont la page a été fermée ou rechargée depuis moins d'une heure retrouve sa partie rouverte sous le même lien.
- Deux versions différentes : celui dont le jeu est le plus ancien reçoit un bouton « Recharger ».
- L'hôte qui ouvre ou recharge son propre lien retrouve sa partie, rouverte sous le même lien ; il n'est jamais invité chez lui. Ouverte dans deux onglets, la partie passe au dernier et l'autre le dit. Chaque attente a sa sortie.
- « Chercher autour » montre les parties ouvertes sur le même wifi, sans lien : l'hôte accepte ou refuse chaque demande.
- L'hôte fait vivre la partie et la sauvegarde. L'invité arrive comme nouveau membre de la tribu ; s'il revient, il retrouve son personnage. Quand il part, son personnage redevient un villageois.
- La sauvegarde de l'invité n'est jamais touchée : il retrouve son monde en quittant.
- À plusieurs, une fenêtre ouverte n'arrête plus le temps. La pause et la vitesse sont celles de l'hôte, pour tous.
- « Deux joueurs indépendants qui jouent ensemble » (Axel, 21/12) : chacun a son personnage, son sac, ses outils, ses vêtements et ses besoins, et fait tout comme en solo (ramasser, chasser, fabriquer, manger, bâtir, explorer les grottes). Le monde, le camp, ses réserves, la tribu et les savoirs (points compris) sont communs.
- Un personnage qui meurt laisse son sac au sol ; son joueur reprend un villageois, sinon un nouveau venu.
- Seul l'hôte règle le temps, la pause et la sauvegarde. Reste à faire : versions installées sans Internet.
- Réglages et messages : `data/ensemble.json`. Code : `scripts/ensemble.gd` (partie), `scripts/liaison.gd` (transport), `scripts/relais.gd` et `scripts/messager.gd` (services de mise en relation), `scripts/voisinage.gd` (même wifi).
