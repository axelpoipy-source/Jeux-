# Voisins, casernes et guerre

Demande d'Axel (24/12) : pouvoir traiter avec les autres cités et les autres villages, avoir des casernes et
faire la guerre. Tout se règle dans `data/diplomatie.json` ; rien ne commence avant que la cité existe (bronze).

## Ce que le joueur peut faire

- **Connaître ses voisins** : ceux qu'on a vus, ceux qu'une route relie, puis des messagers qui viennent d'eux-mêmes.
  Chacun a un nom, un blason, un gouvernement (ancien, chef, conseil, roi), un caractère, une humeur et une
  spécialité selon son pays. Ce sont les vrais établissements de la carte (`docs/monde-vivant.md`).
- **Bouton « Voisins »** dans la vue d'en haut (pastille quand l'un d'eux attend une réponse), ou toucher leur feu.
- **Traiter** : envoyer un cadeau, conclure un accord de commerce (savoir du commerce de l'étain : leur spécialité chaque
  jour), jurer une alliance (savoir « Traités » : leurs guerriers viennent en renfort), exiger un tribut, faire la paix.
  Un messager met le temps du chemin, un seul à la fois par voisin.
- **Répondre** : de temps en temps, un voisin offre, propose, demande de l'aide ou menace. Sans réponse, il se vexe.
- **Caserne** (savoir « Armée et casernes », après la lance de bronze) : trente places ; elle forme peu à peu les
  habitants désignés au métier de soldat. Ses gardes se voient à la porte.
- **Équipement** (Axel, 24/12) : on touche la caserne, ou « Armée » chez les Voisins. Chaque soldat a quatre places :
  arme, bouclier, tête, corps. Rien n'est donné : tout sort de l'entrepôt et y revient. Jusqu'à 8 soldats on les équipe
  un par un, jusqu'à 80 par escouades de 10, au-delà par bataillons de 50. Une consigne reste : ce qui manque est pris
  dès qu'il arrive, et les recrues la suivent. « Faire fabriquer » passe commande aux artisans de la cité.
  L'équipement fait la force (attaque, campagne, escorte) et se voit sur les soldats ; un archer n'a pas de bouclier.
  Battu, on perd les armes des morts ; vainqueur, on les ramasse.
- **Tenir son armée** (Axel, 25/12 : « qu'il y ait de la gestion de l'armée ») : la fenêtre Armée montre le moral, l'expérience,
  les rations de chaque jour et les blessés. Une armée qui a faim ou qui perd se décourage ; repos, victoires et festin la
  relèvent. Des exercices l'aguerrissent, contre plus de vivres. Les blessés guérissent en un jour et demi.
- **Commander la bataille sur la carte** (Axel, 25/12 : « le même style de jeu pour mes batailles que Age of Empires ») :
  devant la cité, chaque homme marche, vise et frappe sur la vraie carte. À la souris, on encadre ses hommes puis un
  clic droit les envoie, ou désigne l'ennemi ; au doigt, on touche une troupe puis l'endroit, et « Encadrer » entoure
  plusieurs troupes. La barre choisit toute une sorte, fait tenir, attaquer ou se replier, et donne la formation (ligne,
  mur de boucliers, ordre ouvert, coin). Frapper de dos ou de flanc blesse plus, une charge aussi, sauf sur une hampe
  qui attend ; les archers tirent de derrière. L'ennemi a un gros, une aile d'épées qui contourne et des pillards qui
  font le grand tour pour brûler champs et maisons. Une palissade fermée arrête tout : marche, coups, la plupart des
  flèches. Il faut abattre un mur ou une porte, qui ont leurs points de vie ; nos gens les relèvent après. Qui n'a plus de
  moral s'enfuit, puis revient. Sans aucun ordre, les nôtres défendent seuls. Réglages : `data/combat.json`.
- **Faire la guerre chez l'ennemi** (Axel, 25/12 : campement, sièges, escarmouches) : l'armée arrivée, on touche le
  cartouche pour la rejoindre et la commander devant leur vrai village. On pose son campement où l'on veut : ses hommes
  s'y reposent et y reprennent courage, et lui seul permet le siège. On les affame, on les somme de se rendre, ou on
  abat leur porte : tout a des points de vie (« ouvrages » de `data/combat.json`), on touche ce qu'on veut attaquer, et le
  campement charpente des béliers. La porte se fend, puis s'écroule (`scripts/ouvrages.gd`, `belier.gd`). Si l'on ne la rejoint pas, la bataille se joue seule, ou depuis sa fenêtre (`data/bataille.json`).
