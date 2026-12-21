#!/usr/bin/env python3
"""Icône des points de savoir (décision d'Axel du 21/12 : on gagne des points en découvrant et on
les dépense dans l'arbre des savoirs). Une étincelle d'idée, pâle et dorée, posée sur un galet
d'ocre : pixels fins, palette de la préhistoire, contour sombre ; pas d'orange vif (réservé au feu).

Usage : python3 outils/assets_points_savoir.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def etincelle(t, cx, cy, r):
    """Étoile à quatre branches, longues en croix et courtes en diagonale."""
    t.poly([(cx, cy - r), (cx + 2, cy - 2), (cx + r, cy), (cx + 2, cy + 2),
            (cx, cy + r), (cx - 2, cy + 2), (cx - r, cy), (cx - 2, cy - 2)], "sable_2")
    t.poly([(cx, cy - r + 2), (cx + 1, cy - 1), (cx + r - 2, cy), (cx + 1, cy + 1),
            (cx, cy + r - 2), (cx - 1, cy + 1), (cx - r + 2, cy), (cx - 1, cy - 1)], "sable_3")
    t.ellipse(cx, cy, 1.6, 1.6, "ciel_4")


def ic_point(t):
    t.ellipse(10, 15.5, 6, 2.6, "terre_2")      # galet d'ocre
    t.ellipse(9, 15, 4.5, 1.6, "terre_3")
    etincelle(t, 10, 9, 8)
    for (x, y) in ((3, 4), (16, 3), (17, 12)):  # éclats autour
        t.px(x, y, "sable_3")


if __name__ == "__main__":
    t = Toile(P, 20, 20)
    ic_point(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, "ui/point_savoir.png")
    print("ui/point_savoir.png")
