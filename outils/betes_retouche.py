#!/usr/bin/env python3
"""Aurochs et biche : retouche au pixel des dessins PixelLab (critique du 24/12, remarque 10, validée par
Axel). On garde leur modelé et leurs animations ; on corrige ce qui était faux.

- Aurochs : dessiné comme un gaur. La bosse est aplanie (dos droit), la robe devient brun-noir jusqu'aux
  sabots avec la raie claire de l'échine, les cornes sont longues, claires à pointe noire, vers l'avant.
- Biche : les petits bois disparaissent, il ne reste que les deux grandes oreilles.

Sources : outils/pixellab/betes_source/. Sorties : assets/sprites/<bête>_pl[_face|_dos].png, mêmes cadres et
mêmes animations. Usage : python3 outils/betes_retouche.py [--essai planche.png]
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

import relief as R

pp = R.pp
SOURCE = os.path.join(pp.RACINE, "outils", "pixellab", "betes_source")
RANGS = {"": (8, 9, 9), "_face": (1, 9, 9), "_dos": (1, 9, 9)}
NOIR = (0, 0, 0)


def images(bete, vue, cote):
    """[(colonne, rangée, image RGBA en entiers)]"""
    pl = np.array(Image.open(os.path.join(SOURCE, "%s_pl%s.png" % (bete, vue))).convert("RGBA")).astype(int)
    return pl, [(c, r, pl[r * cote:(r + 1) * cote, c * cote:(c + 1) * cote].copy()) for r, n in enumerate(RANGS[vue]) for c in range(n)]


def forme(points, taille, epais=0):
    im = Image.new("1", taille[::-1])
    ImageDraw.Draw(im).polygon([tuple(p) for p in points], fill=1)
    return np.array(im)


def decalage(ref, im, boite, portee=9):
    """De combien la tête a bougé depuis la première image (meilleure superposition)."""
    x0, y0, x1, y1 = boite
    m = ref[y0:y1, x0:x1]
    mieux = None
    for dy in range(-portee, portee + 1):
        for dx in range(-portee, portee + 1):
            if y0 + dy < 0 or x0 + dx < 0 or y1 + dy > im.shape[0] or x1 + dx > im.shape[1]:
                continue
            e = np.abs(im[y0 + dy:y1 + dy, x0 + dx:x1 + dx] - m).sum() + 40 * (abs(dx) + abs(dy))
            if mieux is None or e < mieux[0]:
                mieux = (e, dx, dy)
    return mieux[1:]


def cerner(im, zone=None):
    """Le trait noir revient là où le bord a changé."""
    op = im[..., 3] > 0
    p = np.pad(op, 1)
    bord = op & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    if zone is not None:
        bord &= zone
    im[bord, :3] = NOIR


# ------------------------------------------------------------------ aurochs
ROBE = np.array([(22, 18, 24), (38, 28, 32), (56, 40, 38), (76, 52, 42), (98, 68, 50), (122, 88, 62)], float)
RAIE = (168, 130, 88)


def robe(im, garder):
    """Du fauve et du crème au brun-noir : on garde les paliers de lumière du dessin."""
    c = im[..., :3].astype(float)
    l = (c @ (0.3, 0.59, 0.11)) / 255
    v = np.clip((l - 0.06) / 0.72, 0, 1) ** 0.85 * (len(ROBE) - 1)
    i = np.floor(v).astype(int).clip(0, len(ROBE) - 2)
    f = np.round((v - i) * 2)[..., None] / 2
    n = ROBE[i] + (ROBE[i + 1] - ROBE[i]) * f
    m = (im[..., 3] > 0) & ~garder & (l > 0.1)
    im[m, :3] = n[m]


def corne(im, pts, r, lointaine=False, dessous=False):
    """Une corne effilée, claire puis noire au bout, avec sa lumière et son contour."""
    h, w = im.shape[:2]
    ss = 4
    y, x = np.mgrid[0:h * ss, 0:w * ss]
    x, y = (x + 0.5) / ss, (y + 0.5) / ss
    pts = np.array(pts, float)
    # courbe lisse par les points
    t = np.linspace(0, len(pts) - 1, 40)
    q = []
    for u in t:
        i = min(int(u), len(pts) - 2)
        f = u - i
        a, b, c, d = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        q.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    q = np.array(q)
    mieux, long, cote = np.full(x.shape, 1e9), np.zeros(x.shape), np.zeros(x.shape)
    for k, (px, py) in enumerate(q):
        u = k / (len(q) - 1)
        ray = r * (1 - u) ** 0.75 + 0.5
        d = np.hypot(x - px, y - py) - ray
        m = d < mieux
        mieux[m], long[m], cote[m] = d[m], u, ((y - py) / ray)[m]
    plein = (mieux < 0).reshape(h, ss, w, ss).mean((1, 3)) >= 0.5
    tour = (mieux < 1.0).reshape(h, ss, w, ss).mean((1, 3)) >= 0.5
    long, cote = long.reshape(h, ss, w, ss).mean((1, 3)), cote.reshape(h, ss, w, ss).mean((1, 3))
    c = np.empty((h, w, 3))
    c[:] = (206, 186, 150)
    c[cote < -0.15] = (236, 224, 196)
    c[cote > 0.4] = (150, 124, 98)
    c[(long < 0.16)] = (150, 122, 94)
    c[(long < 0.07)] = (92, 64, 48)          # la touffe du front mord sur la base
    c[long > 0.62] = (98, 88, 92)
    c[long > 0.76] = (48, 42, 52)
    if lointaine:
        c *= 0.78
    libre = im[..., 3] == 0 if dessous else np.ones((h, w), bool)
    a = (tour & ~plein) & libre
    im[a] = (*NOIR, 255)
    b = plein & libre
    im[b, :3] = c[b]
    im[b, 3] = 255


def aplanir(im, ligne, xs, milieu):
    """Abaisse le haut du corps jusqu'à la ligne : la bosse se tasse, le modelé suit."""
    for x in range(*xs):
        col = im[:, x].copy()
        op = np.nonzero(col[:, 3])[0]
        if not len(op):
            continue
        haut, but = op[0], int(round(ligne(x)))
        if haut >= but:
            continue
        src = haut + (np.arange(but, milieu) - but) * (milieu - haut) / (milieu - but)
        im[but:milieu, x] = col[np.round(src).astype(int)]
        im[haut:but, x] = 0


