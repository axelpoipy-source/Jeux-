#!/usr/bin/env python3
"""Pirogue et radeau vus de trois quarts, avec ou sans voile (critique du 24/12, remarque 12, validée par
Axel) : une vraie coque creusée, son bord avant passe devant les jambes du rameur assis dedans ; la voile de
lin rayée de garance se gonfle et bat un peu (4 images).

Sorties : sprites/navigation/<pirogue|radeau>[_voile].png, 4 images par feuille, rangée 0 derrière le
personnage, rangée 1 devant lui ; le milieu bas du cadre, remonté de « pied » px, est sous ses pieds
(data/carte/generation.json « navigation » « coques »). Usage : python3 outils/barque_relief.py [--essai planche.png]
"""
import json
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import relief as R
from relief import V, boite, boule, chaine, cone, coupe, tube
from moulins_relief import uni

pp = R.pp
NB = 4
CADRE, PIED = (144, 128), 30
SAUF = ((234, 169, 119), (222, 148, 103), (249, 217, 118), (212, 199, 107), (214, 203, 149))


def bois_long(base, g=1):
    """Tronc creusé à l'herminette : veines dans la longueur, petites facettes."""
    base = V(*base)

    def m(p, N, lum):
        v = R.bruit(p, (11, 1.5, 1.5), g)
        f = R.bruit(p, (3.2, 2.6, 2.6), g + 4)
        c = base * (0.82 + 0.36 * v)[:, None]
        c = np.where((v < 0.27)[:, None], base * 0.6, c)
        return c.astype(np.float32), lum + (f - 0.5) * 0.16
    return m


def largeur(x, l, b):
    """Demi-largeur de la coque à l'abscisse x : pleine au milieu, effilée aux bouts."""
    return b * np.sqrt(np.clip(1 - np.abs(x / l) ** 1.9, 0, 1))


def coque(cx, l=48.0, b=12.0, creux=11.0, bord=2.3):
    """Coque creusée : dehors rond, bouts relevés, dedans évidé. Le fond intérieur est à z = 0."""
    def galbe(p):
        x = p[:, 0] - cx
        releve = 6.5 * np.abs(x / l) ** 3.2
        return x, releve

    def dehors(p):
        x, rl = galbe(p)
        w = largeur(x, l, b) + 0.01
        z = p[:, 2] - rl
        haut = z - creux * 0.62
        r = np.sqrt((p[:, 1] / w) ** 2 + (np.minimum(0, z - creux * 0.62) / creux) ** 2)
        return np.maximum(np.maximum((r - 1) * np.minimum(w, creux) * 0.8, haut), np.abs(x) - l)

    def dedans(p):
        x, rl = galbe(p)
        w = np.maximum(0.01, largeur(x, l - 5, b - bord))
        z = p[:, 2] - rl
        r = np.sqrt((p[:, 1] / w) ** 2 + (np.minimum(0, z - creux * 0.62) / (creux * 0.72)) ** 2)
        return np.maximum((r - 1) * np.minimum(w, creux) * 0.8, np.abs(x) - l + 5)
    return dehors, dedans


