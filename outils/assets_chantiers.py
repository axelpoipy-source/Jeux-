#!/usr/bin/env python3
"""Pièces des chantiers (demande d'Axel du 22/12) : chaque ressource déposée sur un plan ajoute SA
pièce au bâtiment. Une bûche déposée = une perche dressée ; des feuilles = un pan de toit couvert.

Pour chaque bâtiment, PLANS dit : les zones du dessin final (formes grossières, le contour exact
est retrouvé en suivant les traits du dessin) et l'ordre de construction, une pièce par unité du
coût. Une pièce a une partie visible (morceau exact du dessin final) et parfois une partie cachée
à la fin (charpente, noyau de moellons), dessinée ici et recouverte par les pièces suivantes.
Toutes les pièces posées redonnent le dessin final au pixel près.

Sortie : assets/sprites/chantiers/<bâtiment>.png (planche des pièces) et data/chantiers.json.
Usage : python3 outils/assets_chantiers.py [planche_de_controle.png]
À relancer si le dessin d'un bâtiment ou son coût change (tests/test_chantiers.gd le vérifie).
"""
import glob
import heapq
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ECHELLE = 2


# ------------------------------------------------------------------ formes (en pixels d'art)
def L(*p, w=3):
    """Trait brisé x1,y1,x2,y2… d'épaisseur w."""
    return ("L", p, w)


def P(*p):
    """Polygone x1,y1,x2,y2…"""
    return ("P", p, 0)


def E(x, y, rx, ry=None):
    """Ellipse de centre x,y."""
    return ("E", (x, y, rx, ry or rx), 0)


def R(x1, y1, x2, y2):
    return ("P", (x1, y1, x2, y1, x2, y2, x1, y2), 0)


def F(forme, couleur):
    """La forme, limitée aux pixels d'une couleur (COULEURS)."""
    return ("F", forme, couleur)


COULEURS = {
    "vert": lambda r, g, b: (g > r + 4) & (g > b + 10),
    "clair": lambda r, g, b: (r + g + b > 480),
    "ivoire": lambda r, g, b: (r > 150) & (g > 125) & (b > 90),
    "ocre": lambda r, g, b: (r - b > 62) & (r > 100),
    "sombre": lambda r, g, b: (r + g + b < 190),
    "jaune": lambda r, g, b: (r > 170) & (g > 140) & (r - b > 70),
    "bleu": lambda r, g, b: (b > r + 12),
    "gris": lambda r, g, b: (abs(r - b) < 26) & (r + g + b > 150),
}
TOUT = ("T", None, 0)


def masque(f, art):
    h, w = art.shape[:2]
    if f[0] == "T":
        return art[..., 3] > 25
    if f[0] == "F":
        r, g, b = (art[..., i].astype(int) for i in range(3))
        return masque(f[1], art) & COULEURS[f[2]](r, g, b)
    im = Image.new("1", (w, h))
    d = ImageDraw.Draw(im)
    if f[0] == "L":
        d.line(f[1], fill=1, width=f[2], joint="curve")
    elif f[0] == "P":
        d.polygon(f[1], fill=1)
    else:
        x, y, rx, ry = f[1]
        d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=1)
    return np.array(im)


# ------------------------------------------------------------------ pièces de charpente et noyaux
def perche(*p, w=4):
    return ("perche", p, w)


def noyau(matiere, forme, n, **k):
    """n morceaux d'une matière cachée à la fin (moellons, argile, sable, terre…)."""
    return ("noyau", matiere, forme, n, k)


def bouche(zone):
    """Le dessin final sans ce que la zone y ajoute (roche sans peinture, terre sans pousses)."""
    return ("bouche", zone)


# Coût des bâtiments : data/recettes/*.json. Une étape : (ressource, zones, nombre, options).
#   zones : nom d'une zone, à partager en « nombre » morceaux (assises du bas vers le haut), ou
#   liste de noms (un par pièce ; un tuple réunit plusieurs zones) ; None : pièces cachées seules.
#   options : caches = une liste de dessins cachés par pièce ; rangs, pente, sens du partage.
def et(res, zones, n=0, **k):
    return (res, zones, n, k)


PLANS = {}

PLANS["abri_branches"] = {
    "zones": [
        ("cote", P(56, 15, 120, 0, 120, 108, 60, 108, 52, 60, 44, 28)),
        ("devant", P(0, 20, 44, 24, 60, 70, 60, 108, 0, 108)),
        ("av_d", L(40, 22, 57, 60, 77, 98)), ("av_g", L(12, 76, 38, 35, 51, 21)), ("av_g", L(2, 74, 11, 69)),
        ("croix", L(75, 5, 82, 13)), ("croix", L(88, 7, 80, 13)), ("croix", L(65, 13, 68, 19)),
        ("croix", L(72, 13, 66, 22)), ("croix", L(61, 18, 55, 26)), ("croix", L(53, 21, 55, 26)),
        ("pied", L(86, 82, 90, 92)), ("pied", L(68, 82, 74, 94)),
        ("porte", L(31, 53, 31, 84)), ("porte", L(53, 60, 53, 92)), ("porte", L(31, 53, 54, 59)),
        ("branche", L(79, 105, 88, 97, 100, 90, 115, 83)), ("branche", L(82, 94, 90, 97)), ("branche", L(99, 92, 96, 104)),
        ("branche", L(107, 88, 108, 93))],
    "ordre": [
        et("bois", ["av_d", "av_g", "croix", "pied", "porte", "branche"],
           caches=[[], [], [perche(44, 28, 84, 11)], [perche(78, 9, 113, 74), perche(86, 10, 62, 60), perche(70, 18, 91, 92)], [],
                   [perche(54, 48, 106, 42), perche(60, 72, 113, 62), perche(24, 50, 50, 46, w=3)]]),
        et("feuilles", ["devant"]), et("feuilles", "cote", 3)]}

PLANS["tente_peaux"] = {
    "zones": [("peau", TOUT), ("h1", L(41, 8, 49, 24, w=2)), ("h2", L(47, 9, 50, 24, w=2)), ("h3", L(52, 4, 52, 24)),
              ("h4", L(61, 5, 54, 24, w=2)), ("h5", L(63, 13, 56, 24, w=2))],
    "ordre": [
        et("bois", ["h1", "h5", "h2", "h4", "h3", None],
           caches=[[perche(41, 8, 52, 27, 87, 105)], [perche(63, 12, 52, 27, 13, 103)], [perche(47, 8, 52, 27, 62, 111)],
                   [perche(61, 5, 52, 27, 33, 110)], [perche(52, 4, 52, 27, 98, 88)], [perche(52, 25, 6, 88), perche(24, 66, 80, 66, w=3)]]),
        et("cuir", "peau", 4, rangs=1)]}

PLANS["maison_torchis"] = {
    "zones": [
        ("mur", TOUT), ("toit", P(71, 0, 90, 12, 144, 58, 134, 82, 100, 90, 71, 94, 40, 90, 8, 80, 0, 60, 55, 12)),
        ("r1", P(0, 80, 15, 80, 15, 115, 0, 115)), ("r2", E(39, 129, 13, 8)), ("r3", P(130, 82, 144, 82, 144, 112, 132, 112)),
        ("pg", L(18, 84, 18, 110)), ("pg", L(33, 92, 33, 118)), ("pp", L(58, 98, 58, 131)), ("pp", L(82, 98, 84, 130, w=7)),
        ("pd", L(110, 92, 110, 114)), ("pd", L(126, 82, 126, 108)), ("lin", L(55, 95, 90, 95, w=5)),
        ("rond", L(13, 116, 20, 122, w=9)), ("rond", L(97, 131, 134, 114, w=9))],
    "ordre": [
        et("bois", ["pg", "pp", "pd", "lin", "rond", None, None, None],
           caches=[[], [], [], [perche(18, 84, 127, 84)], [perche(20, 100, 56, 100, w=3), perche(90, 100, 126, 100, w=3),
                   perche(20, 111, 56, 111, w=3), perche(90, 111, 126, 111, w=3)],
                   [perche(71, 10, 10, 66), perche(71, 10, 134, 66)], [perche(71, 10, 36, 82), perche(71, 10, 108, 82)],
                   [perche(71, 10, 71, 88), perche(28, 52, 116, 52, w=3), perche(46, 34, 98, 34, w=3)]]),
        et("argile", "mur", 6, rangs=2), et("herbes", "toit", 4, rangs=4), et("pierre", ["r1", "r3", "r2"])]}

PLANS["tas_bois"] = {"zones": [("b", TOUT)], "ordre": [et("bois", "b", 4, rangs=4, pente=0.48)]}

PLANS["foyer_pierres"] = {
    "zones": [("cendre", E(37, 25, 24, 12))] + [("s%d" % i, E(x, y, 5, 4)) for i, (x, y) in enumerate(
        [(7, 25), (14, 15), (25, 9), (41, 7), (56, 10), (66, 17), (70, 28), (62, 36), (46, 41), (30, 40), (14, 37)])],
    "ordre": [et("pierre", [("s9", "s10"), ("s8", "s7"), ("s0", "s1"), ("s6", "s5"), ("s2", "s3"), ("s4", "cendre")])]}

PLANS["cadre_tanner"] = {
    "zones": [("liens", TOUT), ("peau", P(20, 24, 32, 18, 46, 18, 56, 24, 52, 40, 58, 56, 40, 58, 24, 62, 26, 40)),
              ("g", L(10, 8, 19, 78)), ("g", L(12, 38, 3, 64)), ("d", L(57, 2, 65, 70)), ("haut", L(5, 18, 63, 7)),
              ("bas", L(12, 73, 69, 61))],
    "ordre": [et("bois", ["g", "d", "bas", "haut"]), et("peau", ["liens", "peau"])]}

PLANS["aire_taille"] = {
    "zones": [("outils", TOUT), ("bas", P(20, 36, 40, 40, 60, 34, 60, 42, 40, 49, 20, 44)),
              ("table", P(12, 24, 32, 15, 62, 18, 62, 28, 40, 38, 14, 32)), ("cote", E(6, 32, 6, 6)), ("cote", E(8, 42, 8, 5)),
              ("cote", E(15, 53, 6, 6)), ("cote", E(69, 36, 6, 6)), ("outils", P(38, 2, 52, 2, 66, 10, 66, 16, 48, 19, 38, 18))],
    "ordre": [et("pierre", ["bas", "table", "cote", "outils"])]}

PLANS["sechoir"] = {
    "zones": [("v1", R(16, 18, 41, 52)), ("v2", R(42, 12, 60, 50)), ("a", L(7, 18, 20, 78)), ("b", L(16, 18, 2, 68)),
              ("c", L(61, 4, 74, 62)), ("d", L(70, 3, 57, 52)), ("barre", L(2, 28, 74, 7))],
    "ordre": [et("bois", ["a", "b", "c", "d", "barre"]), et("cordelette", ["v1", "v2"])]}

PLANS["peau_provisions"] = {
    "zones": [("peau", TOUT), ("g", L(4, 7, 8, 14)), ("g", L(3, 24, 8, 26)), ("g", L(2, 66, 5, 72)),
              ("d", L(76, 7, 72, 14)), ("d", L(77, 24, 72, 26)), ("d", L(77, 66, 75, 72))],
    "ordre": [et("bois", ["g", "d"], caches=[[perche(4, 8, 16, 18, w=3), perche(3, 70, 14, 62, w=3)],
                                              [perche(76, 8, 64, 18, w=3), perche(76, 70, 66, 62, w=3)]]),
              et("peau", "peau", 2, rangs=1)]}

PLANS["remise"] = {
    "zones": [("arr", R(12, 27, 22, 67)), ("arr", R(58, 27, 68, 67)), ("et1", P(10, 33, 70, 33, 70, 46, 10, 46)),
              ("et2", P(10, 52, 70, 52, 70, 65, 10, 65)), ("cl1", R(17, 36, 62, 42)), ("cl2", R(17, 54, 62, 60)),
              ("pg", L(8, 28, 8, 78, w=6)), ("pd", L(71, 28, 71, 78, w=6)), ("toit", P(0, 0, 80, 0, 80, 29, 0, 29))],
    "ordre": [et("bois", ["pg", "pd", "arr"]), et("bois", "et2", 2, rangs=1), et("bois", "et1", 2, rangs=1),
              et("bois", None, 3, caches=[[perche(6, 26, 74, 26)], [perche(8, 26, 14, 4), perche(71, 26, 66, 4), perche(40, 26, 40, 4)],
                                           [perche(12, 5, 68, 5), perche(24, 26, 27, 4), perche(56, 26, 53, 4)]]),
              et("cordelette", ["cl2", "cl1"]), et("herbes", "toit", 4, rangs=2)]}

PLANS["fosse_reserve"] = {
    "zones": [("trou", TOUT)] + [("a", E(x, y, 4, 4)) for x, y in [(7, 32), (22, 47), (32, 50), (44, 51)]] +
             [("b", E(x, y, 4, 4)) for x, y in [(55, 50), (65, 44), (72, 36), (75, 28)]] +
             [("c", E(x, y, 4, 3)) for x, y in [(71, 22), (60, 11), (50, 9), (6, 24)]] +
             [("peau", P(12, 14, 40, 6, 58, 12, 60, 18, 14, 38, 10, 28)), ("os", L(12, 41, 70, 16, w=5)), ("os", E(4, 25, 2))],
    "ordre": [et("pierre", [("a", "trou"), "b", "c"]), et("os", ["os"]), et("peau", ["peau"])]}

PLANS["hutte_herbes"] = {
    "zones": [("paille", TOUT), ("porte", R(54, 80, 80, 110)), ("mg", L(51, 80, 52, 107)), ("md", L(82, 80, 82, 107)),
              ("crocs", L(2, 71, 6, 78, 16, 60)), ("crocs", L(136, 70, 132, 74, 124, 58)), ("piq", L(35, 104, 36, 111, w=5)),
              ("piq", L(94, 100, 97, 114, w=5)), ("piq", L(17, 92, 18, 99, w=5)), ("piq", L(125, 92, 124, 98, w=5)),
              ("lien", L(44, 38, 57, 43, 80, 43, 98, 37)), ("lien", L(32, 54, 52, 62, 86, 62, 108, 54)),
              ("lien", R(60, 2, 79, 20))],
    "ordre": [
        et("bois", [("mg", "md"), "piq", "crocs", None],
           caches=[[perche(50, 80, 84, 80)], [perche(36, 108, 42, 50, 69, 14, 97, 50, 96, 110)],
                   [perche(16, 98, 20, 50, 69, 12, 120, 50, 124, 96)],
                   [perche(18, 58, 50, 63, 90, 63, 122, 58, w=3), perche(34, 34, 57, 39, 84, 39, 106, 34, w=3), perche(69, 12, 69, 78)]]),
        et("herbes", "paille", 7, rangs=3, derriere=(["lien"], P(10, 60, 40, 14, 100, 14, 126, 60))), et("herbes", ["porte"]), et("cordelette", ["lien"])]}

