#!/usr/bin/env python3
"""Habillage de l'époque industrielle : fonte rivetée, laiton poli, cuir vert bouteille ; l'arbre des savoirs
est un grand plan d'ingénieur, tracé en blanc sur bleu, pendu à un mur de brique.

Usage : python3 outils/assets_victorien.py   (depuis la racine du projet)
Écrit dans assets/ui/arbre_industriel/ :
- plan.png, champ.png : le papier bleu du plan, et son milieu uni où se lisent les savoirs ;
- masque.png et bord.png : le bord du plan en 9 tranches (coins de MARGE pixels fins) : baguettes de bois,
  marge claire, double filet de dessinateur, punaises de laiton ;
- machine.png, engrenages.png, ballon.png, locomotive.png, regulateur.png : les machines dessinées sur le plan ;
- mur.png et cadre.png : le mur de brique et ses tuyaux, le cadre de fonte autour de l'écran.
Et dans assets/ui/industriel/ les fenêtres, frises, boutons, cases du sac et le médaillon.
Rien n'est quadrillé (Axel, 24/12). Outils de dessin repris d'outils/assets_medieval.py.
Couleurs : palettes de la préhistoire et de l'Antiquité.
"""
import json
import math

import numpy as np
from PIL import Image, ImageDraw

import assets_medieval as A
from assets_medieval import COIN, H, L, MARGE, MILIEU, TUILE, bruit_boucle, cercle, chene, etendre, moulure, poser, relief, rgba, tons, vide
from assets_arbre_grotte import bruit

ARBRE, FENETRE = "ui/arbre_industriel/", "ui/industriel/"
N = 8                                   # les formes sont dessinées N fois plus grandes, puis réduites en net
LAITON = ["bronze_5", "bronze_4", "bronze_4", "bronze_3", "bronze_2"]
FONTE = ("gris_1", "gris_2", "gris_2", "gris_2", "gris_3")


def forme(l, h, dessin):
    """Silhouette nette : « dessin(d, k) » peint en blanc sur un calque k fois plus grand."""
    im = Image.new("L", (l * N, h * N), 0)
    dessin(ImageDraw.Draw(im), N)
    return np.asarray(im.resize((l, h), Image.BOX)) > 120


def dents(cx, cy, r, n, creux=.8, phase=0.0):
    """Contour d'une roue dentée, dents droites."""
    pts = []
    for i in range(n):
        a = (i + phase) / n * math.tau
        p = math.tau / n
        for da, rr in ((-.38, creux), (-.27, 1), (.27, 1), (.38, creux)):
            pts.append((cx + math.cos(a + da * p) * r * rr, cy + math.sin(a + da * p) * r * rr))
    return pts


def roue(t, r, n, noms, bras=5, moyeu=.26, phase=0.0, jante=.62):
    """Roue dentée en relief de t pixels, ajourée entre ses bras."""
    c = t / 2 - .5

    def dessin(d, k):
        def b(x, y, q):
            return [(x - q) * k, (y - q) * k, (x + q) * k, (y + q) * k]
        d.polygon([((x + .5) * k, (y + .5) * k) for x, y in dents(c, c, r, n, .82, phase)], fill=255)
        m = c + .5
        d.ellipse(b(m, m, r * jante), fill=0)
        for i in range(bras):
            a = (i + phase) / bras * math.tau
            d.line([(m * k, m * k), ((m + math.cos(a) * r * .7) * k, (m + math.sin(a) * r * .7) * k)], fill=255, width=int(r * .17 * k))
        d.ellipse(b(m, m, r * moyeu), fill=255)
    return relief(forme(t, t, dessin), *noms)


def fonte(l, h, graine):
    """Fonte peinte : grain serré, quelques taches ; se raccorde."""
    v = bruit_boucle(l, h, 8, graine) * .5 + bruit_boucle(l, h, 4, graine + 1) * .3 + np.random.default_rng(graine).random((h, l)) * .2
    return tons(np.clip(v, 0, .99), FONTE)


