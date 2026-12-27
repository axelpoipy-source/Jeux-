#!/usr/bin/env python3
"""Le siège façon Age of Empires (Axel, 25/12 : « une animation pour ouvrir la porte, une animation qui casse la
porte, que les murailles elles ont des points de vie ») :

- sprites/camp/pieux_brins_abimes.png : les huit pieux de la palissade, entamés (8), puis brisés (8), puis les
  moignons qui restent d'une brèche (8). Même case et même pied que pieux_brins.png.
- sprites/camp/porte_pieux_siege.png : la porte de pieux, de face (9 vues) puis de côté (9) : trois pas de
  l'ouverture, fendue, éventrée, trois images de sa chute, ce qu'il en reste à terre.
- sprites/guerre/belier.png : le bélier couvert sur ses roues ; une ligne par vue (profil, face, dos), et par ligne
  quatre images : au repos, tronc tiré en arrière, tronc lancé, roues tournées.
- sprites/guerre/echelle.png (portée, puis dressée : quatre pas), catapulte.png, bombarde.png, mêmes lignes ; pierre.png : elle vole ;
- ui/bataille/belier.png, echelles.png, catapulte.png, torche.png, discret.png et leurs versions _petit.

Usage : python3 outils/assets_siege.py [planche.png]
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets_palissade as A  # noqa: E402
import relief as R  # noqa: E402
from assets_campement import toile, uni  # noqa: E402
from moulins_relief import bois  # noqa: E402
from relief import V, boite, boule, cone, coupe  # noqa: E402

c = A.c
W, H = A.CASE


# ------------------------------------------------------------------ pieux
def entailler(im, rng, n):
    """Des coups de hache : le bois clair mis à nu, un trait sombre dessous."""
    for _ in range(n):
        x, y = rng.randrange(2, 7), rng.randrange(34, 88)
        for k in range(rng.randrange(3, 6)):
            for e, t in ((0, "sable_2"), (1, "sable_1"), (2, "roux_1")):
                q = (x + k, y + k // 2 + e)
                if q[0] < im.width and q[1] < im.height and im.getpixel(q)[3]:
                    im.putpixel(q, c(t))
    return im


def casser(im, bas, rng, dents=5):
    """Ne garde que ce qui est sous une cassure en dents de scie, bois clair à la cassure."""
    res = Image.new("RGBA", im.size, (0, 0, 0, 0))
    haut = [bas + rng.randrange(-dents, dents + 1) for _ in range(im.width)]
    for x in range(im.width):
        for y in range(max(0, haut[x]), im.height):
            p = im.getpixel((x, y))
            if p[3]:
                res.putpixel((x, y), c("sable_2" if y < haut[x] + 2 else "sable_1") if y < haut[x] + 4 else p)
    return A.cerner(res)


def brins_abimes():
    res = []
    for v, b in enumerate(A.brins()):
        rng = random.Random(710 + v)
        res.append(entailler(b.copy(), rng, 3 + v % 3))
    for v, b in enumerate(A.brins()):
        rng = random.Random(730 + v)
        im = entailler(b.copy(), rng, 4)
        res.append(casser(im, [34, 58, 22, 70, 44, 26, 62, 38][v], rng))
    for v, b in enumerate(A.brins()):
        rng = random.Random(750 + v)
        res.append(casser(b, [94, 86, 97, 90, 95, 84, 96, 91][v], rng, 3))
    return res


# ------------------------------------------------------------------ la porte
def coucher(im, u, axe):
    """Un battant qui bascule vers nous : sa hauteur se tasse autour du seuil et passe devant."""
    k = math.cos(u * math.pi * 0.62)
    h = im.height
    res = Image.new("RGBA", im.size, (0, 0, 0, 0))
    a = max(2, int(h * abs(k)))
    p = im.resize((im.width, a), Image.NEAREST)
    if k >= 0:
        res.alpha_composite(p, (0, axe - int(axe * abs(k))))
    else:
        p = p.transpose(Image.FLIP_TOP_BOTTOM).crop((0, a - int(axe * abs(k)) - int((h - axe) * abs(k)), im.width, a))
        res.alpha_composite(p.crop((0, 0, im.width, min(p.height, h - axe))), (0, axe))
    return res


def trouer(im, rng, trous, seuil):
    """Des planches éclatées : on voit au travers, le bord est du bois clair."""
    for _ in range(trous):
        cx, cy = rng.randrange(24, W - 24), seuil - rng.randrange(18, 58)
        r = rng.randrange(4, 8)
        for y in range(cy - r - 4, cy + r + 5):
            for x in range(cx - r, cx + r + 1):
                if not im.getpixel((x, y))[3]:
                    continue
                d = abs(x - cx) / r + abs(y - cy) / (r + 4) + rng.random() * 0.2
                if d < 0.75:
                    im.putpixel((x, y), (0, 0, 0, 0))
                elif d < 1.0:
                    im.putpixel((x, y), c("sable_2" if x < cx else "sable_1"))
    return im


def fendre(im, rng, n, seuil, x0, x1):
    for _ in range(n):
        x, y = rng.randrange(x0, x1), seuil - rng.randrange(34, 66)
        for k in range(rng.randrange(14, 30)):
            if rng.random() < 0.35:
                x += rng.choice((-1, 1))
            for e, t in ((0, "roux_1"), (1, "sable_2")):
                if 0 <= x + e < W and im.getpixel((x + e, y + k))[3]:
                    im.putpixel((x + e, y + k), c(t))
    return im


def planches(im, rng, cx, cy, n, large=34):
    """Des planches et des éclats jetés au sol."""
    p = Image.new("RGBA", im.size, (0, 0, 0, 0))
    for k in range(n):
        x, y = cx + rng.randrange(-large, large), cy + rng.randrange(-12, 16)
        long, pente = rng.randrange(14, 30), rng.choice((-0.45, -0.25, 0.0, 0.2, 0.4))
        for i in range(long):
            for e, t in enumerate(("terre_4", "terre_3", "terre_3", "terre_2", "terre_1")):
                q = (int(x + i - long / 2), int(y + i * pente + e))
                if 0 <= q[0] < W and 0 <= q[1] < H:
                    p.putpixel(q, c("sable_2" if i in (0, long - 1) else t))
    im.alpha_composite(A.cerner(p))


def porte_de_face():
    seuil, g, d, m = H - A.PIED, 10, 90, 50
    vides = lambda: Image.new("RGBA", A.CASE, (0, 0, 0, 0))

    def cadre(im, linteau=True):
        rng = random.Random(77)
        A.montant(im, g, seuil, rng)
        A.montant(im, d, seuil, rng)
        if linteau:
            A.linteau(im, g - 7, d + 7, seuil - 92, seuil - 92)
            A.ramure(im, m, seuil - 94)
        return im

    def battants(large, fuite):
        rng, im, r = random.Random(77), vides(), vides()
        A.vantail(im, g + 5, g + 5 + large, seuil - 1, 72, rng, fuite=fuite)
        A.vantail(r, W - d + 5, W - d + 5 + large, seuil - 1, 72, rng, fuite=fuite)
        im.alpha_composite(r.transpose(Image.FLIP_LEFT_RIGHT))
        return im

    res = [cadre(battants(l, f)) for l, f in ((31, 3), (25, 6), (19, 8))]
    ferme = vides()
    rng = random.Random(77)
    A.vantail(ferme, g + 5, m, seuil - 1, 72, rng)
    A.vantail(ferme, m + 1, d - 4, seuil - 1, 72, rng)
    fendue = fendre(ferme.copy(), random.Random(5), 5, seuil, 20, 80)
    eventree = trouer(fendre(fendue.copy(), random.Random(6), 5, seuil, 20, 80), random.Random(9), 4, seuil)
    res.append(cadre(fendue))
    res.append(cadre(eventree.copy()))
    for k, u in enumerate((0.3, 0.72, 1.0)):
        im = cadre(vides(), k == 0)
        if k:
            planches(im, random.Random(20), m, seuil - 40 + 26 * k, 3 + k)
        im.alpha_composite(coucher(eventree, u, seuil))
        res.append(im)
    fin = cadre(vides(), False)
    fin = casser_montant(fin, g, seuil)
    planches(fin, random.Random(31), m, seuil + 4, 11)
    res.append(fin)
    return res


def casser_montant(im, x, seuil):
    """Le montant de gauche est rompu à mi-hauteur."""
    rng = random.Random(3)
    for i in range(x - 9, x + 10):
        coupe_ = seuil - 58 + rng.randrange(-5, 6)
        for y in range(0, coupe_):
            if im.getpixel((i, y))[3]:
                im.putpixel((i, y), (0, 0, 0, 0))
        for y in range(coupe_, coupe_ + 3):
            if im.getpixel((i, y))[3]:
                im.putpixel((i, y), c("sable_2"))
    return im


def battant_de_cote(angle):
    """Le battant vu de côté, ouvert de « angle » degrés : un pan de planches qui tourne autour du montant du fond."""
    seuil, m = H - A.PIED, 50
    nord = seuil - 40
    a = math.radians(angle)
    long, large = 66 * math.cos(a), max(6, 32 * math.sin(a))
    im = Image.new("RGBA", A.CASE, (0, 0, 0, 0))
    n = int(large)
    for i in range(n):
        u = i / max(1, n - 1)
        bas = nord + 4 + long * u
        ton = ("terre_4", "terre_3", "terre_2")[0 if i % 7 == 0 else 2 if i % 7 == 6 else 1]
        for y in range(int(bas - 72), min(H, int(bas) + 1)):
            im.putpixel((m + 3 + i, y), c(ton))
        for h2 in (18, 52):
            for j in range(5):
                y = int(bas - h2 - j)
                if 0 <= y < H:
                    im.putpixel((m + 3 + i, y), c(["terre_1", "terre_2", "terre_2", "terre_3", "terre_4"][j]))
    return A.cerner(im)


def porte_de_cote(vues):
    seuil, m = H - A.PIED, 50
    nord = seuil - 40

    def fond(battant=None):
        im = Image.new("RGBA", A.CASE, (0, 0, 0, 0))
        A.montant(im, m, nord, random.Random(78))
        if battant is not None:
            im.alpha_composite(battant)
        return im

    res = [fond(battant_de_cote(a)) for a in (22, 45, 68)]
    for k in (4, 9):
        im, rng = vues[2].copy(), random.Random(40 + k)
        for _ in range(k):              # le chant de la porte, éclaté
            y = rng.randrange(nord - 40, H - 14)
            for j in range(rng.randrange(4, 9)):
                for x in range(m - 3, m + 4):
                    if im.getpixel((x, y + j))[3] and rng.random() < 0.8:
                        im.putpixel((x, y + j), c("sable_2" if x < m else "roux_1") if k == 4 or j < 2 else (0, 0, 0, 0))
        res.append(im)
    for k, a in enumerate((35, 70, 88)):
        im = fond()
        b = battant_de_cote(a)
        planches(im, random.Random(50), m + 14, seuil, 2 + 2 * k, 24)
        if k < 2:
            im.alpha_composite(b, (0, 6 * k))
        res.append(im)
    im = fond()
    planches(im, random.Random(51), m + 4, seuil, 11, 30)
    res.append(im)
    return res


# ------------------------------------------------------------------ le bélier
def belier(tronc, tour):
    """Une charpente sur quatre roues pleines, un toit de peaux tendues, un tronc ferré pendu dessous. x : l'avant."""
    sc = R.Scene()
    cuir = toile((116, 90, 68), None, 15, 4)
    for x in (-34, 34):
        for y in (-17, 17):
            sc.plus(cone((x, y, 7), (x, y * 0.96, 34), 1.9, 1.6), bois(axe=2, large=9))
    for y in (-17, 17):
        sc.plus(cone((-42, y, 11), (42, y, 11), 2.2), bois(axe=0, large=9))
        for x in (-28, 28):                                  # roues pleines, trois planches
            sc.plus(cone((x, y * 1.16, 9.4), (x, y * 1.30, 9.4), 9.0), uni((104, 74, 50), 1))
            sc.plus(coupe(cone((x, y * 1.2, 9.4), (x, y * 1.38, 9.4), 7.8), ((x, y * 1.36, 0), (0, math.copysign(1, y), 0))), bois((136, 98, 64), axe=0, large=5))
            a = math.radians(tour)
            sc.plus(cone((x - 7 * math.cos(a), y * 1.38, 9.4 - 7 * math.sin(a)), (x + 7 * math.cos(a), y * 1.38, 9.4 + 7 * math.sin(a)), 1.0), uni((92, 64, 44)))
            sc.plus(boule((x, y * 1.42, 9.4), (2.4, 1.8, 2.4)), uni((168, 128, 78)))
    n = math.hypot(16, 21)
    toit = coupe(boite((0, 0, 42), (44, 24, 17)), ((0, 0, 55), (0, 16 / n, 21 / n)), ((0, 0, 55), (0, -16 / n, 21 / n)))
    creux = coupe(boite((0, 0, 38), (46, 24, 17)), ((0, 0, 51.5), (0, 16 / n, 21 / n)), ((0, 0, 51.5), (0, -16 / n, 21 / n)))
    sc.plus(R.moins(toit, creux), cuir)
    sc.plus(cone((-46, 0, 55), (46, 0, 55), 1.9), bois(axe=0, large=9))
    for x in (-43, -15, 15, 43):                              # les chevrons serrent les peaux
        for s in (-1, 1):
            sc.plus(cone((x, 0, 56), (x, s * 23, 38.6), 1.3), bois(axe=1, large=9))
    sc.plus(cone((-44 + tronc, 0, 23), (46 + tronc, 0, 23), 5.2, 5.8), bois((128, 90, 58), axe=0, large=8))
    sc.plus(cone((45 + tronc, 0, 23), (53 + tronc, 0, 23), 6.6, 6.0), uni((176, 128, 70), 2))
    sc.plus(cone((53 + tronc, 0, 23), (60 + tronc, 0, 23), 5.6, 2.2), uni((206, 160, 92), 2))
    for x in (-24, 24):
        sc.plus(cone((x + tronc * 0.85, 0, 28), (x, 0, 52), 0.8), uni((196, 172, 128)))
    return sc