PLANS["hutte_mammouth"] = {
    "zones": [
        ("cuir", TOUT), ("bg", L(33, 92, 38, 63)),
        ("def_g", L(41, 38, 28, 46, 16, 62, 15, 80, w=6)), ("def_g", P(8, 80, 24, 78, 26, 98, 8, 98)),
        ("def_d", L(53, 41, 64, 58, 69, 80, 66, 100, w=6)), ("def_d", P(54, 98, 72, 98, 72, 112, 54, 112)),
        ("femur", L(6, 54, 6, 86, w=6)), ("socle", L(77, 106, 86, 99, 114, 92, w=7)), ("arc_g", L(12, 58, 18, 40, 30, 23, w=5)),
        ("arc_g", L(30, 23, 44, 15, 58, 12, w=5)), ("arc_d", L(76, 16, 92, 28, 104, 44, 115, 68, w=5)), ("arc_d", L(118, 72, 118, 90, w=6)),
        ("arc_e", L(104, 22, 120, 38, 131, 62, w=5)), ("os_d", L(125, 94, 129, 76, 136, 64, w=6)),
        ("crane", P(34, 50, 48, 54, 60, 58, 66, 66, 60, 66, 44, 60, 32, 58)),
        ("plat", F(P(60, 18, 82, 20, 80, 32, 60, 28), "ivoire")), ("plat", F(P(66, 38, 84, 48, 84, 68, 66, 52), "ivoire")),
        ("plat", L(92, 72, 94, 92, w=5))],
    "ordre": [
        et("os", ["femur", "socle", "def_g", "def_d", "arc_g", "arc_d", "arc_e", "os_d"]),
        et("bois", ["bg", None, None, None],
           caches=[[perche(38, 60, 62, 60)], [perche(70, 8, 22, 88)], [perche(70, 8, 110, 90)], [perche(26, 40, 112, 40), perche(70, 8, 84, 96)]]),
        et("os", ["crane", "plat"]), et("cuir", "cuir", 6, rangs=3)]}

PLANS["paroi_peinte"] = {
    "zones": [("roche", TOUT), ("noir", F(P(24, 20, 66, 12, 72, 52, 24, 58), "sombre")), ("rouge_g", F(P(18, 24, 48, 20, 48, 62, 18, 62), "ocre")),
              ("rouge_d", F(P(48, 14, 70, 10, 74, 54, 48, 58), "ocre"))],
    "ordre": [et("pierre", "roche", 4, rangs=3, dessous=["noir", "rouge_g", "rouge_d"]), et("graisse", ["noir"]), et("ocre", ["rouge_g", "rouge_d"])],
    "exact": ["noir", "rouge_g", "rouge_d"]}

PLANS["tombe_ocre"] = {
    "zones": [("terre", TOUT), ("rouge", E(42, 26, 22, 11)), ("g1", R(0, 24, 22, 48)), ("g2", R(22, 38, 62, 48)), ("g3", R(62, 18, 84, 48)),
              ("bois", F(R(20, 10, 64, 34), "ivoire"))],
    "ordre": [et("pierre", ["g1", "g2", "g3"]), et("ocre", ["terre", "rouge"]), et("os", ["bois"])]}
PLANS["jarres_eau"] = {
    "zones": [("fond", TOUT), ("gauche", R(0, 10, 21, 48)), ("droite", R(34, 13, 60, 48))],
    "ordre": [et("pot", ["fond", "gauche", "droite"])]}

PLANS["tumulus"] = {
    "zones": [("terre", TOUT), ("pierres", P(0, 28, 16, 32, 28, 42, 50, 42, 68, 32, 80, 32, 80, 68, 0, 68)),
              ("stele", P(30, 2, 44, 2, 45, 24, 30, 24)),
              ("bois_g", P(5, 12, 28, 12, 30, 32, 8, 32)), ("bois_g", F(R(24, 28, 34, 42), "ivoire")),
              ("bois_d", L(38, 32, 56, 21, w=4)), ("bois_d", P(58, 18, 70, 18, 66, 30, 58, 30)), ("bois_d", F(R(48, 32, 60, 40), "ivoire")),
              ("bois_d", L(56, 65, 76, 54, w=5))],
    "ordre": [et("pierre", "pierres", 7, rangs=2, derriere=(["bois_d"], R(4, 40, 64, 62))), et("ocre", ["terre"], derriere=(["bois_g", "bois_d"], P(16, 34, 30, 26, 60, 26, 66, 40, 20, 42))), et("pierre", ["stele"]), et("os", ["bois_g", "bois_d"])]}

PLANS["nasse"] = {
    "zones": [("tresse", TOUT)],
    "ordre": [et("bois", None, 6, caches=[
        [perche(3, 52, 30, 48, 62, 38, 72, 20, w=3)], [perche(3, 52, 22, 24, 44, 8, 64, 5, w=3)], [perche(3, 52, 36, 34, 74, 14, w=3)],
        [perche(3, 52, 30, 26, 70, 8, w=3)], [perche(58, 4, 66, 20, 62, 40, w=3)], [perche(28, 20, 36, 34, 36, 48, w=3)]]),
              et("fibres", "tresse", 4, rangs=1)]}

PLANS["fumoir"] = {
    "zones": [("toit", TOUT), ("poissons", R(41, 34, 65, 66)), ("c1", L(22, 4, 32, 12)), ("c1", L(31, 4, 24, 11)),
              ("p_av", L(34, 60, 36, 78, w=5)), ("p_ar", L(12, 22, 3, 58)), ("p_ar", L(16, 56, 16, 70)),
              ("cd", L(66, 14, 46, 36)), ("cg", L(55, 16, 74, 38)), ("pd", L(66, 34, 73, 62, w=6))],
    "ordre": [et("bois", ["p_ar", "p_av", "cd", "cg", "pd", "c1", None, None],
                 caches=[[perche(24, 8, 3, 60)], [perche(26, 8, 37, 78)], [], [], [], [perche(26, 8, 62, 20)],
                         [perche(14, 30, 42, 36, w=3), perche(8, 48, 36, 58, w=3)], [perche(38, 12, 18, 66, w=3), perche(48, 16, 32, 70, w=3)]]),
              et("ecorce_bouleau", "toit", 3, rangs=2), et("ecorce_bouleau", ["poissons"])]}

PLANS["champ"] = {
    "zones": [("bord_b", TOUT), ("bord_g", P(0, 20, 34, 20, 22, 42, 26, 62, 30, 82, 0, 84)), ("bord_h", P(34, 40, 34, 0, 144, 0, 144, 60, 122, 66, 122, 42)),
              ("terre", P(72, 17, 104, 26, 122, 40, 126, 52, 112, 64, 80, 82, 66, 82, 46, 68, 30, 64, 20, 50, 34, 38, 50, 26)),
              ("br_h", L(16, 42, 36, 24, 50, 11)), ("br_h", L(24, 23, 40, 23)), ("br_h", L(90, 14, 104, 26, 124, 38, w=4)), ("br_h", L(96, 10, 106, 24, 126, 21)),
              ("br_b", L(82, 94, 100, 80, 122, 70, 138, 68, w=5)), ("br_b", L(100, 78, 124, 76))],
    "ordre": [et("pierre", ["bord_g", "bord_h", "bord_b"], caches=[[bouche("terre")], [], []]), et("bois", ["br_h", "br_b"]),
              et("cereales", "terre", 4, rangs=2)], "pousses": "jaune"}

PLANS["grenier"] = {
    "zones": [("mur", TOUT), ("toit", P(18, 0, 24, 4, 52, 16, 34, 46, 0, 30)), ("sg", R(5, 53, 14, 68)), ("sm", R(29, 62, 39, 80)), ("sd", R(58, 52, 61, 62)),
              ("plg", P(0, 44, 10, 48, 34, 58, 34, 66, 24, 62, 0, 53)), ("pld", P(34, 58, 58, 48, 68, 46, 68, 54, 46, 62, 34, 66)),
              ("pig", L(51, 18, 66, 32)), ("pig", L(53, 15, 49, 22)), ("ech", P(46, 56, 58, 52, 66, 76, 52, 80))],
    "ordre": [et("bois", [("sg", "sm"), "sd", "plg", "pld", None, "pig", None],
                 caches=[[], [perche(61, 34, 61, 60)], [], [], [perche(10, 30, 10, 52), perche(35, 44, 35, 62)],
                         [perche(20, 4, 52, 17), perche(51, 18, 36, 46)], [perche(20, 4, 4, 30), perche(36, 11, 20, 38), perche(10, 18, 42, 32, w=3)]]),
              et("argile", "mur", 3, rangs=1), et("herbes", "toit", 3, rangs=3, pente=-0.42), et("bois", ["ech"])]}

_pieux = [(4, 36, 60), (12, 23, 50), (28, 12, 48), (42, 12, 48), (57, 3, 42), (72, 6, 42), (87, 7, 42), (102, 15, 46), (115, 20, 50),
          (124, 33, 60), (119, 60, 100), (108, 64, 108), (97, 70, 112), (88, 69, 114), (43, 72, 114), (30, 66, 110), (18, 60, 104), (9, 56, 96)]
