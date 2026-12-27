#!/usr/bin/env python3
"""L'intérieur des fenêtres des voisins et des caravanes, au pixel fin (Axel, 24/12 : « fais plus de détail
dans les fenêtres, c'est grossier ») : blasons martelés, visages de l'humeur, icônes des gestes, socles clairs
des marchandises, jauge ciselée (assets/ui/voisins/), et la fenêtre des dangers (assets/ui/perils/).

Usage : python3 outils/assets_voisins.py [planche.png]   (planche : toutes les images côte à côte, pour juger)
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

import icones_fines as F
from icones_fines import Icone, briques, chaume, fibres, grains, martele, osier, toile

ASSETS = os.path.join(F.RACINE, "assets")
ECRITS = {}


# ------------------------------------------------------------------ morceaux communs
def lance(t, a, b, fer="bronze"):
    """Une lance de a (talon) à b (pointe)."""
    (ax, ay), (bx, by) = a, b
    l = np.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / l, (by - ay) / l
    t.poser(t.tige(a, (bx - ux * 8, by - uy * 8), r=1.15), "bois_clair", 1.2, -0.05)
    c = lambda d, e: (bx - ux * d - uy * e, by - uy * d + ux * e)
    t.poser(t.tige(c(12, 0), c(8.5, 0), r=1.7), "garance", 1.5)
    t.poser(t.poly([c(0, 0), c(6, 2.9), c(9.5, 1.2), c(9.5, -1.2), c(6, -2.9)]), fer, 2.4, 0.06)
    t.aplat(t.tige(c(2, 0), c(8.5, 0), r=0.32), "bronze_5")


def ecu(t, cx, cy, r, champ="garance", rivets=8):
    """Un bouclier rond : cercle de bronze riveté, champ de cuir teint, bosse."""
    t.poser(t.disque(cx, cy, r), "bronze", r * 0.24, matiere=martele)
    t.poser(t.disque(cx, cy, r * 0.76), champ, r * 0.9, matiere=toile, trait=0.6, relief=0.45)
    for i in range(rivets):
        a = 2 * np.pi * (i + 0.5) / rivets
        t.aplat(t.disque(cx + np.cos(a) * r * 0.88, cy + np.sin(a) * r * 0.88, r * 0.065), "bronze_5")
    t.poser(t.disque(cx, cy, r * 0.27), "bronze", r * 0.27, 0.05, trait=0.6)


def sac(t, cx, cy, l, h, rampe="lin", col=True):
    """Un sac rebondi, noué d'une corde."""
    t.poser(t.poly([(cx - l * .32, cy - h * .5), (cx + l * .32, cy - h * .5), (cx + l * .5, cy - h * .05), (cx + l * .48, cy + h * .38),
                    (cx + l * .3, cy + h * .5), (cx - l * .3, cy + h * .5), (cx - l * .48, cy + h * .38), (cx - l * .5, cy - h * .05)]),
            rampe, min(l, h) * .42, matiere=toile)
    if col:
        t.poser(t.poly([(cx - l * .34, cy - h * .72), (cx, cy - h * .62), (cx + l * .34, cy - h * .72), (cx + l * .2, cy - h * .46), (cx - l * .2, cy - h * .46)]), rampe, 1.5, 0.08)
        t.poser(t.rect(cx - l * .24, cy - h * .52, cx + l * .24, cy - h * .42), "bois", 0.8)
        for d in (-.16, .1):
            t.aplat(t.tige((cx + l * d, cy - h * .34), (cx + l * d * 1.8, cy + h * .02), r=0.3), "lin_1")


def amphore(t, cx, haut, h, rampe="argile", bande="lin_3"):
    k = h / 24.0
    q = lambda x, y: (cx + x * k, haut + y * k)
    for s in (-1, 1):
        t.poser(t.tige(q(s * 2.6, 3), q(s * 6, 4.4), q(s * 5.4, 9), r=0.95 * k), rampe, 0.9 * k)
    t.poser(t.poly([q(-2.2, 2), q(2.2, 2), q(2.4, 6), q(6.2, 10), q(6.4, 14), q(3.4, 20.5), q(1.8, 24), q(-1.8, 24), q(-3.4, 20.5), q(-6.4, 14), q(-6.2, 10), q(-2.4, 6)]), rampe, 5 * k, matiere=martele)
    t.poser(t.poly([q(-3.4, 0), q(3.4, 0), q(2.6, 2.6), q(-2.6, 2.6)]), rampe, 1.2 * k, 0.1)
    for y in (10.6, 13.2):
        t.aplat(t.rect(*q(-6, y), *q(6, y + 0.7)) & t.disque(*q(0, 12), 6 * k, 8 * k), bande)
    for x in (-4, -1.4, 1.2, 3.8):
        t.aplat(t.disque(*q(x, 12.3), 0.5 * k), bande)


def roue(t, cx, cy, r):
    t.poser(t.disque(cx, cy, r) & ~t.disque(cx, cy, r * .68), "bois", r * .16, 0.08, matiere=fibres(20))
    for i in range(4):
        a = np.pi * i / 4 + 0.2
        d = (np.cos(a) * r * .72, np.sin(a) * r * .72)
        t.poser(t.tige((cx - d[0], cy - d[1]), (cx + d[0], cy + d[1]), r=r * .085), "bois_clair", 0.7, trait=0.5)
    t.poser(t.disque(cx, cy, r * .24), "bronze", r * .24)


def epi(t, a, b):
    """Un épi de blé, de la tige a à la pointe b."""
    (ax, ay), (bx, by) = a, b
    l = np.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / l, (by - ay) / l
    t.poser(t.tige(a, b, r=0.5), "grain", 0.5, -0.1)
    for i in range(4):
        for s in (-1, 1):
            d = l - 1 - i * 2.4
            x, y = ax + ux * d - uy * s * 1.4, ay + uy * d + ux * s * 1.4
            t.poser(t.disque(x, y, 1.8, 0.95, np.degrees(np.arctan2(uy, ux)) + s * 24), "grain", 0.9, 0.12, trait=0.35)


