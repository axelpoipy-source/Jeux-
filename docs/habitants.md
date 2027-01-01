# Des habitants qui vivent et se parlent

Axel, 01/01/2027 : « on n'a pas l'impression que les gens vivent, on dirait des bâtons vides d'intelligence », puis « même le marchand et les personnages dans des bâtiments ». Tout se calcule dans le jeu : aucun service en ligne, rien à payer, et cela marche sans réseau.

## Ce que le joueur voit

- Chacun a **deux traits de caractère**, une humeur, des souvenirs, des amis et des brouilles. Ils restent d'une partie rouverte à l'autre.
- Ils **se cherchent, se saluent, discutent à deux ou à trois**, rient, se disputent, se consolent. De loin, un signe au-dessus de la tête ; de près, leur phrase. Une seule conversation s'écrit à la fois.
- Ils parlent de ce qui arrive **vraiment** : la pluie, la faim, une naissance, un mort, un savoir trouvé, un loup, le souverain, l'usine. Une nouvelle passe de bouche à oreille et s'affaiblit en chemin.
- **Le soir, veillée au feu** : ils s'assoient en rond et l'un raconte un souvenir. Les enfants jouent à s'attraper.
- **Les marchands** : un vendeur derrière chaque étal de la place, qui parle à ses clients ; les marchands de passage parlent aussi. Leur fenêtre d'échange porte un bouton « Parler ».
- **Dans les bâtiments** : avant la cité, ceux de la tribu viennent voir le joueur chez lui. Dans la cité, chaque maison où l'on entre a ses habitants, toujours les mêmes.
- **On peut parler à tous** (toucher la personne ; pour un membre de la tribu, « Parler » dans la roue des tâches) : comment vas-tu, quoi de neuf, as-tu vu quelque chose (il indique de vraies ressources proches), qui sont tes amis, offrir à manger.
- L'humeur de la tribu compte un peu dans son état (« bien_etre » de `data/ames.json`).

## Où c'est

| Fichier | Rôle |
| --- | --- |
| `data/ames.json` | réglages, traits, humeurs, sujets et leurs conditions, évènements qui marquent, maisons, marché, gestes (« mimiques ») |
| `data/paroles.json` | ce qui se dit : par sujet, lancer, répondre oui, non, rire, consoler ; et les phrases communes |
| `scripts/ame.gd` | une tête : caractère, liens, souvenirs, choix du sujet |
| `scripts/ames.gd` | les rencontres (`carte.ames`) : qui parle à qui, veillées, jeux, danger, questions du joueur |
| `scripts/occupant.gd`, `occupants.gd` | les gens chez eux et derrière les étals |
| `scripts/bulles.gd`, `fenetre_causerie.gd` | ce qui s'écrit au-dessus des têtes ; la fenêtre où l'on parle |
| `scripts/vue3d/expression_3d.gd` | les gestes posés sur n'importe quelle attitude |

## Ajouter

- **Un sujet** : une entrée dans « sujets » de `data/ames.json` (signe, geste, conditions, goûts par trait) et ses répliques dans `data/paroles.json`. Dans chaque liste, au moins une phrase sans « trait ». Aucun code. À traduire dans les cinq langues.
- **Un évènement dont on parle** : une ligne dans « evenements ».
- **Un geste** : une entrée dans « mimiques », poses clés des bras, de la tête et du buste.
- **Des gens à leur place dans un bâtiment** : « places » du plan de la pièce, `[x, y depuis la porte, "debout" | "assis" | "travaille", sens]`. Ils vont d'une place à l'autre ; sans « places », ils circulent librement.

## Règles

- Seuls les gens proches de ce qu'on regarde pensent (« autour_u », « corps_max ») : une ville de mille habitants coûte comme une petite.
- Une causerie ne retarde jamais un ordre du joueur, et le danger disperse tout le monde.
- Quelqu'un peut disparaître à tout instant : demander `is_instance_valid(f.n)` avant de toucher à un corps.

Vérifier : `tests/test_ames.gd`, `tests/capture_ames.gd` (causerie, veillee, place, maison, parler, gestes).