def cuir(l, h, graine):
    """Maroquin vert bouteille gaufré ton sur ton : grandes volutes de feuilles d'acanthe, sans grille ; se raccorde."""
    a = A.velours(l, h, graine)
    motif = (a[..., :3] == rgba("nuit_bleue_2")[:3]).all(-1)
    grain = np.random.default_rng(graine).random((h, l)) > .97
    a[:] = rgba("aiguille_1")
    a[grain] = rgba("vegetation_1")
    a[motif] = rgba("vegetation_0")
    # arête éclairée du gaufrage
    a[motif & ~np.roll(motif, 1, 0) & ~np.roll(motif, 1, 1)] = rgba("brun_1")
    return a


def tuyau(n, rayon=3):
    """Tuyau de laiton couché, long de n pixels : tons du haut vers le bas."""
    h = rayon * 2 + 1
    a = vide(n, h)
    for y, c in enumerate(("bronze_1", "bronze_4", "bronze_5", "bronze_4", "bronze_3", "bronze_2", "bronze_1")[:h]):
        a[y] = rgba(c)
    return a


def bague(a, x, y, h=11, l=6):
    """Bague boulonnée d'un tuyau, coin haut gauche en (x, y)."""
    b = vide(l, h)
    for k, c in enumerate(("bronze_2", "bronze_5", "bronze_4", "bronze_4", "bronze_3", "bronze_1")[:l]):
        b[:, k] = rgba(c)
    b[0] = rgba("bronze_4")
    b[[0, -1], 0] = b[[0, -1], -1] = 0
    b[-1] = rgba("bronze_1")
    poser(a, b, x, y)


def rivet(a, x, y, noms=("gris_5", "gris_4", "gris_3", "brun_1")):
    poser(a, cercle(5, 2.4, ["brun_1"]), x - 2 + 1, y - 2 + 1)
    poser(a, cercle(5, 2.4, list(noms)), x - 2, y - 2)


# ------------------------------------------------------------------ fenêtres
def coin_fenetre(t):
    """Coin : équerre de fonte boulonnée, roue dentée de laiton au moyeu rouge."""
    def plaque(d, k):
        d.polygon([(x * k, y * k) for x, y in ((3, 3), (t - 1, 3), (t - 1, 14), (t - 6, 22), (24, 24), (22, t - 6), (14, t - 1), (3, t - 1))], fill=255)
    a = relief(forme(t, t, plaque), "gris_4", "gris_2", "brun_1")
    poser(a, roue(30, 14.6, 12, ("bronze_5", "bronze_4", "bronze_2"), 6, .3, .5), 0, 0)
    poser(a, cercle(11, 5.2, ["bronze_1"]), 9, 9)
    poser(a, cercle(9, 4.4, LAITON), 10, 10)
    poser(a, cercle(5, 2.3, ["ocre_rouge_4", "ocre_rouge_3", "ocre_rouge_2", "ocre_rouge_1"]), 12, 12)
    for x, y in ((t - 6, 10), (10, t - 6)):
        rivet(a, x, y, ("bronze_5", "bronze_4", "bronze_3", "bronze_1"))
    return a


