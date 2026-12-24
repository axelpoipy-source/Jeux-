#!/usr/bin/env python3
"""Ossements et silex du sol, modelés en volume puis peints au pixel fin (critique du 24/12, remarques 8 et 9,
validées par Axel).

- Carcasses : les bêtes sont couchées sur le flanc, à moitié prises dans la terre. Côtes en arceaux, crâne posé
  à plat, vertèbres et os des pattes éparpillés. Cinq dessins par espèce, tous différents : la graine de chaque
  dessin décide de ce qui manque, de l'enfouissement et de la place du crâne.
- Silex : six tas différents, cassures gris sombre et reste de croûte crayeuse, comme la pièce de l'atelier.

Sorties : sprites/pl/carcasse_<bête>_<n>.png, sprites/pl/silex_sol_<n>.png et data/objets/prehistoire.json.
Usage : python3 outils/sol_relief.py [--essai planche.png]
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import relief as R
from relief import V, boule, chaine, cone, coupe

pp = R.pp
NB_OS, NB_SILEX = 5, 6
FEU = ((234, 169, 119), (222, 148, 103), (249, 217, 118), (212, 199, 107), (214, 203, 149))


def matiere_os(g, terre=0.0):
    def m(p, N, lum):
        c = np.tile(V(206, 192, 162), (len(p), 1))
        a = np.clip((R.bruit(p, (3, 3, 2), g) - 0.52) * 4, 0, 1)[:, None]
        c = c + (V(168, 148, 118) - c) * a * 0.7
        # la terre salit le bas des os
        b = np.clip(1.25 - p[:, 2] / 2.6 + (R.bruit(p, 2.5, g + 3) - 0.5), 0, 1)[:, None]
        c = c + (V(112, 88, 66) - c) * b * 0.8
        return c, lum
    return m


def tache_terre(im, g, cx, cy, rx, ry):
    """La terre retournée où les os s'enfoncent : une tache basse sans contour, au bord rongé, qui mord le bas des os."""
    a = np.array(im)
    H, W = a.shape[:2]
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    p = np.stack([x.ravel(), y.ravel() * 1.6, np.zeros(W * H, np.float32)], 1)
    gros, fin = R.bruit(p, 9, g).reshape(H, W), R.bruit(p, 2.2, g + 1).reshape(H, W)
    d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + (gros - 0.5) * 1.5 + (fin - 0.5) * 0.5
    tons = np.array([(96, 78, 62), (112, 90, 70), (80, 64, 54)], dtype=np.float32)
    t = tons[np.where(fin > 0.62, 1, np.where(fin < 0.34, 2, 0))]
    vide = a[..., 3] == 0
    sol = d < 0.75
    a[sol & vide, :3], a[sol & vide, 3] = t[sol & vide], 255
    # quelques mottes passent devant le pied des os
    bas = np.zeros_like(vide)
    bas[:-1] = ~vide[:-1] & vide[1:]
    mord = bas & sol & (gros > 0.42)
    a[mord, :3] = t[mord]
    return R.couleurs(Image.fromarray(a, "RGBA"), FEU)


def os_long(s, mat, x, y, ang, l, r=1.0, z=0.8):
    d = V(np.cos(ang), np.sin(ang), 0) * l / 2
    n = V(-np.sin(ang), np.cos(ang), 0) * r * 0.8
    a, b = V(x, y, z) - d, V(x, y, z) + d
    s.plus(cone(tuple(a), tuple(b), r * 0.85), mat)
    for e in (a, b):
        for k in (-1, 1):
            s.plus(boule(tuple(e + n * k), r * 1.25), mat)


ESPECES = {
    # longueur du tronc, nombre de côtes, hauteur des côtes, longueur du crâne
    "aurochs": {"long": 46, "cotes": 10, "haut": 19, "crane": 18},
    "cerf": {"long": 35, "cotes": 9, "haut": 14, "crane": 13},
    "cheval": {"long": 42, "cotes": 10, "haut": 16.5, "crane": 19},
}


