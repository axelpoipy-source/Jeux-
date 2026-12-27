#!/usr/bin/env python3
"""Habillage du futur : l'intérieur d'un vaisseau-jardin. Coque de céramique blanche où court un trait de lumière, nuit
étoilée derrière la vitre, feuillage aux angles ; l'arbre des savoirs est un grand hublot ouvert sur l'espace.

Usage : python3 outils/assets_orbite.py   (depuis la racine du projet)
Écrit dans assets/ui/arbre_futur/ (le ciel, le bord du hublot, les astres, la coque, le cadre d'écran) et assets/ui/futur/
(mêmes pièces qu'outils/assets_deco.py), plus le socle de assets/ui/voisins/. Atelier : outils/atelier_ages.py futur.
Ni nids d'abeilles ni quadrillage (Axel, 24/12). Couleurs : préhistoire, moderne et data/palettes/futur.json.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

import assets_medieval as A
from assets_medieval import COIN, H, L, MARGE, MILIEU, TUILE, bruit_boucle, cercle, etendre, poser, relief, rgba, vide
from assets_arbre_grotte import bruit
from assets_deco import annexes, coins, contourer, declarer, ellipse, image, neuf_tranches, trait, voiler
from assets_victorien import forme

ARBRE, FENETRE = "ui/arbre_futur/", "ui/futur/"
LUEUR = ["plasma_4", "plasma_3", "plasma_2", "plasma_1"]


def feuillage(a, x, y, r, n, graine):
    """Touffe de feuilles pointues qui retombe autour de (x, y)."""
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    g = np.random.default_rng(graine)
    for i in range(n):
        t = g.uniform(-.3, math.pi + .3) if i % 3 else g.uniform(0, math.tau)
        q = r * g.uniform(.5, 1)
        x1, y1 = x + math.cos(t) * q, y + math.sin(t) * q * .9 + q * .12
        nx, ny = -math.sin(t) * r * .15, math.cos(t) * r * .15
        mx, my = x + math.cos(t) * q * .5, y + math.sin(t) * q * .45
        c = ("jardin_1", "jardin_2", "jardin_2", "jardin_3", "jardin_4")[min(4, i * 5 // n)]
        d.polygon([(x, y), (mx + nx, my + ny), (x1, y1), (mx - nx, my - ny)], fill=rgba(c))
        if i % 2:
            d.line([(x, y), (x1, y1)], fill=rgba("jardin_1" if c != "jardin_1" else "jardin_2"))
    return np.asarray(im).copy()


# ------------------------------------------------------------------ fenêtres
def nuit(l, h, graine):
    """La vitre : bleu nuit, étoiles rares, trois orbites pâles où passe une planète ; se raccorde."""
    r = np.random.default_rng(graine)
    v = bruit_boucle(l, h, 64, graine) * .7 + bruit_boucle(l, h, 16, graine + 1) * .3
    a = vide(l, h)
    a[:] = rgba("nuit_1")
    a[v > .6] = rgba("acier_1")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for x, y, rx, ry, t in ((60, 70, 66, 26, .7), (190, 170, 84, 34, 2.6), (40, 220, 40, 16, 4.0)):
        for ox in (-l, 0, l):
            for oy in (-h, 0, h):
                d.ellipse([x + ox - rx, y + oy - ry, x + ox + rx, y + oy + ry], outline=rgba("plasma_1"))
                px, py = x + ox + math.cos(t) * rx, y + oy + math.sin(t) * ry
                d.ellipse([px - 3, py - 3, px + 3, py + 3], fill=rgba("plasma_2"))
                d.ellipse([px - 2, py - 3, px + 1, py], fill=rgba("plasma_3"))
                d.ellipse([x + ox - 5, y + oy - 5, x + ox + 5, y + oy + 5], outline=rgba("plasma_1"))
    a = np.asarray(im).copy()
    for _ in range(70):
        x, y = int(r.integers(l)), int(r.integers(h))
        a[y, x] = rgba("ceram_1" if r.random() < .7 else "plasma_3")
    return a


def coin_fenetre(t):
    """Coin arrondi : un joint de coque, son feu de position et une plante qui en déborde."""
    def coque(d, k):
        d.rounded_rectangle([1 * k, 1 * k, (t + 20) * k, 25 * k], radius=12 * k, fill=255)
        d.rounded_rectangle([1 * k, 1 * k, 25 * k, (t + 20) * k], radius=12 * k, fill=255)
        d.ellipse([4 * k, 4 * k, 36 * k, 36 * k], fill=255)
    m = forme(t, t, coque)
    y, x = np.mgrid[0:t, 0:t]
    m &= (np.minimum(x, y) < 25) | (np.hypot(x - 20, y - 20) < 16)
    a = relief(m, "ceram_4", "ceram_3", "ceram_1")
    p = np.pad(m, 2)
    dedans = m & p[4:, 2:-2] & p[2:-2, 4:]
    a[m & ~dedans] = rgba("ceram_2")
    a[m & ((x + y) % 97 == 0)] = rgba("ceram_2")
    a = contourer(a, "nuit_1")
    # joint et hublot rond
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for q, c in ((11, "ceram_1"), (10, "ceram_4"), (9, "ceram_2"), (8, "nuit_1"), (7, "plasma_1")):
        d.ellipse([20 - q, 20 - q, 20 + q, 20 + q], fill=rgba(c))
    a = feuillage(np.asarray(im).copy(), 20, 18, 14, 26, 4)
    for s in (0, 1):                            # vis noyées
        px, py = (t - 5, 8) if not s else (8, t - 5)
        poser(a, cercle(3, 1.6, ["ceram_1", "ceram_1", "ceram_4"]), px - 1, py - 1)
    return a


def fenetre():
    """Panneau : coque de céramique bombée, une gorge sombre où court la lumière, vitre étoilée."""
    poutre = [("nuit_1", "nuit_1"), ("ceram_4", "ceram_2"), ("ceram_4", "ceram_2"), ("ceram_3", "ceram_3"), ("ceram_3", "ceram_3"), ("ceram_2", "ceram_2"),
              ("nuit_1", "nuit_1"), ("plasma_2", "plasma_2"), ("plasma_4", "plasma_4"), ("plasma_2", "plasma_2"), ("nuit_1", "nuit_1"),
              ("ceram_4", "ceram_4"), ("ceram_3", "ceram_3"), ("ceram_3", "ceram_2"), ("ceram_2", "ceram_1"), ("ceram_1", "ceram_1"), ("nuit_1", "nuit_1"), ("plasma_1", "plasma_1")]
    cote = vide(MILIEU, 17)
    for k in range(2):                          # manchons de céramique, joints fins
        x = 64 + k * 128
        for dx in range(-11, 12):
            c = "ceram_1" if abs(dx) == 11 else "ceram_2" if dx == 10 else "ceram_4" if dx == -10 else "ceram_3"
            cote[4:12, x + dx] = rgba(c)
        cote[4, x - 10:x + 11] = rgba("ceram_4")
        cote[11, x - 10:x + 11] = rgba("ceram_2")
        cote[7:9, x - 4:x + 5] = rgba("plasma_3")
        cote[7, x - 4:x + 5] = rgba("plasma_4")
        for dx in (-50, 50):
            cote[1:6, x + dx] = rgba("ceram_1")
            cote[11:15, x + dx] = rgba("ceram_1")
    a = neuf_tranches(nuit(MILIEU, MILIEU, 12), poutre, cote, 17)
    # coin extérieur arrondi : on retire l'angle vif avant de poser le raccord
    n = a.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    a[np.minimum(x, n - 1 - x) + np.minimum(y, n - 1 - y) < 18] = 0
    return coins(a, coin_fenetre(COIN))


def couronne():
    """Au milieu du haut : une planète à anneau entre deux ailes solaires."""
    l, h = 116, 40
    a = vide(l, h)
    for s in (0, 1):
        def aile(d, k):
            pts = [(6, 13), (36, 13), (38, 27), (4, 27)]
            d.polygon([((l - x if s else x) * k, y * k) for x, y in pts], fill=255)
        m = forme(l, h, aile)
        b = relief(m, "ceram_4", "verre_2", "ceram_1")
        y, x = np.mgrid[0:h, 0:l]
        cell = m & (y > 14) & (y < 26)
        b[cell & ((x * 1.0 + y * .15).astype(int) % 6 == 0)] = rgba("verre_4")
        b[cell & (y == 20)] = rgba("ceram_2")
        poser(a, b, 0, 0)

        def bras(d, k):
            d.rectangle([(l - 46 if s else 36) * k, 18 * k, (l - 36 if s else 46) * k, 22 * k], fill=255)
        poser(a, relief(forme(l, h, bras), "ceram_4", "ceram_3", "ceram_1"), 0, 0)
    y, x = np.mgrid[0:h, 0:l]
    cx, cy = 57.5, 19.5
    r = np.hypot(x - cx, y - cy)
    e = np.hypot((x - cx) * .96 + (y - cy) * .28, ((y - cy) * .96 - (x - cx) * .28) * 3.4)      # l'anneau, penché
    lum = (-(x - cx) * .6 - (y - cy) * .8) / 15 + np.sin((y - cy) * .9 + (x - cx) * .25) * .12
    p = vide(l, h)
    for seuil, c in ((-9, "mars_2"), (-.42, "mars_3"), (0, "mars_4"), (.42, "mars_5")):
        p[(r < 15) & (lum > seuil)] = rgba(c)
    anneau = (e > 17.5) & (e < 24)
    devant = anneau & (((y - cy) * .96 - (x - cx) * .28) > 0)
    b = vide(l, h)
    b[anneau] = rgba("ceram_3")
    b[anneau & (e < 19)] = rgba("ceram_2")
    b[anneau & (e > 22.6)] = rgba("plasma_3")
    fond = b.copy()
    fond[devant] = 0
    poser(a, contourer(fond, "nuit_1"), 0, 0)
    poser(a, contourer(p, "nuit_1"), 0, 0)
    b[~devant] = 0
    poser(a, contourer(b, "nuit_1"), 0, 0)
    return contourer(a, "nuit_1")


def _dalle(n, rayon, tons):
    """Carré arrondi en anneaux concentriques : [(retrait, teinte)]."""
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    for k, c in tons:
        d.rounded_rectangle([k, k, n - 1 - k, n - 1 - k], radius=max(1, rayon - k), fill=rgba(c))
    return im, d


def bouton(presse):
    """Bouton : touche de verre sombre sertie de céramique ; enfoncée, son liseré s'allume."""
    n = 80
    im, d = _dalle(n, 12, [(0, "nuit_1"), (1, "ceram_3"), (3, "ceram_1"), (4, "nuit_1"), (5, "plasma_1" if presse else "acier_1")])
    d.arc([1, 1, 24, 24], 180, 270, fill=rgba("ceram_4"))
    d.line([(12, 1), (n - 14, 1)], fill=rgba("ceram_4"))
    d.line([(1, 12), (1, n - 14)], fill=rgba("ceram_4"))
    d.line([(14, n - 2), (n - 14, n - 2)], fill=rgba("ceram_2"))
    d.line([(n - 2, 14), (n - 2, n - 14)], fill=rgba("ceram_2"))
    d.rounded_rectangle([5, 5, n - 6, n - 6], radius=7, outline=rgba("plasma_3" if presse else "plasma_1"))
    if not presse:
        d.line([(12, 6), (n - 13, 6)], fill=rgba("acier_3"))
    return im