IMAGES = ((0, 0), (-14, 0), (13, 0), (0, 45))


def feuille_belier():
    cadre, pied = (152, 100), (76, 80)
    f = Image.new("RGBA", (cadre[0] * 4, cadre[1] * 3), (0, 0, 0, 0))
    for l, yaw in enumerate((0, 90, -90)):
        for k, (t, r) in enumerate(IMAGES):
            im = R.rendre(belier(t, r), cadre, ((0, 0, 0), pied), yaw=yaw, pitch=32)
            f.paste(im, (k * cadre[0], l * cadre[1]))
    return f


# ------------------------------------------------------------------ les échelles et la catapulte
def echelle(angle, long=112):
    """Deux montants et leurs barreaux liés, du pied (l'origine) au sommet, penchés vers l'avant (x)."""
    sc = R.Scene()
    a = math.radians(angle)
    dx, dz = math.cos(a), math.sin(a)
    for y in (-9, 9):
        sc.plus(cone((0, y, 1), (long * dx, y * 0.86, long * dz), 1.9, 1.5), bois((150, 110, 70), axe=2 if angle > 45 else 0, large=9))
    n = 11
    for k in range(n):
        u = (k + 0.7) / n * long
        sc.plus(cone((u * dx, -10, u * dz), (u * dx, 10, u * dz), 1.3), bois((172, 130, 84), axe=1, large=9))
        for y in (-9, 9):
            sc.plus(boule((u * dx, y * (1 - 0.14 * u / long), u * dz), (2.2, 2.2, 2.2)), uni((196, 172, 128)))
    return sc