- **Brouillard de guerre** (Axel, 25 et 26/12) : on ne voit que ce que voient nos hommes, notre campement et nos feux, moins
  loin la nuit et sous la pluie. Le jamais vu est noir, le déjà vu reste pâle, l'ennemi hors de vue ne se montre, ne se
  compte ni ne se vise. Un rempart arrête le regard : derrière, tout est noir, aucun toit ne dépasse ; par une brèche, on
  ne voit que ce qu'elle découvre. Des éclaireurs font connaître le dehors des murs. Devant chez nous, la cité veille.
- **Journal des espions** (Axel, 26/12) : l'espion installé chez un voisin trouve peu à peu ses bâtiments, qui paraissent
  alors, pâles, dans le brouillard. Les hommes en armes qu'il compte ne se voient jamais sur la carte : ils sont notés,
  avec leur jour, dans le journal (fenêtre des voisins, fenêtre de l'espion, barre du siège). Le journal reste après lui.
- **Le terrain compte** (idée 1, Axel, 26/12), réglé dans `data/combat.json` « terrain ». Dans les bois, des hommes immobiles
  ne se voient plus ; ils attendent que l'ennemi soit tout près, et leur premier coup vaut une embuscade. Du haut d'une
  butte, on tire et l'on voit plus loin, et l'on frappe plus fort vers le bas. Dans l'eau d'un gué, on avance mal et on
  frappe mal. L'ennemi en profite aussi. L'en-tête compte les nôtres sur chaque terrain.
- **Le chef de guerre** (idée 2) se révèle quand la cité a cinq soldats. Il a un nom, un caractère (meneur, fougueux, rusé
  ou solide) et un étendard ; près de lui, on perd moins courage. Il ordonne un cri de guerre ou rappelle tout le monde à
  l'étendard. Il ne meurt pas : blessé, il se soigne deux jours, mais sa chute coûte du courage aux siens. Ses victoires
  le font monter en grade. L'ennemi a le sien. Il se tient devant la caserne et ne va jamais en escarmouche.
- **Ce que rapporte une victoire** (idée 3) : les armes de la moitié des ennemis tombés vont à l'entrepôt ; chez l'ennemi,
  on choisit en plus une récompense (leurs greniers, des guerriers, un armurier). L'armée rentre en triomphe, et le
  bouclier de chaque vaincu est pendu au trophée de la caserne, qui tient le moral plus haut.
- **Escarmouches** : 3 à 12 hommes vont brûler leurs champs, qui sont hors des murs, et filent avant la patrouille. Des
  guetteurs font leur ronde, leur regard se lit au sol ; « À pas de loup » et les arbres cachent, la jauge monte quand on
  est vu. « Mettre le feu » sort les torches, et le feu gagne peu à peu (« discretion » de `data/combat.json`). Un
  pays qui a faim tient moins longtemps un siège et perd des guerriers.
- **Espions** : le nôtre vit chez un voisin, déguisé en marchand. Il compte leurs guerriers, prévient 45 secondes plus tôt
  d'une attaque, brûle un grenier ou gagne une porte, au risque d'être pris.
- **Contre-espions** : un inconnu au capuchon rôde parfois en ville. On le touche pour l'arrêter, ou le guet le trouve ;
  laissé libre, il vole des vivres ou renseigne les siens. Pris, on le renvoie, on le rend contre rançon, ou on tente
  d'en faire un agent double, qui sert d'espion chez les siens et affaiblit leur prochaine attaque.
- **Campagnes** : piller (on rapporte des vivres et leur spécialité) ou soumettre (plus difficile ; ils paient chaque
  jour, et peuvent se révolter). La fenêtre dit les forces et les chances avant de partir, bélier et catapulte compris dès qu'on sait les charpenter. Les autres voisins jugent.
- **Mener une campagne** (Axel, 25/12 : « un système bien plus complexe et stratégique ») : avant de partir, des éclaireurs
  disent combien ils sont ; sans eux, le nombre reste flou, leur ligne se cache et l'armée peut tomber dans une
  embuscade. On choisit sa marche (de jour, de nuit pour surprendre, forcée pour aller vite), ses jours de vivres et ses
  alliés. Devant un rempart, l'armée attend un ordre : assaut, siège (la faim et la sape les usent, ils peuvent tenter une
  sortie ou se rendre), sommation, ou lever le camp. Sans ordre, elle donne l'assaut au bout d'une minute.
- **Négocier la paix** : trêve, paix simple, paix contre des vivres, réparations ou soumission. Plus on demande, moins ils
  acceptent ; leurs pertes, notre force et la faim les font céder. Las de la guerre, ils peuvent la demander eux-mêmes.