def greement(s, x, z, t, h=70, demi=22.0):
    """Mât, vergue, écoutes et voile gonflée vers l'avant."""
    bat = 0.7 * np.sin(2 * np.pi * t)
    s.plus(cone((x, 0, z), (x, 0, z + h + 5), 1.7, 1.1), uni((104, 72, 50), 0.2, (1.5, 1.5, 6), 2))
    ang = 52                                             # la toile s'offre à l'œil autant qu'au vent
    m = R.rot("z", ang)
    u, w = m @ V(0, 1, 0), m @ V(1, 0, 0)                # en travers ; sous le vent
    o = V(x, 0, z) + w * 1.8
    s.plus(cone(tuple(o + u * (demi + 2) + V(0, 0, h)), tuple(o - u * (demi + 2) + V(0, 0, h + 1.5)), 1.25), uni((112, 78, 54), 0.2, 2, 3))
    bas = 24.0

    def voile(p):
        q = p - o
        a, b, zz = q @ u, q @ w, (q[:, 2] - bas) / (h - bas)
        k = np.clip(zz, 0, 1)
        dw = demi * (0.94 + 0.06 * k)
        ventre = (10.5 + bat) * np.sin(np.pi * np.clip(0.06 + 0.90 * (1 - k), 0, 1)) ** 0.8 * (1 - 0.55 * (a / dw) ** 2)
        ourlet = 2.2 * (1 - (a / dw) ** 2)              # le bas de la toile remonte au milieu
        d = np.maximum(np.abs(b - ventre) * 0.62 - 0.55, np.abs(a) - dw)
        return np.maximum(d, np.maximum(bas + ourlet - q[:, 2], q[:, 2] - h) * 0.9)

    def lin(p, N, lum):
        q = p - o
        a, zz = q @ u, (q[:, 2] - bas) / (h - bas)
        c = np.tile(V(212, 200, 174), (len(p), 1)) * (0.93 + 0.14 * R.bruit(np.stack([a, q[:, 2], a * 0], 1), (2, 5, 2), 4))[:, None]
        c = np.where((np.abs((a + 200) % 9.2 - 4.6) < 0.42)[:, None], V(176, 158, 130), c)                     # coutures des lés
        c = np.where(((zz > 0.40) & (zz < 0.53))[:, None], V(132, 48, 46), c)                                   # raie de garance
        c = np.where(((zz > 0.565) & (zz < 0.60))[:, None], V(132, 48, 46), c)
        c = np.where(((zz > 0.965) | (zz < 0.07))[:, None], V(168, 148, 118), c)
        pli = 0.05 * np.sin(a * 0.9 + 3 * zz)
        return c.astype(np.float32), 0.30 + 0.66 * lum + pli
    s.plus(voile, lin)
    corde = (150, 128, 96)
    for c in (-1, 1):
        coin = o + u * demi * 0.94 * c + V(0, 0, bas)
        s.plus(cone(tuple(coin), (x - 13, 7.0 * c, z + 7), 0.55), corde)
    s.plus(cone((x, 0, z + h + 3), (x + 21, 0, z + 9), 0.5), corde)
    s.plus(cone((x, 0, z + h + 3), (x - 32, 0, z + 9), 0.5), corde)
    s.plus(boule((x, 0, z + h + 1), 1.9), corde)


def pirogue(voile, t, devant):
    s = R.Scene()
    cx = 15 if voile else 3                             # sous voile le barreur est à l'arrière
    dehors, dedans = coque(cx)
    ext, inte = bois_long((112, 76, 50), 1), bois_long((92, 62, 44), 6)

    def matiere(p, N, lum):
        c, l = ext(p, N, lum)
        c2, l2 = inte(p, N, lum)
        d = dedans(p) < 0.35
        rl = 6.5 * np.abs((p[:, 0] - cx) / 48) ** 3.2
        lisse = (p[:, 2] - rl > 6.0) & (N[:, 2] > 0.55)
        c = np.where(d[:, None], c2, c)
        l = np.where(d, l2 * 0.82, l)
        c = np.where(lisse[:, None], V(162, 118, 78) * (0.9 + 0.2 * R.bruit(p, (6, 1.5, 1.5), 9))[:, None], c)
        mouille = np.clip((-0.6 - p[:, 2] + rl) / 3, 0, 1)[:, None]                 # bois mouillé près de l'eau
        return (c * (1 - 0.4 * mouille)).astype(np.float32), l
    eau = -4.6
    s.plus(coupe(R.moins(dehors, dedans), ((0, 0, eau), (0, 0, -1))), matiere)
    for x in ((-21, 27) if voile else (-20, 24)):       # bancs
        w = float(largeur(np.float32(x - cx), 43, 9.9))
        s.plus(boite((x, 0, 4.2), (2.3, w, 0.8)), uni((140, 100, 66), 0.2, (1.5, 6, 2), 3))
    if voile:
        s.plus(boite((22, 0, 1.5), (3.4, 6, 1.6)), uni((98, 68, 48), 0.2, 2))        # emplanture
        greement(s, 22, 1.0, t)
        # aviron de gouverne, à l'arrière
        s.plus(cone((-10, -8, 17), (-36, -14, -3.5), 0.95), uni((134, 96, 62), 0.2, 2))
        s.plus(coupe(boule((-37, -14.2, -3.6), (5.0, 1.0, 2.6), R.rot("y", -40)), ((0, 0, eau), (0, 0, -1))), uni((134, 96, 62), 0.2, 2))
    garde = None
    if devant:
        garde = lambda p: (p[:, 1] < -(largeur(p[:, 0] - cx, 48, 12) - 3.6)) & (np.abs(p[:, 1]) < 12.4) & (dehors(p) < 0.4)
    return rendu(s, garde, (0, -3.5, -3.5))