def crane(s, b, mat, x, y, ang, lc, rng):
    """Crâne posé à plat, vu de dessus : front, museau, orbites ; cornes de l'aurochs, bois du cerf."""
    m = R.rot("z", np.degrees(ang))
    q = lambda a, c, h: tuple(V(x, y, 0) + m @ V(a, c, h))
    l = lc
    s.plus(boule(q(0, 0, 2.2), (l * 0.33, l * 0.27, l * 0.24), m), mat, 1.5, "crane")
    s.plus(cone(q(l * 0.15, 0, 2.2), q(l * 0.72, 0, 1.4), l * 0.21, l * 0.12), mat, 1.5, "crane")
    noir = (44, 34, 34)
    for c in (-1, 1):
        s.plus(boule(q(l * 0.14, l * 0.2 * c, 3.6), (l * 0.105, l * 0.085, 1.6), m), noir)
        s.plus(cone(q(l * 0.6, l * 0.06 * c, 2.4), q(l * 0.74, l * 0.05 * c, 1.9), 0.7), noir)
    if b == "aurochs":
        corne = lambda p, N, lum: (np.where((np.linalg.norm(p[:, :2] - V(x, y), axis=1) > l * 1.02)[:, None], V(74, 62, 60), V(150, 124, 92)).astype(np.float32), lum)
        for c in (-1, 1):
            pts = [q(-l * 0.12, l * 0.2 * c, 2.8), q(-l * 0.1, l * 0.55 * c, 3.4), q(l * 0.16, l * 0.86 * c, 3.8), q(l * 0.52, l * 0.92 * c, 4.6), q(l * 0.78, l * 0.76 * c, 5.6)]
            s.plus(chaine(pts, [1.9, 1.8, 1.5, 1.1, 0.6]), corne)
    if b == "cerf":
        bois = R.pelage((128, 96, 68), clair=(176, 146, 108), tache=(2, 2, 2), force=0.4)
        for c in (-1, 1):
            if c > 0 and rng.random() < 0.35:
                continue            # un bois tombé ou rongé
            pts = [q(-l * 0.2, l * 0.16 * c, 3), q(-l * 0.75, l * 0.5 * c, 4), q(-l * 1.25, l * 1.0 * c, 4.6), q(-l * 1.45, l * 1.6 * c, 5)]
            s.plus(chaine(pts, [1.2, 1.1, 0.95, 0.6]), bois)
            for i, (da, db) in ((0, (0.15, 0.55)), (1, (0.12, 0.6)), (2, (-0.45, 0.25)), (2, (0.2, 0.55))):
                e = V(*pts[i]) * 0.35 + V(*pts[i + 1]) * 0.65
                s.plus(cone(tuple(e), tuple(e + m @ V(da * l, db * l * c, 1.2)), 0.85, 0.5), bois)