# ------------------------------------------------------------------ les blasons
def figure(t, nom, r):
    q = lambda x, y: (24 + x, 24 + y)
    pose = lambda m, ton=0.05: t.poser(m, r, 1.5, ton, trait=0.7)
    if nom == "soleil":
        for i in range(12):
            a = np.pi * i / 6
            l = 11.6 if i % 2 == 0 else 9.4
            pose(t.poly([q(np.cos(a - .19) * 6, np.sin(a - .19) * 6), q(np.cos(a) * l, np.sin(a) * l), q(np.cos(a + .19) * 6, np.sin(a + .19) * 6)]))
        t.poser(t.disque(24, 24, 5.4), r, 5, 0.08)
        t.aplat(t.disque(24, 24, 3.4) & ~t.disque(24, 24, 2.8), "bronze_2")
    elif nom == "croissant":
        pose(t.disque(24, 24, 10.6) & ~t.disque(28, 21.6, 8.8))
        pts = [q(4.4 + np.sin(i * np.pi / 5) * (3.8 if i % 2 == 0 else 1.6), -2.4 - np.cos(i * np.pi / 5) * (3.8 if i % 2 == 0 else 1.6)) for i in range(10)]
        pose(t.poly(pts))
    elif nom == "chevron":
        for d in (-6.5, 0, 6.5):
            pose(t.poly([q(-10, 4 + d), q(0, -4.4 + d), q(10, 4 + d), q(10, 7.4 + d), q(0, -1 + d), q(-10, 7.4 + d)]) & t.disque(24, 24, 12.4))
    elif nom == "taureau":
        for s in (-1, 1):
            pose(t.tige(q(s * 3, -4), q(s * 8, -4.6), q(s * 10, -8), q(s * 8.4, -11.4), r=1.9, r1=0.5), 0.12)
            pose(t.poly([q(s * 3.4, -2.6), q(s * 8.6, -1.6), q(s * 7, 1.2), q(s * 3.4, 0.6)]))
        pose(t.poly([q(-4.6, -5), q(4.6, -5), q(4.4, 1), q(3, 7), q(3.4, 10), q(-3.4, 10), q(-3, 7), q(-4.4, 1)]))
        for s in (-1, 1):
            t.aplat(t.disque(*q(s * 2.5, 0), 0.9), "lin_4")
            t.aplat(t.disque(*q(s * 1.5, 8.2), 0.6), "lin_2")
    elif nom == "vague":
        for d in (-7, 0, 7):
            pts = [q(x, d + np.sin(x * .72 + d) * 2.2 - 1.5) for x in np.arange(-13, 13.1, .5)]
            pose(t.poly(pts + [(x, y + 3.2) for x, y in reversed(pts)]) & t.disque(24, 24, 12.4))
    elif nom == "barres":
        for x in (-7.4, 0, 7.4):
            pose(t.rect(24 + x - 1.9, 10, 24 + x + 1.9, 38) & t.disque(24, 24, 12.4))
    elif nom == "etoile":
        pts = [q(np.sin(i * np.pi / 8) * (11.8 if i % 2 == 0 else 4.8), -np.cos(i * np.pi / 8) * (11.8 if i % 2 == 0 else 4.8)) for i in range(16)]
        pose(t.poly(pts))
        t.poser(t.disque(24, 24, 2.6), "garance", 2.4, trait=0.5)
    elif nom == "arbre":
        pose(t.poly([q(-1.3, 0), q(1.3, 0), q(1.6, 8), q(4, 10.6), q(-4, 10.6), q(-1.6, 8)]))
        for x, y, k in ((-5.4, -.6, 4), (5.4, -.6, 4), (0, -2, 4.6), (-3.2, -6, 4), (3.2, -6, 4)):
            t.poser(t.disque(*q(x, y), k), r, 3.4, 0.05, matiere=grains, trait=0.4)
    elif nom == "losange":
        pose(t.poly([q(0, -12), q(8.6, 0), q(0, 12), q(-8.6, 0)]) & ~t.poly([q(0, -7.4), q(5.4, 0), q(0, 7.4), q(-5.4, 0)]))
        pose(t.poly([q(0, -4.6), q(3.3, 0), q(0, 4.6), q(-3.3, 0)]))
    elif nom == "lance":
        for s in (-1, 1):
            pose(t.tige(q(-s * 7, 9.4), q(s * 4.6, -5), r=0.9))
            pose(t.poly([q(s * 8.6, -10.4), q(s * 7.4, -4.2), q(s * 3.8, -4), q(s * 3, -7.6)]), 0.12)


BLASONS = [("garance", "soleil", "grain"), ("guede", "croissant", "lin"), ("vert", "chevron", "grain"), ("lin", "taureau", "bois"),
           ("patine", "vague", "lin"), ("sable", "barres", "garance"), ("nuit", "etoile", "lin"), ("bois_clair", "arbre", "vert"),
           ("guede", "losange", "grain"), ("gris", "lance", "nuit")]


def blason(i):
    champ, nom, r = BLASONS[i]

    def dessin(t):
        t.poser(t.disque(24, 24, 22.6), "bronze", 3.4, matiere=martele)
        t.poser(t.disque(24, 24, 19.2) & ~t.disque(24, 24, 18), "bronze", 0.6, -0.25, trait=0)
        t.poser(t.disque(24, 24, 17.4), champ, 16, -0.02, matiere=toile, trait=0.9, relief=0.5)
        for k in range(16):
            a = np.pi * (k + .5) / 8
            t.poser(t.disque(24 + np.cos(a) * 20.4, 24 + np.sin(a) * 20.4, 1.15), "bronze", 1.1, 0.2, trait=0.45)
        for k in range(40):                                  # couture du cuir
            a = np.pi * k / 20
            t.aplat(t.tige((24 + np.cos(a) * 15.6, 24 + np.sin(a) * 15.6), (24 + np.cos(a + .07) * 15.6, 24 + np.sin(a + .07) * 15.6), r=0.32), "bronze_5" if champ != "lin" else "lin_1")
        figure(t, nom, r)
    return dessin


# ------------------------------------------------------------------ l'humeur : le visage de leur chef
def humeur(h):
    """De 0 (hostile) à 4 (ami fidèle) : sourcils, yeux et bouche changent, et le fond va du rouge au vert."""
    fond = ["rouge", "garance", "sable", "vert", "vert"][h]

    def dessin(t):
        t.poser(t.disque(24, 24, 22.6), "bronze", 2.6, matiere=martele)
        t.poser(t.disque(24, 24, 19), fond, 14, [0, .08, 0, -.04, .16][h], trait=0.9, relief=0.5)
        dedans = t.disque(24, 24, 19)
        t.poser(t.poly([(8, 48), (12, 38), (20, 35), (28, 35), (36, 38), (40, 48)]) & dedans, "guede", 3, matiere=toile)
        t.poser(t.disque(24, 22, 12.6, 13.6) & dedans, "nuit", 5, 0.12, matiere=fibres(90))          # cheveux
        t.poser(t.poly([(14.4, 18), (17, 13.4), (24, 12), (31, 13.4), (33.6, 18), (33.4, 27), (30, 34), (24, 37), (18, 34), (14.6, 27)]), "peau", 7, 0.03, trait=0.6)
        barbe = t.poly([(14.6, 25), (17.4, 27.6), (30.6, 27.6), (33.4, 25), (32.4, 33), (28, 39), (24, 40.6), (20, 39), (15.6, 33)])
        t.poser(barbe, "nuit", 3, 0.16, matiere=fibres(90), trait=0.5)
        t.poser(t.poly([(23, 20), (25, 20), (26.6, 26.4), (21.4, 26.4)]), "peau", 1.6, 0.12, trait=0.45)
        t.poser(t.poly([(13.4, 16.6), (24, 13.4), (34.6, 16.6), (34.2, 13.6), (24, 10), (13.8, 13.6)]), "bronze", 1.4, 0.08)     # bandeau
        t.poser(t.disque(24, 11.8, 1.7), "garance", 1.6, 0.1, trait=0.4)
        for s in (-1, 1):
            ex = 24 + s * 5
            if h == 4:                                          # yeux rieurs
                t.aplat(t.disque(ex, 22.2, 2.5, 2) & ~t.disque(ex, 23.5, 2.5, 2), "nuit_1")
            else:
                t.aplat(t.disque(ex, 21.8, 2.3, 1.15 if h == 0 else 1.6), "lin_4")
                t.aplat(t.disque(ex, 21.9, 1.05), "nuit_1")
            pente = [2.6, 1.5, 0, -.5, -.7][h]
            haut = [18.4, 18, 17.9, 17.4, 17][h]
            t.aplat(t.tige((ex - s * 2.7, haut + pente * .5), (ex + s * 2.9, haut - pente * .5), r=0.85), "nuit_1")
        if h == 0:                                               # dents serrées
            t.aplat(t.poly([(19, 33.4), (24, 30.6), (29, 33.4), (28, 34.8), (20, 34.8)]), "lin_4")
            for x in (21.4, 24, 26.6):
                t.aplat(t.rect(x - .3, 30.6, x + .3, 34.8), "nuit_1")
        else:
            c = [0, -1.7, 0, 2, 3][h]
            arc = [(24 + x, 32 + c * (1 - (x / 5.0) ** 2) - c * .5) for x in np.arange(-5, 5.1, 1)]
            if h == 4:
                t.aplat(t.poly([(19, 30.4), (29, 30.4), (27.4, 34), (24, 35.2), (20.6, 34)]), "garance_1")
                t.aplat(t.poly([(19.6, 30.4), (28.4, 30.4), (27.6, 32), (20.4, 32)]), "lin_4")
            else:
                t.aplat(t.tige(*arc, r=0.85), "peau_5")
    return dessin