ANGLES = (4, 30, 54, 70)                         # portée, puis dressée contre le mur


def feuille_echelle():
    cadre, pied = (240, 160), (120, 128)
    f = Image.new("RGBA", (cadre[0] * 4, cadre[1] * 3), (0, 0, 0, 0))
    for l, yaw in enumerate((0, 90, -90)):
        for k, a in enumerate(ANGLES):
            f.paste(R.rendre(echelle(a), cadre, ((0, 0, 0), pied), yaw=yaw, pitch=32), (k * cadre[0], l * cadre[1]))
    return f


def catapulte(tire, tour):
    """Le lance-pierres des ingénieurs grecs : deux bras pris dans des écheveaux de cordes tordues, une corde, une glissière.
    tire : 0 (bras détendus) à 1 (corde tendue, la pierre dans la glissière). x : l'avant."""
    sc = R.Scene()
    b1, b2, corde = (136, 98, 64), (158, 116, 74), uni((206, 184, 140))
    for y in (-15, 15):
        sc.plus(cone((-34, y, 12), (30, y, 12), 2.4), bois(b1, axe=0, large=9))
        for x in (-24, 22):
            sc.plus(cone((x, y * 1.12, 9.4), (x, y * 1.30, 9.4), 9.0), uni((104, 74, 50), 1))
            sc.plus(coupe(cone((x, y * 1.16, 9.4), (x, y * 1.40, 9.4), 7.8), ((x, y * 1.38, 0), (0, math.copysign(1, y), 0))), bois(b1, axe=0, large=5))
            a = math.radians(tour)
            sc.plus(cone((x - 7 * math.cos(a), y * 1.40, 9.4 - 7 * math.sin(a)), (x + 7 * math.cos(a), y * 1.40, 9.4 + 7 * math.sin(a)), 1.0), uni((92, 64, 44)))
    for x in (-30, 0, 26):
        sc.plus(cone((x, -17, 12), (x, 17, 12), 2.0), bois(b1, axe=1, large=9))
    for y in (-13, 13):                          # le chevalet qui porte la glissière
        sc.plus(cone((14, y, 13), (8, y * 0.35, 33), 2.0), bois(b2, axe=2, large=9))
        sc.plus(cone((-22, y, 13), (-24, y * 0.35, 21), 2.0), bois(b2, axe=2, large=9))
    pente = 0.36
    z = lambda x: 31 + (x - 8) * pente
    sc.plus(cone((-46, 0, z(-46)), (28, 0, z(28)), 3.4), bois(b2, axe=0, large=7))
    for y in (-3.4, 3.4):
        sc.plus(cone((-44, y, z(-44) + 3), (28, y, z(28) + 3), 1.2), bois(b1, axe=0, large=9))
    sc.plus(cone((-42, -10, z(-42)), (-42, 10, z(-42)), 1.8), bois(b1, axe=1, large=9))      # le treuil
    for s in (-1, 1):
        sc.plus(cone((-42, s * 10, z(-42) - 5), (-42, s * 10, z(-42) + 5), 1.1), uni((172, 130, 84)))
    xa, za = 22, z(22) + 3
    for h in (-12, 12):                          # le cadre et ses deux écheveaux
        sc.plus(boite((xa, 0, za + h), (3.2, 23, 2.2)), bois(b1, axe=1, large=8))
    for y in (-22, -8, 8, 22):
        sc.plus(boite((xa, y, za), (2.6, 1.6, 12)), bois(b2, axe=2, large=8))
    for y in (-15, 15):
        sc.plus(cone((xa, y, za - 13), (xa, y, za + 13), 3.6), toile((196, 172, 128), None, 3, 2, 2))
        for h in (-15, 15):
            sc.plus(cone((xa, y, za + h - 1), (xa, y, za + h + 1), 4.6), uni((176, 128, 70), 2))
    a = math.radians(lerp(12, 62, tire))
    bouts = []
    for s in (-1, 1):
        p = (xa - 30 * math.sin(a), s * (15 + 30 * math.cos(a)), za - 4 * tire)
        sc.plus(cone((xa, s * 15, za), p, 2.4, 1.7), bois(b2, axe=1, large=8))
        bouts.append(p)
    milieu = (lerp(bouts[0][0], -34, tire), 0, z(lerp(bouts[0][0], -34, tire)) + 5)
    for p in bouts:
        sc.plus(cone(p, milieu, 0.8), corde)
    if tire > 0.5:
        sc.plus(boule((milieu[0] + 5, 0, milieu[2] + 2), (5.2, 5.2, 5.2)), uni((150, 146, 138), 3))
    return sc