def fenetre():
    """Panneau des fenêtres, 9 tranches : poutre de fonte rivetée où court un tuyau de laiton, cuir vert."""
    n, e, b = COIN * 2 + MILIEU, 5, 17
    a = vide(n, n)
    fond = np.tile(cuir(MILIEU, MILIEU, 21), (3, 3, 1))[MILIEU - COIN:][:n, MILIEU - COIN:][:, :n]
    a[e:n - e, e:n - e] = fond[e:n - e, e:n - e]
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x - e, n - 1 - e - x, y - e, n - 1 - e - y])
    c = (dist >= 0) & (dist < b)
    a[c] = np.tile(fonte(MILIEU, MILIEU, 5), (3, 3, 1))[MILIEU - COIN:][:n, MILIEU - COIN:][:, :n][c]
    a[(dist >= 4) & (dist < b - 4)] = rgba("brun_1")
    # le tuyau et ses bagues, pareils sur les quatre côtés ; la lumière vient toujours du haut à gauche
    cote = vide(MILIEU, 11)
    poser(cote, tuyau(MILIEU), 0, 2)
    for k in range(4):
        bague(cote, 28 + k * 64, 0)
    for i in (-1, 0, 1):
        d0 = COIN + i * MILIEU
        z = a[:, e + b:n - e - b]
        poser(z, cote, d0 - e - b, e + 3)
        poser(z, cote, d0 - e - b, n - e - b + 3)
        z = a[e + b:n - e - b]
        v = np.transpose(cote, (1, 0, 2))
        poser(z, v, e + 3, d0 - e - b)
        poser(z, v, n - e - b + 3, d0 - e - b)
    im = Image.fromarray(a)
    moulure(im, e, e, n - 1 - e, n - 1 - e, [(0, "brun_1", "brun_1"), (1, "gris_4", "gris_2"), (b - 2, "gris_2", "gris_4"),
            (b - 1, "brun_1", "brun_1"), (b, "bronze_3", "bronze_5"), (b + 1, "bronze_4", "bronze_2"), (b + 2, "brun_1", "vegetation_0"), (b + 3, "vegetation_0", "vegetation_0")])
    a = np.asarray(im).copy()
    for i in (-1, 0, 1):                        # rivets de laiton sur le cuir, comme un fauteuil de club
        for k in range(8):
            p = COIN + i * MILIEU + 16 + k * 32
            if e + b + 8 < p < n - e - b - 8:
                for px, py in ((p, e + b + 6), (p, n - 1 - e - b - 6), (e + b + 6, p), (n - 1 - e - b - 6, p)):
                    poser(a, cercle(3, 1.6, ["bronze_5", "bronze_3", "bronze_1"]), px - 1, py - 1)
    f = coin_fenetre(COIN)
    for my in (0, 1):
        for mx in (0, 1):
            q = f[::-1] if my else f
            q = q[:, ::-1] if mx else q
            poser(a, q, n - COIN if mx else 0, n - COIN if my else 0)
    return a


def couronne():
    """Au milieu du haut des fenêtres : un manomètre de laiton entre deux coudes de tuyau et leurs volants rouges."""
    l, h = 84, 32
    a = vide(l, h)
    for s in (0, 1):
        def bras(d, k):
            pts = [(30, 20), (17, 20), (12, 17), (12, 10)]
            d.line([((l - x if s else x) * k, y * k) for x, y in pts], fill=255, width=6 * k, joint="curve")
            for x, y in pts[1:3]:
                x = l - x if s else x
                d.ellipse([(x - 3) * k, (y - 3) * k, (x + 3) * k, (y + 3) * k], fill=255)
        poser(a, relief(forme(l, h, bras), "bronze_5", "bronze_3", "bronze_2"), 0, 0)

        def volant(d, k):
            x = l - 12 if s else 12
            d.ellipse([(x - 10) * k, 3 * k, (x + 10) * k, 11 * k], fill=255)
            for dx in (-5, 5):
                d.ellipse([(x + dx - 3) * k, 5 * k, (x + dx + 3) * k, 9 * k], fill=0)
        poser(a, relief(forme(l, h, volant), "ocre_rouge_4", "ocre_rouge_3", "ocre_rouge_1"), 0, 0)
        poser(a, cercle(5, 2.4, LAITON), (l - 12 if s else 12) - 2, 5)
        bague(a, l - 26 if s else 20, 14, 12)
    poser(a, cercle(31, 15.5, ["brun_1"]), 27, 0)
    poser(a, cercle(29, 14.5, LAITON), 28, 1)
    poser(a, cercle(25, 11.8, ["bronze_2"]), 30, 3)
    poser(a, cercle(23, 10.8, ["lin_2", "lin_3", "lin_4", "lin_4", "lin_4"]), 31, 4)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for i in range(9):                          # graduations, de 225° à -45°
        t = math.radians(225 - i * 33.75)
        x, y = math.cos(t), -math.sin(t)
        d.line([(42 + x * 9.4, 15 + y * 9.4), (42 + x * (6.6 if i % 2 == 0 else 8), 15 + y * (6.6 if i % 2 == 0 else 8))], fill=rgba("ocre_rouge_2" if i > 6 else "brun_1"))
    d.line([(40, 17), (48, 9)], fill=rgba("ocre_rouge_2"))
    d.line([(41, 17), (48, 10)], fill=rgba("ocre_rouge_3"))
    a = np.asarray(im).copy()
    poser(a, cercle(5, 2.4, LAITON), 40, 13)
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    a[~m & (p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2])] = rgba("brun_1")
    return a


