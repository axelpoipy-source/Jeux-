#!/usr/bin/env python3
"""Croix rouge de fermeture, posée en haut à droite de CHAQUE fenêtre (demande d'Axel du 20/12 :
« les petites croix, je les veux rouges en haut à droite, toujours »).

Un disque d'os poli cerclé de perles, comme les coins des fenêtres de cuir, et une croix épaisse
d'ocre rouge, bien visible sur le cuir sombre comme sur la peau claire de l'arbre.
Pixels fins (2x), palette de l'âge, aucun noir sec.

Usage : python3 outils/assets_fermer.py   (depuis la racine du projet)
Écrit assets/ui/fermer_croix.png et fermer_croix_presse.png (36x36 pixels fins, 18 unités).
Un âge peut la remplacer par la sienne : branches.json, « ages[].interface.textures ».
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402

W = 36


def _croix(t, cx, cy, l, e, couleur):
    """Croix en X : deux traits épais de demi-longueur l et de demi-épaisseur e."""
    for s in (1, -1):
        pts = []
        for (u, v) in ((-l, -e), (l, -e), (l, e), (-l, e)):
            # axe du trait à 45° (s = 1 : \ ; s = -1 : /)
            x = (u - s * v) / math.sqrt(2)
            y = (s * u + v) / math.sqrt(2)
            pts.append((cx + x, cy + y))
        t.poly(pts, couleur)


def croix(presse=False):
    t = Toile(P, W, W)
    c = W / 2 - .5
    dy = 1 if presse else 0
    # ombre portée douce sous le disque
    if not presse:
        t.ellipse(c + .5, c + 1, 15.5, 15.5, "terre_1")
    # cercle de perles alternées (os et ocre), comme les coins des fenêtres
    for k in range(12):
        a = k * math.tau / 12
        t.ellipse(c + 14 * math.cos(a), c + dy + 14 * math.sin(a), 2.2, 2.2,
                  "ocre_rouge_2" if k % 2 else "sable_2")
    # disque d'os : liseré brun, os, reflet en haut à gauche
    t.ellipse(c, c + dy, 12.4, 12.4, "terre_1")
    t.ellipse(c, c + dy, 11.2, 11.2, "sable_2")
    t.ellipse(c - .6, c + dy - .6, 10.2, 10.2, "sable_3")
    t.ellipse(c - 2.5, c + dy - 2.5, 5.5, 5.5, "ciel_4")
    # croix d'ocre rouge : ombre, corps, éclat
    _croix(t, c + .8, c + dy + 1, 7.6, 2.6, "ocre_rouge_1")
    _croix(t, c, c + dy, 7.6, 2.6, "ocre_rouge_2")
    _croix(t, c - .4, c + dy - .4, 6.6, 1.5, "ocre_rouge_3")
    # éclats sur le haut des branches
    for (x, y) in ((-4, -5), (-5, -4), (3, -6), (4, -5)):
        t.px(c + x - .2, c + dy + y + 1, "ocre_rouge_4")
    t.img.info["fine"] = True
    return t.img


if __name__ == "__main__":
    sauver(croix(), "ui/fermer_croix.png")
    sauver(croix(True), "ui/fermer_croix_presse.png")
    print("assets/ui/fermer_croix.png, fermer_croix_presse.png")
