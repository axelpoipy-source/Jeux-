#!/usr/bin/env python3
"""Icônes de l'écran « Qui es-tu ? » (création du personnage, demande d'Axel du 21/12) : pixels fins,
palette de la préhistoire, contour sombre ; l'orange vif reste réservé au feu.

Usage : python3 outils/assets_creation.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from assets_reglages import icone  # noqa: E402


def ic_peau(t):
    """La peau : une main ouverte."""
    t.ellipse(12, 15, 5.5, 5.5, "peau_4")
    for (x0, y0, x1, y1) in ((8, 13, 6.5, 5), (11, 12, 10.5, 3), (14, 12, 14.5, 4), (16.5, 14, 18, 7)):
        t.membre((x0, y0), (x1, y1), 1.5, 1.2, "peau_4")
    t.membre((7.5, 17), (3, 12.5), 1.7, 1.3, "peau_4")
    t.ellipse(12.5, 16, 3.4, 3.2, "peau_5")
    t.rect(9, 20, 15, 22, "peau_3")


def ic_cheveux(t):
    """Les cheveux : une longue mèche nouée d'un lien d'os."""
    t.membre((13, 3), (8, 11), 3.2, 4.0, "roux_3")
    t.membre((8, 11), (13, 21), 3.6, 0.8, "roux_3")
    t.membre((14, 3), (10, 11), 1.2, 1.4, "roux_4")
    t.membre((10, 12), (13, 20), 1.2, 0.5, "roux_4")
    t.membre((11, 4), (6.5, 11), 0.7, 0.7, "roux_2")
    t.membre((5, 9.5), (13, 11.5), 1.1, 1.1, "sable_3")


def ic_osselets(t):
    """Au hasard : deux osselets jetés, le dé des anciens."""
    for (x, y, d) in ((8, 8, 1), (15.5, 15.5, -1)):
        t.membre((x - 3.4, y - 1.6 * d), (x + 3.4, y + 1.6 * d), 2.4, 2.4, "sable_3")
        for (a, b) in ((-4.2, -3.2), (-4.6, 1.2), (4.2, 3.2), (4.6, -1.2)):
            t.ellipse(x + a, y + b * d, 2.0, 2.0, "sable_3")
        t.ellipse(x + 0.4, y + 0.8, 1.6, 1.2, "sable_1")


def ic_tourner(t):
    """Tourner le personnage : une flèche d'os recourbée."""
    pts = [(4, 9), (6, 14), (12, 16.5), (18, 14), (20, 9)]
    for a, b in zip(pts, pts[1:]):
        t.membre(a, b, 1.4, 1.4, "sable_3")
    t.poly([(20, 3), (15.5, 10), (23, 10)], "sable_3")


if __name__ == "__main__":
    icone("ui/creation/peau.png", ic_peau)
    icone("ui/creation/cheveux.png", ic_cheveux)
    icone("ui/creation/osselets.png", ic_osselets)
    icone("ui/creation/tourner.png", ic_tourner)
