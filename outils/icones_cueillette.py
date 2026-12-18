#!/usr/bin/env python3
"""Icônes des ressources de la cueillette (data/ressources/cueillette.json) : une icône par baie,
fruit, grain et légume, 20x20 pixels fins dans la palette de l'âge, comme outils/icones_ressources.py.
Chaque icône est une forme (grappe, fruit, coque, épi, gousse, racine…) avec ses couleurs.

Usage : python3 outils/icones_cueillette.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402
from icones_ressources import icone  # noqa: E402

V = "vegetation_3"


def grappe(c1, c2, n=5, petite=False, feuille=V):
    def d(t):
        t.poly([(10, 2), (15, 5), (11, 7)], feuille)
        r = 2.0 if petite else 2.6
        pts = [(7, 9), (12, 9), (9.5, 12.5), (5.5, 13), (14, 13), (10, 16), (7, 16)][:n]
        for (x, y) in pts:
            t.ellipse(x, y, r, r, c1)
            t.px(x - 1, y - 1, c2)
    return d


def mure(c1, c2):
    def d(t):
        t.poly([(9, 2), (14, 4), (10, 6)], V)
        t.ellipse(10, 11, 5, 6.5, c1)
        for y in range(6, 17, 2):
            for x in range(6 + (y // 2) % 2, 15, 2):
                t.px(x, y, c2)
    return d


def fruit(c1, c2, rx=6.5, ry=6, tige=True, poire=False):
    def d(t):
        if poire:
            t.ellipse(10, 13, 6, 5.5, c1)
            t.ellipse(10, 8, 3.5, 4, c1)
            t.ellipse(9, 12, 4, 3.5, c2)
        else:
            t.ellipse(10, 11.5, rx, ry, c1)
            t.ellipse(9, 10.5, rx - 1.5, ry - 1.5, c2)
        if tige:
            t.ligne((10, 6), (11, 3), "terre_2")
            t.poly([(11, 4), (16, 3), (13, 6)], V)
        t.px(7, 9, "ciel_4")
    return d


def paire(c1, c2, r=3.5):
    """Deux petits fruits sur leurs queues (merises, cornouilles, olives, jujubes, dattes)."""
    def d(t):
        t.ligne((10, 3), (6, 10), "terre_2")
        t.ligne((10, 3), (14, 10), "terre_2")
        for x in (6, 14):
            t.ellipse(x, 13, r, r + 0.5, c1)
            t.px(x - 1, 12, c2)
    return d


def coque(c1, c2, c3="terre_2", pointe=False):
    def d(t):
        t.ellipse(10, 11, 6.5, 6.5, c1)
        t.ellipse(9, 10, 4.5, 4.5, c2)
        if pointe:
            t.poly([(7, 6), (10, 1), (13, 6)], c1)
        else:
            t.ligne((10, 4), (10, 17), c3)
    return d


def epi(c1, c2, barbes=False, panicule=False):
    def d(t):
        for x0 in (6, 10, 14):
            t.ligne((x0, 18), (x0 - 1, 8), "vegetation_4")
            if panicule:
                for (dx, y) in ((-2, 3), (0, 2), (1, 5), (-2, 6), (0, 7)):
                    t.px(x0 - 1 + dx, y, c1)
            else:
                for y in range(3, 9, 2):
                    t.px(x0 - 2, y, c1)
                    t.px(x0, y, c1)
                t.ligne((x0 - 1, 2), (x0 - 1, 8), c2)
            if barbes:
                t.ligne((x0 - 1, 2), (x0 - 2, 0), c2)
    return d


def gousse(c1, c2, grain):
    def d(t):
        t.poly([(3, 13), (8, 7), (16, 4), (17, 6), (10, 12), (5, 15)], c1)
        t.ligne((5, 13), (16, 5), c2)
        for (x, y) in ((7, 15), (11, 15), (15, 15)):
            t.ellipse(x, y, 2, 2, grain)
    return d


def graines(c1, c2):
    def d(t):
        for (x, y) in ((6, 8), (11, 7), (15, 9), (8, 12), (13, 12), (6, 16), (11, 16), (15, 15)):
            t.ellipse(x, y, 2.4, 2, c1)
            t.px(x - 1, y - 1, c2)
    return d


def racine(c1, c2, fanes=V):
    def d(t):
        for (a, b) in (((10, 6), (6, 1)), ((10, 6), (10, 0)), ((10, 6), (14, 1))):
            t.ligne(a, b, fanes)
        t.poly([(7, 6), (13, 6), (10, 19)], c1)
        t.ligne((9, 8), (10, 16), c2)
    return d


def feuilles(c1, c2, nervure="vegetation_5"):
    def d(t):
        t.poly([(3, 17), (5, 6), (10, 2), (9, 12)], c1)
        t.poly([(9, 18), (12, 6), (17, 3), (16, 13)], c2)
        t.ligne((4, 16), (9, 4), nervure)
        t.ligne((10, 17), (16, 5), nervure)
    return d


def bulbe(c1, c2):
    def d(t):
        t.ligne((10, 9), (8, 1), V)
        t.ligne((10, 9), (12, 1), V)
        t.ellipse(10, 13, 5.5, 5, c1)
        t.ellipse(9, 12, 3.5, 3, c2)
        t.ligne((8, 18), (12, 18), "terre_3")
    return d


def tubercule(c1, c2):
    def d(t):
        t.poly([(3, 9), (9, 6), (17, 9), (16, 15), (9, 17), (4, 14)], c1)
        t.ellipse(8, 10, 3.5, 2, c2)
        for (x, y) in ((6, 13), (12, 12), (14, 10)):
            t.px(x, y, "terre_1")
    return d


def melon(c1, c2):
    def d(t):
        t.ellipse(10, 11, 7.5, 7, c1)
        for x in (5, 9, 13):
            t.ligne((x, 5), (x + 1, 17), c2)
        t.ligne((10, 4), (12, 1), "terre_2")
    return d


def macre(c1, c2):
    def d(t):
        t.poly([(2, 8), (10, 6), (18, 8), (14, 11), (10, 16), (6, 11)], c1)
        t.ellipse(10, 10, 3, 3, c2)
    return d


def pousses(c1, c2):
    def d(t):
        for x in (6, 10, 14):
            t.ligne((x, 18), (x, 4 + (x % 3)), c1)
            t.ellipse(x, 4 + (x % 3), 1.5, 2, c2)
    return d


ICONES = {
    "mure": mure("nuit_1", "ciel_1"), "framboise": mure("fruit_1", "fruit_2"),
    "myrtille": grappe("ciel_1", "ciel_2"), "baie_sureau": grappe("nuit_1", "nuit_2", 7, True),
    "groseille": grappe("fruit_1", "ciel_3", 7, True), "cynorrhodon": paire("fruit_1", "fruit_2", 3),
    "baie_genievre": grappe("ciel_1", "pierre_2", 5, True, "aiguille_2"), "arbouse": grappe("fruit_1", "sable_3", 3),
    "cassis": grappe("nuit_1", "ciel_1", 6), "airelle": grappe("fruit_1", "fruit_2", 6, True, "vegetation_2"),
    "camarine": grappe("nuit_1", "nuit_2", 5, True, "vegetation_2"), "canneberge": grappe("fruit_1", "ciel_3", 4),
    "plaquebiere": mure("sable_2", "sable_3"), "argouse": grappe("sable_2", "sable_3", 7, True, "pierre_2"),
    "fraise_des_bois": fruit("fruit_1", "fruit_2", 4, 4.5), "prunelle": grappe("ciel_1", "ciel_2", 4),
    "cenelle": grappe("fruit_1", "fruit_2", 6, True, "vegetation_2"), "cornouille": paire("fruit_1", "fruit_2"),
    "raisin_sauvage": grappe("nuit_2", "ciel_1", 7), "baie_grewia": grappe("terre_3", "terre_4", 5),
    "baie_salvadora": grappe("fruit_2", "ciel_3", 7, True),
    "pomme": fruit("vegetation_4", "vegetation_5"), "poire": fruit("sable_2", "sable_3", poire=True),
    "merise": paire("fruit_1", "fruit_2"), "prune": fruit("ciel_1", "ciel_2", 5.5, 6.5),
    "figue": fruit("nuit_2", "fruit_1", 6, 6.5), "olive": paire("vegetation_1", "vegetation_2", 3),
    "fruit_marula": fruit("sable_2", "sable_3"), "jujube": paire("terre_2", "fruit_1"),
    "datte": paire("terre_3", "terre_4", 3), "sorbe": grappe("fruit_1", "sable_2", 7, True),
    "noix_commune": coque("terre_4", "sable_3"), "chataigne": coque("terre_2", "terre_3", pointe=True),
    "noisette": coque("terre_3", "terre_4", pointe=True), "pistache": coque("vegetation_4", "fruit_2", "vegetation_2"),
    "engrain_sauvage": epi("sable_3", "sable_1"), "orge_sauvage": epi("sable_2", "sable_1", barbes=True),
    "avoine_sauvage": epi("vegetation_5", "vegetation_4", panicule=True), "seigle_sauvage": epi("pierre_2", "pierre_1", barbes=True),
    "sorgho_sauvage": epi("terre_2", "terre_3", panicule=True), "riz_sauvage": epi("sable_2", "vegetation_4", panicule=True),
    "ble_amidonnier": epi("sable_3", "sable_2"), "orge": epi("sable_3", "sable_2", barbes=True),
    "lentille_sauvage": graines("terre_3", "terre_4"), "pois_sauvage": gousse("vegetation_3", "vegetation_4", "vegetation_4"),
    "pois_chiche_sauvage": graines("sable_2", "sable_3"), "vesce": graines("nuit_2", "terre_2"),
    "lentille": graines("sable_1", "sable_2"), "pois": gousse("vegetation_4", "vegetation_5", "vegetation_5"),
    "carotte_sauvage": racine("ciel_4", "sable_3"), "ail_des_ours": feuilles("vegetation_2", "vegetation_3"),
    "oignon_sauvage": bulbe("fruit_2", "ciel_3"), "asperge_sauvage": pousses("vegetation_3", "vegetation_4"),
    "ortie": feuilles("vegetation_1", "vegetation_2", "vegetation_3"), "chou_sauvage": feuilles("pierre_1", "vegetation_3", "pierre_2"),
    "bette_maritime": feuilles("vegetation_2", "vegetation_4", "fruit_2"), "racine_massette": racine("sable_3", "ciel_4", "vegetation_2"),
    "macre": macre("terre_1", "terre_2"), "igname_sauvage": tubercule("terre_2", "terre_3"),
    "melon_tsamma": melon("vegetation_4", "vegetation_3"), "oxyrie": feuilles("vegetation_3", "fruit_1", "fruit_2"),
    "legumineuses": gousse("vegetation_3", "vegetation_4", "sable_2"), "legumes": racine("sable_3", "ciel_4"),
}


def main():
    for nom, dessin in ICONES.items():
        sauver(icone(dessin), "ui/ressources/%s.png" % nom)
    print("%d icônes" % len(ICONES))


if __name__ == "__main__":
    main()
