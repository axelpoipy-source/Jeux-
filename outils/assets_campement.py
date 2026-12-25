#!/usr/bin/env python3
"""Le campement d'une armée devant une ville ennemie (Axel, 25/12) : tentes de toile, râtelier de lances, sacs et
jarres, pieux taillés. Modelés en volume (outils/relief.py), à l'échelle des soldats (30 unités, 60 pixels d'art).

Sorties : assets/props/campement/*.png (scripts/campement.gd, data/combat.json « campement » « pieces »).
Usage : python3 outils/assets_campement.py [planche.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import relief as R
from moulins_relief import bois
from relief import V, boite, boule, cone, coupe, tube

ICI = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(ICI, "..", "assets")


def toile(base, bande=None, larg=11.0, g=1, axe=0):
    """Toile de lin cousue par lés : plis qui tombent, coutures, une bande teinte au bas."""
    base = V(*base)

    def m(p, N, lum):
        a, z = p[:, axe], p[:, 2]
        c = np.floor(a / larg).astype(np.int64)
        f = a - c * larg
        pli = R.bruit(p, (2.6, 2.6, 16), g)
        col = base * (0.84 + 0.1 * R.hasard(c, 3, g) + 0.24 * (pli - 0.2))[:, None]
        sale = np.clip(1.0 - z / 8.0, 0, 1)[:, None] * 0.4
        col = col + (V(128, 104, 76) - col) * sale
        if bande is not None:
            col = np.where(((z > 9) & (z < 14))[:, None], V(*bande) * (0.85 + 0.25 * pli)[:, None], col)
        col = np.where((f < 0.8)[:, None], col * 0.72, col)
        return col.astype(np.float32), lum + 0.10 * (pli - 0.5)
    return m


def uni(c, g=1, force=0.25, tache=3.0):
    c = V(*c)
    return lambda p, N, lum: ((c * (1.0 - force / 2 + force * R.bruit(p, tache, g))[:, None]).astype(np.float32), lum)


def tente(sc, c, l, w, h, teinte, bande, g):
    """Tente à deux pans, le pignon ouvert vers nous. c : pied du milieu ; l : profondeur ; w : demi-largeur."""
    x, y = c
    n = np.hypot(h, w)
    # le repère de relief : y vers le fond ; l'entrée est du côté y négatif
    plein = coupe(boite((x, y, h / 2), (w + 2, l, h / 2 + 2)), ((x, y, h), (h / n, 0, w / n)), ((x, y, h), (-h / n, 0, w / n)), ((x, y, 0), (0, 0, -1)))
    trou = coupe(boite((x, y - l, 0), (w * 0.44, 9, h * 0.74)), ((x, y, h * 0.72), (h / n * 1.6, 0, w / n)), ((x, y, h * 0.72), (-h / n * 1.6, 0, w / n)))
    sc.plus(R.moins(plein, trou), toile(teinte, bande, g=g, axe=1))
    sc.plus(boite((x, y - l + 7.6, h * 0.3), (w * 0.4, 0.8, h * 0.4)), uni((52, 40, 42), g))
    sc.plus(cone((x, y - l - 1.0, 0), (x, y - l - 1.0, h + 7), 1.3, 1.0), bois(axe=2, large=9))
    sc.plus(cone((x, y - l - 4, h + 0.8), (x, y + l + 3, h + 0.8), 1.2), bois(axe=1, large=9))
    for s in (-1, 1):                                        # cordes et piquets
        for k in (-0.8, 0.1, 0.9):
            sc.plus(cone((x + s * w * 0.72, y + l * k, h * 0.3), (x + s * (w + 9), y + l * k - 3, 0.5), 0.42), uni((196, 172, 128)))
            sc.plus(cone((x + s * (w + 9), y + l * k - 3, 0), (x + s * (w + 10), y + l * k - 3, 5), 0.9), bois(axe=2, large=9))


def piece(nom):
    sc = R.Scene()
    if nom == "tente_1":
        tente(sc, (0, 0), 25, 27, 47, (216, 200, 164), (62, 96, 120), 1)
        return sc, (124, 100), (62, 82), 30
    if nom == "tente_2":
        tente(sc, (0, 0), 21, 22, 39, (196, 170, 126), None, 5)
        return sc, (112, 86), (56, 70), 30
    if nom == "ratelier":
        for x in (-15, 15):
            sc.plus(cone((x, 0, 0), (x, 0, 27), 1.7, 1.4), bois(axe=2, large=9))
            sc.plus(cone((x, 6, 0), (x, 0, 20), 1.2), bois(axe=2, large=9))
        sc.plus(cone((-18, 0, 24), (18, 0, 24), 1.5), bois(axe=0, large=9))
        for i, x in enumerate((-10, -5, 1, 6, 11)):
            sc.plus(cone((x - 1.5, -7, 0), (x + 1, 1.6, 42 + (i * 7) % 5), 0.95), bois((150, 110, 70), axe=2, large=9, g=i))
            sc.plus(cone((x + 1, 1.6, 42 + (i * 7) % 5), (x + 1.4, 2.8, 52 + (i * 7) % 5), 1.9, 0.3), uni((198, 156, 88), i))
        for x, t in ((-13, (62, 96, 120)), (13, (150, 74, 60))):    # deux boucliers appuyés
            sc.plus(boule((x, -8, 9), (8.4, 2.2, 8.8), R.rot("x", -16)), uni(t, 3, 0.2))
            sc.plus(boule((x, -10.4, 9.2), (2.6, 1.6, 2.6)), uni((206, 164, 92)))
        return sc, (56, 72), (28, 62), 22
    if nom == "vivres":
        for (x, y, r, g) in ((-13, 2, 9, 1), (4, 6, 10, 2), (-3, -7, 8.4, 3)):
            sc.plus(boule((x, y, r * 0.72), (r, r * 0.86, r * 0.92)), toile((190, 160, 112), None, 5, g), 2.0, "s%d" % g)
            sc.plus(boule((x + 1, y, r * 1.66), (r * 0.34, r * 0.34, r * 0.36)), uni((168, 136, 92), g), 2.0, "s%d" % g)
            sc.plus(tube((x + 0.6, y, r * 1.36), (x + 0.9, y, r * 1.5), r * 0.36), uni((110, 78, 52)))
        sc.plus(boule((18, -3, 9), (7, 7, 9.4)), uni((178, 104, 72), 4))
        sc.plus(cone((18, -3, 16), (18, -3, 20.5), 3.2, 4.0), uni((160, 90, 64), 4))
        return sc, (60, 44), (28, 34), 30
    if nom == "pieux":                                           # pieux taillés, pointés vers l'ennemi
        for i in range(5):
            x = -24 + i * 12
            a, b = (x - 3, 5, 0), (x + 4, -9 - i % 2 * 2, 21 + i % 3 * 2)
            sc.plus(cone(a, b, 2.1, 1.7), bois((132, 94, 62), axe=2, large=9, g=i))
            q = V(*b) + (V(*b) - V(*a)) * 0.24
            sc.plus(cone(b, tuple(q), 1.8, 0.25), uni((206, 172, 122), i))
        sc.plus(cone((-28, -1, 7), (28, -1, 7.4), 1.5), bois((110, 78, 52), axe=0, large=9))
        return sc, (74, 48), (37, 34), 24
    raise ValueError(nom)


PIECES = ("tente_1", "tente_2", "ratelier", "vivres", "pieux")


def main():
    os.makedirs(os.path.join(ASSETS, "props/campement"), exist_ok=True)
    faits = []
    for nom in PIECES:
        sc, taille, pied, pitch = piece(nom)
        im = R.rendre(sc, taille, ((0, 0, 0), pied), yaw={"tente_1": 24.0, "tente_2": -28.0}.get(nom, 0.0), pitch=pitch)
        im = im[0] if isinstance(im, tuple) else im
        cadre = im.getbbox()
        # centré sur son pied, le bas de l'image au ras du dessin : scripts/campement.gd le pose là
        demi = max(pied[0] - cadre[0], cadre[2] - pied[0])
        im = im.crop((pied[0] - demi, cadre[1], pied[0] + demi, cadre[3] + cadre[3] % 2))
        large, haut = im.width + -im.width % 4, im.height + -im.height % 4      # la grille de 4 pixels, pied inchangé
        toile = Image.new("RGBA", (large, haut))
        toile.paste(im, ((large - im.width) // 2, haut - im.height))
        im = toile
        rel = "props/campement/%s.png" % nom
        im.save(os.path.join(ASSETS, rel))
        faits.append((rel, im))
    chemin = os.path.join(ICI, "..", "data", "palettes", "antiquite.json")
    if os.path.exists(chemin):
        d = json.load(open(chemin, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | {rel for rel, _ in faits})
        with open(chemin, "w", encoding="utf-8") as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    R.pp.declarer([rel for rel, _ in faits])
    if len(sys.argv) > 1:
        o = Image.new("RGB", (1240, 320), (120, 140, 84))
        x = 4
        for _, im in faits:
            im = im.resize((im.width * 3, im.height * 3), 0)
            o.paste(im, (x, 310 - im.height), im)
            x += im.width + 8
        o.save(sys.argv[1])
    print(len(faits), "images")


if __name__ == "__main__":
    main()
