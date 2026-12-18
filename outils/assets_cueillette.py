#!/usr/bin/env python3
"""Dessins liés à la cueillette et aux cultures (demande d'Axel du 18/12) : le champ de
légumineuses (lentilles et pois) du Néolithique, dans le style des bâtiments du camp
(outils/assets_camp.py).

Usage : python3 outils/assets_cueillette.py   (depuis la racine du projet)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from assets_camp import fin, toile  # noqa: E402


def champ_legumes():
    """Champ de lentilles et de pois : rangs de touffes basses, fleurs et gousses."""
    t = toile(64, 32)
    w, h = 128, 64
    rng = random.Random(23)
    t.poly([(4, h - 1), (16, 8), (112, 8), (124, h - 1)], "terre_2")
    for r in range(6):
        y = 12 + r * 9
        g = 16 - r * 2.2
        t.ligne((g + 2, y + 4), (w - g - 2, y + 4), "terre_1")
        t.ligne((g + 4, y + 2), (w - g - 4, y + 2), "terre_3")
        for x in range(int(g + 7), int(w - g - 6), 5):
            hh = rng.randint(2, 4) + r // 2
            t.ellipse(x, y + 2 - hh / 2, 2.5, hh / 2 + 1, "vegetation_2")
            t.ellipse(x - 0.5, y + 1 - hh / 2, 1.5, hh / 2, "vegetation_3")
            fleur = rng.random()
            if fleur < 0.35:
                t.px(x + 1, y - hh, "ciel_4" if fleur < 0.2 else "fruit_2")
            elif fleur < 0.6:
                t.ligne((x - 1, y + 1 - hh), (x + 1, y - hh), "vegetation_4")
    fin(t, "sprites/camp/champ_legumes.png")


if __name__ == "__main__":
    champ_legumes()