PLANS["enclos"] = {
    "zones": [("cl_ar", P(0, 0, 132, 0, 132, 56, 100, 50, 66, 44, 30, 50, 0, 56)), ("cl_g", P(0, 50, 16, 56, 46, 80, 46, 120, 0, 120)),
              ("cl_d", P(132, 50, 116, 56, 86, 80, 86, 120, 132, 120)), ("por_g", R(47, 76, 66, 120)), ("por_d", R(66, 76, 85, 120)),
              ("lien_h", L(46, 86, 84, 86, w=4)), ("lien_b", L(46, 112, 84, 112, w=4))] +
             [("p%d" % (i // 3), L(x, y1, x, y2)) for i, (x, y1, y2) in enumerate(_pieux)],
    "ordre": [et("bois", ["p%d" % i for i in range(6)], caches=[[perche(x, y1, x, y2) for x, y1, y2 in _pieux[i * 3:i * 3 + 3]] for i in range(6)]),
              et("bois", "cl_ar", 2, rangs=1), et("bois", ["cl_g", "cl_d", "por_g", "por_d"]), et("cordelette", ["lien_b", "lien_h"])]}

PLANS["four_potier"] = {
    "zones": [("dome", TOUT), ("p1", P(0, 34, 14, 34, 18, 48, 12, 56, 0, 54)), ("p2", P(18, 46, 32, 46, 34, 62, 26, 64, 20, 56)),
              ("p2", P(5, 54, 22, 54, 22, 68, 5, 68))],
    "ordre": [et("pierre", None, 4, caches=[noyau("pierre", P(22, 40, 72, 36, 72, 48, 46, 56, 22, 54), 4, rangs=1)]),
              et("argile", "dome", 6, rangs=3), et("argile", ["p1", "p2"])]}

PLANS["trou_eau"] = {
    "zones": [("pierres", TOUT), ("terre", P(56, 14, 71, 14, 71, 40, 59, 40, 60, 26, 56, 20)), ("baton", L(66, 0, 61, 24, w=6)),
              ("fosse", E(31, 30, 21, 8))],
    "ordre": [et("bois", [("baton", "terre")], caches=[[("masque", "terre", E(31, 30, 25, 12))]]),
              et("pierre", "pierres", 5, rangs=1), et("pierre", ["fosse"])]}

PLANS["puits"] = {
    "zones": [("barre", TOUT), ("mur", P(10, 32, 54, 32, 55, 72, 11, 72)), ("pg", L(6, 16, 9, 30, 9, 68, w=5)), ("pd", L(56, 6, 56, 54, w=5)), ("pd", R(47, 0, 55, 5)),
              ("barre", L(2, 26, 62, 4)), ("barre", R(28, 10, 40, 32)), ("barre", L(33, 14, 33, 50)), ("seau", P(53, 53, 72, 53, 70, 76, 54, 76))],
    "ordre": [et("pierre", "mur", 8, rangs=3, derriere=(["barre"], R(12, 34, 54, 70))), et("bois", ["pg", "pd", "barre", "seau"])]}

PLANS["metier_tisser"] = {
    "zones": [("fils", P(15, 18, 46, 10, 52, 46, 20, 56)), ("toile", P(22, 52, 48, 42, 52, 60, 24, 68)),
              ("pd1", R(20, 72, 36, 84)), ("pd2", R(37, 66, 56, 80)),
              ("g1", L(9, 18, 20, 81)), ("g2", L(10, 40, 3, 74)), ("g2", L(6, 17, 9, 26)), ("d1", L(50, 10, 61, 68)), ("d2", L(47, 4, 52, 12)),
              ("d2", L(58, 6, 52, 14)), ("d2", L(50, 24, 50, 40, w=2)), ("haut", L(3, 28, 48, 13)), ("bas", L(13, 76, 63, 58))],
    "ordre": [et("bois", ["g1", "g2", "d1", "d2", "bas", "haut"], caches=[[], [], [], [perche(51, 14, 49, 58, w=3)], [], []]),
              et("cordelette", ["fils"]), et("pierre", ["pd1", "pd2"]), et("cordelette", ["toile"])]}

PLANS["menhir"] = {
    "zones": [("bloc", TOUT), ("r1", P(0, 100, 26, 98, 34, 112, 38, 124, 0, 124)), ("r2", P(4, 80, 18, 82, 20, 98, 0, 104)),
              ("r3", P(74, 92, 92, 92, 92, 118, 78, 112)), ("r4", P(44, 116, 66, 104, 80, 108, 80, 128, 44, 128))],
    "ordre": [et("pierre", ["r1", "r3", "r2", "r4"]), et("pierre", "bloc", 16, rangs=8)]}

PLANS["four_fondeur"] = {
    "zones": [("corps", TOUT), ("socle", P(0, 48, 14, 54, 34, 58, 34, 68, 0, 68)), ("arche", P(34, 62, 34, 46, 44, 40, 56, 46, 56, 66, 50, 56, 42, 54)),
              ("tuyere", P(38, 56, 48, 54, 56, 62, 56, 68, 44, 68)), ("col", E(29, 10, 16, 8))],
    "ordre": [et("pierre", "socle", 4, rangs=2), et("pierre", "arche", 2, rangs=1, derriere=(["tuyere"], P(34, 54, 50, 50, 50, 62, 34, 66))), et("argile", "corps", 6, rangs=3), et("pot", [("tuyere", "col")])]}

PLANS["charrette"] = {
    "zones": [("av", P(24, 22, 56, 36, 56, 58, 24, 52)), ("dr", P(54, 36, 90, 16, 92, 30, 64, 44, 56, 58)), ("int_g", P(26, 22, 60, 4, 62, 24, 44, 34)),
              ("int_d", P(60, 3, 92, 16, 58, 36, 60, 20)), ("roue", E(77, 48, 14, 18)), ("roue2", P(26, 16, 42, 14, 36, 22, 26, 24)),
              ("branc", L(2, 78, 44, 53, w=4)), ("lien1", L(41, 54, 46, 58, w=4)), ("lien2", L(53, 36, 54, 56, w=4))],
    "ordre": [et("bois", [None, "branc"], caches=[[perche(37, 34, 77, 48, w=5), perche(28, 48, 60, 56), perche(56, 56, 88, 36), perche(28, 48, 60, 30), perche(60, 30, 88, 36)], []]),
              et("roue", ["roue2", "roue"], caches=[[("disque", 37, 34, 9, 15)], []]),
              et("bois", ["int_g", "int_d", "av", "dr"]), et("cordelette", ["lien1", "lien2"])]}

PLANS["comptoir"] = {
    "zones": [("compt", TOUT), ("caisse", P(4, 72, 28, 70, 30, 92, 4, 92)), ("potg", P(0, 48, 14, 48, 14, 74, 0, 74)), ("potd", P(66, 44, 84, 42, 84, 56, 68, 56)),
              ("etal", P(20, 42, 42, 42, 42, 62, 20, 58)), ("etal", P(56, 90, 98, 70, 100, 82, 66, 96, 56, 96)),
              ("ban_g", P(14, 20, 38, 12, 60, 40, 48, 46)), ("ban_d", P(38, 12, 64, 4, 92, 22, 86, 30, 60, 40)),
              ("p1", L(14, 17, 17, 56)), ("p2", L(47, 40, 47, 72)), ("p3", L(65, 0, 65, 4)), ("p3", L(65, 42, 65, 50)), ("p4", L(91, 19, 90, 24)), ("p4", L(88, 30, 87, 52))],
    "ordre": [et("bois", ["p1", "p2", "p3", "p4"], caches=[[], [], [perche(65, 2, 65, 50)], [perche(90, 20, 87, 54)]]),
              et("bois", None, 3, caches=[[perche(15, 62, 47, 80), perche(47, 80, 88, 60)], [perche(15, 20, 48, 42), perche(48, 42, 91, 23)],
                                           [perche(15, 20, 65, 5), perche(65, 5, 91, 23)]]), et("bois", ["caisse"]),
              et("argile", "compt", 6, rangs=2), et("fibres", ["ban_g", "ban_d"]), et("pot", ["potg", "potd"]), et("tablette_argile", ["etal"])]}

PLANS["bas_fourneau"] = {
    "zones": [("corps", TOUT), ("sou", P(0, 50, 14, 50, 27, 68, 27, 72, 0, 66)), ("sou", P(56, 54, 76, 44, 76, 64, 50, 66)),
              ("tas_n", P(34, 64, 56, 64, 56, 80, 34, 80)), ("tas_r", P(57, 64, 74, 64, 74, 80, 57, 80))],
    "ordre": [et("pierre", None, 4, caches=[noyau("pierre", P(21, 46, 53, 46, 55, 59, 19, 59), 4, rangs=2)]),
              et("argile", "corps", 8, rangs=4), et("soufflet", ["sou"]), et("pierre", ["tas_n", "tas_r"])]}

PLANS["four_a_chaux"] = {
    "zones": [("cail", TOUT), ("tour", P(18, 2, 64, 2, 69, 60, 66, 70, 48, 74, 40, 74, 14, 69, 14, 54)), ("gueule", P(28, 56, 40, 54, 42, 68, 40, 84, 6, 84, 6, 74, 26, 72)), ("cuve", E(41, 16, 17, 6))],
    "ordre": [et("argile", None, 2, caches=[noyau("argile", P(19, 50, 64, 50, 65, 67, 48, 71, 19, 67), 2, rangs=1)]), et("pierre", "tour", 7, rangs=4),
              et("argile", ["cuve"]), et("pierre", ["cail"]), et("argile", ["gueule"])]}

PLANS["cadran_solaire"] = {
    "zones": [("base", R(0, 60, 68, 84)), ("fut", R(0, 38, 68, 62)), ("tete", R(0, 0, 68, 40)), ("disque", E(34, 19, 17, 9)),
              ("style", P(24, 0, 31, 0, 42, 22, 38, 25, 32, 22, 28, 14))],
    "ordre": [et("pierre", "base", 2, rangs=1), et("pierre", "fut", 2, rangs=2), et("pierre", "tete", 2, rangs=1), et("ostracon", ["disque"], derriere=(["style"], E(34, 19, 16, 8))), et("bois", ["style"])]}

PLANS["fontaine"] = {
    "zones": [("bassin", TOUT), ("eau", E(46, 72, 37, 18)), ("colonne", R(35, 40, 57, 76)), ("vasque", P(24, 26, 68, 26, 68, 36, 58, 46, 34, 46, 24, 36)), ("jet", R(24, 6, 68, 30)),
              ("jet", R(20, 38, 34, 72)), ("jet", R(58, 38, 72, 72))],
    "ordre": [et("mortier", None, 1, caches=[noyau("mortier", E(46, 74, 38, 18), 1)]), et("pierre", "bassin", 7, rangs=2), et("mortier", "eau", 2, rangs=1),
              et("pierre", "colonne", 3, rangs=3), et("pierre", "vasque", 2, rangs=1), et("mortier", ["jet"])]}

PLANS["agora"] = {
    "zones": [("sol", TOUT), ("murs", P(0, 38, 26, 50, 98, 14, 100, 50, 32, 86, 2, 76)), ("marches", P(30, 86, 100, 48, 106, 56, 40, 92)),
              ("toit", P(0, 40, 84, 0, 98, 20, 28, 54, 18, 44))],
    "ordre": [et("mortier", None, 4, caches=[noyau("mortier", P(0, 78, 44, 56, 104, 48, 152, 76, 76, 118), 4, rangs=1)]),
              et("pierre", "sol", 5, rangs=2), et("pierre", "marches", 2, rangs=1), et("pierre", "murs", 5, rangs=1),
              et("bois", None, 4, caches=[[perche(4, 42, 78, 6), perche(28, 52, 96, 19)], [perche(4, 42, 18, 34, 28, 52), perche(28, 30, 48, 44)],
                                           [perche(48, 20, 68, 34), perche(66, 11, 86, 25)], [perche(16, 46, 90, 10)]]),
              et("pierre", "toit", 4, rangs=2, pente=0.5)]}

PLANS["voie_pavee"] = {
    "zones": [("pave", TOUT), ("bg", P(0, 48, 90, 0, 100, 14, 14, 62, 0, 58)), ("bd", P(56, 88, 156, 36, 156, 52, 72, 96))],
    "ordre": [et("pierre", "bg", 2, rangs=1), et("pierre", "bd", 2, rangs=1), et("pierre", "pave", 10, rangs=4)]}

PLANS["thermes"] = {
    "zones": [("socle", TOUT), ("mur_g", P(2, 42, 28, 58, 60, 40, 66, 62, 30, 88, 2, 74)), ("mur_d", P(140, 42, 116, 58, 84, 40, 84, 62, 108, 84, 142, 74)),
              ("mur_c", R(62, 38, 86, 64)),
              ("toit_g", P(0, 42, 54, 14, 66, 34, 64, 40, 28, 58)), ("toit_d", P(142, 42, 92, 14, 82, 34, 84, 40, 116, 58)),
              ("tamb", P(53, 20, 94, 20, 94, 32, 84, 40, 64, 40, 53, 32)), ("dome", E(73, 11, 20, 12)), ("bassin", P(54, 80, 76, 68, 96, 79, 74, 92))],
    "ordre": [et("pierre", "socle", 9, rangs=2),
              et("mortier", None, 8, caches=[noyau("mortier", P(2, 44, 28, 58, 60, 42, 66, 62, 30, 88, 2, 74), 4, rangs=2) +
                                              noyau("mortier", P(140, 44, 116, 58, 84, 42, 84, 62, 108, 84, 142, 74), 4, rangs=2)]),
              et("pierre", "mur_g", 3, rangs=1), et("pierre", "mur_d", 3, rangs=1), et("pierre", ["mur_c"]), et("pierre", "tamb", 3, rangs=1),
              et("bois", None, 10, caches=[[perche(4, 42, 56, 16)], [perche(28, 56, 64, 38)], [perche(4, 42, 28, 56), perche(20, 34, 44, 48), perche(38, 25, 58, 40)],
                                            [perche(140, 42, 92, 16)], [perche(116, 56, 84, 38)], [perche(140, 42, 116, 56), perche(124, 34, 102, 48), perche(108, 25, 90, 40)],
                                            [perche(55, 20, 62, 5, 73, 1)], [perche(91, 20, 84, 5, 73, 1)], [perche(73, 1, 73, 22)], [perche(55, 14, 92, 14)]]),
              et("pot", ["toit_g", "toit_d"]), et("pot", "dome", 2, rangs=1), et("pierre", ["bassin"])]}

PLANS["moulin_eau"] = {
    "zones": [("mur", P(6, 63, 96, 107, 104, 154, 82, 160, 6, 124)), ("toit", P(38, 0, 131, 50, 96, 109, 2, 65)), ("porte", P(24, 88, 45, 97, 45, 129, 24, 124)),
              ("porte", P(58, 97, 82, 107, 82, 132, 58, 129)), ("roue", P(99, 80, 134, 85, 165, 63, 178, 80, 178, 124, 134, 160, 97, 146)),
              ("bief", P(65, 163, 134, 146, 206, 122, 206, 146, 99, 195, 65, 182)), ("canal", P(121, 80, 134, 50, 187, 22, 207, 34, 207, 50, 153, 72, 140, 88)),
              ("pieux", R(178, 51, 207, 124))],
    "ordre": [et("mortier", None, 1, caches=[noyau("mortier", P(11, 110, 82, 141, 82, 154, 11, 124), 1)]), et("pierre", ["bief"]), et("pierre", "mur", 11, rangs=4),
              et("mortier", None, 1, caches=[noyau("mortier", P(16, 66, 90, 102, 90, 110, 16, 75), 1)]),
              et("bois", ["porte", None, None], caches=[[], [perche(9, 63, 38, 7, w=6), perche(96, 104, 126, 53, w=6)], [perche(38, 9, 126, 53, w=6), perche(9, 65, 96, 107, w=6), perche(23, 36, 109, 80, w=6)]]),
              et("bois", "toit", 3, rangs=1), et("bois", "roue", 3, rangs=1), et("bois", [("canal", "pieux")])]}

PLANS["moulin_vent"] = {
    "zones": [("corps", P(63, 69, 166, 69, 166, 152, 129, 160, 88, 160, 63, 147)), ("comble", P(85, 59, 138, 22, 170, 69, 160, 78, 97, 78)),
              ("t1", P(80, 213, 80, 188, 97, 160, 107, 191, 107, 213)), ("t2", P(68, 157, 102, 157, 94, 188, 68, 188)), ("t3", P(124, 157, 154, 157, 154, 210, 129, 210)),
              ("echelle", P(154, 125, 173, 125, 207, 213, 154, 220)),
              ("v1", P(43, 0, 66, 0, 80, 78, 58, 81)), ("v1", P(94, 72, 160, 72, 160, 100, 100, 100)), ("v2", P(88, 113, 110, 113, 124, 188, 102, 188)), ("v2", R(6, 94, 72, 120)),
              ("b1", P(65, 0, 75, 0, 87, 78, 73, 78)), ("b2", R(80, 93, 161, 101)), ("b4", R(4, 88, 80, 94))],
    "ordre": [et("bois", ["t1", "t3", "t2", None, None], caches=[[], [], [], [perche(72, 152, 160, 152, w=6), perche(68, 81, 68, 152, w=6), perche(160, 78, 160, 147, w=6)],
                                                                    [perche(88, 69, 138, 27, w=6), perche(138, 27, 166, 72, w=6), perche(88, 72, 163, 72, w=6)]]),
              et("pierre", None, 6, caches=[noyau("pierre", E(117, 138, 34, 10), 3, rangs=1) + noyau("pierre", E(117, 122, 30, 10), 3, rangs=1)]),
              et("bois", "corps", 6, rangs=1, derriere=(["v2", "b2"], R(72, 81, 161, 152))), et("bois", ["comble"]),
              et("bois", ["b1", "b2", "echelle", "b4"], caches=[[perche(68, 6, 82, 94, w=6)], [perche(82, 96, 160, 96, w=6)], [perche(82, 96, 110, 182, w=6)], [perche(9, 93, 82, 94, w=6)]]),
              et("voile", ["v1", "v2"])]}

PLANS["horloge"] = {
    "zones": [("mur", R(0, 30, 44, 88)), ("toit", P(0, 40, 12, 28, 30, 24, 36, 24, 44, 40, 24, 50, 12, 34)), ("fleche", P(8, 14, 21, 0, 34, 14, 22, 20)),
              ("beff", R(10, 15, 33, 32)), ("cloche", E(21, 22, 5, 5)), ("cadran", P(6, 42, 19, 46, 19, 60, 6, 56)), ("aig", E(12, 51, 4, 5)),
              ("porte", P(9, 67, 15, 69, 15, 80, 9, 77)), ("grille", L(32, 50, 32, 56, w=3)), ("grille", L(32, 66, 32, 72, w=3))],
    "ordre": [et("pierre", "mur", 6, rangs=3, moitie=0), et("bois", ["porte", None], caches=[[], [perche(3, 60, 22, 68), perche(22, 68, 41, 60)]]),
              et("pierre", "mur", 6, rangs=3, moitie=1),
              et("bois", None, 4, caches=[[perche(3, 40, 13, 30, 23, 48)], [perche(23, 48, 42, 40)], [perche(13, 30, 34, 26, 42, 40)], [perche(18, 38, 36, 34)]]),
              et("pierre", "toit", 4, rangs=2), et("bois", "beff", 2, rangs=1), et("pierre", "fleche", 2, rangs=1),
              et("bronze", ["cloche"]), et("fer", ["grille", "cadran", "aig"])]}

PLANS["maison_briques"] = {
    "zones": [("socle", TOUT), ("mur_g", P(19, 38, 82, 70, 82, 116, 19, 85)), ("mur_d", P(82, 70, 135, 43, 135, 90, 82, 116)),
              ("toit", P(19, 39, 72, 12, 135, 43, 82, 71)), ("natte", P(42, 22, 74, 6, 108, 22, 108, 28, 77, 45, 42, 29)),
              ("pots", P(14, 90, 36, 90, 36, 104, 46, 104, 46, 121, 28, 121, 14, 112))],
    "ordre": [et("argile", ["socle"]), et("brique", "mur_d", 6, rangs=3), et("brique", "mur_g", 6, rangs=3),
              et("bois", None, 2, caches=[[perche(22, 42, 78, 14), perche(34, 48, 92, 20)], [perche(50, 56, 106, 28), perche(66, 64, 120, 36)]]),
              et("argile", [("toit", "pots")]),
              et("bois", None, 2, caches=[[perche(74, 24, 74, 46, w=3), perche(50, 12, 50, 34, w=3)], [perche(100, 12, 100, 36, w=3), perche(46, 26, 76, 42, w=3)]]),
              et("herbes", "natte", 2, rangs=1)]}

PLANS["maison_colombages"] = {
    "zones": [("socle", TOUT), ("etage_g", P(24, 84, 66, 60, 108, 124, 108, 158, 24, 118)), ("etage_d", P(106, 126, 174, 92, 174, 124, 106, 158)),
              ("toit", P(20, 96, 62, 64, 140, 24, 184, 98, 106, 140, 64, 76, 24, 100)), ("porte", P(66, 128, 90, 140, 90, 186, 66, 176)),
              ("tonneau", R(49, 168, 67, 192))],
    "ordre": [et("pierre", "socle", 5, rangs=3),
              et("bois", ["porte", "tonneau", None, None, None, None, None, None],
                 caches=[[], [], [perche(30, 116, 30, 86, w=5), perche(68, 134, 68, 66, w=5)], [perche(106, 154, 106, 128, w=5), perche(170, 122, 170, 94, w=5)],
                         [perche(30, 86, 106, 126, w=5)], [perche(106, 126, 170, 93, w=5), perche(138, 138, 138, 110, w=5)],
                         [perche(68, 66, 104, 126, w=5), perche(68, 66, 32, 86, w=5)], [perche(68, 66, 138, 32, w=5), perche(138, 32, 172, 92, w=5)]]),
              et("argile", "etage_g", 2, rangs=1), et("argile", "etage_d", 2, rangs=1), et("brique", "toit", 4, rangs=2)]}

PLANS["four_pain"] = {
    "zones": [("socle", TOUT), ("dome", P(19, 12, 34, 8, 52, 8, 72, 24, 72, 42, 60, 48, 36, 46, 19, 42)), ("pain", P(18, 43, 26, 42, 50, 53, 48, 60, 40, 59, 18, 50)),
              ("pain", R(66, 44, 84, 63)), ("buche", P(0, 54, 28, 60, 28, 73, 0, 64))],
    "ordre": [et("brique", "socle", 8, rangs=2), et("argile", "dome", 4, rangs=2), et("bois", "buche", 2, rangs=1), et("pot", ["pain"])]}

PLANS["bains"] = {
    "zones": [("socle", TOUT), ("bassin", P(40, 68, 84, 46, 129, 68, 84, 91)),
              ("p1", R(17, 44, 29, 70)), ("p2", R(37, 34, 49, 60)), ("p3", R(57, 24, 69, 51)), ("p4", R(77, 14, 89, 41)),
              ("p5", R(99, 24, 111, 51)), ("p6", R(119, 34, 131, 61)), ("p7", R(139, 44, 151, 70)),
              ("toit", P(12, 38, 84, 4, 156, 38, 156, 47, 143, 47, 84, 18, 25, 47, 12, 47)), ("pots", R(75, 87, 105, 106))],
    "ordre": [et("brique", "socle", 13, rangs=3), et("argile", "bassin", 4, rangs=2),
              et("brique", ["p4", "p3", "p5", "p2", "p6", "p1", "p7"]),
              et("bois", None, 4, caches=[[perche(15, 42, 84, 9)], [perche(84, 9, 153, 42)], [perche(24, 44, 84, 14)], [perche(84, 14, 144, 44)]]),
              et("herbes", "toit", 4, rangs=1), et("pot", "pots", 2, rangs=1)]}

def agrandir(x, k):
    """Le même plan, k fois plus grand (dessin remis à l'échelle)."""
    if isinstance(x, dict):
        return {n: agrandir(v, k) for n, v in x.items()}
    if isinstance(x, list):
        return [agrandir(v, k) for v in x]
    if isinstance(x, tuple) and x and x[0] in ("P", "E", "perche"):
        return (x[0], tuple(round(v * k) for v in x[1]), x[2])
    return tuple(agrandir(v, k) for v in x) if isinstance(x, tuple) else x


PLANS["caserne"] = agrandir({
    "zones": [("socle", TOUT), ("logis", P(60, 10, 91, 0, 186, 43, 186, 88, 157, 96, 88, 66, 60, 62)), ("toit", P(63, 14, 91, 0, 186, 45, 157, 60)),
              ("mur_g", P(6, 52, 32, 62, 32, 98, 6, 82)), ("mur_g", P(88, 90, 106, 100, 106, 130, 78, 116)), ("mur_d", P(106, 100, 157, 74, 157, 108, 106, 132)),
              ("tours", P(30, 50, 62, 48, 88, 64, 88, 120, 74, 116, 30, 96)), ("lances", P(62, 38, 88, 38, 88, 70, 62, 60)),
              ("lances", P(112, 58, 140, 64, 140, 92, 112, 86)), ("etendard", R(42, 18, 63, 56))],
    "ordre": [et("pierre", "socle", 4, rangs=2), et("brique", "mur_d", 5, rangs=2), et("brique", "logis", 8, rangs=3),
              et("bois", None, 4, caches=[[perche(64, 18, 158, 62)], [perche(91, 4, 184, 47)], [perche(76, 12, 100, 30), perche(120, 22, 134, 48)],
                                         [perche(150, 34, 164, 58)]]),
              et("brique", "toit", 2, rangs=1), et("brique", "mur_g", 3, rangs=1), et("brique", "tours", 4, rangs=2),
              et("bois", "lances", 3, rangs=1), et("bois", ["etendard"])]}, 1.5)

# le port (outils/assets_marine.py) : l'aire pavée, les murs, la charpente nue, les tuiles, puis la grue et les vantaux
PLANS["port"] = {
    "zones": [("aire", TOUT), ("mur", P(20, 86, 58, 72, 234, 72, 240, 122, 70, 190, 20, 126)), ("porte", P(110, 128, 178, 110, 178, 160, 110, 182)),
              ("toit", P(6, 74, 28, 60, 180, 0, 214, 0, 236, 74, 58, 144, 40, 84)), ("grue", P(216, 58, 292, 52, 292, 122, 262, 142, 226, 122, 216, 92)),
              ("etendard", R(10, 40, 48, 76)), ("ballots", P(196, 122, 226, 114, 232, 142, 212, 156, 196, 148)), ("amphores", P(72, 166, 106, 160, 110, 196, 78, 200))],
    "ordre": [et("pierre", "aire", 6, rangs=3), et("brique", "mur", 12, rangs=4),
              et("bois", None, 8, caches=[[perche(28, 88, 200, 22)], [perche(62, 140, 234, 74)], [perche(28, 88, 62, 140), perche(200, 22, 234, 74)],
                                         [perche(70, 72, 104, 124)], [perche(112, 56, 146, 108)], [perche(156, 38, 190, 92)], [perche(45, 114, 217, 48)], [perche(24, 86, 200, 18)]]),
              et("bois", "toit", 9, rangs=5), et("bois", "porte", 2, rangs=1), et("bois", "grue", 2, rangs=1), et("bois", ["amphores"]), et("bois", ["ballots", "etendard"])]}

# la tour de guet (outils/assets_defenses.py) : les quatre poteaux, les croix, le plancher, son garde-corps, puis le toit
PLANS["tour_guet"] = {
    "zones": [("pieds", TOUT), ("toit", P(0, 24, 74, 0, 122, 32, 112, 48, 44, 56, 8, 34)), ("poste", P(8, 44, 40, 50, 112, 46, 118, 92, 60, 112, 8, 92)),
              ("echelle", P(74, 92, 90, 90, 98, 188, 82, 190))],
    "ordre": [et("pierre", None, 4, caches=[noyau("pierre", P(8, 150, 118, 150, 118, 190, 8, 190), 4)]),
              et("bois", "pieds", 5, rangs=5), et("bois", "echelle", 1), et("bois", "poste", 4, rangs=2), et("bois", "toit", 4, rangs=2)]}

# l'écurie (outils/assets_cavalerie.py) : les pierres du sol, les poteaux, les planches, les portes, puis le toit et les chevaux
PLANS["ecurie"] = {
    "zones": [("murs", TOUT), ("toit", P(0, 34, 18, 28, 154, 0, 168, 44, 34, 76, 30, 74)), ("portes", P(36, 104, 154, 72, 156, 104, 38, 130)),
              ("devant", P(50, 116, 92, 112, 94, 136, 50, 136)), ("devant", R(126, 100, 168, 118))],
    "ordre": [et("pierre", None, 4, caches=[noyau("pierre", P(34, 118, 158, 92, 158, 104, 36, 132), 4)]),
              et("bois", "murs", 7, rangs=4), et("bois", "portes", 3, rangs=1), et("bois", "toit", 7, rangs=4), et("bois", ["devant"])]}

PLANS["stele_lois"] = {
    "zones": [("socle", TOUT), ("dalle", P(22, 6, 54, 6, 54, 70, 44, 75, 22, 63)), ("signes", P(26, 32, 42, 40, 42, 69, 26, 61))],
    "ordre": [et("brique", "socle", 4, rangs=2), et("pierre", "dalle", 7, rangs=7),
              et("pierre", None, 1, caches=[noyau("pierre", P(26, 34, 42, 42, 42, 68, 26, 60), 1)]), et("tablette_argile", ["signes"])]}

PLANS["haut_fourneau"] = {
    "zones": [("tour", TOUT), ("souf", P(0, 28, 24, 36, 24, 44, 20, 62, 0, 62)), ("arche", P(18, 56, 26, 50, 40, 52, 40, 72, 18, 70)),
              ("roue", P(50, 60, 54, 52, 64, 48, 74, 58, 60, 70, 50, 70)), ("auge", P(44, 70, 76, 58, 80, 62, 80, 74, 54, 84, 44, 78)),
              ("souf_h", L(8, 32, 24, 40)), ("souf_h", L(9, 32, 9, 48))],
    "ordre": [et("argile", None, 4, caches=[noyau("argile", P(27, 42, 51, 42, 51, 68, 27, 68), 4, rangs=2)]), et("pierre", "arche", 3, rangs=2),
              et("pierre", "tour", 8, rangs=6, moitie=0), et("argile", None, 4, caches=[noyau("argile", P(30, 4, 50, 4, 54, 36, 28, 36), 4, rangs=4)]),
              et("pierre", "tour", 9, rangs=6, moitie=1),
              et("bois", "auge", 2, rangs=1), et("bois", "roue", 2, rangs=1), et("bois", ["souf", "souf_h"])]}


# L'ère moderne (outils/assets_moderne.py) : les murs montent par assises, le métal et les câbles viennent ensuite.
PLANS["centrale_electrique"] = {
    "zones": [("murs", TOUT), ("chem1", R(78, 0, 112, 120)), ("chem2", R(120, 34, 154, 160)), ("toit", P(0, 170, 84, 122, 228, 194, 140, 240)),
              ("cables", P(168, 260, 200, 172, 232, 172, 232, 312, 168, 312))],
    "ordre": [et("brique", "murs", 14, rangs=7), et("acier", "toit", 6, rangs=3), et("brique", "chem1", 5, rangs=5), et("brique", "chem2", 5, rangs=5), et("cable", "cables", 6, rangs=3)]}

PLANS["fonderie_aluminium"] = {
    "zones": [("murs", TOUT), ("chem", R(74, 0, 104, 74)), ("toit", P(0, 124, 92, 58, 224, 108, 224, 150, 140, 172)), ("bas", R(70, 188, 224, 224))],
    "ordre": [et("brique", "murs", 13, rangs=5), et("cable", "bas", 4, rangs=1), et("acier", "toit", 6, rangs=2), et("brique", "chem", 5, rangs=5)]}

PLANS["garage"] = {
    "zones": [("murs", TOUT), ("toit", P(23, 28, 80, 0, 176, 46, 118, 78)), ("auto", P(0, 60, 54, 56, 54, 100, 0, 112))],
    "ordre": [et("brique", "murs", 14, rangs=5), et("acier", "toit", 3, rangs=2), et("moteur", "auto", 2, rangs=1)]}

# les lieux des transports (outils/assets_gares_route.py)
PLANS["quai_marchandises"] = {
    "zones": [("quai", TOUT), ("abri", P(28, 40, 120, 60, 120, 122, 28, 96)), ("toit", P(10, 44, 54, 0, 126, 34, 80, 80)), ("grue", P(116, 18, 168, 50, 168, 120, 116, 124)), ("bas", P(0, 92, 30, 84, 184, 126, 184, 168, 0, 168))],
    "ordre": [et("pierre", "bas", 10, rangs=3), et("bois", "abri", 8, rangs=4), et("bois", "toit", 6, rangs=3), et("fer", "grue", 3, rangs=3), et("fer", ["quai"])]}

PLANS["gare_routiere"] = {
    "zones": [("murs", TOUT), ("sol", P(0, 150, 50, 128, 210, 200, 156, 236)), ("marquise", P(0, 98, 52, 74, 212, 150, 212, 166, 166, 182)), ("tour", R(122, 0, 200, 102))],
    "ordre": [et("pierre", "sol", 8, rangs=2), et("brique", "murs", 12, rangs=4), et("brique", "tour", 6, rangs=6), et("acier", "marquise", 5, rangs=1)]}

PLANS["arret_bus"] = {
    "zones": [("abri", TOUT), ("toit", P(0, 12, 26, 0, 78, 24, 78, 44, 52, 44))],
    "ordre": [et("bois", "abri", 3, rangs=3), et("acier", ["toit"])]}

PLANS["hangar_tracteurs"] = {
    "zones": [("murs", TOUT), ("toit", P(56, 28, 104, 0, 156, 60, 98, 88)), ("tracteur", P(0, 84, 30, 70, 62, 78, 66, 128, 0, 128))],
    "ordre": [et("bois", "murs", 16, rangs=6), et("acier", "toit", 3, rangs=2), et("moteur", "tracteur", 2, rangs=1)]}

PLANS["immeuble"] = {
    "zones": [("tour", TOUT), ("socle", R(0, 196, 200, 284)), ("haut", R(0, 0, 200, 72))],
    "ordre": [et("pierre", "socle", 6, rangs=3), et("beton_arme", "tour", 12, rangs=6), et("brique", "haut", 6, rangs=3)]}

PLANS["antenne_radio"] = {
    "zones": [("murs", TOUT), ("pylone", R(20, 0, 108, 212)), ("bas", R(0, 264, 128, 300))],
    "ordre": [et("cable", "bas", 4, rangs=1), et("brique", "murs", 10, rangs=4), et("acier", "pylone", 10, rangs=10)]}

PLANS["aerodrome"] = {
    "zones": [("murs", TOUT), ("toit", P(16, 40, 80, 0, 176, 30, 176, 96, 110, 100, 90, 40)), ("avion", P(0, 70, 40, 60, 104, 60, 104, 108, 72, 136, 0, 136)), ("nez", R(0, 104, 44, 136))],
    "ordre": [et("bois", "murs", 16, rangs=6), et("acier", "toit", 4, rangs=2), et("aluminium", "avion", 3, rangs=1), et("moteur", ["nez"])]}

PLANS["usine_engrais"] = {
    "zones": [("murs", TOUT), ("colonnes", R(64, 0, 150, 150)), ("sphere", E(140, 188, 28, 30)), ("bas", R(60, 216, 216, 244))],
    "ordre": [et("cable", "bas", 2, rangs=1), et("brique", "murs", 14, rangs=5), et("acier", "colonnes", 9, rangs=5), et("acier", "sphere", 3, rangs=2)]}

PLANS["laboratoire"] = {
    "zones": [("murs", TOUT), ("bas", R(0, 128, 184, 184)), ("serre", P(40, 24, 90, 0, 140, 30, 140, 62, 90, 60, 40, 48)), ("entree", R(26, 96, 76, 160))],
    "ordre": [et("pierre", "bas", 10, rangs=4), et("brique", "murs", 10, rangs=4), et("cable", "entree", 2, rangs=1), et("acier", "serre", 2, rangs=1)]}

# L'atome, l'ordinateur, l'espace et le futur (outils/assets_futur.py)
PLANS["centrale_nucleaire"] = {
    "zones": [("dalle", TOUT), ("tour_a", P(80, 0, 168, 0, 168, 210, 76, 210)), ("tour_b", P(160, 36, 246, 36, 270, 262, 150, 262)), ("dome", R(38, 138, 112, 246)), ("salle", P(78, 210, 120, 188, 214, 236, 214, 290, 174, 308, 78, 262)), ("vitres", P(82, 224, 172, 268, 172, 300, 82, 252))],
    "ordre": [et("beton_arme", "dalle", 4, rangs=2), et("beton_arme", "tour_a", 7, rangs=7), et("beton_arme", "tour_b", 7, rangs=7), et("beton_arme", "dome", 6, rangs=4), et("acier", "salle", 10, rangs=4), et("cable", "vitres", 8, rangs=1)]}

PLANS["usine_puces"] = {
    "zones": [("murs", TOUT), ("toit", P(0, 40, 96, 0, 222, 60, 134, 108)), ("cuves", R(176, 78, 228, 164)), ("vitres", P(4, 58, 76, 96, 76, 122, 4, 86))],
    "ordre": [et("beton_arme", "murs", 10, rangs=4), et("cable", "vitres", 6, rangs=1), et("aluminium", "toit", 2, rangs=1), et("aluminium", "cuves", 2, rangs=1)]}

PLANS["champ_solaire"] = {
    "zones": [("rang_1", TOUT), ("rang_4", P(76, 28, 108, 0, 232, 56, 196, 92)), ("rang_3", P(46, 46, 78, 26, 200, 80, 162, 108)), ("boite", R(134, 108, 172, 148))],
    "ordre": [et("cable", None, 4, caches=[[perche(20 + k * 30, 74 + k * 14, 60 + k * 30, 60 + k * 14)] for k in range(4)]), et("aluminium", "rang_4", 2, rangs=1), et("aluminium", "rang_3", 2, rangs=1), et("aluminium", "rang_1", 2, rangs=1), et("puce", "boite", 4, rangs=2)]}

PLANS["centre_spatial"] = {
    "zones": [("dalle", TOUT), ("tour", R(118, 0, 182, 296)), ("salle", P(10, 288, 50, 276, 98, 306, 98, 350, 10, 322)), ("cuves", R(180, 288, 258, 364)), ("fosse", P(100, 318, 154, 290, 210, 318, 156, 352)), ("pupitre", P(14, 296, 60, 318, 60, 338, 14, 318))],
    "ordre": [et("beton_arme", "dalle", 14, rangs=4), et("beton_arme", "salle", 6, rangs=2), et("acier", "tour", 11, rangs=11), et("acier", "cuves", 3, rangs=1),
              et("cable", "fosse", 8, rangs=2), et("puce", "pupitre", 4, rangs=1)]}

PLANS["centre_calcul"] = {
    "zones": [("tour", TOUT), ("toit", P(0, 142, 74, 106, 188, 156, 108, 200)), ("mat", R(112, 0, 152, 170)), ("paraboles", R(46, 104, 96, 170)), ("vitres", P(4, 156, 104, 206, 104, 268, 4, 222))],
    "ordre": [et("beton_arme", "tour", 10, rangs=5), et("puce", "vitres", 12, rangs=4),
              et("cable", "toit", 6, rangs=3), et("acier", "mat", 3, rangs=3), et("acier", ["paraboles"])]}

PLANS["centrale_fusion"] = {
    "zones": [("dalle", TOUT), ("anneau", E(163, 86, 86, 60)), ("coupole", E(163, 34, 76, 36)), ("plasma", P(84, 72, 120, 92, 206, 92, 242, 72, 242, 90, 206, 112, 120, 112, 84, 90)), ("salle", P(0, 46, 50, 18, 100, 40, 100, 90, 50, 110, 0, 88))],
    "ordre": [et("beton_arme", "dalle", 6, rangs=2), et("beton_arme", "anneau", 10, rangs=4), et("cable", "plasma", 12, rangs=1),
              et("puce", "salle", 8, rangs=3), et("acier", "coupole", 12, rangs=5)]}

PLANS["ferme_verticale"] = {
    "zones": [("murs", TOUT), ("serre", P(0, 30, 74, 0, 166, 44, 92, 84)), ("verre", P(0, 40, 92, 84, 166, 46, 166, 200, 96, 236, 0, 190))],
    "ordre": [et("beton_arme", "murs", 10, rangs=4), et("puce", None, 2, caches=[[perche(20, 180, 60, 200)], [perche(110, 210, 150, 190)]]), et("aluminium", "verre", 6, rangs=6), et("aluminium", "serre", 2, rangs=1)]}

PLANS["tour_jardin"] = {
    "zones": [("tour", TOUT), ("verre", R(0, 60, 200, 300)), ("cime", R(0, 0, 200, 62)), ("porte", R(60, 296, 112, 384))],
    "ordre": [et("beton_arme", "tour", 14, rangs=7), et("puce", "porte", 2, rangs=2), et("aluminium", "verre", 5, rangs=5), et("aluminium", ["cime"])]}
# ------------------------------------------------------------------ Moyen Âge (outils/assets_moyen_age.py)
def poutres(*lignes, w=6):
    """Une pièce de bois cachée par poutre, que les murs et le toit recouvriront."""
    return [[perche(*l, w=w)] for l in lignes]


PLANS["monastere"] = {
    "zones": [("mur", TOUT), ("cour", P(108, 164, 206, 192, 140, 236, 74, 198)),
              ("toit_g", P(8, 120, 116, 74, 136, 118, 130, 138, 44, 190, 36, 150)), ("toit_d", P(110, 52, 264, 134, 224, 196, 126, 142, 116, 84)),
              ("clocher", P(116, 0, 184, 0, 184, 90, 134, 76, 114, 50))],
    "ordre": [et("mortier", None, 4, caches=[noyau("mortier", P(10, 180, 110, 160, 262, 170, 140, 236), 4, rangs=2)]),
              et("pierre", "mur", 15, rangs=4), et("bois", None, 5, caches=poutres((14, 124, 116, 80), (40, 148, 128, 112), (120, 56, 260, 132), (124, 110, 226, 180), (120, 56, 124, 132))),
              et("pierre", "toit_g", 3, rangs=1), et("pierre", "toit_d", 4, rangs=1), et("bois", "cour", 3, rangs=1),
              et("bois", None, 1, caches=[[perche(148, 20, 148, 74, w=6)]]), et("bois", "clocher", 1)]}

PLANS["chateau_fort"] = {
    "zones": [("mur", TOUT), ("cour", P(170, 140, 256, 172, 200, 206, 170, 200)), ("donjon", P(92, 0, 208, 0, 208, 100, 198, 200, 100, 180, 92, 100)),
              ("toits", P(4, 110, 48, 110, 48, 164, 4, 164)), ("toits", P(252, 110, 298, 110, 298, 164, 252, 164)), ("toits", P(128, 178, 174, 178, 174, 228, 128, 228)),
              ("herse", R(54, 224, 90, 270))],
    "ordre": [et("bois", None, 4, caches=poutres((26, 250, 26, 130), (274, 250, 274, 130), (106, 190, 106, 70), (192, 190, 192, 70))),
              et("pierre", "mur", 20, rangs=6), et("bois", None, 3, caches=poutres((106, 80, 192, 80), (106, 130, 192, 130), (180, 160, 250, 170))),
              et("pierre", "donjon", 14, rangs=7), et("bois", "cour", 3, rangs=1), et("pierre", "toits", 6, rangs=3), et("fer", "herse", 3, rangs=3)]}

PLANS["forge"] = {
    "zones": [("sol", TOUT), ("mur", P(42, 60, 126, 78, 126, 116, 104, 118, 42, 90)), ("enclume", P(46, 92, 72, 92, 72, 122, 46, 122)),
              ("cuve", R(70, 106, 96, 134)), ("toit", P(36, 52, 58, 30, 128, 66, 106, 92)), ("chem", R(54, 0, 84, 50))],
    "ordre": [et("pierre", "sol", 3, rangs=2), et("pierre", "mur", 5, rangs=3),
              et("bois", None, 5, caches=poutres((48, 90, 48, 54), (108, 118, 108, 86), (40, 52, 106, 86), (58, 34, 124, 66), (106, 86, 124, 66), w=5)),
              et("pierre", "chem", 2, rangs=2), et("argile", "toit", 4, rangs=2), et("bois", ["enclume"]), et("bois", "cuve", 2, rangs=2)]}

PLANS["draperie"] = {
    "zones": [("sol", TOUT), ("mur", P(24, 56, 98, 56, 128, 46, 160, 66, 160, 110, 100, 128, 30, 110)), ("toit", P(26, 0, 60, 0, 130, 44, 104, 96, 24, 68)),
              ("chem", R(110, 12, 138, 54)), ("etal", P(8, 84, 78, 72, 78, 124, 8, 118)), ("draps", P(98, 100, 176, 84, 176, 128, 114, 148, 98, 146))],
    "ordre": [et("pierre", "sol", 3, rangs=2), et("bois", None, 6, caches=poutres((32, 112, 32, 64), (100, 126, 100, 92), (158, 108, 158, 68), (32, 64, 100, 94), (54, 6, 126, 48), (100, 94, 126, 48), w=5)),
              et("argile", "mur", 3, rangs=2), et("argile", "toit", 2, rangs=2), et("pierre", "chem", 1), et("bois", "etal", 3, rangs=1), et("bois", "draps", 3, rangs=1)]}

PLANS["hotel_de_ville"] = {
    "zones": [("mur", TOUT), ("toit_g", P(10, 118, 40, 48, 56, 60, 56, 132, 46, 128)), ("toit_d", P(104, 84, 200, 136, 142, 176, 104, 160)),
              ("tour", P(48, 58, 112, 58, 106, 200, 84, 208, 50, 200)), ("fleche", P(52, 18, 114, 18, 114, 78, 48, 78)), ("cloche", R(50, 78, 110, 108)), ("banniere", R(74, 0, 102, 24)), ("porte", R(54, 172, 78, 204))],
    "ordre": [et("pierre", "mur", 12, rangs=4), et("bois", None, 5, caches=poutres((16, 116, 42, 54), (104, 90, 196, 138), (104, 156, 138, 174), (56, 180, 56, 80), (102, 180, 102, 80))),
              et("pierre", "toit_g", 1), et("pierre", "toit_d", 3, rangs=1), et("pierre", "tour", 8, rangs=6), et("bronze", "cloche", 1),
              et("bois", None, 4, caches=poutres((58, 72, 80, 24), (102, 72, 80, 24), (58, 72, 102, 72), (80, 24, 80, 76), w=5)), et("pierre", "fleche", 2, rangs=2), et("bronze", "banniere", 1), et("bois", ["porte"])]}

PLANS["universite"] = {
    "zones": [("mur", TOUT), ("bancs", P(74, 128, 146, 128, 146, 160, 124, 184, 74, 176)), ("toit_g", P(4, 100, 90, 36, 118, 62, 116, 106, 34, 124)), ("toit_d", P(86, 0, 116, 0, 248, 84, 206, 130, 116, 84, 100, 44)),
              ("tour", P(100, 18, 136, 18, 136, 144, 106, 144, 102, 60))],
    "ordre": [et("pierre", "mur", 14, rangs=4), et("bois", None, 6, caches=poutres((10, 104, 92, 44), (36, 122, 112, 90), (96, 6, 240, 86), (114, 80, 204, 126), (96, 6, 114, 80), (204, 126, 240, 86))),
              et("pierre", "toit_g", 2, rangs=1), et("pierre", "toit_d", 4, rangs=1), et("pierre", "tour", 4, rangs=4), et("bois", "bancs", 4, rangs=1), et("manuscrit", ["livre1", "livre2"])]}
PLANS["universite"]["zones"] += [("livre1", R(118, 130, 144, 166)), ("livre2", E(222, 124, 14, 22))]

PLANS["cathedrale"] = {
    "zones": [("mur", TOUT), ("bas", P(128, 184, 260, 130, 270, 160, 150, 230, 140, 210)), ("nef", P(120, 110, 266, 80, 272, 140, 146, 196)), ("toit", P(84, 98, 240, 24, 270, 94, 146, 152, 140, 116, 96, 100)),
              ("tour_g", P(8, 60, 82, 60, 82, 142, 8, 142)), ("tour_d", P(76, 100, 146, 100, 146, 172, 76, 172)), ("fl_g", P(20, 44, 70, 44, 76, 94, 14, 94)), ("fl_d", P(86, 78, 132, 78, 136, 124, 82, 124)),
              ("fleche", P(160, 0, 192, 0, 192, 76, 160, 76)), ("v1", E(61, 176, 18, 20)), ("v2", P(124, 130, 200, 100, 200, 150, 124, 190)), ("v3", P(202, 96, 262, 80, 262, 128, 202, 150)), ("v4", P(148, 200, 280, 140, 280, 200, 148, 262))],
    "ordre": [et("mortier", None, 4, caches=[noyau("mortier", P(12, 210, 140, 170, 290, 180, 110, 276), 4, rangs=2)]),
              et("pierre", "mur", 17, rangs=6), et("bois", None, 4, caches=poutres((150, 210, 280, 150), (150, 170, 268, 116), (110, 260, 110, 130), (40, 200, 40, 90))),
              et("pierre", "bas", 3, rangs=1), et("mortier", None, 4, caches=[noyau("mortier", P(124, 134, 262, 90, 262, 124, 148, 190), 4, rangs=1)]), et("pierre", "nef", 5, rangs=2),
              et("vitrail", ["v4", "v1", "v2", "v3"]), et("pierre", "tour_g", 5, rangs=3), et("pierre", "tour_d", 5, rangs=3),
              et("bois", None, 7, caches=poutres((92, 100, 240, 32), (146, 146, 266, 92), (240, 32, 266, 92), (120, 88, 150, 144), (160, 70, 190, 126), (200, 52, 228, 110), (174, 70, 174, 6))),
              et("pierre", "toit", 7, rangs=2), et("pierre", "fl_g", 2, rangs=2), et("pierre", "fl_d", 2, rangs=2), et("bois", "fleche", 1)]}

PLANS["halle"] = {
    "zones": [("sol", TOUT), ("poteaux", P(20, 94, 60, 96, 142, 132, 222, 92, 222, 124, 142, 156, 20, 108)), ("ton", R(114, 140, 148, 168)), ("toit", P(0, 74, 78, 12, 158, 50, 236, 98, 142, 138, 0, 82)), ("lant", R(100, 0, 138, 54))],
    "ordre": [et("pierre", "sol", 6, rangs=2), et("bois", "poteaux", 8, rangs=1),
              et("bois", None, 12, caches=poutres((58, 46, 110, 100), (8, 78, 142, 132), (142, 132, 230, 96), (80, 18, 156, 54), (8, 78, 80, 18), (156, 54, 142, 132), (156, 54, 230, 96), (80, 18, 142, 132), (44, 48, 148, 92), (150, 74, 190, 112), (30, 60, 120, 122), (104, 30, 100, 112))),
              et("brique", "toit", 12, rangs=3), et("bois", ["lant", "ton"])]}

PLANS["hotel_dieu"] = {
    "zones": [("mur", TOUT), ("lits", P(80, 112, 124, 112, 124, 172, 80, 164)), ("jardin", P(108, 110, 190, 148, 160, 176, 108, 172)), ("toit_g", P(8, 84, 26, 56, 96, 24, 120, 60, 116, 110, 52, 132)), ("toit_d", P(80, 0, 100, 0, 238, 74, 208, 136, 120, 92, 96, 34)),
              ("fleche", R(188, 18, 212, 68))],
    "ordre": [et("pierre", "mur", 16, rangs=4), et("bois", None, 6, caches=poutres((20, 66, 96, 32), (52, 126, 112, 94), (92, 8, 230, 78), (116, 88, 206, 132), (92, 8, 114, 84), (206, 132, 230, 78))),
              et("brique", "toit_g", 5, rangs=2), et("brique", "toit_d", 7, rangs=2), et("bois", "fleche", 1), et("pierre", None, 2, caches=[noyau("pierre", P(126, 144, 140, 134, 168, 146, 146, 160, 126, 156), 2, rangs=1)]), et("bois", "jardin", 3, rangs=1), et("drap", "lits", 2, rangs=2)]}

PLANS["nitriere"] = {
    "zones": [("sol", TOUT), ("terre", P(30, 56, 122, 70, 122, 94, 90, 100, 30, 88)), ("pots", E(38, 78, 14, 14)), ("pots", E(60, 90, 9, 9)), ("toit", P(10, 40, 56, 0, 146, 38, 146, 50, 98, 82, 10, 50)),
              ("pg", R(22, 48, 32, 76)), ("pd", R(128, 48, 140, 90))],
    "ordre": [et("argile", "sol", 2, rangs=1), et("bois", ["pg", "pd"]), et("bois", None, 4, caches=poutres((16, 44, 98, 78), (98, 78, 142, 46), (58, 4, 142, 44), (16, 44, 58, 4), w=5)),
              et("argile", "terre", 1), et("herbes", "toit", 5, rangs=2), et("argile", ["pots"])]}

PLANS["pressoir"] = {
    "zones": [("sol", TOUT), ("mur", P(14, 14, 56, 0, 56, 30, 40, 54, 14, 58)), ("cabas", R(46, 34, 72, 62)), ("socle", P(40, 52, 78, 50, 78, 64, 58, 72, 40, 66)), ("levier", P(30, 16, 40, 18, 110, 52, 110, 62, 98, 62, 30, 32)),
              ("jarres", R(56, 58, 88, 92)), ("poids", P(84, 60, 110, 58, 110, 84, 86, 80)), ("meule", E(22, 60, 11, 8))],
    "ordre": [et("pierre", "sol", 1), et("pierre", ["meule", "socle"]), et("pierre", "mur", 4, rangs=4), et("fibres", "cabas", 4, rangs=4), et("bois", "levier", 6, rangs=1), et("pierre", ["poids"]), et("pot", ["jarres"])]}

PLANS["poulailler"] = {
    "zones": [("sol", TOUT), ("pieds", P(13, 51, 51, 67, 51, 82, 43, 82, 13, 69)), ("cage", P(10, 41, 48, 59, 74, 39, 74, 61, 48, 73, 10, 55)), ("echelle", P(23, 61, 34, 64, 22, 86, 16, 85)),
              ("toit", P(1, 38, 37, 2, 83, 25, 48, 61)), ("poule_1", P(1, 67, 23, 67, 23, 87, 1, 87)), ("poule_2", P(60, 55, 82, 55, 82, 75, 60, 75)), ("poule_3", P(36, 74, 55, 74, 55, 93, 36, 93))],
    "ordre": [et("bois", ["sol", "pieds"], 2), et("bois", "cage", 3, rangs=3), et("bois", "echelle", 1), et("fibres", "toit", 4, rangs=4),
              et("poule", [("poule_1", "poule_3"), "poule_2"], 2)]}

PLANS["bombarde"] = {
    "zones": [("sol", TOUT), ("affut", P(18, 34, 60, 0, 66, 40, 40, 54, 16, 46)), ("tube", P(4, 18, 40, 6, 48, 20, 48, 34, 20, 44, 4, 40)), ("boulets", E(67, 48, 16, 13))],
    "ordre": [et("bois", "sol", 1), et("bois", "affut", 3, rangs=1), et("fer", "tube", 6, rangs=1), et("poudre_noire", None, 3, caches=[[perche(66, 44, 74, 44, w=3)], [perche(66, 48, 74, 48, w=3)], [perche(66, 52, 74, 52, w=3)]]),
              et("pierre", "boulets", 3, rangs=2)]}

# les temps modernes et l'industrie (outils/assets_industrie.py) : socle, murs, charpente nue, toit, cheminée
PLANS["maison_ouvriere"] = {
    "zones": [("socle", TOUT),
              ("mur_g", P(33, 174, 107, 211, 107, 147, 33, 110)),
              ("mur_d", P(107, 211, 167, 181, 167, 114, 137, 105, 107, 144)),
              ("toit", P(28, 110, 106, 150, 139, 104, 61, 65)),
              ("toit", R(68, 42, 94, 76)),
              ("toit", R(112, 66, 140, 98)),
              ("porte", P(46, 192, 66, 202, 73, 151, 53, 141))],
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 4, rangs=2),
              et("brique", "mur_g", 6, rangs=3),
              et("bois", ["porte", None, None, None], caches=[[], [perche(33, 107, 63, 68, w=5), perche(107, 144, 137, 105, w=5)], [perche(63, 68, 137, 105, w=5)], [perche(58, 120, 88, 80, w=5), perche(83, 132, 113, 93, w=5)]]),
              et("brique", "toit", 4, rangs=2)]}

PLANS["houillere"] = {
    "zones": [("sol", TOUT),
              ("abri", P(95, 107, 145, 132, 185, 112, 185, 76, 165, 68, 113, 42, 93, 72)),
              ("tour", P(119, 151, 153, 168, 187, 151, 173, 36, 151, 25, 133, 38, 119, 131)),
              ("tour", P(187, 151, 153, 168, 133, 38, 173, 32)),
              ("roue", P(134, 24, 170, 42, 170, 10, 134, -8)),
              ("wagon", P(106, 166, 132, 178, 146, 154, 122, 142, 106, 148))],
    "ordre": [et("pierre", "sol", 6, rangs=2),
              et("bois", "abri", 6, rangs=2),
              et("bois", "tour", 9, rangs=5),
              et("fer", "roue", 2, rangs=1),
              et("bois", ["wagon"])]}

PLANS["pompe_a_feu"] = {
    "zones": [("socle", TOUT),
              ("mur_g", P(39, 185, 97, 214, 97, 127, 39, 98)),
              ("mur_d", P(97, 214, 157, 184, 157, 94, 127, 83, 97, 124)),
              ("toit", P(34, 98, 96, 130, 129, 82, 67, 51)),
              ("chem", P(75, 81, 97, 92, 119, 75, 119, -4, 89, -9, 75, 59)),
              ("balancier", P(121, 140, 183, 185, 197, 210, 197, 140, 181, 130, 129, 108)),
              ("puits", P(125, 248, 191, 251, 221, 226, 189, 204, 163, 217, 125, 234))],
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 7, rangs=4),
              et("brique", "mur_g", 7, rangs=4),
              et("bois", None, 3, caches=[[perche(39, 95, 69, 54, w=5), perche(97, 124, 127, 83, w=5)], [perche(69, 54, 127, 83, w=5)], [perche(59, 105, 89, 64, w=5), perche(79, 115, 109, 74, w=5)]]),
              et("brique", "toit", 4, rangs=2),
              et("brique", "chem", 4, rangs=4),
              et("bois", "puits", 3, rangs=1),
              et("fer", "balancier", 6, rangs=2)]}