def bulle():
    im, d = _dalle(80, 9, [(0, "nuit_1"), (1, "ceram_3"), (2, "ceram_1"), (3, "nuit_1")])
    d.rounded_rectangle([5, 5, 74, 74], radius=5, outline=rgba("plasma_2"))
    return im


def frise():
    """Sous les titres : une orbite de lumière, une planète, sa lune, une étoile."""
    a = vide(64, 12)
    a[5], a[6] = rgba("plasma_3"), rgba("plasma_1")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    d.ellipse([11, 1, 20, 10], fill=rgba("nuit_1"))
    d.ellipse([12, 2, 19, 9], fill=rgba("mars_4"))
    d.ellipse([12, 2, 16, 6], fill=rgba("mars_5"))
    d.line([(9, 7), (22, 4)], fill=rgba("ceram_4"))
    d.ellipse([29, 3, 34, 8], fill=rgba("ceram_2"))
    d.ellipse([29, 3, 32, 6], fill=rgba("ceram_4"))
    d.ellipse([44, 2, 51, 9], fill=rgba("jardin_2"))
    d.ellipse([44, 2, 48, 6], fill=rgba("verre_4"))
    d.point([(48, 6), (49, 5), (47, 7), (49, 7)], fill=rgba("jardin_4"))
    for x, y in ((58, 5), (59, 5), (58, 6), (59, 6)):
        d.point([(x, y)], fill=rgba("plasma_4"))
    return np.asarray(im)


