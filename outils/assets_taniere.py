#!/usr/bin/env python3
"""Tanières d'ours (demande d'Axel, 22/12) : creux sous de gros rochers, creux sous les racines.

PixelLab étant à zéro le 22/12, les tanières sont assemblées à partir de ses dessins déjà dans le jeu
(rochers, arbres) autour d'un creux et d'un talus de terre peints ici :
- sprites/carte/taniere_rochers_1..4.png : deux blocs, une dalle ou un bloc en travers, le noir dessous ;
- sprites/carte/taniere_racines_1..4.png : un vieil arbre sur son talus, ses racines devant le creux ;
- sprites/carte/abords_taniere_1..4.png : terre battue, touffes de poils et empreintes, à plat sous
  les pieds devant l'entrée.

Pixels fins natifs (2 par unité du monde), famille de couleurs PixelLab de l'âge, jamais d'orange feu.
Usage : python3 outils/assets_taniere.py, puis python3 outils/emprises.py (depuis la racine du projet)
"""
import math
import os
import sys

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RACINE, "outils", "pixellab"))
import palette_pl  # noqa: E402

ASSETS = os.path.join(RACINE, "assets")
SORTIE = "sprites/carte"

NOIR = (0x05, 0x0a, 0x01)
FOND = [(0x05, 0x0a, 0x01), (0x10, 0x05, 0x03), (0x1e, 0x15, 0x14), (0x32, 0x1d, 0x0d), (0x3c, 0x32, 0x26)]
TERRE = [(0x1a, 0x17, 0x0e), (0x32, 0x26, 0x1e), (0x4c, 0x3e, 0x2a), (0x51, 0x3b, 0x25), (0x5a, 0x44, 0x2a), (0x6e, 0x56, 0x36),
         (0x8d, 0x6b, 0x44)]
MOUSSE = [(0x21, 0x35, 0x12), (0x45, 0x53, 0x23), (0x47, 0x68, 0x2e), (0x61, 0x80, 0x38), (0x81, 0x9e, 0x49)]
POIL = [(0x32, 0x1d, 0x0d), (0x63, 0x3b, 0x22), (0x80, 0x54, 0x2d), (0xb5, 0x9c, 0x80)]


def biblio(sorte, nom):
    return Image.open(os.path.join(ASSETS, "bibliotheque", sorte, nom + "_pl_3q.png")).convert("RGBA")


def rogner(im):
    return im.crop(im.getchannel("A").point(lambda v: 255 * (v > 96)).getbbox())