def raie(im, xs, force=1.0):
    """La raie claire de l'échine : deux pixels sous le trait du dos."""
    for x in range(*xs):
        op = np.nonzero(im[:, x, 3])[0]
        if len(op):
            for k in (1, 2):
                y = op[0] + k
                if x % 7 != 3 or k == 1:
                    im[y, x, :3] = RAIE if k == 1 else (128, 94, 66)


def aurochs(vue, im, ref):
    h, w = im.shape[:2]
    if vue == "":
        dx, dy = decalage(ref, im, (80, 70, 113, 98))
        # de quoi effacer : la corne et sa base laineuse, puis la corne lointaine
        z = np.zeros((h, w), bool)
        for poly in ([(81, 58), (86, 54), (96, 53), (96, 50), (103, 48), (103, 60), (96, 70), (88, 73), (81, 68)], [(100, 66), (100, 60), (99, 48), (112, 48), (112, 62), (106, 68)]):
            z |= forme([(x + dx, y + dy) for x, y in poly], (h, w))
        garder = forme([(x + dx, y + dy) for x, y in [(80, 72), (89, 72), (89, 82), (80, 82)]], (h, w)) | \
            forme([(x + dx, y + dy) for x, y in [(92, 71), (100, 71), (100, 82), (92, 82)]], (h, w)) | \
            forme([(x + dx, y + dy) for x, y in [(100, 83), (114, 82), (114, 98), (99, 98)]], (h, w))
        # nuque : une ligne du garrot au front, au-dessous de laquelle la corne laisse du poil
        nuque = lambda x: 60 + dy * 0.6 + max(0.0, (x - dx - 84) * 0.12) + max(0.0, (x - dx - 100) * 1.6)
        Y, X = np.mgrid[0:h, 0:w]
        ny = np.array([nuque(x) for x in range(w)])[None, :]
        vide = z & (Y < ny)
        im[vide] = 0
        poil = z & (Y >= ny) & (X < 106 + dx) | (im[..., 3] == 0) & (Y > ny + 1) & (X > 74 + dx) & (X < 102 + dx) & (Y < 74 + dy)
        im[z & (Y >= ny) & (X >= 106 + dx)] = 0
        teintes = np.array([(74, 52, 42), (92, 64, 48), (110, 78, 56)])
        im[poil, :3] = teintes[((X * 2 + Y) // 3 % 3)[poil]]
        im[poil, 3] = 255
        robe(im, garder)
        croupe = min(np.nonzero(im[:, x, 3])[0][0] for x in range(44, 54))
        dos = lambda x: croupe + max(0.0, (x - 60) / 45.0) * (nuque(95 + dx) - croupe)
        aplanir(im, dos, (40, w), 88)
        # l'encolure se referme d'un trait du garrot au front, là où étaient la bosse et la corne
        ligne = np.array([round(dos(x)) for x in range(w)])[None, :]
        creux = (im[..., 3] == 0) & (Y >= ligne) & (Y < 74 + dy) & (X > 76 + dx) & (X < 102 + dx)
        im[creux, :3] = ROBE[[2, 3, 2, 1]][((X + Y * 2) // 3 % 4)[creux]]
        im[creux, 3] = 255
        cerner(im, Y < 80)
        raie(im, (38, 88 + dx))
        P = lambda *l: [(x + dx, y + dy) for x, y in l]
        corne(im, P((100, 64), (108, 64), (117, 60), (122, 51), (121, 43)), 2.7, lointaine=True, dessous=True)
        corne(im, P((93, 66), (99, 67), (107, 65), (113, 57), (113, 47)), 3.2)
    else:
        face = vue == "_face"
        dx, dy = decalage(ref, im, (42, 72, 88, 100) if face else (40, 44, 92, 70))
        Y, X = np.mgrid[0:h, 0:w]
        c = im[..., :3]
        if face:
            z = forme([(x + dx, y + dy) for x, y in [(30, 50), (46, 50), (46, 62), (62, 55), (66, 55), (82, 62), (86, 50), (98, 50), (96, 70), (90, 74), (72, 74), (65, 64), (58, 74), (34, 74)]], (h, w))
            garder = forme([(x + dx, y + dy) for x, y in [(40, 74), (56, 73), (59, 82), (40, 84)]], (h, w)) | \
                forme([(x + dx, y + dy) for x, y in [(72, 73), (90, 74), (90, 84), (70, 82)]], (h, w)) | \
                forme([(x + dx, y + dy) for x, y in [(56, 86), (74, 86), (74, 100), (56, 100)]], (h, w))
            corps = forme([(x + dx, y + dy) for x, y in [(50, 50), (80, 50), (100, 54), (104, 76), (46, 76), (47, 64)]], (h, w))
        else:
            z = forme([(x + dx, y + dy) for x, y in [(36, 40), (50, 42), (51, 56), (49, 66), (36, 66)]], (h, w)) | \
                forme([(x + dx, y + dy) for x, y in [(81, 40), (95, 40), (95, 66), (84, 66), (82, 56)]], (h, w))
            garder = np.zeros((h, w), bool)
            corps = np.zeros((h, w), bool)
        # cornes d'avant : bleues, crème et leur trait
        im[z & ~corps] = 0
        p = z & corps & (((c[..., 2] >= c[..., 0] - 6) & (c.sum(-1) > 150)) | (c.sum(-1) > 300) | (c.sum(-1) < 40))
        im[p, :3] = np.array([(74, 52, 42), (92, 64, 48), (110, 78, 56)])[((X + 2 * Y) // 3 % 3)[p]]
        robe(im, garder)
        plat = 52 if face else 51
        aplanir(im, lambda x: plat + dy + abs(x - dx - (70 if face else 66)) ** 2 * 0.012, (40, 104), 86 if face else 92)
        cerner(im, Y < 78)
        if not face:
            for y in range(plat + dy + 1, 70 + dy):          # l'échine vue de dos
                im[y, 65 + dx:67 + dx, :3] = RAIE
        for s in (-1, 1):
            m = 65 if face else 66
            P = lambda *l: [(m + dx + s * x, y + dy) for x, y in l]
            if face:
                corne(im, P((16, 67), (24, 68), (33, 64), (38, 54), (33, 44)), 3.3)
            else:
                corne(im, P((15, 61), (22, 61), (29, 56), (31, 47), (25, 39)), 3.0, dessous=True)
    return im


# ------------------------------------------------------------------ biche
def biche(vue, im, ref):
    """Efface les bois : tout ce qui dépasse entre les oreilles et au-dessus d'elles."""
    h, w = im.shape[:2]
    op = im[..., 3] > 0
    ys = np.nonzero(op.any(1))[0]
    # la tête est le point le plus haut (hors queue dressée) : côté droit de profil et de face, gauche de dos
    demi = slice(0, w // 2 + 4) if vue == "_dos" else slice(w // 2 - 6, w)
    haut = np.nonzero(op[:, demi].any(1))[0][0]
    zone = np.zeros((h, w), bool)
    zone[haut:haut + 12, demi] = True
    c = im[..., :3]
    lum = c.sum(-1)
    if vue == "_face":
        l = np.nonzero(op[haut:haut + 9, demi].any(0))[0] + demi.start
        g, d = l[0], l[-1]
        yg, yd = (haut + np.nonzero(op[haut:haut + 12, x])[0][0] for x in (g, d))
        Y, X = np.mgrid[0:h, 0:w]
        front = haut + 7
        dedans = (Y < front) & (X > g + 3.5 + np.maximum(0, Y - yg)) & (X < d - 3.5 - np.maximum(0, Y - yd))
        dedans |= (Y < min(yg, yd)) & (X >= g) & (X <= d)
        im[dedans & zone] = 0
        cerner(im, zone & (np.arange(h)[:, None] < front + 1))
    else:
        # les pointes claires posées sur les oreilles
        im[haut:haut + 2, demi] = 0
        clair = zone & op & (lum > 330) & (np.arange(h)[:, None] < haut + 8)
        im[clair & (im[..., 3] > 0), :3] = (112, 68, 42)
        # l'oreille et le bois font une fourche : on la remplit, l'oreille redevient pleine
        o = np.pad(im[..., 3] > 0, 3)
        for f, n in ((np.logical_or, 2), (np.logical_and, 2)):
            for _ in range(n):
                q = o.copy()
                for a, b in ((0, 1), (0, -1), (1, 1), (1, -1)):
                    q = f(q, np.roll(o, b, a))
                o = q
        creux = o[3:-3, 3:-3] & (im[..., 3] == 0) & zone & (np.arange(h)[:, None] < haut + 6)
        im[creux] = (84, 52, 36, 255)
        for _ in range(2):
            o = np.pad(im[..., 3] > 0, 1)
            voisins = o[:-2, 1:-1].astype(int) + o[2:, 1:-1] + o[1:-1, :-2] + o[1:-1, 2:]
            im[zone & (im[..., 3] > 0) & (voisins <= 1) & (np.arange(h)[:, None] < haut + 7)] = 0
        cerner(im, zone & (np.arange(h)[:, None] < haut + 7))
    return im


COTES = {"aurochs": (132, aurochs), "biche": (88, biche)}


def planche(a):
    b, vue = a
    cote, retouche = COTES[b]
    pl, l = images(b, vue, cote)
    for c, r, im in l:
        pl[r * cote:(r + 1) * cote, c * cote:(c + 1) * cote] = retouche(vue, im.copy(), l[0][2])
    return R.couleurs(Image.fromarray(pl.clip(0, 255).astype(np.uint8), "RGBA"))


def main():
    faits, essais = [], []
    l = [(b, v) for b in COTES for v in RANGS]
    with ProcessPoolExecutor() as ex:
        for (b, vue), sortie in zip(l, ex.map(planche, l)):
            f = "sprites/%s_pl%s.png" % (b, vue)
            essais.append(sortie)
            if "--essai" not in sys.argv:
                sortie.save(os.path.join(pp.RACINE, "assets", f))
                faits.append(f)
    if faits:
        pp.declarer(faits)
    else:
        W = Image.new("RGB", (max(i.width for i in essais), sum(i.height for i in essais)), (110, 130, 90))
        y = 0
        for i in essais:
            W.paste(i, (0, y), i)
            y += i.height
        W.save(sys.argv[sys.argv.index("--essai") + 1])


if __name__ == "__main__":
    main()
