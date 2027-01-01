# Temps modernes et révolution industrielle

Suite de `docs/moyen-age.md`, après l'imprimerie et les caravelles (1492). Quatrième onglet de l'arbre,
« Temps modernes et industrie » (âge `industriel` de `data/technologies/branches.json`) : il va de la houillère
à la machine à vapeur, puis au métier mécanique. L'âge commence pour de bon avec la **machine à vapeur** : annonce,
quartier des usines, maisons de brique, cité jusqu'à 9 000 habitants.

Réglages, sans code : `data/technologies/temps_modernes.json` et `industriel.json`, `data/objets/industriel.json`,
`data/recettes/industriel.json`, `data/ressources/industriel.json`, `data/cite.json` (quartier « usines », métiers
« mineur » et « fondeur », « refonte »), `data/fiches/`. Dessins : `outils/assets_industrie.py` (puis
`dessins_objets.py`, `assets_chantiers.py`, `assets_perils.py`, `emprises.py`).
Interface : `outils/assets_victorien.py` ; tenues : `outils/assets_tenues_epoque.py`, `assets_vetements.py`.
Fin du siècle : `outils/assets_fin_industrie.py` (bâtiments, appelé par `assets_industrie.py`), `outils/assets_train.py`
(rails, trains), vapeur à roues dans `outils/assets_marine.py` et `assets_naufrages.py`.
Vérifier : `tests/test_chemin_de_fer.gd`, `tests/capture_chemin_de_fer.gd`, `tests/test_industriel.gd`, `tests/capture_industriel.gd` (falaise, ville, fenetres).

## Savoirs, dans l'ordre de l'arbre

| Savoir | Date | Vient de | Ce qu'il faut en plus | Ce qu'il apporte |
|---|---|---|---|---|
| Houillère | vers 1600 | imprimerie | trouver la houille | la mine, les mineurs |
| Lunette astronomique | 1609 | lunettes | | l'observatoire |
| Méthode expérimentale | vers 1660 | lunette astronomique | | tous les savoirs coûtent 15 % de moins |
| Assolement de quatre ans | vers 1730 | assolement de trois ans | | la terre ne se repose plus : un quart de récolte en plus |
| Fonte au coke | 1709 | houillère | | le haut fourneau au coke, les fondeurs |
| Pompe à feu | 1712 | houillère | | la pompe à feu : les mineurs rapportent moitié plus |
| Machine à vapeur | 1769 | pompe à feu | bâtir une pompe à feu | l'âge industriel : usines, ateliers de machines, maisons ouvrières |
| Métier à tisser mécanique | 1785 | machine à vapeur | | le tissage mécanique |
| Vaccination | 1796 | méthode expérimentale | | l'hôpital ; les maladies frappent moins fort |
| Pile électrique | 1800 | machine à vapeur | | le cabinet de physique |
| Navire à vapeur | 1807 | machine à vapeur | | le vapeur à roues, au port |
| Chemin de fer | 1830 | machine à vapeur | | la gare, les rails tirés du doigt, les trains |
| Télégraphe | 1837 | pile électrique | | le bureau du télégraphe, les poteaux le long des rails |
| Acier Bessemer | 1856 | fonte au coke | | l'aciérie, l'acier |
| Puits de pétrole | 1859 | acier Bessemer | | le puits de pétrole, les foreurs, le pétrole des lampes |
| Dynamo | 1871 | télégraphe | | la halle aux dynamos ; ouvre l'électricité, premier savoir de l'époque contemporaine |

## Bâtiments