PLANS["salle_accumulateurs"] = {
    "zones": [("dalle", TOUT), ("mur_d", P(124, 92, 184, 62, 184, 122, 124, 152)), ("mur_g", P(0, 32, 124, 92, 124, 152, 0, 90)),
              ("toit", P(0, 28, 62, 0, 180, 58, 124, 92)), ("bacs_1", P(8, 44, 42, 60, 42, 100, 8, 84)), ("bacs_2", P(46, 62, 78, 78, 78, 118, 46, 102)),
              ("bacs_3", P(82, 80, 116, 96, 116, 138, 82, 120)), ("poste", R(132, 112, 168, 156))],
    "ordre": [et("brique", "dalle", 2, rangs=1), et("brique", "mur_g", 6, rangs=4), et("brique", "mur_d", 4, rangs=3), et("brique", "toit", 2, rangs=1),
              et("plomb", "bacs_1", 2, rangs=2), et("plomb", "bacs_2", 1, rangs=1), et("plomb", "bacs_3", 1, rangs=1), et("soufre", None, 1, caches=[[perche(20, 70, 40, 80, w=4)]]), et("cable", "poste", 3, rangs=1)]}

PLANS["salle_machine"] = {
    "zones": [("dalle", TOUT),
              ("mur_g", P(54, 136, 150, 184, 150, 236, 54, 190)),
              ("mur_d", P(150, 184, 180, 142, 204, 153, 204, 212, 150, 236)),
              ("toit", P(48, 138, 80, 90, 182, 140, 150, 190)),
              ("chem", P(124, 0, 145, 0, 145, 124, 124, 114)),
              ("chaudiere", P(164, 234, 204, 212, 206, 192, 240, 212, 240, 240, 202, 256)),
              ("houille_", P(200, 258, 226, 236, 250, 256, 236, 264, 204, 264)),
              ("machine", P(28, 176, 44, 166, 76, 158, 130, 190, 146, 222, 126, 256, 28, 206))],
    "ordre": [et("pierre", "dalle", 6, rangs=2),
              et("brique", "mur_d", 6, rangs=4),
              et("brique", "mur_g", 6, rangs=4),
              et("bois", None, 3, caches=[[perche(54, 136, 80, 93, w=5), perche(150, 186, 180, 142, w=5)], [perche(80, 93, 180, 142, w=5)], [perche(102, 160, 130, 118, w=5)]]),
              et("brique", "toit", 4, rangs=2),
              et("brique", "chem", 5, rangs=4),
              et("brique", "chaudiere", 3, rangs=2),
              et("fer", "houille_", 1, rangs=1),
              et("bois", None, 3, caches=[[perche(40, 204, 40, 170, w=4)], [perche(130, 250, 130, 205, w=4)], [perche(40, 170, 130, 205, w=4)]]),
              et("fer", "machine", 9, rangs=3)]}