def bruit(rng, h, w, pas):
    """Bruit lissé, pas pixels entre deux nœuds, entre -1 et 1."""
    g = (rng.random((h // pas + 3, w // pas + 3)) * 255).astype(np.uint8)
    im = Image.fromarray(g).resize(((w // pas + 3) * pas, (h // pas + 3) * pas), Image.BICUBIC)
    return np.asarray(im).astype(float)[:h, :w] / 127.5 - 1.0


def creux(rng, toile, cx, sol, l, h):
    """Le trou : une bouche basse et large, terre au bord, noir au fond. sol : ligne du seuil."""
    H, W = toile.shape[:2]
    y, x = np.mgrid[0:H, 0:W].astype(float)
    n = bruit(rng, H, W, 7)
    u = (x - cx) / (l / 2.0)
    v = (sol - y) / h
    d = np.sqrt(np.abs(u) ** 2.4 + np.clip(v, 0, None) ** 2.0) + 0.09 * n
    # le seuil s'arrondit vers celui qui regarde (vue 3/4)
    dedans = (d < 1.0) & (y <= sol + 3.0 * np.sqrt(np.clip(1 - u * u, 0, 1)))
    fond = np.clip((d - 0.60) / 0.40, 0, 1)
    # le sol de la tanière se devine à l'entrée
    fond = np.maximum(fond, np.clip(1.0 - (sol + 3 - y) / (h * 0.30), 0, 1) * 0.85)
    k = np.clip((fond * 4.4 + 0.35 * n).astype(int), 0, 4)
    for i, c in enumerate(FOND):
        toile[dedans & (k == i)] = c + (255,)
    return dedans


def herbes_au_pied(rng, toile, cx, sol, l):
    """Brins d'herbe au pied du talus, de chaque côté du seuil : la butte sort du sol, pas posée dessus."""
    for _ in range(int(l * 0.9)):
        u = rng.uniform(-1, 1)
        if abs(u) < 0.40:
            continue
        px = int(cx + u * l / 2)
        py = int(sol - 4 + 8 * math.sqrt(1 - u * u) + rng.integers(-2, 2))
        for k in range(int(rng.integers(3, 8))):
            qx = px + (k // 3) * (1 if u > 0 else -1)
            if 0 <= qx < toile.shape[1] and 0 <= py - k < toile.shape[0]:
                toile[py - k, qx] = MOUSSE[min(4, k // 2 + int(rng.integers(0, 2)))] + (255,)


def talus(rng, toile, cx, sol, l, h, mousse=0.5):
    """Butte de terre bosselée, moussue sur le dessus."""
    H, W = toile.shape[:2]
    y, x = np.mgrid[0:H, 0:W].astype(float)
    n, f = bruit(rng, H, W, 11), bruit(rng, H, W, 4)
    u = (x - cx) / (l / 2.0)
    haut = h * np.clip(1 - np.abs(u) ** 1.9, 0, 1) ** 0.85 * (1 + 0.14 * n)
    bas = sol - 5.0 + 9.0 * np.sqrt(np.clip(1 - u * u, 0, 1)) + 1.6 * f
    dedans = (y > sol - haut) & (y < bas) & (np.abs(u) < 1)
    t = np.clip((sol - y) / np.maximum(haut, 1), 0, 1)      # 0 au pied, 1 au sommet
    val = 0.34 + 0.34 * t - 0.26 * u + 0.20 * n + 0.18 * f
    k = np.clip((val * 7).astype(int), 0, 6)
    for i, c in enumerate(TERRE):
        toile[dedans & (k == i)] = c + (255,)
    vert = dedans & (t + 0.30 * n + 0.22 * f > 1.0 - mousse * 0.62)
    km = np.clip(((0.45 + 0.30 * t - 0.25 * u + 0.35 * f) * 5).astype(int), 0, 4)
    for i, c in enumerate(MOUSSE):
        toile[vert & (km == i)] = c + (255,)
    # petits cailloux pris dans la terre
    for _ in range(int(l / 9)):
        px, py = int(rng.uniform(cx - l * 0.42, cx + l * 0.42)), int(rng.uniform(sol - h * 0.5, sol))
        if 1 < py < H - 2 and 1 < px < W - 3 and dedans[py, px] and not vert[py, px]:
            toile[py, px:px + 2] = (0x9d, 0x96, 0x8d, 255)
            toile[py + 1, px:px + 3] = (0x53, 0x50, 0x4e, 255)
    cerner(toile, dedans)


def cerner(toile, masque):
    """Contour sombre d'un pixel, comme les dessins PixelLab."""
    m = np.pad(masque, 1)
    bord = masque & ~(m[:-2, 1:-1] & m[2:, 1:-1] & m[1:-1, :-2] & m[1:-1, 2:])
    toile[bord] = TERRE[0] + (255,)


def coller(toile, im, cx, pied, miroir=False):
    """Pose un dessin rogné, son pied à la ligne pied, centré sur cx."""
    if miroir:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    base = Image.fromarray(toile, "RGBA")
    base.alpha_composite(im, (int(cx - im.width / 2), int(pied - im.height)))
    toile[:] = np.asarray(base)


def radicelles(rng, toile, cx, y0, l, nb):
    """Petites racines qui pendent devant le noir."""
    for _ in range(nb):
        x, y = cx + rng.uniform(-l / 2, l / 2), int(y0 + rng.integers(-2, 3))
        for k in range(int(rng.integers(5, 13))):
            xi = int(round(x))
            if 0 <= xi < toile.shape[1] and tuple(toile[y + k, xi][:3]) in FOND:
                toile[y + k, xi] = (TERRE[5] if k < 4 else TERRE[3]) + (255,)
            x += rng.choice([-0.6, 0, 0, 0.6])


def griffures(toile, x, y, clair, sombre, l=11):
    """Quatre coups de griffe parallèles dans la pierre ou l'écorce."""
    for g in range(4):
        for k in range(l - abs(g - 1) * 2):
            px, py = x + g * 4 - k // 4, y + k + g
            if toile[py, px, 3] and toile[py, px + 1, 3]:
                toile[py, px] = sombre + (255,)
                toile[py, px + 1] = clair + (255,)


def finir(toile, nom, w, h):
    im = palette_pl.quantifier(Image.fromarray(toile, "RGBA"))
    assert im.size == (w, h) and w % 4 == 0 and h % 4 == 0
    im.save(os.path.join(ASSETS, SORTIE, nom))
    return SORTIE + "/" + nom


# ------------------------------------------------------------------ sous les rochers
#          bloc de gauche, bloc de droite, bloc du fond, bloc en travers, mousse du talus
ROCHERS = [("granit_1", "granit_4", "granit_3", "granit_2", 0.35),
           ("rocher_moussu_2", "rocher_moussu_1", "rocher_moussu_2", "rocher_moussu_4", 0.95),
           ("kopje_1", "kopje_4", "bloc_erratique_3", "bloc_erratique_1", 0.55),
           ("calcaire_2", "calcaire_4", "calcaire_3", "calcaire_1", 0.5)]
RW, RH = 184, 128


def taniere_rochers(i):
    rng = np.random.default_rng(1700 + i)
    g, d, f, t, mousse = ROCHERS[i]
    toile = np.zeros((RH, RW, 4), np.uint8)
    cx, sol = RW // 2, RH - 8
    coller(toile, rogner(biblio("rocher", f)), cx + 30, sol - 28, True)
    coller(toile, rogner(biblio("rocher", f)), cx - 34, sol - 26)
    talus(rng, toile, cx, sol, 150, 74, mousse)
    creux(rng, toile, cx, sol, 66, 42)
    radicelles(rng, toile, cx, sol - 36, 44, 7)
    # le bloc en travers fait le linteau, les deux autres tiennent les côtés
    coller(toile, rogner(biblio("rocher", t)), cx + (4 if i % 2 else -5), sol - 30, i % 2 == 1)
    coller(toile, rogner(biblio("rocher", g)), cx - 56, sol + 3)
    coller(toile, rogner(biblio("rocher", d)), cx + 57, sol + 5, True)
    griffures(toile, cx + 46, sol - 40, (0xe2, 0xda, 0xbf), (0x39, 0x37, 0x38))
    return finir(toile, "taniere_rochers_%d.png" % (i + 1), RW, RH)


# ------------------------------------------------------------------ sous les racines
#          arbre, retourné, enfoncement des racines dans le talus, mousse
ARBRES = [("chene_2", False, 24, 0.7), ("arbre_mort_1", False, 24, 0.45), ("chene_1", True, 24, 0.8), ("arbre_mort_2", True, 24, 0.6)]
AW, AH = 256, 284


def taniere_racines(i):
    rng = np.random.default_rng(1800 + i)
    nom, miroir, enfonce, mousse = ARBRES[i]
    toile = np.zeros((AH, AW, 4), np.uint8)
    cx, sol = AW // 2, AH - 8
    talus(rng, toile, cx, sol, 206, 62, mousse)
    creux(rng, toile, cx, sol, 72, 42)
    herbes_au_pied(rng, toile, cx, sol, 206)
    radicelles(rng, toile, cx, sol - 34, 54, 10)
    arbre = rogner(biblio("arbre", nom))
    # le milieu des racines tombe au-dessus du creux
    a = np.asarray(arbre)[-14:, :, 3] > 96
    milieu = float(np.nonzero(a.any(0))[0].mean())
    if miroir:
        milieu = arbre.width - 1 - milieu
    coller(toile, arbre, cx + arbre.width / 2 - milieu, sol - 42 + enfonce, miroir)
    griffures(toile, cx - 9, sol - 78, (0xb5, 0x9c, 0x80), (0x1e, 0x15, 0x14), 13)
    return finir(toile, "taniere_racines_%d.png" % (i + 1), AW, AH)


# ------------------------------------------------------------------ devant l'entrée
BW, BH = 176, 112


def empreinte(toile, x, y, ang):
    """Patte d'ours : paume large, cinq doigts, griffes."""
    c, s = math.cos(ang), math.sin(ang)

    def point(u, v, r, coul):
        px, py = x + u * c - v * s, y + (u * s + v * c) * 0.8
        for dy in range(-2, 3):
            for dx in range(-3, 4):
                if (dx / max(r, 0.6)) ** 2 + (dy / max(r * 0.8, 0.6)) ** 2 <= 1.0:
                    qx, qy = int(round(px + dx)), int(round(py + dy))
                    if 0 <= qx < BW and 0 <= qy < BH:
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


if __name__ == "__main__":
    faits = [f(i) for f in (taniere_rochers, taniere_racines, abords) for i in range(4)]
    palette_pl.declarer(faits)
    print("\n".join(faits))