def bouton(presse):
    """Bouton : plaque de fonte bombée, chant de laiton, une vis à chaque coin ; enfoncé, il s'assombrit."""
    n = 80
    m = forme(n, n, lambda d, k: d.rounded_rectangle([0, 0, n * k - 1, n * k - 1], radius=5 * k, fill=255))
    a = vide(n, n)
    grain = np.random.default_rng(9).random((n, n))
    fond, point = ("nuit_1", "brun_1") if presse else ("gris_1", "gris_2")
    a[m] = rgba(fond)
    a[m & (grain > .93)] = rgba(point)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=5, outline=rgba("brun_1"))
    d.rounded_rectangle([1, 1, n - 2, n - 2], radius=4, outline=rgba("bronze_4" if presse else "bronze_3"))
    d.rounded_rectangle([2, 2, n - 3, n - 3], radius=3, outline=rgba("bronze_2"))
    d.rounded_rectangle([3, 3, n - 4, n - 4], radius=2, outline=rgba("brun_1"))
    if not presse:
        d.line([(5, 1), (n - 6, 1)], fill=rgba("bronze_5"))
        d.line([(1, 5), (1, n - 6)], fill=rgba("bronze_4"))
        d.line([(5, 4), (n - 6, 4)], fill=rgba("gris_3"))
    a = np.asarray(im).copy()
    for x in (6, n - 11):
        for y in (6, n - 11):
            poser(a, cercle(5, 2.4, LAITON), x, y)
            a[y + 2, x + 1:x + 4] = rgba("bronze_1")
    return a


def bulle():
    """Infobulle : cuir uni, double filet de laiton."""
    n = 80
    im = Image.new("RGBA", (n, n), rgba("vegetation_0"))
    d = ImageDraw.Draw(im)
    for k, c in ((0, "brun_1"), (1, "bronze_4"), (2, "bronze_2"), (3, "brun_1"), (5, "aiguille_1")):
        d.rectangle([k, k, n - 1 - k, n - 1 - k], outline=rgba(c))
    for x, y in ((0, 0), (n - 1, 0), (0, n - 1), (n - 1, n - 1)):
        d.point([(x, y)], fill=(0, 0, 0, 0))
    return im


def frise():
    """Sous les titres : petites roues dentées enfilées sur une tringle de laiton (64 pixels fins répétés)."""
    a = vide(64, 12)
    a[5] = rgba("bronze_4")
    a[6] = rgba("bronze_2")
    for x in (0, 32):
        poser(a, roue(12, 5.9, 8, ("bronze_5", "bronze_4", "bronze_2"), 4, .3, 0, .5), x + 10, 0)
        poser(a, cercle(3, 1.6, ["ocre_rouge_3"]), x + 14, 4)
    for x in (30, 62):
        poser(a, cercle(5, 2.4, LAITON), x - 2, 3)
    return a


def cordon():
    """Séparation verticale : tuyau de laiton à bagues."""
    a = vide(8, 16)
    for x, c in enumerate(("brun_1", "bronze_3", "bronze_5", "bronze_4", "bronze_3", "bronze_2", "bronze_1", "brun_1")):
        a[:, x] = rgba(c)
    a[4], a[5:7], a[7] = rgba("bronze_5"), rgba("bronze_3"), rgba("bronze_1")
    return a


def case(choisie):
    """Case du sac : creux de cuir dans un cadre de fonte ; choisie, le cadre est de laiton."""
    n = 32
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=4, fill=rgba("brun_1"))
    haut, bas = ("bronze_5", "bronze_3") if choisie else ("gris_4", "gris_2")
    d.rounded_rectangle([1, 1, n - 2, n - 2], radius=3, fill=rgba(bas))
    d.line([(4, 1), (n - 5, 1)], fill=rgba(haut))
    d.line([(1, 4), (1, n - 5)], fill=rgba(haut))
    d.rounded_rectangle([3, 3, n - 4, n - 4], radius=2, fill=rgba("brun_1"))
    d.rectangle([5, 5, n - 5, n - 5], fill=rgba("aiguille_1" if choisie else "vegetation_0"))
    for x in (2, n - 3):
        for y in (2, n - 3):
            d.point([(x, y)], fill=rgba("bronze_5"))
    return im


