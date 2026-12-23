#!/usr/bin/env python3
"""Tanières d'ours : l'ours vit dans une vraie grotte (Axel, 23/12). Ici, ce qui montre qu'il y vit.

PixelLab étant à zéro le 22/12, tout part de ses dessins déjà dans le jeu :
- sprites/carte/abords_taniere_1..4.png : terre battue, touffes de poils et empreintes, à plat sous
  les pieds devant l'entrée ;
- sprites/carte/piste_ours_0..3.png : des pas d'ours, selon l'axe de la piste qui mène à sa grotte ;
- sprites/ours_pl_couche.png : l'ours couché, tête posée sur les pattes, qui respire (monté à partir
  de sa planche de profil, sprites/ours_pl.png).

Pixels fins natifs (2 par unité du monde), famille de couleurs PixelLab de l'âge, jamais d'orange feu.
Usage : python3 outils/assets_taniere.py, puis python3 outils/emprises.py (depuis la racine du projet)
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RACINE, "outils", "pixellab"))
import palette_pl  # noqa: E402

ASSETS = os.path.join(RACINE, "assets")
SORTIE = "sprites/carte"

TERRE = [(0x1a, 0x17, 0x0e), (0x32, 0x26, 0x1e), (0x4c, 0x3e, 0x2a), (0x51, 0x3b, 0x25), (0x5a, 0x44, 0x2a), (0x6e, 0x56, 0x36),
         (0x8d, 0x6b, 0x44)]
POIL = [(0x32, 0x1d, 0x0d), (0x63, 0x3b, 0x22), (0x80, 0x54, 0x2d), (0xb5, 0x9c, 0x80)]


def bruit(rng, h, w, pas):
    """Bruit lissé, pas pixels entre deux nœuds, entre -1 et 1."""
    g = (rng.random((h // pas + 3, w // pas + 3)) * 255).astype(np.uint8)
    im = Image.fromarray(g).resize(((w // pas + 3) * pas, (h // pas + 3) * pas), Image.BICUBIC)
    return np.asarray(im).astype(float)[:h, :w] / 127.5 - 1.0


def finir(toile, nom, w, h, dossier=SORTIE):
    im = palette_pl.quantifier(Image.fromarray(toile, "RGBA"))
    assert im.size == (w, h) and w % 4 == 0 and h % 4 == 0
    im.save(os.path.join(ASSETS, dossier, nom))
    return dossier + "/" + nom


# ------------------------------------------------------------------ devant l'entrée
BW, BH = 176, 112


def empreinte(toile, x, y, ang, e=1.0):
    """Patte d'ours : paume large, cinq doigts, griffes."""
    c, s = math.cos(ang), math.sin(ang)

    def point(u, v, r, coul):
        u, v, r = u * e, v * e, r * e
        px, py = x + u * c - v * s, y + (u * s + v * c) * 0.8
        for dy in range(-4, 5):
            for dx in range(-5, 6):
                if (dx / max(r, 0.6)) ** 2 + (dy / max(r * 0.8, 0.6)) ** 2 <= 1.0:
                    qx, qy = int(round(px + dx)), int(round(py + dy))
                    if 0 <= qx < toile.shape[1] and 0 <= qy < toile.shape[0]:
                        toile[qy, qx] = coul + (255,)
    point(0, 0, 3.0, TERRE[0])
    for k in range(5):
        a = -1.05 + k * 0.52
        point(math.cos(a) * 4.6, math.sin(a) * 4.6, 1.0, TERRE[0])
        if k in (1, 2, 3):
            point(math.cos(a) * 6.6, math.sin(a) * 6.0, 0.5, TERRE[2])