# ------------------------------------------------------------------ les gestes
def guerre(t):
    lance(t, (5, 45), (42, 4))
    lance(t, (43, 45), (6, 4))
    ecu(t, 24, 29, 13.4)


def guerrier(t, cx, y, k=1.0, champ="garance"):
    """Un homme en armes, de face, le bouclier au bras."""
    q = lambda x, d: (cx + x * k, y + d * k)
    lance(t, q(9, 34), q(9, -8))
    t.poser(t.poly([q(-7.4, 14), q(-3, 11.6), q(3, 11.6), q(7.4, 14), q(8, 34), q(-8, 34)]), "lin", 4 * k, -.05, matiere=toile)
    t.poser(t.disque(*q(0, 7), 4.7 * k, 5.4 * k), "peau", 4 * k)
    for s in (-1, 1):
        t.aplat(t.disque(*q(s * 1.9, 7.4), 0.75 * k), "nuit_1")
    t.poser(t.poly([q(-5.8, 7.4), q(-5.8, 2.4), q(-3, -.8), q(3, -.8), q(5.8, 2.4), q(5.8, 7.4), q(4.4, 10.6), q(3.4, 5.6), q(.8, 5.2), q(.7, 8), q(-.7, 8), q(-.8, 5.2), q(-3.4, 5.6), q(-4.4, 10.6)]), "bronze", 2.6 * k, 0.05, matiere=martele)
    t.poser(t.poly([q(-1.6, -.4), q(-2.4, -5), q(0, -6.4), q(2.4, -5), q(1.6, -.4)]), "garance", 1.6 * k, 0.06, matiere=fibres(90))
    ecu(t, *q(-3.4, 23), 8 * k, champ)


def attaque(t):
    guerrier(t, 10.5, 9, .82, "guede")
    guerrier(t, 35, 9, .82, "guede")
    guerrier(t, 23.5, 13, 1.0)


def soldat(t):
    lance(t, (40, 46), (40, 3))
    t.poser(t.poly([(3, 47), (5, 38), (15, 33.6), (27, 33.6), (36, 38), (38, 47)]), "garance", 5, matiere=toile)
    t.poser(t.poly([(12, 34), (30, 34), (28, 40), (21, 43), (14, 40)]), "bronze", 2.4, matiere=martele)
    t.poser(t.disque(21, 25, 9.6, 11.6), "peau", 7)
    for s in (-1, 1):
        t.aplat(t.disque(21 + s * 4, 25.6, 1.9, 1.3), "lin_4")
        t.aplat(t.disque(21 + s * 4, 25.7, 1), "nuit_1")
    t.aplat(t.tige((18.4, 32.6), (23.6, 32.6), r=0.55), "peau_2")
    t.poser(t.poly([(9.4, 27), (9.4, 17), (13.6, 10), (21, 7.6), (28.4, 10), (32.6, 17), (32.6, 27), (30, 35), (26.8, 33), (27.6, 23), (22.6, 21.6), (22.2, 29), (19.8, 29), (19.4, 21.6), (14.4, 23), (15.2, 33), (12, 35)]), "bronze", 4.4, 0.04, matiere=martele)
    t.poser(t.tige((11, 19.4), (21, 16.6), (31, 19.4), r=0.75), "bronze", 0.7, 0.24, trait=0.4)
    t.poser(t.poly([(12, 9.6), (13, 4), (19, 1.2), (27, 2), (32, 7), (33, 14), (28.6, 10.4), (21, 7.6), (15, 9)]), "garance", 3, 0.06, matiere=fibres(70))


def main_serree(t, s):
    """Un avant-bras et sa main, venus du côté s."""
    q = lambda x, y: (24 - s * (24 - x), y)
    t.poser(t.poly([q(-1, 31), q(9, 25), q(13, 33), q(1, 42)]), "garance" if s > 0 else "guede", 3.6, matiere=toile)
    t.poser(t.poly([q(8, 25.4), q(16, 21.6), q(20, 29.4), q(12, 33.6)]), "peau", 4)
    t.poser(t.poly([q(9.4, 24), q(12, 22.8), q(16.2, 31.4), q(13.4, 33)]), "bronze", 1.6, 0.1)


def alliance(t):
    main_serree(t, 1)
    main_serree(t, -1)
    t.poser(t.poly([(16, 21.4), (24, 17.4), (33, 20.4), (34, 27), (28, 33.4), (19, 32.6), (15, 27)]), "peau", 5.4)
    for i in range(4):                                         # doigts refermés
        x = 18.6 + i * 3.7
        t.poser(t.tige((x + 3.2, 21.6 + i * .5), (x + .4, 30.4 + i * .3), r=1.9, r1=1.7), "peau", 1.8, 0.06, trait=0.6)
    t.poser(t.tige((30.4, 22), (22, 18), r=2.1, r1=1.7), "peau", 1.9, 0.12, trait=0.6)
    for i in range(5):                                         # nœud de lin et feuilles au-dessus : la paix jurée
        a = np.radians(-150 + i * 30)
        t.poser(t.disque(24 + np.cos(a) * 10, 13.4 + np.sin(a) * 7.4, 3.6, 1.6, np.degrees(a)), "vert", 1.4, 0.1)
    t.poser(t.disque(24, 12.6, 2.6), "bronze", 2.4, 0.1)