def medaillon():
    """Médaillon d'un savoir : couronne dentée de laiton, fond clair d'émail (le jeu y pose l'icône)."""
    a = vide(48, 48)
    poser(a, roue(48, 23.6, 20, ("bronze_5", "bronze_4", "bronze_2"), 0, 0, 0, .74), 0, 0)
    y, x = np.mgrid[0:48, 0:48] - 23.5
    r = np.hypot(x, y)
    a[(r < 18.4) & (r >= 17)] = rgba("brun_1")
    return a


# ------------------------------------------------------------------ l'arbre : le plan
def papier(l, h, graine):
    """Papier bleu de tirage : larges nuances, aucune trame."""
    v = bruit(l, h, 150, graine, 3, 3) * .7 + bruit(l, h, 9, graine + 1, 2, 2) * .3
    return tons(np.clip(v, 0, .99), ("guede_1", "guede_1", "eau_4", "eau_4"))


def plan():
    a = papier(L, H, 40)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(3)
    # épures au trait pâle sur les bords : cercles, axes, cotes ; rien derrière les noms
    for _ in range(46):
        cote = r.choice([0, 1])
        x = r.uniform(20, 330)
        x = x if cote else L - x
        y, q = r.uniform(0, H), r.uniform(14, 62)
        c = rgba("guede_2")
        g = r.integers(0, 3)
        if g == 0:
            d.ellipse([x - q, y - q, x + q, y + q], outline=c)
            d.ellipse([x - q * .6, y - q * .6, x + q * .6, y + q * .6], outline=c)
            for k in range(int(-q * 1.4), int(q * 1.4), 10):
                d.line([(x + k, y), (x + k + 5, y)], fill=c)
                d.line([(x, y + k), (x, y + k + 5)], fill=c)
        elif g == 1:
            d.line([(x - q, y), (x + q, y)], fill=c)
            for s in (-1, 1):
                d.line([(x + s * q, y - 4), (x + s * q, y + 4)], fill=c)
                d.line([(x + s * q, y), (x + s * (q - 6), y - 3)], fill=c)
                d.line([(x + s * q, y), (x + s * (q - 6), y + 3)], fill=c)
        else:
            t = r.uniform(0, 6.28)
            d.arc([x - q, y - q, x + q, y + q], math.degrees(t), math.degrees(t) + 110, fill=c)
            d.line([(x, y), (x + math.cos(t) * q, y + math.sin(t) * q)], fill=c)
    return np.asarray(im)


def champ():
    """Le milieu du plan, bleu uni, cerné d'un double filet blanc de dessinateur ; coins rentrants."""
    n, c = 32 * 2 + TUILE, 32
    a = vide(n, n)
    a[:] = rgba("guede_1")
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y)
    dist = np.minimum.reduce([cx, cy, np.maximum(cx, cy) - 14])
    for k, ton in ((0, "nuit_1"), (1, "neige_ombre"), (2, "neige_ombre"), (3, "guede_1"), (5, "guede_3")):
        a[dist == k] = rgba(ton)
    a[dist < 0] = 0
    return a


def bord_plan():
    """Bord du plan : baguettes de bois en haut et en bas, marge de papier clair, filet, punaises."""
    n, b = MARGE * 2 + TUILE, 20
    haut, cote, bas = 12, 8, 12
    a = vide(n, n)
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x - cote, n - 1 - cote - x, y - haut + 6, n - 1 - bas - y + 6])
    m = dist >= 0
    g = m & (dist < b)
    a[g] = rgba("lin_4")
    a[g & (np.random.default_rng(6).random((n, n)) > .95)] = rgba("lin_3")
    for k, ton in ((0, "lin_1"), (b - 6, "guede_2"), (b - 4, "guede_3"), (b - 1, "lin_2"), (b, "nuit_1"), (b + 1, "guede_1")):
        a[m & (dist == k)] = rgba(ton)
    # baguettes tournées, un anneau de laiton de loin en loin
    bois = np.tile(chene(TUILE, 16, 4), (1, 3, 1))[:, TUILE - MARGE:][:, :n]
    for y0 in (1, n - 14):
        a[y0:y0 + 13, 2:n - 2] = bois[:13, 2:n - 2]
        a[y0, 2:n - 2] = a[y0 + 12, 2:n - 2] = rgba("brun_1")
        a[y0 + 1, 2:n - 2] = a[y0 + 2, 2:n - 2] = rgba("terre_3")
        a[y0 + 10:y0 + 12, 2:n - 2] = rgba("roux_1")
        for s in (0, 1):                        # boules du bout
            bague(a, 5 if not s else n - 11, y0, 13)
            poser(a, cercle(7, 3.5, LAITON), 0 if not s else n - 7, y0 + 3)
        for k in range(-1, 3):
            bague(a, MARGE + k * 96 + 45, y0, 13)
    masque = vide(n, n)
    masque[m] = rgba("brun_1")
    return masque, a