def cordon():
    a = vide(8, 16)
    for x, c in enumerate(("nuit_1", "ceram_4", "ceram_3", "plasma_2", "plasma_4", "plasma_2", "ceram_2", "nuit_1")):
        a[:, x] = rgba(c)
    a[4:8, 1:7] = rgba("ceram_3")
    a[4, 1:7], a[7, 1:7] = rgba("ceram_4"), rgba("ceram_1")
    return a


def case(choisie):
    n = 32
    im, d = _dalle(n, 7, [(0, "nuit_1"), (1, "ceram_3" if not choisie else "plasma_4"), (3, "ceram_1" if not choisie else "plasma_2"), (4, "plasma_1" if choisie else "acier_1")])
    d.line([(7, 1), (n - 8, 1)], fill=rgba("ceram_4"))
    return im


def medaillon():
    """Médaillon d'un savoir : sas de céramique, trait de lumière, trois feux de position."""
    y, x = np.mgrid[0:48, 0:48] - 23.5
    r, an = np.hypot(x, y), np.arctan2(y, x)
    a = vide(48, 48)
    m = (r < 23.8) & (r >= 17)
    a[m] = rgba("ceram_3")
    a[m & (x + y < -10)] = rgba("ceram_4")
    a[m & (x + y > 12)] = rgba("ceram_2")
    a[(r < 23.8) & (r >= 22.8)] = rgba("nuit_1")
    a[(r < 20.4) & (r >= 17)] = rgba("nuit_1")
    a[(r < 19.7) & (r >= 18)] = rgba("plasma_3")
    a[(r < 19.7) & (r >= 18) & (x + y < -14)] = rgba("plasma_4")
    for k in range(3):
        t = -math.pi / 2 + k * math.tau / 3
        d = np.hypot(x - math.cos(t) * 21.6, y - math.sin(t) * 21.6)
        a[(d < 3.6) & (r < 23.8)] = rgba("ceram_1")
        a[(d < 2.4) & (r < 23.8)] = rgba("plasma_4")
    return a


