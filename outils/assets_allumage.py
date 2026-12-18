#!/usr/bin/env python3
"""Allumage du feu (demande d'Axel du 18/12) : souche de bouleau portant des amadouviers (objet à
cueillir), et les icônes de l'amadou, de l'allume-feu (feuilles sèches + amadou) et du kit
d'allumage (silex et pochette d'amadou). Palette de la préhistoire ; l'orange vif reste réservé au feu :
l'allume-feu n'est pas encore allumé.

Usage : python3 outils/assets_allumage.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def fin(t, chemin):
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def sabot(t, cx, cy, r):
    """Amadouvier : champignon en sabot de cheval, gris à bandes, marge claire."""
    t.ellipse(cx, cy, r, r * 0.62, "gris_2")
    t.ellipse(cx, cy - r * 0.15, r * 0.82, r * 0.42, "gris_3")
    t.ellipse(cx, cy - r * 0.3, r * 0.6, r * 0.25, "gris_4")
    t.ligne((cx - r, cy + r * 0.45), (cx + r, cy + r * 0.45), "sable_1")


def souche():
    """Souche de bouleau mort (20 x 20 unités) couverte d'amadouviers."""
    t = Toile(P, 40, 40)
    t.ellipse(20, 37, 15, 2.5, "terre_1")
    t.rect(10, 8, 28, 37, "gris_5")
    t.rect(10, 8, 12, 37, "gris_4")
    t.rect(26, 8, 28, 37, "gris_3")
    for y, x0, x1 in ((13, 13, 18), (19, 20, 25), (26, 12, 17), (32, 19, 24)):
        t.ligne((x0, y), (x1, y), "nuit_2")
    t.poly([(10, 8), (14, 4), (18, 7), (23, 3), (28, 8)], "gris_5")
    t.ellipse(19, 8, 8, 2, "sable_2")
    t.ellipse(19, 8, 5, 1.2, "terre_3")
    sabot(t, 29, 16, 5)
    sabot(t, 30, 25, 4)
    sabot(t, 9, 21, 4.5)
    t.ellipse(8, 36, 4, 2, "vegetation_3")
    t.ellipse(32, 36, 3, 1.5, "vegetation_2")
    fin(t, "sprites/souche_amadouvier.png")


def icone(chemin, dessin, taille=20):
    t = Toile(P, taille, taille)
    dessin(t)
    fin(t, chemin)


def ic_amadou(t):
    """Tranche d'amadou battue : feutre brun roux, souple."""
    t.poly([(2, 13), (6, 6), (15, 5), (18, 11), (14, 16), (5, 16)], "roux_2")
    t.poly([(4, 12), (7, 8), (14, 7), (16, 11)], "roux_3")
    for x in (6, 9, 12):
        t.ligne((x, 9), (x + 1, 14), "roux_1")


def ic_allume_feu(t):
    """Nid de feuilles sèches autour d'un cœur d'amadou."""
    t.ellipse(10, 12, 8, 5, "sable_2")
    for x, y in ((4, 10), (15, 9), (7, 15), (14, 15), (10, 7)):
        t.ellipse(x, y, 2.5, 1.4, "sable_3" if x % 2 else "terre_3")
    t.ellipse(10, 12, 3.5, 2.4, "roux_2")
    t.ellipse(10, 12, 1.6, 1.1, "roux_1")


def ic_kit(t):
    """Kit d'allumage : pochette de cuir, deux silex et un morceau d'amadou."""
    t.poly([(2, 9), (11, 6), (13, 17), (3, 18)], "peau_2")
    t.poly([(3, 10), (10, 8), (11, 12), (4, 13)], "peau_3")
    t.ligne((2, 9), (11, 6), "terre_1")
    t.poly([(12, 4), (17, 3), (19, 8), (15, 10)], "pierre_2")
    t.poly([(13, 5), (16, 4), (17, 7)], "gris_5")
    t.poly([(13, 12), (18, 11), (19, 16), (14, 18)], "gris_4")
    t.poly([(14, 13), (17, 12), (17, 14)], "gris_5")
    t.ellipse(7, 15, 2.5, 1.5, "roux_2")


def tout():
    souche()
    icone("ui/ressources/amadou.png", ic_amadou)
    icone("ui/ressources/allume_feu.png", ic_allume_feu)
    icone("ui/ressources/kit_allumage.png", ic_kit)
    print("Assets d'allumage générés.")


if __name__ == "__main__":
    tout()
