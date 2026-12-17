# Plan de développement de L'Aube des Âges

Plan opérationnel du projet. Il découpe le développement en phases avec objectifs, livrables et critères de fin. Chaque phase se termine par un état jouable et testable, jamais par un chantier à moitié ouvert. Les durées sont exprimées en semaines de travail effectif, à recalibrer après la phase 1.

## 1. Principes de conduite

- Tranches verticales : chaque phase livre une boucle complète de jeu, même minimaliste, plutôt qu'un système horizontal fini. Un jouable médiocre mais entier vaut mieux qu'un système brillant isolé.
- Data-driven : l'arbre technologique, les objets interactifs, les segments de fonds et les événements vivent dans des fichiers JSON. Le code ne change pas quand le contenu change.
- Un seul poste de code : Claude Code, encadré par un fichier CLAUDE.md de conventions à la racine du projet.
- Validation visuelle à chaque étape qui touche l'image : la direction artistique est un garde-fou, pas une option.
- Le seed décide : tout ce qui est généré (monde, placement des fonds, éléments préfabriqués) est reproductible par graine et testé par script.

## 2. Phase 0 — Cadrage (1 à 2 semaines)

Objectif : ne pas commencer à coder sans les trois documents qui débloquent la tranche 0.

Livrables :
- Fichier CLAUDE.md à la racine du projet : conventions de code, arborescence Godot (scenes, scripts, data, assets), interdits (pas de logique d'arbre dans le code, pas de tuiles hors palette, pas d'aléatoire sans seed).
- Liste des segments de fonds de la tranche 0 : plaine (2 variantes), collines (2), rivière (1), transitions (2), avec points d'ancrage.
- Table de référence des éléments préfabriqués de la tranche 0 (asset, plan, animation, action, ressource, épuisement), à partir de la liste d'exemples validée.
- Décisions actées : événements aléatoires (présents ou non en tranche 0), modèle de sauvegarde (seed + état du camp + fragments de savoir).

Critère de fin : les trois documents existent et sont cohérents entre eux.

## 3. Phase 1 — Tranche 0 : le prototype (4 à 6 semaines)

Objectif : une partie minimale mais complète, jouable au clavier, qui prouve la boucle produire, découvrir, débloquer.

Périmètre :
- Génération du monde : un monde par seed, assemblage aléatoire des segments de fonds, bande de sol avec profils plaine, collines, rivière, test de validité du seed par script.
- Un humain animé : marche (4 à 6 frames), idle (2 frames), une action (ramasser).
- Un cycle de production : le silex au sol se ramasse, le feu se fait avec bois et silex, le feu cuisine la viande, manger et boire au point d'eau.
- Deux technologies en quatre états : taille du silex et maîtrise du feu (cachée, éclairée, en apprentissage, maîtrisée), avec fiches de savoir.
- Sauvegarde minimale : le seed et l'état du camp se rechargent.
- Interface minimale : barres de besoins (eau, nourriture), fiche de savoir, menu de pause.

Critères de fin (démo interne) :
- Une partie de 10 minutes se joue du premier humain au feu de camp cuisinant.
- Le même seed redonne exactement le même monde.
- L'arbre se lit entièrement dans le JSON ; ajouter une technologie ne demande aucune modification de code.

## 4. Phase 2 — Préhistoire complète (8 à 12 semaines)

Objectif : la boucle longue de la préhistoire, conformément à l'arbre technologique validé.

Périmètre, par ordre de dépendance :
1. Population et tribu : rencontres en exploration, naissances, besoins élargis, jauges de confort et bonheur.
2. Arbre complet : les 16 technologies, apprentissages par objectifs, fiches de savoir, effets sur le camp.
3. Nomadisme et sédentarisation : trois niveaux, débloqués par technologies, campement abandonné laissant des traces.
4. Monde réactif : système générique de traces persistantes (props, tuiles altérées, teintes), saisons, cycle jour-nuit.
5. Banque de fonds étendue : forêt, montagne, leurs transitions, éléments préfabriqués interactifs de chaque biome.
6. Pont vers l'âge du bronze : poterie, filon de cuivre, bronze, célébration du passage d'âge.
7. Mortalité et vieillissement selon l'espérance de vie de l'époque.
8. Méta-progression : fragments de savoir entre tentatives.