PLANS["observatoire"] = {
    "zones": [("tour", TOUT),
              ("aile", R(98, 91, 165, 201)),
              ("aile", R(-15, 101, 15, 151)),
              ("balustre", P(11, 59, 103, 59, 103, 73, 85, 87, 29, 87, 11, 73)),
              ("dome", R(19, 3, 95, 61)),
              ("lunette", P(43, 41, 51, 35, 23, 5, 13, 5, 11, 15))],
    "ordre": [et("pierre", "aile", 5, rangs=3),
              et("pierre", "tour", 15, rangs=7),
              et("pierre", "balustre", 4, rangs=1),
              et("bois", None, 4, caches=[[perche(25, 53, 37, 25, 57, 16)], [perche(89, 53, 77, 25, 57, 16)], [perche(57, 57, 57, 16)], [perche(27, 43, 87, 43)]]),
              et("cuivre", "dome", 4, rangs=2),
              et("lunettes", ["lunette"])]}

PLANS["haut_fourneau_coke"] = {
    "zones": [("sol", TOUT),
              ("pont", P(172, -9, 200, 20, 232, 60, 264, 165, 264, 209, 190, 170, 190, 80, 172, 31)),
              ("massif", P(88, 169, 148, 199, 208, 169, 208, 126, 148, 96, 88, 126)),
              ("halle", P(3, 174, 65, 204, 116, 179, 116, 145, 92, 128, 50, 98, 27, 104, 1, 140)),
              ("cuve", P(112, 131, 126, 29, 170, 29, 184, 131, 166, 147, 130, 147)),
              ("col", R(116, -5, 176, 43))],
    "ordre": [et("pierre", "sol", 4, rangs=1),
              et("pierre", None, 4, caches=[noyau("pierre", P(100, 167, 148, 191, 196, 167, 196, 141, 148, 165, 100, 141), 4, rangs=2)]),
              et("brique", "massif", 7, rangs=3),
              et("brique", "halle", 7, rangs=3),
              et("brique", "cuve", 10, rangs=5),
              et("fer", "col", 2, rangs=1),
              et("fer", "pont", 4, rangs=2)]}