def cadeau(t):
    """Un coffre ouvert, plein de présents."""
    t.poser(t.poly([(6, 25), (9, 12), (39, 12), (42, 25)]), "bois", 3, -.12, matiere=fibres(0))
    t.poser(t.rect(9, 16, 39, 27), "nuit", 2)
    amphore(t, 14.5, 7, 22)
    t.poser(t.poly([(20, 27), (21, 17), (27, 14.6), (30.6, 17), (31, 27)]), "guede", 3, 0.1, matiere=toile)
    t.aplat(t.tige((21.4, 20.4), (30.4, 19.4), r=0.5), "bronze_5")
    t.poser(t.disque(35, 21, 5.2) & ~t.disque(35, 21, 2.7), "bronze", 1.4, 0.16)
    t.poser(t.poly([(4, 26), (44, 26), (42, 45), (6, 45)]), "bois", 2.6, 0.12, matiere=fibres(0))
    for y in (32.4, 38.8):
        t.aplat(t.rect(5.4, y, 42.6, y + .6), "terre_1")
    for x in (9, 36):
        t.poser(t.rect(x, 25.6, x + 3.6, 45.2), "bronze", 1.2, matiere=martele)
        for y in (28.6, 35.4, 42):
            t.aplat(t.disque(x + 1.8, y, .7), "bronze_5")
    t.poser(t.poly([(20, 25.6), (28, 25.6), (28, 32), (24, 35.4), (20, 32)]), "bronze", 1.8, 0.08)
    t.aplat(t.disque(24, 30, 1.1), "nuit_1")


def commerce(t):
    """La balance du marchand : du grain contre un lingot."""
    t.poser(t.poly([(13, 46), (15, 41.6), (33, 41.6), (35, 46)]), "bois", 1.8, 0.1, matiere=fibres(0))
    t.poser(t.poly([(22.6, 9), (25.4, 9), (26.6, 42), (21.4, 42)]), "bronze", 1.8)
    t.poser(t.disque(24, 27, 2.6, 1.6), "bronze", 1.6, 0.1)
    t.poser(t.tige((5, 12.6), (14, 10.4), (24, 11.6), (34, 10.4), (43, 12.6), r=1.3), "bronze", 1.3, 0.12)
    t.poser(t.disque(24, 7.6, 3.4), "bronze", 3, 0.1)
    for cx in (9.4, 38.6):
        for d in (-7.4, 0, 7.4):
            t.aplat(t.tige((cx, 13), (cx + d, 28), r=0.42), "lin_3")
    for x, y in ((5.6, 27.4), (13, 27.4), (9.4, 25.4)):
        t.poser(t.disque(x, y, 4, 3), "grain", 2.6, 0.1, matiere=grains, trait=0.3)
    t.poser(t.poly([(32.4, 28), (34, 23), (43, 23), (45, 28)]), "argile", 1.8, 0.22, matiere=martele)
    for cx in (9.4, 38.6):
        t.poser(t.poly([(cx - 9, 28), (cx + 9, 28), (cx + 6, 33), (cx, 34.4), (cx - 6, 33)]), "bronze", 2.6, 0.04, matiere=martele)


def tribut(t):
    """Ce que doit un vaincu : un sac de grain ouvert et une jarre scellée."""
    amphore(t, 35.6, 9, 34)
    t.poser(t.disque(35.6, 9.6, 4.4, 2.4), "garance", 1.8, 0.08)
    t.poser(t.disque(16, 20, 11, 5.4), "grain", 4, 0.06, matiere=grains)
    for a, b in (((13, 20), (6, 3)), ((16, 19), (15, 2)), ((19, 20), (25, 4))):
        epi(t, a, b)
    t.poser(t.poly([(5.6, 21), (26.4, 21), (30.4, 32), (29, 43), (24, 46), (8, 46), (3, 43), (1.8, 32)]), "lin", 8, matiere=toile)
    t.poser(t.tige((5, 20.4), (10, 23), (16, 23.8), (22, 23), (27, 20.4), r=1.9), "lin", 1.8, 0.14)
    t.poser(t.disque(16, 35, 4.6), "garance", 2, trait=0.4)
    t.aplat(t.disque(16, 35, 2.4) & ~t.disque(16, 35, 1.5), "lin_4")


def paix(t):
    """Un rameau d'olivier noué d'un lien."""
    pts = [(7, 45), (13, 34), (22, 23), (33, 13), (43, 6)]
    t.poser(t.tige(*pts, r=1.5, r1=0.8), "bois", 1.3, 0.1)
    for x, y, a in ((13.6, 33, -110), (18, 27, 20), (20, 25, -105), (25, 20, 15), (27.4, 18, -100), (32, 13.6, 10), (35, 11, -95), (39.4, 8, 5), (10, 39, 25)):
        ca, sa = np.cos(np.radians(a)), np.sin(np.radians(a))
        cx, cy = x + ca * 7, y + sa * 7
        t.poser(t.poly([(x + ca * u - sa * w * 2.7 * np.sin(np.pi * u / 14), y + sa * u + ca * w * 2.7 * np.sin(np.pi * u / 14)) for w, us in ((1, np.linspace(0, 14, 12)), (-1, np.linspace(14, 0, 12))) for u in us]), "vert", 1.8, 0.12)
        t.aplat(t.tige((x + ca * 2, y + sa * 2), (x + ca * 12, y + sa * 12), r=0.3), "vegetation_5")
    for x, y in ((22.6, 30), (31, 21.4), (15.4, 23.6)):
        t.poser(t.disque(x, y, 2.5, 3), "vert", 2.4, -.22)
        t.aplat(t.disque(x - .8, y - 1, .6), "vegetation_5")
    t.poser(t.tige((7.4, 39.4), (12.6, 42.6), r=1.6), "garance", 1.4, 0.1)
    t.poser(t.tige((10, 42), (4, 46), r=1.1), "garance", 1)


def piller(t):
    """Le butin : un sac plein, une épée plantée, une coupe tombée."""
    t.poser(t.poly([(35, 3), (38.4, 9), (37.6, 34), (32.4, 34), (31.6, 9)]), "gris", 2.6, 0.14)
    t.aplat(t.tige((35, 8), (35, 32), r=0.4), "gris_5")
    sac(t, 18, 31, 32, 29, "sable")
    t.poser(t.tige((28.4, 35), (41.6, 35), r=1.5), "bronze", 1.4, 0.1)
    t.poser(t.tige((35, 36), (35, 43), r=1.6), "garance", 1.3)
    t.poser(t.disque(35, 44.4, 2.1), "bronze", 2, 0.1)
    t.poser(t.disque(14, 33, 4.4), "bronze", 2, 0.06, trait=0.5)
    t.poser(t.disque(14, 33, 2), "garance", 1.6, trait=0.4)


def soumettre(t):
    """Une porte de ville, notre étendard au-dessus."""
    t.poser(t.tige((24, 24), (24, 2), r=0.95), "bois_clair", 0.9)
    pts = [(25, 3), (31, 4.4), (37, 2.8), (43, 4.6), (40, 8.4), (43, 13), (37, 11.6), (31, 13.2), (25, 12)]
    t.poser(t.poly(pts), "garance", 2, 0.06, matiere=toile)
    t.poser(t.disque(32, 8.2, 2.2), "bronze", 1.8, 0.14, trait=0.4)
    t.poser(t.rect(13, 23, 35, 46), "argile", 1.6, matiere=briques)
    for x in (13.4, 20.6, 28):
        t.poser(t.rect(x, 19.6, x + 5, 24), "argile", 1, 0.12)
    for x in (2, 33):
        t.poser(t.rect(x, 19, x + 13, 46), "argile", 2, 0.06, matiere=briques)
        for d in (-.6, 4.8, 10.2):
            t.poser(t.rect(x + d, 14.6, x + d + 3.6, 20), "argile", 1, 0.18)
        t.aplat(t.rect(x + 5.6, 26, x + 7.4, 32), "nuit_1")
    t.poser(t.disque(24, 34.4, 6.6) | t.rect(17.4, 34.4, 30.6, 46), "argile", 1.2, 0.2)
    t.poser(t.disque(24, 35, 5) | t.rect(19, 35, 29, 46), "bois", 1, -.05, matiere=fibres(90))
    t.aplat(t.rect(23.7, 30, 24.3, 46), "nuit_1")
    for y in (36, 42):
        t.poser(t.rect(19, y, 29, y + 1.5), "bronze", 0.7, trait=0.3)


