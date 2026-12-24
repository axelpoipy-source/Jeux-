# PixelLab : méthode et suivi des dépenses

Abonnement d'Axel : niveau 1 « Pixel Apprentice », **2000 générations** (pris le 18/12). Ordre de
remplacement de l'art : `docs/remplacement-art.md` (tout en PixelLab désormais, y compris ce qui était prévu
pour Retro Diffusion). Réserve gardée : **200 générations**. Dépenses ligne à ligne : `outils/pixellab/depenses.jsonl`.

## Ce que le niveau 1 permet (doc lue le 18/12 : `api.pixellab.ai/v2/llms.txt`, `/mcp/docs`)

| Besoin | Point d'accès | Coût |
| --- | --- | --- |
| Personnage 8 directions | `POST /v2/create-character-v3` | 2 (≤ 90 px) ; 1 depuis un dessin de référence |
| Animation d'un personnage | `POST /v2/characters/animations` (`v3` ; `pixminimax` pour « idle breathing ») | 1 par direction (8 images, ≤ 128 px) |
| Nouvelle tenue gardant le personnage | `POST /v2/create-character-state` | selon taille |
| Sol de Wang (16 tuiles raccordées) | `POST /v2/create-tileset` | 1 (standard) ; 15 (pro) |
| Tuiles variées, kits de bâtiments | `POST /v2/create-tiles-pro` | 10 à 25 |
| Objet de décor détouré | `POST /v2/map-objects`, `create-image-pixen` | ≈ 1 (rendu plus « dessin animé », moins fin) |
| Grand objet détaillé (arbre) | `POST /v2/create-1-direction-object`, `size` 171-256 (1 candidat) | ≈ 8,6 |
| Lot d'objets de même style (16-42 px) | `POST /v2/create-1-direction-object` (64 candidats, puis `select-frames`, image par `/v2/objects/{id}/zip`) | 10 |
| Retouche par une phrase | `POST /v2/edit-image-pixen` | 1 |
| Effets animés (feu, fumée) | outil VFX | gratuit |
| Cadres d'interface | `POST /v2/create-ui-asset` | 10 |
| Musique, bruitages | — | niveau 2 seulement |

Pièges : les fichiers sont servis par `backblaze.pixellab.ai`, bloqué ici → passer par les exports ZIP
de `api.pixellab.ai` (`/v2/characters/{id}/zip`). Les animations ont un cadre plus grand que les
rotations (84-88 px pour 64) : `integrer_heros.py` recale les pieds. Le mot « axe » donne une hache
métallique même en demandant du silex.

## Outils

- `outils/pixellab/pl.py` : client (solde, tâches de fond, ZIP).
- Après `integrer_heros.py`, `integrer_tenues.py` ou `integrer_tribu.py` : lancer `debords.py` (un pied trop
  bas laissait un point noir au-dessus de la tête à la course, 23/12), puis `outils/outils_en_main.py`.
- Héros : `anims_heros.py` (demandes), `integrer_heros.py` (feuilles `sprites/heros_pl*.png`, profil = est).
- Sols : `sols_demandes.py` (un jeu de Wang standard par terrain) puis `sols_pixellab.py` : trait de
  séparation effacé, couleurs accordées à la palette du terrain (appariement de clarté par variante), planche
  masques x codes de Wang. En jeu, `GenerateurCarte.variante_sol` tire les coins de chaque case de la graine :
  plus de motif répété.
- Détails du sol : `details_demandes.py` (3 lots de 64 objets 24 px, un par groupe de terrains) puis
  `details_pixellab.py` (planches `tiles/carte/details/pl_<terrain>.png`, déclarées dans
  `data/carte/generation.json` « details » ; ce qui ressemble à une ressource ramassable est écarté).
- Arbres : `arbres_pro.py` (une demande par arbre de la bibliothèque : espèce + aspect de la variante) puis
  `arbres_pixellab.py` (`bibliotheque/arbre/<id>_pl_3q.png`) ; `outils/bibliotheque.py` prend ce dessin à la
  place du dessin procédural quand il existe (cadre = taille / 2, image fixe, jamais écarté comme doublon).
  Essai comparé le 18/12 : `map-objects` (1 génération) donne un arbre lisse de dessin animé, l'objet pro un
  arbre noueux très détaillé.