def lerp(a, b, u):
    return a + (b - a) * u


TIRS = ((0.0, 0), (1.0, 0), (0.15, 0), (0.0, 45))


def feuille_catapulte():
    cadre, pied = (152, 124), (76, 92)
    f = Image.new("RGBA", (cadre[0] * 4, cadre[1] * 3), (0, 0, 0, 0))
    for l, yaw in enumerate((0, 90, -90)):
        for k, (t, r) in enumerate(TIRS):
            f.paste(R.rendre(catapulte(t, r), cadre, ((0, 0, 0), pied), yaw=yaw, pitch=32), (k * cadre[0], l * cadre[1]))
    return f


def trebuchet(tire, tour):
    """La grande balance des sièges du Moyen Âge : une verge sur deux chevalets, une huche pleine de pierres au bout court,
    une fronde au bout long. tire : 1 (verge abattue, prête) à 0 (la pierre est partie). x : l'avant."""
    sc = R.Scene()
    b1, b2, corde = (126, 90, 62), (156, 116, 76), uni((206, 184, 140))
    for y in (-15, 15):
        sc.plus(cone((-44, y, 9), (34, y, 9), 2.6), bois(b1, axe=0, large=9))
        for x in (-34, 26):
            sc.plus(cone((x, y * 1.14, 7.5), (x, y * 1.30, 7.5), 7.2), uni((104, 74, 50), 1))
            sc.plus(coupe(cone((x, y * 1.18, 7.5), (x, y * 1.42, 7.5), 6.2), ((x, y * 1.40, 0), (0, math.copysign(1, y), 0))), bois(b1, axe=0, large=5))
            a = math.radians(tour)
            sc.plus(cone((x - 5.4 * math.cos(a), y * 1.42, 7.5 - 5.4 * math.sin(a)), (x + 5.4 * math.cos(a), y * 1.42, 7.5 + 5.4 * math.sin(a)), 1.0), uni((92, 64, 44)))
        for x in (-22, 26):                      # le chevalet, deux jambes et une croix
            sc.plus(cone((x, y, 9), (4, y * 0.82, 50), 2.3), bois(b2, axe=2, large=9))
        sc.plus(cone((-12, y * 0.94, 25), (17, y * 0.94, 25), 1.6), bois(b1, axe=0, large=9))
    for x in (-42, -10, 32):
        sc.plus(cone((x, -17, 9), (x, 17, 9), 2.0), bois(b1, axe=1, large=9))
    sc.plus(cone((4, -15, 50), (4, 15, 50), 1.8), uni((112, 108, 114)))
    a = math.radians(lerp(97, 214, tire))
    d = (math.cos(a), math.sin(a))
    haut, bas = (4 + 50 * d[0], 0, 50 + 50 * d[1]), (4 - 15 * d[0], 0, 50 - 15 * d[1])
    sc.plus(cone(bas, haut, 3.4, 1.7), bois(b2, axe=0, large=8))
    for k in (0.12, 0.3, 0.5, 0.7):              # la verge est frettée de cordes
        p, q = ([lerp(bas[i], haut[i], k + e) for i in range(3)] for e in (0, 0.03))
        sc.plus(cone(p, q, 3.7 - k * 1.5), corde)
    c = (bas[0], 0, bas[2] - 15)                 # la huche pend toujours droite
    for y in (-7, 7):
        sc.plus(cone((bas[0], y * 0.5, bas[2]), (c[0], y, c[2] + 8), 1.2), uni((112, 108, 114)))
    sc.plus(boite(c, (9.5, 9, 8.5)), bois(b1, axe=0, large=5))
    for x, y, r in ((-4, -4, 4.4), (4, -3, 4.0), (0, 4, 4.8), (5, 5, 3.4), (-5, 5, 3.6)):
        sc.plus(boule((c[0] + x, y, c[2] + 8.5), (r, r, r)), uni((150, 146, 138), 3))
    if tire > 0.5:
        sc.plus(boite((-22, 0, 9.5), (24, 5, 1.2)), bois(b2, axe=0, large=5))            # l'auge où glisse la pierre
        p = (-6, 0, 15)
        for y in (-3, 3):
            sc.plus(cone(haut, (p[0], y, p[2] - 2), 0.8), corde)
        sc.plus(boule(p, (5.4, 5.4, 5.4)), uni((150, 146, 138), 3))
    else:
        for y in (-2, 2):
            sc.plus(cone(haut, (haut[0] + (18 if tire > 0.1 else -2), y, haut[2] + (6 if tire > 0.1 else -20)), 0.7), corde)
    return sc