def trait(l, h, dessin, noms=("neige_ombre", "guede_3")):
    """Une épure : « dessin(d, fort, fin) » au trait blanc d'un pixel et demi, cotes plus pâles."""
    im = Image.new("RGBA", (l, h), (0, 0, 0, 0))
    dessin(ImageDraw.Draw(im), rgba(noms[0]), rgba(noms[1]))
    return etendre(np.asarray(im))


def roue_au_trait(d, x, y, r, n, fort, fin, bras=6, phase=0.0):
    p = dents(x, y, r, n, .86, phase)
    d.line(p + [p[0]], fill=fort)
    d.ellipse([x - r * .68, y - r * .68, x + r * .68, y + r * .68], outline=fort)
    d.ellipse([x - r * .18, y - r * .18, x + r * .18, y + r * .18], outline=fort)
    for i in range(bras):
        t = (i + phase) / bras * math.tau
        for s in (-.05, .05):
            d.line([(x + math.cos(t + s * 3) * r * .18, y + math.sin(t + s * 3) * r * .18), (x + math.cos(t + s) * r * .68, y + math.sin(t + s) * r * .68)], fill=fort)
    for k in range(int(-r * 1.2), int(r * 1.2), 9):
        d.line([(x + k, y), (x + k + 4, y)], fill=fin)
        d.line([(x, y + k), (x, y + k + 4)], fill=fin)


def cote(d, x0, y0, x1, y1, fin):
    d.line([(x0, y0), (x1, y1)], fill=fin)
    t = math.atan2(y1 - y0, x1 - x0)
    for x, y, s in ((x0, y0, 1), (x1, y1, -1)):
        for e in (-.45, .45):
            d.line([(x, y), (x + math.cos(t + e) * 6 * s, y + math.sin(t + e) * 6 * s)], fill=fin)


def e_machine(d, fort, fin):
    """Machine à balancier de Watt : cylindre, balancier, bielle et volant."""
    d.rectangle([4, 156, 188, 164], outline=fort)
    for x in range(8, 186, 9):
        d.line([(x, 164), (x + 5, 157)], fill=fin)
    d.rectangle([20, 92, 52, 156], outline=fort)
    d.rectangle([24, 98, 48, 152], outline=fin)
    d.rectangle([16, 88, 56, 93], outline=fort)
    d.rectangle([25, 116, 47, 123], fill=fort)
    d.line([(36, 116), (36, 50)], fill=fort)
    d.line([(37, 88), (37, 50)], fill=fort)
    d.polygon([(30, 47), (86, 34), (152, 24), (154, 31), (90, 50), (31, 55)], outline=fort)
    for p, q in (((44, 45), (60, 50)), ((60, 41), (76, 50)), ((104, 33), (118, 40)), ((120, 31), (134, 36))):
        d.line([p, q], fill=fin)
    d.line([(76, 156), (86, 42), (96, 156)], fill=fort)
    d.line([(79, 120), (93, 120)], fill=fort)
    d.line([(82, 86), (90, 86)], fill=fort)
    d.ellipse([82, 38, 92, 48], outline=fort)
    d.ellipse([31, 47, 41, 57], outline=fort)
    x, y = 142, 118
    for r in (38, 33, 8, 4):
        d.ellipse([x - r, y - r, x + r, y + r], outline=fort)
    for i in range(6):
        t = i / 6 * math.tau + .3
        for s in (-.09, .09):
            d.line([(x + math.cos(t + s * 3) * 8, y + math.sin(t + s * 3) * 8), (x + math.cos(t + s) * 33, y + math.sin(t + s) * 33)], fill=fort)
    d.line([(151, 29), (156, 108)], fill=fort)
    d.line([(153, 29), (158, 108)], fill=fort)
    d.ellipse([153, 105, 161, 113], outline=fort)
    cote(d, 4, 172, 188, 172, fin)
    cote(d, 10, 92, 10, 156, fin)


