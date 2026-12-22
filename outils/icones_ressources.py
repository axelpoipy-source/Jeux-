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


def cape_fourrure(t):
    """Peau à poils jetée sur les épaules, nouée au cou d'un lacet : bord frangé de poils."""
    t.poly([(7, 3), (13, 3), (17, 8), (18, 16), (14, 18), (10, 16), (6, 18), (2, 16), (3, 8)], "terre_3")
    t.poly([(8, 4), (12, 4), (14, 8), (10, 7), (6, 8)], "terre_4")
    for x in range(3, 18, 2):
        t.px(x, 17 if x % 4 == 1 else 16, "terre_4")
    t.ligne((9, 4), (11, 6), "sable_3")                # lacet du cou
    t.ligne((5, 10), (6, 14), "terre_2")
    t.ligne((15, 10), (14, 14), "terre_2")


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


def pagaie(t):
    """Pagaie taillée d'une pièce : manche à pommeau, pale en feuille de saule."""
    t.membre((4, 3), (12, 12), 1, 1, "terre_3")
    t.px(3, 2, "terre_4")
    t.poly([(11, 9), (16, 11), (19, 17), (18, 19), (12, 16), (9, 11)], "sable_1")
    t.ligne((12, 12), (16, 16), "sable_2")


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


# ------------------------------------------------------------------ artisanat (20 recettes, 17/12)
def feuilles(t):
    for (cx, cy, a, c) in ((7, 12, -0.5, "vegetation_2"), (13, 11, 0.6, "vegetation_3"), (10, 7, 0.1, "roux_3"), (10, 14, 1.4, "vegetation_4")):
        dx, dy = math.cos(a) * 5, math.sin(a) * 5
        t.membre((cx - dx, cy - dy), (cx + dx, cy + dy), 0.5, 0.5, c)
        t.ellipse(cx, cy, 3.2, 2.4, c)
        t.ligne((cx - dx * .8, cy - dy * .8), (cx + dx * .8, cy + dy * .8), "vegetation_1")


def herbes(t):
    for k, x in enumerate((5, 8, 11, 14)):
        t.ligne((x, 17), (x - 2 + k, 3 + k % 2), "vegetation_3" if k % 2 else "sable_2")
        t.ligne((x + 1, 17), (x + 2, 6), "sable_3")
    t.rect(4, 13, 16, 14, "terre_3")                # brassée liée


def fibres(t):
    # écheveau de tiges souples qui s'écartent vers le haut, lié au milieu
    for k, (x0, x1) in enumerate(((8, 3), (9, 7), (10, 11), (11, 15), (12, 18))):
        c = "vegetation_2" if k % 2 else "sable_2"
        t.ligne((10, 18), (x1, 2), c)
        t.ligne((x0, 18), (x1 - 1 if x1 > 10 else x1 + 1, 3), c)
    t.rect(7, 11, 13, 12, "terre_3")


def ecorce_bouleau(t):
    t.poly([(3, 6), (16, 4), (17, 13), (4, 16)], "ciel_4")
    t.poly([(3, 6), (16, 4), (15, 7), (4, 9)], "ciel_3")
    for (x, y) in ((6, 11), (10, 9), (13, 12), (8, 14)):
        t.rect(x, y, x + 2, y, "nuit_1")


def graisse(t):
    t.ellipse(10, 12, 7, 5, "sable_2")
    t.ellipse(9, 11, 5, 3.5, "sable_3")
    t.ellipse(8, 10, 2, 1.2, "ciel_4")
    t.poly([(4, 13), (16, 13), (15, 16), (5, 16)], "terre_4")


def sable(t):
    t.poly([(2, 16), (7, 8), (12, 6), (18, 16)], "sable_2")
    t.poly([(7, 8), (12, 6), (14, 10), (9, 11)], "sable_3")
    for (x, y) in ((6, 14), (10, 13), (13, 15), (11, 10)):
        t.px(x, y, "terre_4")


def cereales(t):
    for x0 in (6, 10, 14):
        t.ligne((x0, 18), (x0 - 1, 8), "sable_2")
        for y in range(3, 9, 2):
            t.px(x0 - 2, y, "sable_3")
            t.px(x0, y, "sable_3")
        t.ligne((x0 - 1, 2), (x0 - 1, 8), "sable_1")


def colle(t):
    t.ellipse(10, 12, 7, 4.5, "nuit_2")
    t.ellipse(9, 11, 4, 2.5, "nuit_1")
    t.px(7, 10, "ciel_2")
    t.membre((11, 11), (15, 3), 1, 1, "terre_3")      # bâtonnet trempé dans la poix


