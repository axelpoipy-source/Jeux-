#!/usr/bin/env python3
"""Atelier de fabrication : la peau tendue sur le sol en terre, et les ressources dessinées en
grand, en pixels fins, telles qu'on les pose dessus (plusieurs aspects par ressource : deux
silex ou deux cailloux ne se ressemblent jamais tout à fait).

Chaque objet est une ou plusieurs formes pleines peintes dans une rampe de la palette de l'âge,
avec un modelé en volume (bord tourné vers la lumière en haut à gauche plus clair, bord opposé
plus sombre), un grain propre à la matière, un contour très sombre et l'ombre portée sur la peau.
Les tirages servent seulement à varier les formes et sont fixés par une graine : l'image produite
est toujours la même.

Usage : python3 outils/atelier_art.py   (depuis la racine du projet)
Écrit assets/ui/atelier_terre.png (motif répétable), assets/ui/atelier_peau.png (9 tranches), assets/props/atelier/*.png et le champ « au_sol » de chaque
ressource dans data/ressources/*.json.
"""
import glob
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAL = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json")))["couleurs"]
K = 4                          # échelle des ressources : les dessins sont décrits sur une grille de 40,
                               # peints sur une toile K fois plus grande (plus gros et plus détaillés)
COTE = 40 * K                  # toile d'un objet, en pixels fins (80 unités d'interface)
OMBRE_PEAU = "peau_3"          # ombre portée d'un objet sur la peau (peau éclairée : peau_4/peau_5)


def rgb(nom):
    h = PAL[nom]
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


# ------------------------------------------------------------------ toile et formes
class Toile:
    def __init__(self, w=None, h=None, k=None):
        k = k or K                     # K est lu à l'appel : main() le change pour la version réduite
        self.w, self.h, self.k = w or 40 * k, h or 40 * k, k
        self.a = np.zeros((self.h, self.w, 4), np.uint8)
        self.plein = np.zeros((self.h, self.w), bool)    # tout ce qui est posé (pour le contour et l'ombre)

    def peindre(self, masque, nom):
        self.a[masque] = rgb(nom)
        self.plein |= masque

    def image(self):
        return Image.fromarray(self.a, "RGBA")


def vide(t):
    return np.zeros((t.h, t.w), bool)


def coords(t):
    """Coordonnées (y, x) de chaque pixel, dans l'unité de description des dessins."""
    y, x = np.mgrid[0:t.h, 0:t.w]
    return y / t.k, x / t.k


def _dessin(t, f):
    im = Image.new("L", (t.w, t.h), 0)
    f(ImageDraw.Draw(im))
    return np.array(im) > 0


def ellipse(t, cx, cy, rx, ry):
    k = t.k
    return _dessin(t, lambda d: d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=255))


def poly(t, pts):
    return _dessin(t, lambda d: d.polygon([(p[0] * t.k, p[1] * t.k) for p in pts], fill=255))


def trait(t, pts, ep):
    k = t.k
    if ep <= 1:
        k_ep = max(1, int(k * 0.75))      # les traits fins restent fins : c'est là qu'est le détail
    else:
        k_ep = ep * k

    def f(d):
        d.line([(p[0] * k, p[1] * k) for p in pts], fill=255, width=int(k_ep), joint="curve")
        if k_ep > 1:
            for p in pts:
                d.ellipse([p[0] * k - k_ep / 2, p[1] * k - k_ep / 2, p[0] * k + k_ep / 2, p[1] * k + k_ep / 2], fill=255)
    return _dessin(t, f)


def galet(t, rng, cx, cy, rx, ry, rugosite=0.18, n=11, angle=0.0):
    """Contour irrégulier d'un caillou : rayon tiré par sommet puis lissé."""
    r = 1 + rng.uniform(-rugosite, rugosite, n)
    r = (r + np.roll(r, 1) + np.roll(r, -1)) / 3
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        x, y = math.cos(a) * rx * r[i], math.sin(a) * ry * r[i]
        ca, sa = math.cos(angle), math.sin(angle)
        pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    return poly(t, pts)


def decale(m, dx, dy):
    r = np.zeros_like(m)
    h, w = m.shape
    xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
    ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
    r[yd, xd] = m[ys, xs]
    return r


def hache(h, w, graine):
    y, x = np.mgrid[0:h, 0:w]
    v = (x * 374761393 + y * 668265263 + graine * 2147483647) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v & 0xFFFF) / 65535.0


def modele(t, m, rampe, graine=0, grain=0.12, base=None):
    """Peint m en volume : clair vers le haut-gauche, sombre vers le bas-droite, grain de matière."""
    n = len(rampe)
    base = n // 2 if base is None else base
    niv = np.full(m.shape, float(base))
    for k in range(1, 1 + 2 * t.k):
        niv += (m & ~decale(m, k, k)) * 0.8 / t.k    # bord tourné vers la lumière
    for k in range(1, 1 + 3 * t.k):
        niv -= (m & ~decale(m, -k, -k)) * 0.7 / t.k  # bord dans l'ombre
    niv += (m & ~decale(m, 1, 1)) * 0.6              # liseré de lumière d'un pixel
    ys = np.where(m.any(1))[0]
    if len(ys):
        y = np.mgrid[0:t.h, 0:t.w][0]
        niv -= (y - ys.min()) / max(1, ys.max() - ys.min()) * 0.8 - 0.4
    hs = hache(t.h, t.w, graine)
    niv += np.where(hs < grain, 1, 0) - np.where(hs > 1 - grain, 1, 0)
    niv = np.clip(np.round(niv), 0, n - 1).astype(int)
    for i, nom in enumerate(rampe):
        t.peindre(m & (niv == i), nom)


def finir(t, contour="nuit_1", ombre=True):
    """Contour extérieur d'un pixel et ombre portée sur la peau (vers le bas-droite)."""
    p = t.plein.copy()
    if ombre:
        o = vide(t)
        for d in range(1, 3 * t.k + 1):
            o |= decale(p, max(1, d - 1), d)
        o &= ~p
        o &= ~(decale(p, -1, 0) | decale(p, 0, -1) | decale(p, 1, 0) | decale(p, 0, 1))
        t.a[o] = rgb(OMBRE_PEAU)
    bord = (decale(p, 1, 0) | decale(p, -1, 0) | decale(p, 0, 1) | decale(p, 0, -1)) & ~p
    t.a[bord] = rgb(contour)
    return t