- Tribu : `tribu_pl.py` (créer, tenues, animer, recuperer : l'export ZIP d'un personnage contient toutes ses
  tenues) puis `integrer_tribu.py` (feuilles `sprites/tribu_pl_<personne>[_<tenue>][_face|_dos].png` et
  déclarations de `data/population.json` et des nomades). Les animations passent quelques-unes à la fois chez
  PixelLab : 72 demandes ont pris environ 1 h 15.
- Nature : `biblio_pro.py` (plan des lots par taille, `item_descriptions` par espèce et variante) puis
  `cueilli_pixen.py` (baies et fruitiers sans fruits) et `biblio_pixellab.py` ; `outils/bibliotheque.py` prend
  tout fichier `bibliotheque/<cat>/<id>_pl_3q.png` et ajoute en nouveaux éléments les variantes en plus.
- Faune : `faune_pl.py` (gabarits dog/horse/bear/lion) puis `integrer_faune.py` (`sprites/<bête>_pl.png`), puis `outils/betes_retouche.py` (aurochs, biche) et `outils/betes_relief.py` (lion).
- Couleurs : `palette_pl.py` calcule la famille PixelLab (`data/palettes/prehistoire_pixellab.json`,
  90 teintes tirées des dessins bruts, aucune proche de l'orange du feu) ; `quantifier()` ramène un dessin
  aux couleurs permises et `declarer()` inscrit l'asset dans la liste de ceux qui peuvent l'employer
  (vérifié par `tests/test_assets.gd`). Ajoutée le 18/12 après le retour d'Axel « plus de détail » : les 53
  couleurs de l'âge seules aplatissaient le modelé (héros : 52 teintes réduites à 27).

## Lots

| Lot | Contenu | Générations | État |
| --- | --- | --- | --- |
| 1 | Héros 8 directions + 11 animations ; sols de 9 terrains | 82 | avant/après envoyé à Axel le 18/12 |
| 2a | 59 arbres de la bibliothèque (24 espèces) en objets pro ; essais map-objects | 597 | captures envoyées à Axel le 18/12 |
| 2b | Tribu : homme, femme, enfant en 8 directions, 2 tenues chacun (create-character-state, 10 l'une), 8 gestes x 3 vues pour les 9 tenues ; nomades habillés de fourrure | 282 | captures envoyées à Axel le 18/12 |
| 3 | Nature : 25 lots pro, 388 éléments (447 dans la bibliothèque), 91 aspects « cueilli » (edit-image-pixen) ; faune : 17 bêtes, repos/marche/fuite de profil | ≈ 640 | captures du 18/12 soir |
| 1 bis | Essai sol d'herbe pro sans palette (écarté) ; 192 petits détails du sol (153 gardés) ; famille de couleurs PixelLab | 45 | retour d'Axel « plus de détail » |
| Antiquité | Caravanes de marchands (3), comptoir, charrettes (2), canal, bas fourneau, four de fondeur, scories (2), 12 objets d'atelier, lingots (`antiquite_pl.py` : objets pro à plusieurs candidats décrits un à un, `item_descriptions` ; 160 px = 85, 128 px = 40, 80 px x 16 = 45) | 170 | intégré, fil « Faire avancer l'âge du bronze » |
| 4 | Bêtes de face et de dos (marche, fuite ; repos = image de rotation) pour 14 des 17 bêtes, `faune_vues.py` puis `integrer_faune.py` ; environ 3 générations par animation et par bête. Camp : 22 éléments (huttes d'herbes et d'os, séchoir, palissade, puits, menhir… ; `camp_pro.py`, objets pro 84 et 168 px) ; 145 icônes de ressources 20 px (`icones_pro.py`, lots de 64, anciennes gardées dans `bruts/icones_avant/`) | 165 | intégré, PR 81 |
| Cinématique (22/12) | 20 décors 1104x456 au pixel fin (`cinematique_pl.py` : vue d'ensemble `generate-image-v2` 688x284 d'après l'ancien dessin, puis deux moitiés 576x456 cousues ; 75 par décor, 50 pour une variante de nuit) ; 9 figurants animés (`figurants_pl.py`) ; train, charrette, fusée (`create-image-pixen`, 1 chacun) | ≈ 1 800 | film envoyé à Axel, pose par `integrer_cinematique.py` |
| 5 | Foyers sans flammes et pierres de devant, ressources au sol, 30 tas de feuilles (une description par forme), carcasses, potager (`lots_pro.py` + `commandes/lot5_*.py`). Flammes en /vfx essayées (lite 1, pro 6) : moins belles que les nôtres, non gardées | 57 | 22/12 |
| 6 | Roches à miner : 41 bases pro (flancs gris, sombres, grès, granite ; blocs ; craie ; graviers d'étain), feuilles vues de dessus par `roches_pl.py` (veines de `assets_flancs_carte.py`, entaille d'épuisement texturée avec le grain de la roche). Un « état » d'objet PixelLab (/objects/{id}/states) coûte environ 12 : trop cher pour les étapes | ≈ 130 | 22/12 |
| 7 | Réserves du camp vide/moyenne/pleine et parois peintes par `etats_pixen.py` (edit-image-pixen, 1 l'image, la composition reste), poissons (nage par ondulation), stalagmites, colonnes, parois ornées, puits de jour, sortie de grotte, couches, établi | 67 | 22/12 |
| Oiseaux | 8 oiseaux (`oiseaux_pl.py`) : personnage v3 sans squelette (template « custom ») repos et marche, second personnage ailes déployées vu de côté pour le vol | ≈ 70 | 22/12 |
| 8-10 | Abri, tente, maison + intérieurs (pixen « toit ôté »), campements abandonnés fouillés ; ours, lion, mammouth face/dos ; 31 traces (`lot9_traces.py`, data/traces « variantes_carte ») ; entrées de grotte, 8 bâtiments Antiquité/Moyen Âge. Radeau et pirogue écartés (dessinés en biais) | ≈ 140 | 22/12 |
| 11-13 | 14 icônes de ressources, ressources posées dans l'atelier (75, l'autre aspect en miroir), 16 taches de sol en tuiles de Wang (`nappes_demandes.py`, `nappes_pixellab.py`, liste « nappes_wang ») dont 6 gardées (les autres faisaient un damier), 40 icônes d'interface figuratives (`lot13_ui.py`) | ≈ 90 | 22/12 |


Décors de cinématique, à savoir : `generate-image-v2` garde très bien la composition d'une image donnée en
référence. Un objet étranger ou un raccord de ciel s'efface avec `inpaint-v3` (512 px, 25 générations) : c'est
fait pour `monde`, `clairiere_aube`, `bouche` et `cite_jour` (tour de Mésopotamie ôtée), ne pas relancer « coudre » sur ces quatre-là. Passer l'autre moitié
en deuxième référence accorde les ciels, mais recopie parfois ses objets (falaise en double) : jamais pour une foule (« PEUPLES »). Le niveau 2
(depuis le 22/12) laisse passer plusieurs demandes à la fois.

Bataille de 1806 (retour d'Axel : « une image posée sur le fond ») : la foule et les canons sont peints DANS le décor
(`armee`, `batterie`, `apres`), et ce sont des morceaux de cette peinture que le jeu fait bouger, sans dessin de plus :
« decoupe » (canon qui recule, homme qui marche), « foule » (rangs repris homme par homme, jetés de côté par les
« chocs »), « drapeau », « boulets ». Points et zones sont en pixels du décor. Explosions, souffle des canons et fumée
de la fusée : `outils/assets_cinematique.py` (`explosions`, `panache`), joués par « une_fois ».

Objets (peau de l'atelier, livre, sac) : un objet = un seul dessin. La pièce de la peau (`au_sol`, premier aspect) est
la source ; `outils/dessins_objets.py` en tire le dessin du livre, celui du sac et l'icône de 20 px, puis
`outils/outils_en_main.py` l'outil tenu en main. Ne plus redessiner une icône à part (`icones_pro.py integrer` les
écraserait). Lot 15 : `create-image-pixen` tient très bien une planche de neuf objets nommés (3 x 3, 208 px) pour
**une seule génération**, contre une vingtaine pour un lot pro : à préférer pour les petits objets.