def resine(t):
    t.poly([(3, 4), (16, 3), (18, 9), (15, 13), (4, 12), (2, 8)], "terre_1")      # éclat d'écorce
    for x in (5, 9, 13, 16):
        t.ligne((x, 5), (x, 11), "terre_2")
    t.ellipse(10, 8, 6, 3.6, "roux_4")                # résine figée
    for (x, bas) in ((6, 13), (10, 17), (14, 14)):    # gouttes qui pendent
        t.ligne((x - 1, 9), (x - 1, bas - 1), "roux_4")
        t.ligne((x, 9), (x, bas), "sable_1")
        t.ligne((x + 1, 9), (x + 1, bas - 1), "sable_2")
    t.ellipse(10, 8, 4.6, 2.4, "sable_1")
    t.ellipse(11, 8.6, 3.4, 1.5, "sable_2")
    t.ligne((11, 10), (13, 9), "sable_3")
    t.px(10, 16, "sable_3")
    t.ligne((7, 6), (9, 6), "ciel_4")
    t.px(6, 7, "ciel_4")


def cordelette(t):
    for k in range(7):
        x = 3 + k * 2
        t.ligne((x, 6 + (k % 2) * 2), (x + 2, 8 - (k % 2) * 2), "sable_2")
        t.ligne((x, 11 + (k % 2) * 2), (x + 2, 13 - (k % 2) * 2), "sable_3")
    t.ligne((3, 8), (3, 12), "sable_2")


def biface(t):
    t.poly([(10, 2), (15, 8), (14, 15), (10, 18), (6, 15), (5, 8)], "pierre_1")
    t.poly([(10, 2), (15, 8), (10, 11), (5, 8)], "pierre_2")
    t.ligne((10, 4), (10, 16), "roche_ombre")
    t.px(8, 7, "ciel_4")


