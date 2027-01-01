#!/usr/bin/env python3
"""Les mines pour la carte à plat et les fenêtres (data/gisements.json), au pixel fin : peintes d'après les modèles
de la 3D (outils/modeles3d/mines.py), pour que les deux vues montrent la même chose. Les fosses sont le même trou que
celui de scripts/gisements.gd « creux ».
-> assets/sprites/gisements/ : eclat_X_1..3, fosse_X (8 étapes, puis épuisée), galerie_X (fermée, entamée, ouverte),
etai_mine, deblais_mine ; met à jour les listes de data/palettes/.
Usage : python3 outils/assets_mines.py   (depuis la racine du projet)"""
import json
import os
import struct

import numpy as np
from PIL import Image

MODELES, SORTIE = "assets/modeles/", "sprites/gisements/"
ART = 32.0                        # pixels d'art par mètre (16 unités, dessinées deux fois plus fin)
SUR = 3                           # on peint trois fois plus grand, puis on réduit
COMMUN = ["gris_1", "gris_2", "gris_3", "gris_4", "gris_5", "pierre_1", "pierre_2", "roche_ombre", "terre_1", "terre_2", "terre_3", "terre_4", "sable_1", "brun_1", "brun_2", "roux_1"]
TEINTES = {
    "silex": ["sable_2", "sable_3", "ciel_4"], "ocre": ["ocre_rouge_1", "roux_2", "roux_3", "roux_4", "garance_1", "garance_2", "sable_2"],
    "malachite": ["malachite_1", "malachite_2", "malachite_3", "malachite_4", "roux_4"], "hematite": ["roux_2", "roux_3", "peau_2", "garance_1", "ocre_rouge_1"],
    "galene": ["nuit_2", "lointain_2", "neige_ombre", "neige_2", "sable_2"], "or": ["neige_2", "lin_4", "bronze_4", "bronze_5"], "houille": ["nuit_1", "nuit_2"],
}
ROCHE = {"silex": ("bfb08c", "f0e8d2"), "ocre": ("7a2a1c", "a8482e"), "malachite": ("4c4f55", "3aa078"), "hematite": ("5a4238", "8a4a34"),
         "galene": ("8a7a5a", "9a9aa4"), "or": ("8f8b84", "d8d2c4"), "houille": ("3a383a", "19181b")}


def palettes():
    res, fams = {}, {}
    for f in ("prehistoire", "antiquite", "malachite"):
        for n, h in json.load(open("data/palettes/%s.json" % f))["couleurs"].items():
            res[n] = tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
            fams[n] = f
    return res, fams