def carcasse(b, n):
    e = ESPECES[b]
    rng = np.random.default_rng(100 * n + {"aurochs": 1, "cerf": 2, "cheval": 3}[b])
    mat = matiere_os(n * 7 + 1)
    s = R.Scene()
    L, H = e["long"], e["haut"]
    courbe = rng.uniform(-0.10, 0.10)
    ech = lambda u: (L * (u - 0.5), H * 0.42 + courbe * L * np.sin(np.pi * u) * 1.4 + 0.6 * np.sin(u * 9 + n))
    # échine à terre, vertèbre par vertèbre ; quelques-unes manquent
    nv = int(L / 2.5)
    for i in range(nv + 1):
        u = i / nv
        x, y = ech(u)
        if rng.random() < 0.08:
            continue
        s.plus(boule((x, y, 0.9 + rng.uniform(-0.3, 0.3)), (1.15, 1.7, 1.5)), mat)
        s.plus(cone((x, y + 0.6, 1.0), (x - 0.5, y + 3.0, 0.7), 0.75, 0.45), mat)
    # côtes en arceaux : elles sortent de l'échine et retombent vers nous, plus ou moins enfoncées
    entre, creuse = rng.uniform(0.28, 0.34), rng.uniform(0.0, 0.22)
    for i in range(e["cotes"]):
        u = entre + (0.90 - entre) * i / (e["cotes"] - 1)
        if rng.random() < 0.13:
            continue
        x, y = ech(u)
        f = np.sin(np.pi * (0.22 + 0.68 * i / (e["cotes"] - 1)))
        h = H * f * rng.uniform(0.9, 1.05)
        casse = 1.0 if rng.random() > 0.22 else rng.uniform(0.35, 0.7)
        pts = []
        pen = rng.uniform(-0.08, 0.08) - 0.12
        for k in range(8):
            a = np.pi * (0.05 + 0.90 * k / 7 * casse)
            pts.append((x + pen * h * np.sin(a) - 0.12 * h * k / 7, y - h * 0.62 * (1 - np.cos(a)), h * (0.72 - creuse) * np.sin(a) + 0.5))
        s.plus(chaine(pts, [1.45, 1.45, 1.4, 1.35, 1.3, 1.25, 1.15, 1.0]), mat)
    # bassin
    x, y = ech(0.03)
    s.plus(R.moins(boule((x, y - 0.6, 1.2), (3.6, 3.4, 2.4)), boule((x - 0.4, y - 1.4, 3.0), (1.7, 1.5, 2.2))), mat)
    # crâne : dans l'axe du cou, retourné ou roulé plus loin
    x, y = ech(1.0)
    ou = [(0.34, 0.3, -0.5), (0.30, -0.7, -1.2), (0.42, 0.1, 0.35), (0.12, -1.35, -2.4), (0.36, -0.25, -0.15)][n]
    lc = e["crane"]
    cx, cy = x + ou[0] * lc + 2.5, y + ou[1] * lc * 0.8
    crane(s, b, mat, cx, cy, ou[2], lc, rng)
    for k in range(3):                                  # vertèbres du cou
        v = (k + 0.6) / 3.4
        if rng.random() < 0.7:
            s.plus(boule((x + (cx - x) * v, y + (cy - y) * v, 0.8), (1.5, 1.3, 1.3)), mat)
    # pattes : os longs épars, devant la cage ou sous l'échine
    for k in range(int(rng.integers(3, 6))):
        px = rng.uniform(-L * 0.55, L * 0.30)
        py = rng.choice([rng.uniform(-H * 0.95, -H * 0.72), rng.uniform(H * 0.5 + 3, H * 0.5 + 6)], p=[0.72, 0.28])
        os_long(s, mat, px, py, rng.uniform(-0.6, 0.6) + (np.pi / 2 if rng.random() < 0.2 else 0), rng.uniform(6.5, 9.5) * L / 32, 1.05, 0.7)
    for k in range(6):
        s.plus(boule((rng.uniform(-0.6, 0.6) * L, rng.uniform(-H * 0.8, H * 0.6), 0.1), rng.uniform(0.7, 1.3)), (116, 108, 98))
    for i, (d, m, k, g) in enumerate(s.f):                # rien sous le niveau du sol
        s.f[i] = (coupe(d, ((0, 0, 0), (0, 0, -1))), m, k, g)
    im = R.rendre(s, (132, 96), ((4, 0, 0), (62, 50)), pitch=47, ss=2, traits=1.6, ombre=0.3, sauf=FEU, facteur=0.9, pas=60, fond_noir=(62, 46, 38))
    return tache_terre(im, n + 11, 60, 50, L * 0.62, H * 0.72)


# ------------------------------------------------------------------ silex
def rognon(rng, c, r, g):
    """Un rognon éclaté : galet bosselé tranché par des plans ; cassures grises et lisses, croûte claire ailleurs."""
    c = V(*c)
    m = R.rot("z", rng.uniform(0, 360)) @ R.rot("y", rng.uniform(-25, 25))
    ra = V(r * rng.uniform(1.05, 1.35), r * rng.uniform(0.8, 1.0), r * rng.uniform(0.72, 0.9))
    base = boule(tuple(c), tuple(ra), m)
    plans = []
    for _ in range(int(rng.integers(4, 7))):
        a, h = rng.uniform(0, 2 * np.pi), rng.uniform(-0.05, 0.95)
        nrm = V(np.cos(a) * np.sqrt(1 - h * h), np.sin(a) * np.sqrt(1 - h * h) - 0.25, h)
        nrm /= np.linalg.norm(nrm)
        plans.append((c + nrm * r * rng.uniform(0.46, 0.70), nrm))

    def d(p):
        e = base(p) + (R.bruit(p, r * 0.7, g) - 0.5) * r * 0.12
        for o, n in plans:
            e = np.maximum(e, (p - o) @ n)
        return e
    tons = [V(132, 127, 122), V(98, 94, 93), V(168, 161, 152), V(80, 75, 76)]
    tons = [tons[int(k)] for k in rng.permutation(4)]

    def mat(p, N, lum):
        col = np.tile(V(178, 166, 146), (len(p), 1)) * (0.92 + 0.16 * R.bruit(p, 1.4, g + 2))[:, None]
        for k, (o, n) in enumerate(plans):
            sur = np.abs((p - o) @ n) < 0.16
            # ondes de la cassure
            q = p - o
            onde = 0.5 + 0.5 * np.sin(np.linalg.norm(q - np.cross(n, V(0, 0, 1)) * r * 0.7, axis=1) * 2.6)
            col[sur] = (tons[k % 4] * (0.9 + 0.2 * onde)[:, None])[sur]
            lum = np.where(sur, lum * 0.92 + 0.12 * onde * (n[2] > 0.3), lum)
        return col, lum
    return d, mat


