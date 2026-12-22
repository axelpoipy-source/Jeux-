#!/usr/bin/env python3
"""Décors de la cinématique d'ouverture (demande d'Axel, 22/12) : la grotte, sa sortie à l'aube, puis
les visions du passé, du présent et du futur. Peints en gros pixels (un pixel peint = 2 pixels fins,
comme les fonds lointains), tramés dans la palette de la préhistoire et dans celle de
data/palettes/cinematique.json (pierre dorée des cités, suies, lumières de la ville et du futur).
Usage : python3 outils/assets_cinematique.py"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "cinematique")
L, H = 640, 228          # le tableau, en pixels peints (= unités de l'écran)
PAL = {}
for nom in ("prehistoire", "cinematique"):
    with open(os.path.join(RACINE, "data", "palettes", nom + ".json"), encoding="utf-8") as f:
        PAL.update(json.load(f)["couleurs"])
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32
Y, X = np.mgrid[0:H, 0:L].astype(float)


def rvb(nom):
    c = PAL[nom]
    return [int(c[i:i + 2], 16) for i in (0, 2, 4)] + [255]


def bruit(graine, maille, octaves=4, h=H, l=L, etire=1.0):
    """Bruit doux de 0 à 1, à graine fixe ; maille : taille des plus grandes taches."""
    rng = np.random.default_rng(graine)
    total, poids, r = np.zeros((h, l)), 0.0, 1.0
    for _ in range(octaves):
        my, mx = max(1.0, maille), max(1.0, maille * etire)
        g = rng.random((int(h / my) + 3, int(l / mx) + 3))
        y, x = np.mgrid[0:h, 0:l]
        fy, fx = y / my, x / mx
        iy, ix = fy.astype(int), fx.astype(int)
        ty, tx = fy - iy, fx - ix
        ty, tx = ty * ty * (3 - 2 * ty), tx * tx * (3 - 2 * tx)
        a = g[iy, ix] * (1 - tx) + g[iy, ix + 1] * tx
        b = g[iy + 1, ix] * (1 - tx) + g[iy + 1, ix + 1] * tx
        total += r * (a * (1 - ty) + b * ty)
        poids += r
        r *= 0.5
        maille /= 2
    return total / poids


def crete(graine, base, ampl, maille):
    """Une ligne d'horizon : hauteur (y) pour chaque colonne."""
    return base + (bruit(graine, maille, 4, 2, L)[0] - 0.5) * 2 * ampl


