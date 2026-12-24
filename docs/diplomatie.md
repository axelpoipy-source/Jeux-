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
- **Campagnes** : piller (on rapporte des vivres et leur spécialité) ou soumettre (plus difficile ; ils paient chaque
  jour, et peuvent se révolter). La fenêtre dit les forces et les chances avant de partir. Les autres voisins jugent.
- **Être attaqué** : c'est un danger de la cité comme les autres (`data/perils.json` « attaque »), jamais en même temps
  qu'un autre, annoncé 75 secondes avant. Gestes : lever le peuple, appeler les alliés, payer. Une palissade renforce.

- **Coût et butin** (remarque 14 du rapport, validée par Axel le 24/12) : une caserne forme 6 soldats par jour ; une
  défaite qui en tue 18 se paie trois jours, et leurs armes. Une victoire rapporte des vivres, le meilleur métal qu'ils
  travaillent, des bêtes s'ils élèvent (vers un enclos fermé, sinon viande et peaux) et, une fois par voisin et par
  geste, des points de savoir. La fenêtre le montre avant le départ. Un pays pillé met six jours à se relever.

## Garde-fous

- Une attaque vient seulement d'un voisin en guerre ou très hostile, après une trêve, et sa troupe est plafonnée
  selon la taille de la cité (`par_habitant`, `par_soldat`).
- Une défaite coûte des vivres, deux maisons au plus et de 0,5 à 2 % des habitants : une cité n'en meurt jamais.
- Les voisins restent à la mesure du joueur (`taille.plafond`).
- En mode créatif, personne n'attaque ni ne réclame.
- Tout hasard vient de la graine. À plusieurs, l'invité voit tout et ses ordres passent par l'hôte.

## Histoire

- Armée et casernes, il y a 4 300 ans : Sargon d'Akkad dit nourrir 5 400 hommes chaque jour, l'une des premières troupes permanentes.
- Traités, il y a 4 350 ans : l'accord entre Ebla et Abarsal, l'un des plus anciens traités écrits connus.

## Où c'est écrit

- `scripts/diplomatie.gd` : relations, envois, campagnes, attaques (état `Etat.cite["diplomatie"]`).
- `data/armee.json`, `scripts/armee.gd`, `scripts/fenetre_armee.gd` : l'équipement ; dessins `outils/assets_armes.py`.
- `scripts/troupe.gd` : les soldats qu'on voit ; `scripts/melee.gd` : la bataille devant la cité, réglée par « melee » de `data/diplomatie.json` : deux lignes de profil, une couleur et un étendard par camp, chacun garde sa place et celui de derrière prend celle de qui tombe, un terrain dégagé (le décor qui cacherait s'efface) ; `scripts/fenetre_voisins.gd` : les fenêtres.
- `outils/assets_guerre.py` : caserne et boucliers portés.
- `outils/assets_voisins.py` (atelier `outils/icones_fines.py`) : tout l'intérieur des fenêtres des voisins et des caravanes, blasons, visages, icônes, socles, jauge. Le décor peint en tête de page vient de la cinématique (`data/diplomatie.json` « tableaux »).
- Vérifier : `tests/test_diplomatie.gd`, `tests/capture_diplomatie.gd`.