def milice(t):
    """Le peuple se lève : une fourche, une faucille et un gourdin."""
    t.poser(t.tige((12, 46), (17, 15), r=1.35), "bois_clair", 1.2, -.05)
    for a in (((17, 16), (11.6, 12.4), (11.6, 2.6)), ((17, 16), (17.8, 2)), ((17, 16), (23, 13.6), (24.4, 3.6))):
        t.poser(t.tige(*a, r=1.25, r1=0.7), "bois_clair", 1, 0.1)
    t.poser(t.tige((36.4, 46), (33.6, 24), (31.4, 6), r=1.7, r1=4.6), "bois", 3.4, 0.08, matiere=fibres(80))
    for x, y in ((29, 9), (34, 14), (30.6, 17)):
        t.poser(t.disque(x, y, 1.4), "bois", 1.2, -.2, trait=0.3)
    for x, y, m in ((13.4, 34, "guede"), (35, 34, "garance")):
        s = 1 if x < 24 else -1
        t.poser(t.poly([(x - 6.4, 47), (x - 5, 38), (x + 5, 38), (x + 6.4, 47)]), m, 3, matiere=toile)
        t.poser(t.disque(x + s * .4, 33.4, 5.4, 5), "peau", 4)
        for i in range(4):
            t.poser(t.tige((x - 3.6, 29.8 + i * 2.5), (x + 3.4, 29.4 + i * 2.5), r=1.25), "peau", 1.2, 0.08, trait=0.45)


def caravane(t):
    """Un char à deux roues, chargé, sur la route."""
    t.poser(t.poly([(0, 42), (48, 39), (48, 46), (0, 47)]), "sable", 2, matiere=grains)
    t.poser(t.tige((34, 31), (47, 27), r=1.2), "bois_clair", 1.1)
    amphore(t, 10.4, 6, 25)
    sac(t, 21.5, 19, 15, 16, "lin")
    t.poser(t.poly([(27, 26), (28, 15), (39, 13.6), (40, 26)]), "guede", 3, 0.08, matiere=toile)
    for y in (17.6, 21.4):
        t.aplat(t.tige((28, y), (39.4, y - 1), r=0.5), "bronze_5")
    t.poser(t.poly([(2.6, 24.6), (43, 24.6), (40, 34.6), (6, 34.6)]), "bois", 1.8, 0.12, matiere=fibres(0))
    t.aplat(t.rect(4.6, 29.3, 41.6, 29.9), "terre_1")
    for x in (3.4, 14, 29.4, 39):
        t.poser(t.rect(x, 22.6, x + 2.2, 35.4), "bois_clair", 0.9, trait=0.5)
    roue(t, 13, 36, 8.6)
    roue(t, 33, 36, 8.6)


def pont_manque(t):
    """Deux rives, l'eau, et le tablier rompu entre les deux."""
    eau = lambda x, y: np.where(np.mod(y + np.sin(x * .5) * 1.1, 4.6) < 1, 0.3, 0) + (F.bruit(x, y, 4, 2) - .5) * .2
    t.poser(t.rect(1.4, 26, 46.6, 46), "eau", 1.6, -.08, matiere=eau)
    for s in (0, 1):
        q = lambda x, y: (48 - x if s else x, y)
        t.poser(t.poly([q(1, 20), q(12, 20), q(15, 25), q(13.6, 33), q(16, 46), q(1, 46)]), "bois", 3, 0.04, matiere=grains)
        t.poser(t.poly([q(1, 17), q(11, 17), q(15, 20.4), q(14, 24.6), q(9, 23), q(5, 25), q(1, 23)]), "vert", 2.4, 0.06, matiere=grains)
        t.poser(t.tige(q(12.4, 40), q(12.4, 8), r=1.6), "bois", 1.4, 0.1, matiere=fibres(90))
        for i in range(2 if s else 3):
            x = 9.4 + i * 4
            t.poser(t.poly([q(x, 16 + i * .8), q(x + 3.4, 16.4 + i), q(x + 3.4, 20 + i), q(x, 19.6 + i * .8)]), "bois_clair", 0.9, 0.1, trait=0.6)
        fin = q(19 if s else 21, 15.4)
        t.poser(t.tige(q(2, 10), q(12.4, 9.4), q(17, 11.6), fin, r=0.75), "lin", 0.7, trait=0.4)
    t.poser(t.poly([(21, 34), (29, 31.4), (30, 34.4), (22, 37)]), "bois_clair", 1, 0.02)
    for x, y in ((24, 6), (24, 11.4)):
        pass
    t.poser(t.poly([(22.4, 2), (26.6, 2), (25.8, 12), (23.2, 12)]), "rouge", 1.6, 0.2)
    t.poser(t.disque(24, 15.4, 1.9), "rouge", 1.6, 0.2)


def fleche(t, y, d, rampe):
    q = lambda x, h: (24 + d * (x - 24), y + h)
    t.poser(t.poly([q(4, -3.4), q(29, -3.4), q(29, -8.4), q(45, 0), q(29, 8.4), q(29, 3.4), q(4, 3.4), q(8, 0)]), rampe, 2.6, 0.08, matiere=martele)
    t.aplat(t.tige(q(11, 0), q(37, 0), r=0.5), "bronze_5" if rampe != "grain" else "bronze_2")
    for x in (13, 18, 23):
        t.aplat(t.disque(*q(x, 0), 1.2), "bronze_5" if rampe != "grain" else "bronze_2")


def troc(t):
    fleche(t, 14.4, 1, "vert")
    fleche(t, 33.6, -1, "grain")


def hutte(t, cx, sol, k, toit="grain"):
    q = lambda x, y: (cx + x * k, sol + y * k)
    t.poser(t.poly([q(-10, -13), q(10, -13), q(9.4, 0), q(-9.4, 0)]), "argile", 4, 0.1, matiere=grains)
    t.poser(t.poly([q(-3.4, 0), q(-3.4, -8), q(0, -10.6), q(3.4, -8), q(3.4, 0)]), "nuit", 1)
    t.poser(t.poly([q(-14, -10.4), q(-7, -20), q(0, -27), q(7, -20), q(14, -10.4), q(7, -12.4), q(0, -11.4), q(-7, -12.4)]), toit, 6 * k, 0.02, matiere=chaume)
    t.poser(t.disque(*q(0, -26), 2 * k), "bois", 1.4)


def voisins(t):
    t.poser(t.poly([(4, 40), (20, 36), (44, 41), (47, 46), (1, 46)]), "vert", 2, matiere=grains)
    t.poser(t.poly([(12, 34), (18, 34), (30, 42), (38, 41), (38, 45), (24, 46)]), "sable", 1, 0.1, trait=0.3)
    hutte(t, 15, 34, .98)
    hutte(t, 34.4, 42, .92, "garance")


