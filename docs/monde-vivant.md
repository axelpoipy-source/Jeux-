# Monde vivant

Demande d'Axel (21/12) : « plus on avance dans le temps, plus il y a de petites tribus dans le monde,
rares au début puis de moins en moins rares ; à l'Empire romain, des villages, des villes, des
routes avec des marchands. Il faut que le jeu soit vivant, que ça évolue en même temps que le
personnage et sa propre ville. » Puis : « pas d'un coup : les tribus qui étaient là évoluent petit
à petit, en même temps que notre village. Si on débloque le commerce, il y a des marchands ; si on
débloque la hache en bronze, les autres villes ont des ouvriers avec des haches en bronze. »

## Règles (données : `data/monde_vivant.json`, objets : `data/objets/monde_vivant.json`)

- **Éveil** : rien avant le premier feu de la tribu du joueur (seuls les rares nomades errent).
- **Apparition** : le monde est découpé en territoires (5 x 5 morceaux) ; chacun a une place tirée
  de la graine et un rang. La part des territoires habités croît avec les savoirs maîtrisés et le
  temps (`apparition`) ; un territoire s'habite quand elle dépasse son rang. Environ 1 sur 10 au
  premier feu, 7 sur 10 à la fin de l'Antiquité.
- **Croissance** : chaque palier (`paliers`) suit un savoir du joueur, dans l'ordre de l'histoire
  (test). Chez chaque voisin il arrive après un délai propre (0,4 à 3,5 jours, tiré de la graine) ;
  un voisin né tard rattrape son retard palier après palier. Un palier ajoute ou remplace des
  bâtiments (abris → tentes → maisons de torchis → maisons de briques), des habitants, change l'outil des ouvriers, ouvre les routes
  ou les marchands. Les grands paliers (agora, thermes, fontaine…) ne vont qu'aux établissements
  importants (`importance_min`).
- **Stades** : campement, hameau, village, ville (selon le nombre de bâtiments) ; le joueur est
  averti quand il en découvre un ou le revoit grandi.
- **Enceinte** : un palier entoure le village d'une palissade fermée, avec une porte là où passe chaque
  route (`scripts/enceinte.gd`, le même système que celle du joueur).
- **Jamais sous les yeux** : un établissement se refait seulement hors de vue ; les convois
  naissent hors de vue.
- **Ouvriers** : un adulte sur deux abat les arbres proches avec l'outil du dernier palier (biface,
  hache polie, hache de bronze, hache de fer), dessiné dans la main comme pour le joueur.
- **Routes** : avec la roue, chaque établissement se relie à ses deux voisins les plus proches (et
  au camp du joueur) ; la route se trace des deux bouts vers le milieu en deux jours ; elle devient
  pavée avec la voie pavée. Avec le commerce de l'étain, un convoi (marchand + chevaux de bât) va et
  vient sur chaque route, deux avec la monnaie ; on l'aborde pour échanger. Les grands villages ont
  un comptoir.
- **Relations** : cadeaux, commerce, alliances et guerre avec eux, une fois la cité née : `docs/diplomatie.md`.
  Les plus grands dressent une caserne.

Sauvegarde : seuls l'instant de l'éveil, les dates de maîtrise des savoirs et les stades déjà
annoncés sont gardés ; tout le reste se recalcule (`scripts/monde_vivant.gd`).
Test : `tests/test_monde_vivant.gd`. Captures : `tests/capture_monde_vivant.gd`.
