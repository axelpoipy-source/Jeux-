#!/usr/bin/env python3
"""Pictogrammes des saisons et du temps qu'il fait (demande d'Axel du 18/12 : saisons et météo
qui comptent, le moins de texte possible). 10x10 unités (20x20 pixels fins), contour sombre,
palette de la préhistoire ; pas d'orange vif (réservé au feu) : le soleil reste sable.

Usage : python3 outils/assets_saisons.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile, _soleil  # noqa: E402


def fin(t, chemin):
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def icone(chemin, dessin):
    t = Toile(P, 20, 20)
    dessin(t)
    fin(t, chemin)


def nuage(t, cx, cy, clair="ciel_4", ombre="neige_ombre"):
    t.ellipse(cx - 4, cy + 1, 4, 3, ombre)
    t.ellipse(cx + 3, cy + 1, 4.5, 3, ombre)
    t.ellipse(cx - 1, cy - 2, 4.5, 4, ombre)
    t.ellipse(cx - 4, cy, 3.2, 2.4, clair)
    t.ellipse(cx + 3, cy, 3.6, 2.4, clair)
    t.ellipse(cx - 1, cy - 2.5, 3.6, 3.2, clair)


# ------------------------------------------------------------------ saisons
def printemps(t):
    """Bourgeon qui s'ouvre : deux jeunes feuilles et une fleur claire."""
    t.membre((10, 18), (10, 9), 0.9, 0.7, "vegetation_2")
    t.poly([(10, 12), (4, 9), (3, 13), (8, 14)], "vegetation_3")
    t.poly([(10, 11), (16, 7), (17, 11), (12, 13)], "vegetation_4")
    for k in range(5):
        a = k * 2 * math.pi / 5 - math.pi / 2
        t.ellipse(10 + math.cos(a) * 2.6, 6 + math.sin(a) * 2.6, 1.8, 1.8, "ciel_4")
    t.ellipse(10, 6, 1.4, 1.4, "sable_2")


def ete(t):
    """Soleil haut."""
    _soleil(t, 0, 0)


def automne(t):
    """Feuille de chêne rousse et une noisette."""
    t.poly([(3, 15), (6, 6), (10, 3), (15, 4), (16, 9), (12, 14), (7, 16)], "roux_2")
    t.poly([(5, 13), (7, 7), (11, 5), (14, 6), (13, 10), (9, 13)], "roux_3")
    t.ligne((4, 16), (14, 5), "roux_1")
    t.ellipse(15, 15, 2.6, 2.4, "terre_3")
    t.ellipse(15, 13.5, 2.4, 1.2, "terre_2")


def hiver(t):
    """Sapin chargé de neige (le flocon seul dit déjà « j'ai froid »)."""
    t.rect(9, 15, 11, 19, "terre_2")
    for y0, w in ((1, 3.5), (5, 5.5), (9, 7.5)):
        t.poly([(10, y0), (10 - w, y0 + 6), (10 + w, y0 + 6)], "aiguille_2")
        t.poly([(10, y0 + 2), (10 - w + 1, y0 + 6), (10 + w - 1, y0 + 6)], "aiguille_1")
        t.ligne((10 - w, y0 + 6), (10 + w, y0 + 6), "ciel_4")
    t.poly([(10, 1), (8.5, 3.5), (11.5, 3.5)], "ciel_4")
    t.ellipse(10, 18.5, 7, 1.2, "neige_ombre")


# ------------------------------------------------------------------ temps
def nuageux(t):
    nuage(t, 10, 10)


def pluie(t):
    nuage(t, 10, 7)
    for x in (5, 9, 13):
        t.ligne((x + 1, 12), (x, 17), "eau_2")


def orage(t):
    nuage(t, 10, 7, "pierre_2", "pierre_1")
    t.poly([(11, 10), (7, 15), (10, 15), (8, 19), (13, 13), (10, 13), (12, 10)], "sable_3")


def neige(t):
    nuage(t, 10, 7)
    for x, y in ((5, 14), (10, 16), (14, 13), (8, 18), (15, 18)):
        t.rect(x, y, x + 1, y + 1, "ciel_4")


def brouillard(t):
    for k, y in enumerate((5, 9, 13, 17)):
        x0 = 3 + (k % 2) * 2
        t.membre((x0, y), (x0 + 13, y), 1.1, 1.1, "neige_ombre" if k % 2 else "ciel_4")


def tout():
    for nom, f in (("printemps", printemps), ("ete", ete), ("automne", automne), ("hiver", hiver)):
        icone("ui/saison_%s.png" % nom, f)
    for nom, f in (("nuageux", nuageux), ("pluie", pluie), ("orage", orage), ("neige", neige),
                   ("brouillard", brouillard)):
        icone("ui/temps_%s.png" % nom, f)
    print("Pictogrammes des saisons et du temps générés.")


if __name__ == "__main__":
    tout()