PLANS["atelier_machines"] = {
    "zones": [("socle", TOUT),
              ("chem", P(94, 122, 124, 137, 136, 111, 138, -10, 110, -24, 106, 108)),
              ("mur_g", P(22, 193, 130, 247, 130, 206, 22, 152)),
              ("mur_d", P(130, 247, 202, 211, 202, 170, 130, 206)),
              ("toit", P(21, 152, 129, 206, 202, 170, 174, 130, 94, 90, 21, 126)),
              ("porte", P(53, 214, 94, 235, 94, 197, 53, 176)),
              ("roue", P(75, 242, 109, 260, 109, 224, 75, 206)),
              ("tuyaux", P(12, 203, -8, 213, 32, 233, 52, 223, 52, 214, 12, 194))],
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 5, rangs=2),
              et("brique", "mur_g", 9, rangs=2),
              et("bois", [None, None, None, "porte"], caches=[[perche(23, 128, 95, 92, w=5)], [perche(49, 142, 121, 106, w=5)], [perche(76, 155, 148, 119, w=5), perche(103, 168, 175, 132, w=5)], []]),
              et("fer", "toit", 4, rangs=1),
              et("brique", "chem", 6, rangs=6),
              et("fer", ["tuyaux", "roue"])]}

PLANS["filature"] = {
    "zones": [("socle", TOUT),
              ("chem", P(75, 124, 107, 140, 121, 113, 121, -7, 91, -22, 87, 110)),
              ("mur_g", P(9, 247, 137, 311, 137, 216, 9, 152)),
              ("mur_d", P(137, 311, 199, 280, 199, 182, 168, 176, 137, 213)),
              ("toit", P(4, 152, 136, 218, 170, 174, 38, 108)),
              ("lant", P(59, 130, 141, 171, 152, 154, 70, 112)),
              ("cloche", P(89, 139, 105, 147, 119, 136, 119, 110, 89, 109)),
              ("porte", P(54, 276, 86, 292, 86, 260, 54, 244)),
              ("ballots", P(68, 314, 98, 328, 123, 316, 123, 305, 93, 290, 68, 304))],
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 8, rangs=4),
              et("brique", "mur_g", 12, rangs=4),
              et("bois", [None, None, None, None, None, None, "porte", "ballots"], caches=[[perche(11, 150, 42, 112, 65, 119, w=5)], [perche(35, 162, 66, 124, 89, 131, w=5)], [perche(59, 174, 90, 136, 113, 143, w=5)], [perche(83, 186, 114, 148, 137, 155, w=5)], [perche(107, 198, 138, 160, 161, 167, w=5)], [perche(40, 112, 168, 176, w=6)], [], []]),
              et("brique", "toit", 5, rangs=2),
              et("fer", "lant", 3, rangs=1),
              et("fer", ["cloche"]),
              et("brique", "chem", 5, rangs=5)]}


