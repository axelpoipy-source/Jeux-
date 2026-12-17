#!/usr/bin/env python3
"""Icônes des ressources (20x20 pixels fins, soit 10x10 unités) pour l'interface : stock, coûts,
recettes, gains. Le but est de lire l'information d'un coup d'œil, sans texte. Chaque icône est
dessinée en pixels fins dans la palette de l'âge, avec un contour sombre.

Usage : python3 outils/icones_ressources.py   (depuis la racine du projet)
Le chemin de chaque icône est déclaré dans data/ressources (« icone »).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def silex(t):
    t.ellipse(10, 11, 7, 6, "sable_3")              # cortex crayeux
    t.ellipse(10.5, 11.5, 5.5, 4.5, "nuit_2")       # cœur vitreux
    t.poly([(8, 9), (12, 8), (13, 11), (9, 12)], "ciel_1")
    t.ligne((9, 9), (11, 9), "ciel_2")


def eclat(t):
    t.poly([(4, 15), (10, 3), (16, 14), (11, 17)], "pierre_2")
    t.poly([(10, 3), (16, 14), (12, 12)], "pierre_1")
    t.ligne((5, 14), (10, 4), "ciel_4")


def bois(t):
    for (y, x0, x1) in ((8, 3, 16), (13, 4, 17)):
        t.rect(x0, y - 2, x1, y + 2, "terre_2")
        t.rect(x0, y - 2, x1, y - 2, "terre_3")
        t.ellipse(x1, y, 2, 2.4, "terre_4")
        t.px(x1, y, "terre_2")


def baies(t):
    t.poly([(10, 2), (15, 5), (11, 7)], "vegetation_3")
    for (x, y) in ((7, 9), (12, 9), (9.5, 12.5), (5.5, 13), (14, 13)):
        t.ellipse(x, y, 2.6, 2.6, "fruit_1")
        t.px(x - 1, y - 1, "fruit_2")


def viande_crue(t):
    t.ellipse(10, 10, 7.5, 6, "fruit_1")
    t.ellipse(9.5, 9.5, 6, 4.5, "fruit_2")
    t.ligne((5, 8), (13, 12), "ciel_4")
    t.ellipse(14, 12, 1.5, 1.5, "ciel_4")


def viande_cuite(t):
    t.membre((5, 15), (12, 8), 1.2, 1.2, "ciel_4")
    t.ellipse(4, 16, 2, 2, "ciel_4")
    t.ellipse(12.5, 7.5, 5.5, 5, "terre_2")
    t.ellipse(12, 7, 4, 3.5, "terre_3")
    t.rect(10, 5, 12, 5, "terre_4")


def peau(t):
    t.poly([(3, 5), (8, 3), (12, 3), (17, 5), (15, 10), (17, 16), (12, 17), (8, 17), (3, 16), (5, 10)], "terre_3")
    t.poly([(6, 6), (14, 6), (13, 14), (7, 14)], "terre_4")


def os_(t):
    t.membre((5, 15), (15, 5), 1.4, 1.4, "ciel_4")
    for (x, y) in ((4, 14), (6, 16.5), (14, 3.5), (16.5, 6)):
        t.ellipse(x, y, 1.8, 1.8, "ciel_4")
    t.ligne((7, 12), (12, 7), "ciel_3")


def cuir(t):
    t.rect(3, 6, 15, 14, "terre_2")
    t.ellipse(15, 10, 3, 4, "terre_3")
    t.ellipse(15, 10, 1.5, 2, "terre_1")
    t.rect(3, 6, 14, 6, "terre_3")
    t.ligne((8, 5), (8, 15), "sable_3")


def vetement_chaud(t):
    t.poly([(6, 3), (14, 3), (18, 8), (15, 9), (15, 17), (5, 17), (5, 9), (2, 8)], "terre_3")
    t.rect(5, 15, 15, 17, "terre_4")
    t.rect(7, 3, 13, 4, "terre_4")
    for x in range(5, 16, 2):
        t.px(x, 18, "terre_4")
    t.ligne((10, 5), (10, 15), "terre_2")


def vetement_leger(t):
    t.ellipse(10, 4, 6, 1.5, "sable_2")             # couvre-chef
    t.rect(8, 2, 12, 4, "sable_2")
    t.poly([(6, 7), (14, 7), (17, 11), (15, 12), (15, 18), (5, 18), (5, 12), (3, 11)], "sable_3")
    t.ligne((10, 8), (10, 17), "sable_2")


def fruits(t):
    t.ellipse(10, 11.5, 6.5, 6, "fruit_1")
    t.ellipse(9, 10.5, 5, 4.5, "fruit_2")
    t.ligne((10, 6), (11, 3), "terre_2")
    t.poly([(11, 4), (16, 3), (13, 6)], "vegetation_3")
    t.px(7, 9, "ciel_4")


def noix(t):
    t.ellipse(10, 10.5, 6.5, 7, "terre_3")
    t.ellipse(9, 9.5, 4.5, 5, "terre_4")
    t.ligne((10, 4), (10, 17), "terre_2")
    t.px(10, 3, "terre_1")


def champignons(t):
    t.rect(8, 10, 12, 17, "ciel_4")
    t.rect(11, 10, 12, 17, "ciel_3")
    t.ellipse(10, 9, 8, 5, "terre_2")
    t.rect(2, 9, 18, 10, "terre_2")
    t.ellipse(9, 7.5, 6, 3, "terre_3")
    t.px(7, 6, "ciel_4")
    t.px(12, 7, "ciel_4")


def _poisson(t, corps, dos, ventre):
    t.ellipse(9, 10, 7, 4, corps)
    t.poly([(15, 10), (19, 6), (19, 14)], dos)
    t.rect(4, 7, 12, 7, dos)
    t.rect(5, 12, 12, 12, ventre)
    t.px(5, 9, "nuit_1")


def poisson_cru(t):
    _poisson(t, "eau_1", "eau_1", "eau_2")
    t.ellipse(9, 10, 5, 2, "eau_2")
    t.px(5, 9, "nuit_1")


def poisson_grille(t):
    _poisson(t, "terre_3", "terre_2", "terre_4")
    for x in (7, 10, 13):
        t.ligne((x, 7), (x - 2, 13), "terre_1")
    t.px(5, 9, "nuit_1")


def coquillages(t):
    t.poly([(10, 3), (17, 12), (14, 16), (6, 16), (3, 12)], "ciel_3")
    for k in range(-2, 3):
        t.ligne((10, 4), (10 + k * 3, 15), "ciel_4" if k % 2 else "terre_4")
    t.rect(8, 16, 12, 17, "terre_4")


def harpon(t):
    t.membre((3, 17), (13, 7), 1, 1, "terre_3")
    t.poly([(12, 8), (17, 3), (14, 9)], "ciel_4")
    t.poly([(13, 7), (11, 5), (12, 8)], "ciel_4")
    t.poly([(13, 9), (15, 11), (12, 10)], "ciel_4")
    t.ligne((11, 9), (13, 11), "sable_3")


def ocre(t):
    t.poly([(4, 12), (8, 6), (14, 5), (17, 10), (14, 16), (7, 16)], "sable_1")
    t.poly([(8, 7), (13, 6), (15, 10), (11, 12)], "sable_2")
    t.ligne((6, 13), (12, 13), "fruit_1")
    t.ligne((9, 15), (14, 14), "fruit_1")


def gravats_ocre(t):
    for (x, y, r, c) in ((5, 14, 3, "pierre_1"), (11, 15, 3.5, "pierre_1"), (16, 14, 2.5, "pierre_2"),
                         (8, 10, 2.8, "sable_1"), (13, 10, 2.5, "pierre_2"), (10, 6.5, 2.2, "sable_1")):
        t.ellipse(x, y, r, r * 0.8, c)
    t.px(8, 9, "sable_2")
    t.px(10, 6, "sable_2")


def pierre(t):
    t.poly([(3, 15), (4, 8), (9, 4), (16, 6), (17, 14), (12, 17)], "pierre_1")
    t.poly([(4, 8), (9, 4), (16, 6), (10, 9)], "pierre_2")
    t.ligne((10, 9), (12, 16), "roche_ombre")


def andouiller(t):
    t.membre((4, 17), (12, 4), 1.5, 0.8, "terre_4")
    for (a, b) in (((7, 12), (13, 10)), ((9, 8), (15, 6)), ((6, 14), (3, 9))):
        t.membre(a, b, 1, 0.5, "terre_4")
    t.ellipse(4, 17, 2, 1.5, "terre_3")


def percuteur(t):
    t.ellipse(10, 10.5, 7, 6, "pierre_2")
    t.ellipse(9, 9.5, 5, 4, "ciel_4")
    t.ellipse(10, 10.5, 5.5, 4.5, "pierre_2")
    t.poly([(14, 7), (17, 10), (15, 13)], "pierre_1")
    t.px(7, 8, "ciel_4")


def pic_pierre(t):
    t.membre((4, 17), (12, 6), 1, 1, "terre_3")
    t.poly([(8, 6), (17, 3), (13, 8)], "pierre_2")
    t.ligne((9, 6), (16, 3), "ciel_4")
    t.rect(11, 6, 13, 8, "terre_2")


def pic_andouiller(t):
    t.membre((4, 17), (11, 5), 1.6, 1.2, "terre_4")
    t.membre((11, 6), (17, 8), 1.2, 0.5, "terre_4")
    t.ellipse(4, 17, 2, 1.5, "terre_3")
    t.ligne((6, 15), (10, 8), "terre_3")


def pot(t):
    t.ellipse(10, 12, 6.5, 5.5, "terre_2")          # panse
    t.rect(7, 4, 13, 7, "terre_2")                  # col
    t.rect(6, 4, 14, 4, "terre_3")                  # lèvre
    t.ellipse(8, 11, 3, 3.5, "terre_1")             # reflet
    t.ligne((5, 12), (15, 12), "terre_4")           # décor incisé


def malachite(t):
    t.poly([(3, 14), (5, 7), (11, 4), (17, 7), (16, 15), (9, 17)], "vegetation_3")
    t.ligne((5, 9), (15, 8), "eau_1")
    t.ligne((4, 12), (16, 11), "eau_1")
    t.ligne((6, 15), (14, 14), "vegetation_2")
    t.px(10, 6, "ciel_3")


def argile(t):
    t.ellipse(10, 12, 7.5, 5, "terre_1")
    t.ellipse(9, 11, 5, 3, "sable_2")
    t.ligne((6, 13), (12, 14), "terre_3")


def galet_taille(t):
    t.ellipse(10, 11, 7, 5.5, "pierre_1")               # galet roulé
    t.ellipse(9, 10, 5, 3.5, "pierre_2")
    t.poly([(13, 6), (18, 9), (17, 15), (13, 15)], "nuit_2")   # enlèvements : le tranchant
    t.ligne((14, 7), (17, 14), "ciel_3")
    t.px(7, 9, "ciel_4")


def lance(t):
    t.membre((2, 18), (15, 5), 0.8, 0.8, "terre_3")      # hampe
    t.poly([(14, 6), (18, 2), (16, 7)], "pierre_2")      # pointe affûtée
    t.ligne((15, 5), (17, 3), "ciel_4")
    t.rect(13, 6, 14, 7, "terre_4")


def radeau(t):
    for k in range(5):
        x = 3 + k * 3
        t.rect(x, 7, x + 2, 15, "terre_2" if k % 2 else "terre_3")
        t.px(x + 1, 7, "terre_4")
    t.rect(3, 9, 17, 9, "sable_3")
    t.rect(3, 13, 17, 13, "sable_3")
    t.rect(1, 16, 19, 17, "eau_2")


def pirogue(t):
    t.poly([(1, 10), (19, 10), (16, 15), (4, 15)], "terre_2")
    t.rect(3, 10, 17, 11, "terre_1")
    t.rect(4, 12, 16, 12, "terre_3")
    t.membre((12, 5), (8, 13), 0.7, 0.7, "terre_3")       # pagaie
    t.rect(1, 16, 19, 17, "eau_2")


def temps(t):
    """Durée d'étude : sablier (pictogramme d'interface)."""
    t.rect(5, 3, 15, 4, "terre_3")
    t.rect(5, 16, 15, 17, "terre_3")
    t.poly([(6, 5), (14, 5), (10, 10)], "ciel_3")
    t.poly([(10, 10), (14, 15), (6, 15)], "ciel_3")
    t.poly([(8, 13), (12, 13), (13, 15), (7, 15)], "sable_2")
    t.ligne((10, 10), (10, 13), "sable_2")


ICONES = {
    "silex": silex, "eclat": eclat, "bois": bois, "baies": baies, "viande_crue": viande_crue,
    "viande_cuite": viande_cuite, "peau": peau, "os": os_, "cuir": cuir,
    "vetement_chaud": vetement_chaud, "vetement_leger": vetement_leger, "fruits": fruits,
    "noix": noix, "champignons": champignons, "poisson_cru": poisson_cru,
    "poisson_grille": poisson_grille, "coquillages": coquillages, "harpon": harpon, "ocre": ocre,
    "gravats_ocre": gravats_ocre, "pierre": pierre, "andouiller": andouiller,
    "percuteur": percuteur, "pic_pierre": pic_pierre, "pic_andouiller": pic_andouiller,
    "radeau": radeau, "pirogue": pirogue, "pot": pot, "galet_taille": galet_taille, "lance": lance, "malachite": malachite, "argile": argile,
}


def icone(dessin):
    t = Toile(P, 20, 20)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    return t.img


def main():
    for nom, dessin in ICONES.items():
        sauver(icone(dessin), "ui/ressources/%s.png" % nom)
    sauver(icone(temps), "ui/temps.png")


if __name__ == "__main__":
    main()