def e_engrenages(d, fort, fin):
    roue_au_trait(d, 52, 52, 46, 20, fort, fin)
    roue_au_trait(d, 116, 78, 27, 12, fort, fin, 5, .35)
    roue_au_trait(d, 92, 122, 24, 11, fort, fin, 4, .1)
    cote(d, 6, 106, 60, 106, fin)


def e_ballon(d, fort, fin):
    """La montgolfière de 1783 : enveloppe à fuseaux, guirlandes, nacelle."""
    d.ellipse([4, 4, 92, 96], outline=fort)
    for k in (.72, .36):
        d.ellipse([48 - 44 * k, 4, 48 + 44 * k, 96], outline=fin)
    d.line([(48, 4), (48, 96)], fill=fin)
    for y in (38, 60):
        q = 44 * math.sqrt(max(0, 1 - ((y - 50) / 46) ** 2))
        d.line([(48 - q, y), (48 + q, y)], fill=fort)
        for i in range(5):
            x0 = 48 - q + i * q * .4
            d.arc([x0, y - 6, x0 + q * .4, y + 7], 0, 180, fill=fort)
    d.polygon([(30, 91), (66, 91), (58, 108), (38, 108)], outline=fort)
    for x0, x1 in ((38, 36), (44, 44), (52, 52), (58, 60)):
        d.line([(x0, 108), (x1, 126)], fill=fin)
    d.rectangle([33, 126, 63, 138], outline=fort)
    d.line([(33, 130), (63, 130)], fill=fort)
    for x in range(36, 62, 5):
        d.line([(x, 131), (x + 3, 137)], fill=fin)


def e_locomotive(d, fort, fin):
    """Une locomotive des premiers temps, vue de côté."""
    d.rounded_rectangle([34, 34, 118, 64], radius=8, outline=fort)
    for x in (52, 72, 92):
        d.line([(x, 34), (x, 64)], fill=fin)
        d.line([(x + 3, 34), (x + 3, 64)], fill=fin)
    d.rectangle([14, 26, 36, 70], outline=fort)
    d.line([(100, 34), (102, 6), (112, 6), (114, 34)], fill=fort)
    d.polygon([(97, 6), (117, 6), (113, 0), (101, 0)], outline=fort)
    d.arc([60, 22, 78, 46], 180, 360, fill=fort)
    d.line([(12, 70), (124, 70)], fill=fort)
    d.line([(12, 73), (124, 73)], fill=fort)
    for x, y, r in ((36, 80, 17), (92, 80, 17), (118, 86, 10)):
        for q in (r, r - 3, 3):
            d.ellipse([x - q, y - q, x + q, y + q], outline=fort)
        for i in range(8):
            t = i / 8 * math.tau
            d.line([(x + math.cos(t) * 3, y + math.sin(t) * 3), (x + math.cos(t) * (r - 3), y + math.sin(t) * (r - 3))], fill=fin)
    d.line([(38, 88), (94, 88)], fill=fort)
    d.line([(38, 90), (94, 90)], fill=fort)
    d.line([(0, 98), (134, 98)], fill=fort)
    d.line([(0, 101), (134, 101)], fill=fort)
    cote(d, 36, 108, 92, 108, fin)


def e_regulateur(d, fort, fin):
    """Régulateur à boules."""
    d.line([(38, 6), (38, 92)], fill=fort)
    d.line([(41, 6), (41, 92)], fill=fort)
    d.rectangle([32, 0, 47, 8], outline=fort)
    for s in (-1, 1):
        x = 39.5
        d.line([(x + s * 5, 8), (x + s * 26, 48)], fill=fort)
        d.line([(x + s * 8, 8), (x + s * 29, 46)], fill=fort)
        d.line([(x + s * 17, 30), (x + s * 5, 60)], fill=fort)
        d.ellipse([x + s * 28 - 9, 44, x + s * 28 + 9, 62], outline=fort)
        d.arc([x + s * 28 - 5, 48, x + s * 28 + 5, 58], 180, 270, fill=fin)
    d.rectangle([30, 60, 49, 68], outline=fort)
    d.polygon([(22, 92), (57, 92), (62, 104), (17, 104)], outline=fort)
    for x in range(22, 60, 6):
        d.line([(x, 92), (x - 2, 104)], fill=fin)