def signe(sens):
    """Petite marque sur une marchandise : ils la cherchent (elle vaut plus), ou ils en ont déjà."""
    def dessin(t):
        t.poser(t.disque(24, 24, 22), "bronze", 4)
        t.poser(t.disque(24, 24, 16.4), "vert" if sens > 0 else "garance", 8, -.12, trait=1.4, relief=.5)
        y = lambda v: 24 - sens * (24 - v)
        t.aplat(t.poly([(24, y(11)), (35, y(23)), (28, y(23)), (28, y(36)), (20, y(36)), (20, y(23)), (13, y(23))]), "lin_4")
    return dessin


# ------------------------------------------------------------------ les dangers de la cité
def maison(t, cx, sol, k, mur="argile", toit="grain"):
    """Une maison à toit de chaume, porte et fenêtre."""
    q = lambda x, y: (cx + x * k, sol + y * k)
    t.poser(t.poly([q(-11, -15), q(11, -15), q(11, 0), q(-11, 0)]), mur, 2, 0.12, matiere=grains)
    for x in (-10, 10):
        t.poser(t.tige(q(x, -15), q(x, 0), r=1.1 * k), "bois", 1, trait=0.4)
    t.poser(t.poly([q(-4, 0), q(-4, -9), q(3, -9), q(3, 0)]), "nuit", 1)
    t.poser(t.poly([q(5, -10), q(8.6, -10), q(8.6, -6), q(5, -6)]), "nuit", 0.8, trait=0.5)
    t.poser(t.poly([q(-15, -13), q(-6, -26), q(6, -26), q(15, -13)]), toit, 4 * k, 0.04, matiere=chaume)
    t.poser(t.tige(q(-6, -26), q(6, -26), r=1.3 * k), "bois", 1.2, 0.1)


def vague(t, y, phase, ton, haut=2.6):
    pts = [(x, y - haut * (0.5 + 0.5 * np.sin(x * .42 + phase)) ** 2) for x in np.arange(1, 47.1, .5)]
    t.poser(t.poly([*pts, (47, 47), (1, 47)]), "eau", 3, ton, trait=0.7)
    for i in range(2, len(pts) - 2):                         # l'écume sur les crêtes
        if pts[i][1] < y - haut * .55:
            t.aplat(t.disque(pts[i][0], pts[i][1] + .7, .75), "ciel_4")


def crue(t):
    maison(t, 25, 37, 1.12)
    t.poser(t.tige((3, 27), (9, 24), r=1.5), "bois", 1.3)
    vague(t, 31, 0.4, 0.06, 4)
    t.poser(t.poly([(6, 36), (17, 33.4), (18, 36), (7, 38.8)]), "bois_clair", 1.2)
    vague(t, 38, 2.4, -.06, 3.2)
    vague(t, 43.6, 4.3, -.18, 2.4)


def flamme(t, cx, sol, l, h, rampe="feu", ton=0.0):
    q = lambda x, y: (cx + x * l, sol - y * h)
    t.poser(t.poly([q(-.5, .12), q(-.46, .4), q(-.3, .56), q(-.24, .42), q(-.12, .8), q(.06, 1), q(.06, .72), q(.2, .6), q(.28, .78), q(.44, .46), q(.5, .16), q(.3, 0), q(-.3, 0)]), rampe, l * .22, ton, trait=0)


def incendie(t):
    for x, y, r in ((12, 8, 5), (20, 5, 4.4), (33, 7, 5.4), (39, 12, 4)):
        t.poser(t.disque(x, y, r), "gris", 4, -.16, matiere=grains, trait=0.3)
    maison(t, 24, 45, 1.15, "bois", "bois")
    flamme(t, 24, 33, 38, 30, ton=-.3)
    flamme(t, 24, 32, 27, 22, ton=.02)
    flamme(t, 24.6, 31, 15, 14, ton=.36)
    t.poser(t.tige((9, 32), (39, 32), r=1.3), "nuit", 1.2, trait=0)
    flamme(t, 23.6, 45, 8, 10, ton=.1)
    flamme(t, 23.8, 45, 4, 6, ton=.4)
    flamme(t, 41, 46, 9, 14, ton=-.05)
    flamme(t, 41, 46, 5, 8, ton=.36)


def maladie(t):
    """Un malade au lit, un linge sur le front, un bol de tisane près de lui."""
    t.poser(t.rect(2, 13, 6, 44), "bois", 1.6, 0.1, matiere=fibres(90))
    t.poser(t.rect(42, 25, 46, 44), "bois", 1.6, 0.1, matiere=fibres(90))
    t.poser(t.rect(4, 33, 44, 40), "bois", 1.6, matiere=fibres(0))
    t.poser(t.poly([(6, 25), (9, 20), (20, 20), (23, 27), (22, 34), (6, 34)]), "lin", 4, 0.06, matiere=toile)
    t.poser(t.disque(14.6, 23, 7.6, 8), "nuit", 4, 0.12, matiere=fibres(60))
    t.poser(t.disque(15.6, 24, 6.4, 7), "peau", 5, 0.06)
    t.poser(t.poly([(8.4, 20.6), (11, 16), (19, 15.6), (22.4, 20), (15.4, 21.8)]), "neige", 2, 0.06)
    for x in (13.2, 18.6):
        t.aplat(t.tige((x - 1.3, 24.2), (x + 1.3, 24.2), r=.55), "nuit_1")
        t.aplat(t.disque(x - .2, 26.6, 1.3, .8), "fruit_2")
    t.aplat(t.tige((14.4, 29), (16, 28.2), (17.6, 29), r=.5), "garance_1")
    t.poser(t.poly([(16, 33), (20, 28.6), (30, 25), (41, 28.4), (43, 32), (43, 37.6), (15, 37.6)]), "vert", 5, matiere=toile)
    for x in (25, 32, 39):
        t.aplat(t.tige((x, 27.4), (x + 1.6, 37), r=.4), "vegetation_5")
    for x in (28, 34, 40):                                       # la fièvre
        t.poser(t.tige((x, 19), (x + 2, 15), (x, 11), (x + 2, 7), r=1.05), "garance", 1, 0.18)


def hiver(t):
    neige = [(0, 41), (10, 38.4), (24, 40), (38, 38), (48, 41), (48, 47), (0, 47)]
    maison(t, 24, 42, 1.12, "bois_clair", "bois")
    t.poser(t.poly([(5.6, 28.6), (15, 13), (18, 11), (31, 11), (34, 14), (42.4, 28.6), (38, 27), (35, 30.4), (31, 26.4), (26, 30), (21, 26.6), (16, 30.6), (11, 27)]), "neige", 4, 0.12)
    for x, h in ((13, 4), (21, 3), (28, 4.6), (37, 3.4)):           # glaçons
        t.poser(t.poly([(x - 1.2, 28.6), (x + 1.2, 28.6), (x, 29.6 + h)]), "neige", 1, 0.1, trait=0.3)
    t.poser(t.poly(neige), "neige", 3, 0.12)
    for x, y, r in ((7, 9, 4), (40, 6.4, 3.6), (43.4, 19, 2.8), (4.6, 23, 2.6), (24, 5, 2.8)):
        for i in range(3):
            a = np.pi * i / 3
            t.poser(t.tige((x - np.cos(a) * r, y - np.sin(a) * r), (x + np.cos(a) * r, y + np.sin(a) * r), r=.62), "neige", .6, 0.3, trait=0)


