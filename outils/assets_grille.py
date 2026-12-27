#!/usr/bin/env python3
"""La grille d'eau (Axel, 27/12 : « met une grille, ça doit être un bâtiment à part des remparts qui se relie avec le
reste ») : de gros pieux espacés, plantés dans le lit d'une rivière à gué et tenus par des traverses. L'eau passe
entre eux, personne d'autre. Même case que la palissade (outils/assets_palissade.py) : elles se raccordent.

- sprites/camp/grille_eau_brins.png : huit morceaux, un pieu chacun, les pieds sous l'eau.
- sprites/camp/grille_eau_brins_abimes.png : les mêmes entamés (8), brisés (8), puis leurs moignons (8).
- sprites/camp/grille_eau.png : une image de l'ensemble, pour les fenêtres et le livre.

Usage : python3 outils/assets_grille.py   (depuis la racine du projet)
"""
import json
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets_palissade as A  # noqa: E402
from assets_siege import casser, entailler  # noqa: E402

c = A.c
BAS = A.HAUT - 2                        # où tombe le milieu de la case
EAU = 9                                 # ce qui trempe, au-dessus du pied
TRAVERSES = (24, 46, 66)                # leur hauteur au-dessus du pied : la même partout, elles se prolongent
HAUTS = [84, 78, 80, 76, 82, 77, 79, 75]
ECUME = ["neige_2", "eau_2"]
SOUS_L_EAU = ("eau_4", "eau_3", "eau_1", "lointain_3", "roche_ombre", "gris_3")  # ce que devient le bois mouillé
TRAME = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))  # un pixel est plein ou vide, jamais à demi


def traverse(im, y, rng):
    """Un rondin couché, d'un bord à l'autre de la case."""
    for j, t in enumerate(("sable_1", "terre_4", "terre_3", "terre_2", "terre_1", "roux_1")):
        for x in range(im.width):
            im.putpixel((x, y + j), c(t if rng.random() > 0.12 or j in (0, 5) else "terre_2"))


def de_la_palette(rvb):
    """La teinte de bois mouillé la plus proche d'un mélange."""
    return min((c(n) for n in SOUS_L_EAU), key=lambda t: sum((t[i] - rvb[i]) ** 2 for i in range(3)))


def tremper(im, rng):
    """Le pied se perd dans l'eau, pixel après pixel, une ride claire autour."""
    ligne = BAS - EAU
    for y in range(ligne, im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            if p[3]:
                e = c("eau_1")
                plein = 14 - 1.4 * (y - ligne) > TRAME[y % 4][x % 4]
                im.putpixel((x, y), de_la_palette([(p[i] + 2 * e[i]) // 3 for i in range(3)]) if plein else (0, 0, 0, 0))
    for x in range(1, im.width - 1):
        if rng.random() < 0.8:
            im.putpixel((x, ligne + (1 if 3 < x < 10 else 0)), c(ECUME[rng.random() < 0.4]))
    return im


def pieu(v, mouille=True):
    rng = random.Random(910 + v)
    im = Image.new("RGBA", (A.LARGE, A.HAUT), (0, 0, 0, 0))
    for h in TRAVERSES:
        traverse(im, BAS - h, rng)
    fut = Image.new("RGBA", im.size, (0, 0, 0, 0))
    A.rondin(fut, 4, BAS, BAS - HAUTS[v], 6, rng, pointe=8, liens=[BAS - h for h in TRAVERSES[:: 2 if v % 2 else 1]])
    im.alpha_composite(A.cerner(fut))
    return tremper(im, rng) if mouille else im


def abimes():
    res = []
    for etat in range(3):
        for v in range(A.VARIANTES):
            rng = random.Random(940 + 20 * etat + v)
            im = pieu(v, False)
            if etat < 2:
                entailler(im, rng, 3 + etat)
            if etat:
                im = casser(im, ([40, 62, 30, 72, 50, 34, 66, 44] if etat == 1 else [90, 84, 92, 87, 91, 83, 89, 86])[v], rng, 3)
            res.append(tremper(im, rng))
    return res


def main():
    b = [pieu(v) for v in range(A.VARIANTES)]
    A.feuille(b, "sprites/camp/grille_eau_brins.png")
    A.feuille(abimes(), "sprites/camp/grille_eau_brins_abimes.png")
    im = Image.new("RGBA", (88, A.HAUT), (0, 0, 0, 0))
    for k in range(8):
        A.planter(im, b, 9 + k * 10, A.HAUT - 2, k * 3 + 1)
    A.enregistrer(im, "sprites/camp/grille_eau.png")
    chemin = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "palettes", "prehistoire_pixellab.json")
    with open(chemin, encoding="utf-8") as f:
        texte = f.read()
    d = json.loads(texte)
    neufs = {"sprites/camp/grille_eau%s.png" % s for s in ("", "_brins", "_brins_abimes")} - set(d["assets"])
    if neufs:
        d["assets"] += sorted(neufs)
        with open(chemin, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
            f.write("\n")


if __name__ == "__main__":
    main()