def feuille_trebuchet():
    cadre, pied = (152, 156), (76, 124)
    f = Image.new("RGBA", (cadre[0] * 4, cadre[1] * 3), (0, 0, 0, 0))
    for l, yaw in enumerate((0, 90, -90)):
        for k, (t, r) in enumerate(((0.0, 0), (1.0, 0), (0.15, 0), (0.0, 45))):
            f.paste(R.rendre(trebuchet(t, r), cadre, ((0, 0, 0), pied), yaw=yaw, pitch=32), (k * cadre[0], l * cadre[1]))
    return f


def icone_trebuchet(cote):
    return R.rendre(trebuchet(1.0, 0), (cote, cote), ((-2, 0, 34), (cote / 2, cote / 2)), yaw=28, pitch=22, echelle=0.44 * cote / 48)


def bombarde(etat, tour):
    """Un tube de barres de fer cerclées, sur un affût de chêne à quatre petites roues pleines. x : l'avant.
    etat : 0 chargée, 1 la mèche brûle, 2 le coup est parti (le tube a reculé)."""
    sc = R.Scene()
    b1, b2 = (126, 90, 62), (148, 108, 70)
    recul = -5 if etat == 2 else 0
    for y in (-13, 13):
        sc.plus(boite((-3, y, 13), (39, 3.2, 4.2)), bois(b1, axe=0, large=8))
        for x in (-28, 22):
            sc.plus(cone((x, y * 1.34, 8), (x, y * 1.48, 8), 7.6), uni((104, 74, 50), 1))
            sc.plus(coupe(cone((x, y * 1.38, 8), (x, y * 1.62, 8), 6.4), ((x, y * 1.58, 0), (0, math.copysign(1, y), 0))), bois(b1, axe=0, large=5))
            a = math.radians(tour)
            sc.plus(cone((x - 5.6 * math.cos(a), y * 1.62, 8 - 5.6 * math.sin(a)), (x + 5.6 * math.cos(a), y * 1.62, 8 + 5.6 * math.sin(a)), 1.0), uni((92, 64, 44)))
    for x in (-34, -10, 14, 32):
        sc.plus(boite((x, 0, 14), (3.4, 15, 3)), bois(b2, axe=1, large=8))
    sc.plus(boite((-39, 0, 24), (3, 13, 14)), bois(b2, axe=2, large=7))           # le heurtoir, qui retient le recul
    for y in (-8, 8):
        sc.plus(cone((-54, y * 1.2, 8), (-40, y, 30), 2.0), bois(b1, axe=0, large=9))
    fer, clair = (100, 98, 110), (132, 130, 142)
    z = lambda x: 27 + (x + 36) * 0.10
    p = lambda x: (x + recul, 0, z(x))
    sc.plus(R.tube(p(-34), p(-8), 7.4), uni(fer, 2))                               # la chambre, plus étroite
    sc.plus(R.moins(R.tube(p(-8), p(48), 11.4), R.tube(p(14), p(60), 7.6)), uni(fer, 2))
    for x in (-33, -25, -17):
        sc.plus(R.tube(p(x - 1.6), p(x + 1.6), 9.0), uni(clair, 2))
    for x in (-6, 4, 14, 24, 34):
        sc.plus(R.tube(p(x - 1.6), p(x + 1.6), 13.0), uni(clair, 2))
    sc.plus(R.moins(R.tube(p(44), p(49), 13.8), R.tube(p(14), p(60), 7.6)), uni(clair, 2))
    sc.plus(R.tube(p(12), p(15), 10), uni((34, 28, 36)))                           # le fond noir du tube
    if etat < 2:
        sc.plus(boule(p(43), (7.2, 7.2, 7.2)), uni((170, 164, 152), 3))            # le boulet de pierre
    if etat == 1:
        x, _, h = p(-22)
        sc.plus(boule((x, 0, h + 11.5), (2.6, 2.6, 3.4)), uni((248, 190, 92)))
    return sc


