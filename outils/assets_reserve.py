#!/usr/bin/env python3
"""Zones de stockage du campement et limite de poids du sac (demande d'Axel du 21/12).

- sprites/camp/peau_provisions.png et remise.png : trois lignes, vide / entamée / pleine ;
- sprites/camp/ballot.png : ce qu'on pose à terre pour s'alléger, noué dans une peau ;
- ui/poids.png (le fléau d'une balance),
  ui/reserve_vider.png, ui/reserve_ouvrir.png, ui/poser_a_terre.png : boutons du sac et de la réserve ;
- ui/rebut.png (et antiquite/, medieval/) : le tas de rebut où l'on jette.

Pixels fins, palette de la préhistoire ; pas d'orange vif (réservé au feu).
Usage : python3 outils/assets_reserve.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402
from assets_camp import buche_bout, galet, pieu, toile  # noqa: E402
from PIL import Image  # noqa: E402


def colonne(images, chemin):
    """Une ligne d'animation par état de remplissage."""
    w, h = images[0].size
    f = Image.new("RGBA", (w, h * len(images)), (0, 0, 0, 0))
    for k, im in enumerate(images):
        f.paste(im, (0, k * h))
    f.info["fine"] = True
    sauver(f, chemin)


# ------------------------------------------------------------------ ce qu'on y range
def panier(t, x, y, r, fruits=None):
    """Panier tressé (x : centre, y : pied), rempli de baies ou de grains."""
    h = r * 1.25
    t.poly([(x - r, y - h), (x + r, y - h), (x + r * 0.75, y), (x - r * 0.75, y)], "sable_1")
    for k in range(int(h)):
        yy = y - k
        d = r * (0.75 + 0.25 * k / h)
        for xx in range(int(x - d), int(x + d) + 1):
            if (xx + (k // 2) * 2) % 4 < 2:
                t.px(xx, yy, "terre_3" if k % 2 else "sable_2")
        t.px(int(x - d), yy, "sable_3")
        t.px(int(x + d), yy, "terre_2")
    t.ellipse(x, y - h, r, r * 0.36, "terre_2")
    if fruits:
        rng = random.Random(int(x * 7 + y))
        for _ in range(int(r * 3)):
            a = rng.random() * math.tau
            q = rng.random() ** 0.5
            t.px(x + math.cos(a) * q * (r - 2), y - h - 1 + math.sin(a) * q * r * 0.3, rng.choice(fruits))
            t.px(x + math.cos(a) * q * (r - 3), y - h - 2 + math.sin(a) * q * r * 0.2, rng.choice(fruits))
    for xx in range(int(x - r), int(x + r) + 1, 3):
        t.px(xx, y - h + r * 0.3, "sable_3")


def ballot_noue(t, x, y, r, tons=("terre_2", "terre_3", "terre_4")):
    """Balluchon de peau ficelé par le haut (x : centre, y : pied)."""
    t.ellipse(x, y - r * 0.75, r, r * 0.78, tons[0])
    t.ellipse(x - r * 0.12, y - r * 0.85, r * 0.82, r * 0.62, tons[1])
    t.ellipse(x - r * 0.35, y - r * 1.0, r * 0.4, r * 0.3, tons[2])
    # plis qui montent vers le nœud
    for dx in (-0.55, -0.15, 0.3, 0.6):
        t.ligne((x + dx * r, y - r * 0.5), (x + dx * r * 0.25, y - r * 1.4), tons[0])
    t.poly([(x - r * 0.3, y - r * 1.4), (x + r * 0.3, y - r * 1.4), (x + r * 0.55, y - r * 1.95), (x - r * 0.5, y - r * 1.9)], tons[1])
    t.ligne((x - r * 0.45, y - r * 1.85), (x - r * 0.1, y - r * 1.5), tons[2])
    t.rect(x - r * 0.35, y - r * 1.5, x + r * 0.35, y - r * 1.38, "sable_2")


def pile_bois(t, x, y, n, r=3.4):
    k = 0
    yy = y - r
    while n > 0:
        for i in range(n):
            buche_bout(t, x + (i - (n - 1) / 2) * r * 2, yy, r)
        n -= 1
        k += 1
        yy -= r * 1.7


def grande_peau(t, cx, cy, rx, ry):
    """Peau de bête étalée, vue de trois quarts : pattes, bord roulé, poil plus sombre au dos."""
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        t.membre((cx + sx * rx * 0.62, cy + sy * ry * 0.55), (cx + sx * rx * 0.97, cy + sy * ry * 0.95), 4.5, 2.4, "terre_2")
        t.membre((cx + sx * rx * 0.62, cy + sy * ry * 0.5), (cx + sx * rx * 0.94, cy + sy * ry * 0.86), 3.4, 1.4, "terre_3")
    t.ellipse(cx, cy, rx * 0.86, ry * 0.86, "terre_2")
    t.ellipse(cx, cy - 0.8, rx * 0.82, ry * 0.8, "terre_3")
    t.ellipse(cx - rx * 0.1, cy - 1.6, rx * 0.6, ry * 0.52, "terre_4")
    rng = random.Random(5)
    for _ in range(90):
        a = rng.random() * math.tau
        q = rng.random() ** 0.5
        x, y = cx + math.cos(a) * q * rx * 0.76, cy + math.sin(a) * q * ry * 0.72
        t.ligne((x, y), (x + 1.5, y + 0.6), rng.choice(["terre_2", "terre_3", "sable_1"]))
    # piquets d'os qui la tendent
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        t.rect(cx + sx * rx * 0.93 - 1, cy + sy * ry * 0.9 - 4, cx + sx * rx * 0.93, cy + sy * ry * 0.9, "os_1" if "os_1" in P else "sable_3")


BAIES = ("fruit_1", "fruit_2", "fruit_2")
GRAINS = ("sable_2", "sable_3", "sable_3")


def peau_provisions():
    images = []
    for etat in range(3):
        t = toile(44, 26)
        grande_peau(t, 44, 37, 42, 14)
        if etat >= 1:
            pile_bois(t, 24, 40, 3)
            panier(t, 52, 41, 8, BAIES)
        if etat == 2:
            ballot_noue(t, 39, 33, 8)
            pile_bois(t, 24, 40, 4)
            panier(t, 68, 40, 7, GRAINS)
            panier(t, 53, 45, 8, BAIES)
            for x, y in ((35, 45), (41, 47), (38, 42)):
                galet(t, x, y, 3.4, 2.6)
        elif etat == 1:
            galet(t, 38, 43, 3.4, 2.6)
        t.contour()
        images.append(t.img)
    colonne(images, "sprites/camp/peau_provisions.png")


def remise():
    images = []
    for etat in range(3):
        t = toile(48, 46)
        w, h = 96, 92
        sol = h - 3
        # fond : clayonnage à l'ombre
        t.rect(14, 38, 81, sol - 4, "nuit_2")
        for y in range(40, sol - 4, 5):
            for x in range(15, 81):
                t.px(x, y + (1 if (x // 6) % 2 else 0), "terre_1")
        for x in range(20, 81, 12):
            t.rect(x, 38, x + 1, sol - 4, "terre_1")
        # deux claies
        for y in (sol - 6, 62):
            t.rect(12, y, 83, y + 3, "terre_2")
            t.ligne((12, y), (83, y), "terre_4")
            for x in range(16, 82, 6):
                t.px(x, y + 2, "terre_1")
        if etat >= 1:
            pile_bois(t, 32, sol - 6, 3, 4)
            panier(t, 62, sol - 7, 8, BAIES)
            ballot_noue(t, 28, 61, 7)
        if etat == 2:
            pile_bois(t, 30, sol - 6, 4, 3.8)
            panier(t, 60, sol - 7, 7, BAIES)
            panier(t, 74, sol - 7, 6, GRAINS)
            panier(t, 46, 61, 7, GRAINS)
            ballot_noue(t, 62, 61, 7, ("ocre_rouge_1" if "ocre_rouge_1" in P else "terre_1", "terre_2", "terre_3"))
            for x in (72, 77, 74):
                galet(t, x, 59 if x != 74 else 55, 3, 2.4)
        # poteaux de devant
        for x in (9, 82):
            pieu(t, x, sol, 34, large=5)
            t.rect(x - 1, 38, x + 5, 40, "sable_2")
            galet(t, x + 2, sol, 5, 3)
        # toit de chaume à un pan, plus sombre au bord, perches de lest
        rng = random.Random(9)
        for y in range(8, 39):
            f = (y - 8) / 30
            g, d = int(16 - 13 * f), int(80 + 13 * f)
            for x in range(g, d + 1):
                bord = y > 35 - (x * 5 % 3)
                c = "sable_1" if bord or (x * 7 + y // 4 * 3) % 6 == 0 else ("sable_3" if (x * 5 + y // 5) % 7 == 0 else "sable_2")
                if y > 36 and rng.random() < 0.4:
                    continue
                t.px(x, y, c)
        for y in (15, 26):
            f = (y - 8) / 30
            t.membre((16 - 13 * f, y), (80 + 13 * f, y), 1.1, 1.1, "terre_2")
            t.ligne((17 - 13 * f, y - 1), (79 + 13 * f, y - 1), "terre_4")
            for x in range(22, 80, 14):
                t.rect(x, y - 2, x + 1, y + 1, "sable_3")
        t.membre((14, 8), (82, 8), 1.8, 1.8, "terre_2")
        t.ligne((14, 7), (82, 7), "terre_4")
        t.contour()
        images.append(t.img)
    colonne(images, "sprites/camp/remise.png")


def ballot():
    t = toile(18, 16)
    ballot_noue(t, 18, 30, 13.5)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, "sprites/camp/ballot.png")


# ------------------------------------------------------------------ icônes
def fleche(t, x, y0, y1, c="vegetation_4", o="vegetation_2"):
    """Flèche verticale de y0 vers y1."""
    s = 1 if y1 > y0 else -1
    t.rect(x - 1, min(y0, y1 - s * 4), x + 1, max(y0, y1 - s * 4), c)
    t.ligne((x + 1, y0), (x + 1, y1 - s * 4), o)
    t.poly([(x - 4, y1 - s * 4), (x + 4, y1 - s * 4), (x, y1)], c)


def ic_poids(t):
    # fléau de bois sur son pied, un plateau chargé d'une pierre, l'autre de baies
    t.membre((10, 3), (10, 17), 1.1, 1.3, "terre_3")
    t.rect(6, 17, 14, 18, "terre_2")
    t.membre((2, 5), (18, 5), 0.9, 0.9, "sable_2")
    for x in (3, 17):
        t.ligne((x, 6), (x - 2, 11), "sable_1")
        t.ligne((x, 6), (x + 2, 11), "sable_1")
        t.ellipse(x, 12, 3, 1.4, "terre_4")
    galet(t, 3.4, 10, 2.4, 2)
    t.px(16, 11, "fruit_2")
    t.px(17, 10, "fruit_2")
    t.px(18, 11, "fruit_1")


def ic_vider(t):
    """Du sac vers la peau étalée."""
    t.ellipse(12, 20, 10, 3, "terre_3")
    t.ellipse(12, 19.4, 7.5, 1.8, "terre_4")
    ballot_noue(t, 6.5, 13, 4.6)
    fleche(t, 15, 4, 17)


def ic_ouvrir(t):
    t.ellipse(12, 20, 11, 3, "terre_3")
    t.ellipse(12, 19.4, 8, 1.8, "terre_4")
    panier(t, 7, 19, 4.6, BAIES)
    pile_bois(t, 16, 20, 2, 3)


def ic_poser(t):
    """Balluchon posé sur l'herbe."""
    for x in range(1, 23):
        t.rect(x, 20, x, 21, "vegetation_2" if x % 3 else "vegetation_4")
    ballot_noue(t, 9, 20, 6)
    fleche(t, 19, 6, 18, "sable_3", "sable_1")


def _mouche(t, x, y):
    t.px(x, y, "nuit_1")
    t.px(x + 1, y - 1, "ciel_4")


def _tas(t, y0=25):
    """Terre et cendres au pied du rebut."""
    t.ellipse(14, y0, 13, 3.2, "terre_1")
    t.ellipse(14, y0 - 1, 11, 2.6, "terre_2")


def _os(t, a, b):
    t.membre(a, b, 1.3, 1.3, "ciel_4")
    for x, y in (a, b):
        t.ellipse(x - 0.8, y - 0.6, 1.4, 1.4, "ciel_4")
        t.ellipse(x + 0.8, y + 0.7, 1.4, 1.4, "sable_3")


def rebut_prehistoire(t):
    """Tas de rebut : terre, os rongés, coquilles et éclats de taille."""
    _tas(t)
    t.poly([(4, 25), (8, 17), (14, 13), (20, 17), (25, 25)], "terre_2")
    t.poly([(7, 24), (10, 18), (14, 15), (17, 19), (16, 24)], "terre_3")
    _os(t, (6, 20), (15, 12))
    _os(t, (14, 18), (23, 21))
    t.poly([(18, 17), (22, 13), (23, 18)], "pierre_4" if "pierre_4" in P else "ciel_3")
    galet(t, 9, 24, 2.6, 2)
    t.ellipse(18, 24, 2.6, 1.8, "sable_3")
    t.ligne((17, 25), (18, 23), "sable_1")
    _mouche(t, 8, 8)
    _mouche(t, 20, 6)


def rebut_antiquite(t):
    """Tessons : une jarre cassée sur son tas de débris."""
    _tas(t)
    # la jarre : col, épaule, panse, et la grande cassure du côté droit
    t.poly([(6, 5), (14, 5), (14, 8), (13, 9), (16, 12), (13, 15), (17, 18), (15, 24), (8, 25), (4, 21), (3, 15), (7, 9), (6, 8)], "roux_2")
    t.poly([(7, 10), (10, 9), (9, 23), (6, 21), (4, 15)], "roux_3")
    t.rect(6, 5, 14, 6, "roux_4")
    t.ligne((4, 15), (12, 15), "sable_3")
    t.ligne((5, 18), (15, 18), "sable_3")
    # les tessons
    t.poly([(17, 25), (20, 17), (25, 24)], "roux_3")
    t.ligne((20, 18), (24, 24), "roux_4")
    t.poly([(12, 26), (16, 22), (18, 26)], "roux_4")


def rebut_medieval(t):
    """Baquet de bois cerclé, plein d'épluchures et d'os."""
    t.ellipse(14, 25, 11, 2.6, "terre_1")
    t.poly([(4, 12), (24, 12), (21, 26), (7, 26)], "terre_3")
    for x in (8, 12, 16, 20):
        t.ligne((x, 13), (x + (14 - x) * 0.2, 25), "terre_1")
    t.ellipse(14, 12, 10, 3, "terre_1")
    for y in (16, 22):
        t.rect(5 + (y - 12) // 5, y, 23 - (y - 12) // 5, y + 1, "gris_4")
    t.ellipse(10, 11, 3.4, 2.4, "vegetation_3")
    t.ellipse(17, 10.5, 2.6, 2, "ocre_rouge_3")
    _os(t, (11, 9), (20, 5))


def rebut_industriel(t):
    """Seau de tôle cabossé, plein de copeaux, d'un os et d'un chiffon."""
    t.ellipse(14, 25, 10, 2.4, "terre_1")
    t.poly([(5, 11), (23, 11), (20, 26), (8, 26)], "gris_4")
    t.poly([(16, 11), (23, 11), (20, 26), (15, 26)], "gris_3")
    t.ligne((8, 13), (10, 24), "gris_5")
    for y in (15, 23):
        t.ligne((6 + (y - 11) // 6, y), (22 - (y - 11) // 6, y), "gris_2")
    t.ellipse(14, 11, 9, 3, "gris_1")
    t.ellipse(10, 10, 3.4, 2.2, "sable_2")
    t.ellipse(16, 10, 3.6, 2, "ocre_rouge_2")
    t.ligne((8, 8), (12, 6), "sable_3")
    _os(t, (13, 9), (21, 4))


def icones():
    for chemin, dessin, c in (("ui/poids.png", ic_poids, 20),  ("ui/reserve_vider.png", ic_vider, 24), ("ui/reserve_ouvrir.png", ic_ouvrir, 24),
                              ("ui/poser_a_terre.png", ic_poser, 24), ("ui/rebut.png", rebut_prehistoire, 28),
                              ("ui/antiquite/rebut.png", rebut_antiquite, 28), ("ui/medieval/rebut.png", rebut_medieval, 28),
                              ("ui/industriel/rebut.png", rebut_industriel, 28)):
        t = Toile(P, c, c)
        dessin(t)
        t.contour()
        t.img.info["fine"] = True
        sauver(t.img, chemin)


if __name__ == "__main__":
    peau_provisions()
    remise()
    ballot()
    icones()
    print("Assets des réserves générés.")
