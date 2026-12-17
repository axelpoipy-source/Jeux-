# Dette technique et approximations volontaires

Consigner ici toute approximation volontaire (voir CLAUDE.md §8). Une ligne par entrée.

| Date | Élément | Approximation | À faire |
|------|---------|---------------|---------|
| 2026-12-16 | `project.godot` | Godot 4.4 retenu par décision (Axel a délégué le choix). | Vérifier à la première ouverture dans l'éditeur. |
| 2026-12-17 | Pont vers l'Antiquité | Le bronze n'exige que le cuivre ; l'étain est ignoré. | Ajouter l'étain comme ressource commerciale au début de l'Antiquité. |
| 2026-12-17 | Coûts et durées de l'arbre | Valeurs de départ non mesurées. | Recalibrer en phase 3 sur les playtests. |
| 2026-12-17 | Palettes des âges suivants | Seule la palette de la préhistoire est fixée. | Fixer chaque palette au début de la tranche de son âge. |
| 2026-12-17 | Assets | Sprites et fonds provisoires dessinés en code (`outils/generer_assets.py`). | Remplacer par du pixel art fait main (Claude, pack ou artiste) avant la sortie. |
| 2026-12-17 | Étude | Le temps d'étude d'une technologie avance en arrière-plan : le seul humain n'est pas immobilisé. | Affecter un chercheur quand la tribu aura plusieurs membres (phase 2). |
| 2026-12-17 | Objectifs JSON | Les objectifs sont des objets `{id, libelle, evenement, quantite}` et non de simples chaînes comme dans l'annexe B. | Mettre l'annexe B à jour si Axel valide ce format. |
| 2026-12-17 | Temps | Pas de saisons ni de cycle jour-nuit ; repousses et traces comptées en secondes. | Saisons et jour-nuit en phase 2 (monde réactif). |
| 2026-12-17 | Tribu | Les membres autonomes boivent, mangent et flânent près du camp, mais ne travaillent pas seuls. | Tâches assignables (cueillir, couper, chasser) en phase 2. |
| 2026-12-17 | Faune | Les lapins ne réapparaissent pas ; ils errent sans fuir. | Réapparition par le seed et état « fuite » en phase 2. |
| 2026-12-17 | Fonds | Pas de couche de cadrage au premier plan. | L'ajouter en phase 2 avec la banque de fonds étendue. |
| 2026-12-17 | Exports | Préréglages Windows, Linux, Web et Android écrits mais jamais exportés ici (modèles d'export non installés) ; Android sans clé de signature. | Tester chaque export ; créer la clé de signature Play Store (à garder hors du dépôt). |
| 2026-12-17 | Audio | Aucun son. | Première passe audio en phase 3. |
| 2026-12-17 | Écrans mobiles | Mise à l'échelle entière : sur certains téléphones, bandes noires autour de l'image. | Étudier une échelle adaptée au mobile qui reste nette (phase 4, démo). |
| 2026-12-17 | Tribu | La gestion collective (état de la tribu, bilan par jour) s'active dès 3 membres, faute de sédentarisation dans le jeu. | La déclencher par la technologie de sédentarisation (poterie) quand l'arbre complet sera en place. |
| 2026-12-17 | Fonds | Jointures sans brume : si deux segments déclarés incompatibles se suivent, la liaison est nette. | Ajouter les segments de transition manquants (collines, rivière) pour que chaque changement de biome ait sa lisière dessinée. |
| 2026-12-17 | Faune | Gros gibier non chassable tant que la sagaie (déblocage `chasse_distance`) n'est pas dans les données ; aucun animal dangereux (sanglier qui charge, loup) ; pas de troupeaux qui se déplacent ensemble ; sprites des grands animaux simples (tête qui flotte un peu en broutant). | Ajouter la sagaie à l'arbre en phase 2, comportements « agressif » et « troupeau », retouche des sprites. |
| 2026-12-17 | Climat | Pas encore de banquise ni de saisons : le froid n'existe que sur les collines. Les vêtements ne se voient pas sur les personnages ; ils restent au stock et ne s'usent pas. | Biome banquise et hiver avec le monde sans fin ; sprites vêtus ; usure des vêtements. |
| 2026-12-17 | Assets | Les anciens arbres, buissons, rochers et herbes de la tranche 0 sont remplacés par la bibliothèque ; leurs fonctions de dessin restent dans `outils/generer_assets.py` et recréeraient des fichiers orphelins si on le relance. | Retirer ces fonctions du générateur. |
| 2026-12-17 | Saisons | Les arbres gardent leurs feuilles en hiver (enneigées) ; le calendrier des saisons (8 jours) et l'âge des personnages (1 an = 96 s) ne sont pas unifiés. | Branches nues en hiver ; unifier l'année. |
| 2026-12-17 | Météo | Pas de son (pluie, tonnerre) ; la pluie ne remplit pas les points d'eau ; s'abriter n'existe pas encore (pas de huttes) ; le feu de foudre est un feu de camp ordinaire. | Sons d'ambiance ; abris avec les huttes ; mares qui se remplissent. |
| 2026-12-17 | Oiseaux | Les oiseaux sont du décor : pas de chasse à la fronde ; pas de vols migrateurs ; le héron n'est pas lié à la position exacte de l'eau. Le poisson n'a pas d'ombre sous l'eau. | Fronde et chasse aux oiseaux ; vols en V aux changements de saison. |
| 2026-12-17 | Interface | Les messages importants (technologie éclairée, foudre) ne sont plus qu'un compteur sur la bulle : un joueur novice peut les manquer. | Tutoriel léger au premier lancement ; mettre en valeur la bulle quand une technologie s'éclaire. |
| 2026-12-17 | Prédateurs | On ne peut pas encore tuer un prédateur (il faudra la sagaie) ; pas d'animation d'attaque ni de flash quand l'homme est mordu ; les membres autonomes ne fuient pas d'eux-mêmes. | Sagaie, animation de morsure, réflexe de fuite vers le feu. |
| 2026-12-17 | Grottes | On n'entre pas dans la grotte (pas d'intérieur) ; la peinture n'a pas encore d'effet de jeu au-delà de la fiche (moral, transmission du savoir). | Intérieur de grotte en vue de côté ; effet sur le moral de la tribu quand le besoin « bonheur » existera. |
| 2026-12-17 | Biomes | Le monde ne fait encore que 21 segments : avec neuf biomes, tous ne paraissent pas dans chaque partie. La toundra jouxte la prairie (pas encore de gradient de climat). Les transitions ont une petite marche dans les lointains. Mammouth et buffle aux sprites simples. | Monde sans fin en zones climatiques ; retouche des transitions et des grands animaux. |
| 2026-12-17 | Vent | Le vent plie le sprite entier en cisaillement (pied fixe) : les feuilles ne frémissent pas une à une. Le sens du vent ne change qu'à chaque période de météo. | Feuillages animés à la nouvelle résolution ; girouette, fumée du feu couchée par le vent. |
| 2026-12-17 | Poissons | Dessins provisoires (seront redessinés en 960×540) ; pas de saut hors de l'eau ; on pêche depuis la rive sans viser un poisson précis. | Sauts, bancs de sardines, pêche à la ligne. |
| 2026-12-17 | Lointain | La bande lointaine est calculée au lancement pour la largeur d'écran du moment : après un redimensionnement, les biomes lointains sont un peu décalés. | La recalculer au changement de taille. |
| 2026-12-17 | Monde sans fin | Les continents explorés restent tous en mémoire (rien n'est déchargé) ; la bande lointaine déborde d'un écran aux bouts du monde chargé et se superpose à celle du continent suivant quand il naît. | Décharger les continents lointains (en gardant l'état de leurs objets) si la mémoire devient un problème sur mobile. |
| 2026-12-17 | Eau | Les embarcations ne s'usent pas, ne se perdent pas et servent à tous les membres à la fois ; pas d'animation de pagaie ; pas de tempête en mer. Le pont n'a pas de sprite : il est dessiné en code (couleurs en données). | Embarcation portée par un membre, usure, tempêtes ; sprite de pont. |
| 2026-12-17 | Montagne | Pas de cols ni de passages impraticables : la pente reste franchissable partout. Les cascades et sources chaudes ne laissent pas de trace dans le sol. | Cols et escalade quand le minage et les outils seront en place. |