# ------------------------------------------------------------------ autour du plan
def mur():
    """Mur d'usine : briques brun sombre, inégales, suie ; un tuyau de fonte court dessus."""
    l, h = 512, 256
    r = np.random.default_rng(8)
    v = bruit_boucle(l, h, 32, 3) * .35 + bruit_boucle(l, h, 8, 4) * .25 + r.random((h, l)) * .1
    joint = np.zeros((h, l), bool)
    y, rang = 0, 0
    while y < h:
        x, x0 = 0, (rang % 2) * 19 + int(r.integers(0, 6))
        while x < l:
            w = int(r.choice([34, 36, 38, 18])) if l - x > 60 else l - x if l - x < 42 else 30
            xs = (np.arange(w) + x + x0) % l
            z = np.ix_(np.arange(y, y + 16), xs)
            b = v[z] + r.uniform(-.13, .17)
            b[2] += .12
            b[14:] -= .1
            v[z] = b
            j = joint[z]
            j[:2] = True
            j[:, :2] = True
            joint[z] = j
            x += w
        y += 16
        rang += 1
    a = tons(np.clip(v * 1.05 - .02, 0, .99), ("brun_1", "roux_1", "peau_1", "roux_1", "roux_2", "peau_2"))
    a[joint] = rgba("brun_1")
    return a


def cadre_ecran():
    """Cadre de fonte rivetée autour de l'arbre (coins de 24 pixels fins, 96 répétés)."""
    n, b = 24 * 2 + 96, 11
    a = vide(n, n)
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x, n - 1 - x, y, n - 1 - y])
    f = np.tile(fonte(96, 96, 14), (3, 3, 1))[72:72 + n, 72:72 + n]
    a[dist < b] = f[dist < b]
    im = Image.fromarray(a)
    moulure(im, 0, 0, n - 1, n - 1, [(0, "brun_1", "brun_1"), (1, "gris_4", "gris_2"), (8, "bronze_3", "bronze_5"), (9, "bronze_4", "bronze_2"), (10, "brun_1", "brun_1")])
    a = np.asarray(im).copy()
    for p in range(24 + 8, n - 24, 16):
        for px, py in ((p, 4), (p, n - 5), (4, p), (n - 5, p)):
            rivet(a, px, py)
    q = coin_fenetre(COIN)[:24, :24]
    for my in (0, 1):
        for mx in (0, 1):
            z = q[::-1] if my else q
            z = z[:, ::-1] if mx else z
            zone = a[n - 24:, :] if my else a[:24, :]
            zone[:, n - 24:] = np.where(zone[:, n - 24:] >= 0, zone[:, n - 24:], 0) if mx else zone[:, n - 24:]
            poser(a, z, n - 24 if mx else 0, n - 24 if my else 0)
    return a


def main():
    masque, bord = bord_plan()
    for nom, a in {
        "plan": plan(), "masque": masque, "bord": bord, "champ": champ(), "mur": mur(), "cadre": cadre_ecran(),
        "machine": trait(196, 180, e_machine), "engrenages": trait(148, 152, e_engrenages), "ballon": trait(98, 142, e_ballon),
        "locomotive": trait(136, 114, e_locomotive), "regulateur": trait(80, 106, e_regulateur),
    }.items():
        A.ecrire(a, ARBRE + nom + ".png")
    for nom, a in {
        "fenetre_fonte": fenetre(), "couronne": couronne(), "bouton_fonte": bouton(False), "bouton_fonte_presse": bouton(True),
        "bulle_cuir": bulle(), "frise_rouages": frise(), "tuyau": cordon(), "case_fonte": case(False), "case_laiton": case(True),
        "medaillon_dente": medaillon(),
    }.items():
        A.ecrire(a, FENETRE + nom + ".png")
    pal = json.load(open(A.PALETTE))
    pal["assets"] = sorted(set(pal["assets"]) | set(A.ECRITS))
    with open(A.PALETTE, "w") as f:
        json.dump(pal, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(len(A.ECRITS), "images")


if __name__ == "__main__":
    main()