COUPS = ((0, 0), (1, 0), (2, 0), (0, 45))


def feuille_bombarde():
    cadre, pied = (152, 124), (76, 92)
    f = Image.new("RGBA", (cadre[0] * 4, cadre[1] * 3), (0, 0, 0, 0))
    for l, yaw in enumerate((0, 90, -90)):
        for k, (e, r) in enumerate(COUPS):
            f.paste(R.rendre(bombarde(e, r), cadre, ((0, 0, 0), pied), yaw=yaw, pitch=32), (k * cadre[0], l * cadre[1]))
    return f


def fumee_bombarde():
    """Le nuage de poudre : sept images, il enfle, puis se troue et s'éclaircit. Volutes rondes, blanc cassé."""
    import random
    cote, n = 112, 7
    f = Image.new("RGBA", (cote * n, cote), (0, 0, 0, 0))
    rng = random.Random(1420)
    volutes = [(rng.uniform(0, math.tau), rng.uniform(0.1, 1.0), rng.uniform(0.7, 1.25)) for _ in range(15)]
    volutes.sort(key=lambda v: math.sin(v[0]) * v[1])                              # les plus basses devant
    tons = [(112, 108, 116), (150, 146, 150), (186, 182, 180), (214, 210, 204), (234, 230, 222)]
    yy, xx = np.mgrid[0:cote, 0:cote]
    for k in range(n):
        u = k / (n - 1)
        large, rayon = lerp(8, 30, u ** 0.5), lerp(12, 20, min(1, u * 2)) * (1 - 0.5 * max(0, u - 0.5))
        h = np.full((cote, cote), -1.0)
        for a, d, r in volutes:
            x, y, q = 56 + math.cos(a) * d * large, 56 + math.sin(a) * d * large * 0.8, rayon * r
            z = 1 - ((xx - x) ** 2 + (yy - y) ** 2) / (q * q)
            lum = np.sqrt(np.maximum(z, 0)) * 0.42 - ((xx - x) * 0.45 + (yy - y) * 0.75) / q * 0.5 + 0.3
            h = np.where(z > 0, np.maximum(lum, 0.01), h)
        trou = R.bruit(np.stack([xx.ravel(), yy.ravel(), np.full(xx.size, 7.0 * k)], 1).astype(np.float32), 9.0, 3).reshape(cote, cote)
        plein = (h > 0) & (trou > max(0.0, u - 0.35) * 0.95)
        i = np.clip((h * 5.2).astype(int), 0, 4)
        im = np.zeros((cote, cote, 4), np.uint8)
        im[..., :3] = np.array(tons, np.uint8)[i]
        im[..., 3] = plein * 255
        f.paste(Image.fromarray(im), (k * cote, 0))
    return R.pp.quantifier(f)