class Toile:
    def __init__(self, vide=True):
        self.p = np.zeros((H, L, 4), np.uint8)
        if not vide:
            self.p[..., 3] = 255

    def rampe(self, valeur, noms, masque=None, trame=1.0):
        """Peint valeur (0 à 1) avec une rampe de teintes, tramée entre deux tons voisins."""
        n = len(noms)
        v = np.clip(valeur, 0, 0.9999) * (n - 1)
        seuil = (np.tile(BAYER, (H // 4 + 1, L // 4 + 1))[:H, :L] - 0.5) * trame + 0.5
        i = np.clip(np.floor(v) + (v % 1 > seuil), 0, n - 1).astype(int)
        t = np.array([rvb(x) for x in noms], np.uint8)[i]
        if masque is None:
            self.p[:] = t
        else:
            self.p[masque] = t[masque]

    def aplat(self, masque, nom):
        self.p[masque] = rvb(nom)

    def rect(self, x, y, w, h, nom):
        x0, y0 = max(0, int(x)), max(0, int(y))
        self.p[y0:max(y0, int(y + h)), x0:max(x0, int(x + w))] = rvb(nom)

    def points(self, graine, n, noms, y_max, densite=None):
        rng = np.random.default_rng(graine)
        for _ in range(n):
            x, y = int(rng.integers(0, L)), int(y_max * rng.random() ** 1.2)
            self.p[y, x] = rvb(noms[int(rng.integers(0, len(noms)))])

    def sauver(self, nom, boite=None):
        im = Image.fromarray(self.p)
        if boite:
            im = im.crop(boite)
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        im.save(os.path.join(SORTIE, nom + ".png"))
        print(nom, im.size)


def relief(b, dx=-1, dy=-1, force=9.0):
    """Lumière rasante sur un bruit pris comme relief."""
    y = np.clip(np.arange(b.shape[0]) + dy * 2, 0, b.shape[0] - 1)
    x = np.clip(np.arange(b.shape[1]) + dx * 2, 0, b.shape[1] - 1)
    return (b - b[y][:, x]) * force


def roche(graine):
    """Une paroi : grandes bosses, strates penchées, fissures ; rend (éclairage, fissures)."""
    g = bruit(graine, 46, 5, etire=1.7)
    s = bruit(graine + 1, 16, 4, etire=5.0)
    e = 0.5 + relief(g, force=7.0) + relief(s, 0, -1, 3.0) + (g - 0.5) * 0.4
    fissure = np.abs(bruit(graine + 2, 60, 5, etire=0.8) - 0.5) < 0.003
    return e, fissure


def lueur(cx, cy, r, ecrase=1.0):
    return np.clip(1 - np.hypot(X - cx, (Y - cy) * ecrase) / r, 0, 1)


def peindre(t, chemin, x, y):
    """Reporte sur la roche les bêtes peintes d'une paroi ornée du jeu (le pigment seul, sans la dalle)."""
    im = np.array(Image.open(os.path.join(RACINE, "assets", "sprites", "grotte", chemin)).convert("RGBA"))[::2, ::2].astype(int)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    pigment = (im[..., 3] > 0) & ((r + g + b < 260) | (r - b > 45))
    pigment[0], pigment[-1], pigment[:, 0], pigment[:, -1] = 0, 0, 0, 0
    ys, xs = np.nonzero(pigment)
    for yy, xx in zip(ys, xs):
        for k in range(2):               # deux fois plus grand que dans les galeries
            for j in range(2):
                t.p[y + 2 * yy + k, x + 2 * xx + j] = rvb("ocre_rouge_1" if r[yy, xx] - b[yy, xx] > 45 else "brun_1")


def aube():
    """Le ciel du premier matin : du bleu de la nuit à l'or, le soleil bas à droite."""
    t = Toile()
    halo = lueur(470, 104, 210) ** 1.6
    v = Y / 150 + (bruit(100, 40, 3, etire=6.0) - 0.5) * 0.12 + halo * 0.4
    t.rampe(v, ["nuit_2", "ciel_1", "ciel_2", "lointain_2", "ciel_3", "ciel_4", "sable_3", "ciel_4"])
    t.points(101, 60, ["ciel_4", "neige_ombre"], 40)
    nuages(t, 102, ["ciel_2", "lointain_2", "ciel_3", "ciel_4"], 14, 96, 0.6)
    t.aplat(np.hypot(X - 470, Y - 104) < 13, "blanc_chaud")
    t.sauver("aube")


def nuit():
    """La nuit des premiers temps : la Voie lactée au-dessus d'un horizon à peine bleu."""
    t = Toile()
    voie = np.clip(1 - np.abs(Y - 92 + (X - 320) * 0.22 + 26 * (bruit(103, 60) - 0.5)) / 46, 0, 1)
    v = Y / 300 + voie * bruit(104, 26, 5) * 0.75
    t.rampe(v, ["nuit_1", "nuit_1", "nuit_2", "ciel_1", "lointain_1", "ciel_2"])
    t.points(105, 380, ["ciel_4", "ciel_2", "neige_ombre", "lointain_2"], 220)
    rng = np.random.default_rng(106)
    for _ in range(420):
        x, y = int(rng.integers(0, L)), int(rng.integers(0, H))
        if rng.random() < voie[y, x]:
            t.p[y, x] = rvb(["ciel_4", "neige_ombre", "lointain_2"][int(rng.integers(0, 3))])
    for _ in range(9):
        x, y = int(rng.integers(10, L - 10)), int(rng.integers(6, 120))
        t.rect(x - 1, y, 3, 1, "neige_ombre"); t.rect(x, y - 1, 1, 3, "neige_ombre"); t.rect(x, y, 1, 1, "ciel_4")
    t.sauver("nuit")


# ------------------------------------------------------------------ la grotte
def grotte():
    """L'intérieur, éclairé par le petit feu du sol (à x=320, y=186)."""
    t = Toile()
    e, fis = roche(11)
    sol = crete(14, 170, 5, 60)
    feu = lueur(320, 178, 330, 1.25) ** 1.15
    v = feu * (0.55 + 0.75 * e)
    t.rampe(v, ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4", "sable_2"])
    t.aplat(fis & (v > 0.12), "brun_1")
    ds = Y > sol
    es = 0.5 + relief(bruit(15, 14, 4, etire=4.0), 0, -1, 5.0)
    vs = lueur(320, 192, 300, 2.6) ** 1.1 * (0.5 + 0.7 * es)
    t.rampe(vs, ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4"], ds)
    t.aplat(np.abs(Y - sol) < 1, "brun_1")
    peindre(t, "paroi_ornee_1.png", 142, 62)
    peindre(t, "paroi_ornee_4.png", 400, 70)
    # stalactites, à contre-jour dans l'ombre du plafond
    rng = np.random.default_rng(5)
    for _ in range(34):
        x, l, w = rng.uniform(0, L), rng.uniform(14, 58), rng.uniform(4, 9)
        haut = 10 + 14 * np.sin(x / 70.0)
        dans = (Y < haut + l) & (np.abs(X - x) < w * np.clip(1 - (Y - haut) / l, 0, 1) ** 0.8 + 0.4)
        cote = np.sign(320 - x) * (X - x) > w * 0.25
        t.aplat(dans, "nuit_1")
        t.aplat(dans & cote & (Y > haut + 4) & (np.abs(x - 320) < 230), "brun_2")
    plafond = 12 + 14 * np.sin(X / 70.0) + 10 * bruit(17, 30)
    t.aplat(Y < plafond, "nuit_1")
    t.sauver("grotte")


def bouche():
    """La sortie vue de l'intérieur : la roche noire encadre un trou (vide) par où entre le jour."""
    t = Toile()
    e, fis = roche(23)
    a = np.arctan2(Y - 122, X - 320)
    bord = 1 + 0.13 * np.sin(a * 3 + 1.0) + 0.08 * np.sin(a * 7 + 2) + 0.22 * (bruit(24, 26) - 0.5)
    d = np.hypot((X - 320) / 118, (Y - 122) / 92) / bord       # 1 : le bord du trou
    sol = crete(25, 186, 3, 30)
    mur = (d > 1) | (Y > sol)
    jour = np.clip(1.5 - (d - 1) * 1.15, 0, 1.5) / 1.5
    v = jour ** 2.4 * (0.35 + 0.9 * e)
    froid = ["nuit_1", "nuit_1", "nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2", "sable_3"]
    t.rampe(v, froid, mur)
    t.aplat(mur & fis & (v > 0.15), "nuit_1")
    arete = (d > 1) & (d < 1.022 + 0.02 * e) & (Y < sol)
    t.aplat(arete & (e > 0.42), "ciel_4")
    # le sol reçoit une longue flaque de jour
    s = Y > sol
    fl = np.clip(1.15 - np.abs(X - 320) / (95 + (Y - sol) * 3.2), 0, 1) * np.clip(1.25 - (Y - sol) / 55, 0, 1)
    es = 0.5 + relief(bruit(26, 9, 4, etire=5.0), 0, -1, 4.0)
    t.rampe(fl * (0.5 + 0.7 * es), ["nuit_1", "nuit_2", "roche_ombre", "pierre_1", "pierre_2", "sable_3", "ciel_4"], s)
    t.sauver("bouche")


def falaise():
    """Dehors : le flanc de la montagne à gauche, l'entrée noire, et la terrasse d'herbe et de pierre."""
    t = Toile()
    e, fis = roche(31)
    droite = 236 + 46 * (bruit(32, 40)[:, :1] - 0.5) * 2 - (Y - 40) * 0.12 + 26 * np.clip((Y - 130) / 60, 0, 1)
    terr = crete(33, 184, 3, 80) + np.clip((X - 430) / 210, 0, 1) ** 2 * 46
    mur = (X < droite) & (Y < terr + 4)
    vers_jour = np.clip(0.25 + X / 300, 0, 1)
    v = (0.12 + 0.75 * e) * (0.45 + 0.65 * vers_jour)
    t.rampe(v, ["nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2", "gris_5", "ciel_4"], mur)
    t.aplat(mur & fis, "nuit_2")
    lisiere = mur & (X > droite - 3)
    t.aplat(lisiere & (e > 0.35), "ciel_4")
    # l'entrée
    b = 1 + 0.2 * (bruit(35, 14) - 0.5)
    d = np.hypot((X - 136) / 40, np.clip(182 - Y, 0, None) / 66) / b
    t.aplat((d < 1.1) & (Y < terr + 4), "roche_ombre")
    t.aplat((d < 1.0) & (Y < terr + 4), "nuit_1")
    # mousses et touffes accrochées à la roche
    m = (bruit(36, 18) > 0.66) & mur & (d > 1.15) & (e > 0.45)
    t.rampe(e, ["vegetation_1", "vegetation_2", "vegetation_3"], m)
    # la terrasse
    s = Y > terr
    g = bruit(37, 12, 4, etire=3.0)
    vs = 0.35 + relief(g, 0, -1, 4.0) + 0.35 * np.clip(1 - (Y - terr) / 14, 0, 1) - 0.25 * np.clip((Y - terr) / 40, 0, 1)
    t.rampe(vs, ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"], s)
    pierre = s & (np.hypot((X - 150) / 130, (Y - terr) / 26) + 0.5 * bruit(38, 9) < 1.05)
    t.rampe(0.45 + relief(bruit(39, 7, 3, etire=2.0), 0, -1, 2.5) + X / 900, ["nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2"], pierre)
    rng = np.random.default_rng(6)
    for _ in range(420):
        x = int(rng.integers(262, L))
        h = int(rng.integers(2, 6))
        y = int(terr[0, x] if terr.ndim > 1 else terr[x])
        t.p[y - h + 1:y + 2, x] = rvb(["vegetation_3", "vegetation_4", "vegetation_5"][int(rng.integers(0, 3))])
    t.sauver("falaise")


# ------------------------------------------------------------------ le passé
def main_ouverte(k):
    """Une main ouverte (paume, quatre doigts en éventail, pouce), taille k."""
    im = Image.new("L", (30 * k, 34 * k))
    d = ImageDraw.Draw(im)
    d.ellipse((8 * k, 15 * k, 21 * k, 29 * k), fill=255)
    d.rectangle((11 * k, 25 * k, 18 * k, 33 * k), fill=255)
    for x0, y0, x1, y1 in ((10, 18, 6, 7), (13, 16, 11.5, 3.5), (16, 16, 17, 3.5), (19, 18, 22, 7), (10, 24, 2.5, 17)):
        n = 24
        for i in range(n + 1):
            x, y = (x0 + (x1 - x0) * i / n) * k, (y0 + (y1 - y0) * i / n) * k
            r = 1.75 * k
            d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    return np.array(im) > 0


def mains():
    """La paroi des anciens : mains au pochoir soufflées à l'ocre, à la lueur d'une torche."""
    t = Toile()
    e, fis = roche(41)
    v = lueur(330, 120, 420, 1.3) * (0.4 + 0.85 * e)
    t.rampe(v, ["nuit_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4", "sable_3", "ciel_4"])
    t.aplat(fis, "terre_1")
    rng = np.random.default_rng(8)
    grain = rng.random((H, L))
    places = [(150, 84, 2), (226, 60, 2), (262, 138, 2), (330, 84, 3), (424, 62, 2), (418, 146, 2), (504, 92, 2), (336, 168, 1), (190, 154, 2),
              (96, 124, 1), (566, 134, 1), (490, 162, 1)]
    for i, (cx, cy, k) in enumerate(places):
        m = main_ouverte(k)
        m = m if i % 2 else m[:, ::-1]
        im = Image.fromarray(m.astype(np.uint8) * 255).rotate(float(rng.uniform(-24, 24)), expand=True)
        m = np.array(im) > 0
        h, l = m.shape
        x0, y0 = cx - l // 2, cy - h // 2
        zone = np.zeros((H, L), bool)
        ys, xs = np.nonzero(m)
        ok = (ys + y0 >= 0) & (ys + y0 < H) & (xs + x0 >= 0) & (xs + x0 < L)
        zone[ys[ok] + y0, xs[ok] + x0] = True
        flou = np.zeros((H, L))
        for dy in range(-4 * k, 4 * k + 1):
            for dx in range(-4 * k, 4 * k + 1):
                if dx * dx + dy * dy < 16 * k * k:
                    flou = np.maximum(flou, np.roll(np.roll(zone, dy, 0), dx, 1) * (1 - np.hypot(dx, dy) / (4.2 * k)))
        souffle = (flou > grain * 0.8) & ~zone & (v > 0.12)
        teintes = ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2"] if i % 3 else ["brun_1", "gris_1", "gris_2"]
        t.rampe(v * 1.1, teintes, souffle)
    t.sauver("mains")


def ciel(t, noms, y_max=H, soleil=None, trame=1.0, graine=50):
    v = Y / y_max + (bruit(graine, 40, 3, etire=6.0) - 0.5) * 0.12
    t.rampe(v, noms, trame=trame)
    if soleil:
        x, y, r, c = soleil
        t.aplat(np.hypot(X - x, Y - y) < r, c)


def nuages(t, graine, noms, y0, y1, seuil=0.6):
    b = bruit(graine, 34, 5, etire=4.5)
    bord = np.clip(1 - np.minimum(Y - y0, y1 - Y) / 22, 0, 1) * 0.3      # le banc s'effiloche en haut et en bas
    m = b > seuil + bord
    t.rampe(0.5 + relief(b, 0, -1, 7.0), noms, m)


def temple(t, x, sol, l, h, clair, moyen, ombre, noir):
    """Un temple à colonnes, éclairé par la gauche."""
    t.rect(x - 6, sol - 4, l + 12, 4, moyen)
    t.rect(x - 3, sol - 7, l + 6, 3, clair)
    ht = h * 0.24
    t.rect(x, sol - h + h * 0.24, l, h * 0.76 - 7, noir)
    n = max(4, int(l // 11))
    for i in range(n):
        cx = x + i * (l - 5) / (n - 1)
        t.rect(cx, sol - h + ht, 5, h - 7 - ht, moyen)
        t.rect(cx, sol - h + ht, 2, h - 7 - ht, clair)
        t.rect(cx + 4, sol - h + ht, 1, h - 7 - ht, ombre)
        t.rect(cx - 1, sol - h + ht, 7, 2, clair)
    t.rect(x - 3, sol - h + ht * 0.55, l + 6, ht * 0.5, moyen)
    t.rect(x - 3, sol - h + ht * 0.55, l + 6, 1, clair)
    dy = (sol - h + ht * 0.55) - Y
    fr = (dy > 0) & (np.abs(X - (x + l / 2)) < (l / 2 + 4) * (1 - dy / (ht * 1.1)))
    t.aplat(fr, ombre)
    bord = fr & (np.abs(X - (x + l / 2)) > (l / 2 + 4) * (1 - dy / (ht * 1.1)) - 3)
    t.aplat(bord, clair)


def maisons(t, graine, x0, x1, sol, teintes, h0=8, h1=22, fenetre="nuit_2"):
    rng = np.random.default_rng(graine)
    x = x0
    while x < x1:
        l, h = int(rng.integers(10, 24)), int(rng.integers(h0, h1))
        y = sol[int(min(L - 1, max(0, x)))] if not np.isscalar(sol) else sol
        t.rect(x, y - h, l, h + 6, teintes[1])
        t.rect(x, y - h, 3, h + 6, teintes[0])
        t.rect(x + l - 3, y - h, 3, h + 6, teintes[2])
        t.rect(x - 1, y - h - 2, l + 2, 3, teintes[3])
        for k in range(int(l // 7)):
            t.rect(x + 4 + k * 6, y - h + 5, 2, 3, fenetre)
        x += l + int(rng.integers(0, 4))


def cite():
    """Des murs de pierre : une cité antique au couchant, son temple, son aqueduc."""
    t = Toile()
    ciel(t, ["ciel_1", "ciel_2", "lointain_2", "ciel_3", "ciel_4", "or_4", "or_4"], 170, (470, 112, 17, "blanc_chaud"))
    nuages(t, 51, ["ciel_3", "ciel_4", "blanc_chaud"], 20, 92, 0.6)
    for g, base, a, c in ((52, 128, 14, "lointain_2"), (53, 142, 10, "lointain_1")):
        t.aplat(Y > crete(g, base, a, 90), c)
    # l'aqueduc au loin
    t.rect(330, 128, 310, 5, "or_2")
    t.rect(330, 128, 310, 1, "or_4")
    for i in range(16):
        x = 336 + i * 20
        t.rect(x, 133, 6, 42, "or_1")
        t.rect(x, 133, 2, 42, "or_3")
        arc = (np.hypot(X - (x + 13), Y - 141) > 7) & (np.abs(X - (x + 13)) < 8) & (Y >= 133) & (Y < 141)
        t.aplat(arc, "or_2")
    # la colline du temple
    col = 176 - 62 * np.exp(-((X[0] - 190) / 120) ** 2) + (bruit(54, 20, 3, 2, L)[0] - 0.5) * 6
    t.rampe(0.6 - (Y - col) / 90 + relief(bruit(55, 14), force=3.0), ["vegetation_1", "vegetation_2", "terre_2", "terre_3", "terre_4"], Y > col)
    maisons(t, 56, 40, 130, col + 8, ["or_4", "or_3", "or_1", "brique_2"])
    maisons(t, 57, 250, 380, col + 8, ["or_4", "or_3", "or_1", "brique_2"])
    temple(t, 142, 118, 98, 62, "blanc_chaud", "or_4", "or_2", "or_1")
    # la ville basse et son rempart
    maisons(t, 58, 0, 640, 196, ["or_4", "or_3", "or_1", "brique_3"], 10, 30)
    t.rect(0, 192, 640, 40, "or_2")
    t.rect(0, 192, 640, 2, "or_4")
    for x in range(0, L, 9):
        t.rect(x, 187, 5, 6, "or_2")
        t.rect(x, 187, 5, 1, "or_4")
    rng = np.random.default_rng(59)
    for y in range(197, H, 6):
        for x in range(-(y % 12), L, 14):
            t.rect(x, y, 13, 1, "or_1")
            t.rect(x, y - 5, 1, 5, "or_1")
            if rng.random() < 0.2:
                t.rect(x + 1, y - 4, 11, 1, "or_3")
    for x in (70, 300, 540):
        t.rect(x, 164, 44, 70, "or_2")
        t.rect(x, 164, 5, 70, "or_4")
        t.rect(x + 36, 164, 8, 70, "or_1")
        for k in range(5):
            t.rect(x - 2 + k * 10, 157, 7, 8, "or_2")
            t.rect(x - 2 + k * 10, 157, 7, 1, "or_4")
        t.rect(x + 20, 178, 4, 11, "nuit_2")
    t.sauver("cite")


def usines():
    """Du métal arraché au feu : cheminées, hauts fourneaux et verrières dans la nuit rougie."""
    t = Toile()
    ciel(t, ["nuit_1", "suie_1", "suie_2", "brique_1", "brique_2", "brique_3"], 178, graine=60)
    b = bruit(61, 44, 5, etire=2.6)
    t.rampe(0.35 + relief(b, 0, 1, 8.0) + Y / 500, ["nuit_1", "suie_1", "suie_2", "suie_3", "brique_2"], (b > 0.52) & (Y < 140))
    rng = np.random.default_rng(62)
    # au fond
    t.aplat(Y > 166, "suie_1")
    for _ in range(16):
        x, h = rng.uniform(0, L), rng.uniform(40, 95)
        t.rect(x, 172 - h, 7, h, "suie_2")
        t.rect(x - 1, 172 - h, 9, 3, "suie_3")
    # halles à toits en dents de scie
    x = -10
    while x < L:
        l, h = int(rng.integers(70, 120)), int(rng.integers(30, 48))
        t.rect(x, 200 - h, l, h, "suie_1")
        for k in range(int(l // 18)):
            dent = (X >= x + k * 18) & (X < x + k * 18 + 18) & (Y < 200 - h) & (Y > 200 - h - 12 * (1 - (X - x - k * 18) / 18))
            t.aplat(dent, "suie_1")
            t.rect(x + k * 18, 189 - h, 1, 12, "ampoule_1")
            for j in range(2):
                t.rect(x + 3 + k * 18, 208 - h + j * 10, 5, 6, "ampoule_1" if rng.random() < 0.6 else "suie_2")
                t.rect(x + 9 + k * 18, 208 - h + j * 10, 5, 6, "ampoule_2" if rng.random() < 0.4 else "suie_2")
        x += l + int(rng.integers(2, 12))
    # trois grandes cheminées de brique
    for x, h, w in ((120, 158, 20), (470, 172, 22), (560, 134, 17)):
        y0 = 200 - h
        larg = w / 2 + (Y - y0) / h * 5
        m = (Y > y0) & (Y < 204) & (np.abs(X - x) < larg)
        t.aplat(m, "brique_1")
        t.aplat(m & (X - x > larg * 0.35), "brique_3")
        t.aplat(m & (X - x < -larg * 0.4), "suie_1")
        t.aplat(m & (Y.astype(int) % 5 == 0), "suie_1")
        t.rect(x - w / 2 - 2, y0, w + 5, 5, "brique_2")
    t.rect(0, 200, L, 30, "nuit_1")
    t.rect(0, 207, L, 1, "suie_3")
    for x in range(0, L, 10):
        t.rect(x, 209, 6, 2, "suie_2")
    t.sauver("usines")


def train():
    """Une locomotive et ses wagons, en ombre, fenêtres allumées (vers la gauche)."""
    t = Toile()
    c, r = "nuit_1", "suie_3"
    t.rect(6, 12, 34, 13, c); t.rect(4, 14, 2, 9, c); t.rect(6, 12, 34, 1, r)
    t.rect(11, 3, 5, 9, c); t.rect(9, 2, 9, 2, c); t.rect(24, 8, 6, 5, c)
    t.rect(40, 4, 16, 21, c); t.rect(38, 2, 20, 2, c); t.rect(44, 8, 7, 6, "ampoule_2")
    t.rect(1, 22, 5, 5, c); t.rect(3, 15, 1, 3, "ampoule_2")
    t.rect(59, 9, 20, 16, c); t.rect(61, 7, 16, 3, "suie_2")
    for k in range(3):
        x = 83 + k * 50
        t.rect(x, 5, 46, 20, c); t.rect(x - 1, 3, 48, 2, "suie_2")
        for j in range(5):
            t.rect(x + 4 + j * 8, 9, 5, 6, "ampoule_1" if (j + k) % 4 else "ampoule_2")
    for x in (12, 22, 33, 46, 63, 73, 88, 121, 138, 171, 188, 221):
        rond = np.hypot(X - x, Y - 26) < 4.3
        t.aplat(rond, "suie_1")
        t.aplat(rond & (np.hypot(X - x, Y - 26) < 1.6), r)
    t.sauver("train", (0, 0, 232, 32))


def ville():
    """Le présent : des tours plus hautes que les arbres, la nuit, au bord d'un fleuve."""
    t = Toile()
    ciel(t, ["nuit_1", "nuit_2", "neon_1", "neon_1", "neon_2", "ciel_3"], 186, graine=70)
    t.points(71, 130, ["ciel_4", "ciel_2", "neige_ombre"], 80)
    rng = np.random.default_rng(72)

    def rangee(n, h0, h1, corps, clair, allume, part, l0=16, l1=34):
        x = -8
        while x < L:
            l = int(rng.integers(l0, l1))
            centre = np.exp(-((x + l / 2 - 330) / 210) ** 2)
            h = int(rng.uniform(h0, h1) * (0.45 + 0.75 * centre))
            y = 186 - h
            t.rect(x, y, l, h, corps)
            t.rect(x, y, 1, h, clair)
            forme = int(rng.integers(0, 4))
            if forme == 1:
                t.rect(x + l * 0.2, y - 6, l * 0.6, 6, corps); t.rect(x + l * 0.4, y - 12, l * 0.2, 6, corps)
            elif forme == 2:
                t.rect(x + l // 2, y - 16, 1, 16, clair)
            elif forme == 3:
                t.aplat((X >= x) & (X < x + l) & (Y < y) & (Y > y - 10 * (X - x) / l), corps)
            pas = int(rng.integers(3, 5))
            for wy in range(y + 4, 184, pas):
                etage = rng.random() < 0.08
                for wx in range(int(x) + 3, int(x) + l - 2, 3):
                    if etage or rng.random() < part:
                        t.rect(wx, wy, 2 if pas == 3 else 1, 1 if pas == 3 else 2, allume[int(rng.integers(0, len(allume)))])
            x += l + int(rng.integers(-3, 5))

    rangee(0, 90, 130, "neon_1", "neon_2", ["neon_2", "ciel_2"], 0.25)
    rangee(1, 95, 165, "nuit_2", "neon_2", ["ampoule_1", "ampoule_2", "neon_3"], 0.30)
    rangee(2, 40, 90, "nuit_1", "nuit_2", ["ampoule_2", "ampoule_2", "neon_3", "blanc_chaud"], 0.36, 24, 46)
    # le fleuve : la ville renversée, brisée par les rides
    for y in range(187, H):
        src = 186 - int((y - 186) * 2.6) - 1
        dec = int(3 * np.sin(y * 1.7) + 2 * np.sin(y * 0.6))
        ligne = np.roll(t.p[max(0, src)], dec, 0)
        if y % 3 == 0:
            t.p[y] = rvb("neon_1")
            garde = rng.random(L) < 0.25
            t.p[y][garde] = ligne[garde]
        else:
            t.p[y] = ligne
            t.p[y][rng.random(L) < 0.35] = rvb("nuit_2")
    t.rect(0, 185, L, 3, "nuit_1")
    for x in range(6, L, 22):
        t.rect(x, 184, 1, 1, "blanc_chaud"); t.rect(x, 188, 1, 5, "ampoule_1")
    t.sauver("ville")


def pas_de_tir():
    """L'aube du futur : la plaine d'envol, sa tour et les fumées."""
    t = Toile()
    ciel(t, ["nuit_1", "nuit_2", "neon_1", "neon_2", "futur_2", "ciel_3", "ciel_4"], 206, graine=80)
    t.points(81, 170, ["ciel_4", "blanc_chaud", "ciel_2"], 110)
    for g, b, a, c in ((82, 182, 10, "neon_1"), (83, 194, 6, "nuit_2")):
        t.aplat(Y > crete(g, b, a, 80), c)
    t.rect(0, 204, L, 30, "nuit_1")
    # la tour de service
    for x in (356, 372):
        t.rect(x, 78, 2, 128, "nuit_2"); t.rect(x, 78, 1, 128, "futur_2")
    for y in range(78, 204, 10):
        t.rect(356, y, 18, 1, "futur_2")
        for k in range(14):
            t.p[min(H - 1, y + int(k * 0.7)), 358 + k] = rvb("neon_2")
    for y in (100, 134, 168):
        t.rect(334, y, 22, 2, "nuit_2"); t.rect(334, y, 22, 1, "futur_3")
    t.rect(364, 64, 1, 14, "futur_3")
    # coupoles et phares
    for x, r in ((86, 26), (150, 16), (520, 30), (586, 18)):
        d = np.hypot(X - x, (Y - 205) * 1.15)
        t.aplat((d < r) & (Y < 205), "nuit_2")
        t.aplat((d < r) & (d > r - 2) & (Y < 205) & (X > x - r * 0.3), "futur_3")
        for k in range(-2, 3):
            t.rect(x + k * r / 3, 199, 2, 2, "ampoule_2")
    for x in range(0, L, 26):
        t.rect(x, 206, 2, 1, "futur_4")
    t.sauver("envol")


def fusee():
    t = Toile()
    cx = 14
    larg = np.where(Y < 22, 8.0 * np.clip(Y / 22, 0, 1) ** 0.6, 8.0)
    corps = (np.abs(X - cx) < larg) & (Y < 92)
    t.aplat(corps, "blanc_chaud")
    t.aplat(corps & (X > cx + 2), "neige_ombre")
    t.aplat(corps & (X > cx + 5), "ciel_2")
    t.rect(cx - 7, 34, 15, 2, "futur_2"); t.rect(cx - 7, 66, 15, 2, "futur_2")
    t.aplat(np.hypot(X - cx + 1, Y - 26) < 3.4, "nuit_2"); t.aplat(np.hypot(X - cx + 1, Y - 26) < 2.2, "futur_4")
    for s in (-1, 1):
        ail = (s * (X - cx) >= 7) & (s * (X - cx) < 7 + (Y - 68) * 0.28) & (Y > 68) & (Y < 96)
        t.aplat(ail, "futur_2" if s < 0 else "neon_2")
    t.rect(cx - 5, 92, 11, 4, "roche_ombre")
    t.sauver("fusee", (0, 0, 28, 98))


def colonie():
    """Une autre planète : dômes habités sous un monde aux anneaux."""
    t = Toile()
    ciel(t, ["nuit_1", "nuit_1", "nuit_2", "futur_1", "futur_1", "futur_2"], 200, graine=90)
    t.points(91, 420, ["blanc_chaud", "ciel_4", "ciel_2", "neige_ombre", "futur_4"], 170)
    # la planète et ses anneaux
    cx, cy, r = 452, 78, 50
    d = np.hypot(X - cx, Y - cy)
    ax, ay = (X - cx) * 0.94 + (Y - cy) * 0.34, -(X - cx) * 0.34 + (Y - cy) * 0.94
    an = np.hypot(ax, ay * 4.4)
    anneau = (an > 66) & (an < 104) & ~((an > 84) & (an < 88))
    bandes = bruit(92, 18, 4, etire=1.0)
    ombre = np.clip(1.15 - np.hypot(X - cx + 22, Y - cy + 18) / 74, 0, 1)
    boule = d < r
    t.rampe(ombre * (0.75 + 0.5 * np.sin(ay / 4.2 + bandes * 3)), ["nuit_1", "futur_1", "neon_2", "futur_2", "ciel_3", "ciel_4", "blanc_chaud"], boule)
    vus = anneau & (~boule | (ay > 0))
    t.rampe(0.9 - np.abs(an - 85) / 34 + 0.1 * np.sin(an * 1.3), ["futur_1", "futur_2", "ciel_3", "ciel_4"], vus)
    t.aplat(np.hypot(X - 150, Y - 46) < 9, "neige_ombre"); t.aplat(np.hypot(X - 153, Y - 48) < 8, "ciel_2")
    # le sol
    for g, b, a, c in ((93, 168, 16, "futur_1"), (94, 184, 8, "neon_1")):
        t.aplat(Y > crete(g, b, a, 60), c)
    s = crete(95, 198, 4, 70)
    t.rampe(0.5 + relief(bruit(96, 12, 4, etire=4.0), 0, -1, 5.0) - (Y - s) / 80, ["nuit_1", "nuit_2", "neon_1", "neon_2", "ciel_2"], Y > s)
    # les dômes, avec des arbres dedans
    rng = np.random.default_rng(97)
    for x, r in ((128, 40), (222, 60), (318, 34), (560, 44)):
        d = np.hypot(X - x, Y - 202)
        dome = (d < r) & (Y < 202)
        t.rampe((202 - Y) / r * 0.7, ["futur_3", "futur_2", "futur_1", "futur_1"], dome)
        for _ in range(int(r / 3)):
            a, h = rng.uniform(-0.75, 0.75) * r, rng.uniform(0.15, 0.4) * r
            t.rect(x + a, 202 - h, 1, h, "nuit_1")
            t.aplat(np.hypot(X - x - a, (Y - 202 + h) * 1.2) < h * 0.38, ["aiguille_2", "vegetation_3", "aiguille_1"][int(rng.integers(0, 3))])
        for k in range(-2, 3):
            hb = rng.uniform(0.2, 0.55) * r
            bx = x + k * r * 0.26
            t.rect(bx, 202 - hb, 5, hb, "nuit_2")
            for wy in range(int(202 - hb) + 2, 200, 3):
                t.rect(bx + 1, wy, 3, 1, "ampoule_2" if rng.random() < 0.7 else "futur_4")
        for k in range(-2, 3):         # nervures du verre
            nerv = dome & (np.abs((X - x) - k * 0.42 * np.sqrt(np.clip(r * r - (Y - 202) ** 2, 0, None))) < 0.5)
            t.aplat(nerv, "futur_3")
        t.aplat((d < r) & (d > r - 1.6) & (Y < 202), "futur_4")
        t.aplat((np.abs(d - r * 0.8) < 1) & (np.arctan2(202 - Y, x - X) > 0.7) & (np.arctan2(202 - Y, x - X) < 1.2), "blanc_chaud")
        t.rect(x - r - 2, 201, 2 * r + 4, 4, "nuit_2"); t.rect(x - r - 2, 201, 2 * r + 4, 1, "futur_3")
    t.sauver("colonie")


if __name__ == "__main__":
    import sys
    os.makedirs(SORTIE, exist_ok=True)
    tout = [aube, nuit, grotte, bouche, falaise, mains, cite, usines, train, ville, pas_de_tir, fusee, colonie]
    for f in tout:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
