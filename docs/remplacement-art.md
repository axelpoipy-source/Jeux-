# Remplacement de l'art procédural par des générateurs

Demande d'Axel (17/12 et 18/12) : à terme, tout l'art dessiné par nos scripts (`outils/*.py`) est remplacé par du pixel art généré (PixelLab, Retro Diffusion ou autre). Cette liste dit **dans quel ordre** et **avec quel outil**, du plus visible au moins visible. On s'en sert chaque jour pour dépenser les générations gratuites.

## Budgets gratuits (vérifiés le 18/12)

| Outil | Gratuit | Qui génère | Points forts |
| --- | --- | --- | --- |
| PixelLab (`api.pixellab.ai`) | 5 générations par jour, cumulables jusqu'à 20 (après les 40 du mois) | Claude, par l'API | personnages, animaux, **animations**, fonds, tilesets de sol vue de dessus (`/v2`) |
| Retro Diffusion (retrodiffusion.ai) | environ 5 images « RD Lite » par jour, **sur le site seulement** (l'API répond `blocked` sans solde payant) | Axel sur le site, puis il téléverse les images | objets seuls, icônes, props, petits bâtiments |

Règle d'Axel : seulement le gratuit, jamais de dépense. Chaque image passe ensuite par la validation (palette de l'âge, fond transparent, grille nette) avant intégration, et Axel voit un avant/après.

## Liste priorisée

Légende : **PL** = PixelLab, **RD** = Retro Diffusion (site, RD Lite).

| Rang | Élément (fichiers actuels) | Nombre | Outil | Pourquoi |
| --- | --- | --- | --- | --- |
| 1 | Héros et tribu de face, dos, profil (`sprites/humain*.png`, `enfant*.png`) | ~12 + animations | PL | toujours à l'écran ; animations de marche dans 4 directions (fil « personnages de face et de dos ») |
| 2 | Sols de la carte (`tiles/carte/*.png` : herbe, forêt, steppe, sable, roche, neige, toundra, marais, eau, eau profonde, rive) | 11 terrains | PL (tileset vue de dessus) | couvre tout l'écran ; il faut des raccords entre terrains, que seul le tileset PixelLab sait faire |
| 3 | Arbres courants (`bibliotheque/arbre/` : chêne, hêtre, pin, bouleau, saule…) | ~25 espèces | RD | présents partout ; un objet seul convient bien à RD Lite |
| 4 | Rochers et filons (`bibliotheque/rocher/`, `sprites/roches/`) | ~45 | RD | partout, à miner |
| 5 | Buissons, baies, fruitiers (`bibliotheque/buisson`, `baies`, `fruitier`) | ~80 | RD | cueillette, vus en permanence |
| 6 | Feu de camp, foyer, abris du héros (`feu_camp`, `foyer_pierres`, `tente_peaux`, `abri_branches`, `lit_feuilles`) | ~8 | RD (feu animé : PL) | centre du camp |
| 7 | Animaux chassés et prédateurs (`sprites/aurochs`, `cerf`, `loup`, `ours`…) | ~30 | PL | animations marche/fuite ; l'aurochs, le cerf, la biche et le loup sont déjà PixelLab (vue de côté, à refaire en vue de dessus) |
| 8 | Bâtiments du camp (`sprites/camp/*.png` : huttes, grenier, fumoir, puits…) | 23 | RD | gros objets fixes |
| 9 | Icônes des ressources du sac (`ui/ressources/*.png`, 20x20) | 123 | RD | vues à chaque ouverture du sac ; 5 par jour = environ un mois |
| 10 | Herbes, fleurs, champignons, légumes, grains (`bibliotheque/herbe`, `fleur`, `legume`…) | ~110 | RD | petits, nombreux, moins regardés un par un |
| 11 | Grottes, cascade, source chaude, carcasses, campements abandonnés | ~30 | RD | lieux rares |
| 12 | Objets de l'atelier (`props/atelier/`) | 117 | RD | vus seulement dans l'atelier |
| 13 | Habillage d'interface (`ui/` : cadres de cuir, boutons, panneaux) | ~50 | à garder dessiné | les ornements par âge sont faits main ; un générateur garde mal la cohérence d'un cadre |
| 14 | Fonds latéraux (`backgrounds/`) | 54 | aucun | ancien moteur vue de côté, plus joué |

## Fiches prêtes à copier sur retrodiffusion.ai

Réglages communs sur le site : modèle **RD Lite**, style indiqué, **1 image**, **Remove background** coché (fond transparent), taille indiquée. Copier le texte du prompt tel quel. Puis téléverser l'image dans le fil du projet.

1. **Chêne adulte** (rang 3) — style *Top-down*, 128 x 128
   `a single large prehistoric oak tree seen from a 3/4 top-down view, thick brown trunk visible at the bottom, round dense dark green canopy, soft shadow at the base, earthy muted natural colors, game asset, isolated`
2. **Rocher gris** (rang 4) — style *Top-down*, 64 x 64
   `a single medium grey granite boulder seen from a 3/4 top-down view, rounded cracked stone with a few moss patches, lit from the top left, muted natural colors, game asset, isolated`
3. **Buisson à baies** (rang 5) — style *Top-down*, 64 x 64
   `a single wild berry bush seen from a 3/4 top-down view, dense dark green leaves dotted with small red berries, muted natural colors, game asset, isolated`
4. **Feu de camp** (rang 6) — style *Top-down*, 64 x 64
   `a small prehistoric campfire seen from a 3/4 top-down view, a ring of grey stones around burning logs, bright flames in the center, game asset, isolated`
5. **Tente de peaux** (rang 6) — style *Top-down*, 128 x 128
   `a small prehistoric hide tent seen from a 3/4 top-down view, conical shelter of wooden poles covered with stitched brown animal skins, dark entrance opening facing down, muted earthy colors, game asset, isolated`

Prochaines fiches à écrire : pin, bouleau, rocher à silex, filon d'ocre, hutte d'herbes, puis les icônes du sac (style *Default*, 32 x 32, réduites ensuite à 20 x 20).
