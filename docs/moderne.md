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
- Les fenêtres du jeu gardent l'habillage de l'âge d'avant ; un habillage moderne viendra avec la tranche 2.

## Tranche 2 : l'atome, l'ordinateur et la Lune

Fission nucléaire (84 ans, uranium), transistor (79), panneaux solaires (72), satellite (69), alunissage (57), micro-ordinateur (55), internet (35). Habillage moderne des fenêtres, de l'arbre et de l'atelier, tenues de l'époque.

## Tranche 3 : le futur et la victoire

Fusée réutilisable (11 ans, entrée du futur), fusion, base lunaire, serre en circuit fermé, habitat en orbite, base martienne, terraformation, vaisseau-colonie. La victoire : des colonies vivantes sur d'autres planètes. La partie continue ensuite.

## Vérifier

`tests/test_moderne.gd`, `tests/capture_moderne.gd` (dossier en argument : jour, nuit, panne, expéditions, annonce). Dessins : `outils/assets_moderne.py`, intérieur : `outils/assets_interieurs.py`.