def radeau(voile, t, devant):
    if devant:
        return Image.new("RGBA", CADRE)
    s = R.Scene()
    cx = 12 if voile else 3
    for k in range(7):
        y = -15.6 + 5.2 * k
        g, d = cx - 34 - 3 * R.hasard(k, 1, 3), cx + 34 + 4 * R.hasard(k, 2, 3)
        cour = bois_long(((112, 80, 56), (124, 88, 60), (100, 72, 54))[k % 3], k)
        bout = lambda p, N, lum, c=cour: (np.where((np.abs(N[:, 0]) > 0.7)[:, None], V(178, 140, 98), c(p, N, lum)[0]), c(p, N, lum)[1])
        s.plus(coupe(tube((float(g), y, -2.6), (float(d), y, -2.6), 2.75), ((0, 0, -4.4), (0, 0, -1))), bout)
    for x in (cx - 24, cx + 24):
        s.plus(cone((x, -17, 0.8), (x, 17, 0.8), 1.5), uni((120, 86, 58), 0.2, 2))
        for k in range(7):
            s.plus(boite((x, -15.6 + 5.2 * k, 0.6), (2.1, 0.8, 1.7)), (164, 142, 106))
    if voile:
        s.plus(boite((24, 0, 0.6), (3.4, 6, 1.6)), uni((98, 68, 48), 0.2, 2))
        greement(s, 24, 0.4, t)
    return rendu(s, None, (0, -5, 0))


def rendu(s, garde, sous_pieds):
    return R.rendre(s, CADRE, (sous_pieds, (CADRE[0] / 2, CADRE[1] - PIED)), yaw=0, pitch=31, ss=3, pas=90, traits=2.0,
                    ombre=0.35, sauf=SAUF, garde=garde, facteur=0.8, fond_noir=(38, 28, 32))


def image(a):
    nom, voile, k, devant = a
    return {"pirogue": pirogue, "radeau": radeau}[nom](voile, k / NB, devant)


def main():
    lots = [(n, v) for n in ("pirogue", "radeau") for v in (False, True)]
    with ProcessPoolExecutor() as ex:
        if "--essai" in sys.argv:
            r = []
            h = Image.open(os.path.join(pp.RACINE, "assets/sprites/heros_pl.png")).convert("RGBA").crop((640, 800, 720, 880))
            l = [(n, v, 0, d) for n, v in lots for d in (False, True)]
            ims = dict(zip(l, ex.map(image, l)))
            for n, v in lots:
                i = Image.new("RGBA", CADRE, (61, 101, 110, 255))
                i.alpha_composite(ims[n, v, 0, False])
                i.alpha_composite(h, (CADRE[0] // 2 - 40, CADRE[1] - PIED - 80))
                i.alpha_composite(ims[n, v, 0, True])
                r.append(i)
            R.fond_vert(r, 5, 1450).save(sys.argv[sys.argv.index("--essai") + 1])
            return
        faits = []
        os.makedirs(os.path.join(pp.RACINE, "assets/sprites/navigation"), exist_ok=True)
        for n, v in lots:
            nb = NB if v else 1
            l = [(n, v, k, d) for d in (False, True) for k in range(nb)]
            pl = Image.new("RGBA", (CADRE[0] * nb, CADRE[1] * 2))
            for (_, _, k, d), im in zip(l, ex.map(image, l)):
                pl.paste(im, (k * CADRE[0], CADRE[1] * d))
            f = "sprites/navigation/%s%s.png" % (n, "_voile" if v else "")
            pl.save(os.path.join(pp.RACINE, "assets", f))
            faits.append(f)
            print(f)
    pp.declarer(faits)


if __name__ == "__main__":
    main()