| Bâtiment | Qui le pose | À quoi il sert |
|---|---|---|
| Houillère | le joueur | 12 mineurs ; à la main, 2 bois d'étai donnent 5 houilles |
| Pompe à feu | le joueur, une seule | vide l'eau des mines : mineurs × 1,5 ; son balancier bouge |
| Observatoire | le joueur, un seul | scribes × 1,25, état de la tribu + 1 par jour |
| Haut fourneau au coke | le joueur | 12 fondeurs ; 3 hématites et 2 houilles donnent 4 fers |
| Machine à vapeur | le joueur | 60 chevaux pour 3 houilles par journée ; son volant tourne, un arbre de transmission en part |
| Atelier de machines | rue d'usines | 18 artisans, de l'outillage |
| Tissage mécanique | rue d'usines | 24 artisans, de l'étoffe |
| Gare | le joueur | les trains partent d'ici, vers un arrêt au bout des rails (`docs/transports.md`) |
| Hôpital | le joueur | plus de nouveaux venus (× 1,12), état de la tribu + 1 par jour, maladies moins graves |
| Cabinet de physique | le joueur | scribes × 1,2 |
| Bureau du télégraphe | le joueur | caravanes × 1,12, défense × 1,12, chantiers × 1,05 |
| Aciérie | rue d'usines, ou le joueur | 2 fers et 1 houille donnent 2 aciers |
| Puits de pétrole | le joueur | 8 foreurs ; à la main, 1 bois donne 3 pétroles |
| Halle aux dynamos | le joueur | matières × 1,12, chantiers × 1,1 ; lumière blanche la nuit |
| Maison ouvrière (7 dessins) | rue de maisons | 40 habitants ; remplace peu à peu les colombages |

### La force de la vapeur (Axel, 01/01/2027 ; `data/vapeur.json`, `scripts/vapeur.gd`)

« Des moteurs à charbon poussés par la vapeur pour entraîner des arbres et transmettre le mouvement, comme à l'époque. »

- L'**arbre de transmission** se tire du doigt depuis une machine à vapeur (Route, puis Arbre), sur des colonnes de fonte ; ses courroies descendent vers chaque atelier qu'il longe, à moins de 56 unités. Un fer et un bois pour quatre pas.
- Un atelier entraîné travaille moitié plus vite, celui de la cité comme celui du joueur. Sans courroie, il va à son pas : rien de ce qui marchait ne s'arrête.
- Demande : atelier de machines 10 chevaux, tissage 15, aciérie 15, forge et draperie 4. L'arbre en mange 2 tous les 100 unités.
- Même fenêtre que l'électricité : allumer, éteindre, débrayer, réserve de houille. Une machine que rien n'attend ne brûle rien.

Les cheminées fument de jour (`flammes.json` « fumee_usine ») ; la fumée prend la lumière du moment.

## Allure et vêtements (deuxième tranche)