# ------------------------------------------------------------------ l'arbre : le ciel
def ciel():
    """La Voie lactée : nappes de nébuleuse aux tons nets, étoiles de toutes tailles."""
    y, x = np.mgrid[0:H, 0:L].astype(float)
    bande = np.exp(-(((y - H * .55) + (x - L / 2) * .22 + (bruit(L, H, 160, 3, 3, 3) - .5) * 190) / 150) ** 2)
    v = bruit(L, H, 110, 7, 3, 3) * .6 + bruit(L, H, 34, 8, 2, 2) * .4
    n = bande * .62 + v * .52 - .22
    a = vide(L, H)
    for seuil, c in ((-9, "nuit_1"), (.34, "acier_1"), (.52, "plasma_1"), (.66, "acier_2")):
        a[n > seuil] = rgba(c)
    r = np.random.default_rng(6)
    for _ in range(2600):
        px, py = int(r.integers(L)), int(r.integers(H))
        if r.random() < .25 + bande[py, px]:
            a[py, px] = rgba(("ceram_1", "plasma_3", "ceram_2", "ceram_4")[min(3, int(r.random() ** 1.6 * 4))])
    for _ in range(46):                         # étoiles à quatre branches
        px, py, c = int(r.integers(4, L - 4)), int(r.integers(4, H - 4)), ("ceram_3", "plasma_4", "lampe_2")[r.integers(3)]
        for k in range(1, int(r.integers(2, 4))):
            for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
                a[py + dy, px + dx] = rgba("plasma_2" if k > 1 else "plasma_3")
        a[py, px] = rgba(c)
    return a


def champ():
    """Le milieu du ciel, uni, cerné d'un trait de lumière aux angles arrondis."""
    n = 32 * 2 + TUILE
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y)
    q = 24
    d = np.where((cx < q) & (cy < q), q - np.hypot(q - cx, q - cy), np.minimum(cx, cy))
    d = np.round(d).astype(int)
    a = vide(n, n)
    a[:] = rgba("nuit_1")
    for k, c in ((0, "plasma_1"), (1, "plasma_3"), (2, "plasma_1"), (5, "acier_2")):
        a[d == k] = rgba(c)
    a[d < 0] = 0
    return a