PAL, FAMILLE = palettes()
AUTRES = {"antiquite": [], "malachite": []}


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def lire(nom):
    b = open(MODELES + nom + ".glb", "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g, d = json.loads(b[20:20 + n]), b[28 + n:]

    def acc(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5120: "i1"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        o, larg = v.get("byteOffset", 0), np.dtype(t).itemsize * k
        pas = v.get("byteStride", larg)
        brut = np.frombuffer(d, "u1", (a["count"] - 1) * pas + larg, o)
        q = np.lib.stride_tricks.as_strided(brut, (a["count"], larg), (pas, 1)).copy()
        return q.view(t).reshape(-1, k)
    V, N, C, F, o = [], [], [], [], 0
    for p in g["meshes"][0]["primitives"]:
        at = p["attributes"]
        v, c = acc(at["POSITION"]).astype(float), acc(at["COLOR_0"]).astype(float) / 255
        V.append(v); N.append(acc(at["NORMAL"])[:, :3] / 127.0); C.append(c[:, :3] * c[:, 3:] ** .5)
        F.append(acc(p["indices"]).reshape(-1, 3).astype(int) + o)
        o += len(v)
    return [np.concatenate(x) for x in (V, N, C, F)]


def tourne(m, deg):
    v, n, c, f = m
    a = np.radians(deg)
    t = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    return [v @ t.T, n @ t.T, c, f]


SOLEIL = np.array([-.55, .75, .42]) / np.linalg.norm([-.55, .75, .42])


def peindre(pieces, l, h, pied, teintes, haut=.86, fond=.62, cerne=True):
    """Les modèles vus d'en haut et de face : x à droite ; la hauteur monte de « haut », la profondeur de « fond »."""
    L, H, k = l * SUR, h * SUR, ART * SUR
    z = np.full((H, L), -1e9)
    im = np.zeros((H, L, 3))
    for v, n, c, f in pieces:
        x = v[:, 0] * k + L / 2
        y = H - pied * SUR + (v[:, 2] * fond - v[:, 1] * haut) * k
        p = v[:, 1] * fond + v[:, 2] * haut
        e = np.clip(.50 + .62 * (n @ SOLEIL), .30, 1.15)[:, None]
        c = c * e
        for a, b, d in f:
            x0, x1 = max(0, int(min(x[a], x[b], x[d]))), min(L - 1, int(max(x[a], x[b], x[d])) + 1)
            y0, y1 = max(0, int(min(y[a], y[b], y[d]))), min(H - 1, int(max(y[a], y[b], y[d])) + 1)
            s = (x[b] - x[a]) * (y[d] - y[a]) - (x[d] - x[a]) * (y[b] - y[a])
            if x1 < x0 or y1 < y0 or abs(s) < 1e-9:
                continue
            gy, gx = np.mgrid[y0:y1 + 1, x0:x1 + 1] + .5
            u = ((gx - x[a]) * (y[d] - y[a]) - (x[d] - x[a]) * (gy - y[a])) / s
            w = ((x[b] - x[a]) * (gy - y[a]) - (gx - x[a]) * (y[b] - y[a])) / s
            q = p[a] + (p[b] - p[a]) * u + (p[d] - p[a]) * w
            t = (u >= -.01) & (w >= -.01) & (u + w <= 1.01) & (q > z[y0:y1 + 1, x0:x1 + 1])
            z[y0:y1 + 1, x0:x1 + 1][t] = q[t]
            im[y0:y1 + 1, x0:x1 + 1][t] = (c[a] + (c[b] - c[a]) * u[..., None] + (c[d] - c[a]) * w[..., None])[t]
    plein = (z > -1e8).reshape(h, SUR, l, SUR).transpose(0, 2, 1, 3).reshape(h, l, -1)
    q = im.reshape(h, SUR, l, SUR, 3).transpose(0, 2, 1, 3, 4).reshape(h, l, -1, 3)
    part = plein.sum(2)
    moy = (q * plein[..., None]).sum(2) / np.maximum(part, 1)[..., None]
    la = part > SUR * SUR / 2
    if cerne:                                       # un trait plus sombre tout autour, de la teinte de la chose
        b = np.pad(la, 1)
        bord = la & ~(b[:-2, 1:-1] & b[2:, 1:-1] & b[1:-1, :-2] & b[1:-1, 2:])
        moy[bord] *= .58
    return reduire(moy, la, teintes)


def reduire(moy, la, teintes):
    noms = COMMUN + teintes
    p = np.array([PAL[n] for n in noms], float)
    d = (((moy[:, :, None] * 255 - p) * (.55, .75, .38)) ** 2).sum(3)
    r = np.argmin(d, 2)
    res = np.zeros(la.shape + (4,), "u1")
    res[..., :3] = p[r].astype("u1")
    res[..., 3] = la * 255
    res[~la] = 0
    return res, {noms[i] for i in np.unique(r[la])}


def ecrire(rangs, nom):
    """rangs : lignes d'images (image, teintes)."""
    vus = set().union(*[t for r in rangs for _, t in r])
    n = max(map(len, rangs))
    h, l = rangs[0][0][0].shape[:2]
    o = np.zeros((h * len(rangs), l * n, 4), "u1")
    for j, r in enumerate(rangs):
        for i, (x, _) in enumerate(r):
            o[j * h:(j + 1) * h, i * l:(i + 1) * l] = x
    os.makedirs("assets/" + SORTIE, exist_ok=True)
    Image.fromarray(o).save("assets/" + SORTIE + nom + ".png")
    for a in AUTRES:
        if any(FAMILLE[t] == a for t in vus):
            AUTRES[a].append(SORTIE + nom + ".png")


# ------------------------------------------------------------------ la fosse (scripts/gisements.gd « creux »)
def bruit(x, y, g):
    r = np.random.default_rng(g)
    s = 0
    for _ in range(7):
        a, f, p = r.uniform(0, 6.28), r.uniform(.5, 1.9), r.uniform(0, 6.28)
        s = s + np.sin((x * np.cos(a) + y * np.sin(a)) * f + p)
    return np.clip(s / 3.6, -1, 1)


def lisse(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fosse(sorte, part, graine, fini=False):
    c = json.load(open("data/gisements.json"))["fosse"]
    n = 150
    g = np.linspace(-6.45, 6.45, n)
    x, y = np.meshgrid(g, g)
    b = bruit(x, y, graine)
    d = np.hypot(x, y)
    fin = bruit(x * 4, y * 4, graine + 1)
    roche, minerai = map(rgb, ROCHE[sorte])
    if part == 0:
        r, h, nu = 1.3, np.zeros_like(x), 1 - lisse(.55, 1.5, d + b * .45)
    else:
        r = c["rayon_m"][0] + (c["rayon_m"][1] - c["rayon_m"][0]) * part ** .62 - .75 * part       # le cadre est un peu plus court
        q = d + b * .45 * np.sqrt(part)
        fond = c["profondeur_m"][0] + (c["profondeur_m"][1] - c["profondeur_m"][0]) * part
        m = max(1, round(c["gradins"] * np.clip(part * 1.4, .34, 1)))
        u = (1 - q / r) * (m + .55)
        h = fond * np.clip((np.floor(u) + lisse(0, .34, u - np.floor(u))) / m, 0, 1)
        vers = 1.25
        le, tr = x * np.cos(vers) + y * np.sin(vers), y * np.cos(vers) - x * np.sin(vers)
        k = (le > 0) * (1 - lisse(c["rampe_m"] * .7, c["rampe_m"] * 1.5, np.abs(tr)))
        h = h * (1 - k) + fond * np.clip((1 - q / r) * 1.25, 0, 1) * k
        h = np.where(q >= r, -c["rebord_m"] * part * np.sin(np.pi * np.clip((q - r) / 1.2, 0, 1)), h)
        nu = 1 - lisse(r + .2, r + 1.2, q)
    v = np.stack([x, -h, y], 2).reshape(-1, 3)
    dy, dx = np.gradient(-h, g, g)
    nn = np.stack([-dx, np.ones_like(h), -dy], 2)
    raide = np.clip(np.hypot(dx, dy) / 1.2, 0, 1)
    nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    terre = rgb(c["terre"]) * (1 + .16 * fin)[..., None]
    pan = roche + (minerai - roche) * lisse(-.1, .45, bruit(x * 1.7, y * 1.7, graine + 2))[..., None] * (0 if fini else 1)
    k = np.clip(raide * .8 + (1 - lisse(.15, .95, d / r)) * .6, 0, 1)[..., None]
    coul = terre * (1 - k) + pan * k
    coul *= (1 - .38 * np.clip(h / 2.5, 0, 1))[..., None]                  # le fond est à l'ombre
    i, j = np.meshgrid(np.arange(n - 1), np.arange(n - 1))
    a = (j * n + i)
    f = np.stack([np.stack([a, a + n, a + 1], 2), np.stack([a + 1, a + n, a + n + 1], 2)], 2).reshape(-1, 3)
    seuil = nu + (.30 if part else .15) * fin * (nu < 1)
    f = f[(seuil.reshape(-1)[f] > .5).all(1)]
    pieces = [[v, nn.reshape(-1, 3), coul.reshape(-1, 3), f]]
    if part > 0 and not fini:
        m = lire("affleure_" + sorte)
        e = .75 + .35 * part
        pieces.append([m[0] * e - (0, float(h[n // 2, n // 2]) + .03, 0), m[1], m[2], m[3]])
    if part == 0:
        m = lire("affleure_" + sorte)
        pieces.append([m[0] * .36, m[1], m[2], m[3]])
    if part > .3:
        m = lire("tas_mine2")
        pieces.append([m[0] * .55 * (.7 + .5 * part) + (-.80 * r - .25, .05, -.62 * r - .1), m[1], m[2], m[3]])
    return peindre(pieces, 416, 296, 148, TEINTES[sorte], .80, .70)


def noter():
    for f, l in AUTRES.items():
        ch = "data/palettes/%s.json" % f
        t = open(ch).read()
        p = json.loads(t)
        ajouts = [x for x in l if x not in p["assets"]]
        if ajouts:
            p["assets"] = sorted(p["assets"] + ajouts)
            retrait = next(len(x) - len(x.lstrip()) for x in t.splitlines()[1:] if x.strip())
            open(ch, "w").write(json.dumps(p, ensure_ascii=False, indent=retrait) + "\n")


def une(a):
    genre, s, i = a
    if genre == "eclat":
        return [peindre([tourne(lire("eclat_%s%s" % (s, ["", "2", ""][i])), [20, 0, 200][i])], 32, 24, 8, TEINTES[s], .8, .7)]
    if genre == "fosse":
        return [fosse(s, [0, .1, .22, .36, .5, .65, .8, .93, 1.][i], 11, i == 8)]
    if genre == "galerie":
        return [peindre([lire("galerie_" + s + ["", "", "_e1", "_e2"][i])], 192, 152, 14, TEINTES[s] + ["vegetation_2", "vegetation_3"], .80, .34)]
    return [peindre([lire(s)], *({"etai_mine": (128, 96, 8), "deblais_mine": (64, 36, 10)}[s]), [], .9, .4)]


if __name__ == "__main__":
    from multiprocessing import Pool
    S = list(TEINTES)
    G = [s for s in S if s not in ("silex", "ocre")]
    t = [("eclat", s, i) for s in G for i in range(3)] + [("fosse", s, i) for s in S for i in range(9)] + [("galerie", s, i) for s in G for i in range(4)] + [("bois", s, 0) for s in ("etai_mine", "deblais_mine")]
    with Pool(4) as p:
        r = {k: v[0] for k, v in zip(t, p.map(une, t, 1))}
    for s in S:
        ecrire([[r["fosse", s, i] for i in range(8)], [r["fosse", s, 8]]], "fosse_" + s)
    for s in G:
        for i in range(3):
            ecrire([[r["eclat", s, i]]], "eclat_%s_%d" % (s, i + 1))
        ecrire([[r["galerie", s, i] for i in range(4)]], "galerie_" + s)
    for s in ("etai_mine", "deblais_mine"):
        ecrire([[r["bois", s, 0]]], s)
    noter()