Critères de fin (démo verticale) :
- Une partie dure 60 à 120 minutes, 8 à 12 technologies maîtrisées, avec défaite possible et relance roguelite.
- Le camp raconte l'état de la tribu sans lire un seul chiffre (test : couper l'interface et demander à un joueur l'état du camp).
- Le passage au bronze se déclenche par le pont en trois étapes, sans bug de blocage.

## 5. Phase 3 — Playtests fermés (3 à 4 semaines, en parallèle de la production des ères suivantes)

Objectif : valider l'équilibrage et la lisibilité avant d'ouvrir au public.

Périmètre :
- 5 à 10 joueurs externes, en observation puis en questionnaire.
- Mesures : durée de partie, technologies maîtrisées, causes de mort, moment d'abandon.
- Ajustements : coûts et durées d'apprentissage, rythme de la méta-progression (décision ouverte à clore ici), courbe de pénurie.
- Première passe audio : ambiance, feu, retour sonore des actions de la tranche préhistoire.

Critère de fin : un joueur non initié termine une partie complète et reformule le pont technologique de mémoire.

## 6. Phase 4 — Page Steam et démo publique (2 à 3 semaines)

Objectif : installer la présence commerciale avant la production des ères.

Périmètre :
- Page Steam : capsule, captures issues du jeu réel, description, liste de souhaits.
- Démo publique : la préhistoire, avec sauvegarde et fin de démo propre.
- Vidéo de présentation courte, basée sur les séquences de jeu.

Critère de fin : la page est en ligne, la démo téléchargeable, une première base de listes de souhaits constituée.

## 7. Phase 5 — Ères suivantes (une ère par tranche de 6 à 10 semaines)

Objectif : dérouler la chronologie jusqu'au futurisme avec un gabarit de tranche réutilisable.

Gabarit applicable à chaque ère :
1. Sous-arbre technologique au format JSON, pont d'entrée et pont de sortie.
2. Palette et fonds : segments de la banque, transitions avec l'ère précédente.
3. Bâtiments et chaînes de production (3 étapes minimum).
4. Un événement signature et une célébration de passage d'âge.
5. Interface qui évolue avec l'ère.

L'ordre suit la chronologie validée : antiquité, âges intermédiaires, révolution industrielle, ère moderne, futurisme. Chaque ère passe par un mini playtest interne avant d'être considérée finie.

## 8. Phase 6 — Sortie et après (4 à 6 semaines de finition, puis suivi)

Périmètre :
- Bêta publique, correction des bugs bloquants, équilibrage global inter-ères.
- Sortie commerciale PC (Steam et itch.io).
- Post-lancement : correctifs, puis contenu (nouveaux sous-arbres, biomes, mode défi) selon le retour des joueurs.

Critère de fin : version commerciale stable, plan de mise à jour arrêté.

## 9. Risques et parades

- Débordement de la phase 2 : la préhistoire est la tranche la plus riche. Parade : l'ordre de dépendance ci-dessus, et le droit de couper (une technologie sur deux si nécessaire).
- Dérive artistique entre générations d'assets : parade, la référence du campement à l'aube et la validation visuelle systématique avant intégration.
- Boucle qui fatigue avant le bronze : parade, les playtests de la phase 3 mesurent précisément le moment d'abandon.
- Méta-progression trop forte qui vide la tension roguelite : parade, clore la décision en phase 3 avec des chiffres mesurés, pas à l'instinct.
- Dépendance à un seul outil de génération d'assets : parade, conventions de prompt documentées pour pouvoir changer d'outil sans tout regénérer.

## 10. Indicateurs de suivi

Une ligne par tranche, mise à jour à chaque fin de phase :
- Durée réelle contre estimation.
- Nombre de technologies et d'assets ajoutés, ratio contenu sur code.
- Durée de partie moyenne et taux de complétion en playtest.
- Dette documentée (décisions ouvertes restantes, approximations volontaires).

