# Du campement à la cité

Demandes d'Axel du 23/12 : « il y a un moment où on passe à de la gestion de cité, et plus juste un
personnage qui se balade et qui construit trois petits bâtiments » ; une cité autonome, avec des ouvriers
et des paysans ; une transition en trois temps.

## Les trois étapes

1. **Préhistoire** : on joue son personnage, chaque bâtiment se pose à la main. Rien ne change.
2. **Antiquité, dès le bronze maîtrisé** (fait, 23/12) : on garde son personnage, mais la construction passe
   par une vue d'en haut, « un peu comme si on était un dieu ». La cité vit seule.
3. **Plus tard** (à faire, moment à confirmer avec Axel, Moyen Âge supposé) : on gouverne sans personnage
   incarné ; le titre change au fil du temps (chef, roi, empereur, maire), un héritier succède au dirigeant,
   des expéditions partent chercher les matériaux.

## Étape 2 en jeu

- **Naissance** : le bronze maîtrisé et le feu de la tribu allumé, une vingtaine d'habitants s'installent, avec
  leurs vivres ; un premier quartier et des champs se tracent seuls au meilleur endroit près du feu. Une
  partie déjà passée au bronze reçoit sa cité en la rouvrant.
- **Habitants** : comptés, pas nommés. La tribu (les membres nommés) reste à part et mange aussi le grain de la
  cité quand le sien manque. Quelques dizaines de passants au plus se voient dans les rues, les champs et
  sur les chantiers.
- **Bouton Bâtiments (touche B)** : la caméra s'élève. On se promène en tirant le sol ou avec les touches de
  marche, on zoome à la molette ou à deux doigts. La barre du bas donne les habitants, les places, les
  jours de vivres, les matières, et une phrase dit ce qui freine la cité.
- **Quartiers** : Maisons, Champs, Ateliers. On trace un rectangle ; il se découpe en parcelles et en rues.
  Les parcelles vertes ou claires seront bâties, les rouges non (eau, grotte, falaise, bâtiment). Un simple toucher
  pose une seule parcelle. Les arbres sont abattus quand le chantier commence.
- **Bâtiments** : la fenêtre d'avant, pour les grands bâtiments ; ils se posent dans toute la cité et les
  bâtisseurs les montent d'abord, avec les matières de la cité puis celles de la tribu.
- **Métiers** : paysans, bâtisseurs, bûcherons, carriers, artisans (briques), scribes (écriture). La cité se
  répartit seule ; le joueur peut fixer un nombre, « auto » le rend.
- **Croissance** : il faut de l'eau, des vivres d'avance et des toits ; un plafond par savoir (150 au bronze,
  400 avec l'écriture, 800 avec les lois, 1 500 avec l'alphabet, 3 000 avec l'aqueduc, 6 000 avec les thermes).
  Sans vivres, les habitants s'en vont peu à peu.
- **Marcher** (ou Échap) ramène au personnage. On peut traverser la ville à pied.

## Où c'est écrit

`data/cite.json` (tous les nombres, métiers, quartiers, textes), `scripts/cite.gd` (compte et dessin),
`scripts/rues.gd`, `scripts/passant.gd`, `scripts/vue_cite.gd` (vue d'en haut, fenêtre des métiers). L'état est dans
`Etat.cite`, sauvegardé avec la partie. Vérifier : `tests/test_cite.gd`, `tests/capture_cite.gd`.

## Rythme voulu

Une journée dure 6 minutes. En suivant les conseils de la barre d'en haut, une cité compte environ 110 habitants après
30 minutes, 350 après une heure et 1 500 après deux heures, si les savoirs suivent. Sans rien tracer, elle s'arrête vers
50 habitants, sans mourir. Le conseil « trace des champs » ne vient que si les champs tracés ne suffisent pas.
