#!/usr/bin/env python3
"""La fenêtre de l'espace (data/espace.json) : le ciel, la Terre, la Lune, Mars à quatre âges de sa terraformation,
Proxima et son étoile rouge, les icônes des missions et les tableaux des annonces. Peint par code, sans lissage :
sphères éclairées d'en haut à gauche, trame ordonnée, palettes moderne et futur.

Usage : python3 outils/assets_espace.py [--planche sortie.png] (après assets_futur.py, dont il reprend les fusées).
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_futur as F
from assets_futur import C, M
from assets_moderne import ASSETS, DOSSIER

UI = "ui/espace"
TRAME = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
LUMIERE = np.array((-0.58, -0.52, 0.63))


def nappe(h, w, g, echelles=((26, 1.0), (12, 0.5), (5, 0.28))):
    """Bruit doux de 0 à 1, à plusieurs échelles."""
    r = np.random.default_rng(g)
    s = sum(p * (lambda b: (b - b.mean()) / b.std())(nd.gaussian_filter(r.random((h, w)), e, mode="wrap")) for e, p in echelles)
    return (np.argsort(np.argsort(s.ravel())) / s.size).reshape(h, w)


def rampe(noms):
    return np.array([C[n] for n in noms], np.uint8)


def tramer(k, n):
    """Clarté 0..1 → indice dans une rampe de n teintes, mêlées par la trame."""
    h, w = k.shape
    t = np.tile(TRAME, (h // 4 + 1, w // 4 + 1))[:h, :w]
    return np.clip((k * n + (t - 0.5) * 0.85).astype(int), 0, n - 1)


def astre(r, peindre, halo=None, marge=8):
    """Une sphère ; peindre(lon, lat, jour) → tableau RGB. halo : teintes de l'atmosphère, de dehors en dedans."""
    c = 4 * int(np.ceil((2 * r + 2 * marge) / 4))
    y, x = np.mgrid[:c, :c] + 0.5 - c / 2
    d = np.hypot(x, y)
    z = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
    jour = np.clip((x * LUMIERE[0] + y * LUMIERE[1]) / r + z * LUMIERE[2], 0, 1)
    a, b = -0.35, x / r                                 # l'axe penche un peu
    lat = np.arcsin(np.clip(y / r * np.cos(a) - b * np.sin(a), -1, 1))
    lon = np.arctan2(b * np.cos(a) + y / r * np.sin(a), z + 1e-6)
    im = np.zeros((c, c, 4), np.uint8)
    if halo:
        for i, n in enumerate(halo):
            e = marge * 0.5 * (1 - i / len(halo))
            m = (d < r + e) & (jour + (-x - y) / r * 0.3 > 0.1 + 0.1 * (len(halo) - i))
            im[m & (np.tile(TRAME, (c // 4, c // 4)) < 0.35 + 0.65 * (i + 1) / len(halo))] = C[n] + (255,)
    m = d < r
    im[m] = np.dstack([peindre(lon, lat, jour, c), np.full((c, c), 255, np.uint8)])[m]
    return Image.fromarray(im, "RGBA")


def lire(carte, lon, lat):
    h, w = carte.shape
    return carte[((lat / np.pi + 0.5) * (h - 1)).astype(int) % h, ((lon / np.pi + 0.7) * (w - 1) * 0.5).astype(int) % w]


def ombrer(noms, k, jour):
    return rampe(noms)[tramer(np.clip(k * 0.42 + jour * 0.62 - 0.06, 0, 0.999), len(noms))]


def terre(lon, lat, jour, c):
    sol, vent = nappe(128, 256, 8), nappe(128, 256, 15, ((14, 1.0), (4, 0.7)))
    s, v = lire(sol, lon, lat), lire(vent, lon * 1.1, lat * 1.8)
    o = ombrer(["nuit_1", "nuit_bleue_1", "nuit_bleue_2", "verre_2", "verre_3"], 0.6 - np.clip(0.56 - s, 0, 0.3), jour)
    t = ombrer(["nuit_1", "jardin_1", "jardin_2", "jardin_3", "jardin_4"], np.clip((s - 0.5) * 2, 0, 1) * 0.8, jour)
    d = ombrer(["nuit_1", "terre_1", "terre_3", "terre_4", "sable_2"], 0.5, jour)
    im = np.where((s > 0.58)[..., None], np.where((np.abs(np.abs(lat) - 0.42) < 0.13)[..., None], d, t), o)
    nu = ombrer(["acier_1", "acier_2", "acier_4", "alu_2", "alu_3"], 0.8, jour)
    im = np.where(((v > 0.80) | (np.abs(lat) > 1.12))[..., None], nu, im)
    villes = (jour < 0.03) & (s > 0.6) & (np.random.default_rng(4).random((c, c)) > 0.94)
    return np.where(villes[..., None], rampe(["lampe_1"])[0], im)


def crateres(c, n, g, r):
    a = np.random.default_rng(g)
    y, x = np.mgrid[:c, :c] + 0.5 - c / 2
    s = np.zeros((c, c))
    for _ in range(n):
        u, v = a.uniform(-0.85, 0.85, 2) * r
        t = r * a.uniform(0.05, 0.19)
        d = np.hypot(x - u, y - v) / t
        s += np.where(d < 1, np.where((x - u) + (y - v) < 0, -0.16, 0.13) * d, 0)
    return s


def lune(lon, lat, jour, c):
    s = lire(nappe(128, 256, 31), lon, lat)
    return ombrer(["nuit_1", "acier_1", "beton_2", "beton_3", "beton_5", "beton_6"], np.where(s > 0.62, 0.35, 0.75), np.clip(jour + crateres(c, 26, 5, (c - 16) / 2), 0, 1))


def mars(etape):
    """0 : le désert rouge ; 1 : la glace fond ; 2 : les premières mers et les lichens ; 3 : une planète vivante."""
    def f(lon, lat, jour, c):
        s, v = lire(nappe(128, 256, 47), lon, lat), lire(nappe(128, 256, 52, ((12, 1.0), (4, 0.7))), lon, lat * 1.7)
        im = ombrer(["nuit_1", "mars_1", "mars_2", "mars_3", "mars_4", "mars_5"], 0.35 + s * 0.6, np.clip(jour + crateres(c, 14, 9, (c - 16) / 2) * (1 - etape / 3), 0, 1))
        faille = (np.abs(lat + 0.12 + 0.07 * np.sin(lon * 4)) < 0.045) & (lon > -0.9) & (lon < 0.5)
        im = np.where(faille[..., None], ombrer(["nuit_1", "mars_1", "mars_1", "mars_2"], 0.3, jour), im)
        mer = s < (0, 0.05, 0.24, 0.42)[etape]
        im = np.where(((s > 0.42) & (v < (0, 0, 0.42, 0.72)[etape]) & (np.abs(lat) < 1.0))[..., None], ombrer(["nuit_1", "jardin_1", "jardin_2", "jardin_3", "jardin_4"], 0.5 * s + 0.1, jour), im)
        im = np.where(mer[..., None], ombrer(["nuit_1", "nuit_bleue_1", "nuit_bleue_2", "verre_2", "verre_3"], 0.5, jour), im)
        pole = np.abs(lat) > (1.12, 1.24, 1.26, 1.22)[etape]
        nuage = v > (2, 0.95, 0.86, 0.80)[etape]
        return np.where((pole | nuage)[..., None], ombrer(["acier_1", "acier_3", "alu_2", "alu_3"], 0.8, jour), im)
    return f


def proxima(lon, lat, jour, c):
    s, v = lire(nappe(128, 256, 71), lon, lat), lire(nappe(128, 256, 77, ((10, 1.0), (4, 0.6))), lon, lat * 2)
    im = np.where((s > 0.5)[..., None], ombrer(["nuit_1", "plasma_1", "mars_1", "mars_2", "usine_4"], s, jour),
                  ombrer(["nuit_1", "plasma_1", "plasma_1", "plasma_2", "plasma_3"], 0.5, jour))
    return np.where((v > 0.84)[..., None], ombrer(["plasma_1", "ceram_1", "ceram_2", "ceram_3"], 0.7, jour), im)


def ciel(w=624, h=216):
    """L'espace : une nappe d'étoiles, la Voie lactée en travers, l'étoile rouge au loin à droite."""
    y, x = np.mgrid[:h, :w]
    r = np.random.default_rng(3)
    k = nappe(h, w, 21, ((60, 1.0), (22, 0.6), (8, 0.3)))
    bande = np.exp(-(((y - h * 0.72) + (x - w * 0.5) * 0.34) / 52) ** 2)
    im = rampe(["nuit_1", "nuit_1", "nuit_2", "nuit_bleue_1", "plasma_1", "nuit_bleue_2"])[tramer(np.clip(bande * (0.35 + 0.6 * k) + 0.10 * k, 0, 0.999), 6)]
    for n, teintes in ((760, ("lointain_1", "lointain_2")), (150, ("lointain_3", "ciel_3")), (34, ("neige_1", "ciel_4"))):
        for _ in range(n):
            a, b = int(r.integers(w)), int(r.integers(h))
            if n > 300 and r.random() > 0.35 + bande[b, a]:
                continue
            im[b, a] = C[teintes[int(r.integers(2))]]
            if n == 34 and 1 < a < w - 2 and 1 < b < h - 2:
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    im[b + db, a + da] = C["lointain_3"]
    d = np.hypot(x - 596, y - 26)                      # Proxima du Centaure, une naine rouge
    for t, n in ((26, "signal_1"), (17, "signal_2"), (11, "signal_3")):
        m = (d < t) & (np.tile(TRAME, (h // 4 + 1, w // 4 + 1))[:h, :w] < 1.15 - d / t)
        im[m] = C[n]
    im[d < 7] = C["mars_5"]
    im[d < 4] = C["neige_2"]
    return Image.fromarray(np.dstack([im, np.full((h, w), 255, np.uint8)]).astype(np.uint8), "RGBA")


def icone(dessin, cote):
    """Une image réduite dans un carré, sans mélanger les teintes : la plus présente de chaque pavé."""
    im = dessin.crop(dessin.getbbox())
    e = max(im.size) / cote
    w, h = max(1, round(im.width / e)), max(1, round(im.height / e))
    a = np.asarray(im.resize((w * 4, h * 4), Image.NEAREST))
    s = np.zeros((cote, cote, 4), np.uint8)
    x0, y0 = (cote - w) // 2, (cote - h) // 2
    for j in range(h):
        for i in range(w):
            p = a[j * 4:j * 4 + 4, i * 4:i * 4 + 4].reshape(-1, 4)
            p = p[p[:, 3] > 0]
            if len(p) >= 7:
                q, n = np.unique(p, axis=0, return_counts=True)
                s[y0 + j, x0 + i] = q[n.argmax()]
    return Image.fromarray(s, "RGBA")


def _toile(U, V, w=132, h=120):
    return F.Toile(w, h, U, V, 6)


def satellite():
    t = _toile(20, 84, 150, 110)
    pan = lambda u, z: np.where((((u % 7) < 1) | ((z % 7) < 1))[..., None], np.array(C["alu_2"], float), np.array(C["nuit_bleue_3"], float))
    t.dessus(2, 20, 0, 32, 28, pan)
    t.dessus(2, 20, 54, 86, 28, pan)
    t.trait((11, 30, 28), (11, 56, 28), C["alu_1"], 1.6)
    t.boite(0, 22, 34, 52, 14, 40, M.uni(C["laiton_3"]), M.uni(C["laiton_4"]))
    t.trait((11, 43, 40), (11, 43, 56), C["alu_2"], 1.3)
    t.dome(11, 43, 9, 44, 8, M.uni(C["alu_3"]))
    return t.image()


def telescope():
    t = _toile(30, 60, 130, 110)
    pan = lambda u, z: np.where((((u % 7) < 1) | ((z % 7) < 1))[..., None], np.array(C["alu_2"], float), np.array(C["nuit_bleue_3"], float))
    t.dessus(-14, 6, 14, 52, 20, pan)
    t.cylindre(20, 30, 15, 6, 66, M.tole(C["alu_2"], 4, 14), C["acier_1"])
    t.cylindre(20, 30, 15.5, 24, 28, M.uni(C["laiton_3"]))
    t.dessus(34, 54, 14, 52, 20, pan)
    return t.image()


def atterrisseur():
    t = _toile(46, 46, 120, 100)
    for u, v in ((0, 0), (46, 0), (0, 46), (46, 46)):
        t.trait((u, v, 0), (23 + (u - 23) * 0.4, 23 + (v - 23) * 0.4, 26), C["laiton_3"], 1.7)
        t.dessus(u - 4, u + 4, v - 4, v + 4, 1, M.uni(C["laiton_4"]))
    t.boite(9, 37, 9, 37, 14, 28, M.uni(C["laiton_3"], 3, 0.3), M.uni(C["laiton_4"]))
    t.boite(13, 33, 13, 33, 28, 50, M.uni(C["alu_2"]), M.uni(C["alu_3"]))
    t.gauche(33, 17, 23, 36, 44, M.uni(C["verre_2"]))
    t.gauche(33, 26, 31, 36, 44, M.uni(C["verre_2"]))
    t.trait((23, 23, 50), (23, 23, 62), C["alu_1"], 1.1)
    return t.image()


def robot():
    t = _toile(58, 40, 128, 100)
    for u in (6, 28, 50):
        X, Y = t.cx + u - 36, t.cy + (u + 36) / 2 - 8
        for f, c in ((1, "acier_1"), (0.55, "alu_1")):
            t._poser(np.hypot((t.x - X) / 0.8, t.y - Y) < 9 * f, np.array(C[c], float))
    t.boite(0, 56, 4, 32, 14, 28, M.uni(C["ceram_4"]), M.uni(C["ceram_3"]))
    t.trait((44, 12, 28), (44, 12, 54), C["alu_2"], 1.8)
    t.boite(39, 50, 8, 16, 52, 60, M.uni(C["ceram_4"]), M.uni(C["ceram_3"]))
    t.gauche(16, 41, 48, 53, 58, M.uni(C["verre_1"]))
    t.dome(14, 16, 8, 32, 6, M.uni(C["alu_3"]))
    return t.image()


def base(sol, verdure=False):
    """Des dômes reliés sur un sol d'ailleurs ; verdure : la serre."""
    t = _toile(84, 72, 180, 130)
    t.boite(-4, 88, -4, 76, 0, 5, M.uni(C[sol[0]]), M.uni(C[sol[1]], 5, 0.3))
    t.trait((30, 26, 9), (62, 48, 9), C["ceram_2"], 4)
    for u, v, r in ((26, 24, 19), (62, 50, 21), (64, 14, 11)):
        t.cylindre(u, v, r, 5, 10, M.uni(C["ceram_3"]))
        if verdure:
            t.dome(u, v, r, 10, r * 1.05, M.uni(C["verre_4"]))
            F.feuillage(t, (t.piece == t.n) & (t.y > t.cy + (u + v) / 2 - 10 - r * 0.45 + 2 * np.sin(t.x * 0.8)), int(u))
        else:
            t.dome(u, v, r, 10, r * 1.05, M.uni(C["ceram_4"], 4, 0.05))
            X, Y = t.cx + u - v, t.cy + (u + v) / 2 - 10 - r * 0.42
            for k in (-0.6, 0, 0.6):
                t._poser(np.hypot((t.x - X - k * r) / 1.1, t.y - Y - k * 3) < r * 0.15, np.array(C["lampe_2"], float))
    return t.image()


def arche(habitee=True):
    """L'arche : un anneau habité, son long corps, ses réacteurs à fusion. Sans anneau : la sonde."""
    w, h = 200, 120
    y, x = np.mgrid[:h, :w] + 0.5
    im = np.zeros((h, w, 4), np.uint8)
    cx, cy, a = 100, 60, -0.35
    u, v = (x - cx) * np.cos(a) + (y - cy) * np.sin(a), -(x - cx) * np.sin(a) + (y - cy) * np.cos(a)

    def poser(m, noms, k):
        im[m] = np.dstack([rampe(noms)[tramer(np.clip(k, 0, 0.999), len(noms))], np.full((h, w), 255, np.uint8)])[m]
    e = np.hypot(u / 17, v / 46)
    anneau = (np.abs(e - 0.9) < 0.12) & habitee
    poser(anneau & (u > -2), ["ceram_1", "ceram_2", "ceram_3"], 0.6 - v / 120)
    corps = (np.abs(v) < 9 - 5 * np.clip((u - 50) / 34, 0, 1)) & (u > -66) & (u < 84)
    poser(corps, ["ceram_1", "ceram_2", "ceram_3", "ceram_4", "ceram_4"], 0.7 - v / 16)
    poser(corps & ((np.abs(u + 30) < 2.5) | (np.abs(u - 34) < 2.5)), ["plasma_2", "plasma_3"], 0.6 - v / 18)
    poser((np.abs(v) < 3.2) & (np.abs(u) < 17) & anneau, ["ceram_2", "ceram_3"], 0.5 - v / 8)
    poser(anneau & (u <= 0), ["ceram_1", "ceram_2", "ceram_3", "ceram_4"], 0.8 - v / 120)
    ang = np.arctan2(v / 46, u / 17)
    im[anneau & (np.abs(e - 0.9) < 0.05) & (np.floor(ang * 12) % 2 == 0)] = C["lampe_2"] + (255,)
    im[corps & (np.abs(v) < 1.5) & (np.floor(u / 4) % 2 == 0) & (u > -20)] = C["lampe_2"] + (255,)
    poser((np.abs(np.abs(v) - 7) < 5) & (u > -76) & (u < -56), ["acier_1", "acier_2", "alu_1"], 0.6 - v / 30)
    jet = (np.abs(np.abs(v) - 7) < 3.6 * np.sqrt(np.clip(1 - (-76 - u) / 22, 0, 1))) & (u <= -76) & (u > -98)
    poser(jet, ["plasma_2", "plasma_3", "plasma_4", "neige_2"], 1 + (u + 76) / 26)
    plein = im[..., 3] > 0
    im[plein & ~nd.binary_erosion(plein) & ~jet] = C["nuit_1"] + (255,)
    return Image.fromarray(im, "RGBA")


def planete_icone(im):
    return lambda: im


# ------------------------------------------------------------------ tableaux des annonces (520 x 124)
def _coller(fond, im, x, y):
    fond.alpha_composite(im, (x, y)) if x >= 0 and y >= 0 else fond.alpha_composite(im, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))


def tableau_futur():
    """Le passage au futur : une fusée d'acier se repose debout, la Terre au loin."""
    im = ciel().crop((40, 40, 560, 164)).copy()
    a = np.array(im)
    a[104:, :, :3] = C["beton_2"]
    a[104:106, :, :3] = C["beton_4"]
    im = Image.fromarray(a, "RGBA")
    _coller(im, astre(40, terre, ["nuit_bleue_2", "verre_3", "verre_5"]), 52, 6)
    f = Image.open(os.path.join(ASSETS, DOSSIER, "fusee_reutilisable.png"))
    f = icone(f, 100)
    _coller(im, f, 300, 4)
    fl = Image.open(os.path.join(ASSETS, DOSSIER, "flammes_fusee.png")).crop((0, 0, 32, 96))
    im.alpha_composite(fl.crop((0, 40, 32, 56)), (300 + f.width // 2 - 16, 108 - 0))
    return im


def tableau_victoire():
    """Mars vivante et Proxima sous l'arche : l'humanité n'habite plus un seul monde."""
    im = ciel().crop((104, 0, 624, 124)).copy()
    _coller(im, astre(74, mars(3), ["nuit_bleue_2", "verre_3", "verre_5"]), -30, 22)
    _coller(im, astre(26, proxima, ["plasma_1", "plasma_3"]), 420, 52)
    _coller(im, arche(), 190, 8)
    return im


def main():
    os.makedirs(os.path.join(ASSETS, UI), exist_ok=True)
    fus = lambda n: Image.open(os.path.join(ASSETS, DOSSIER, n + ".png"))
    images = {
        "ciel": ciel(), "terre": astre(66, terre, ["nuit_bleue_2", "verre_3", "verre_5"]), "lune": astre(18, lune, marge=4), "proxima": astre(24, proxima, ["plasma_1", "plasma_3"]),
        "tableau_futur": tableau_futur(), "tableau_victoire": tableau_victoire(),
    }
    for i in range(4):
        images["mars_%d" % i] = astre(32, mars(i), [None, None, ["nuit_bleue_2", "verre_3"], ["nuit_bleue_2", "verre_3", "verre_5"]][i] or ["mars_1", "mars_3"])
    grands = {"satellite": satellite(), "telescope": telescope(), "atterrisseur": atterrisseur(), "robot": robot(), "base_lunaire": base(("beton_2", "beton_4")),
              "mine_lunaire": base(("beton_2", "beton_4")), "base_martienne": base(("mars_2", "mars_4")), "serre_martienne": base(("mars_2", "mars_4"), True), "arche": arche(), "sonde_stellaire": arche(False),
              "fusion_mars": fus("centrale_fusion"), "constellation": None, "terraformation": images["mars_3"], "fusee": fus("fusee_etages")}
    s = Image.new("RGBA", (300, 210))                   # trois satellites valent une constellation
    for x, y in ((0, 90), (90, 0), (150, 100)):
        s.alpha_composite(grands["satellite"], (x, y))
    grands["constellation"] = s
    m = grands["mine_lunaire"].copy()
    m.alpha_composite(F.M.minerai([C["beton_2"], C["beton_3"], C["beton_5"], C["beton_6"]], [C["alu_3"], C["ceram_4"]], 8).image().crop((10, 14, 106, 92)), (4, 40))
    grands["mine_lunaire"] = m
    for n, g in grands.items():
        images["icone_" + n] = icone(g, 48)
    faits = []
    for n, im in images.items():
        im.save(os.path.join(ASSETS, UI, n + ".png"))
        faits.append("%s/%s.png" % (UI, n))
    for fichier in (M.FICHIER, F.FUTUR):
        d = json.load(open(fichier, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(faits))
        open(fichier, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    if "--planche" in sys.argv:
        M.planche(list(images.values()), sys.argv[sys.argv.index("--planche") + 1], 1300)


if __name__ == "__main__":
    main()
