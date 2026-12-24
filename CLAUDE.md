# CLAUDE.md — L'Aube des Âges

Contexte et conventions pour Claude Code. À lire en entier avant toute modification du projet.

## 1. Le projet en bref

- Jeu de gestion 2D pixel art, carte vue de dessus (vue 3/4, façon Don't Starve ; décision d'Axel du 18/12, la vue de côté est retirée du jeu), où une civilisation évolue de la préhistoire à l'ère futuriste.
- Moteur : Godot 4. Cibles : PC (Steam, itch.io), Android (Play Store), export navigateur pour les démos. Objectif : un jeu commercialisable.
- Contrôles : tout se joue au pointeur (toucher ou souris : toucher un objet y envoie le personnage et déclenche l'action), le clavier est un raccourci sur PC. L'interface reste lisible sur un téléphone en paysage.
- Temps réel avec pause. Survie exigeante : la colonie peut être anéantie, défaite façon roguelite (repartir de zéro).
- Différenciateur : l'arbre de technologie est masqué. On gagne des points de savoir en découvrant (première fois qu'un évènement survient, recette trouvée, nouveau venu) et on les dépense sur le « ? » qui suit un savoir maîtrisé (décision d'Axel du 21/12 : plus de coût en ressources, d'objectifs bloquants ni de temps d'apprentissage). Trois états : cachée, éclairée (« ? »), maîtrisée. Un passage d'âge attend en plus son matériau trouvé. La maîtrise ouvre une fiche de savoir expliquant la science réelle derrière la découverte.
- Population : départ à un seul humain, tribu formée par rencontres en exploration puis naissances. Besoins : eau potable, alimentation variée, santé, puis confort, bonheur, sécurité, intelligence générale.
- Nomadisme en trois niveaux (itinérant, semi-nomade, sédentaire), débloqué par technologies ; la poterie est le pivot de la sédentarisation.
- Passage d'âge en pont de trois étapes : technologie clé de l'âge courant (ex. poterie) → matériau trouvé en exploration (ex. filon de cuivre) → technologie d'entrée de l'âge suivant maîtrisée (ex. bronze).
- Méta-progression : fragments de savoir ; les technologies maîtrisées dans une tentative reprennent leur apprentissage un cran plus loin dans la suivante.
- Victoire : coloniser d'autres planètes à l'ère futuriste.

## 2. Documents de référence

- `docs/gdd.md` : GDD complet, source de vérité pour les mécaniques.
- `docs/chronologie.md` : chronologie technique réelle, base du contenu par âge.
- `docs/arbre-prehistoire.md` : les 16 technologies de la préhistoire (déclencheurs, prérequis, apprentissages, fiches de savoir, effets), pont vers le bronze.
- `docs/antiquite.md` : l'Antiquité après le bronze (écriture, roue, irrigation, commerce de l'étain, fer), caravanes de marchands, trace du passage d'âge.
- `docs/moyen-age.md` : le Moyen Âge avant l'imprimerie (moulins, charrue lourde, assolement, collier d'épaule).
- `docs/direction-artistique.md` : palettes par âge, banque de fonds assemblables, éléments préfabriqués et règle du plan d'interaction, monde réactif.
- `docs/plan-developpement.md` : phases, priorités, critères de fin.
- `docs/bibliotheque.md` : bibliothèque d'éléments (arbres, rochers, herbes…) où piocher pour peupler les mondes.
- `docs/gestion-cite.md` : la cité de l'Antiquité, vue d'en haut (dès le bronze), et les trois étapes voulues par Axel.
- `docs/diplomatie.md` : traiter avec les voisins, casernes, campagnes, attaques de la cité.
- `docs/caravanes.md` : caravanes de commerce et de guerre d'une ville à l'autre, ponts, brigands.
- `docs/marine.md` : port, navires de commerce et de guerre, canons, barques de pêche.
- `docs/monde-vivant.md` : tribus voisines, villages, villes, routes et marchands qui grandissent avec les savoirs du joueur.

En cas de contradiction entre le code et ces documents, les documents gagnent ; signaler la contradiction plutôt que de choisir en silence.

## 3. Arborescence du projet

```
project.godot
CLAUDE.md
docs/            # documents de conception (liste ci-dessus)
scenes/          # scènes Godot, une par système, noms en snake_case
scripts/         # GDScript, un script par scène système, snake_case
data/            # tout le contenu de jeu en JSON, jamais dans le code
assets/
  sprites/       # personnages, objets préfabriqués interactifs
  props/         # éléments décoratifs et traces persistantes
  backgrounds/   # segments de la banque de fonds
  tiles/         # variantes de tuiles de sol
  ui/            # éléments d'interface
  audio/
tests/           # scripts de validation du seed et des données
```