- **Être attaqué** : c'est un danger de la cité comme les autres (`data/perils.json` « attaque »), jamais en même temps
  qu'un autre, annoncé 75 secondes avant. Gestes : lever le peuple, appeler les alliés, payer. Une palissade renforce. Un voisin
  sans pont ni route vient quand même, à gué ou sur des radeaux, moins souvent et sans chars (27/12).
- **Barrer la rivière** (Axel, 27/12) : une rivière à gué laisse un rempart ouvert. La grille d'eau, une construction à
  part, se trace dans l'eau peu profonde entre deux bouts de rempart et s'y raccorde ; l'eau passe, personne d'autre.
  L'outil propose de lui-même les passages à barrer. Les villes voisines en ont aussi : on l'abat comme un rempart,
  un peu plus vite.

- **Coût et butin** (remarque 14 du rapport, validée par Axel le 24/12) : une caserne forme 6 soldats par jour ; une
  défaite qui en tue 18 se paie trois jours, et leurs armes. Une victoire rapporte des vivres, le meilleur métal qu'ils
  travaillent, des bêtes s'ils élèvent (vers un enclos fermé, sinon viande et peaux) et, une fois par voisin et par
  geste, des points de savoir. La fenêtre le montre avant le départ. Un pays pillé met six jours à se relever.

- **Défenses de la cité** (idée 5, 26/12) : fossé et pieux croisés (savoir après la palissade) se tracent du doigt, ou
  font d'eux-mêmes le tour d'une palissade en laissant un passage devant ses portes ; l'assaillant ralentit dans l'un,
  se blesse sur les autres, et préfère passer par le trou qu'on lui laisse. Les nôtres, à pied, ont leurs planches. Chevaux, cavaliers et chars
  n'y passent jamais, les nôtres non plus (Axel, 27/12) : ils font le tour ou s'arrêtent au bord. Les tours de
  guet (savoir après la caserne) tirent toutes seules, six au plus, voient plus loin et aident à trouver les espions.
- **Siège plus riche** (idée 7, 27/12) : au campement, on fabrique des **échelles** (deux par lot, quatre au plus) et, avec le
  savoir « Catapulte » (après la géométrie, il y a 2 425 ans), une **catapulte**. Une échelle : le bouton, puis un pan du rempart ;
  deux hommes la portent et la dressent, les autres montent un par un (ni chevaux, ni engins). Trois des leurs accourent pour la
  renverser, sauf si l'un des nôtres tient déjà le haut : on gagne à en dresser deux à la fois, loin l'une de l'autre, sous le
  couvert des archers. Une fois dedans, toucher la porte fait ôter sa barre, neuf fois plus vite que de la défoncer. La catapulte
  tire de très loin sur ce qu'on lui montre, par-dessus tout, et ne sait pas se défendre. Réglages : `data/combat.json`
  « echelles », « catapulte », « ouvrages » « barre » ; code : `combat.gd`, `echelle_de_siege.gd`, `belier.gd` (les deux engins).
- **Vétérans** (idée 6, 26/12) : un soldat qui revient d'une bataille gagne parfois un rang (aguerri, vétéran, vieille
  garde) : il vaut plus, tient mieux, et porte une plume, un cimier ou un grand panache. Les blessés gardent leur rang ;
  une unité à moitié faite de vétérans gagne un surnom ; restés au camp, ils accélèrent les exercices, qui comptent
  désormais aussi dans les batailles sur la carte. Un voisin déjà combattu a ses anciens.
- **Chars et cavaliers** (idée 4, 26/12) : bâtir une écurie, y atteler un char (deux chevaux) ou y dresser un cheval, apprivoisé ou élevé par les paysans de la cité (27/12),
  puis le donner à un soldat depuis la caserne, comme une arme (cinquième place : la monture ; un archer reste à pied).
  Les chars lancent quatre javelines puis chargent ; les cavaliers tombent vite sur archers et pillards. Une charge
  bouscule aussi les voisins ; des lances qui l'attendent la brisent et blessent la bête. Un bois les gêne
  plus que les hommes ; fossés et pieux les arrêtent tout à fait. Les voisins s'y mettent un jour et demi après nous.
- **Territoires** (idée 8, 27/12) : avec le savoir « Bornes », six terres autour de la cité (argilière, carrière, forêt, pâturage)
  se prennent en y envoyant de 2 à 12 soldats planter une borne. Elles rapportent chaque jour, à moitié sans garde, et
  les gardes rendent les routes plus sûres. Les voisins plantent les leurs, deux chacun au plus, et un voisin froid vient
  parfois déplacer une des nôtres : c'est annoncé au moins 100 secondes avant, le temps d'y porter du renfort. On prend une
  terre à un voisin en chassant sa garde, sur la carte, ou comme condition de paix. La carte du monde teinte ce que chacun
  tient ; toucher une terre ouvre sa page, « Aller voir » montre la nôtre d'en haut. Rien de tel en créatif.

