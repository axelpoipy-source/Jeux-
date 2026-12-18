#!/usr/bin/env python3
"""Cuisine (demande d'Axel du 18/12) : icônes de la meule, de la farine, de la galette, de la
bouillie et de la soupe au pot. 10x10 unités (20x20 pixels fins), contour sombre, palette de la
préhistoire, sans orange (réservé au feu).

Usage : python3 outils/assets_cuisine.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def icone(chemin, dessin):
    t = Toile(P, 20, 20)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def meule(t):
    """Pierre plate creusée et molette ronde posée dessus."""
    t.ellipse(10, 14, 8.5, 3.5, "pierre_1")
    t.ellipse(10, 13, 8, 3, "pierre_2")
    t.ellipse(10, 13, 5.5, 1.6, "gris_4")
    t.ellipse(9, 9, 4, 3, "gris_3")
    t.ellipse(8.5, 8.2, 3, 2, "gris_5")
    t.px(14, 13, "sable_3")
    t.px(5, 13, "sable_3")


def farine(t):
    """Petit tas de farine sur une feuille."""
    t.ellipse(10, 15, 8.5, 3, "vegetation_2")
    t.ligne((3, 15), (17, 15), "vegetation_3")
    t.poly([(4, 15), (8, 8), (11, 6), (14, 9), (16, 15)], "sable_2")
    t.poly([(6, 14), (9, 9), (11, 7.5), (12, 10), (10, 14)], "ciel_4")


def galette(t):
    """Galette ronde dorée, marquée par la pierre."""
    t.ellipse(10, 11, 8, 6, "terre_3")
    t.ellipse(10, 10.5, 7, 5, "sable_2")
    t.ellipse(9, 9.5, 4.5, 3, "sable_3")
    for x, y in ((6, 11), (11, 13), (13, 9), (8, 8)):
        t.px(x, y, "terre_3")


def bol(t, contenu, dessus):
    """Pot de terre cuite rempli à ras."""
    t.ellipse(10, 13, 7.5, 5.5, "terre_2")
    t.ellipse(10, 12, 7, 4.5, "terre_3")
    t.ellipse(10, 8.5, 7, 2.2, "terre_1")
    t.ellipse(10, 8.5, 6, 1.6, contenu)
    t.ellipse(9, 8.2, 3, 0.8, dessus)
    t.ligne((5, 13), (15, 13), "terre_1")


def bouillie(t):
    bol(t, "sable_2", "ciel_4")


def soupe(t):
    bol(t, "vegetation_2", "vegetation_4")
    t.px(12, 8, "terre_4")


def tout():
    icone("ui/ressources/meule.png", meule)
    icone("ui/ressources/farine.png", farine)
    icone("ui/ressources/galette.png", galette)
    icone("ui/ressources/bouillie.png", bouillie)
    icone("ui/ressources/soupe.png", soupe)
    print("Icônes de cuisine générées.")


if __name__ == "__main__":
    tout()
