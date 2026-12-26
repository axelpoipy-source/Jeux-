# L'ère moderne et le futur

Demande d'Axel (26/12) : l'époque contemporaine, le futur, jusqu'à la victoire (coloniser d'autres planètes). Il laisse avancer et jugera après. Livré en trois tranches ; chacune se joue seule.

L'âge s'ouvre par **l'électricité** (Edison, 1882), dont le seul parent est la **dynamo**, dernier savoir de l'époque industrielle (`docs/industriel.md`). Il attend son matériau : la **chalcopyrite**, le minerai de cuivre des grandes mines, rapportée par une expédition.

## Tranche 1 : la ville électrique

### Savoirs, dans l'ordre de l'arbre

| Savoir | Il y a | Vient de | Ce qu'il apporte |
|---|---|---|---|
| Électricité distribuée | 144 ans | dynamo | câble, centrale électrique, courant dans la ville, réverbères |
| Moteur à explosion | 140 ans | puits de pétrole | moteur, hangar à tracteurs (récoltes) |
| Aluminium | 140 ans | électricité | expédition « Terres rouges du sud » (bauxite), fonderie |
| Béton armé | 134 ans | acier Bessemer | béton armé, immeubles |
| Radio | 130 ans | électricité | maison de la radio (arrivées, chantiers, moral) |
| Aviation | 123 ans | moteur à explosion | aérodrome (expéditions une fois et demie plus rapides) |
| Engrais de synthèse | 113 ans | électricité | usine d'engrais (récoltes) |
| Antibiotiques | 98 ans | vaccination | laboratoire (protège des maladies, moral) |

### Bâtiments

Centrale électrique, fonderie d'aluminium, hangar à tracteurs, maison de la radio, aérodrome, usine d'engrais, laboratoire, immeuble (sept allures, on y entre).

### Objets

Chalcopyrite, bauxite, câble, béton armé, aluminium, moteur.

### L'électricité (`data/courant.json`, `scripts/courant.gd`)

- Une centrale brûle de la houille (8 par journée) ou, à défaut, du pétrole (4). Elle prend dans les matières de la cité puis dans la réserve de la tribu.
- Elle alimente 4 000 foyers. Les usines branchées se servent d'abord, les logements ensuite.
- Plus il y a d'habitants servis, plus la ville bâtit vite, produit et attire du monde. La part se lit en vue du ciel, à côté de l'ampoule.
- Sans courant, un bâtiment branché s'arrête : une ampoule barrée flotte au-dessus.
- La nuit, tout ce qui a le courant s'allume : fenêtres, verrières, réverbères le long des rues dessinées par le joueur. Les cheminées fument tant qu'on brûle quelque chose.

### Choix faits à la place d'Axel

- L'électricité est un service de la ville, sans fil ni câble à tirer maison par maison.
- Le minerai de cuivre et la bauxite viennent d'expéditions, pas de nouveaux filons : aucun monde déjà commencé n'est changé.
- Les immeubles (60 habitants) remplacent peu à peu les vieilles maisons, comme les maisons à colombages avant eux. La cité peut monter à 20 000 habitants.
- Les bruits de ces bâtiments sont muets pour l'instant : les sons passent par le fil qui les choisit.
- Les fenêtres du jeu gardent l'habillage de l'âge d'avant ; l'habillage moderne vient à part.

## Tranche 2 : l'atome, l'ordinateur et la Lune

### Savoirs, dans l'ordre de l'arbre

| Savoir | Il y a | Vient de | Ce qu'il apporte |
|---|---|---|---|
| Énergie nucléaire | 84 ans | électricité | centrale nucléaire (16 000 habitants) |
| Transistor | 79 ans | radio | usine de puces |
| Panneaux solaires | 72 ans | transistor | champ solaire (1 500 habitants, rien à brûler) |
| Satellite | 69 ans | aviation | centre spatial, modules, satellite météo (récoltes) |
| Marcher sur la Lune | 57 ans | satellite | mission Apollo, roches lunaires |
| Micro-ordinateur | 55 ans | transistor | centre de calcul (savoir), télescope spatial |
| Internet et la Toile | 35 ans | béton armé | constellation de satellites (arrivées, prix, savoir) |

Bâtiments : centrale nucléaire, usine de puces, champ solaire, centre spatial, centre de calcul. Objets : uranium (expédition « Roches jaunes du nord »), puce, module spatial, roche lunaire.

## Tranche 3 : le futur et la victoire

On entre dans le futur par la **fusée réutilisable**, qui attend son matériau : les **roches de la Lune**.

| Savoir | Quand | Vient de | Ce qu'il apporte |
|---|---|---|---|
| Fusée réutilisable | il y a 11 ans | marcher sur la Lune | la fusée revient se poser ; mine sur la Lune, robot sur Mars |
| Ferme en circuit fermé | dans 8 ans | engrais de synthèse | ferme verticale (récoltes), serres martiennes |
| Base sur la Lune | dans 10 ans | fusée réutilisable | base lunaire (400 habitants) |
| Tours-jardins | dans 14 ans | internet | tours-jardins (240 habitants), cité jusqu'à 60 000 |
| Base sur Mars | dans 20 ans | base sur la Lune | base martienne |
| Fusion nucléaire | dans 25 ans | énergie nucléaire | centrale à fusion (60 000 habitants), un soleil sur Mars |
| Moteur à fusion | dans 60 ans | micro-ordinateur | sonde vers Proxima |
| Terraformation | dans 120 ans | circuit fermé | verdir Mars |
| Vaisseau-colonie | dans 150 ans | base sur Mars | l'arche des étoiles |

Bâtiments : ferme verticale, centrale à fusion, tour-jardin (quatre allures, on y entre).

### L'espace (`data/espace.json`, `scripts/espace.gd`, `scripts/fenetre_espace.gd`)

- Le centre spatial ouvre le ciel : Terre, Lune, Mars, Proxima. On touche un astre, ses missions s'affichent avec leur prix, leur durée et ce qu'elles donnent. Le bouton « Espace » de la fenêtre des expéditions y mène aussi.
- Treize missions, deux vols à la fois. Le point de chaque fusée avance sur sa route.
- La fusée se tient sur son pas de tir et décolle sur la carte, flammes et nuage compris. À partir de la fusée réutilisable, la même revient se poser.
- Les colonies grandissent seules jusqu'à ce que leurs installations peuvent loger. Mars change de visage pendant qu'on la verdit.
- **Victoire** : 1 000 habitants sur Mars et 500 autour de Proxima. L'annonce ne vient qu'une fois et la partie continue.

### Choix faits à la place d'Axel

- La victoire demande deux mondes, Mars et une autre étoile, plutôt que la seule planète Mars.
- Les fiches du futur disent toujours ce qui est vrai aujourd'hui et ce qui reste un rêve.
- L'espace se joue depuis une fenêtre peinte : on ne marche pas sur Mars.
- La centrale à fusion consomme des roches lunaires (hélium 3), ce qui donne une raison de garder la mine de la Lune.
- Pas d'accident nucléaire ni d'arme atomique ; la fiche en parle.

## Vérifier

`tests/test_moderne.gd`, `tests/test_espace.gd` ; `tests/capture_moderne.gd` et `tests/capture_espace.gd` (dossier en argument). Dessins : `outils/assets_moderne.py`, `outils/assets_futur.py`, puis `outils/assets_espace.py` ; intérieurs : `outils/assets_interieurs.py`.
