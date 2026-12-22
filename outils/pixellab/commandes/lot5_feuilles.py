"""Lot 5 bis : tas de feuilles, cinq formes différentes par espèce (le premier essai donnait cinq tas presque
identiques)."""
STYLE = ("fallen leaves lying flat on the ground seen from a low top-down 3/4 angle, prehistoric survival game, "
         "highly detailed pixel art, natural muted colors, realistic, no shadow, transparent background, no text")
FORMES = ["a few leaves scattered loosely in a thin uneven trail, with one small twig",
          "small round heap of leaves, a few curled leaves on top",
          "elongated drift of leaves blown against nothing, thicker at one end",
          "sparse scattering of single leaves with bare ground between them",
          "flat clump of leaves half covered by a tuft of moss"]
ESP = {"chene": "lobed brown oak leaves and two acorns", "hetre": "smooth oval copper-red beech leaves and beech nut husks",
       "bouleau": "small serrated pale yellow birch leaves", "saule": "long narrow yellow-green willow leaves",
       "merisier": "oval dull red and brown wild cherry leaves", "savane": "tiny dry pale acacia leaflets and twisted brown seed pods"}
OBJETS = {"feuilles_" + e: {"taille": 40, "dossier": "sprites/feuilles", "canevas": [36, 36],
                            "textes": ["%s: %s" % (f, d) for f in FORMES]} for e, d in ESP.items()}
from lot5_sol import apres  # noqa: E402,F401  (tas mêlés de feuilles_mortes)