def racloir(t):
    t.poly([(3, 9), (15, 4), (17, 12), (6, 15)], "pierre_2")
    t.ligne((3, 9), (15, 4), "ciel_4")
    for x in range(4, 15, 2):
        t.px(x, 9 - (x - 3) * 5 // 12 + 1, "roche_ombre")


def epieu(t):
    t.membre((3, 17), (15, 5), 1.1, 0.9, "terre_3")
    t.poly([(14, 6), (18, 2), (16, 7)], "brun_2")       # pointe durcie, noircie au feu
    t.ligne((5, 15), (13, 7), "terre_4")


def lance(t):
    t.membre((2, 18), (13, 7), 1, 1, "terre_3")
    t.poly([(12, 8), (18, 2), (15, 9)], "nuit_2")
    t.ligne((13, 7), (17, 3), "ciel_1")
    t.rect(11, 8, 13, 10, "sable_2")                   # ligature


def torche(t):
    t.membre((7, 18), (12, 8), 1.1, 1.1, "terre_3")
    t.rect(10, 7, 14, 10, "ciel_4")                     # rouleau d'écorce de bouleau
    t.poly([(10, 7), (12, 1), (15, 7)], "feu_1")
    t.poly([(11, 7), (12, 3), (14, 7)], "feu_2")


def lampe_graisse(t):
    t.ellipse(10, 14, 8, 4, "pierre_1")
    t.ellipse(10, 12.5, 6, 2.5, "pierre_2")
    t.ellipse(10, 12.5, 4.5, 1.5, "sable_2")
    t.poly([(8, 12), (10, 5), (12, 12)], "feu_1")
    t.poly([(9, 12), (10, 8), (11, 12)], "feu_2")


def panier(t):
    t.poly([(3, 7), (17, 7), (15, 17), (5, 17)], "sable_2")
    for y in range(9, 17, 3):
        t.ligne((4, y), (16, y), "terre_3")
    for x in range(6, 16, 3):
        t.ligne((x, 8), (x, 16), "sable_3")
    t.rect(3, 6, 17, 7, "terre_3")


def arc(t):
    for k in range(9):
        y = 2 + k * 2
        x = 6 + abs(k - 4) * 1.4
        t.ellipse(x, y, 1.2, 1.2, "terre_3")
    t.ligne((12, 2), (12, 18), "sable_3")              # corde
    t.ligne((4, 10), (18, 10), "terre_4")              # flèche
    t.poly([(16, 8), (19, 10), (16, 12)], "pierre_2")


def propulseur(t):
    t.membre((3, 16), (15, 6), 1.3, 1, "terre_4")
    t.ellipse(15, 5, 2, 2, "terre_3")                  # crochet sculpté
    t.ligne((4, 11), (18, 4), "terre_3")              # sagaie posée
    t.poly([(17, 3), (19, 2), (18, 5)], "pierre_2")


def filet(t):
    for k in range(5):
        t.ligne((3 + k * 3, 3), (3 + k * 3, 17), "sable_2")
        t.ligne((3, 3 + k * 3.5), (15, 3 + k * 3.5), "sable_3")
    t.ellipse(16, 16, 2, 2, "pierre_2")                # lest


def hamecon(t):
    t.membre((11, 2), (11, 12), 1, 1, "ciel_4")
    for k in range(6):
        a = math.pi * k / 5
        t.ellipse(11 - 3.5 + 3.5 * math.cos(a), 12 + 3.5 * math.sin(a), 1, 1, "ciel_4")
    t.poly([(6, 12), (8, 9), (8, 13)], "ciel_4")
    t.ligne((11, 2), (15, 1), "sable_2")


def faucille(t):
    t.membre((3, 17), (8, 11), 1.3, 1.3, "terre_3")
    for k in range(5):
        a = math.pi * (0.6 + k * 0.18)
        t.ellipse(12 + 6 * math.cos(a), 11 - 6 * math.sin(a), 1.4, 1.4, "terre_4")
    for k in range(3):
        a = math.pi * (0.75 + k * 0.2)
        t.poly([(12 + 5 * math.cos(a), 11 - 5 * math.sin(a)), (12 + 8 * math.cos(a), 11 - 8 * math.sin(a)),
                (12 + 6 * math.cos(a + .2), 11 - 6 * math.sin(a + .2))], "pierre_2")


def hache_polie(t):
    t.membre((5, 18), (11, 4), 1.2, 1.2, "terre_3")
    t.ellipse(13, 7, 5, 3, "lointain_3")
    t.ellipse(12, 6, 3, 1.5, "ciel_4")
    t.ligne((17, 4), (17, 10), "lointain_4")


def viande_sechee(t):
    for k, x in enumerate((5, 10, 15)):
        t.poly([(x - 2, 3), (x + 1, 3), (x + 2 - k % 2, 17), (x - 1, 17)], "roux_2")
        t.ligne((x - 1, 5), (x, 15), "roux_3")
    t.ligne((2, 3), (18, 3), "terre_3")


def collier(t):
    for k in range(9):
        a = math.pi * (0.1 + 0.8 * k / 8)
        x, y = 10 + 7 * math.cos(a), 5 + 10 * math.sin(a)
        t.ellipse(x, y, 1.6, 1.4, "ciel_4" if k % 2 else "sable_3")
    t.ligne((3, 6), (17, 6), "terre_3")


ICONES = {
    "silex": silex, "eclat": eclat, "bois": bois, "baies": baies, "viande_crue": viande_crue,
    "viande_cuite": viande_cuite, "peau": peau, "os": os_, "cuir": cuir,
    "cape_fourrure": cape_fourrure, "vetement_chaud": vetement_chaud, "vetement_leger": vetement_leger, "fruits": fruits,
    "noix": noix, "champignons": champignons, "poisson_cru": poisson_cru,
    "poisson_grille": poisson_grille, "coquillages": coquillages, "harpon": harpon, "pagaie": pagaie, "ocre": ocre,
    "gravats_ocre": gravats_ocre, "pierre": pierre, "andouiller": andouiller,
    "percuteur": percuteur, "pic_pierre": pic_pierre, "pic_andouiller": pic_andouiller,
    "radeau": radeau, "pirogue": pirogue, "pot": pot, "malachite": malachite, "argile": argile,
    "feuilles": feuilles, "herbes": herbes, "fibres": fibres, "ecorce_bouleau": ecorce_bouleau, "graisse": graisse, "sable": sable,
    "cereales": cereales, "resine": resine, "colle": colle, "cordelette": cordelette, "biface": biface, "racloir": racloir,
    "epieu": epieu, "lance": lance, "torche": torche, "lampe_graisse": lampe_graisse, "panier": panier,
    "arc": arc, "propulseur": propulseur, "filet": filet, "hamecon": hamecon, "faucille": faucille,
    "hache_polie": hache_polie, "viande_sechee": viande_sechee, "collier": collier,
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