PLANS["gare"] = {
    "zones": [("quai", TOUT),
              ("mur_g", P(50, 118, 222, 204, 222, 146, 50, 60)),
              ("mur_d", P(218, 206, 264, 183, 264, 108, 244, 98, 218, 140)),
              ("toit", P(46, 62, 72, 12, 246, 100, 222, 140)),
              ("souches", P(94, 40, 94, 12, 120, 12, 120, 42)),
              ("souches", P(210, 100, 210, 70, 236, 70, 236, 102)),
              ("marquise", P(24, 76, 50, 50, 222, 136, 200, 172, 200, 160)),
              ("horloge", P(102, 88, 132, 58, 162, 88, 160, 112, 104, 84)),
              ("bagages", P(124, 190, 124, 172, 152, 172, 154, 202)),
              ("reverbere", P(162, 212, 162, 146, 180, 146, 180, 214))],
    "ordre": [et("pierre", "quai", 6, rangs=1),
              et("brique", "mur_d", 6, rangs=3),
              et("brique", "mur_g", 12, rangs=3),
              et("brique", "horloge", 3, rangs=1),
              et("bois", [None, None, None, None, None, None, None, "bagages"], caches=[[perche(50 + 28 * k, 62 + 14 * k, 72 + 28 * k, 14 + 14 * k, w=5)] for k in range(6)] + [[perche(72, 12, 244, 98, w=6)], []]),
              et("pierre", "toit", 6, rangs=2),
              et("brique", "souches", 3, rangs=1),
              et("fer", "marquise", 5, rangs=1),
              et("fer", ["reverbere"])]}


# la seconde moitié de l'âge (outils/assets_fin_industrie.py) : polygones donnés au sol (u, v) et en hauteur (z),
# depuis l'origine de chaque dessin
def au_sol(cx, cy):
    return lambda *pts: [k for u, v, z in pts for k in (cx + u - v, cy + (u + v) / 2 - z)]


def _halle(cx, cy, U, V, H, haut, avant=(), derriere=()):
    """Zones communes d'une halle : socle, deux murs, toit ; « avant » : ce qui se pose devant ; « derriere » : ce que le toit cache."""
    q = au_sol(cx, cy)
    return [("socle", TOUT), *(derriere or [("toit", R(0, -20, 400, cy))]),
            ("mur_g", P(*q((0, V, 5), (U, V, 5), (U, V, H), (0, V, H)))),
            ("mur_d", P(*q((U, V, 5), (U, 0, 5), (U, 0, H), (U, V / 2, H + haut), (U, V, H)))),
            ("toit", P(*q((-3, V + 3, H - 4), (U + 3, V + 3, H - 4), (U + 3, V / 2, H + haut + 4), (-3, V / 2, H + haut + 4))))] + list(avant)


def _fermes(cx, cy, U, V, H, haut, n=3):
    """Charpente nue d'une halle : une ferme par travée, puis la panne faîtière."""
    q = au_sol(cx, cy)
    res = [[perche(*q((U * (k + 0.5) / n, V, H), (U * (k + 0.5) / n, V / 2, H + haut)), w=5)] for k in range(n)]
    return res + [[perche(*q((0, V / 2, H + haut), (U, V / 2, H + haut)), w=6)]]


PLANS["acierie"] = {
    "zones": _halle(79, 175, 136, 70, 64, 26, [
        ("lanterne", P(*au_sol(79, 175)((14, 44, 82), (122, 44, 82), (122, 26, 100), (14, 26, 100)))),
                ("baie", P(*au_sol(79, 175)((38, 70, 0), (98, 70, 0), (98, 70, 62), (38, 70, 62)))),
        ("lingots", P(*au_sol(79, 175)((102, 106, 0), (138, 106, 0), (138, 82, 0), (138, 82, 16), (102, 82, 16), (102, 106, 8))))],
        derriere=[("chem", R(98, -4, 134, 190)), ("chem2", R(134, 40, 174, 190))]),
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 6, rangs=3), et("brique", "mur_g", 10, rangs=3),
              et("fer", None, 3, caches=_fermes(79, 175, 136, 70, 64, 26, 2)),
              et("brique", "chem2", 4, rangs=4), et("brique", "chem", 6, rangs=6),
              et("fer", "toit", 4, rangs=1), et("fer", ["lanterne", "baie", "lingots"])]}

PLANS["hopital"] = {
    "zones": _halle(67, 97, 140, 58, 76, 26, [
        ("avant", P(*au_sol(67, 97)((46, 67, 0), (96, 67, 0), (96, 58, 0), (96, 58, 86), (71, 67, 102), (46, 67, 86)))),
        ("perron", P(*au_sol(67, 97)((48, 84, 0), (94, 84, 0), (94, 67, 0), (94, 67, 9), (48, 67, 9)))),
        ("porte", P(*au_sol(67, 97)((59, 67, 4), (83, 67, 4), (83, 67, 46), (59, 67, 46))))]),
    "ordre": [et("pierre", "socle", 5, rangs=1),
              et("brique", "mur_d", 7, rangs=4), et("brique", "mur_g", 15, rangs=4),
              et("bois", [None, None, None, None, None, "porte"], caches=_fermes(67, 97, 140, 58, 76, 26, 4) + [[]]),
              et("pierre", "toit", 4, rangs=1), et("pierre", "avant", 4, rangs=4), et("pierre", ["perron"])]}

PLANS["cabinet_physique"] = {
    "zones": _halle(76, 86, 88, 66, 58, 22, [
        ("verriere", P(*au_sol(76, 86)((38, 66, 8), (82, 66, 8), (82, 66, 50), (38, 66, 50)))),
        ("lanterne", P(*au_sol(76, 86)((22, 43, 72), (64, 43, 72), (64, 23, 92), (22, 23, 92)))),
        ("paratonnerre", R(112, 0, 132, 60)),
        ("porte", P(*au_sol(76, 86)((7, 76, 0), (31, 76, 0), (31, 66, 46), (7, 66, 46))))]),
    "ordre": [et("pierre", "socle", 3, rangs=1),
              et("pierre", "mur_d", 5, rangs=3), et("pierre", "mur_g", 6, rangs=3),
              et("bois", [None, None, None, "porte"], caches=_fermes(76, 86, 88, 66, 58, 22, 2) + [[]]),
              et("pierre", "toit", 4, rangs=1),
              et("cuivre", ["lanterne", None, "verriere", "paratonnerre"], caches=[[], [perche(*au_sol(76, 86)((38, 66, 28), (82, 66, 28)), w=3)], [], []])]}

PLANS["bureau_telegraphe"] = {
    "zones": _halle(63, 78, 76, 54, 56, 24, [
        ("guichet", P(*au_sol(63, 78)((30, 68, 36), (72, 68, 36), (72, 54, 52), (72, 54, 10), (30, 54, 10), (30, 54, 52)))),
        ("porte", P(*au_sol(63, 78)((5, 64, 0), (29, 64, 0), (29, 54, 47), (5, 54, 47)))),
        ("poteau", R(118, 48, 156, 156)), ("fils", R(100, 4, 156, 48))]),
    "ordre": [et("pierre", "socle", 2, rangs=1),
              et("brique", "mur_d", 4, rangs=2), et("brique", "mur_g", 7, rangs=3),
              et("bois", [None, None, None, "porte", "poteau"], caches=_fermes(63, 78, 76, 54, 56, 24, 2) + [[], []]),
              et("brique", "toit", 3, rangs=1), et("cuivre", "guichet", 2, rangs=1), et("cuivre", "fils", 2, rangs=2)]}

PLANS["puits_petrole"] = {
    "zones": [("sol", TOUT), ("tour", P(18, 176, 68, 0, 96, 0, 148, 196, 82, 226)),
              ("machine", P(130, 160, 160, 126, 216, 150, 216, 224, 178, 240, 130, 206)),
              ("tube", R(74, 178, 90, 232)), ("volant", E(152, 212, 17, 24)), ("cuve", P(8, 176, 50, 176, 50, 222, 8, 222)),
              ("tonneaux", R(44, 206, 76, 244))],
    "ordre": [et("bois", "sol", 2, rangs=1), et("bois", "tour", 11, rangs=9), et("acier", "tube", 2, rangs=2),
              et("bois", "machine", 5, rangs=2), et("acier", "volant", 2, rangs=1), et("bois", ["cuve", "tonneaux"])]}

PLANS["halle_dynamos"] = {
    "zones": _halle(77, 188, 128, 68, 60, 24, [
        ("baie1", P(*au_sol(77, 188)((3, 68, 4), (43, 68, 4), (43, 68, 54), (3, 68, 54)))),
        ("baie2", P(*au_sol(77, 188)((85, 68, 4), (125, 68, 4), (125, 68, 54), (85, 68, 54)))),
        ("lampe1", R(4, 148, 32, 262)), ("lampe2", R(90, 190, 122, 300))],
        derriere=[("chem", R(92, -4, 128, 190))]),
    "ordre": [et("pierre", "socle", 4, rangs=1),
              et("brique", "mur_d", 6, rangs=3), et("brique", "mur_g", 10, rangs=3),
              et("acier", None, 3, caches=_fermes(77, 188, 128, 68, 60, 24, 2)),
              et("brique", "chem", 6, rangs=6), et("acier", "toit", 3, rangs=1),
              et("cuivre", "baie1", 2, rangs=1), et("cuivre", "baie2", 2, rangs=1), et("cuivre", ["lampe1", "lampe2"])]}


# ------------------------------------------------------------------ découpe le long des traits
def etendre(depart, dans, art):
    """Étend les germes (>= 0) à tout le masque « dans », en suivant les couleurs : deux pixels
    voisins très différents, ou un trait sombre, coûtent cher à franchir."""
    h, w = dans.shape
    lab = np.where(dans, depart, -1)
    dist = np.full((h, w), np.inf)
    c = art[..., :3].astype(float)
    lum = c @ (0.3, 0.59, 0.11)
    tas = []
    for y, x in zip(*np.nonzero(lab >= 0)):
        dist[y, x] = 0
        tas.append((0.0, int(y), int(x)))
    heapq.heapify(tas)
    while tas:
        d, y, x = heapq.heappop(tas)
        if d > dist[y, x]:
            continue
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            a, b = y + dy, x + dx
            if 0 <= a < h and 0 <= b < w and dans[a, b]:
                p = 1 + np.abs(c[a, b] - c[y, x]).sum() / 30 + (4 if lum[a, b] < 45 else 0)
                if d + p < dist[a, b]:
                    dist[a, b] = d + p
                    lab[a, b] = lab[y, x]
                    heapq.heappush(tas, (d + p, a, b))
    # pixels isolés (hors de portée des germes) : au plus proche à vol d'oiseau
    reste = np.argwhere(dans & (lab < 0))
    if len(reste):
        germes = np.argwhere(lab >= 0)
        for y, x in reste:
            i = np.argmin(((germes - (y, x)) ** 2).sum(1))
            lab[y, x] = lab[tuple(germes[i])]
    return lab


def eroder(m):
    r = m.copy()
    r[1:] &= m[:-1]
    r[:-1] &= m[1:]
    r[:, 1:] &= m[:, :-1]
    r[:, :-1] &= m[:, 1:]
    return r


def zones(plan, art):
    dans = art[..., 3] > 0
    noms = []
    lab = np.full(dans.shape, -1)
    exact = plan.get("exact", [])
    for nom, f in plan["zones"]:
        if nom not in noms:
            noms.append(nom)
        lab[masque(f, art) & dans] = noms.index(nom)
    germes = np.full(dans.shape, -1)
    for i, nom in enumerate(noms):
        m = lab == i
        if nom in exact:
            germes[m] = i
            continue
        e = eroder(m)
        germes[e if e.sum() > 0.3 * m.sum() else m] = i
    lab = etendre(germes, dans, art)
    return {nom: lab == i for i, nom in enumerate(noms)}


def partager(m, n, art, rangs=0, pente=0.0, moitie=None):
    """n morceaux de surface proche, en assises du bas vers le haut, coupés le long des traits."""
    if moitie is not None:      # la moitié basse (0) ou haute (1) du mur, au même niveau partout
        ys = np.nonzero(m)[0]
        mi = np.median(ys)
        yy = np.arange(m.shape[0])[:, None]
        m = m & ((yy >= mi) if moitie == 0 else (yy < mi))
    if n == 1:
        return [m]
    ys, xs = np.nonzero(m)
    v = ys + pente * xs
    if not rangs:
        rangs = max(1, min(n, round((n * (np.ptp(v) + 1) / (np.ptp(xs) + 1)) ** 0.5)))
    base, plus = divmod(n, rangs)
    par_rang = [base + (1 if i < plus else 0) for i in range(rangs)]
    germes = np.full(m.shape, -1)
    ordre = np.argsort(-v, kind="stable")
    debut = k = 0
    for q in par_rang:
        fin = debut + round(len(ordre) * q / n)
        if k + q == n:
            fin = len(ordre)
        lot = ordre[debut:fin]
        lot = lot[np.argsort(xs[lot], kind="stable")]
        for part in np.array_split(lot, q):
            c = np.zeros(m.shape, bool)
            c[ys[part], xs[part]] = True
            e = eroder(eroder(c))
            if e.sum() < 0.15 * c.sum():
                e = eroder(c) if eroder(c).any() else c
            germes[e] = k
            k += 1
        debut = fin
    lab = etendre(germes, m, art)
    return [lab == i for i in range(n)]


# ------------------------------------------------------------------ dessin des parties cachées
TONS = {   # du plus sombre au plus clair ; ramenés ensuite aux couleurs des dessins existants
    "bois": [(26, 16, 18), (74, 48, 36), (104, 70, 48), (132, 94, 64), (160, 122, 84)],
    "pierre": [(26, 24, 30), (72, 70, 72), (104, 100, 98), (134, 126, 120), (164, 156, 148)],
    "argile": [(48, 30, 26), (112, 74, 48), (138, 94, 60), (156, 110, 72), (178, 130, 88)],
    "mortier": [(74, 66, 66), (140, 128, 118), (160, 148, 134), (176, 164, 148), (192, 180, 162)],
    "sable": [(112, 84, 56), (168, 134, 88), (184, 150, 100), (196, 164, 112), (208, 178, 126)],
    "terre": [(38, 26, 24), (66, 46, 36), (80, 56, 42), (92, 66, 48), (108, 78, 54)],
}


def _dessiner_perche(p, w, dans, rng):
    h, l = dans.shape
    img = np.zeros((h, l, 4), np.uint8)
    y, x = np.mgrid[0:h, 0:l]
    t = TONS["bois"]
    for i in range(0, len(p) - 2, 2):
        x1, y1, x2, y2 = p[i:i + 4]
        dx, dy = x2 - x1, y2 - y1
        lg = max(1.0, (dx * dx + dy * dy) ** 0.5)
        s = ((x - x1) * dx + (y - y1) * dy) / lg
        e = ((x - x1) * dy - (y - y1) * dx) / lg      # écart signé
        if dy < 0 or (dy == 0 and dx > 0):
            e = -e
        r = w / 2
        dedans = (np.abs(e) <= r) & (s >= -0.5) & (s <= lg + 0.5)
        ton = np.where(np.abs(e) > r - 0.9, 0, np.where(e > 0.2, 3, 1 if w <= 3 else 2))
        if w >= 4:
            ton = np.where((np.abs(e) <= r - 0.9) & (e < -0.6), 1, ton)
        fil = np.sin(s * 0.9 + rng.random() * 6) + 0.4 * rng.random(ton.shape)
        ton = np.where((ton > 0) & (fil > 1.05), np.minimum(4, ton + 1), ton)
        img[dedans] = np.concatenate([np.array(t, np.uint8)[ton], np.full(ton.shape + (1,), 255, np.uint8)], 2)[dedans]
    img[~dans] = 0
    return img