def digue(t):
    """Un talus de terre et de pierres qui retient l'eau."""
    vague(t, 20, 1.0, 0.04, 3.4)
    vague(t, 28, 3.0, -.08, 3)
    t.poser(t.poly([(12, 46), (24, 17), (33, 17), (47, 42), (47, 46)]), "bois", 5, 0.06, matiere=grains)
    for x, y, rx, ry in ((18, 40, 5.4, 4.4), (22, 30.6, 4.8, 4.2), (27.6, 21.6, 5.4, 4.2), (28.6, 38.6, 6, 4.8), (31.4, 29.6, 5, 4.4), (39.4, 40, 5.6, 4.6)):
        t.poser(t.disque(x, y, rx, ry), "gris", 3.4, 0.08, matiere=martele)


def seau(t, cx, cy, k=1.0):
    q = lambda x, y: (cx + x * k, cy + y * k)
    t.poser(t.tige(q(-9, -8), q(-7, -16), q(0, -19), q(7, -16), q(9, -8), r=1.0 * k), "lin", .9)
    t.poser(t.poly([q(-10.4, -8), q(10.4, -8), q(8, 13), q(-8, 13)]), "bois_clair", 4 * k, matiere=fibres(90))
    for x in (-5, 0, 5):
        t.aplat(t.tige(q(x * 1.1, -6), q(x * .85, 13), r=.35), "terre_1")
    for y, w in ((-3, 10), (7.4, 9)):
        t.poser(t.rect(*q(-w, y), *q(w, y + 2.4)), "bronze", 1, trait=0.4)
    t.poser(t.disque(*q(0, -8), 10.4 * k, 3.4 * k), "eau", 2, 0.12)


def chaine(t):
    seau(t, 15, 31)
    seau(t, 35, 34, .84)
    for x, y in ((8, 11), (14, 5.6), (21, 9.4), (28, 5), (33, 12)):
        t.poser(t.poly([(x, y - 3.6), (x + 2.2, y + .6), (x, y + 2.8), (x - 2.2, y + .6)]), "eau", 1.8, 0.16)


def quarantaine(t):
    """Une porte barrée de deux planches."""
    t.poser(t.disque(24, 17, 15) | t.rect(9, 17, 39, 46), "argile", 2, 0.12, matiere=briques)
    t.poser(t.disque(24, 19, 10.6) | t.rect(13.4, 19, 34.6, 46), "bois", 2, matiere=fibres(90))
    for x in (18.6, 24, 29.4):
        t.aplat(t.rect(x, 10, x + .6, 46), "brun_2")
    t.poser(t.tige((8, 21), (40, 38), r=2.7), "bois_clair", 2, 0.06, matiere=fibres(28))
    t.poser(t.tige((40, 21), (8, 38), r=2.7), "bois_clair", 2, 0.06, matiere=fibres(-28))
    for x, y in ((11, 22.6), (37, 36.4), (37, 22.6), (11, 36.4), (24, 29.5)):
        t.poser(t.disque(x, y, 1.3), "gris", 1, 0.2, trait=0.3)


def soins(t):
    """Un bol de tisane fumante et ses herbes."""
    for x in (17, 24, 31):
        t.poser(t.tige((x, 20), (x + 2, 15.6), (x - .6, 11), (x + 1.6, 6), r=1.15, r1=.6), "neige", .8, 0.1, trait=0.2)
    for x, y, a in ((37, 22, -60), (41, 25, -30), (34.6, 18, -80), (42, 30, 5)):
        t.poser(t.disque(x, y, 5.4, 2.1, a), "vert", 1.8, 0.12)
    t.poser(t.poly([(5, 25), (41, 25), (38, 35), (31, 41.6), (31, 45), (15, 45), (15, 41.6), (8, 35)]), "argile", 8, 0.02, matiere=martele)
    t.poser(t.disque(23, 25, 18, 5), "argile", 1.6, 0.14)
    t.poser(t.disque(23, 25.2, 15.4, 3.6), "vert", 1.6, -.08)
    for x in range(9, 38, 5):
        t.aplat(t.poly([(x, 34.4), (x + 2.2, 32), (x + 4.4, 34.4), (x + 2.2, 36.6)]) & ~t.poly([(x + 1.2, 34.4), (x + 2.2, 33.2), (x + 3.3, 34.4), (x + 2.2, 35.4)]), "lin_3")


def rations(t):
    """Un pain entamé et sa part comptée."""
    t.poser(t.disque(24, 40, 22, 6), "bois", 2, 0.08, matiere=fibres(0))
    part = t.poly([(22, 26), (52, 16), (52, 40)])
    t.poser(t.disque(21, 27, 18, 13.4) & ~part, "argile", 8, 0.16)
    mie = t.poly([(22, 26), (37.4, 20.8), (38.6, 25), (25, 29.4)])
    t.poser(mie & t.disque(21, 27, 18, 13.4), "sable", 1, 0.3, trait=0.4)
    for x, h in ((9.6, 6), (16, 8.4), (22.6, 8.6)):                   # la croûte fendue
        t.aplat(t.tige((x - 2, 24 + h * .6), (x + 3, 24 - h), r=.8), "peau_2")
        t.aplat(t.tige((x - 1.2, 24 + h * .6), (x + 3.8, 24 - h), r=.5), "sable_3")
    t.poser(t.poly([(29, 38), (44, 30.6), (47, 35), (45, 40.6), (33, 43)]), "argile", 3, 0.14)
    t.poser(t.poly([(29, 38), (44, 30.6), (45, 34.4), (32, 41)]), "sable", 1.2, 0.3, trait=0.4)
    epi(t, (30, 17), (43, 3))


def abattre(t):
    """La cabane qu'on jette à bas : la hache entre dans ses murs, des éclats volent."""
    maison(t, 17, 46, 1.02)
    t.poser(t.poly([(12, 21), (18, 27), (15, 31), (21, 38), (17, 39), (11, 32), (14, 28)]), "nuit", 1, trait=0.3)
    t.poser(t.tige((24, 27), (45, 43), r=1.7), "bois_clair", 1.4, 0.1, matiere=fibres(38))
    t.poser(t.poly([(20, 25), (27, 17), (36, 14), (33, 23), (34, 30), (28, 33), (24, 32)]), "gris", 3.4, 0.18, matiere=martele)
    for x, y, c in ((40, 10, "bois_clair"), (44, 18, "grain"), (31, 6, "grain"), (41, 26, "bois_clair")):
        t.poser(t.poly([(x - 2, y + 1), (x + 1, y - 2), (x + 2, y), (x - 1, y + 2)]), c, 1)


# ------------------------------------------------------------------ l'habillage : socles, cartouches, jauge
# bord sombre, métal, métal clair, fond clair, son grain, son ombre, couture ; un par habillage de l'âge
AGES = {
    "bronze": ("bronze_1", "bronze_3", "bronze_5", "lin_4", "lin_3", "lin_2", "guede_3"),
    "fer": ("nuit_1", "gris_3", "gris_5", "lin_4", "lin_3", "lin_2", "garance_2"),
    "classique": ("peau_2", "roux_4", "peau_5", "ciel_4", "lin_4", "lin_2", "peau_4"),
    "medieval": ("brun_1", "bronze_2", "bronze_4", "lin_4", "sable_3", "lin_2", "garance_2"),
    "industriel": ("brun_1", "bronze_3", "bronze_5", "lin_4", "lin_3", "lin_2", "guede_3"),
}