## Garde-fous

- Une attaque vient seulement d'un voisin en guerre ou très hostile, après une trêve, et sa troupe est plafonnée
  selon la taille de la cité (`par_habitant`, `par_soldat`).
- Une défaite coûte des vivres, deux maisons au plus et de 0,5 à 2 % des habitants : une cité n'en meurt jamais.
- Les voisins restent à la mesure du joueur (`taille.plafond`).
- En mode créatif, personne n'attaque ni ne réclame.
- Tout hasard vient de la graine. À plusieurs, l'invité voit tout et ses ordres passent par l'hôte.

## Histoire

- Armée et casernes, il y a 4 300 ans : Sargon d'Akkad dit nourrir 5 400 hommes chaque jour, l'une des premières troupes permanentes.
- Fossés et enceintes, il y a 6 900 ans : les villages du Néolithique européen s'entourent de fossés et de palissades.
- Char de guerre, il y a 4 000 ans : les tombes de Sintachta, au sud de l'Oural. Cavalerie, il y a 2 900 ans : l'armée assyrienne.
- Bornes, il y a 4 575 ans : Mesilim, roi de Kish, dresse une stèle entre Umma et Lagash, qui se disputent une plaine et son eau.
- Traités, il y a 4 350 ans : l'accord entre Ebla et Abarsal, l'un des plus anciens traités écrits connus.

## Où c'est écrit

- `scripts/diplomatie.gd` : relations, envois, campagnes, attaques (état `Etat.cite["diplomatie"]`).
- `data/armee.json`, `scripts/armee.gd`, `scripts/fenetre_armee.gd` : l'équipement ; dessins `outils/assets_armes.py`. Rangs des anciens : « rangs », dessins `outils/assets_veterans.py`.
- `scripts/troupe.gd` : les soldats qu'on voit ; `scripts/combat.gd`, `sol_combat.gd`, `champ_de_bataille.gd` et `commandement.gd` : la bataille devant la cité, réglée par `data/combat.json` ; `scripts/fenetre_voisins.gd` : les fenêtres.
- `data/bataille.json`, `scripts/bataille.gd` (les règles, sans dessin, sur un simple dictionnaire), `scripts/fenetre_bataille.gd`, dessins `outils/assets_bataille.py` : la bataille qu'on dirige ; `troupe.gd` la montre aux mêmes places, `diplomatie.gd` la lance (`batailles`, `diriger`).
- `data/campagne.json`, `scripts/campagne.gd` (`diplomatie.guerre`), `scripts/fenetre_campagne.gd`, dessins `outils/assets_campagne.py` : éclaireurs, marches, vivres, siège, paix.
- `scripts/brouillard.gd` (qui voit quoi), `voile_de_guerre.gd` (la nappe) : réglages `data/combat.json` « brouillard ».
- `scripts/chef_de_guerre.gd`, `gloire.gd`, `fenetre_victoire.gd`, dessins `outils/assets_gloire.py` : le chef, le butin au choix, le triomphe, les trophées ; `sol_combat.gd` : bois, buttes, gués.
- `scripts/fosses.gd`, dessins `outils/assets_defenses.py` : fossés et pieux ; tours : `data/combat.json` « tours ».
- `scripts/monte.gd`, `data/montures.json`, dessins `outils/assets_cavalerie.py` : chars et cavaliers ; réglages `data/combat.json` « montures » et « types ».
- `scripts/theatre.gd`, `campement.gd`, dessins `outils/assets_campement.py` : la guerre chez l'ennemi, sur la carte ; réglages `data/combat.json`.
- `data/espionnage.json`, `scripts/espions.gd`, `intrus.gd`, `fenetre_espions.gd` : espions, guet, prisonnier.
- `data/territoires.json`, `scripts/territoires.gd` (règles), `bornes.gd` (le terrain), `fenetre_terres.gd`, dessins `outils/assets_territoires.py`, teinte de la carte `assets/shaders/territoires.gdshader`.
- `outils/assets_guerre.py` : caserne et boucliers portés.
- `outils/assets_voisins.py` (atelier `outils/icones_fines.py`) : tout l'intérieur des fenêtres des voisins et des caravanes, blasons, visages, icônes, socles, jauge. Le décor peint en tête de page vient de la cinématique (`data/diplomatie.json` « tableaux »).
- Vérifier : `tests/test_diplomatie.gd`, `tests/test_bataille.gd`, `tests/test_campagne.gd`, `tests/test_theatre.gd`, `tests/test_territoires.gd`, `tests/test_espions.gd`, `tests/capture_diplomatie.gd`.