def abords(i):
    rng = np.random.default_rng(1900 + i)
    toile = np.zeros((BH, BW, 4), np.uint8)
    y, x = np.mgrid[0:BH, 0:BW].astype(float)
    n, f = bruit(rng, BH, BW, 13), bruit(rng, BH, BW, 4)
    grain = rng.random((BH, BW))
    # terre battue, pleine devant l'entrée (en haut), qui se perd dans l'herbe
    d = np.sqrt(((x - BW / 2) / (BW * 0.40)) ** 2 + ((y - BH * 0.30) / (BH * 0.52)) ** 2) + 0.30 * n + 0.12 * f
    terre = d + 0.26 * grain < 1.0
    k = np.clip(((0.52 + 0.16 * n + 0.16 * f - 0.10 * (d < 0.45)) * 7).astype(int), 2, 5)
    for j in range(2, 6):
        toile[terre & (k == j)] = TERRE[j] + (255,)
    # la piste : les empreintes sortent de la tanière vers un côté
    sens = 1 if i % 2 else -1
    for p in range(6):
        t = p / 5.0
        px = BW / 2 + sens * (8 + 58 * t) + (3 if p % 2 else -3)
        py = BH * 0.30 + 60 * t + (4 if p % 2 else -4) * (1 - 0.4 * t)
        empreinte(toile, px, py, math.atan2(60, sens * 58))
    # touffes de poils perdus
    for _ in range(7):
        tx, ty = int(rng.uniform(BW * 0.2, BW * 0.8)), int(rng.uniform(BH * 0.12, BH * 0.72))
        for q in range(5):
            lx = tx + q
            for m in range(int(rng.integers(2, 4))):
                if terre[min(ty + 3, BH - 1), min(lx, BW - 1)]:
                    toile[ty - m + (q % 2), lx + m // 2] = POIL[min(3, m + int(rng.integers(0, 2)))] + (255,)
    return finir(toile, "abords_taniere_%d.png" % (i + 1), BW, BH)


# ------------------------------------------------------------------ la piste qui mène à la grotte
PT = 96


def piste(i):
    """Quelques pas d'ours sur l'axe i x 45 degrés, pattes gauches et droites alternées. Chaque patte
    s'enfonce dans un peu de terre remuée : on la voit sur l'herbe comme sur la pierre."""
    rng = np.random.default_rng(1950 + i)
    toile = np.zeros((PT, PT, 4), np.uint8)
    y, x = np.mgrid[0:PT, 0:PT].astype(float)
    n = bruit(rng, PT, PT, 5)
    a = i * math.pi / 4
    for p in range(3):
        t, cote = (p - 1) * 29, 8 if p % 2 else -8
        cx = PT / 2 + t * math.cos(a) - cote * math.sin(a)
        cy = PT / 2 + (t * math.sin(a) + cote * math.cos(a)) * 0.8
        d = np.sqrt(((x - cx - 2 * math.cos(a)) / 13) ** 2 + ((y - cy - 2 * math.sin(a)) / 11) ** 2) + 0.28 * n
        terre = d + 0.2 * rng.random((PT, PT)) < 1.0
        k = np.clip((3.4 + 1.3 * n + 1.2 * (d > 0.7)).astype(int), 2, 5)
        for j in range(2, 6):
            toile[terre & (k == j)] = TERRE[j] + (255,)
        empreinte(toile, cx, cy, a, 1.5)
    return finir(toile, "piste_ours_%d.png" % i, PT, PT)


# ------------------------------------------------------------------ l'ours couché
OC = 100                                    # cadre de sa planche, en pixels fins
SOL = 96                                    # ligne du sol dans ce cadre
# la tête et le cou, dans la première image de profil
TETE = [(60, 41), (66, 37), (72, 39), (84, 54), (84, 66), (70, 67), (62, 61), (58, 52)]
NUIT = (0x10, 0x05, 0x03)


def couche():
    """Le corps sans ses pattes, au ras du sol, la tête posée sur les pattes de devant ; quatre images
    où le dos se soulève d'un pixel puis retombe."""
    ours = Image.open(os.path.join(ASSETS, "sprites", "ours_pl.png")).convert("RGBA").crop((0, 0, OC, OC))
    masque = Image.new("L", ours.size, 0)
    ImageDraw.Draw(masque).polygon(TETE, fill=255)
    vide = Image.new("RGBA", ours.size)
    tete = np.asarray(Image.composite(ours, vide, masque)).copy()
    # l'œil est fermé : un trait sombre sous la paupière
    tete[52:55, 70:76] = tete[50, 70:76]
    tete[54, 71:76] = NUIT + (255,)
    tete = Image.fromarray(tete, "RGBA")
    # le corps s'arrête au ventre, arrondi au ras du sol
    corps = np.asarray(ours).copy()
    y, x = np.mgrid[0:OC, 0:OC].astype(float)
    ventre = 78.0 - 9.0 * np.clip(np.abs((x - 42.0) / 25.0), 0, 1) ** 3.0
    # la nuque descend vers la tête baissée : les oreilles dressées de la planche s'effacent
    nuque = 41.0 + np.clip(x - 55.0, 0, None) ** 1.35 * 0.42
    corps[(y > ventre) | (x > 68) | (y < nuque) & (x > 55)] = 0
    corps[(y < nuque + 1.2) & (x > 55) & (corps[:, :, 3] > 0)] = NUIT + (255,)
    bas = (corps[:, :, 3] > 0) & (y > ventre - 1.6)
    corps[bas] = NUIT + (255,)
    patte = ours.crop((50, 88, 65, 98))
    arriere = ours.crop((25, 88, 40, 95))
    bande = Image.new("RGBA", (OC * 4, OC))
    for i, souffle in enumerate((0, 1, 1, 0)):
        im = Image.new("RGBA", (OC, OC))
        im.alpha_composite(patte, (68, SOL - 12))
        c = Image.fromarray(corps, "RGBA")
        dy = SOL - 78
        if souffle:
            im.alpha_composite(c.crop((0, 0, OC, 60)), (0, dy - 1))
            im.alpha_composite(c.crop((0, 59, OC, OC - dy)), (0, 59 + dy))
        else:
            im.alpha_composite(c.crop((0, 0, OC, OC - dy)), (0, dy))
        im.alpha_composite(arriere, (30, SOL - 6))
        im.alpha_composite(patte, (60, SOL - 9))
        im.alpha_composite(tete.crop((0, 0, OC, OC - 27)), (2, 26))
        bande.alpha_composite(im, (i * OC, 0))
    return finir(np.asarray(bande).copy(), "ours_pl_couche.png", OC * 4, OC, "sprites")


if __name__ == "__main__":
    faits = [abords(i) for i in range(4)] + [piste(i) for i in range(4)] + [couche()]
    palette_pl.declarer(faits)
    print("\n".join(faits))