def _plaque(l, h, tons, choisi=False, couture=True):
    """Une plaque claire dans un cadre à filets, coins rabattus et rivetés ; neuf morceaux, coin de 12 pixels."""
    bord, metal, clair, fond, grain, ombre, fil = tons
    if choisi:
        bord, metal, clair, fond, grain, ombre = "ocre_rouge_1", "bronze_4", "bronze_5", "bronze_5", "sable_3", "bronze_4"
    a = np.zeros((h, l, 4), np.uint8)
    rng = np.random.default_rng(l * h)
    for y in range(h):
        for x in range(l):
            cx, cy = min(x, l - 1 - x), min(y, h - 1 - y)
            d = min(cx, cy)
            if cx + cy < 4:
                continue
            haut = y < h - 1 - y if cy < cx else x < l - 1 - x
            coin = cx + cy
            if d == 0 or coin == 4:
                c = bord
            elif d < 3 or coin < 7:
                c = clair if (d == 1 and haut) else metal if not (d == 2 and haut) else metal
                if d == 2 and not haut:
                    c = bord
            elif d == 3:
                c = bord if haut else ombre
            elif d == 4:
                c = ombre if haut else grain
            else:
                c = fond
                if couture and d == 6 and (x + y) % 4 < 2:
                    c = fil
                elif rng.random() < 0.07:
                    c = grain
            if 3 <= cx <= 5 and 3 <= cy <= 5:                       # rivet au coin
                c = clair if (cx + cy <= 8 and not (cx == 5 and cy == 5)) else bord
            a[y, x] = [*F.P[c].astype(int), 255]
    return Image.fromarray(a, "RGBA")


def jauge():
    """La glissière de l'humeur, du rouge au vert : tons fondus par une trame, bord de bronze, cinq crans."""
    l, h = 148, 20
    a = np.zeros((h, l, 4), np.uint8)
    tons = ["ocre_rouge_1", "ocre_rouge_2", "garance_2", "roux_4", "sable_1", "sable_2", "sable_1", "vegetation_4", "vegetation_3", "vegetation_3", "vegetation_2"]
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    for y in range(4, 16):
        for x in range(l):
            cx = min(x, l - 1 - x)
            d = min(cx, y - 4, 15 - y)
            if cx + min(y - 4, 15 - y) < 2:
                continue
            if d == 0:
                c = "bronze_1"
            elif d == 1:
                c = "bronze_5" if y < 10 else "bronze_3"
            elif d == 2 and y < 10:
                c = "nuit_1"
            else:
                f = (x - 3) / (l - 7) * (len(tons) - 1)
                i = min(int(f + trame[y % 4, x % 4]), len(tons) - 1)
                c = tons[max(i, 0)]
                if y == 7 and (x * 7) % 5 < 3:
                    c = {"ocre_rouge_1": "ocre_rouge_2", "ocre_rouge_2": "ocre_rouge_3", "garance_2": "fruit_2", "roux_4": "roux_5", "sable_1": "sable_2",
                         "sable_2": "sable_3", "vegetation_4": "vegetation_5", "vegetation_3": "vegetation_4", "vegetation_2": "vegetation_3"}[c]
            a[y, x] = [*F.P[c].astype(int), 255]
    for k in range(1, 5):                                          # crans entre les cinq humeurs
        x = round(l * k / 5)
        for y in range(6, 14):
            a[y, x] = [*F.P["bronze_1"].astype(int), 255]
            a[y, x + 1] = [*F.P["bronze_4"].astype(int), 255]
    return Image.fromarray(a, "RGBA")


def curseur(t):
    t.poser(t.poly([(14, 5), (34, 5), (34, 28), (24, 44), (14, 28)]), "bronze", 5, 0.1, matiere=martele)
    t.poser(t.disque(24, 17, 6), "garance", 5, 0.1, trait=1.4)


ICONES = {"guerre": guerre, "alliance": alliance, "cadeau": cadeau, "commerce": commerce, "tribut": tribut, "paix": paix, "piller": piller,
          "soumettre": soumettre, "milice": milice, "caravane": caravane, "pont_manque": pont_manque, "troc": troc}


def ecrire(rel, img):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS[rel] = img


def dessins():
    """Chaque image : son nom, son dessin, son côté en pixels fins."""
    d = [("blason_%d" % i, blason(i), 80) for i in range(len(BLASONS))]
    d += [("blason_%d_petit" % i, blason(i), 56) for i in range(len(BLASONS))]
    d += [("humeur_%d" % h, humeur(h), 48) for h in range(5)]
    d += [(nom, f, 48) for nom, f in ICONES.items()]
    d += [(nom + "_petit", f, 32) for nom, f in ICONES.items()]
    d += [("../perils/" + n, f, 80) for n, f in (("crue", crue), ("incendie", incendie), ("maladie", maladie), ("hiver", hiver))]
    d += [("../perils/" + n + "_petit", f, 32) for n, f in (("crue", crue), ("maladie", maladie))]
    d += [("../perils/" + n, f, 48) for n, f in (("digue", digue), ("chaine", chaine), ("quarantaine", quarantaine), ("soins", soins), ("rations", rations), ("abattre", abattre))]
    return d + [("attaque", attaque, 80), ("attaque_petit", attaque, 32), ("guerre_grand", guerre, 80), ("soldat", soldat, 32), ("soldat_grand", soldat, 48),
                ("voisins", voisins, 28), ("signe_cherche", signe(1), 24), ("signe_chez_eux", signe(-1), 24), ("curseur", curseur, 24)]


def peindre(i):
    _, dessin, cote = dessins()[i]
    t = Icone(cote)
    dessin(t)
    return t.rendre()


def main():
    with Pool() as p:
        for (nom, _, _), img in zip(dessins(), p.map(peindre, range(len(dessins())))):
            ecrire(os.path.normpath("ui/voisins/%s.png" % nom), img)
    ecrire("ui/voisins/jauge.png", jauge())
    for age, tons in AGES.items():
        ecrire("ui/voisins/socle_%s.png" % age, _plaque(48, 48, tons, couture=False))
        ecrire("ui/voisins/socle_%s_choisi.png" % age, _plaque(48, 48, tons, True, False))
    chemin = os.path.join(F.PALETTES, "antiquite.json")          # déclarées à la palette de l'âge (tests/test_assets.gd)
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | set(ECRITS))
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ECRITS), "images")
    if len(sys.argv) > 1:
        o = Image.new("RGBA", (1560, 1000), (107, 74, 34, 255))
        x = y = 6
        haut = 0
        for img in ECRITS.values():
            g = img.resize((img.width * 2, img.height * 2), 0)
            if x + g.width > 1554:
                x, y, haut = 6, y + haut + 6, 0
            o.alpha_composite(g, (x, y))
            x, haut = x + g.width + 6, max(haut, g.height)
        o.save(sys.argv[1])


if __name__ == "__main__":
    main()