# Annexe A — Liste d'exemples d'objets et d'animations (préhistoire)

## Objets interactifs (couche de jeu, avec action et ressource)

- Silex au sol : ramasser, donne des pierres taillées, épuisable.
- Buisson à baies : cueillir, donne nourriture, repousse après quelques saisons.
- Arbre : abattre, donne du bois et des branches, laisse une souche.
- Peau séchée sur cadre : ramasser, donne cuir (issue d'une chasse réussie).
- Point d'eau (rivière, source) : boire et remplir, non épuisable.
- Lieu d'exploration (caverne, pied de falaise) : explorer, débloque découverte ou fiche de savoir.
- Animal (cerf, sanglier, lapin) : chasser, donne viande et peaux.
- Tumulus : consultation du souvenir du défunt.

## Objets décoratifs (fonds et premier plan, sans logique)

- Rochers et blocs moussus, souches mortes, fleurs sauvages, champignons, roseaux au bord de l'eau, pierres plates au gué.

## Animations, par niveau de vie

- Statique : rocher, souche, tumulus, silex posé.
- Boucle légère, 2 frames : herbe et buissons qui ondulent, feuillages, roseaux, eaux du gué.
- Boucle légère, 3 frames : feu de camp, fumée qui monte, braises.
- Animé à états : oiseau (posé, envol), cerf (pâture, marche, fuite), personnage (marche 4 à 6 frames, idle 2 frames, une action par tâche : frapper, cueillir, boire, tailler), buisson (plein, cueilli, repousse).

# Annexe B — Exemples de structures JSON

## Une technologie (data/technologies/prehistoire.json)

```json
{
  "id": "maitrise_feu",
  "nom": "Maîtrise du feu",
  "age": "prehistoire",
  "branche": "feu",
  "etats": ["cachee", "eclairee", "en_apprentissage", "maitrisee"],
  "eclairee_par": "premier_feu_de_camp",
  "prerequis": ["taille_silex"],
  "apprentissage": {
    "cout": {"bois": 10, "temps_chercheur": 60},
    "objectifs": ["allumer_un_feu", "cuisiner_un_repas"]
  },
  "effets": {"debloque": ["foyer", "cuisson"], "camp_ajoute": "foyer_actif"},
  "fiche_savoir": "fiches/maitrise_feu.md"
}
```

## Un segment de fonds (data/fonds/prehistoire.json)

```json
{
  "id": "plaine_a",
  "biome": "plaine",
  "couche": "loin",
  "largeur_px": 480,
  "bords": {"gauche": "universel", "droit": ["plaine_b", "plaine_vers_collines"]},
  "voisins_autorises": ["plaine_b", "plaine_vers_collines", "riviere_a"],
  "points_ancrage": [
    {"x": 64, "type": "sol", "tags": ["decoratif", "interactif"]},
    {"x": 256, "type": "sol", "tags": ["interactif"]},
    {"x": 400, "type": "canopee", "tags": ["decoratif"]}
  ]
}
```

## Un objet interactif (data/objets/prehistoire.json)

```json
{
  "id": "buisson_baies",
  "sprite": "sprites/buisson_baies.png",
  "plan": "jeu",
  "versions": {"decorative": "props/buisson_fond.png"},
  "animations": {"boucle": "ondule_2f", "etats": ["plein", "cueilli", "repousse"]},
  "action": "cueillir",
  "ressource": {"nourriture": 3},
  "duree_usage": 8,
  "epuisement": {"apres_uses": 4, "repousse_saisons": 2}
}
```

# Annexe C — Décisions à trancher en phase 0 (rappel)

- Nom définitif du jeu (titre de travail : L'Aube des Âges).
- Présence d'événements aléatoires dans la boucle de découverte (et leur rythme).
- Équilibrage de la méta-progression (fragments de savoir) : à clore en phase 3 avec des mesures.
- Modèle de sauvegarde : seed + état du camp + fragments de savoir (proposition à valider).
- Répartition assets : quels éléments sont générés dans PixelLab/Retro Diffusion, avec les prompts types de la direction artistique.
