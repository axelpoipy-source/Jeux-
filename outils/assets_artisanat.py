#!/usr/bin/env python3
"""Objets du monde liés à l'artisanat (17/12) : tas de sable à ramasser, litière d'herbes,
flûte en os et statuette posées au camp. Même moteur de dessin que l'atelier (outils/atelier_art.py),
à l'échelle du monde : 1 unité = 2 pixels fins, sans ombre portée (le sol la donne).

Usage : python3 outils/assets_artisanat.py   (depuis la racine du projet)
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_art as A  # noqa: E402

RACINE = A.RACINE


def _toile(w, h):
    t = A.Toile(w * 2, h * 2, 2)
    t.w, t.h = w * 2, h * 2
    t.a = np.zeros((t.h, t.w, 4), np.uint8)
    t.plein = np.zeros((t.h, t.w), bool)
    return t


def sable_sol():
    t = _toile(20, 8)
    m = A.ellipse(t, 10, 8.5, 9, 4.5) & ~A.ellipse(t, 10, 13, 20, 4.5)
    m |= A.ellipse(t, 10, 8.5, 9, 2.5)
    m &= np.mgrid[0:16, 0:40][0] < 16
    A.modele(t, m, A.SABLE, 3, .35)
    t.peindre(m & (A.hache(16, 40, 9) > .97), "pierre_2")
    return A.finir(t, ombre=False)


def feuilles_mortes():
    t, rng = _toile(24, 8), np.random.RandomState(19)
    tas = A.ellipse(t, 12, 8, 11, 4.5)
    A.modele(t, tas, ["terre_1", "terre_2", "roux_3", "roux_4"], 6, .3)
    for i in range(16):                                   # feuilles posées dessus
        cx, cy = rng.uniform(3, 21), rng.uniform(4.5, 7.5)
        f = A.ellipse(t, cx, cy, 1.6, .9) & tas
        t.peindre(f, ["roux_2", "roux_4", "sable_2", "vegetation_2"][i % 4])
    return A.finir(t, ombre=False)


def litiere_herbes():
    t, rng = _toile(28, 8), np.random.RandomState(11)
    m = A.vide(t)
    for i in range(26):
        x0 = rng.uniform(1, 27)
        d = rng.uniform(-6, 6)
        m |= A.trait(t, [(x0, 7.2), (min(27, max(1, x0 + d)), rng.uniform(3.5, 5.5))], 1)
    m |= A.ellipse(t, 14, 6.5, 13, 1.6)
    A.modele(t, m, A.HERBE, 5, .25, base=3)
    return A.finir(t, ombre=False)


def flute_os():
    t, rng = _toile(20, 12), np.random.RandomState(13)
    pierre = A.galet(t, rng, 10, 9, 9, 2.8, .1, 10)
    A.modele(t, pierre, A.PIERRE, 2, .12)
    fl = A.trait(t, [(3, 5.5), (17, 4.5)], 2.2)
    A.modele(t, fl & ~A.decale(pierre & ~fl, 0, 0), A.OS, 4, .03)
    for x in (8, 10.5, 13):
        t.peindre(A.ellipse(t, x, 4.6, .5, .5), "terre_1")              # trous de jeu
    return A.finir(t, ombre=False)


def statuette():
    t, rng = _toile(12, 20), np.random.RandomState(17)
    corps = A.ellipse(t, 6, 11.5, 4.2, 5) | A.ellipse(t, 6, 4.5, 2, 2.3) | A.poly(t, [(3, 15), (9, 15), (7, 19), (5, 19)])
    corps |= A.ellipse(t, 6, 18.5, 3.5, 1.2)                             # socle
    A.modele(t, corps, A.PIERRE, 8, .1)
    t.peindre(A.trait(t, [(3.5, 10), (8.5, 10)], 1) & corps, "fruit_1")    # bande d'ocre
    t.peindre(A.trait(t, [(4.5, 13.5), (7.5, 13.5)], 1) & corps, "roche_ombre")
    return A.finir(t, ombre=False)


def main():
    for nom, f in (("feuilles_mortes", feuilles_mortes), ("sable_sol", sable_sol), ("litiere_herbes", litiere_herbes), ("flute_os", flute_os), ("statuette", statuette)):
        f().image().save(os.path.join(RACINE, "assets/sprites/%s.png" % nom))
    print("5 sprites")


if __name__ == "__main__":
    main()