def icone_bombarde(cote):
    return R.rendre(bombarde(0, 0), (cote, cote), ((0, 0, 22), (cote / 2, cote / 2)), yaw=32, pitch=26, echelle=0.44 * cote / 48)


def pierre():
    """La pierre qui vole, taillée ronde : quatre faces, elle tourne."""
    f = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    for k in range(4):
        sc = R.Scene()
        a = k * math.pi / 2
        sc.plus(boule((0, 0, 0), (5.6, 5.4, 5.2)), uni((150, 146, 138), 3))
        sc.plus(boule((3 * math.cos(a), -3, 3 * math.sin(a)), (3.2, 3.2, 3.2)), uni((172, 168, 158), 4))
        f.paste(R.rendre(sc, (16, 16), ((0, 0, 0), (8, 8)), pitch=20), (k * 16, 0))
    return f


def icone_echelle(cote):
    e = cote / 48
    sc = R.Scene()
    for y in (-7, 7):
        sc.plus(cone((0, y, -21), (0, y * 0.9, 21), 2.0, 1.7), bois((150, 110, 70), axe=2, large=9))
    for k in range(5):
        sc.plus(cone((0, -8, -16 + 8 * k), (0, 8, -16 + 8 * k), 1.6), bois((190, 146, 94), axe=1, large=9))
    return R.rendre(sc, (cote, cote), ((0, 0, 0), (cote / 2, cote / 2)), yaw=62, pitch=14, echelle=e)