def bord_hublot():
    """Bord du hublot : coque arrondie, gorge lumineuse, joint ; du lierre retombe de deux des manchons."""
    n, b = MARGE * 2 + TUILE, 26
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = np.minimum(x, n - 1 - x) - 3, np.minimum(y, n - 1 - y) - 3
    q = 52
    d = np.where((cx < q) & (cy < q), q - np.hypot(q - cx, q - cy), np.minimum(cx, cy))
    d = np.floor(d + .5).astype(int)
    haut = np.minimum(x, y) <= np.minimum(n - 1 - x, n - 1 - y)
    a = vide(n, n)
    profil = [("nuit_1",) * 2, ("ceram_4", "ceram_1"), ("ceram_4", "ceram_2"), ("ceram_4", "ceram_2")] + [("ceram_3", "ceram_3")] * 5 + [("ceram_2", "ceram_2")] * 2
    profil += [("ceram_1",) * 2, ("nuit_1",) * 2, ("plasma_2",) * 2, ("plasma_4",) * 2, ("plasma_3",) * 2, ("nuit_1",) * 2]
    profil += [("ceram_4", "ceram_3"), ("ceram_4", "ceram_3"), ("ceram_3", "ceram_3"), ("ceram_3", "ceram_2"), ("ceram_2", "ceram_1"), ("ceram_1", "ceram_1"), ("nuit_1",) * 2, ("nuit_1",) * 2, ("plasma_1",) * 2]
    for k, (c, s) in enumerate(profil):
        a[(d == k) & haut] = rgba(c)
        a[(d == k) & ~haut] = rgba(s)
    # joints de panneaux et manchons au rythme répété
    for k in range(-1, 3):
        p = MARGE + k * 96 + 48
        for lame in (p - 40, p + 40):
            for s in (slice(4, 14), slice(n - 14, n - 4)):
                if 60 < lame < n - 60:
                    a[s, lame] = rgba("ceram_1")
                    a[lame, s] = rgba("ceram_1")
        z = relief(forme(26, 14, lambda e, f: e.rounded_rectangle([0, 0, 26 * f - 1, 14 * f - 1], radius=4 * f, fill=255)), "ceram_4", "ceram_3", "ceram_1")
        z[6:8, 9:17] = rgba("plasma_3")
        z[6, 9:17] = rgba("plasma_4")
        z = contourer(np.pad(z, ((1, 1), (1, 1), (0, 0))), "nuit_1")
        for bas in (0, 1):
            v = n - 3 - 9 - 16 if bas else 3 + 9
            if 60 < p < n - 60:
                poser(a, z, p - 14, v)
                poser(a, np.transpose(z, (1, 0, 2)), v, p - 14)
    for i, (px, py, t) in enumerate(((30, 24, 15), (n - 31, 24, 15), (30, n - 27, 13), (n - 31, n - 27, 13))):      # jardinières aux angles
        a = feuillage(a, px, py, t, 30, 20 + i)
    masque = vide(n, n)
    masque[d >= 0] = rgba("brun_1")
    return masque, a


def sphere(d, k, x, y, r, tons, bandes=0.0, graine=1):
    """Astre ombré en tons nets, éclairé du haut à gauche ; « bandes » : nuages en rubans."""
    im = d._image
    a = np.asarray(im).copy()
    h, l = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:l] / k
    u, v = (xx - x) / r, (yy - y) / r
    m = u * u + v * v < 1
    g = bruit(l, h, int(r * k * .5), graine, 2, 2)
    z = np.sqrt(np.clip(1 - u * u - v * v, 0, 1))
    lum = -u * .5 - v * .55 + z * .62 + (g - .5) * (.5 if not bandes else .16) + bandes * np.sin(v * 11 + g * 3)
    i = np.clip(((lum + .25) / 1.2 * len(tons)).astype(int), 0, len(tons) - 1)
    t = np.array([rgba(n) for n in tons], np.uint8)[i]
    a[m] = t[m]
    im.paste(Image.fromarray(a), (0, 0))


def cratere(d, k, x, y, r):
    ellipse(d, k, "ceram_1", x - r, y - r * .8, x + r, y + r * .8)
    ellipse(d, k, "ceram_2", x - r * .7, y - r * .4, x + r * .9, y + r * .8)


def e_mars(p, d, k):
    sphere(d, k, 60, 60, 56, ["mars_1", "mars_2", "mars_3", "mars_4", "mars_4", "mars_5"], graine=3)
    p("ceram_4", (46, 7), (58, 4), (72, 7), (66, 11), (60, 9), (52, 12))
    for x, y, r in ((44, 62, 7), (74, 78, 5), (62, 40, 4)):
        ellipse(d, k, "mars_2", x - r, y - r * .8, x + r, y + r * .8)
        ellipse(d, k, "mars_3", x - r * .6, y - r * .2, x + r * .9, y + r * .8)
    trait(d, k, "mars_1", 2, (24, 58), (40, 52), (58, 56), (78, 50))


def e_geante(p, d, k):
    """Planète géante et son anneau."""
    def anneau(a0, a1):
        for q, c, ep in ((1.0, "ceram_1", 3), (.93, "ceram_3", 6), (.84, "plasma_3", 3), (.78, "ceram_2", 4)):
            d.arc([(80 - 76 * q) * k, (58 - 22 * q) * k, (80 + 76 * q) * k, (58 + 22 * q) * k], a0, a1, fill=rgba(c), width=int(ep * k * .7))
    anneau(180, 360)
    sphere(d, k, 80, 56, 40, ["plasma_1", "plasma_2", "verre_3", "plasma_3", "verre_4", "plasma_4"], .16, 5)
    anneau(0, 180)