def _dessiner_matiere(m, matiere, rng):
    h, l = m.shape
    img = np.zeros((h, l, 4), np.uint8)
    t = np.array(TONS[matiere], np.uint8)
    ton = rng.choice([2, 2, 2, 3, 3, 1], size=(h, l))
    if matiere == "pierre":        # moellons : petites pierres cernées
        ys, xs = np.nonzero(m)
        k = max(1, round(len(ys) / 34))
        g = rng.choice(len(ys), k, replace=False)
        d = (ys[:, None] - ys[g][None]) ** 2 * 1.6 + (xs[:, None] - xs[g][None]) ** 2
        idx = np.full((h, l), -1)
        idx[ys, xs] = d.argmin(1)
        joint = np.zeros((h, l), bool)
        joint[:-1] |= idx[:-1] != idx[1:]
        joint[:, :-1] |= idx[:, :-1] != idx[:, 1:]
        clair = np.zeros((h, l), bool)
        clair[1:] = joint[:-1]
        ton = np.where(joint, 0, np.where(clair, 4, ton))
    bord = m & ~eroder(m)
    ton = np.where(bord, 0 if matiere in ("pierre", "argile") else 1, ton)
    img[m] = np.concatenate([t[ton], np.full((h, l, 1), 255, np.uint8)], 2)[m]
    return img


def _dessiner_disque(x, y, rx, ry, dans):
    h, l = dans.shape
    img = np.zeros((h, l, 4), np.uint8)
    b, a = np.mgrid[0:h, 0:l]
    d = ((a - x) / rx) ** 2 + ((b - y) / ry) ** 2
    ton = np.where(d > 0.82, 0, np.where((a - x) % 5 < 1, 1, np.where((a - x) % 5 < 3, 3, 2)))
    ton = np.where(d < 0.05, 0, ton)
    m = (d <= 1) & dans
    img[m] = np.concatenate([np.array(TONS["bois"], np.uint8)[ton], np.full((h, l, 1), 255, np.uint8)], 2)[m]
    return img


def _boucher(m, art, zone, rng, pousses=None):
    """Le dessin sous m : chaque pixel prend la couleur d'un voisin qui n'est pas dans m."""
    if pousses:
        r, g, b = (art[..., i].astype(int) for i in range(3))
        dedans, m = m, m & COULEURS[pousses](r, g, b)
    else:
        dedans = m
    img = np.zeros_like(art)
    libres = np.argwhere(((dedans & ~m) if pousses else (zone & ~m)))
    for y, x in np.argwhere(m):
        d = ((libres - (y, x)) ** 2).sum(1)
        proches = np.argpartition(d, min(6, len(d) - 1))[:6]
        img[y, x] = art[tuple(libres[rng.choice(proches)])]
    if pousses:
        img[dedans & ~m] = art[dedans & ~m]
    return img


# ------------------------------------------------------------------ fabrication
def composer(nom, plan, cout, art, palette):
    """Liste des pièces [(ressource, image cachée ou None, image visible ou None)], dans l'ordre."""
    rng = np.random.default_rng(sum(map(ord, nom)))
    z = zones(plan, art)
    dans = art[..., 3] > 0
    fond = np.zeros(dans.shape, bool)
    pieces = []
    for res, quoi, n, k in plan["ordre"]:
        k = dict(k)
        caches = k.pop("caches", [])
        dessous = k.pop("dessous", [])
        derriere = k.pop("derriere", None)
        if quoi is None:
            visibles = [None] * n
        elif isinstance(quoi, str):
            m = z[quoi].copy()
            for q in dessous:      # la roche se partage peintures comprises
                m |= z[q]
            visibles = partager(m, n, art, **k)
        else:
            visibles = []
            for q in quoi:
                m = None
                for a in (q if isinstance(q, tuple) else (q,)) if q else ():
                    m = z[a] if m is None else m | z[a]
                visibles.append(m)
        # un noyau partagé donne un morceau par pièce
        if caches and isinstance(caches[0], tuple):
            lots = []
            for c in range(0, len(caches[0]), 5):
                _, mat, f, nb, opt = caches[0][c:c + 5]
                lots += [[("masque", mat, p)] for p in partager(masque(f, art) & dans, nb, art, **opt)]
            caches = lots
        # ce que des pièces à venir couvriront (corde, perche) se prolonge derrière, sans trou
        suites = None
        if derriere:
            couvert = np.any([z[a] for a in derriere[0]], 0) & masque(derriere[1], art)
            g = np.full(dans.shape, -1)
            for i, v in enumerate(visibles):
                g[v] = i
            suites = np.where(couvert, etendre(g, (g >= 0) | couvert, art), -1)
        # un bois visible par morceaux (sous une corde, un feuillage) est dessiné d'un seul tenant
        if res == "bois" and isinstance(quoi, list):
            caches = [list(c) for c in caches] or [[] for _ in quoi]
            for i, q in enumerate(quoi):
                noms = q if isinstance(q, tuple) else (q,)
                caches[i] += [perche(*f[1], w=max(3, f[2])) for a, f in plan["zones"] if a in noms and f[0] == "L" and f[2] >= 3]
        assert not caches or len(caches) == len(visibles), (nom, res, len(caches), len(visibles))
        for i, vis in enumerate(visibles):
            cache = np.zeros_like(art)
            for c in caches[i] if caches else []:
                if c[0] == "perche":
                    im = _dessiner_perche(c[1], c[2], dans, rng)
                elif c[0] == "masque":
                    im = _dessiner_matiere(c[2] if isinstance(c[2], np.ndarray) else masque(c[2], art) & dans, c[1], rng)
                elif c[0] == "disque":
                    im = _dessiner_disque(*c[1:], dans)
                else:
                    im = _boucher(z[c[1]], art, z.get("terre", dans), rng, plan.get("pousses"))
                    im[im[..., 3] == 0] = 0
                op = im[..., 3] > 0
                if c[0] != "bouche":
                    im[op, :3] = palette[((im[op, None, :3].astype(int) - palette[None].astype(int)) ** 2 @ (3, 6, 1)).argmin(1)]
                cache[op] = im[op]
            if suites is not None:
                # pas les pixels qui touchent la corde ou la perche à venir : son ombre y reste
                net = vis & eroder(eroder(~np.any([z[a] for a in derriere[0]], 0)))
                pts = np.argwhere(net if net.any() else vis)
                for y, x in np.argwhere(suites == i):
                    d = (np.abs(pts - (y, x)) * ((1, 60) if res in ("bois", "herbes") else (3, 1))).sum(1)
                    cache[y, x] = art[tuple(pts[d.argmin()])]
            for q in dessous:
                m = vis & z[q]
                im = _boucher(z[q], art, vis & ~np.any([z[a] for a in dessous], 0), rng) if m.any() else cache
                cache[m] = im[m]
            if dessous:
                vis = vis & ~np.any([z[a] for a in dessous], 0)
            v = None
            if vis is not None:
                assert not (fond & vis).any(), (nom, res, i)
                fond |= vis
                v = np.where(vis[..., None], art, 0).astype(np.uint8)
            pieces.append((res, cache if cache[..., 3].any() else None, v))
    assert (fond == dans).all(), "%s : %d pixels sans pièce" % (nom, (dans & ~fond).sum())
    compte = {}
    for i, (res, c, v) in enumerate(pieces):
        compte[res] = compte.get(res, 0) + 1
        vus = sum(int((a[..., 3] > 0).sum()) for a in (c, v) if a is not None)
        assert vus >= 6, "%s : pièce %d (%s) presque invisible" % (nom, i, res)
    assert compte == cout, "%s : pièces %s, coût %s" % (nom, compte, cout)
    return pieces


def ecrire(nom, feuille, pieces):
    """Planche compacte des pièces ; renvoie sa déclaration."""
    morceaux = []
    for i, (res, c, v) in enumerate(pieces):
        for couche, im in (("cache", c), ("vu", v)):
            if im is None:
                continue
            ys, xs = np.nonzero(im[..., 3])
            if len(ys):
                x, y = int(xs.min()), int(ys.min())
                morceaux.append([i, couche, x, y, im[y:ys.max() + 1, x:xs.max() + 1]])
    larg = max([256] + [-(-q[4].shape[1] // 4) * 4 for q in morceaux])
    x = y = haut = 0
    decl = [{"ressource": res} for res, _, _ in pieces]
    poses = []
    for q in sorted(morceaux, key=lambda q: -q[4].shape[0]):
        h, w = q[4].shape[:2]
        if x + w > larg:
            x, y, haut = 0, y + haut, 0
        poses.append((x, y, q[4]))
        decl[q[0]][q[1]] = [x, y, w, h, q[2], q[3]]
        x, haut = x + w, max(haut, h)
    pl = np.zeros((-(-(y + haut) // 4) * 4, larg, 4), np.uint8)
    for x, y, im in poses:
        pl[y:y + im.shape[0], x:x + im.shape[1]] = im
    chemin = "sprites/chantiers/%s.png" % nom
    Image.fromarray(pl).save(os.path.join(RACINE, "assets", chemin))
    return {"dessin": feuille, "planche": chemin, "pieces": decl}


def a_l_echelle(x, kx, ky):
    """Le plan d'un bâtiment remis à l'échelle (outils/echelle_batiments.py) : les zones et les pièces
    cachées sont écrites pour le dessin d'origine et suivent sa nouvelle taille."""
    def points(p):
        return tuple(v * (ky if i % 2 else kx) for i, v in enumerate(p))
    if isinstance(x, dict):
        return {c: a_l_echelle(v, kx, ky) for c, v in x.items()}
    if isinstance(x, list):
        return [a_l_echelle(v, kx, ky) for v in x]
    if not isinstance(x, tuple) or not x:
        return x
    if x[0] in ("L", "perche"):
        return (x[0], points(x[1]), max(2, round(x[2] * kx)))
    if x[0] in ("P", "E") and isinstance(x[1], tuple):
        return (x[0], points(x[1]), x[2])
    if x[0] == "disque" and not isinstance(x[1], tuple):
        return ("disque",) + tuple(round(v) for v in points(x[1:5])) + x[5:]
    return tuple(a_l_echelle(v, kx, ky) for v in x)


def donnees():
    couts, objets = {}, {}

    def voir(x):
        if isinstance(x, dict):
            if "id" in x and "sprite" in x:
                objets.setdefault(x["id"], x)
            for v in x.values():
                voir(v)
        elif isinstance(x, list):
            for v in x:
                voir(v)
    for f in sorted(glob.glob(RACINE + "/data/recettes/*.json")):
        for r in json.load(open(f, encoding="utf-8")).get("recettes", []):
            if "chantier" in r:
                couts[r["place_objet"]] = {k: int(v) for k, v in r["cout"].items()}
    for f in glob.glob(RACINE + "/data/objets/*.json"):
        voir(json.load(open(f, encoding="utf-8")))
    return couts, objets


def main():
    couts, objets = donnees()
    os.makedirs(RACINE + "/assets/sprites/chantiers", exist_ok=True)
    arts = {}
    for nom in couts:
        s = objets[nom]["sprite"]
        l = list(s["animations"].values())[0]["ligne"]
        w, h = (int(v) * ECHELLE for v in s["cadre"])
        im = Image.open(os.path.join(RACINE, "assets", s["feuille"])).convert("RGBA").crop((0, l * h, w, (l + 1) * h))
        arts[nom] = (s["feuille"], np.array(im))
    # les parties cachées ne prennent que des couleurs déjà présentes dans les dessins de la préhistoire
    ref = [arts[i][1] for i in ("abri_branches", "tente_peaux", "menhir", "four_potier", "puits", "hutte_herbes", "champ")]
    palette = np.unique(np.concatenate([a[a[..., 3] == 255][:, :3] for a in ref]), axis=0)
    sortie = {}
    rangees = []
    echelle = json.load(open(os.path.join(RACINE, "outils", "echelle", "batiments.json"), encoding="utf-8"))["batiments"]
    for nom, cout in couts.items():
        assert nom in PLANS, "bâtiment sans plan de montage : " + nom
        plan = PLANS[nom]
        if nom in echelle:
            origine, cadre = echelle[nom]["cadre"], objets[nom]["sprite"]["cadre"]
            plan = a_l_echelle(plan, cadre[0] / origine[0], cadre[1] / origine[1])
        pieces = composer(nom, plan, cout, arts[nom][1], palette)
        sortie[nom] = ecrire(nom, arts[nom][0], pieces)
        rangees.append((nom, arts[nom][1], pieces))
    with open(RACINE + "/data/chantiers.json", "w", encoding="utf-8") as f:
        f.write('{\n"_doc": "Généré par outils/assets_chantiers.py : ne pas éditer à la main. Les pièces de chaque bâtiment, une par '
                'unité de ressource, dans l\'ordre de construction. vu : morceau du dessin final ; cache : partie recouverte par la '
                'suite ; [x, y, largeur, hauteur] dans la planche, puis place dans le dessin (pixels d\'art).",\n"batiments": {\n')
        f.write(",\n".join('"%s": {"dessin": "%s", "planche": "%s", "pieces": [\n%s]}' % (
            nom, d["dessin"], d["planche"], ",\n".join(json.dumps(p, ensure_ascii=False) for p in d["pieces"])) for nom, d in sortie.items()))
        f.write("\n}}\n")
    lister_palettes({nom: arts[nom][0] for nom in couts})
    if len(sys.argv) > 1:
        controle(rangees, sys.argv[1])


def lister_palettes(dessins):
    """Une planche de pièces a droit aux palettes du dessin dont elle vient, et à celle de la
    préhistoire PixelLab pour ses parties cachées (tests/test_assets.gd)."""
    for f in glob.glob(RACINE + "/data/palettes/*.json"):
        brut = open(f, encoding="utf-8").read()
        d = json.loads(brut)
        if "assets" not in d:
            continue
        liste = [a for a in d["assets"] if not a.startswith("sprites/chantiers/")]
        liste += ["sprites/chantiers/%s.png" % nom for nom, dessin in dessins.items()
                  if dessin in liste or os.path.basename(f) == "prehistoire_pixellab.json"]
        if liste != d["assets"]:
            d["assets"] = liste
            retrait = 1 if brut.startswith('{\n "') else 2
            open(f, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=retrait) + ("\n" if brut.endswith("\n") else ""))


def controle(rangees, chemin):
    """Planches de contrôle : huit étapes par bâtiment, du plan pâle au bâtiment fini."""
    par = 7
    for b in range(0, len(rangees), par):
        lot = rangees[b:b + par]
        img = Image.new("RGBA", (8 * 160, sum(a.shape[0] + 14 for _, a, _ in lot)), (90, 120, 70, 255))
        d = ImageDraw.Draw(img)
        y = 0
        for nom, art, pieces in lot:
            d.text((2, y), "%s %d" % (nom, len(pieces)), fill="yellow")
            for c in range(8):
                n = round((c + 1) * len(pieces) / 8)
                pale = art.copy()
                pale[..., :3] = (150, 190, 220)
                pale[..., 3] = np.where(art[..., 3] > 0, 60, 0)
                im = Image.fromarray(pale)
                for couche in (1, 2):
                    for p in pieces[:n]:
                        if p[couche] is not None:
                            im.alpha_composite(Image.fromarray(p[couche]))
                img.alpha_composite(im, (c * 160 + 4, y + 12))
            y += art.shape[0] + 14
        img = img.resize((img.width * 2, img.height * 2), 0)
        img.convert("RGB").save(chemin.replace(".png", "_%d.png" % (b // par)))


if __name__ == "__main__":
    main()
