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
| Objet de décor détouré | `POST /v2/map-objects`, `create-image-pixen` | ≈ 1 |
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
- Héros : `anims_heros.py` (demandes), `integrer_heros.py` (feuilles `sprites/heros_pl*.png`, profil = est).
- Sols : `sols_demandes.py` (un jeu de Wang standard par terrain) puis `sols_pixellab.py` : trait de
  séparation effacé, couleurs accordées à la palette du terrain (appariement de clarté par variante), planche
  masques x codes de Wang. En jeu, `GenerateurCarte.variante_sol` tire les coins de chaque case de la graine :
  plus de motif répété.

## Lots

| Lot | Contenu | Générations | État |
| --- | --- | --- | --- |
| 1 | Héros 8 directions + 11 animations ; sols de 9 terrains | 82 | avant/après envoyé à Axel le 18/12 |
| Antiquité | Caravanes de marchands (3), comptoir, charrettes (2), canal, bas fourneau, four de fondeur, scories (2), 12 objets d'atelier, lingots (`antiquite_pl.py` : objets pro à plusieurs candidats décrits un à un, `item_descriptions` ; 160 px = 85, 128 px = 40, 80 px x 16 = 45) | 170 | intégré, fil « Faire avancer l'âge du bronze » |
