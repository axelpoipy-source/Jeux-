#!/usr/bin/env python3
"""Bâtiments du campement (demande d'Axel du 18/12) : un dessin par bâtiment, en pixels fins
(résolution d'art, 2 pixels par unité du monde), ancré en bas au centre, dans la palette de la
préhistoire. L'orange vif (feu_1) n'apparaît que dans les flammes et les braises.

Ordre réel des bâtiments : voir data/technologies/camp.json (dates « il_y_a_ans »).
Aussi : le chantier (bâtiment en cours), les icônes des tâches et du campement, le pictogramme de
la branche « Agriculture », les icônes des ressources nouvelles (poisson fumé, cuivre).

Usage : python3 outils/assets_camp.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402
from PIL import Image  # noqa: E402

E = 2   # pixels fins par unité du monde


def toile(w, h):
    """Toile en pixels fins pour un objet de w x h unités du monde."""
    return Toile(P, w * E, h * E)


def fin(t, chemin):
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def feuille(images, chemin):
    """Assemble des images de même taille en une ligne d'animation."""
    w, h = images[0].size
    f = Image.new("RGBA", (w * len(images), h), (0, 0, 0, 0))
    for k, im in enumerate(images):
        f.paste(im, (k * w, 0))
    f.info["fine"] = True
    sauver(f, chemin)


# ------------------------------------------------------------------ éléments communs
def pieu(t, x, bas, haut, large=3, sombre="terre_1", clair="terre_3", pointe=False):
    """Poteau vertical (x : bord gauche, bas, haut en pixels fins), éclairé à gauche."""
    t.rect(x, haut, x + large - 1, bas, "terre_2")
    t.rect(x, haut, x, bas, clair)
    t.rect(x + large - 1, haut, x + large - 1, bas, sombre)
    if pointe:
        t.poly([(x, haut), (x + large - 1, haut), (x + (large - 1) / 2, haut - 4)], "terre_3")
    for y in range(haut + 3, bas, 7):
        t.px(x + 1, y, sombre)


def galet(t, cx, cy, rx, ry, base="pierre_1"):
    t.ellipse(cx, cy, rx, ry, "roche_ombre")
    t.ellipse(cx - 0.6, cy - 0.6, rx - 0.8, ry - 0.8, base)
    t.ellipse(cx - rx * 0.35, cy - ry * 0.4, max(0.8, rx * 0.35), max(0.6, ry * 0.3), "pierre_2")


def buche_bout(t, cx, cy, r):
    """Bûche vue par le bout : écorce, bois clair, cernes."""
    t.ellipse(cx, cy, r, r, "terre_1")
    t.ellipse(cx, cy, r - 1.2, r - 1.2, "sable_2")
    t.ellipse(cx, cy, r * 0.55, r * 0.55, "sable_1")
    t.ellipse(cx, cy, r * 0.25, r * 0.25, "terre_3")


def lien(t, x0, x1, y, c="sable_1"):
    t.ligne((x0, y), (x1, y), c)