## 4. Règles de contenu : data-driven strict

- L'arbre technologique, les objets interactifs, les segments de fonds, les points d'ancrage, les événements et les fiches de savoir sont décrits dans `data/` en JSON. Ajouter du contenu ne doit jamais demander de modifier du code.
- Un objet interactif déclare : identifiant, sprite, plan, action (ramasser, cueillir, abattre, chasser, explorer), ressource produite, temps d'usage, épuisement et repousse éventuelle, animations.
- Un segment de fonds déclare : biome, couche de parallaxe, largeur (480 px, 15 tuiles de 32 px), variantes de bords gauche et droit compatibles, biomes voisins autorisés, points d'ancrage (positions où poser des éléments préfabriqués).
- Une technologie déclare : identifiant, branche, âge, un seul prérequis, déclencheur d'idée (`eclairee_par`), prix en points éventuel (sinon selon l'époque, `branches.json` « points_savoir »), matériau à trouver pour un passage d'âge (`decouverte_requise`), premiers essais (`apprentissage.objectifs`), effets, fiche de savoir.

## 5. Règles de monde et de génération

- Tout ce qui est généré découle du seed. Aucun appel à l'aléatoire sans graine enregistrée : utiliser un RNG dérivé du seed, jamais `randf()` nu.
- Le monde est une carte vue de dessus, générée par morceaux autour du personnage (`scenes/carte.tscn`, `scripts/carte.gd`, `scripts/generateur_carte.gd`, réglages `data/carte/generation.json`) : terrains et biomes par bruits de température et d'humidité, rivières à gué, grands fleuves, lacs et mer, peuplement par biome.
- L'ancien moteur latéral (`partie.tscn`, `monde.gd`, `generateur_monde.gd`, segments de fonds) n'est plus joué : `partie_carte.gd` hérite encore de `partie.gd`, et des tests s'en servent pour vérifier la logique commune (recettes, inventaire, savoirs). Ne plus y ajouter de contenu visible ; l'élaguer progressivement (voir `docs/dette.md`).
- Le bruit de terrain utilise FastNoiseLite, paramétré par le seed.
- Le froid ne touche jamais le désert : `generation.json` « ceinture_froide » (prairie, savane, puis désert autour des montagnes), « montagne_chaude », franges des « nappes ». Une règle qui déplace les biomes augmente `Etat.VERSION_MONDE` et porte « depuis_version » : une partie sauvegardée garde son monde.
- Plans du décor (Axel, 22/12, « plans ») : pierres derrière les arbres et les buissons, herbes et fleurs libres partout, troncs et gros rochers jamais encastrés. Après un nouveau dessin de décor : `python3 outils/emprises.py`. Vérifier : `tests/test_plans.gd`.
- Ce qui est bas et posé au sol reste sous les personnages et les bêtes (Axel, 22/12 : « je devrais pouvoir marcher dessus ») ; herbes et éléments hauts passent devant : `generation.json` « a_plat », `tests/test_a_plat.gd`.
- Eau, neige, plantes (Axel, 24/12) : l'eau est peinte par `eau.gdshader`, jamais par des tuiles, et sa rive est celle de `carte.eau_a` (`generation.json` « rivage ») ; un nouveau terrain déclare « tapis_neige » ; une espèce de climat marqué entre dans « climat_des_plantes ». Toute lumière de feu passe par `Lueur.creer` (`flammes.json` « lueur ») ; un foyer a des flammes au pied arrondi sur un lit de braises, jamais coupées droit (« lit », `outils/assets_feu.py`). Vérifier : `tests/test_paysages.gd`, `tests/capture_paysages.gd`.
- Sols sans quadrillage : une planche de deux matières contrastées tirée case par case fait un damier ; la recoudre (`outils/pixellab/matiere.py`) et poser la seconde matière en nappe.
- Un script dans `tests/` valide chaque seed : accessibilité du gué, présence des lieux clés, respect des distances entre lieux clés.

## 6. Règles de rendu et d'assets

