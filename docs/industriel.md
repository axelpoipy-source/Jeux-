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
Vérifier : `tests/test_industriel.gd`, `tests/capture_industriel.gd` (falaise, ville, fenetres).

## Savoirs, dans l'ordre de l'arbre

| Savoir | Date | Vient de | Ce qu'il faut en plus | Ce qu'il apporte |
|---|---|---|---|---|
| Houillère | vers 1600 | haut fourneau | trouver la houille | la mine, les mineurs |
| Lunette astronomique | 1609 | lunettes | | l'observatoire |
| Méthode expérimentale | vers 1660 | lunette astronomique | | tous les savoirs coûtent 15 % de moins |
| Assolement de quatre ans | vers 1730 | assolement de trois ans | | la terre ne se repose plus : un quart de récolte en plus |
| Fonte au coke | 1709 | houillère | | le haut fourneau au coke, les fondeurs |
| Pompe à feu | 1712 | houillère | | la pompe à feu : les mineurs rapportent moitié plus |
| Machine à vapeur | 1769 | pompe à feu | bâtir une pompe à feu | l'âge industriel : usines, ateliers de machines, maisons ouvrières |
| Métier à tisser mécanique | 1785 | machine à vapeur | | la filature |

## Bâtiments

| Bâtiment | Qui le pose | À quoi il sert |
|---|---|---|
| Houillère | le joueur | 12 mineurs ; à la main, 2 bois d'étai donnent 5 houilles |
| Pompe à feu | le joueur, une seule | vide l'eau des mines : mineurs × 1,5 ; son balancier bouge |
| Observatoire | le joueur, un seul | scribes × 1,25, état de la tribu + 1 par jour |
| Haut fourneau au coke | le joueur | 12 fondeurs ; 3 hématites et 2 houilles donnent 4 fers |
| Atelier de machines | rue d'usines | 18 artisans, de l'outillage |
| Filature | rue d'usines | 24 artisans, de l'étoffe |
| Maison ouvrière (7 dessins) | rue de maisons | 40 habitants ; remplace peu à peu les colombages |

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

## Matière

La **houille** se casse dans les falaises à lits noirs des collines et des montagnes, reconnues après le haut
fourneau (`rencontres.groupes` « filon_houille », dernier de la liste : les anciens mondes gardent leur décor en
place). Une expédition aux mines en rapporte aussi. Le coke n'est pas une matière à part : il se fait dans les fours
accolés au haut fourneau.

## Choix faits à la place d'Axel

- L'onglet s'appelle « Temps modernes et industrie » : la lunette et la houillère sont trop tardives pour le Moyen Âge, trop anciennes pour la vapeur.
- Une usine n'ouvre son chantier que si la cité sait se procurer du fer : les bâtisseurs ne restent jamais bloqués.
- Les maisons ouvrières logent 40 personnes, pour que la ville grandisse sans s'étaler sans fin.
- Les villes voisines s'industrialisent aussi, un peu après le joueur.
- Pas encore de pollution, de grèves ni de travail des enfants dans les règles ; les fiches en parlent.

## Suite prévue

1. Chemin de fer à tracer du doigt, acier Bessemer, pile électrique, télégraphe, vaccination, puits de pétrole, dynamo,
   navire à vapeur, éclairage au gaz. La dynamo mène à l'électricité, premier savoir de l'ère contemporaine.