- **Fenêtres** : fonte rivetée, tuyaux de laiton, roues dentées aux coins, papier peint vert à rinceaux, manomètre
  au fronton (`outils/assets_victorien.py`, `branches.json` « interface » de l'âge).
- **Arbre des savoirs** : un plan d'ingénieur au trait blanc sur bleu, tendu sur un mur de brique ; machine à
  balancier, engrenages, locomotive, régulateur, ballon.
- **Atelier** : un tablier de cuir piqué, tendu sur le sol noirci de la fabrique ; assiettes d'émail.
- **Tenues** dès la machine à vapeur : chemise, gilet, pantalon et casquette ; robe et tablier blanc ; caban et châle
  l'hiver ; bretelles pour les enfants. Quelques hommes portent le haut-de-forme. Équipages des navires compris.
- **À coudre soi-même** au métier à tisser, après le métier mécanique, avec moins de fibres qu'avant : chemise et
  gilet (corps), redingote (épaules), haut-de-forme (tête).

## Chemin de fer

Depuis la vue du ciel, au-dessus du bouton « Route » : on pose le doigt près de la gare et on tire les rails jusqu'à
la houillère, au haut fourneau, au puits de pétrole ou à un village voisin. Les terrassiers posent la voie peu à peu et dégagent les arbres ; un
train part dès qu'elle est finie, avec sa fumée et ses wagons. Depuis le 01/01/2027, ses wagons portent vraiment les
matières et se composent dans la fenêtre de la gare (`docs/transports.md`). Une voie
franchit l'eau sur un pont déjà bâti. Réglages : `data/cite.json` « voie_ferree », logique
`scripts/voies_ferrees.gd`. Une fois le bureau du télégraphe bâti, des poteaux et leurs fils suivent les rails.

## Vapeur à roues

Un navire marchand de plus au port : 260 de cale (la caraque : 140), le plus rapide de tous, 70 bois, 18 fers et
12 houilles. Ses roues battent l'eau, sa cheminée fume en route. Il a ses trois naufrages, et les voisins viennent
commercer avec le leur.

## Matière

La **houille** se casse dans les falaises à lits noirs des collines et des montagnes, reconnues après le haut
fourneau (`rencontres.groupes` « filon_houille », dernier de la liste : les anciens mondes gardent leur décor en
place). Une expédition aux mines en rapporte aussi. Le coke n'est pas une matière à part : il se fait dans les fours
accolés au haut fourneau. L'**acier** sort de l'aciérie ; le **pétrole** du puits, il éclaire les maisons (bien de la
cité : le savoir avance un peu plus vite). Tous deux serviront surtout à l'époque contemporaine.

## Choix faits à la place d'Axel

- L'onglet s'appelle « Temps modernes et industrie » : la lunette et la houillère sont trop tardives pour le Moyen Âge, trop anciennes pour la vapeur.
- Une usine n'ouvre son chantier que si la cité sait se procurer du fer : les bâtisseurs ne restent jamais bloqués.
- Les maisons ouvrières logent 40 personnes, pour que la ville grandisse sans s'étaler sans fin.
- Les villes voisines s'industrialisent aussi, un peu après le joueur.
- Pas encore de pollution, de grèves ni de travail des enfants dans les règles ; les fiches en parlent.
- Les rails se tirent du doigt, jamais proposés ni tracés d'avance, comme les routes.
- Pas d'éclairage au gaz : l'époque contemporaine a ses réverbères électriques, deux éclairages publics se gêneraient.
- Le vaccin part de la méthode expérimentale : on peut l'apprendre sans attendre les usines. La pile, elle, suit la machine à
  vapeur (27/12) : on n'atteint plus l'électricité sans être passé par l'imprimerie puis par la vapeur, et chaque savoir
  ne demande toujours que celui d'avant.
- Le vapeur ne porte pas de canons : la guerre sur mer reste aux galions jusqu'aux navires de l'époque contemporaine.

## Rythme (27/12)

Deux parties automatiques menées à la victoire ont montré une ère industrielle de dix minutes, puis des milliers de
points de savoir inutiles. Réglé dans `data/technologies/branches.json` « points_savoir » :

- prix des quatre dernières époques relevés (« prix_par_epoque » : 34, 64, 68, 130 au lieu de 24, 28, 32, 40) ;
- après l'imprimerie, les scribes n'entassent plus : avec assez d'avance, ils travaillent ailleurs
  (« scribes_reserve_apres ») ;
- la dynamo suit le télégraphe : un savoir de plus sur le chemin de l'électricité.

Le Moyen Âge et les âges d'avant ne changent pas.

Mesuré en rejouant la même ville (graine 7, reprise à 90 minutes, deux parties de chaque) : de la machine à vapeur à
l'électricité, 10 minutes avant, 19 à 20 après ; l'électricité vient à 124-126 minutes au lieu de 113. Reprise à
170 minutes, la ville de 40 000 habitants garde moins de 80 points en réserve (plus de 2 000 avant).
Pour revenir en arrière : « note_industrie » du même bloc.

### Petites cités (27/12)

Mesuré ensuite : une cité de 1 100 à 2 100 habitants mettait 93 à plus de 106 minutes de la vapeur à l'électricité,
presque tous ses points venant de quelques scribes. Dès la machine à vapeur, les livres imprimés circulent
(« livres_d_ailleurs » dans `branches.json`, `cite._trouvent`) : une cité qui a peu de scribes comble une part de son
retard, une très grande n'y gagne rien, et plus de scribes trouvent toujours plus. Après : 53 et 70 minutes. Une cité de
4 400 habitants passe de 55 à 47 minutes ; à 6 000, rien ne change jusqu'à la dynamo.
« part » règle l'aide (0 : comme avant ; 0,9 effaçait tout avantage des grandes villes).

## Et après

La dynamo ouvre l'électricité (`docs/moderne.md`). Restent possibles ici, sans urgence : cuirassé, pont métallique,
grands magasins, photographie.