def silex(n):
    rng = np.random.default_rng(4300 + n)
    s = R.Scene()
    plans = [
        [(0, 1, 4.0, 9.0)],                                                                # un gros rognon fendu
        [(-5.6, 2.4, 3.4, 6.8), (6.2, -2.4, 2.6, 5.4)],                                  # deux moitiés
        [(-7.0, -1.4, 2.4, 5.0), (0.8, 4.8, 3.0, 5.8), (6.6, -3.6, 2.2, 4.8)],            # trois éclatés
        [(2.4, 2.4, 3.8, 7.4), (-8.4, -3.4, 1.6, 3.6), (-2.6, -7.2, 1.2, 3.0)],            # un bloc et ses éclats
        [(-3.6, 3.8, 2.8, 5.8), (7.0, 1.6, 2.4, 5.0), (1.0, -6.0, 1.8, 4.0), (-9.6, -4.4, 1.2, 2.8)],
        [(-4.2, 0.4, 3.8, 7.6), (8.4, 3.6, 1.8, 3.8), (6.6, -5.0, 1.4, 3.4)],
    ][n]
    for i, (x, y, z, r) in enumerate(plans):
        d, m = rognon(rng, (x, y, z), r, n * 10 + i)
        s.plus(d, m)
    for k in range([2, 1, 0, 3, 0, 2][n]):                                              # éclats tranchants à côté
        a = rng.uniform(np.pi * 0.95, 2.05 * np.pi)
        o = V(np.cos(a) * 11, np.sin(a) * 9, 0.5)
        s.plus(boule(tuple(o), (2.4, 1.4, 0.8), R.rot("z", rng.uniform(0, 180))), (104, 104, 110))
    return R.rendre(s, (36, 36), ((0, 0, 0), (18, 22)), pitch=42, ss=3, traits=1.0, ombre=0.4, sauf=FEU + ((226, 201, 147), (212, 193, 157)), facteur=0.75, pas=80, lumiere=(-0.75, -0.35, 0.75))


def caler(im, w=None, h=None):
    """Recadre et pose le dessin en bas du cadre (2 px), centré ; cadre pair."""
    im = im.crop(im.getbbox())
    w, h = w or im.width + 4, h or im.height + 4
    o = Image.new("RGBA", (w, h))
    o.alpha_composite(im, ((w - im.width) // 2, h - 2 - im.height))
    return o


def travail(a):
    return silex(a[1]) if a[0] == "silex" else carcasse(*a)


def main():
    l = [(b, n) for b in ESPECES for n in range(NB_OS)] + [("silex", n) for n in range(NB_SILEX)]
    with ProcessPoolExecutor() as ex:
        ims = dict(zip(l, ex.map(travail, l)))
    if "--essai" in sys.argv:
        R.fond_vert(list(ims.values()), 4, 1800).save(sys.argv[sys.argv.index("--essai") + 1])
        return
    fo = os.path.join(pp.RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(fo))
    par = {o["id"]: o for o in obj["objets"]}
    faits = []
    for b in list(ESPECES) + ["silex"]:
        lot = [caler(i) for (x, _), i in ims.items() if x == b]
        w = -(-max(i.width for i in lot) // 4) * 4
        h = -(-max(i.height for i in lot) // 4) * 4
        if b == "silex":
            w = h = 32
        nom = "silex_sol" if b == "silex" else "carcasse_" + b
        vs = []
        for k, i in enumerate(lot):
            f = "sprites/pl/%s_%d.png" % (nom, k + 1)
            caler(i, w, h).save(os.path.join(pp.RACINE, "assets", f))
            vs.append(f)
        par[nom]["sprite"].update({"feuille": vs[0], "cadre": [w // 2, h // 2], "variantes": vs})
        faits += vs
        print(nom, w, h)
    pp.declarer(faits)
    with open(fo, "w") as f:
        f.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