# ------------------------------------------------------------------ rampes
PIERRE = ["roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2", "gris_5"]
SILEX = ["nuit_1", "gris_1", "nuit_2", "gris_2", "ciel_1", "ciel_2"]
CORTEX = ["sable_1", "terre_4", "sable_2", "sable_3", "ciel_4"]
OCRE = ["roux_2", "roux_3", "roux_4", "roux_5", "sable_2"]
BOIS = ["brun_2", "terre_1", "terre_2", "terre_3"]
AUBIER = ["sable_1", "sable_2", "sable_3"]
OS = ["sable_1", "terre_4", "sable_2", "sable_3", "ciel_4"]
FOURRURE = ["roux_1", "roux_2", "roux_3", "roux_4", "roux_5"]
CUIR = ["peau_1", "peau_2", "peau_3", "peau_4", "peau_5"]
VIANDE = ["peau_1", "fruit_1", "fruit_2", "peau_5"]
CUIT = ["roux_1", "roux_2", "roux_3", "roux_4"]
ARGILE = ["terre_1", "terre_2", "terre_3", "terre_4", "sable_2"]
VERT = ["aiguille_1", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
MALACHITE = ["aiguille_1", "aiguille_2", "lointain_3", "lointain_4", "vegetation_4"]
POISSON = ["nuit_2", "ciel_1", "lointain_1", "eau_2", "lointain_2", "neige_ombre"]
COQUILLE = ["terre_4", "sable_2", "sable_3", "ciel_4", "ciel_3"]


# ------------------------------------------------------------------ ressources
def pierre(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 21, rng.uniform(11, 15), rng.uniform(8, 11), 0.2, angle=rng.uniform(-.5, .5))
    modele(t, m, PIERRE, g, 0.16)
    # veines et éclats de lumière sur la surface
    for _ in range(rng.randint(1, 3)):
        x0, y0 = rng.uniform(12, 26), rng.uniform(16, 24)
        v = trait(t, [(x0, y0), (x0 + rng.uniform(-6, 6), y0 + rng.uniform(2, 6))], 1) & m
        t.peindre(v & ~decale(~m, 0, 0), "gris_3")
    return finir(t)


def silex(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 21, rng.uniform(10, 14), rng.uniform(8, 11), 0.28, 9, rng.uniform(-.6, .6))
    modele(t, m, CORTEX, g, 0.2)           # cortex crayeux
    # cassure : le cœur vitreux sombre apparaît sur une face
    c = galet(t, rng, 20 + rng.uniform(-3, 3), 20 + rng.uniform(-2, 2), rng.uniform(5, 9), rng.uniform(4, 7), 0.3, 7) & m
    c &= decale(m, 1, 1) & decale(m, -1, -1)
    modele(t, c, SILEX, g + 1, 0.1)
    reflet = c & ~decale(c, 2, 1)
    t.peindre(reflet & (hache(t.h, t.w, g) < 0.5), "ciel_2")
    return finir(t)


def eclat(g):
    t, rng = Toile(), np.random.RandomState(g)
    a = rng.uniform(0, math.pi)
    l, e = rng.uniform(15, 18), rng.uniform(7, 10)
    pts = [(20 + math.cos(a) * l, 20 + math.sin(a) * l * .6),
           (20 + math.cos(a + 2.2) * e, 21 + math.sin(a + 2.2) * e),
           (20 - math.cos(a) * l * .7, 20 - math.sin(a) * l * .5),
           (20 + math.cos(a - 2.0) * e, 21 + math.sin(a - 2.0) * e)]
    m = poly(t, pts)
    modele(t, m, SILEX, g, 0.08, base=3)
    # tranchant translucide et ondes de percussion
    t.peindre(m & ~decale(m, 1, 1), "ciel_2")
    for k in range(2, 7, 2):
        o = m & ~decale(m, k, 0) & decale(m, k - 1, 0)
        t.peindre(o & (hache(t.h, t.w, g + k) < .6), "gris_2")
    return finir(t)


def percuteur(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = ellipse(t, 20, 21, 13, 9) & galet(t, rng, 20, 21, 14, 10, 0.08, 13)
    modele(t, m, PIERRE, g, 0.1)
    # piquetage aux deux bouts, là où il a frappé
    for cx in (9, 31):
        p = ellipse(t, cx, 21, 3, 4) & m
        t.peindre(p & (hache(t.h, t.w, g + cx) < .5), "gris_3")
        t.peindre(p & (hache(t.h, t.w, g + cx) > .8), "gris_5")
    return finir(t)


def ocre(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 22, rng.uniform(9, 12), rng.uniform(7, 9), 0.3, 8)
    modele(t, m, OCRE, g, 0.22)
    t.peindre(m & (hache(t.h, t.w, g + 9) > .93), "fruit_1")   # poudre plus rouge
    return finir(t)


def gravats_ocre(g):
    t, rng = Toile(), np.random.RandomState(g)
    for i in range(6):
        m = galet(t, rng, rng.uniform(10, 30), rng.uniform(14, 28), rng.uniform(3, 5), rng.uniform(2, 4), .35, 6)
        modele(t, m, OCRE if i % 2 else PIERRE, g + i, .2)
    return finir(t)


def malachite(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 21, rng.uniform(10, 13), rng.uniform(8, 10), .25, 9)
    modele(t, m, MALACHITE, g, .1)
    gy, gx = coords(t)
    y = gy + gx * .4
    t.peindre(m & (((y * 2).astype(int) // 3) % 2 == 0) & decale(m, 1, 1), "aiguille_2")   # bandes concentriques
    return finir(t)


def argile(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 23, rng.uniform(11, 14), rng.uniform(7, 9), .12, 12)
    modele(t, m, ARGILE, g, .06)
    t.peindre(m & ~decale(m, 2, 3) & decale(m, 1, 1), "sable_3")      # lustre humide
    for _ in range(3):                                                 # empreintes de doigts
        x = rng.uniform(13, 27)
        t.peindre(trait(t, [(x, 19), (x + 3, 21)], 1) & m, "terre_2")
    return finir(t)


def bois(g):
    t, rng = Toile(), np.random.RandomState(g)
    a = rng.uniform(-.5, .5)
    l = rng.uniform(14, 17)
    e = rng.uniform(4, 6)
    p0 = (20 - math.cos(a) * l, 21 - math.sin(a) * l)
    p1 = (20 + math.cos(a) * l, 21 + math.sin(a) * l)
    m = trait(t, [p0, p1], e * 2)
    if rng.rand() < .7:                                      # moignon de branche
        f = rng.uniform(.2, .7)
        b0 = (p0[0] + (p1[0] - p0[0]) * f, p0[1] + (p1[1] - p0[1]) * f)
        m |= trait(t, [b0, (b0[0] + rng.uniform(-4, 4), b0[1] - rng.uniform(5, 8))], 3)
    modele(t, m, BOIS, g, .1)
    # écorce : stries le long du bois
    y, x = coords(t)
    u = -(x - 20) * math.sin(a) + (y - 21) * math.cos(a)
    t.peindre(m & (np.abs((u * 1.3 * t.k).astype(int)) % 3 == 0) & (hache(t.h, t.w, g) < .55) & decale(m, 1, 1), "brun_2")
    # bout scié : cernes clairs
    bout = ellipse(t, p1[0], p1[1], e * .7, e) & m
    modele(t, bout, AUBIER, g + 3, .05)
    t.peindre(ellipse(t, p1[0], p1[1], e * .35, e * .5) & bout & ~ellipse(t, p1[0], p1[1], e * .2, e * .3), "sable_1")
    return finir(t)


def os_(g):
    t, rng = Toile(), np.random.RandomState(g)
    a = rng.uniform(-.6, .6)
    l = rng.uniform(10, 13)
    c, s = math.cos(a), math.sin(a)
    m = trait(t, [(20 - c * l, 21 - s * l), (20 + c * l, 21 + s * l)], 5)
    for sens in (-1, 1):                                   # épiphyses en double bosse
        bx, by = 20 + sens * c * (l + 1), 21 + sens * s * (l + 1)
        for d in (-1, 1):
            m |= ellipse(t, bx - s * d * 3, by + c * d * 3, 4, 4)
    modele(t, m, OS, g, .08)
    return finir(t)


def andouiller(g):
    t, rng = Toile(), np.random.RandomState(g)
    base = (8, 32)
    pts = [base, (16, 24), (24, 16), (33, 7)]
    m = trait(t, pts, 4)
    for f in (1, 2):
        x, y = pts[f]
        m |= trait(t, [(x, y), (x + rng.uniform(2, 6), y + rng.uniform(-10, -6))], 3)
    m |= ellipse(t, base[0], base[1], 4, 4)                # meule
    modele(t, m, OS, g, .15, base=2)
    t.peindre(m & (hache(t.h, t.w, g) < .12), "terre_3")    # perlures
    return finir(t)


def peau(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 21, 16, 12, .22, 14, rng.uniform(-.3, .3))
    modele(t, m, FOURRURE, g, .1)
    # mèches de poil en petits traits obliques
    h = hache(t.h, t.w, g)
    mec = m & (h < .22) & decale(m, 0, 2)
    t.peindre(mec, "roux_5")
    t.peindre(decale(mec, 1, 1) & m, "roux_2")
    return finir(t)


def cuir(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = poly(t, [(5, 14), (30, 9), (35, 26), (9, 31)])
    m |= galet(t, rng, 20, 20, 15, 11, .1, 12)
    modele(t, m, CUIR, g, .05)
    # pli : un rabat plus clair et sa ligne d'ombre
    pli = poly(t, [(22, 10), (34, 12), (35, 25), (27, 20)]) & m
    modele(t, pli, CUIR, g + 1, .04, base=3)
    t.peindre(trait(t, [(22, 10), (27, 20), (35, 25)], 1) & m, "peau_2")
    return finir(t)


def viande(g, cuite=False):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 22, rng.uniform(12, 15), rng.uniform(8, 10), .18, 10, rng.uniform(-.4, .4))
    modele(t, m, CUIT if cuite else VIANDE, g, .1)
    if cuite:
        for k in range(3):                                  # marques de braise
            x = 13 + k * 6
            t.peindre(trait(t, [(x, 16), (x + 5, 27)], 1) & m, "brun_2")
    else:
        t.peindre(m & ~decale(m, 0, -2) & decale(m, 0, 1), "sable_3")     # gras sur le bord
        t.peindre(m & (hache(t.h, t.w, g) < .06), "peau_5")              # persillé
    m2 = trait(t, [(30, 18), (37, 13)], 3)                  # bout d'os qui dépasse
    modele(t, m2 & ~m, OS, g, .05)
    return finir(t)


def baies(g):
    t, rng = Toile(), np.random.RandomState(g)
    f = poly(t, [(20, 10), (32, 8), (26, 15)])
    modele(t, f, VERT, g, .05)
    t.peindre(trait(t, [(20, 10), (32, 8)], 1), "vegetation_1")
    for i in range(rng.randint(6, 9)):
        cx, cy = rng.uniform(11, 29), rng.uniform(17, 30)
        b = ellipse(t, cx, cy, 3, 3)
        modele(t, b, ["peau_1", "fruit_1", "fruit_2"], g + i, 0)
        t.peindre(ellipse(t, cx - 1, cy - 1, .6, .6), "ciel_3")
    return finir(t)


def fruits(g):
    t, rng = Toile(), np.random.RandomState(g)
    for i, (cx, cy) in enumerate(((14, 24), (26, 23), (20, 16))[: rng.randint(2, 4)]):
        p = ellipse(t, cx, cy, 6, 5.5)
        modele(t, p, ["fruit_1", "fruit_2", "vegetation_4", "vegetation_5"] if (g + i) % 2 else ["vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"], g + i, .05)
        t.peindre(trait(t, [(cx, cy - 5), (cx + 1, cy - 8)], 1), "terre_1")
    return finir(t)


def noix(g):
    t, rng = Toile(), np.random.RandomState(g)
    for i in range(rng.randint(3, 6)):
        cx, cy = rng.uniform(12, 28), rng.uniform(15, 28)
        n = ellipse(t, cx, cy, 4, 3.5)
        modele(t, n, ["terre_1", "terre_2", "roux_3", "roux_4"], g + i, .1)
        t.peindre(ellipse(t, cx + 1, cy + 1.5, 2.5, 1.2) & n, "sable_1")   # cupule claire
    return finir(t)


def champignons(g):
    t, rng = Toile(), np.random.RandomState(g)
    for i, (cx, cy) in enumerate(((15, 23), (26, 25))):
        pied = trait(t, [(cx, cy), (cx + 1, cy + 7)], 3)
        modele(t, pied, OS, g + i, .02)
        ch = ellipse(t, cx, cy, 7, 4) & ~ellipse(t, cx, cy + 4, 8, 2)
        modele(t, ch, ["roux_2", "roux_3", "roux_4", "roux_5"], g + i, .08)
    return finir(t)


def coquillages(g):
    t, rng = Toile(), np.random.RandomState(g)
    places = [(14, 20), (27, 19), (20, 29)]
    for i in range(rng.randint(2, 4)):
        cx, cy = places[i][0] + rng.uniform(-2, 2), places[i][1] + rng.uniform(-2, 2)
        y, x = coords(t)
        ang = np.arctan2(y - (cy + 5), x - cx)
        dist = np.hypot(x - cx, (y - (cy + 5)) * 1.1)
        eventail = (dist < 8) & (ang < -0.35) & (ang > -2.8)                 # coquille en éventail
        oreilles = (np.abs(x - cx) < 4) & (y >= cy + 3) & (y <= cy + 6)
        c = eventail | oreilles
        c &= ~t.plein
        modele(t, c, COQUILLE, g + i, .02)
        cotes = c & ((np.round(ang * 7).astype(int) % 2) == 0) & (dist > 2)
        t.peindre(cotes, "sable_1")
        t.peindre(decale(cotes, -1, 0) & c & ~cotes, "ciel_4")
        bord = (decale(c, 1, 0) | decale(c, -1, 0) | decale(c, 0, 1) | decale(c, 0, -1)) & ~c & t.plein
        t.a[bord] = rgb("terre_4")
    return finir(t)


def poisson(g, grille=False):
    t, rng = Toile(), np.random.RandomState(g)
    corps = ellipse(t, 18, 21, 12, 5.5)
    queue = poly(t, [(29, 21), (37, 15), (35, 21), (37, 27)])
    m = corps | queue
    modele(t, m, CUIT if grille else POISSON, g, .06)
    if grille:
        for k in range(4):
            t.peindre(trait(t, [(10 + k * 5, 17), (13 + k * 5, 25)], 1) & corps, "brun_2")
    else:
        y, x = coords(t)
        t.peindre(corps & ((np.round(x * 2) + np.round(y * 2)) % 4 == 0) & (y < 21) & decale(corps, 0, 2), "lointain_1")   # écailles
        t.peindre(trait(t, [(8, 21), (26, 21)], 1) & corps, "neige_ombre")                    # ligne latérale
    t.peindre(ellipse(t, 11, 19, 1.5, 1.5), "ciel_4")
    t.peindre(ellipse(t, 11, 19, .6, .6), "nuit_1")
    return finir(t)


# ------------------------------------------------------------------ artisanat (20 recettes, 17/12)
HERBE = ["vegetation_1", "vegetation_2", "sable_1", "sable_2", "sable_3"]
JONC = ["aiguille_1", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
ECORCE = ["gris_3", "gris_4", "ciel_3", "ciel_4"]
GRAISSE = ["terre_4", "sable_2", "sable_3", "ciel_4"]
SABLE = ["terre_4", "sable_1", "sable_2", "sable_3"]
POIX = ["nuit_1", "nuit_2", "gris_1", "gris_2"]
CORDE = ["terre_3", "terre_4", "sable_2", "sable_3"]
PIERRE_POLIE = ["lointain_1", "lointain_2", "lointain_3", "lointain_4", "ciel_4"]
FLAMME = ["feu_1", "feu_2", "feu_3"]


def _brins(t, rng, n, x0, x1, y0, y1, ep, rampe, g, courbe=3.0):
    m = vide(t)
    for i in range(n):
        xa = x0 + (x1 - x0) * rng.rand()
        xb = xa + rng.uniform(-courbe, courbe)
        mid = ((xa + xb) / 2 + rng.uniform(-2, 2), (y0 + y1) / 2)
        m |= trait(t, [(xa, y0), mid, (xb, y1)], ep)
    modele(t, m, rampe, g, .1)
    return m


def feuilles(g):
    t, rng = Toile(), np.random.RandomState(g)
    rampes = [VERT, ["vegetation_1", "vegetation_2", "vegetation_3"], ["roux_2", "roux_3", "roux_4"], ["terre_2", "roux_3", "sable_2"]]
    for i in range(7):
        cx, cy = 20 + rng.uniform(-9, 9), 21 + rng.uniform(-6, 6)
        a = rng.uniform(0, math.pi)
        l, e = rng.uniform(6, 8), rng.uniform(2.6, 3.4)
        c, s_ = math.cos(a), math.sin(a)
        f = poly(t, [(cx - c * l, cy - s_ * l), (cx - s_ * e, cy + c * e), (cx + c * l, cy + s_ * l), (cx + s_ * e, cy - c * e)])
        f |= ellipse(t, cx, cy, e, e)
        f &= ~t.plein
        modele(t, f, rampes[(i + g) % len(rampes)], g + i, .04)
        t.peindre(trait(t, [(cx - c * l * .8, cy - s_ * l * .8), (cx + c * l * .8, cy + s_ * l * .8)], 1) & f, "vegetation_1")
    return finir(t)


def herbes(g):
    t, rng = Toile(), np.random.RandomState(g)
    a = rng.uniform(-.4, .4)
    m = vide(t)
    for i in range(14):
        d = rng.uniform(-6, 6)
        l = rng.uniform(13, 17)
        c, s_ = math.cos(a), math.sin(a)
        p0 = (20 - c * l + s_ * d, 21 - s_ * l - c * d * .5)
        p1 = (20 + c * l + s_ * d * 1.3, 21 + s_ * l - c * d * .7)
        m |= trait(t, [p0, p1], 1.6)
    modele(t, m, HERBE, g, .25, base=3)
    t.peindre(trait(t, [(20 - math.sin(a) * 6, 15), (20 + math.sin(a) * 6, 27)], 2.4) & m, "terre_3")   # lien
    return finir(t)


def fibres(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = vide(t)
    for i in range(9):
        ang = rng.uniform(-.5, .5) + (i - 4) * .05
        l = rng.uniform(14, 18)
        pts = [(4 + rng.uniform(0, 2), 26 + i * .6)]
        for k in range(1, 5):
            pts.append((4 + k * l / 2.2, 26 + i * .6 - k * (3 + ang * 4) + math.sin(k + i) * 1.5))
        m |= trait(t, pts, 1.3)
    modele(t, m, JONC, g, .15)
    return finir(t)


def ecorce_bouleau(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 21, 15, 9, .12, 10, rng.uniform(-.3, .3))
    modele(t, m, ECORCE, g, .05, base=2)
    y, x = coords(t)
    for i in range(7):                                       # lenticelles sombres horizontales
        cx, cy = rng.uniform(9, 31), rng.uniform(15, 27)
        t.peindre(m & (np.abs(y - cy) < .5) & (np.abs(x - cx) < rng.uniform(1.5, 3)), "nuit_1")
    t.peindre(m & ~decale(m, 0, 3 * t.k) & decale(m, 0, 1), "terre_4")   # envers roux qui s'enroule
    return finir(t)


def graisse(g):
    t, rng = Toile(), np.random.RandomState(g)
    f = galet(t, rng, 20, 23, 12, 7, .1, 10)
    modele(t, f, GRAISSE, g, .05)
    t.peindre(ellipse(t, 17, 20, 4, 1.6) & f, "ciel_4")      # luisant
    feuille = poly(t, [(5, 26), (20, 31), (35, 27), (20, 24)]) & ~f
    modele(t, feuille, VERT, g + 1, .05)
    return finir(t)


def sable(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 24, 15, 7, .18, 12) | ellipse(t, 20, 21, 9, 6)
    modele(t, m, SABLE, g, .35)
    t.peindre(m & (hache(t.h, t.w, g + 5) > .97), "pierre_2")
    return finir(t)


def cereales(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = vide(t)
    grains = vide(t)
    for i in range(4):
        a = rng.uniform(-.6, -.2) + i * .1
        x0, y0 = 8 + i * 3, 32
        x1, y1 = x0 + math.cos(a) * 26, y0 + math.sin(a) * 26
        m |= trait(t, [(x0, y0), (x1, y1)], 1.2)
        for k in range(6):
            f = .62 + k * .065
            px, py = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
            for sg in (-1, 1):
                grains |= ellipse(t, px + sg * 1.3 * math.sin(a), py - sg * 1.3 * math.cos(a), 1.4, 1.1)
    modele(t, m & ~grains, ["terre_4", "sable_1", "sable_2"], g, .05)
    modele(t, grains, ["sable_1", "sable_2", "sable_3"], g + 1, .1)
    return finir(t)


def colle(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 23, 11, 8, .2, 9)
    modele(t, m, POIX, g, .05)
    t.peindre(ellipse(t, 16, 20, 3, 1.4) & m, "gris_3")       # reflet poisseux
    b = trait(t, [(24, 24), (34, 9)], 2.4) & ~m
    modele(t, b, BOIS, g, .05)
    return finir(t)


def cordelette(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = vide(t)
    pts = []
    for k in range(40):                                       # pelote lâche en spirale
        a = k * .5
        r = 4 + k * .28
        pts.append((20 + math.cos(a) * r, 21 + math.sin(a) * r * .65))
    m |= trait(t, pts, 2.2)
    modele(t, m, CORDE, g, .05)
    y, x = coords(t)
    t.peindre(m & (((x + y) * 2).astype(int) % 3 == 0), "terre_3")   # torsion des brins
    return finir(t)


def biface(g):
    t, rng = Toile(), np.random.RandomState(g)
    a = rng.uniform(-.5, .5)
    pts = []
    for k in range(12):
        u = 2 * math.pi * k / 12
        r = 15 if math.cos(u) > 0 else 10
        x, y = math.cos(u) * r * rng.uniform(.92, 1.05), math.sin(u) * 9 * rng.uniform(.92, 1.05)
        pts.append((20 + x * math.cos(a) - y * math.sin(a), 21 + x * math.sin(a) + y * math.cos(a)))
    m = poly(t, pts)
    modele(t, m, ["roche_ombre", "gris_2", "pierre_1", "gris_4", "pierre_2"], g, .05)
    y, x = coords(t)
    for i in range(9):                                        # enlèvements en facettes
        cx, cy = rng.uniform(10, 30), rng.uniform(15, 27)
        f = ellipse(t, cx, cy, 3.5, 2.2) & m & ~decale(ellipse(t, cx, cy, 3.5, 2.2), t.k, t.k)
        t.peindre(f, "gris_5")
    return finir(t)


def racloir(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = poly(t, [(6, 18), (30, 10), (35, 22), (12, 30)])
    modele(t, m, SILEX[1:], g, .05, base=2)
    bord = m & ~decale(m, 0, 2 * t.k) & decale(m, 0, t.k)
    t.peindre(bord, "ciel_2")
    y, x = coords(t)
    t.peindre(bord & ((x * 2).astype(int) % 3 == 0), "nuit_1")   # retouches en écailles
    return finir(t)


def _hampe(t, g, p0, p1, ep=2.6):
    m = trait(t, [p0, p1], ep)
    modele(t, m, BOIS, g, .08)
    return m


def epieu(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = _hampe(t, g, (3, 34), (31, 9), 3)
    pointe = poly(t, [(29, 12), (38, 3), (33, 13)]) | trait(t, [(27, 13), (35, 6)], 3)
    modele(t, pointe & ~m | (pointe & m), ["nuit_1", "brun_2", "brun_1", "terre_1"], g, .2)
    return finir(t)


def lance(g):
    t, rng = Toile(), np.random.RandomState(g)
    _hampe(t, g, (2, 36), (27, 13))
    pointe = poly(t, [(25, 15), (38, 3), (31, 17)])
    modele(t, pointe, SILEX, g, .05, base=3)
    t.peindre(pointe & ~decale(pointe, t.k, t.k), "ciel_2")
    lig = trait(t, [(23, 15), (28, 11)], 3.4)
    modele(t, lig, CORDE, g, .05)
    t.peindre(lig & (coords(t)[1].astype(int) % 2 == 0), "terre_3")
    return finir(t)


def torche(g):
    t, rng = Toile(), np.random.RandomState(g)
    _hampe(t, g, (6, 35), (24, 14), 2.8)
    rouleau = trait(t, [(21, 17), (28, 9)], 7)
    modele(t, rouleau, ECORCE, g, .05, base=2)
    t.peindre(rouleau & (hache(t.h, t.w, g) < .04), "nuit_1")
    fl = poly(t, [(24, 9), (31, 0.5), (34, 8), (30, 12)])
    t.peindre(fl, "feu_1")
    t.peindre(poly(t, [(27, 9), (31, 3), (32, 8)]), "feu_2")
    t.peindre(poly(t, [(29, 8), (31, 5), (31, 8)]), "feu_3")
    return finir(t)


def lampe_graisse(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 25, 15, 8, .1, 12)
    modele(t, m, PIERRE, g, .1)
    creux = ellipse(t, 20, 23, 9, 3.5)
    modele(t, creux & m, GRAISSE, g + 1, .05)
    t.peindre(trait(t, [(19, 23), (21, 19)], 1.2), "nuit_1")       # mèche
    t.peindre(poly(t, [(17, 20), (21, 7), (24, 20)]), "feu_1")
    t.peindre(poly(t, [(19, 20), (21, 12), (22, 20)]), "feu_2")
    return finir(t)


def panier(g):
    t, rng = Toile(), np.random.RandomState(g)
    corps = poly(t, [(6, 14), (34, 14), (31, 34), (9, 34)])
    modele(t, corps, ["terre_4", "sable_1", "sable_2", "sable_3"], g, .05)
    y, x = coords(t)
    t.peindre(corps & ((y * 1).astype(int) % 3 == 0), "terre_3")
    t.peindre(corps & ((x.astype(int) + (y.astype(int) // 3)) % 4 == 0), "sable_3")
    bord = ellipse(t, 20, 14, 14.5, 3)
    modele(t, bord & ~ellipse(t, 20, 14, 12, 1.8), CORDE, g, .05)
    t.peindre(ellipse(t, 20, 14, 12, 1.8), "terre_1")
    return finir(t)


def arc(g):
    t, rng = Toile(), np.random.RandomState(g)
    pts = [(10 + 10 * math.sin(math.pi * k / 10) * .9, 3 + k * 3.4) for k in range(11)]
    m = trait(t, pts, 2.6)
    modele(t, m, BOIS, g, .05)
    t.peindre(trait(t, [pts[0], pts[-1]], 1), "sable_3")              # corde
    f = trait(t, [(4, 22), (36, 18)], 1.4)
    modele(t, f & ~m, ["terre_2", "terre_3"], g, 0)
    t.peindre(poly(t, [(34, 16), (39, 18), (34, 21)]), "nuit_2")
    t.peindre(poly(t, [(3, 20), (7, 21), (3, 24)]), "ciel_4")         # empennage
    return finir(t)


def propulseur(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = trait(t, [(4, 31), (30, 14)], 3.6)
    m |= ellipse(t, 32, 12, 3.5, 3)
    modele(t, m, OS, g, .08, base=1)
    t.peindre(trait(t, [(8, 28), (26, 17)], 1) & m, "terre_3")        # gravure
    s_ = trait(t, [(6, 22), (37, 6)], 1.8)
    modele(t, s_ & ~m, BOIS, g + 1, 0)
    t.peindre(poly(t, [(35, 6), (39, 3), (37, 9)]), "nuit_2")
    return finir(t)


def filet(g):
    t, rng = Toile(), np.random.RandomState(g)
    zone = galet(t, rng, 20, 21, 16, 12, .15, 10)
    y, x = coords(t)
    mailles = zone & ((((x + y * .5) * 1.0).astype(int) % 4 == 0) | (((x - y * .5) * 1.0).astype(int) % 4 == 0))
    t.peindre(mailles, "sable_2")
    t.peindre(mailles & decale(mailles, t.k, t.k), "sable_3")
    for (cx, cy) in ((7, 24), (33, 22), (20, 32)):
        modele(t, ellipse(t, cx, cy, 2.2, 1.8), PIERRE, g, .05)
    return finir(t)


def hamecon(g):
    t, rng = Toile(), np.random.RandomState(g)
    pts = [(22, 6), (22, 24)] + [(22 - 6 + 6 * math.cos(math.pi * k / 8), 24 + 6 * math.sin(math.pi * k / 8)) for k in range(9)]
    m = trait(t, pts, 2.6)
    m |= poly(t, [(14, 24), (18, 19), (18, 25)])
    modele(t, m, OS, g, .05)
    t.peindre(trait(t, [(22, 6), (30, 4), (36, 7)], 1), "sable_2")
    return finir(t)


def faucille(g):
    t, rng = Toile(), np.random.RandomState(g)
    _hampe(t, g, (4, 34), (14, 22), 3.4)
    pts = [(14 + 13 * math.cos(math.pi * (1.1 - k * .12)), 22 + 13 * math.sin(math.pi * (1.1 - k * .12)) * .9) for k in range(8)]
    dos = trait(t, pts, 3.6)
    modele(t, dos, OS, g, .05)
    for k in range(1, 7):                                     # éclats collés en ligne
        a = math.pi * (1.1 - k * .12)
        cx, cy = 14 + 10 * math.cos(a), 22 + 10 * math.sin(a) * .9
        e = ellipse(t, cx, cy, 1.8, 1.8) & ~dos
        modele(t, e, SILEX, g + k, 0, base=3)
    return finir(t)


def hache_polie(g):
    t, rng = Toile(), np.random.RandomState(g)
    _hampe(t, g, (6, 35), (20, 6), 3.4)
    lame = ellipse(t, 26, 12, 9, 5) & ~ellipse(t, 15, 12, 4, 8)
    modele(t, lame, PIERRE_POLIE, g, .02)
    t.peindre(lame & ~decale(lame, 2 * t.k, t.k) & decale(lame, t.k, 0), "ciel_4")   # poli brillant
    return finir(t)


def viande_sechee(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = vide(t)
    for i in range(4):
        x0 = 8 + i * 7 + rng.uniform(-1, 1)
        m |= poly(t, [(x0 - 2.5, 8), (x0 + 2, 8), (x0 + 3 + rng.uniform(-1, 1), 33), (x0 - 1.5, 33)])
    modele(t, m, CUIT, g, .2)
    t.peindre(m & (hache(t.h, t.w, g) < .08), "sable_2")      # gras séché
    lien = trait(t, [(4, 8), (36, 8)], 1.4)
    t.peindre(lien, "terre_3")
    return finir(t)


def collier(g):
    t, rng = Toile(), np.random.RandomState(g)
    pts = [(20 + 15 * math.cos(math.pi * (.05 + .9 * k / 20)), 10 + 20 * math.sin(math.pi * (.05 + .9 * k / 20))) for k in range(21)]
    t.peindre(trait(t, pts, 1), "terre_3")
    for k in range(1, 20, 2):
        cx, cy = pts[k]
        c = ellipse(t, cx, cy, 2.4, 2)
        modele(t, c, COQUILLE, g + k, .02)
        t.peindre(ellipse(t, cx, cy, .7, .7), "terre_3")          # trou de suspension
    return finir(t)


DESSINS = {
    "pierre": (pierre, 4), "silex": (silex, 4), "eclat": (eclat, 4), "percuteur": (percuteur, 2),
    "ocre": (ocre, 3), "gravats_ocre": (gravats_ocre, 2), "malachite": (malachite, 3), "argile": (argile, 3),
    "bois": (bois, 4), "os": (os_, 3), "andouiller": (andouiller, 2), "peau": (peau, 3), "cuir": (cuir, 2),
    "viande_crue": (viande, 3), "viande_cuite": (lambda g: viande(g, True), 2), "baies": (baies, 3),
    "fruits": (fruits, 3), "noix": (noix, 3), "champignons": (champignons, 2), "coquillages": (coquillages, 3),
    "poisson_cru": (poisson, 2), "poisson_grille": (lambda g: poisson(g, True), 2),
    "feuilles": (feuilles, 3), "herbes": (herbes, 3), "fibres": (fibres, 3), "ecorce_bouleau": (ecorce_bouleau, 3), "graisse": (graisse, 2),
    "sable": (sable, 3), "cereales": (cereales, 3), "colle": (colle, 2), "cordelette": (cordelette, 2),
    "biface": (biface, 3), "racloir": (racloir, 2), "epieu": (epieu, 2), "lance": (lance, 2), "torche": (torche, 2),
    "lampe_graisse": (lampe_graisse, 2), "panier": (panier, 2), "arc": (arc, 2), "propulseur": (propulseur, 2),
    "filet": (filet, 2), "hamecon": (hamecon, 2), "faucille": (faucille, 2), "hache_polie": (hache_polie, 2),
    "viande_sechee": (viande_sechee, 2), "collier": (collier, 2),
}


# ------------------------------------------------------------------ la scène : peau tendue sur la terre
def grossier(h, w, graine, pas):
    """Bruit doux : une valeur tous les pas pixels, interpolée entre elles (taches organiques)."""
    g = hache(h // pas + 2, w // pas + 2, graine)
    im = Image.fromarray((g * 255).astype(np.uint8), "L")
    im = im.resize(((w // pas + 2) * pas, (h // pas + 2) * pas), Image.BICUBIC)
    return np.array(im)[:h, :w] / 255.0


def erosions(m, n):
    """Distance au bord (en pixels, plafonnée à n) de chaque pixel de m."""
    d = np.zeros(m.shape, int)
    cur = m.copy()
    for _ in range(n):
        d += cur
        cur = cur & decale(cur, 1, 0) & decale(cur, -1, 0) & decale(cur, 0, 1) & decale(cur, 0, -1)
    return d


def doux_periodique(h, w, graine, pas):
    """Bruit doux qui se raccorde sur ses bords (texture répétable) : h et w multiples de pas."""
    g = hache(h // pas, w // pas, graine)
    g3 = np.tile(g, (3, 3))
    im = Image.fromarray((g3 * 255).astype(np.uint8), "L").resize((w * 3, h * 3), Image.BICUBIC)
    return np.array(im)[h:2 * h, w:2 * w] / 255.0


def tamponner(t, f, x, y, *args):
    """Dessine un motif en x et à ses reflets de l'autre côté des bords (texture répétable)."""
    for dx in (-t.w, 0, t.w):
        for dy in (-t.h, 0, t.h):
            f(x + dx, y + dy, *args)


TERRE = 256       # motif de terre battue répétable de l'atelier (pixels fins)
PEAU = 280        # peau tendue à 9 tranches : coins de 40 pixels fins (piquets), bords et centre répétables
MARGE_PEAU = 40


def terre():
    """Sol en terre battue, répétable dans les deux sens : l'atelier le pose sur tout l'écran."""
    n = TERRE
    t = Toile(n, n, 1)
    tout = np.ones((n, n), bool)
    mot = doux_periodique(n, n, 7, 16) * .4 + doux_periodique(n, n, 8, 64) * .6
    fin = hache(n, n, 9)
    niv = np.where(mot > .64, 2, np.where(mot < .34, 0, 1))
    niv = np.where(fin > .96, 3, niv)
    niv = np.where(fin < .03, 0, niv)
    for i, nom in enumerate(["terre_1", "terre_2", "terre_3", "terre_4"]):
        t.peindre(tout & (niv == i), nom)
    rng = np.random.RandomState(3)

    def caillou(cx, cy, r, g):
        c = galet(t, np.random.RandomState(g), cx, cy, r, r * .7, .3, 6)
        t.a[decale(c, 1, 1) & ~c] = rgb("terre_1")
        modele(t, c, ["roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2"], g, .1)

    def brindille(x0, y0, dx, dy):
        t.peindre(trait(t, [(x0, y0), (x0 + dx, y0 + dy)], 1), "terre_4")
    for i in range(22):
        tamponner(t, caillou, rng.uniform(0, n), rng.uniform(0, n), rng.uniform(1.5, 4), i)
    for _ in range(8):
        tamponner(t, brindille, rng.uniform(0, n), rng.uniform(0, n), rng.uniform(-9, 9), rng.uniform(-3, 3))
    return t


def peau9():
    """Peau tendue en 9 tranches : les coins portent les piquets et les lanières, les bords la
    fourrure, le centre la face chair ; bords et centre se répètent sans raccord visible."""
    n, m = PEAU, MARGE_PEAU
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    per = n - 2 * m                           # période des bords et du centre (200 pixels fins)
    bord0 = 16                                # la peau commence à 16 pixels du bord de la texture
    # bord légèrement ondulé, de période per (raccord parfait d'une tranche à l'autre)
    ond_x = (np.sin((x - m) * 2 * np.pi / per) * 1.5).round().astype(int)
    ond_y = (np.sin((y - m) * 2 * np.pi / per + 1) * 1.5).round().astype(int)
    peau_m = (x >= bord0 + ond_y) & (x < n - bord0 - ond_y) & (y >= bord0 + ond_x) & (y < n - bord0 - ond_x)
    # coins arrondis
    for (cx, cy) in ((bord0, bord0), (n - bord0, bord0), (bord0, n - bord0), (n - bord0, n - bord0)):
        coin = (np.abs(x - cx) < 6) & (np.abs(y - cy) < 6) & (np.hypot(x - cx - np.sign(n / 2 - cx) * 6, y - cy - np.sign(n / 2 - cy) * 6) > 6)
        peau_m &= ~coin
    t.a[(decale(peau_m, 3, 4) | decale(peau_m, 2, 3)) & ~peau_m] = rgb("terre_1")
    d = erosions(peau_m, 30)
    fin = hache(n, n, 23)
    bruit_bord = doux_periodique(n, n, 24, 10)
    ton = np.where(d + (bruit_bord * 6).astype(int) < 10, 1, 2)
    ton = np.where((fin < .015) & (d > 4), ton - 1, ton)
    ton = np.where((fin > .992) & (d > 4), ton + 1, ton)
    for i, nom in enumerate(["peau_2", "peau_3", "peau_4", "peau_5"]):
        t.peindre(peau_m & (np.clip(ton, 0, 3) == i), nom)
    autour = peau_m.copy()
    for k in range(1, 4):
        autour |= decale(peau_m, k, 0) | decale(peau_m, -k, 0) | decale(peau_m, 0, k) | decale(peau_m, 0, -k)
    hs = hache(n, n, 31)
    poil = (autour & ~peau_m & (hs < .55)) | (peau_m & (d <= 2))
    t.peindre(poil & (hs < .3), "roux_3")
    t.peindre(poil & (hs >= .3), "roux_4")
    t.peindre(poil & (hs > .8), "roux_5")
    t.peindre(poil & (hs < .08), "roux_2")
    # lanières et piquets aux quatre coins
    for (px, py) in ((bord0 + 4, bord0 + 4), (n - bord0 - 4, bord0 + 4), (bord0 + 4, n - bord0 - 4), (n - bord0 - 4, n - bord0 - 4)):
        sx, sy = (-1 if px < n / 2 else 1), (-1 if py < n / 2 else 1)
        qx, qy = px + sx * 11, py + sy * 8
        t.peindre(ellipse(t, px, py, 2.5, 2.5), "roux_1")
        lan = trait(t, [(px, py), (qx, qy - 3)], 4)
        modele(t, lan, ["sable_1", "sable_2", "sable_3"], int(px), .05)
        piquet = trait(t, [(qx, qy - 8), (qx + 1, qy + 4)], 6)
        t.a[decale(piquet, 2, 2) & ~piquet & ~t.plein] = rgb("terre_1")
        modele(t, piquet, BOIS, int(qx), .1)
        modele(t, ellipse(t, qx, qy - 8, 3, 2), AUBIER, int(qy), .05)
        t.peindre(trait(t, [(qx - 4, qy - 4), (qx + 4, qy - 3)], 2), "sable_2")
    return t


CADRE = 72        # cadre à 9 tranches de l'atelier : coins et bords de 24 pixels fins
BORD = 24


def cadre():
    """Cadre de l'atelier : quatre branches écorcées, ligaturées aux coins par une lanière où pend
    une perle d'os, et une frise de points d'ocre peints le long des branches (comme sur les
    parois ornées). Les bords se répètent tous les 24 pixels fins (texture à 9 tranches)."""
    t = Toile(CADRE, CADRE, 1)
    c = CADRE
    y, x = np.mgrid[0:c, 0:c]
    # deux branches horizontales et deux verticales, de 10 pixels d'épaisseur, au milieu du bord
    lo, hi = 7, 17
    horiz = ((y >= lo) & (y < hi)) | ((y >= c - hi) & (y < c - lo))
    vert = ((x >= lo) & (x < hi)) | ((x >= c - hi) & (x < c - lo))
    for m, axe in ((horiz, x), (vert, y)):
        # écorce : rampe par la position dans l'épaisseur (cylindre), stries périodiques (24 px)
        prof = np.where(m, (y if m is horiz else x) % c, 0)
        dans = np.where(prof >= c - hi, prof - (c - hi), prof - lo)      # 0..9 dans l'épaisseur
        ton = np.clip(np.select([dans < 2, dans < 5, dans < 8], [3, 2, 1], 0), 0, 3)
        stries = ((axe * 5 + dans * 3) % 24 < 2) & (dans > 1) & (dans < 8)
        noeud = (np.abs((axe % 24) - 12) < 2) & (np.abs(dans - 5) < 2)
        ton = np.where(stries, ton - 1, ton)
        ton = np.where(noeud, 0, ton)
        for i, nom in enumerate(BOIS):
            t.peindre(m & (np.clip(ton, 0, 3) == i), nom)
        # frise de points d'ocre, un tous les 8 pixels, au milieu de la branche
        pts = m & (dans == 4) & ((axe % 8) == 4) & ((axe % 24) != 12)
        t.peindre(pts | (decale(pts, 1, 0) & m & (dans == 4)), "roux_4")
    # coins : lanière croisée, nœud et perle d'os qui pend
    for (cx, cy) in ((12, 12), (c - 12, 12), (12, c - 12), (c - 12, c - 12)):
        lan = trait(t, [(cx - 7, cy - 7), (cx + 7, cy + 7)], 3) | trait(t, [(cx + 7, cy - 7), (cx - 7, cy + 7)], 3)
        modele(t, lan, ["roux_2", "sable_1", "sable_2", "sable_3"], cx + cy, .05)
        noeud = ellipse(t, cx, cy, 3.5, 3.5)
        modele(t, noeud, ["roux_2", "roux_3", "sable_1", "sable_2"], cx, .05)
        perle = ellipse(t, cx + (3 if cx < c / 2 else -3), cy + (6 if cy < c / 2 else -6), 2.5, 2.5)
        modele(t, perle, OS, cy, 0)
    return finir(t, ombre=False)


def main():
    cadre().image().save(os.path.join(RACINE, "assets/ui/atelier_cadre.png"))
    terre().image().save(os.path.join(RACINE, "assets/ui/atelier_terre.png"))
    peau9().image().save(os.path.join(RACINE, "assets/ui/atelier_peau.png"))
    global K
    chemins, petits = {}, {}
    os.makedirs(os.path.join(RACINE, "assets/props/atelier/petit"), exist_ok=True)
    for res, (f, n) in DESSINS.items():
        chemins[res] = []
        for v in range(n):
            rel = "props/atelier/%s_%d.png" % (res, v)
            f(1000 + v * 37 + len(res)).image().save(os.path.join(RACINE, "assets", rel))
            chemins[res].append(rel)
        # version réduite (échelle 2) du premier aspect, pour le livre de recettes
        k, K = K, 2
        petits[res] = "props/atelier/petit/%s.png" % res
        f(1000 + len(res)).image().save(os.path.join(RACINE, "assets", petits[res]))
        K = k
    for fic in glob.glob(os.path.join(RACINE, "data/ressources/*.json")):
        d = json.load(open(fic))
        change = False
        for rid, r in d["ressources"].items():
            if rid in chemins and (r.get("au_sol") != chemins[rid] or r.get("au_sol_petit") != petits[rid]):
                r["au_sol"] = chemins[rid]
                r["au_sol_petit"] = petits[rid]
                change = True
        if change:
            open(fic, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print("%d ressources, %d images" % (len(chemins), sum(len(v) for v in chemins.values())))


if __name__ == "__main__":
    main()