def e_vaisseau(p, d, k):
    """Vaisseau-colonie : anneau habité où pousse un jardin, réservoirs, voile et tuyère."""
    d.rectangle([20 * k, 48 * k, 168 * k, 54 * k], fill=rgba("ceram_2"))
    d.rectangle([20 * k, 48 * k, 168 * k, 50 * k], fill=rgba("ceram_4"))
    p("plasma_4", (20, 46), (2, 40), (2, 62), (20, 56))
    p("plasma_3", (10, 43), (0, 34), (0, 68), (10, 59))
    p("ceram_1", (34, 42), (18, 36), (18, 66), (34, 60))
    p("ceram_3", (34, 42), (18, 36), (18, 46), (34, 48))
    for x in (40, 58):
        d.rounded_rectangle([x * k, 34 * k, (x + 15) * k, 68 * k], radius=6 * k, fill=rgba("ceram_2"))
        d.rounded_rectangle([x * k, 34 * k, (x + 7) * k, 68 * k], radius=3 * k, fill=rgba("ceram_4"))
    for y0, y1 in ((6, 46), (56, 96)):          # voiles
        p("verre_2", (80, y0), (92, y0), (92, y1), (80, y1))
        for y in range(y0 + 5, y1, 7):
            trait(d, k, "verre_4", 1, (80, y), (92, y))
    d.ellipse([102 * k, 4 * k, 142 * k, 98 * k], fill=rgba("ceram_1"))
    d.ellipse([99 * k, 4 * k, 138 * k, 98 * k], fill=rgba("ceram_4"))
    d.ellipse([105 * k, 13 * k, 132 * k, 89 * k], fill=rgba("jardin_2"))
    d.ellipse([108 * k, 18 * k, 129 * k, 84 * k], fill=rgba("verre_5"))
    for i in range(15):
        t = i / 15 * math.tau
        ellipse(d, k, "jardin_3" if i % 2 else "jardin_4", 118.5 + math.cos(t) * 11 - 2.6, 51 + math.sin(t) * 34 - 3, 118.5 + math.cos(t) * 11 + 2.6, 51 + math.sin(t) * 34 + 3)
    d.rectangle([99 * k, 48 * k, 140 * k, 54 * k], fill=rgba("ceram_3"))
    d.rounded_rectangle([148 * k, 40 * k, 180 * k, 62 * k], radius=10 * k, fill=rgba("ceram_3"))
    d.rounded_rectangle([148 * k, 40 * k, 178 * k, 50 * k], radius=6 * k, fill=rgba("ceram_4"))
    for x in (156, 164, 172):
        ellipse(d, k, "verre_3", x - 2, 48, x + 2, 52)


def e_lune(p, d, k):
    sphere(d, k, 38, 38, 35, ["acier_2", "ceram_1", "ceram_2", "ceram_3", "ceram_3", "ceram_4"], graine=9)
    for x, y, r in ((28, 30, 7), (50, 44, 5), (34, 54, 4), (46, 22, 3), (20, 46, 3)):
        cratere(d, k, x, y, r)


def e_station(p, d, k):
    """Station en orbite : modules, panneaux solaires, antenne."""
    for x in (2, 68):
        for y in (8, 36):
            d.rectangle([x * k, y * k, (x + 30) * k, (y + 14) * k], fill=rgba("verre_2"))
            for i in range(1, 5):
                trait(d, k, "verre_4", 1, (x + i * 6, y), (x + i * 6, y + 14))
            trait(d, k, "ceram_3", 1.4, (x, y), (x + 30, y))
    d.rectangle([32 * k, 27 * k, 68 * k, 31 * k], fill=rgba("ceram_2"))
    trait(d, k, "ceram_2", 2, (17, 14), (17, 44))
    trait(d, k, "ceram_2", 2, (83, 14), (83, 44))
    trait(d, k, "ceram_3", 2, (17, 29), (83, 29))
    d.rounded_rectangle([36 * k, 20 * k, 64 * k, 38 * k], radius=6 * k, fill=rgba("ceram_3"))
    d.rounded_rectangle([36 * k, 20 * k, 62 * k, 27 * k], radius=4 * k, fill=rgba("ceram_4"))
    d.rounded_rectangle([44 * k, 6 * k, 56 * k, 54 * k], radius=5 * k, fill=rgba("ceram_2"))
    d.rounded_rectangle([44 * k, 6 * k, 50 * k, 54 * k], radius=4 * k, fill=rgba("ceram_4"))
    for y in (14, 44):
        ellipse(d, k, "lampe_2", 48, y - 2, 52, y + 2)