def chaume(t, cx, haut, bas, demi_bas, rng, tons=("sable_1", "sable_2", "sable_3")):
    """Toit de chaume en cône : brins verticaux de trois tons."""
    for y in range(haut, bas + 1):
        f = (y - haut) / max(1, bas - haut)
        d = 2 + f * demi_bas
        for x in range(int(cx - d), int(cx + d) + 1):
            k = (x * 7 + (y // 3) * 3) % 5
            c = tons[0] if x < cx - d * 0.55 else tons[2] if (k == 0 and x < cx + d * 0.4) else tons[1]
            t.px(x, y, c)
        if y % 6 == 0:
            for x in range(int(cx - d), int(cx + d) + 1, 2):
                t.px(x, y, tons[0])


# ------------------------------------------------------------------ paléolithique
def tas_bois():
    t = toile(32, 20)
    w, h = 64, 40
    pieu(t, 4, h - 1, 10)
    pieu(t, w - 7, h - 1, 10)
    rangs = [(5, 34), (4, 25), (3, 16)]
    for k, (n, y) in enumerate(rangs):
        x0 = w / 2 - (n - 1) * 5
        for i in range(n):
            buche_bout(t, x0 + i * 10, y, 5)
    t.rect(2, h - 2, w - 3, h - 1, "terre_2")
    fin(t, "sprites/camp/tas_bois.png")


def foyer_pierres():
    images = []
    for f in range(3):
        t = toile(32, 20)
        w, h = 64, 40
        rng = random.Random(70 + f)
        # cendres et braises au fond
        t.ellipse(32, 30, 20, 6, "gris_2")
        t.ellipse(32, 30, 15, 4, "nuit_2")
        for _ in range(14):
            t.px(rng.randint(19, 45), rng.randint(27, 33), rng.choice(["feu_3", "feu_1", "gris_3"]))
        # flammes (feu : seul endroit où l'orange vif est permis)
        for k, (x, hh) in enumerate(((26, 14), (32, 19), (38, 13))):
            hh += (f + k) % 3 * 2 - 2
            t.poly([(x - 5, 30), (x + 5, 30), (x + 1, 30 - hh)], "feu_3")
            t.poly([(x - 3, 30), (x + 3, 30), (x + ((f + k) % 2) - 0.5, 30 - hh * 0.75)], "feu_1")
            t.poly([(x - 1.5, 30), (x + 1.5, 30), (x, 30 - hh * 0.4)], "feu_2")
        # couronne de pierres (vue en 3/4 : les pierres du fond sont plus hautes à l'écran)
        for k in range(12):
            a = math.pi * 2 * k / 12
            cx = 32 + math.cos(a) * 24
            cy = 31 + math.sin(a) * 6
            if math.sin(a) < 0:
                galet(t, cx, cy - 1, 4.5, 3.5)
        for k in range(12):
            a = math.pi * 2 * k / 12
            if math.sin(a) >= 0:
                galet(t, 32 + math.cos(a) * 24, 31 + math.sin(a) * 6, 5, 4)
        t.contour()
        images.append(t.img)
    feuille(images, "sprites/camp/foyer_pierres.png")


def cadre_tanner():
    t = toile(32, 32)
    w, h = 64, 64
    pieu(t, 6, h - 1, 4)
    pieu(t, w - 9, h - 1, 4)
    t.rect(4, 8, w - 5, 10, "terre_2")
    t.rect(4, 8, w - 5, 8, "terre_3")
    t.rect(4, 50, w - 5, 52, "terre_2")
    # peau tendue : forme irrégulière, plus claire côté chair
    pts = [(14, 14), (24, 12), (32, 15), (42, 12), (50, 15), (51, 28), (48, 40), (50, 47), (38, 46), (30, 48), (20, 46), (13, 47), (15, 34), (12, 24)]
    t.poly(pts, "peau_4")
    t.poly([(17, 17), (46, 17), (47, 42), (18, 43)], "peau_5")
    t.ellipse(30, 26, 8, 5, "sable_3")
    for (x, y) in pts[::2]:
        # lacets vers le cadre
        cx = 7 if x < 32 else w - 8
        cy = 9 if y < 32 else 51
        if abs(x - cx) < abs(y - cy):
            t.ligne((x, y), (x, cy), "sable_1")
        else:
            t.ligne((x, y), (cx, y), "sable_1")
    # racloir posé au pied
    t.ellipse(44, 60, 5, 2.5, "nuit_2")
    t.ellipse(43, 59.5, 2, 1, "sable_3")
    fin(t, "sprites/camp/cadre_tanner.png")


def aire_taille():
    t = toile(32, 16)
    rng = random.Random(9)
    # gros bloc-enclume
    t.ellipse(30, 22, 16, 8, "roche_ombre")
    t.ellipse(29, 20, 15, 7, "pierre_1")
    t.ellipse(25, 17, 8, 3, "pierre_2")
    # rognons de silex et éclats tout autour
    for _ in range(16):
        x, y = rng.randint(4, 60), rng.randint(24, 30)
        t.poly([(x, y), (x + 2, y - 1), (x + 3, y + 1)], rng.choice(["nuit_2", "sable_3", "gris_3"]))
    t.ellipse(52, 22, 5, 4, "sable_3")
    t.ellipse(52.5, 22.5, 3.5, 2.5, "nuit_2")
    # percuteur
    t.ellipse(12, 24, 4, 3, "gris_4")
    t.ellipse(11, 23, 2, 1, "gris_5")
    fin(t, "sprites/camp/aire_taille.png")


def sechoir():
    t = toile(40, 32)
    w, h = 80, 64
    for x0, x1 in ((6, 16), (26, 16), (54, 64), (74, 64)):
        t.membre((x0, h - 1), (x1, 6), 1.5, 1.2, "terre_2")
        t.ligne((x0 - 1, h - 1), (x1 - 1, 6), "terre_3")
    t.membre((10, 9), (70, 9), 1.5, 1.5, "terre_2")
    t.ligne((10, 8), (70, 8), "terre_3")
    # lanières de viande suspendues
    for k, x in enumerate(range(20, 64, 7)):
        long = 18 + (k * 5) % 9
        t.ligne((x, 10), (x, 13), "sable_1")
        t.membre((x, 13), (x + (k % 2), 13 + long), 2.2, 1.4, "fruit_1")
        t.ligne((x - 1, 14), (x - 1, 11 + long), "peau_3")
        t.px(x + 1, 16 + long // 2, "fruit_2")
    fin(t, "sprites/camp/sechoir.png")


def fosse_reserve():
    t = toile(32, 16)
    t.ellipse(32, 20, 27, 9, "terre_2")
    t.ellipse(32, 19, 22, 6, "nuit_1")
    t.ellipse(32, 21, 18, 3, "brun_2")
    # couvercle de branches à moitié tiré, pierres de lest
    for k in range(5):
        y = 14 + k * 2
        t.membre((4 + k * 2, y + 6), (30 + k * 3, y), 1.0, 1.0, "terre_3")
    for (x, y) in ((8, 22), (50, 16), (58, 22), (40, 27), (22, 27)):
        galet(t, x, y, 4, 3)
    fin(t, "sprites/camp/fosse_reserve.png")


def hutte_herbes():
    t = toile(56, 40)
    w, h = 112, 80
    cx, base = w // 2, h - 1
    rng = random.Random(23)
    # dôme de bottes d'herbes, brins verticaux
    for y in range(10, h):
        f = (y - 8) / (h - 8)
        d = 6 + (f ** 0.55) * 48
        for x in range(int(cx - d), int(cx + d) + 1):
            k = (x * 5 + (y // 2)) % 7
            if x < cx - d * 0.6:
                c = "sable_1"
            elif k == 0:
                c = "sable_3"
            elif k == 3:
                c = "vegetation_4"
            else:
                c = "sable_2"
            t.px(x, y, c)
    # liens horizontaux des bottes
    for y in range(20, h - 4, 12):
        f = (y - 8) / (h - 8)
        d = 6 + (f ** 0.55) * 48
        t.ligne((cx - d + 1, y), (cx + d - 1, y), "terre_2")
    t.ellipse(cx, 10, 6, 4, "sable_3")
    t.membre((cx, 2), (cx, 10), 1.5, 1.5, "terre_2")
    # porte
    t.ellipse(cx + 10, base - 12, 9, 14, "nuit_1")
    t.rect(cx + 1, base - 12, cx + 19, base, "nuit_1")
    t.ligne((cx, base - 22), (cx, base), "sable_1")
    t.ligne((cx + 20, base - 22), (cx + 20, base), "sable_1")
    for _ in range(25):
        x = rng.randint(cx - 50, cx + 50)
        t.ligne((x, base), (x + rng.choice((-2, 2)), base - rng.randint(3, 6)), "vegetation_3")
    fin(t, "sprites/camp/hutte_herbes.png")


def hutte_mammouth():
    t = toile(64, 44)
    w, h = 128, 88
    cx, base = w // 2, h - 1
    # toit de peaux en dôme
    for y in range(8, base - 14):
        f = (y - 6) / (h - 20)
        d = 6 + (f ** 0.6) * 50
        bande = (y // 9) % 3
        for x in range(int(cx - d), int(cx + d) + 1):
            c = ("peau_3", "peau_4", "roux_3")[bande]
            if x < cx - d * 0.65:
                c = "peau_2"
            t.px(x, y, c)
        if y % 9 == 0:
            for x in range(int(cx - d) + 1, int(cx + d), 3):
                t.px(x, y, "peau_5")
    # base : mâchoires de mammouth emboîtées tête-bêche (os clairs)
    for k in range(-6, 7):
        x = cx + k * 9
        haut = base - 18 + abs(k) // 2
        t.ellipse(x, haut + 9, 5, 9, "sable_3")
        t.ellipse(x - 1, haut + 7, 3, 4, "ciel_4")
        t.ellipse(x + 2, haut + 11, 1.5, 2, "sable_1")
    # deux défenses dressées de part et d'autre de l'entrée, pointes qui se rejoignent au-dessus
    for s in (-1, 1):
        p0, p1, p2 = (cx + s * 16, base - 2), (cx + s * 22, base - 30), (cx + s * 3, base - 38)
        pts = []
        for i in range(13):
            u = i / 12
            pts.append(((1 - u) ** 2 * p0[0] + 2 * u * (1 - u) * p1[0] + u * u * p2[0],
                        (1 - u) ** 2 * p0[1] + 2 * u * (1 - u) * p1[1] + u * u * p2[1]))
        for i in range(len(pts) - 1):
            t.membre(pts[i], pts[i + 1], 3.0 - i * 0.2, 2.8 - i * 0.2, "ciel_4")
            t.px(int(pts[i][0]) - s, int(pts[i][1]), "sable_3")
    t.ellipse(cx, base - 10, 9, 13, "nuit_1")
    t.rect(cx - 9, base - 10, cx + 9, base, "nuit_1")
    t.ellipse(cx, 8, 5, 3, "nuit_2")
    fin(t, "sprites/camp/hutte_mammouth.png")


def paroi_peinte():
    t = toile(40, 36)
    w, h = 80, 72
    t.poly([(6, h - 1), (2, 40), (8, 14), (24, 4), (52, 2), (70, 10), (78, 34), (74, h - 1)], "roche_ombre")
    t.poly([(10, h - 3), (6, 40), (11, 16), (26, 7), (50, 5), (66, 12), (73, 34), (70, h - 3)], "pierre_1")
    t.poly([(14, 40), (14, 20), (28, 10), (48, 9), (62, 16), (66, 36)], "pierre_2")
    for (x, y) in ((20, 52), (58, 56), (40, 62)):
        t.ellipse(x, y, 6, 2, "roche_ombre")
    # aurochs peint à l'ocre rouge, contour sombre
    t.ellipse(40, 27, 13, 6, "roux_3")
    t.ellipse(54, 24, 4.5, 3.5, "roux_3")
    for x in (31, 36, 44, 49):
        t.membre((x, 31), (x, 39), 1.2, 0.9, "roux_3")
    t.membre((56, 21), (60, 14), 0.9, 0.6, "brun_2")
    t.membre((53, 21), (52, 14), 0.9, 0.6, "brun_2")
    t.ligne((28, 24), (24, 32), "roux_3")
    t.ellipse(36, 25, 5, 2, "fruit_1")
    # mains négatives
    for (x, y) in ((18, 30), (64, 40)):
        t.ellipse(x, y + 3, 4, 4, "roux_4")
        for k in range(5):
            a = -2.4 + k * 0.42
            t.membre((x, y + 3), (x + math.cos(a) * 7, y + 3 + math.sin(a) * 7), 1.2, 0.9, "roux_4")
        t.ellipse(x, y + 3, 2.5, 2.5, "pierre_2")
    fin(t, "sprites/camp/paroi_peinte.png")


# ------------------------------------------------------------------ mésolithique
def nasse():
    t = toile(32, 20)
    w, h = 64, 40
    # pieux du barrage
    for x in (4, 12, 52, 60):
        pieu(t, x, h - 1, 8, large=3, pointe=True)
    t.ligne((4, 18), (62, 18), "sable_1")
    # nasse : cône tressé couché
    for i in range(30):
        x = 14 + i
        d = 3 + i * 0.33
        for y in range(int(27 - d), int(27 + d) + 1):
            c = "sable_2" if (x + y) % 3 else "sable_1"
            if (x // 3) % 2 == 0 and y % 2 == 0:
                c = "terre_3"
            t.px(x, y, c)
    t.ellipse(44, 27, 4, 13, "terre_2")
    t.ellipse(44, 27, 2.5, 10, "nuit_2")
    for x in range(16, 44, 5):
        t.ligne((x, 27 - 3 - (x - 14) * 0.33), (x, 27 + 3 + (x - 14) * 0.33), "terre_2")
    # eau au pied
    t.rect(0, h - 5, w - 1, h - 1, "eau_1")
    for x in range(2, w - 2, 9):
        t.ligne((x, h - 4), (x + 4, h - 4), "eau_2")
    fin(t, "sprites/camp/nasse.png")


def fumoir():
    t = toile(40, 36)
    w, h = 80, 72
    cx, base = w // 2, h - 1
    # cabane conique d'écorce
    for y in range(12, h):
        f = (y - 10) / (h - 10)
        d = 3 + f * 32
        for x in range(int(cx - d), int(cx + d) + 1):
            k = (x // 4) % 2
            c = "terre_2" if k else "terre_3"
            if x < cx - d * 0.6:
                c = "terre_1"
            t.px(x, y, c)
        if y % 8 == 0:
            t.ligne((cx - d, y), (cx + d, y), "terre_1")
    # ouverture avec poissons suspendus et braises
    t.poly([(cx - 12, base), (cx + 12, base), (cx + 4, base - 30), (cx - 4, base - 30)], "nuit_1")
    for k, x in enumerate((cx - 6, cx, cx + 6)):
        t.ligne((x, base - 28), (x, base - 24), "sable_1")
        t.ellipse(x, base - 18, 2, 6, "roux_4")
        t.poly([(x - 2, base - 12), (x + 2, base - 12), (x, base - 15)], "roux_3")
        t.px(x - 1, base - 21, "sable_3")
    for x in range(cx - 8, cx + 9, 3):
        t.px(x, base - 1, "feu_3")
        t.px(x + 1, base - 2, "feu_1")
    # fumée au sommet
    for k, (x, y, r) in enumerate(((cx, 8, 3), (cx + 3, 4, 2.5), (cx - 1, 1, 1.8))):
        t.ellipse(x, y, r, r * 0.8, "gris_4" if k % 2 == 0 else "gris_5")
    fin(t, "sprites/camp/fumoir.png")


# ------------------------------------------------------------------ néolithique
def champ():
    t = toile(64, 32)
    w, h = 128, 64
    rng = random.Random(11)
    t.poly([(4, h - 1), (16, 8), (112, 8), (124, h - 1)], "terre_2")
    for r in range(6):
        y = 12 + r * 9
        g = 16 - r * 2.2
        t.ligne((g - 2 + 4, y + 4), (w - g + 2 - 4, y + 4), "terre_1")
        t.ligne((g + 4, y + 2), (w - g - 4, y + 2), "terre_3")
        for x in range(int(g + 6), int(w - g - 5), 4):
            hh = rng.randint(5, 8) + r
            t.ligne((x, y + 3), (x, y + 3 - hh), "vegetation_3")
            t.ellipse(x + 0.5, y + 1 - hh, 1, 2, "sable_2" if rng.random() < 0.7 else "vegetation_4")
            t.px(x + 1, y + 1 - hh, "sable_3")
    fin(t, "sprites/camp/champ.png")


def grenier():
    t = toile(40, 44)
    w, h = 80, 88
    cx, base = w // 2, h - 1
    # pilotis, avec pierres plates qui arrêtent les rongeurs
    for x in (16, 34, 44, 62):
        pieu(t, x, base, base - 22, large=4)
        t.ellipse(x + 2, base - 22, 6, 2, "pierre_2")
        t.ellipse(x + 2, base - 21, 6, 1.5, "roche_ombre")
    t.rect(10, base - 28, 70, base - 24, "terre_2")
    t.ligne((10, base - 28), (70, base - 28), "terre_3")
    # caisse en clayonnage enduit de torchis
    t.rect(14, base - 56, 66, base - 29, "sable_2")
    t.rect(14, base - 56, 18, base - 29, "sable_1")
    for y in range(base - 54, base - 30, 6):
        for x in range(20, 64, 8):
            t.ligne((x, y), (x + 4, y + 2), "sable_1")
    t.rect(34, base - 46, 46, base - 34, "terre_1")
    t.rect(35, base - 45, 45, base - 35, "terre_2")
    # toit de chaume
    chaume(t, cx, 6, base - 54, 34, random.Random(3))
    fin(t, "sprites/camp/grenier.png")


def chevre(t, x, y, sens=1, tons=("gris_4", "gris_5", "gris_2")):
    t.ellipse(x, y, 7, 4, tons[0])
    t.ellipse(x - sens * 1, y - 1.5, 5, 2, tons[1])
    t.ellipse(x + sens * 8, y - 4, 3, 2.5, tons[0])
    t.membre((x + sens * 8, y - 6), (x + sens * 5, y - 10), 0.8, 0.4, tons[2])
    t.px(x + sens * 10, y - 4, "nuit_1")
    for dx in (-5, -2, 3, 5):
        t.membre((x + dx, y + 3), (x + dx, y + 8), 0.9, 0.7, tons[2])
    t.membre((x - sens * 7, y - 1), (x - sens * 9, y - 4), 0.8, 0.5, tons[0])


def enclos():
    t = toile(72, 40)
    w, h = 144, 80
    # piquets et traverses du fond
    for x in range(10, w - 10, 16):
        pieu(t, x, 44, 20, large=3)
    for y in (26, 36):
        t.membre((10, y), (w - 10, y), 1.2, 1.2, "terre_2")
    t.poly([(10, 44), (w - 10, 44), (w - 4, h - 4), (4, h - 4)], "terre_3")
    for x in range(14, w - 14, 7):
        t.px(x, 56 + (x * 3) % 13, "vegetation_3")
    chevre(t, 46, 56, 1)
    chevre(t, 92, 62, -1, ("terre_3", "terre_4", "terre_1"))
    chevre(t, 70, 50, 1, ("ciel_4", "ciel_3", "gris_3"))
    # piquets et traverses de devant
    for x in range(4, w - 2, 18):
        pieu(t, x, h - 1, h - 26, large=4)
    for y in (h - 20, h - 10):
        t.membre((4, y), (w - 4, y), 1.4, 1.4, "terre_2")
        t.ligne((4, y - 1), (w - 4, y - 1), "terre_3")
    fin(t, "sprites/camp/enclos.png")


def four_potier():
    t = toile(36, 32)
    w, h = 72, 64
    cx, base = 32, h - 1
    t.ellipse(cx, base - 22, 26, 24, "terre_3")
    t.rect(cx - 26, base - 22, cx + 26, base, "terre_3")
    t.ellipse(cx - 8, base - 34, 12, 10, "terre_4")
    for k in range(6):
        t.ligne((cx - 22 + k * 8, base - 2), (cx - 20 + k * 8, base - 30 + abs(k - 3) * 3), "terre_2")
    t.ellipse(cx, base - 46, 5, 3, "terre_1")
    t.ellipse(cx, base - 46, 3, 1.5, "nuit_1")
    # bouche du four, braises (feu)
    t.ellipse(cx, base - 8, 9, 9, "nuit_1")
    t.rect(cx - 9, base - 8, cx + 9, base, "nuit_1")
    t.ellipse(cx, base - 3, 7, 3, "feu_3")
    t.ellipse(cx, base - 3, 4, 2, "feu_1")
    t.ellipse(cx, base - 3, 2, 1, "feu_2")
    # pot qui attend
    t.ellipse(60, base - 6, 6, 6, "terre_4")
    t.rect(56, base - 15, 64, base - 11, "terre_4")
    t.ligne((55, base - 15), (65, base - 15), "terre_3")
    t.ellipse(58, base - 8, 2, 3, "sable_2")
    fin(t, "sprites/camp/four_potier.png")


def puits():
    t = toile(32, 28)
    w, h = 64, 56
    cx = 32
    # margelle de pierres (vue 3/4)
    t.rect(10, 30, 54, h - 4, "pierre_1")
    t.ellipse(cx, h - 4, 22, 4, "pierre_1")
    for r, y in enumerate(range(32, h - 4, 6)):
        for x in range(12 + (r % 2) * 5, 52, 10):
            t.rect(x, y, x + 7, y + 4, "pierre_2")
            t.ligne((x, y + 4), (x + 7, y + 4), "roche_ombre")
    t.ellipse(cx, 30, 22, 6, "pierre_2")
    t.ellipse(cx, 30, 17, 4, "nuit_1")
    t.ellipse(cx + 2, 31, 9, 1.8, "eau_1")
    # chevalet de bois, corde et seau d'écorce
    pieu(t, 8, 32, 4, large=3)
    pieu(t, 53, 32, 4, large=3)
    t.membre((8, 6), (56, 6), 1.5, 1.5, "terre_2")
    t.ligne((cx, 7), (cx, 18), "sable_1")
    t.poly([(cx - 4, 18), (cx + 4, 18), (cx + 3, 25), (cx - 3, 25)], "sable_2")
    t.ligne((cx - 4, 18), (cx + 4, 18), "terre_2")
    fin(t, "sprites/camp/puits.png")


def metier_tisser():
    t = toile(32, 36)
    w, h = 64, 72
    t.membre((10, h - 1), (16, 4), 1.8, 1.5, "terre_2")
    t.membre((54, h - 1), (48, 4), 1.8, 1.5, "terre_2")
    t.membre((12, 8), (52, 8), 2, 2, "terre_3")
    t.ligne((12, 7), (52, 7), "sable_2")
    # étoffe déjà tissée en haut (bandes), fils de chaîne en dessous
    t.rect(17, 10, 47, 28, "sable_3")
    for y in range(12, 28, 4):
        t.ligne((17, y), (47, y), "ciel_3" if (y // 4) % 2 else "roux_4")
    for x in range(18, 47, 3):
        t.ligne((x, 28), (x + (x % 2), 54), "sable_2")
    t.membre((16, 38), (48, 38), 1, 1, "terre_3")
    # poids de pierre (métier vertical à pesons)
    for x in range(19, 47, 6):
        t.ellipse(x + 1, 58, 2.5, 3, "pierre_1")
        t.px(x, 57, "pierre_2")
    fin(t, "sprites/camp/metier_tisser.png")


def palissade():
    t = toile(96, 32)
    w, h = 192, 64
    rng = random.Random(5)
    for x in range(2, w - 4, 7):
        haut = 6 + rng.randint(0, 4)
        pieu(t, x, h - 1, haut, large=6, pointe=True)
    for y in (22, 46):
        t.ligne((2, y), (w - 3, y), "sable_1")
        t.ligne((2, y + 1), (w - 3, y + 1), "terre_1")
    fin(t, "sprites/camp/palissade.png")


def menhir():
    t = toile(20, 48)
    w, h = 40, 96
    rng = random.Random(8)
    t.poly([(8, h - 1), (4, 50), (8, 16), (16, 3), (26, 2), (33, 18), (36, 54), (32, h - 1)], "roche_ombre")
    t.poly([(11, h - 2), (8, 50), (11, 18), (17, 6), (25, 5), (30, 20), (31, 54), (28, h - 2)], "pierre_1")
    t.poly([(12, 60), (12, 20), (18, 9), (22, 10), (20, 40), (18, 70)], "pierre_2")
    for _ in range(14):
        x, y = rng.randint(12, 30), rng.randint(10, 88)
        t.ellipse(x, y, 1.5, 1, rng.choice(["vegetation_3", "vegetation_4", "gris_5"]))
    t.ellipse(20, h - 2, 16, 3, "terre_2")
    fin(t, "sprites/camp/menhir.png")



def tumulus():
    """Sépulture des rites funéraires (vers 100 000 ans) : butte de terre cerclée de pierres,
    saupoudrée d'ocre rouge, un bois de cerf planté au sommet."""
    t = toile(36, 18)
    w, h = 72, 36
    rng = random.Random(11)
    t.ellipse(36, h - 4, 34, 3, "terre_1")
    t.ellipse(36, h - 6, 30, 14, "terre_1")
    t.ellipse(35, h - 7, 28, 12.5, "terre_2")
    t.ellipse(31, h - 11, 17, 7, "terre_3")
    for _ in range(10):
        x, y = rng.randint(18, 52), rng.randint(h - 16, h - 6)
        t.ellipse(x, y, 1.6, 1, rng.choice(["fruit_1", "fruit_2"]))
    for k in range(9):
        a = math.pi * (0.05 + 0.9 * k / 8)
        galet(t, 36 - math.cos(a) * 32, h - 4 - math.sin(a) * 2.5 + 1, 3.2, 2.2)
    t.ligne((37, 18), (37, 9), "sable_2")
    t.ligne((37, 14), (41, 10), "sable_2")
    t.ligne((37, 12), (33, 8), "sable_1")
    fin(t, "sprites/camp/tumulus.png")

# ------------------------------------------------------------------ chalcolithique
def four_fondeur():
    t = toile(32, 36)
    w, h = 64, 72
    cx, base = 28, h - 1
    t.poly([(cx - 16, base), (cx - 12, base - 34), (cx - 7, base - 58), (cx + 7, base - 58), (cx + 12, base - 34), (cx + 16, base)], "terre_3")
    t.poly([(cx - 16, base), (cx - 12, base - 34), (cx - 7, base - 58), (cx - 3, base - 58), (cx - 6, base)], "terre_2")
    t.ellipse(cx, base - 58, 7, 2.5, "nuit_1")
    t.ellipse(cx, base - 58, 4, 1.5, "feu_3")
    for y in range(base - 52, base - 4, 9):
        t.ligne((cx - 10, y), (cx + 12, y + 1), "terre_4")
    t.ellipse(cx, base - 7, 6, 6, "nuit_1")
    t.ellipse(cx, base - 5, 4, 3, "feu_1")
    t.ellipse(cx, base - 5, 2, 1.5, "feu_2")
    # soufflet de peau et tuyère
    t.ellipse(52, base - 8, 8, 6, "peau_3")
    t.ellipse(50, base - 10, 4, 2, "peau_4")
    t.membre((44, base - 8), (cx + 14, base - 10), 1.5, 1.2, "terre_4")
    # creuset et malachite
    t.ellipse(10, base - 2, 6, 3, "pierre_1")
    t.ellipse(10, base - 3, 3, 1.5, "vegetation_3")
    fin(t, "sprites/camp/four_fondeur.png")


# ------------------------------------------------------------------ chantier
def chantier():
    t = toile(40, 32)
    w, h = 80, 64
    # armature de perches liées, matériaux au pied
    for x0, x1 in ((10, 34), (70, 46), (24, 40), (56, 40)):
        t.membre((x0, h - 4), (x1, 6), 1.4, 1.0, "terre_2")
        t.ligne((x0 - 1, h - 4), (x1 - 1, 6), "terre_3")
    t.ellipse(40, 9, 4, 3, "sable_1")
    t.membre((18, 30), (62, 30), 1.2, 1.2, "terre_2")
    for k in range(4):
        buche_bout(t, 8 + k * 6, h - 5, 3)
    galet(t, 66, h - 5, 5, 3.5)
    galet(t, 74, h - 4, 4, 3)
    t.poly([(40, h - 2), (50, h - 9), (56, h - 2)], "sable_2")
    fin(t, "sprites/camp/chantier.png")


# ------------------------------------------------------------------ icônes
def icone(chemin, dessin, taille=24):
    t = Toile(P, taille, taille)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def ic_camp(t):
    """Bouton du campement : hutte et feu."""
    t.poly([(2, 20), (11, 3), (20, 20)], "peau_3")
    t.poly([(2, 20), (11, 3), (8, 20)], "peau_2")
    t.poly([(9, 20), (11, 12), (13, 20)], "nuit_1")
    t.ligne((11, 3), (9, 0), "terre_3")
    t.ligne((11, 3), (13, 0), "terre_3")
    t.ellipse(19, 20, 3.5, 1.5, "pierre_1")
    t.poly([(17, 20), (21, 20), (19, 13)], "feu_1")
    t.poly([(18, 20), (20, 20), (19, 16)], "feu_2")


def ic_diriger(t):
    """Prendre la main : une main ouverte qui montre la direction."""
    t.ellipse(11, 14, 6, 6, "peau_4")
    t.membre((7, 12), (4, 4), 1.6, 1.3, "peau_4")
    t.membre((10, 10), (10, 2), 1.6, 1.3, "peau_4")
    t.membre((13, 10), (15, 3), 1.5, 1.2, "peau_4")
    t.membre((16, 12), (19, 7), 1.4, 1.1, "peau_4")
    t.membre((6, 16), (2, 13), 1.6, 1.3, "peau_4")
    t.ellipse(11, 15, 3, 3, "peau_5")
    t.rect(8, 19, 15, 23, "terre_2")


def ic_libre(t):
    """Libre : deux empreintes de pied."""
    for (x, y) in ((8, 15), (15, 7)):
        t.ellipse(x, y + 2, 2.6, 4, "sable_2")
        for k in range(4):
            t.ellipse(x - 2 + k * 1.4, y - 3.5 + abs(k - 1.5) * 0.6, 0.8, 0.8, "sable_2")


def ic_confirmer(t):
    t.ellipse(12, 12, 10, 10, "vegetation_2")
    t.membre((6, 12), (10, 17), 1.8, 1.8, "ciel_4")
    t.membre((10, 17), (18, 7), 1.8, 1.8, "ciel_4")


def ic_annuler(t):
    t.ellipse(12, 12, 10, 10, "fruit_1")
    t.membre((7, 7), (17, 17), 1.8, 1.8, "ciel_4")
    t.membre((17, 7), (7, 17), 1.8, 1.8, "ciel_4")


def ic_logement(t):
    """Places au camp : petite hutte (jauge de logement)."""
    t.poly([(2, 21), (12, 3), (22, 21)], "sable_2")
    t.poly([(2, 21), (12, 3), (9, 21)], "sable_1")
    t.ellipse(12, 18, 3, 4, "nuit_1")
    t.rect(9, 18, 15, 21, "nuit_1")


def ic_agriculture(t):
    """Branche Agriculture : épi de blé."""
    t.ligne((12, 23), (12, 6), "vegetation_3")
    for k in range(5):
        y = 6 + k * 3
        t.ellipse(9.5, y, 2, 1.4, "sable_2")
        t.ellipse(14.5, y + 1, 2, 1.4, "sable_3")
    t.ellipse(12, 3, 1.5, 2.5, "sable_2")
    t.membre((12, 17), (6, 13), 0.8, 0.5, "vegetation_3")


def ic_poisson_fume(t):
    t.ellipse(10, 11, 7, 3.5, "roux_3")
    t.ellipse(9, 10, 5, 1.5, "roux_4")
    t.poly([(16, 11), (19, 7), (19, 15)], "roux_2")
    t.px(5, 10, "nuit_1")
    for x in (8, 11, 14):
        t.ligne((x, 9), (x - 1, 13), "roux_2")
    t.ligne((3, 4), (17, 4), "terre_3")
    t.ligne((10, 4), (10, 8), "sable_1")


def ic_cuivre(t):
    """Galette de cuivre brut (lingot plano-convexe)."""
    t.ellipse(10, 12, 8, 5, "roux_3")
    t.ellipse(9, 11, 6, 3, "roux_4")
    t.ellipse(7, 10, 2.5, 1.2, "roux_5")
    t.px(13, 13, "vegetation_3")
    t.px(5, 13, "vegetation_3")


def icones():
    icone("ui/icone_camp.png", ic_camp)
    icone("ui/taches/diriger.png", ic_diriger)
    icone("ui/taches/libre.png", ic_libre)
    icone("ui/icone_confirmer.png", ic_confirmer)
    icone("ui/icone_annuler.png", ic_annuler)
    icone("ui/icone_logement.png", ic_logement)
    icone("ui/branche_agriculture.png", ic_agriculture)
    icone("ui/ressources/poisson_fume.png", ic_poisson_fume, 20)
    icone("ui/ressources/cuivre.png", ic_cuivre, 20)


BATIMENTS = [tas_bois, foyer_pierres, cadre_tanner, aire_taille, sechoir, fosse_reserve, hutte_herbes,
             hutte_mammouth, paroi_peinte, nasse, fumoir, champ, grenier, enclos, four_potier, puits,
             metier_tisser, palissade, menhir, tumulus, four_fondeur, chantier]


def tout():
    for f in BATIMENTS:
        f()
    icones()
    print("Assets du campement générés.")


if __name__ == "__main__":
    tout()