def icone_catapulte(cote):
    return R.rendre(catapulte(1.0, 0), (cote, cote), ((-6, 0, 28), (cote / 2, cote / 2)), yaw=34, pitch=26, echelle=0.46 * cote / 48)


# ------------------------------------------------------------------ les icônes
def rendu_icone(sc, cote, centre, yaw=0.0, pitch=20.0, echelle=1.0):
    return R.rendre(sc, (cote, cote), (centre, (cote / 2, cote * 0.62)), yaw=yaw, pitch=pitch, echelle=echelle)


def flamme(im, x, y, h):
    """Une flamme en goutte, dessinée au pixel : le seul orange de l'icône."""
    for j in range(h):
        u = j / (h - 1)                      # 0 au pied
        demi = h * 0.30 * math.sin(min(1.0, u * 1.9 + 0.35) * math.pi / 2) * (1 - u) ** 0.62 + 0.4
        cx = x + math.sin(u * 4.2) * h * 0.05
        for i in range(-int(demi) - 1, int(demi) + 2):
            e = abs(i) / demi
            if e <= 1.0:
                t = "feu_2" if e < 0.42 and u < 0.6 else "feu_1" if e < 0.78 and u < 0.85 else "feu_3"
                q = (int(round(cx + i)), int(round(y - j)))
                if 0 <= q[0] < im.width and 0 <= q[1] < im.height:
                    im.putpixel(q, c(t))


def icone_torche(cote):
    e = cote / 48
    sc = R.Scene()
    sc.plus(cone((-9, 0, -14), (4, 0, 8), 2.0, 2.6), bois(axe=2, large=9))
    sc.plus(cone((3, 0, 6), (7, 0, 13), 4.2, 4.8), toile((176, 150, 108), None, 3, 2, 2))
    im = rendu_icone(sc, cote, (0, 0, 0), echelle=e)
    flamme(im, 31 * e, 21 * e, int(20 * e))
    return im


def icone_discret(cote):
    """Des traces de pas étouffées dans l'herbe : on avance à pas de loup."""
    e = cote / 48
    sc = R.Scene()
    for i, (x, y) in enumerate(((-8, -10), (7, 0), (-6, 11))):
        g = "p%d" % i
        sc.plus(boule((x, y, 0), (4.2, 5.6, 2.2)), uni((150, 112, 78), i), 2.0, g)
        sc.plus(boule((x, y - 8, 0), (3.2, 3.4, 2.0)), uni((150, 112, 78), i), 2.0, g)
        for k in range(4):
            sc.plus(boule((x - 4 + k * 2.6, y + 6.6 - abs(k - 1.2) * 0.8, 0), (1.3, 1.6, 1.6)), uni((168, 128, 90), i))
    return R.rendre(sc, (cote, cote), ((0, 0, 0), (cote / 2, cote / 2)), pitch=72, echelle=e * 1.15)


def icone_belier(cote):
    return R.rendre(belier(6, 0), (cote, cote), ((4, 0, 26), (cote / 2, cote / 2)), yaw=28, pitch=22, echelle=0.41 * cote / 48)


def main():
    rels = []

    def garder(im, rel):
        im.info["fine"] = True
        A.sauver(im, rel)
        rels.append(rel)

    b = brins_abimes()
    A.feuille(b, "sprites/camp/pieux_brins_abimes.png")
    p = porte_de_face() + porte_de_cote(A.vues())
    A.feuille(p, "sprites/camp/porte_pieux_siege.png")
    garder(feuille_belier(), "sprites/guerre/belier.png")
    garder(feuille_echelle(), "sprites/guerre/echelle.png")
    garder(feuille_catapulte(), "sprites/guerre/catapulte.png")
    garder(feuille_trebuchet(), "sprites/guerre/trebuchet.png")
    garder(feuille_bombarde(), "sprites/guerre/bombarde.png")
    garder(fumee_bombarde(), "sprites/guerre/fumee_bombarde.png")
    garder(pierre(), "sprites/guerre/pierre.png")
    for nom, f in (("belier", icone_belier), ("echelles", icone_echelle), ("catapulte", icone_catapulte), ("trebuchet", icone_trebuchet), ("bombarde", icone_bombarde), ("torche", icone_torche), ("discret", icone_discret)):
        garder(f(48), "ui/bataille/%s.png" % nom)
        garder(f(32), "ui/bataille/%s_petit.png" % nom)
    chemin = os.path.join(A.__file__ and os.path.dirname(os.path.abspath(A.__file__)), "..", "data", "palettes", "antiquite.json")
    d = json.load(open(chemin, encoding="utf-8"))
    d["assets"] = sorted(set(d["assets"]) | set(rels))
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    R.pp.declarer(rels)
    print(len(rels) + 2, "feuilles")


if __name__ == "__main__":
    main()