# ------------------------------------------------------------------ autour du hublot
def mur():
    """La coque vue de l'intérieur : grands panneaux clairs de largeurs inégales, plantes grimpantes, bas éclairage."""
    l, h = 512, 256
    r = np.random.default_rng(2)
    v = bruit_boucle(l, h, 128, 3)
    y, x = np.mgrid[0:h, 0:l]
    lisse = np.sin(x / l * math.tau * 2 + v * 2.2 + np.sin(y / h * math.tau) * .4)      # la cloison se bombe entre ses joints
    a = vide(l, h)
    a[:] = rgba("acier_2")
    a[lisse > .55] = rgba("acier_3")
    a[(r.random((h, l)) > .994)] = rgba("acier_1")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for x in (0, 118, 210, 372, 446):           # joints verticaux courbes, jamais au même pas
        pts = [(x + math.sin(y / h * math.tau) * 7, y) for y in range(-4, h + 5, 4)]
        for ox in (-l, 0, l):
            d.line([(p + ox, q) for p, q in pts], fill=rgba("nuit_1"), width=2)
            d.line([(p + ox + 2, q) for p, q in pts], fill=rgba("ceram_1"))
    a = np.asarray(im).copy()
    for x, y0, long in ((60, 0, 90), (300, 40, 130), (420, 120, 100), (180, 150, 80)):      # lianes
        px = float(x)
        for i in range(long):
            px += math.sin(i * .11 + x) * .5
            y = (y0 + i) % h
            a[y, int(px) % l] = rgba("jardin_1")
            if i % 5 == 0:
                s = 1 if (i // 5) % 2 else -1
                for j in range(1, 6):
                    for e in range(-(3 - abs(j - 3)), 4 - abs(j - 3)):
                        a[(y + e + j // 2) % h, (int(px) + s * j) % l] = rgba(("jardin_2", "jardin_3", "jardin_2")[int(r.integers(3))] if e > -1 else "jardin_3")
    return a


def cadre_ecran():
    n = 24 * 2 + 96
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y)
    q = 18
    d = np.where((cx < q) & (cy < q), q - np.hypot(q - cx, q - cy), np.minimum(cx, cy))
    d = np.floor(d + .5).astype(int)
    haut = np.minimum(x, y) <= np.minimum(n - 1 - x, n - 1 - y)
    a = vide(n, n)
    a[d < 0] = rgba("nuit_1")                   # l'angle de l'écran reste plein
    for k, (c, s) in enumerate((("nuit_1",) * 2, ("ceram_4", "ceram_2"), ("ceram_3", "ceram_2"), ("ceram_3", "ceram_3"), ("ceram_2", "ceram_3"), ("nuit_1",) * 2,
                                ("plasma_2",) * 2, ("plasma_4",) * 2, ("plasma_2",) * 2, ("nuit_1",) * 2)):
        a[(d == k) & haut] = rgba(c)
        a[(d == k) & ~haut] = rgba(s)
    for px, py, g in ((9, 9, 1), (n - 10, 9, 2), (9, n - 10, 3), (n - 10, n - 10, 4)):
        a = feuillage(a, px, py, 10, 22, g)
    return a


# ------------------------------------------------------------------ les petites pièces
def rebut(t):
    """Bac de recyclage : céramique, feux verts, rognures de module et une feuille."""
    t.ellipse(14, 25, 10, 2.4, "acier_1")
    t.poly([(5, 11), (23, 11), (21, 26), (7, 26)], "ceram_3")
    t.poly([(17, 11), (23, 11), (21, 26), (17, 26)], "ceram_2")
    t.ligne((6, 12), (8, 24), "ceram_4")
    t.rect(8, 17, 18, 18, "jardin_4")
    t.ellipse(14, 11, 9, 2.6, "acier_1")
    t.poly([(8, 10), (12, 5), (15, 9)], "ceram_4")
    t.poly([(13, 10), (18, 4), (21, 9)], "acier_4")
    t.ellipse(11, 9, 2.4, 1.8, "jardin_3")
    t.rect(16, 8, 18, 9, "plasma_3")


def mur_niche(t, rng):
    """Sas du vaisseau : cloison courbe de céramique, hublot sur l'espace, jardinières, sol souple."""
    import assets_tenue as T
    l, h, sol = T.L, T.H, T.SOL
    t.rect(0, 0, l - 1, sol, "ceram_2")
    t.rect(0, 0, l - 1, 26, "ceram_3")
    cx = l // 2
    t.ellipse(cx, 92, 62, 74, "ceram_1")
    t.ellipse(cx, 92, 60, 72, "ceram_4")
    t.ellipse(cx, 92, 56, 68, "ceram_3")
    t.ellipse(cx, 92, 53, 65, "nuit_1")
    t.ellipse(cx, 92, 52, 64, "plasma_3")
    t.ellipse(cx, 92, 50, 62, "nuit_1")
    for _ in range(90):
        a, r = rng.uniform(0, math.tau), rng.random() ** .5
        t.px(int(cx + math.cos(a) * r * 48), int(92 + math.sin(a) * r * 60), rng.choice(["ceram_1", "ceram_2", "plasma_3", "ceram_4"]))
    t.ellipse(cx - 22, 62, 14, 14, "mars_2")
    t.ellipse(cx - 23, 61, 12, 12, "mars_3")
    t.ellipse(cx - 25, 59, 9, 9, "mars_4")
    for y in (12, 14):
        t.rect(0, y, l - 1, y, "plasma_4" if y == 12 else "ceram_1")
    for x0, x1 in ((4, 40), (l - 41, l - 5)):                            # jardinières
        for i in range(34):
            x, y = rng.uniform(x0 + 3, x1 - 3), sol - 22
            q, a = rng.uniform(10, 30), rng.uniform(-2.5, -.6)
            c = rng.choice(["jardin_1", "jardin_2", "jardin_2", "jardin_3", "jardin_4"])
            X, Y = x + math.cos(a) * q * .7, y + math.sin(a) * q
            t.poly([(x - 1.5, y), ((x + X) / 2 - 3, (y + Y) / 2), (X, Y), ((x + X) / 2 + 3, (y + Y) / 2), (x + 1.5, y)], c)
        t.rect(x0, sol - 24, x1, sol - 1, "ceram_3")
        t.rect(x0, sol - 24, x1, sol - 23, "ceram_4")
        t.rect(x1 - 3, sol - 22, x1, sol - 1, "ceram_1")
        t.rect(x0 + 6, sol - 12, x1 - 8, sol - 12, "plasma_3")
    t.rect(0, sol, l - 1, h - 1, "acier_3")
    t.rect(0, sol, l - 1, sol, "nuit_1")
    for _ in range(160):
        x, y = rng.randint(0, l - 4), rng.randint(sol + 2, h - 2)
        t.rect(x, y, x + rng.randint(0, 3), y, rng.choice(["acier_2", "acier_4"]))
    t.ellipse(cx, sol + 17, 58, 9, "ceram_1")
    t.ellipse(cx, sol + 16, 57, 8, "ceram_3")
    t.ellipse(cx, sol + 16, 52, 6.5, "acier_4")


def main():
    masque, bord = bord_hublot()
    for nom, a in {
        "plan": ciel(), "masque": masque, "bord": bord, "champ": champ(), "mur": mur(), "cadre": cadre_ecran(),
        **{nom: voiler(image(l, h, dessin), "nuit_1", .34) for nom, l, h, dessin in (
            ("mars", 120, 120, e_mars), ("geante", 160, 100, e_geante), ("vaisseau", 184, 102, e_vaisseau),
            ("lune", 76, 76, e_lune), ("station", 100, 60, e_station))},
    }.items():
        A.ecrire(a, ARBRE + nom + ".png")
    for nom, a in {
        "fenetre": fenetre(), "couronne": couronne(), "bouton": bouton(False), "bouton_presse": bouton(True), "bulle": bulle(),
        "frise": frise(), "cordon": cordon(), "case": case(False), "case_choisie": case(True), "medaillon": medaillon(),
    }.items():
        A.ecrire(a, FENETRE + nom + ".png")
    annexes("futur", (["ceram_1", "ceram_2", "ceram_3"], "nuit_1", "plasma_3", "rivet"), ("ceram_4", "ceram_1"), ("acier_1", "acier_1"), rebut, mur_niche,
            ("nuit_1", "ceram_3", "ceram_4"), dict(fond="neige_1", grain="neige_2", ourlet="ceram_3", bord="ceram_1", point="plasma_3"),
            ("nuit_1", "ceram_2", "ceram_4", "neige_1", "neige_2", "ceram_3", "plasma_3"))
    declarer(A.ECRITS)
    print(len(A.ECRITS), "images")


if __name__ == "__main__":
    main()
