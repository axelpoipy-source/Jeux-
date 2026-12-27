# Moyen Âge (avant l'imprimerie)

Suite de `docs/antiquite.md`. Les savoirs du Moyen Âge sont rangés dans l'âge **ages_intermediaires**
(onglet « Médiév. » de l'arbre, qui s'ouvre dès qu'un de ses savoirs est éclairé), dans l'époque
**Moyen Âge** (`branches.json`, `epoques`, depuis 1 500 ans : il faut la moitié de l'Antiquité classique).
Le passage d'âge reste fixé à l'**imprimerie**, entrée de l'âge
selon `docs/chronologie.md`.

Depuis le 24/12, l'interface prend le chêne et l'enluminure dès la **charrue lourde** (bandeau « Le Moyen Âge »,
étape de l'Antiquité, `interface_de` dans `branches.json`) : avant, tout le Moyen Âge gardait le décor grec.
L'âge lui-même ne change pas.

La charrue lourde change aussi la ville et les gens (24/12, remarques 6 et 13 de la longue partie) : maisons à colombages, dans
la cité et chez les voisins (`docs/gestion-cite.md`, « Allure de la cité »), et coiffes du temps (chaperon, bonnet de laine,
chapeau de paille, lunettes une fois connues) sur la tribu et les passants (`data/tenues_epoque.json` « coiffes »).

> Contradiction signalée : `docs/chronologie.md` met le Moyen Âge dans les âges intermédiaires mais
> donne l'imprimerie (vers 1450) comme savoir d'entrée. On a donc des savoirs de l'âge qui
> s'apprennent avant son entrée. Choix fait : on suit le tableau (Moyen Âge = âges intermédiaires) et
> le pont d'entrée reste l'imprimerie. À trancher si l'on veut un passage d'âge plus tôt.

| id | Nom | Il y a | Époque | Prérequis | Éclairé par | Objectifs | Effet |
|---|---|---|---|---|---|---|---|
| `moulin_eau` | Moulin à eau (Barbegal) | 1 900 | Antiquité classique (âge antiquite) | roue, géométrie, mouture | farine moulue, canal creusé | moudre 2 fois au moulin | moulin au bord de l'eau : 4 grains → 4 farines |
| `charrue_lourde` | Charrue lourde à versoir | 1 400 | Moyen Âge | moulin à eau (le fer est déjà acquis : l'alphabet l'exige) | récolte | forger un soc ; 2 récoltes | champs : 5 grains par case, terre ouverte plus vite |
| `assolement_triennal` | Assolement triennal | 1 220 | Moyen Âge | charrue lourde | récolte | 3 récoltes | champs : 6 grains par case |
| `collier_epaule` | Collier d'épaule | 1 100 | Moyen Âge | charrue lourde | charrette bâtie, soc forgé | coudre un collier | chantiers 15 % plus courts |
| `moulin_vent` | Moulin à vent sur pivot | 830 | Moyen Âge | moulin à eau, charrue lourde | farine moulue au moulin | bâtir un moulin à vent | moulin n'importe où : 4 grains → 5 farines |

| `papier` | Papier de chiffons (moulin à papier) | 876* | Moyen Âge | moulin à eau, écriture | farine moulue, tesson écrit | 2 papiers | fibres + bois → 3 papiers ; apprentissages 10 % plus courts |
| `boussole` | Boussole (aiguille aimantée) | 836* | Moyen Âge | voile, fer | bord de mer ou de lac | aimanter une aiguille | sur l'eau, vitesse ×1,25 avec l'aiguille au sac |
| `lunettes` | Lunettes (verres de lecture) | 740 | Moyen Âge | verre, papier | papier, perles fondues | tailler des lunettes | mène à la lunette astronomique |
| `horloge` | Horloge mécanique à échappement | 726 | Moyen Âge | moulin à eau, fer, astronomie | moulins bâtis | dresser la tour d'horloge | tour unique : +1 à l'état du camp chaque jour |
| `haut_fourneau` | Haut fourneau (soufflets hydrauliques) | 700 | Moyen Âge | fer, moulin à eau | fer réduit | 2 coulées | 3 hématite + 4 bois → 2 fer |
| `imprimerie` | Imprimerie à caractères mobiles | 576 | Renaissance (entrée des âges intermédiaires) | haut fourneau, et avoir fabriqué du papier | papier fabriqué | 2 livres | bandeau, apprentissages 25 % plus courts |

\* dates d'arrivée en Europe (papier : moulins d'Espagne ; boussole : mentions vers 1190).

Dessins à la main (`outils/assets_antiquite.py`, `moyen_age()`) : moulin à eau et moulin à vent animés
(4 images, la roue et les ailes tournent), soc et collier. Données : `data/technologies/moyen_age.json`,
recettes et objets dans les fichiers `antiquite.json`. Test : `tests/test_antiquite.gd`.

## Navires

Cogue et nef après la boussole, caraque et galion armés de canons après la poudre noire : `docs/marine.md`.

## Compléter l'âge (26/12)

Demande d'Axel (26/12) : finir le Moyen Âge. Neuf savoirs, un bâtiment chacun, dans l'ordre réel. Aucun n'est sur le chemin de
l'imprimerie : le rythme de l'âge ne change pas (Axel, 24/12), ce sont des branches en plus. L'âge s'arrête à l'imprimerie ;
ce qui vient après 1492 est dans `data/technologies/temps_modernes.json`.

| id | Nom | Il y a | Prérequis | Éclairé par | Objectifs | Bâtiment et effet |
|---|---|---|---|---|---|---|
| `monastere` | Monastère et copistes | 1 497 | moulin à eau | farine du moulin, tesson écrit | le bâtir, copier un manuscrit | monastère : scribes +15 %, la tribu va mieux ; cuir + ocre → manuscrit |
| `chateau_fort` | Château fort | 1 030 | charrue lourde | récolte | le bâtir | défense de la cité +50 %, réserve de 200 |
| `metier_pedales` | Métier à tisser à pédales | 1 000 | assolement | vêtement cousu, récolte | draperie, une pièce de drap | draperie : 4 fibres → drap ; la cité bâtit les siennes |
| `charte_communale` | Charte communale | 946 | château fort | château bâti | hôtel de ville | familles +15 %, chantiers +10 % |
| `universite` | Université | 938 | monastère | manuscrit copié | la bâtir (2 manuscrits) | scribes +30 % |
| `cathedrale` | Art gothique | 882 | collier d'épaule | collier cousu | vitrail, cathédrale (4 vitraux) | familles +20 %, la tribu va bien mieux ; pèlerinage |
| `foires` | Foires et lettres de change | 850 | charte communale | premier échange | halle | caravanes : prix +15 %, charge +25 % |
| `poudre_noire` | Poudre noire | 759 | université | université bâtie | salpêtre, poudre | nitrière : herbes, argile et bois → salpêtre ; bombarde : engin de siège, 3 poudres, assemblée au campement (27/12) ; les canons des navires la demandent |
| `trebuchet` | Trébuchet | 815 | château fort | château fort bâti | en charpenter un pendant un siège | au campement, plus fort et plus lent que la catapulte |
| `hotel_dieu` | Hôtel-Dieu et quarantaine | 733 | université | université bâtie, tisane | le bâtir (2 draps) | peste : moins de malades, deux fois moins de morts ; on s'y soigne |

Poudre : 3 salpêtre + 1 soufre + 1 bois → 3. Le soufre s'achète aux marchands (drap ou pièces d'argent) ou se rapporte d'une expédition.
Vitrail : 3 perles de verre + 1 galène → 2, au four à fondre. Les voisins bâtissent à leur tour château, halle et cathédrale.

Données : `data/objets/moyen_age.json`, `data/recettes/moyen_age.json`, `data/ressources/moyen_age.json`. Dessins :
`outils/assets_moyen_age.py`. Vérifier : `tests/test_moyen_age.gd`, `tests/capture_moyen_age.gd`.
