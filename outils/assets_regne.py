#!/usr/bin/env python3
"""Icône de la couronne (gouverner la cité, data/regne.json). Pixels fins, palette commune, contour
sombre ; aucun orange vif, réservé au feu.

Usage : python3 outils/assets_regne.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from assets_mises_a_jour import icone  # noqa: E402


def couronne(t):
    t.poly([(3, 6), (6, 10), (10, 3), (14, 10), (17, 6), (16, 15), (4, 15)], "sable_3")
    t.poly([(10, 3), (14, 10), (17, 6), (16, 15), (10, 15)], "sable_2")      # côté à l'ombre
    t.rect(4, 13, 16, 16, "sable_2")                                           # bandeau
    t.ligne((4, 13), (16, 13), "peau_5")
    t.ligne((4, 16), (16, 16), "sable_1")
    for x, c in ((6, "eau_2"), (10, "ocre_rouge_3"), (14, "eau_2")):           # pierres
        t.rect(x, 14, x + 1, 15, c)
    for x, y in ((3, 5), (10, 2), (17, 5)):
        t.px(x, y, "ciel_4")


if __name__ == "__main__":
    icone("ui/couronne.png", couronne)