- Pixels nets : base 960x540 en échelle entière (x2 en 1080p), jamais d'interpolation. Le monde garde ses unités (segment = 480, sol à 270) et la caméra le montre zoomé x2 : les assets sont dessinés 2x plus fins (`Donnees.ECHELLE_ART`, `outils/affinage.py`), toutes les tailles de `data/` restent en unités du monde.
- **Défilement sans micro-saccades** (Axel, 23/12) : jamais l'arrondi du moteur (`snap_2d_*`, laissé à faux) ; `partie_carte._au_pixel` cale la caméra sur les vrais pixels de l'écran. Tout calcul de carte en pleine partie se partage entre les images (`Souffle.Travail`), un seul travail par image. Dans le navigateur, `scripts/cadence.gd` règle le rythme sur l'écran ; ce que suit l'œil (héros, caméra) avance avec `Cadence.pas(delta)`. Une bête hors de l'écran ne travaille pas à chaque image (`carte.endormir`). Chercher près d'un point : `carte.autour` (décor rangé par cases, un objet du décor ne change donc jamais de `position`), et `autour(p, r, true)` pour ce qui est dessiné sous le pointeur. Relevé : Réglages, « Fluidité ». Vérifier : `tests/test_camera.gd`.
- Palette par âge, définie dans la direction artistique. L'orange vif est réservé au feu : aucun autre élément du décor ne l'utilise.
- La règle du plan d'interaction : un élément non interactif va en fond (deuxième plan ou premier plan de cadrage, sans collision) ; un élément interactif est posé sur la couche de jeu avec collision et logique. Un même asset existe en version décorative (silhouette désaturée) et interactive (couleurs pleines, lueur de sélection).
- Animations en trois niveaux de vie : statique, boucle légère (2-3 frames), animé à états déclenchés par le jeu (idle, marche, fuite, action).
- Le monde réactif : chaque événement et chaque technologie maîtrisée laisse une trace persistante (prop ou tuile altérée avec durée de vie, fondu à l'effacement). Un seul système générique gère traces, props et fondus.
- Les nouveaux assets passent la validation visuelle (grille stricte, palette de l'âge, fond transparent) avant intégration.
- **Un objet = un seul dessin** (Axel, 22/12) : la pièce posée sur la peau de l'atelier (`au_sol`) est la source ; le livre, le sac, les icônes et l'outil en main en sont tirés par `outils/dessins_objets.py` puis `outils/outils_en_main.py`, à relancer dès qu'une pièce change (vérifié par `tests/test_recettes.gd`).
- **Dessiner sans PixelLab** (24/12) : `outils/relief.py` modèle une forme en volume et la peint au pixel fin (moulins, embarcations, carcasses, silex) ; pour corriger une bête PixelLab, retoucher ses images plutôt que la refaire (`outils/betes_retouche.py`). Une embarcation a deux couches, derrière et devant le personnage : `generation.json` « navigation » « coques ». Voir : `tests/capture_dessins.gd`.
- **La tenue** (Axel, 23/12) : le personnage a un emplacement par partie du corps dans la fenêtre du sac (`scripts/fenetre_sac.gd`), déclarés dans `data/inventaire.json` « tenue ». Un nouveau vêtement ou bijou déclare `se_porte` (id de l'emplacement) et, s'il protège, `vetement` ; les protections s'additionnent. La niche derrière lui a une version par âge (`outils/assets_tenue.py`). Le joueur s'habille lui-même, les villageois seuls. Le corps peint est centré dans la niche (`_corps`), quelle que soit la feuille. Le tas de rebut (`Etat.jeter`) jette pour de bon, toujours après confirmation. Tailles pour le doigt : blocs « tactile » de `data/inventaire.json` (`hud.pour_le_doigt`). Rien ne se porte pour rien (Axel, 24/12) : une chose à porter déclare `vetement`, `outil`, `gourde` (gorgées, remplie en buvant à l'eau, `Etat.boire_gourde`) ou `porte` (effet tant qu'on l'a sur soi). Un couvre-chef se voit sur la tête, image par image (`scripts/coiffe.gd`, `data/coiffes.json`) ; un habit d'époque déclare sa coupe et sa teinture dans `data/tenues_epoque.json` « coupes » et « habits ». Dessins et suivi des têtes : `outils/assets_vetements.py`, à relancer dès qu'une feuille de personnage change (demande scipy). Vérifier : `tests/test_tenue.gd`, `tests/test_vetements.gd`, `tests/capture_tenue.gd`, `tests/capture_vetements.gd`.
- **Une tenue par époque** (Axel, 24/12) : dès qu'un savoir d'entrée est maîtrisé, héros, tribu, passants, marchands et, un peu plus tard, voisins changent d'habit (`data/tenues_epoque.json`, `scripts/tenues_epoque.gd`). Les feuilles `sprites/epoques/` sont tirées des personnages d'origine par `outils/assets_tenues_epoque.py`, à relancer dès qu'un personnage change ; elles gardent son découpage. Une époque s'ajoute dans l'outil et le JSON, sans code. Vérifier : `tests/test_tenues_epoque.gd`, `tests/capture_tenues_epoque.gd`.
- **Un outil = un geste** (Axel, 23/12) : tout nouvel outil a son mouvement dans `data/outils_en_main.json` (« animations », « mouvements » : estoc, tir à l'arc, coup de pic…), joué par `scripts/outillage.gd` ; « impact » dit quand le coup porte. Vérifier : `tests/test_outils_en_main.gd`, `tests/capture_outil_en_main.gd`.
- **Règle d'Axel (18/12) : toutes les fenêtres sont ornementées et agréables à lire et à regarder.** Aucune fenêtre nue ni contour noir sec. Une fenêtre passe par `Hud._ouvrir` (cadre de cuir orné du thème) et titre avec `_titre` (centré, frise) ; les textes passent par `_ligne` / `_encre` pour que l'habillage puisse corriger une teinte peu lisible. Une fenêtre à part (atelier, arbre, livre, sac) a son propre habillage, aussi orné. L'habillage change à chaque âge : il est déclaré dans `data/technologies/branches.json`, `ages[].interface` (fenêtres : `outils/assets_fenetres.py` ; arbre : `outils/assets_arbre.py` ; Moyen Âge : `outils/assets_medieval.py`, jamais de tissu quadrillé, Axel, 24/12). Vérifier par `tests/capture_fenetres.gd` (captures de toutes les fenêtres) avant de livrer.
- **L'atelier n'est jamais carré ni quadrillé** (Axel, 24/12) : à chaque époque, un sol naturel sans motif visible, une surface de travail au contour irrégulier, des écuelles au lieu de cases (`outils/atelier_ages.py`, clés « atelier_case » et « textures » de `branches.json`). Vérifier : `tests/capture_atelier.gd` avec le nom de l'époque.
- **Une liste défile au doigt d'où qu'il parte**, d'une case aussi (Axel joue surtout au téléphone) : toute liste d'une fenêtre est un `Defile` (`scripts/defile.gd`), jamais un `ScrollContainer` nu. Vérifier : `tests/test_defile.gd`.

- **Bâtiments lisibles** (Axel, 24/12) : dans leur fenêtre, bâtiments et meubles sont posés sur un fond clair propre à chaque habillage (`branches.json` « fenetre_vignette », `outils/assets_vignettes.py`) ; ce qui n'est pas encore possible garde son dessin entier et porte le signe `ui/empeche.png` (`hud._signe_empeche`), jamais un dessin pâli.
- **Annonces** (« Une cité naît », nouvel âge, règne ; Axel, 24/12) : `hud.celebrer`, un tableau pris dans un décor de la cinématique (« celebration » « tableau » : image, zone de 520x124 pixels), titre entre deux frises, croix rouge. Vérifier : `tests/capture_annonces.gd`.
- **Un bâtiment = sa fenêtre** (Axel, 23/12) : ce qui demande un bâtiment ou un feu se fait dans sa fenêtre (`scripts/fenetre_poste.gd`), jamais à l'atelier. Une recette le déclare par « pres_de » ; `data/controles.json` « lieux » dit la phrase qui y mène (« fenetre »). Vérifier : `tests/test_au_lieu.gd`, `tests/capture_poste.gd`.
- **Ce qu'on ramasse disparaît et revient ailleurs** (Axel, 23/12) : une chose ramassée ou cueillie (buisson compris) se prend d'un coup et quitte la carte ; une semblable paraît quelques jours plus tard, ailleurs, hors de la vue. `scripts/repousse.gd`, délais dans `data/repousse.json` : un nouvel objet à ramasser y entre par sa catégorie ou son id. Jamais les filons ni les flancs ; l'arbre fruitier reste. Récolté : `carte.laisser_repousser` ; parti pour de bon : `carte.retirer_objet`. Vérifier : `tests/test_repousse.gd`.
- **Dégager le sol** (Axel, 23/12) : bâton à fouir en main, `scripts/defrichage.gd` enlève pour de bon herbes, buissons, souches et rochers isolés, et le petit décor des tuiles du sol (`carte.nus`, `carte.denuder`) ; rien ne doit repousser où `carte.degage_a(p)` est vrai ; réglages `data/camp.json` « degager » (durée, butin, « sauf »). Un nouvel objet de décor s'enlève tout seul ; s'il ne doit pas, l'ajouter à « sauf ». Vérifier : `tests/test_degager.gd`, `tests/capture_degager.gd`.
- **Chasse et combat naturels** (Axel, 23/12), réglés dans `data/chasse.json`, joués par `scripts/chasse.gd`, `heros_carte.gd` (approche, bond, poursuite) et `objet_carte.gd` (réactions) : un toucher mène toute la chasse, bouger la manette reprend la main ; le coup porte à l'instant du geste (`outils_en_main.json` « mouvements ») ; une bête ne disparaît jamais debout, elle tombe et se dépèce ; tout danger se voit venir et s'esquive. Une nouvelle arme déclare `allonge_px` (de près) ou `portee_px` (de jet). Une arme de jet qui use ses traits déclare « munition » (l'arc et ses flèches, Axel, 23/12 ; `tests/test_fleches.gd`). Vérifier : `tests/test_combat.gd`, `tests/test_chasse.gd`.

- **La nourriture se dégrade** (Axel, 24/12) selon l'aliment et selon le rangement : durées dans `data/conservation.json` (un nouvel aliment y entre par sa famille ou son id), bâtiments qui gardent mieux par `camp.conserve` (vitesse par ressource, famille ou « tout »), code `scripts/conservation.gd`. L'âge suit les quantités à part (`Etat.garde_sac`, `garde_reserve`, `garde` d'un ballot) : pour déplacer des vivres, passer par `Etat.deposer`, `reprendre`, `ajouter(gain, ages)`, sinon ils redeviennent frais. Vérifier : `tests/test_conservation.gd`, `tests/capture_conservation.gd`.

- **Pont à la mesure de l'eau** (Axel, 24/12) : un bâtiment (`construire_pont`) qui va seul d'une rive à l'autre et coûte tant **par mètre** : le coût de la recette est celui d'un mètre, la longueur suit l'identifiant du chantier (`construire_pont@7`), à lire par `camp.recette(id)`, jamais en comparant l'identifiant brut. Logique et dessin `scripts/pont.gd`, réglages `data/carte/generation.json` « pont », pièces `outils/assets_pont.py`. Demander « l'eau barre-t-elle ? » par `carte.eau_bloque(p) and not carte.sur_pont(p)` ; les routes pavées y passent aussi. C'est la seule construction qui enjambe l'eau. Vérifier : `tests/test_pont.gd`, `tests/capture_pont.gd`.

- **Ville libre** (Axel, 24/12 : « je veux pas que ce soit des villes pré-tracées », « retire les quadrillages ») : la cité ne trace jamais rien seule, aucun cadre ni grille dans la vue du ciel. Le joueur dessine rues et routes du doigt et déplace ses maisons où il veut, jamais l'une sur l'autre. `cite.decouper`, `cite.deplacer`, `scripts/routes_cite.gd`, réglages `data/cite.json` ; tests et captures dessinent leurs rues par `tests/aide_cite.gd`. Vérifier : `tests/test_cite.gd`.

- **Rien ne se bâtit dans l'eau** (Axel, 24/12) : toute pose demande `camp.dans_l_eau(recette, p)` ou `carte.touche_l_eau(rect)`, jamais quelques points à la main ; le bord d'eau n'est permis qu'aux recettes « pres_d_eau » (nasse, moulin), par devant. Vérifier : `tests/test_hors_de_l_eau.gd`.

- **Élevage** (Axel, 24/12 : « pas un enclos tout fait »), réglé dans `data/elevage.json`, joué par `scripts/elevage.gd`, `bete_elevee.gd`, `fenetre_bete.gd` : on nourrit une bête sauvage de ce qu'elle aime, elle suit, on la mène dans un enclos que le joueur trace lui-même (famille « barriere » de `data/clotures.json`, jamais un tour proposé). Une nouvelle bête d'élevage : un objet de `data/objets/elevage.json` et sa ligne dans `elevage.json`, dessins par `outils/assets_elevage.py`. Vérifier : `tests/test_elevage.gd`, `tests/capture_elevage.gd`.

- **Palissade et clôtures** (Axel, 24/12 : « faut que ça se raccorde, qu'on puisse faire le tour, qu'il y ait une porte, que ça serve »), réglées dans `data/clotures.json` : une clôture ne se pose pas, elle se trace (`scripts/trace_enceinte.gd`), en sections d'une case qui se dessinent selon leurs voisines (`scripts/enceinte.gd`). Une enceinte n'agit que fermée (`monde.enceinte.fermee`, `protege(p)`, `enclos_de(p)`) ; la porte s'ouvre aux gens, jamais aux bêtes ; les marchands attendent devant (`devant_les_portes`). Une nouvelle clôture est une famille de ce fichier, deux objets « cloture » et deux recettes, sans autre système. Toute marche passe par `enceinte.vers` ou `bloque`. La bête affamée de la nuit : `scripts/maraude.gd`. Vérifier : `tests/test_palissade.gd`, `tests/capture_palissade.gd`.

- **Dangers de la cité** (Axel, 24/12), réglés dans `data/perils.json`, joués par `scripts/perils.gd` : une crue ne vient que d'une eau qui coule (rivière, fleuve ; jamais un lac ni la mer), un incendie reste gérable, un seul danger à la fois, toujours annoncé et toujours avec un geste pour s'en défendre ; une ville n'en meurt jamais d'un coup. Vérifier : `tests/test_perils.gd`, `tests/capture_perils.gd`.
- **Voisins et guerre** (Axel, 24/12), réglés dans `data/diplomatie.json`, joués par `scripts/diplomatie.gd` et `scripts/troupe.gd` : l'attaque de la cité est un danger comme les autres (`data/perils.json`), à la mesure de la cité, jamais mortelle, jamais en créatif ; les voisins sont ceux de `monde_vivant.gd`, jamais une liste à part. Vérifier : `tests/test_diplomatie.gd`, `tests/capture_diplomatie.gd`.
- **Caravanes** (Axel, 24/12), réglées dans `data/caravanes.json`, jouées par `scripts/caravanes.gd` : caravanes de commerce, colonnes de guerre et troupes ennemies suivent un chemin au sec (`scripts/itineraire.gd`), il leur faut un pont à **chaque** passage d'eau, gué compris ; tout départ est un envoi de `diplomatie.gd` et tout ce qu'on en voit sort de `scripts/convois.gd`. Un autre moyen que la route (« mer ») s'inscrit dans `caravanes.porteurs`, jamais un système à part. La piste ouverte reste dégagée (`caravanes.reserve`). Vérifier : `tests/test_caravanes.gd`, `tests/capture_caravanes.gd`.
- **Port et navires** (Axel, 24/12), réglés dans `data/marine.json`, joués par `scripts/marine.gd` (le moyen « mer » de `caravanes.porteurs`), montrés par `scripts/flotte.gd` et `navire.gd` : le port peut être loin de la ville, mais ne sert que relié par une route ; seul son ponton avance sur l'eau. Canons sur la caraque et le galion seulement. Un nouveau navire : une ligne du JSON et un modèle dans `outils/assets_marine.py`. Vérifier : `tests/test_marine.gd`, `tests/capture_marine.gd`.
- **L'intérieur d'une fenêtre est aussi soigné que son cadre** (Axel, 24/12 : « c'est grossier à l'intérieur ») : icônes en volume dessinées à la taille où on les montre (48 pixels pour 24 unités, une version « _petit » pour 16 ; `outils/icones_fines.py`), marchandises et gestes sur le socle clair de l'âge (`branches.json` « fenetre_socle »), un décor peint en tête de page. Pièces communes dans `scripts/fenetre_voisins.gd` (`_enseigne`, `_plaque`, `_pose`, `_mot`).

## 7. Interdits

- Pas de logique de jeu (technologies, recettes, événements, objets) codée en dur dans GDScript.
- Pas d'aléatoire sans seed ni de seed non sauvegardée.
- Pas de tuile, sprite ou couleur hors palette d'âge.
- Pas de système parallèle pour les traces persistantes, les fiches de savoir ou l'assemblage des fonds : étendre le système générique existant.
- Pas de refonte visuelle ou d'architecture sans en discuter d'abord : proposer, ne pas imposer.
- Pas de dépendance nouvelle (addon Godot, plugin) sans justification écrite.

## 8. Façon de travailler

- Livrer des tranches verticales jouables en fin de chaque étape, conformément au plan de développement ; ne pas ouvrir un nouveau chantier avant que le précédent soit jouable.
- Travailler par petites modifications testables, commiter avec des messages décrivant l'effet de jeu.
- Après chaque livraison, indiquer : ce qui est jouable, ce qui reste approximatif, les décisions à prendre.
- Consigner toute approximation volontaire dans `docs/dette.md` plutôt que de la laisser invisible.

## 9. Notes de mises à jour (onglet discret en jeu)

Le joueur voit un résumé de chaque mise à jour sous « Nouveautés », dans le panneau Réglages (roue de pierre en haut à droite ; pastille verte sur la roue tant que la dernière n'a pas été lue). **À chaque publication (build web ou zip), le fil qui publie ajoute une entrée** :

1. Dans `data/mises_a_jour.json`, ajouter une entrée **en tête** de `mises_a_jour` : `id` unique et croissant (`AAAA-MM-JJ` + lettre, ex. `2026-12-18c`), `date` lisible (« 18 décembre, soir »), `notes`.
2. Chaque note : une phrase courte pour un joueur (≤ 120 signes, tutoiement, effet de jeu, pas de jargon ni de nom de fichier), et une `icone` (chemin sous `assets/`). Réutiliser une icône existante (`ui/icone_camp.png`, `ui/ressources/*.png`…) ; sinon en dessiner une dans `outils/assets_mises_a_jour.py` (20x20 px fins, palette de l'âge) et relancer ce script.
3. Trois à cinq notes par entrée, les plus visibles d'abord ; ne pas réécrire les anciennes entrées.
4. Vérifier : `godot --headless --path . -s tests/test_mises_a_jour.gd` (inclus dans `tests/lancer_tests.sh`).

## 10. Réglages et options

En haut à droite, peu de boutons (demande d'Axel) : tout réglage va dans le panneau « Réglages » (roue de pierre, `hud._remplir_menu`), en tuiles d'icônes (`outils/assets_reglages.py`), jamais en nouveau bouton de la barre. Les curseurs de volume sont déclarés dans `data/reglages.json` (id, icône, bus audio, valeur par défaut) ; la valeur du joueur est gardée par `Etat.volume()` / `Etat.regler_volume()` (`user://reglages.json`) et `Etat.appliquer_volumes()` règle les bus qui existent (à rappeler après avoir créé les bus).

## 10 bis. Livre des ressources et explications

Le livre a trois signets : recettes, ressources (comment obtenir chacune), bâtiments (à quoi sert chacun) ; demande d'Axel du 22/12. Tout est déduit des données par `scripts/repertoire.gd` (sources de `scripts/pistes.gd`, bloc « camp » des objets) et affiché par `scripts/livre_ressources.gd` : un nouvel objet a sa page sans rien écrire. Chaque bâtiment dit ce qu'il fait en une phrase (« role » de l'objet, 95 signes au plus), puis ce qui entre et ce qui sort ; ceux d'un savoir à découvrir se lisent d'avance, en pâle (Axel, 23/12). L'arbre montre sous chaque nom, même « ? », les images de ce qu'il débloque (`scripts/debloque.gd`) ; un savoir caché ne dit rien. Un nouvel effet de bâtiment demande sa ligne dans `data/camp.json` « usages ». Chaque partie s'ouvre sur un sommaire de chapitres (Axel, 23/12), déclarés dans `data/livre.json` (14 au plus) : une chose s'y range seule par sa famille ou son usage, « ids » ne sert qu'aux exceptions. Partout où une ressource est montrée comme manquante, la rendre touchable vers `hud.ouvrir_ressource(id)`. Comment gagner des points de savoir : `data/technologies/branches.json` « points_savoir.gagner ». Vérifier : `tests/test_repertoire.gd`, `tests/capture_livre_ressources.gd`.

## 10 ter. Chez soi : entrer dans les habitations

On entre à pied dans chaque habitation et on l'aménage (Axel, 23/12 : « comme si c'était ma maison », place exiguë dans l'abri, c'est voulu). Chaque habitation ouvre à la première visite sa pièce, rangée très au sud dans la même grille que le monde (`o.piece`, `gen.interieurs`, comme les grottes) : collisions, sauvegarde et réseau marchent donc comme dehors. Formes, tailles, lumières et liste des meubles : `data/carte/interieurs.json` ; un meuble est un objet qui porte le bloc « meuble » (plat, dessous, profondeur) et une recette « interieur ». Logique : `scripts/interieurs.gd` ; dessin : `scripts/piece.gd`, `outils/assets_interieurs.py`. Une nouvelle habitation déclare sa pièce dans `interieurs.json`. Pour toute règle du dehors (climat, carte, tribu), demander `carte.au_grand_air(p)` ou `carte.position_dehors(p)`, jamais la position brute. Un bâtiment qui disparaît passe par `carte.retirer_objet`, qui rend son contenu dans un ballot. Une pièce « brule » prend feu si l'on y pose une flamme (Axel, 24/12 : prévenir une fois, jamais interdire), par le feu commun : `objet.embraser(conf)`, `data/flammes.json`. Un nouvel outil a son image pendue au râtelier : relancer `outils/assets_interieurs.py`. Vérifier : `tests/test_interieurs.gd`, `tests/test_feu_abri.gd`, `tests/capture_interieurs.gd`, `tests/capture_feu_abri.gd`.

## 10 quater. Mode créatif

Demande d'Axel (23/12, « comme dans Minecraft »). `Etat.creatif` fait taire la survie (besoins, blessures, coûts, poids, prédateurs) ; `scripts/creatif.gd` tient le catalogue, la pose et la gomme, `scripts/fenetre_creatif.gd` les fenêtres, `data/creatif.json` le contenu. Une nouvelle ressource ou un nouveau bâtiment y entre seul ; un nouvel objet de nature ou une bête, par sa catégorie ou son id dans « onglets ». Une nouvelle règle de survie (danger, manque, limite) doit s'arrêter si `Etat.creatif`. Rien ne s'y épuise (`Creatif.inepuisable`) ni ne revient ailleurs ; chez soi, la pose suit les règles des meubles. Sauvegarde à part (`Etat.fichier_du_mode`) : jamais elle ne touche celle de la survie. Vérifier : `tests/test_creatif.gd`, `tests/test_ensemble_creatif.gd`, `tests/capture_creatif.gd`.

## 11. Début d'une nouvelle partie

`partie_carte.ouvrir_creation` joue tout de suite la cinématique (`scripts/cinematique.gd`, demande d'Axel du 22/12) pendant que le monde se construit ; à la scène du titre, « Démarrer » ouvre l'écran « Qui es-tu ? » (`scripts/creation_personnage.gd`), puis le personnage composé sort de sa grotte (`_sortir_au_jour`, réglages `data/carte/generation.json` « depart » « grotte ») et le guide parle ensuite. La partie d'avant, sauvegardée à l'ouverture, se rouvre par la croix de l'écran « Qui es-tu ? ». La cinématique montre toujours l'homme (`data/cinematique.json` « heros », voix de Bass) ; la version femme est gardée de côté. Silhouettes, teintes et genre : `data/apparence.json`. Son décor est celui de la cinématique (« decor » : image, place des pieds, lumière ; Axel, 24/12). Texte du conteur, scènes, sons : `data/cinematique.json`, sans code. Décors au pixel fin (1 px = 0,5 unité, personnages à l'échelle 1), peints par PixelLab : `outils/pixellab/cinematique_pl.py`, `cheminees_pixen.py` et `figurants_pl.py`, posés par `integrer_cinematique.py` (logo, oiseaux, villageois : `outils/assets_cinematique.py`). Tout marcheur suit un sol praticable du décor peint, du début à la fin (règle d'Axel du 22/12) : « etapes » `[instant, x, y, animation, taille]`, taille selon la distance ; « decoupe » repeint l'herbe devant les pieds. Personnages incrustés, jamais « posés sur un fond » (Axel, 22/12) : toute scène avec des gens ou des bêtes déclare « gens » (d'où vient la lumière, teintes claire, sombre, contour, brume, brins devant les pieds, poussière), que `incruste.gdshader` et `ombre_portee.gdshader` appliquent. Leurs pas se comptent sur le sol parcouru, jamais sur l'horloge (« foulee » : deux pas, 24 unités pour un adulte) : si quelqu'un avance trop peu, on allonge son trajet (20 à 30 unités de sol par seconde). Fluidité (Axel, 22/12 : « comme une vidéo ») : chaque scène se peint dans un atelier (SubViewport) et la caméra déplace l'image finie sans arrondi (`plan_cinematique.gdshader`) ; le monde se construit par petites parts (`scripts/souffle.gd` : tout long travail de cette construction demande `Souffle.trop()`), les sons se décodent aux coupures de plan. Musique seulement dans la cinématique et par moments (« musiques »). Voix : Bass (ElevenLabs), prises gratuites **interdites à la vente** (`docs/dette.md`) ; la mention « Voix de synthèse… elevenlabs.io » sous le logo et dans le titre de la page web est obligatoire. Voix de rechange : `outils/voix_cinematique.py`. Tout changement de texte demande une nouvelle prise et ses durées dans `data/cinematique_voix.json`, d'où se déduit le déroulé ; voix sans écho. Les tests qui posent `carte.tscn` eux-mêmes n'ont pas cet écran ; `nouvelle_partie(graine)` lance toujours tout de suite. Vérifier : `tests/test_creation.gd`, `tests/test_grotte_depart.gd`, `tests/test_cinematique.gd`, `tests/capture_creation.gd`, `tests/capture_cinematique.gd` (images ou film).
