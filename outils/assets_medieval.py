#!/usr/bin/env python3
"""Habillage du Moyen Âge (demande d'Axel, 24/12 : l'ancien, un tissu sombre quadrillé, ne lui plaisait pas).

Usage : python3 outils/assets_medieval.py   (depuis la racine du projet)
Écrit dans assets/ui/arbre_medieval/ le fond de l'arbre des savoirs :
- tapisserie.png : une « mille-fleurs » vert sombre, jamais répétée (coupée au centre par le jeu),
  plus calme au milieu, là où se lit l'arbre ;
- masque.png et bord.png : le bord de l'étoffe en 9 tranches (coins de MARGE pixels fins), galon de
  garance à rinceaux, tringle et passants en haut, franges en bas ;
- une image par bête ou arbre tissé, posés par branches.json « arbre_motifs » ;
- mur.png et cadre.png : le mur du château et le cadre de chêne autour de l'écran.
Et dans assets/ui/medieval/ les fenêtres : cadre de chêne sculpté, ferrures à fleur de lis, filet d'or,
velours bleu nuit broché ton sur ton ; frises, boutons, cases du sac assortis.
Les images de l'atelier (chene, atelier_parchemin, cadre_ferrure) restent à outils/assets_antiquite.py.
Couleurs : palette de l'Antiquité et du Moyen Âge (data/palettes/antiquite.json).
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

from assets_arbre_grotte import bruit, erode

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTE = os.path.join(RACINE, "data/palettes/antiquite.json")
ARBRE, FENETRE = "ui/arbre_medieval/", "ui/medieval/"
L, H = 1760, 640            # tapisserie, en pixels fins
MARGE, TUILE = 64, 192      # bord de la tapisserie : coins, partie répétée
COIN, MILIEU = 40, 256      # cadre des fenêtres : coins (branches.json « fenetre_coin »), partie répétée

PAL = {}
for _f in ("prehistoire", "antiquite"):
    PAL.update(json.load(open(os.path.join(RACINE, "data/palettes/%s.json" % _f)))["couleurs"])
ECRITS = []


def rgb(nom):
    return tuple(int(PAL[nom][i:i + 2], 16) for i in (0, 2, 4))


def rgba(nom):
    return (*rgb(nom), 255)


def ecrire(img, rel):
    chemin = os.path.join(RACINE, "assets", rel)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    (Image.fromarray(img) if isinstance(img, np.ndarray) else img).save(chemin)
    ECRITS.append(rel)


def vide(l, h):
    return np.zeros((h, l, 4), np.uint8)


def tons(v, noms):
    """Valeur 0..1 en tons nets de la palette (aucune trame)."""
    i = np.clip((v * len(noms)).astype(int), 0, len(noms) - 1)
    return np.array([rgba(n) for n in noms], np.uint8)[i]


def bruit_boucle(l, h, pas, graine):
    """Bruit lisse 0..1 qui se raccorde à lui-même sur l par h."""
    g = np.random.default_rng(graine).random((h // pas, l // pas)).astype(np.float32)
    g = np.tile(g, (3, 3))
    return np.asarray(Image.fromarray(g).resize((l * 3, h * 3), Image.BICUBIC))[h:2 * h, l:2 * l]


# ------------------------------------------------------------------ fleurs de la tapisserie
FEUILLES = [("vegetation_1", "vegetation_2"), ("aiguille_1", "aiguille_2"), ("vegetation_2", "vegetation_3"), ("aiguille_2", "vegetation_3")]
CORPS = [("garance_1", "garance_2", "bronze_5"), ("lin_2", "lin_4", "bronze_4"), ("guede_2", "guede_3", "lin_3"),
         ("bronze_3", "bronze_4", "garance_2"), ("fruit_1", "fruit_2", "lin_3"), ("lin_1", "lin_3", "garance_2")]
SOURD = {"garance_2": "garance_1", "lin_2": "gris_3", "lin_4": "lin_1", "lin_3": "gris_3", "lin_1": "gris_2", "bronze_5": "bronze_3",
         "bronze_4": "bronze_3", "bronze_3": "bronze_2", "guede_3": "guede_2", "guede_2": "guede_1", "fruit_2": "fruit_1",
         "vegetation_3": "vegetation_2", "vegetation_2": "vegetation_1", "aiguille_2": "vegetation_1", "vegetation_1": "vegetation_1"}


def plante(r, sourd):
    """Une touffe fleurie, façon mille-fleurs : tiges courbes, feuilles à deux tons, fleurs de face ou en cloche."""
    im = Image.new("RGBA", (56, 56))
    d = ImageDraw.Draw(im)
    f, c = FEUILLES[r.integers(len(FEUILLES))], CORPS[r.integers(len(CORPS))]
    for _ in range(sourd):
        f, c = [SOURD.get(n, n) for n in f], [SOURD.get(n, n) for n in c]
    genre = r.integers(6)
    base = (28, 50)
    tiges = [r.uniform(-.25, .25)] if genre == 3 else sorted(r.uniform(-.75, .75, r.integers(2, 5)))
    # rosette de feuilles au pied
    for k in range(r.integers(3, 6)):
        a, lo = r.uniform(-1.35, 1.35), r.uniform(6, 11)
        x, y = base[0] + math.sin(a) * lo, base[1] - math.cos(a) * lo * .7
        nx, ny = math.cos(a) * 2.2, math.sin(a) * 2.2
        mx, my = (base[0] + x) / 2, (base[1] + y) / 2
        d.polygon([base, (mx - nx, my - ny), (x, y), (mx + nx, my + ny)], fill=rgba(f[0]))
        d.line([base, (x, y)], fill=rgba(f[1]))
    for a in tiges:
        haut = r.uniform(17, 32)
        pts = [(base[0] + math.sin(a * t) * haut * t, base[1] - haut * t) for t in np.linspace(0, 1, 8)]
        d.line(pts, fill=rgba(f[1]))
        for k in (2, 4, 5):
            s = 1 if (k + int(a * 9)) % 2 else -1
            x, y = pts[k]
            d.polygon([(x, y), (x + s * 3, y - 4), (x + s * 7, y - 3), (x + s * 4, y)], fill=rgba(f[1] if s > 0 else f[0]))
        x, y = map(round, pts[-1])
        if genre in (0, 3):                 # marguerite, grande fleur à cinq ou huit pétales
            n, ra = (8, 4) if genre == 0 else (5, 6)
            q = 1.5 if genre == 0 else 3
            for k in range(n):
                b = k * math.tau / n + .3
                px, py = x + math.cos(b) * ra * .8, y + math.sin(b) * ra * .8
                d.ellipse([px - q, py - q, px + q, py + q], fill=rgba(c[1] if math.sin(b) < .3 else c[0]))
            d.ellipse([x - 1.5, y - 1.5, x + 1.5, y + 1.5], fill=rgba(c[2]))
        elif genre == 1:                    # tulipe, lis
            d.polygon([(x - 4, y - 5), (x - 2, y - 3), (x, y - 7), (x + 2, y - 3), (x + 4, y - 5), (x + 3, y + 1), (x, y + 3), (x - 3, y + 1)], fill=rgba(c[1]))
            d.polygon([(x + 4, y - 5), (x + 3, y + 1), (x, y + 3), (x + 1, y - 2)], fill=rgba(c[0]))
        elif genre == 2:                    # clochettes le long de la tige
            for k in range(3, 8):
                qx, qy = pts[k]
                s = 1 if k % 2 else -1
                d.ellipse([qx + s * 3 - 2, qy - 1, qx + s * 3 + 2, qy + 3], fill=rgba(c[1]))
                d.point([(qx + s * 3, qy + 3)], fill=rgba(c[2]))
        elif genre == 4:                    # œillet dentelé
            for k in range(7):
                b = math.pi + k * math.pi / 6
                d.line([(x, y + 2), (x + math.cos(b) * 6, y + 1 + math.sin(b) * 6)], fill=rgba(c[k % 2]), width=2)
            d.rectangle([x - 1, y + 1, x + 1, y + 4], fill=rgba(f[1]))
        else:                               # baies, fraises
            d.ellipse([x - 3, y - 2, x + 3, y + 4], fill=rgba(c[0]))
            d.ellipse([x - 2, y - 2, x + 1, y + 2], fill=rgba(c[1]))
            d.point([(x - 1, y), (x + 1, y + 2)], fill=rgba(c[2]))
            d.line([(x - 3, y - 2), (x, y - 3), (x + 3, y - 2)], fill=rgba(f[1]))
    return im


def trame(l, h, graine):
    """Duites de la tapisserie : petits traits couchés, plus clairs ou plus sombres."""
    r = np.random.default_rng(graine)
    g = np.repeat(r.random((h, l // 6 + 2)), 6, 1)
    dec = r.integers(0, 6, h)
    return np.stack([np.roll(g[y], dec[y])[:l] for y in range(h)])


def tapisserie():
    """Fond de laine aux nappes de vert sombre, semé de fleurs qui ne se répètent pas."""
    fond = bruit(L, H, 190, 120, 3, 3) * .75 + trame(L, H, 5) * .3 - .02
    a = tons(np.clip(fond * 1.15 - .12, 0, .99), ["vegetation_0", "vegetation_0", "aiguille_1", "aiguille_1", "vegetation_1"])
    im = Image.fromarray(a)
    r = np.random.default_rng(12)
    poses = []
    for _ in range(26000):
        x, y = r.uniform(-10, L + 10), r.uniform(-10, H + 20)
        cote = abs(x - L / 2)
        ecart = 30 if cote > 300 else 40
        if all((x - q[0]) ** 2 + ((y - q[1]) * 1.1) ** 2 > ecart ** 2 for q in poses):
            poses.append((x, y))
    for x, y in sorted(poses, key=lambda q: q[1]):
        # au centre, sous les noms, les fleurs s'éteignent dans le fond
        cote = abs(x - L / 2) + r.uniform(-60, 60)
        sourd = 2 if cote < 230 and r.random() < .6 else 1 if cote < 330 else 0
        p = plante(r, sourd)
        im.alpha_composite(p, (max(0, round(x) - 28), max(0, round(y) - 44)))
    # herbes éparses entre les touffes
    d = ImageDraw.Draw(im)
    for _ in range(900):
        x, y = r.integers(0, L), r.integers(0, H)
        d.line([(x, y), (x + r.integers(-3, 4), y - r.integers(3, 7))], fill=rgba("vegetation_1"))
    # la duite se voit aussi sur les fleurs : un fil sur sept s'éteint
    b = np.asarray(im).copy()
    usure = trame(L, H, 9) > .93
    b[usure] = a[usure]
    return b


# ------------------------------------------------------------------ rinceaux
def rinceau(l, h, periode, tige, feuille, clair, fleurs=(), amplitude=.26, epais=2):
    """Bande de rinceaux répétable sur l : tige ondulante, vrilles, feuilles trilobées, fleurs."""
    im = Image.new("RGBA", (l * 3, h))
    d = ImageDraw.Draw(im)
    m, am = h / 2 - .5, h * amplitude

    def onde(x):
        return m + math.sin(x / periode * math.tau) * am
    d.line([(x, onde(x)) for x in range(-periode, l * 3 + periode)], fill=rgba(tige), width=epais)
    n = 0
    for k in range(-1, 3 * l // periode * 2 + 2):
        x = (k + .5) * periode / 2          # crêtes et creux
        s = 1 if math.sin(x / periode * math.tau) > 0 else -1
        y = onde(x)
        cy = m - s * h * .17
        # vrille qui revient vers l'autre bord
        d.arc([x - h * .3, min(y, cy) - 1, x + h * .3, max(y, cy) + 1], 0, 360, fill=rgba(tige))
        q = h * .15
        if fleurs:
            c = fleurs[n % len(fleurs)]
            for j in range(5):
                b = j * math.tau / 5 + .3
                fx, fy = x + math.cos(b) * q, cy + math.sin(b) * q
                d.ellipse([fx - q * .7, fy - q * .7, fx + q * .7, fy + q * .7], fill=rgba(c[1] if math.sin(b) < .2 else c[0]))
            d.ellipse([x - 1, cy - 1, x + 1, cy + 1], fill=rgba(c[2]))
        else:
            for dx, dy in ((-q, 0), (q, 0), (0, -s * q)):
                d.ellipse([x + dx - q * .8, cy + dy - q * .8, x + dx + q * .8, cy + dy + q * .8], fill=rgba(feuille))
            d.point([(x - q, cy - 1), (x + q, cy - 1), (x, cy - s * q - 1), (x, cy)], fill=rgba(clair))
        # feuilles de part et d'autre
        for e in (-1, 1):
            fx = x + e * periode * .2
            fy = onde(fx)
            t = s * h * .2
            d.polygon([(fx, fy), (fx + e * 2, fy + t), (fx + e * 5, fy + t * 1.1), (fx + e * 4, fy)], fill=rgba(feuille))
            d.line([(fx, fy), (fx + e * 4, fy + t)], fill=rgba(clair))
        n += 1
    return np.asarray(im)[:, l:2 * l].copy()


def poser(a, b, x, y):
    """Pose l'image b sur a (transparence nette), coupée aux bords."""
    x, y = int(x), int(y)
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(a.shape[1], x + b.shape[1]), min(a.shape[0], y + b.shape[0])
    if x1 <= x0 or y1 <= y0:
        return
    s = b[y0 - y:y1 - y, x0 - x:x1 - x]
    m = s[..., 3] > 0
    a[y0:y1, x0:x1][m] = s[m]


def lis(taille, clair, moyen, sombre):
    """Fleur de lis en relief, symétrique."""
    n = 16
    t = taille / 24 * n
    im = Image.new("L", (round(24 * t) // 1, round(28 * t)), 0)
    d = ImageDraw.Draw(im)

    def p(*pts):
        return [(x * t, y * t) for x, y in pts]
    d.polygon(p((12, 0), (15, 5), (15.5, 9), (13.5, 16), (10.5, 16), (8.5, 9), (9, 5)), fill=255)
    for s in (0, 1):
        q = [(9.5, 16), (8, 11), (5, 8.2), (2, 8.5), (.3, 11.5), (1.3, 15), (4, 15.6), (3.6, 13), (5, 12), (6.5, 13.4), (7.5, 16)]
        d.polygon(p(*[(24 - x if s else x, y) for x, y in q]), fill=255)
        q = [(11, 18), (7, 21), (6, 24), (9, 23.5), (11.5, 21)]
        d.polygon(p(*[(24 - x if s else x, y) for x, y in q]), fill=255)
    d.polygon(p((10.8, 18), (13.2, 18), (13, 25), (12, 28), (11, 25)), fill=255)
    d.rounded_rectangle([6 * t, 16 * t, 18 * t, 18.6 * t], radius=t, fill=255)
    l, h = round(taille), round(taille * 28 / 24)
    m = np.asarray(im.resize((l, h), Image.BOX)) > 120
    return relief(m, clair, moyen, sombre)


def relief(m, clair, moyen, sombre):
    """Bombe une silhouette : arête claire en haut à gauche, ombre en bas à droite."""
    a = vide(m.shape[1], m.shape[0])
    p = np.pad(m, 1)
    a[m] = rgba(moyen)
    a[m & ~(p[2:, 1:-1] & p[1:-1, 2:])] = rgba(sombre)
    a[m & ~(p[:-2, 1:-1] & p[1:-1, :-2])] = rgba(clair)
    return a


def cercle(t, r0, noms):
    """Bossette ronde de t pixels, tons du haut-gauche au bas-droite."""
    y, x = np.mgrid[0:t, 0:t] - (t - 1) / 2
    r = np.hypot(x, y)
    a = tons(np.clip(.5 + (x + y) / (r0 * 3), 0, .99), noms)
    a[r > r0] = 0
    return a


# ------------------------------------------------------------------ bord de la tapisserie
FLEURS_GALON = [("lin_2", "lin_4", "garance_1"), ("guede_2", "guede_3", "lin_4"), ("bronze_3", "bronze_5", "garance_1")]


def bord_tapisserie():
    n, b = MARGE * 2 + TUILE, 26
    haut, cote, bas = 10, 7, 13             # place de la tringle, des côtés, des franges
    a, m = vide(n, n), np.zeros((n, n), bool)
    t = np.arange(n) / TUILE * math.tau
    og, od = np.sin(t * 2 + 1) * 1.2 + np.sin(t * 5), np.sin(t * 2 + 3) * 1.2 + np.sin(t * 3)
    ob = np.sin(t * 2) * 1.2 + np.sin(t * 3 + 2) * .8
    y, x = np.mgrid[0:n, 0:n]
    # les coins gardent la même onde que la partie répétée, tout se raccorde
    m = (x >= cote + np.round(og)[:, None]) & (x < n - cote + np.round(od)[:, None]) & (y >= haut) & (y < n - bas + np.round(ob)[None, :])
    # ombre douce de l'étoffe pendue, le long du galon
    dist = np.minimum.reduce([x - cote, n - 1 - cote - x, y - haut, n - 1 - bas - y])
    a[m & (dist < b + 5)] = rgba("vegetation_0")
    # galon de garance entre deux filets d'or
    laine = trame(n, n, 21)
    g = m & (dist < b)
    a[g] = tons(np.where(laine > .8, .9, .3), ["garance_1", "ocre_rouge_1"])[g]
    for k, ton in ((0, "bronze_2"), (1, "bronze_4"), (2, "bronze_3"), (b - 3, "bronze_3"), (b - 2, "bronze_4"), (b - 1, "bronze_2")):
        a[m & (dist == k)] = rgba(ton)
    a[m & (dist <= 0)] = rgba("bronze_2")
    bande = rinceau(TUILE, b - 8, 48, "bronze_4", "vegetation_3", "vegetation_4", FLEURS_GALON)
    k = 4
    for i in (0, 1, 2):
        d0 = MARGE + (i - 1) * TUILE
        for img, px, py in ((bande, d0, haut + k), (bande[::-1], d0, n - bas - b + k)):
            zone = a[:, cote + b + 2:n - cote - b - 2]
            poser(zone, img, px - (cote + b + 2), py)
        droite = np.rot90(bande)
        zone = a[haut + b + 2:n - bas - b - 2]
        poser(zone, droite, cote + k, d0 - (haut + b + 2))
        poser(zone, droite[:, ::-1], n - cote - b + k, d0 - (haut + b + 2))
    # un carreau brodé d'une fleur de lis à chaque coin
    fl = lis(16, "bronze_5", "bronze_4", "bronze_2")
    for cx in (cote, n - cote - b):
        for cy in (haut, n - bas - b):
            q = a[cy + 2:cy + b - 2, cx + 2:cx + b - 2]
            q[:] = rgba("guede_1")
            q[[0, -1]] = q[:, [0, -1]] = rgba("bronze_3")
            poser(a, fl, cx + (b - fl.shape[1]) // 2, cy + (b - fl.shape[0]) // 2)
    # franges : mèches d'or et de lin qui pendent
    r = np.random.default_rng(4)
    long_ = np.tile(r.integers(6, 10, TUILE), 3)[TUILE - MARGE:][:n]
    for xx in range(cote + 1, n - cote - 1):
        y0 = n - bas + round(ob[xx])
        if xx % 4 != 3:
            a[y0:min(n - 1, y0 + long_[xx - xx % 4])
              , xx] = rgba(("bronze_4", "bronze_3", "bronze_2")[xx % 4])
    # tringle de fer et passants de laine
    for k, ton in enumerate(("brun_1", "gris_4", "gris_3", "gris_2", "brun_1")):
        a[2 + k, 3:n - 3] = rgba(ton)
    for i in range(-2, 12):
        x0 = MARGE + i * 32 + 10
        if cote < x0 and x0 + 12 < n - cote:
            a[0:haut + 1, x0:x0 + 12] = rgba("garance_1")
            a[0:haut + 1, x0 + 1:x0 + 3] = rgba("garance_2")
            a[0:haut + 1, [x0, x0 + 11]] = rgba("ocre_rouge_1")
            a[5:7, x0 + 5:x0 + 7] = rgba("bronze_4")
    for x0 in (0, n - 9):
        poser(a, cercle(9, 4.4, ["gris_5", "gris_4", "gris_3", "gris_2"]), x0, 0)
    masque = vide(n, n)
    masque[m] = rgba("brun_1")
    return masque, a


def champ():
    """Le milieu uni de la tapisserie, sans fleurs, où se lisent les savoirs (Axel, 24/12) : 9 tranches,
    coins de 32 ; laine vert nuit à peine tramée, cernée d'un filet d'or et d'un fil de garance."""
    n, c = 32 * 2 + TUILE, 32
    i = (np.arange(n) - c) % TUILE
    laine = trame(TUILE, TUILE, 31)[i][:, i]
    a = tons(np.where(laine > .86, .9, .2), ["vegetation_0", "aiguille_1"])
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x, y, n - 1 - x, n - 1 - y])
    # coins rentrants, comme un cartouche brodé
    coin = np.minimum(x, n - 1 - x) + np.minimum(y, n - 1 - y) * 1j
    creux = np.hypot(coin.real, coin.imag) - 14
    dist = np.floor(np.minimum(dist, creux)).astype(int)
    for k, ton in enumerate(("brun_1", "bronze_2", "bronze_4", "bronze_3", "brun_1", "garance_1", "ocre_rouge_1", "brun_1")):
        a[dist == k] = rgba(ton)
    a[dist < 0] = 0
    return a


# ------------------------------------------------------------------ bêtes et arbres tissés
def tisse(chemin, boite, hauteur, miroir, rampe, contour="brun_1", graine=1):
    """Un dessin du jeu passé au métier : quatre ou cinq laines, hachures couchées entre les tons."""
    im = Image.open(os.path.join(RACINE, "assets", chemin)).convert("RGBA")
    im = im.crop(boite) if boite else im
    im = im.crop(im.getbbox())
    k = hauteur / im.height
    im = im.resize((round(im.width * k), hauteur), Image.LANCZOS if k < 1 else Image.NEAREST)
    if miroir:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    s = np.asarray(im).astype(np.float32)
    l, h = (s.shape[1] + 7) // 4 * 4, (s.shape[0] + 7) // 4 * 4
    m, v = np.zeros((h, l), bool), np.zeros((h, l), np.float32)
    m[2:2 + s.shape[0], 2:2 + s.shape[1]] = s[..., 3] > 128
    v[2:2 + s.shape[0], 2:2 + s.shape[1]] = s[..., :3] @ np.array([.3, .59, .11], np.float32) / 255
    bas, haut = np.percentile(v[m], (6, 96))
    v = np.clip((v - bas) / (haut - bas), 0, 1)
    v = v + (trame(l, h, graine) - .5) * .16
    a = tons(np.clip(v, 0, .99), rampe)
    a[~m] = 0
    a[m & ~erode(np.pad(m, 1), 1)[1:-1, 1:-1]] = rgba(contour)
    return a


def licorne():
    """Le cheval du jeu en laine blanche, la corne torsadée et la crinière bouclée en plus."""
    a = tisse("sprites/cheval_pl.png", (0, 0, 104, 104), 104, False, ["gris_3", "lin_2", "lin_3", "lin_4", "lin_4"], "brun_2", 3)
    b = vide(a.shape[1] + 28, a.shape[0] + 36)
    poser(b, a, 0, 36)
    # la corne part du front, juste devant l'oreille
    ys, xs = np.nonzero(a[..., 3])
    tete = xs > xs.max() - 26
    x0 = xs.max() - 15
    y0 = 36 + ys[tete & (np.abs(xs - x0) < 2)].min() + 2
    im = Image.fromarray(b)
    d = ImageDraw.Draw(im)
    x1, y1 = x0 + 19, y0 - 38
    d.polygon([(x0 - 4, y0), (x1, y1 - 2), (x0 + 5, y0 + 4)], fill=rgba("brun_2"))
    d.polygon([(x0 - 2, y0), (x1, y1), (x0 + 3, y0 + 2)], fill=rgba("bronze_5"))
    for k in range(6):
        t = k / 6.5
        x, y, w = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 3.4 * (1 - t)
        d.line([(x - w * .7, y - 1), (x + w, y + 2)], fill=rgba("bronze_3"))
    return np.asarray(im)


def etendre(a):
    """Ramène l'image aux multiples de 4 pixels (grille des assets)."""
    ys, xs = np.nonzero(a[..., 3])
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    b = vide((a.shape[1] + 3) // 4 * 4, (a.shape[0] + 3) // 4 * 4)
    poser(b, a, 0, b.shape[0] - a.shape[0])
    return b


# ------------------------------------------------------------------ bois, pierre
def chene(l, h, graine, couche=True, noms=("brun_2", "roux_2", "terre_1", "roux_3", "terre_2")):
    """Fil du chêne : veines longues et serrées, un nœud par-ci par-là. Se raccorde dans les deux sens."""
    if not couche:
        return np.rot90(chene(h, l, graine, True, noms)).copy()
    y, x = np.mgrid[0:h, 0:l]
    ond = bruit_boucle(l, h, max(8, min(l, h) // 4), graine)
    r = np.random.default_rng(graine)
    fil = r.random((h, 1)) * .5 + np.roll(r.random((h, 1)), 1) * .25
    cle = (y + np.round((ond - .5) * 7)).astype(int) % h
    v = fil[cle, 0] + ond * .35 + (np.repeat(r.random((h, l // 8 + 1)), 8, 1)[:, :l] - .5) * .16
    return tons(np.clip(v - .05, 0, .99), noms)


def mur():
    """Mur de château : assises de hauteurs inégales, pierres de largeurs inégales, mousse aux joints."""
    l, h = 512, 256
    r = np.random.default_rng(17)
    v = bruit_boucle(l, h, 8, 1) * .3 + bruit_boucle(l, h, 32, 2) * .25 + r.random((h, l)) * .08
    y = 0
    joint = np.zeros((h, l), bool)
    for haut in (38, 30, 44, 34, 40, 28, 42):
        x = x0 = int(r.integers(0, 60))
        while x < x0 + l:
            w = int(r.integers(44, 92))
            if x0 + l - x - w < 40:
                w = x0 + l - x
            xs = (np.arange(w) + x) % l
            yy, xx = np.mgrid[0:haut, 0:w]
            # coins arrondis, arêtes usées
            ex, ey = np.minimum(xx, w - 1 - xx), np.minimum(yy, haut - 1 - yy)
            use = bruit(w, haut, 9, 7, int(r.integers(9999))) * 2.6
            dd = np.minimum(np.minimum(ex, ey), (ex + ey) * .7 - 1.5) - use
            z = np.ix_(np.arange(y, y + haut), xs)
            b = v[z] + r.uniform(-.1, .13)
            b[(dd < 2) & (yy < haut / 2)] += .16
            b[(dd < 2) & (yy >= haut / 2)] -= .15
            v[z] = b
            joint[z] = dd < 0
            x += w
        y += haut
    a = tons(np.clip(v * 1.05 + .06, 0, .99), ["brun_1", "gris_1", "gris_1", "gris_2", "gris_2", "gris_3", "gris_4"])
    a[joint] = rgba("brun_1")
    mousse = joint | np.roll(joint, 1, 0) | np.roll(joint, -1, 0)
    a[mousse & (bruit_boucle(l, h, 16, 6) > .66)] = rgba("vegetation_1")
    a[joint & (bruit_boucle(l, h, 16, 6) > .74)] = rgba("vegetation_2")
    return a


def moulure(a, x0, y0, x1, y1, profils):
    """Filets concentriques : [(retrait, ton haut-gauche, ton bas-droite)]."""
    d = ImageDraw.Draw(a)
    for k, clair, sombre in profils:
        b = (x0 + k, y0 + k, x1 - k, y1 - k)
        d.line([(b[0], b[3]), (b[0], b[1]), (b[2], b[1])], fill=rgba(clair))
        d.line([(b[2], b[1]), (b[2], b[3]), (b[0], b[3])], fill=rgba(sombre))


def ferrure(t):
    """Coin de fer forgé, percé en trèfle, terminé en feuilles vers les deux côtés, bossette d'or."""
    n = 8
    im = Image.new("L", (t * n, t * n), 0)
    d = ImageDraw.Draw(im)

    def rond(x, y, r):
        d.ellipse([(x - r) * n, (y - r) * n, (x + r) * n, (y + r) * n], fill=255)
    for s in (0, 1):
        def q(x, y):
            return ((y, x) if s else (x, y))
        d.polygon([tuple(c * n for c in q(*p)) for p in ((3, 1.5), (20, 5), (29, 8), (29, 13), (20, 16), (3, 20))], fill=255)
        rond(*q(29, 5.4), 3.2)
        rond(*q(29, 15.6), 3.2)
        d.polygon([tuple(c * n for c in q(*p)) for p in ((28, 7), (39, 10.5), (28, 14))], fill=255)
    rond(11, 11, 11)
    rond(20, 20, 4.4)
    m = np.asarray(im.resize((t, t), Image.BOX)) > 120
    a = relief(m, "gris_4", "gris_2", "brun_1")
    a[m & ~erode(np.pad(m, 1), 1)[1:-1, 1:-1] & (np.add.outer(np.arange(t), np.arange(t)) > t)] = rgba("brun_1")
    for x, y in ((29, 10), (10, 29)):
        poser(a, cercle(4, 2, ["bronze_5", "bronze_4", "bronze_2"]), x - 6, y - 2) if x > y else poser(a, cercle(4, 2, ["bronze_5", "bronze_4", "bronze_2"]), x - 2, y - 6)
    poser(a, cercle(17, 8.4, ["brun_1"]), 3, 3)
    poser(a, cercle(15, 7.4, ["bronze_5", "bronze_4", "bronze_4", "bronze_3", "bronze_2"]), 4, 4)
    poser(a, cercle(11, 5.2, ["garance_2", "garance_2", "garance_1", "ocre_rouge_1"]), 6, 6)
    poser(a, cercle(3, 1.3, ["ocre_rouge_4"]), 8, 8)
    return a


def velours(l, h, graine):
    """Velours bleu nuit broché ton sur ton : grands rameaux libres, sans grille ; se raccorde."""
    im = Image.new("L", (l, h), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(graine)
    poses = []
    for _ in range(4000):
        x, y = r.uniform(0, l), r.uniform(0, h)
        if all(min(abs(x - p), l - abs(x - p)) ** 2 + min(abs(y - q), h - abs(y - q)) ** 2 > 70 ** 2 for p, q in poses):
            poses.append((x, y))
    for x, y in poses:
        a0, s = r.uniform(0, 6.28), r.choice([-1, 1])
        for ox in (-l, 0, l):
            for oy in (-h, 0, h):
                pts = []
                for k in range(34):                 # volute qui s'enroule
                    t = k / 33
                    ra = 33 * (1 - t * .86)
                    b = a0 + s * t * 7.4
                    pts.append((x + ox + math.cos(b) * ra, y + oy + math.sin(b) * ra))
                d.line(pts, fill=255, width=2)
                for k in range(1, 27, 4):
                    (px, py), b = pts[k], a0 + s * k / 33 * 7.4
                    e = b + (.5 if k % 8 == 1 else 3.6) * s
                    lo = 11 * (1 - k / 45)
                    fx, fy = px + math.cos(e) * lo, py + math.sin(e) * lo
                    nx, ny = -math.sin(e) * lo * .42, math.cos(e) * lo * .42
                    mx, my = (px + fx) / 2, (py + fy) / 2
                    d.polygon([(px, py), (mx + nx, my + ny), (fx, fy), (mx - nx, my - ny)], fill=255)
                px, py = pts[-1]
                d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=255)
    m = np.asarray(im) > 0
    a = vide(l, h)
    a[:] = rgba("guede_1")
    a[m] = rgba("nuit_bleue_2")
    return a


def fenetre():
    """Panneau des fenêtres, 9 tranches : chêne sculpté de rinceaux, filet d'or, velours."""
    n = COIN * 2 + MILIEU
    e, b = 5, 17                    # retrait du cadre (les ferrures dépassent), largeur du chêne
    a = vide(n, n)
    # le cadre dépasse les coins de rien ; tout se répète sur MILIEU
    fond = np.tile(velours(MILIEU, MILIEU, 8), (3, 3, 1))[MILIEU - COIN:][:n, MILIEU - COIN:][:, :n]
    a[e:n - e, e:n - e] = fond[e:n - e, e:n - e]
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x - e, n - 1 - e - x, y - e, n - 1 - e - y])
    bois_h = np.tile(chene(MILIEU, 32, 5, True), (n // 32 + 1, 3, 1))[:n, MILIEU - COIN:][:, :n]
    bois_v = np.tile(chene(32, MILIEU, 6, False), (3, n // 32 + 1, 1))[MILIEU - COIN:][:n, :n]
    couche = np.minimum(y - e, n - 1 - e - y) <= np.minimum(x - e, n - 1 - e - x)
    c = (dist >= 0) & (dist < b)
    a[c] = np.where(couche[..., None], bois_h, bois_v)[c]
    # gorge sombre où court le rinceau sculpté
    g = (dist >= 3) & (dist < b - 3)
    a[g] = rgba("roux_1")
    bande = rinceau(MILIEU, b - 6, 32, "terre_3", "terre_3", "sable_1", (), .22, 2)
    ombre = bande.copy()
    ombre[ombre[..., 3] > 0] = rgba("brun_1")
    for i in (-1, 0, 1):
        for img, dec in ((ombre, 1), (bande, 0)):
            d0 = COIN + i * MILIEU + dec
            zone = a[:, e + b:n - e - b]
            poser(zone, img, d0 - (e + b), e + 3 + dec)
            poser(zone, img[::-1], d0 - (e + b), n - e - b + 3 + dec)
            zone = a[e + b:n - e - b]
            v = np.rot90(img)
            poser(zone, v, e + 3 + dec, d0 - (e + b))
            poser(zone, v[:, ::-1], n - e - b + 3 + dec, d0 - (e + b))
    im = Image.fromarray(a)
    moulure(im, e, e, n - 1 - e, n - 1 - e, [(0, "brun_2", "brun_1"), (1, "terre_3", "roux_2"), (2, "roux_2", "terre_2"), (b - 3, "roux_1", "terre_3"),
            (b - 2, "terre_2", "roux_3"), (b - 1, "brun_1", "brun_1"), (b, "bronze_3", "bronze_5"), (b + 1, "bronze_4", "bronze_3"), (b + 2, "brun_1", "nuit_1"), (b + 3, "nuit_1", "nuit_1")])
    a = np.asarray(im).copy()
    a[(dist == b + 4) & ((x + y) % 2 == 0)] = rgba("nuit_1")
    f = ferrure(COIN)
    for my in (0, 1):
        for mx in (0, 1):
            q = f[::-1] if my else f
            q = q[:, ::-1] if mx else q
            z = a[n - COIN:, :] if my else a[:COIN, :]
            poser(z, q, n - COIN if mx else 0, 0)
    return a


def couronne():
    """Fronton sculpté au milieu du haut des fenêtres : écu d'azur à la fleur de lis entre deux feuilles d'acanthe."""
    l, h = 84, 32
    n = 8
    im = Image.new("L", (l * n, h * n), 0)
    d = ImageDraw.Draw(im)
    for s in (0, 1):
        def q(*pts):
            return [((l - x if s else x) * n, y * n) for x, y in pts]
        d.polygon(q((30, 5), (22, 4), (18, 8), (12, 7), (9, 11), (4, 11), (0, 15), (6, 16), (9, 20), (14, 18), (18, 22), (23, 19), (30, 22)), fill=255)
    m = np.asarray(im.resize((l, h), Image.BOX)) > 120
    a = relief(m, "bronze_5", "bronze_3", "bronze_2")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for s in (0, 1):                        # nervures des feuilles
        def q(*pts):
            return [(l - 1 - x if s else x, y) for x, y in pts]
        d.line(q((3, 14), (14, 12), (30, 13)), fill=rgba("bronze_2"))
        for x in (10, 16, 22):
            d.line(q((x + 4, 12), (x, 8)), fill=rgba("bronze_4"))
            d.line(q((x + 4, 14), (x, 18)), fill=rgba("bronze_2"))
    ecu = [(29, 1), (54, 1), (54, 16), (51, 23), (42, 30), (41, 30), (32, 23), (29, 16)]
    d.polygon(ecu, fill=rgba("bronze_4"), outline=rgba("brun_1"))
    ecu2 = [(32, 4), (51, 4), (51, 15), (48, 21), (42, 26), (41, 26), (35, 21), (32, 15)]
    d.polygon(ecu2, fill=rgba("guede_2"), outline=rgba("bronze_2"))
    d.line([(33, 5), (33, 15)], fill=rgba("guede_3"))
    d.line([(30, 2), (53, 2)], fill=rgba("bronze_5"))
    a = np.asarray(im).copy()
    fl = lis(15, "bronze_5", "bronze_5", "bronze_3")
    poser(a, fl, 34, 6)
    # cerne pour détacher le tout du bois
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    a[~m & (p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2])] = rgba("brun_1")
    return a


def cadre_ecran():
    """Cadre de chêne autour de l'arbre (coins de 24 pixels fins, 96 répétés)."""
    n, b = 24 * 2 + 96, 11
    a = vide(n, n)
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x, n - 1 - x, y, n - 1 - y])
    bois_h = np.tile(chene(96, 24, 15), (n // 24 + 1, 3, 1))[:n, 72:72 + n]
    bois_v = np.tile(chene(24, 96, 16, False), (3, n // 24 + 1, 1))[72:72 + n, :n]
    couche = np.minimum(y, n - 1 - y) <= np.minimum(x, n - 1 - x)
    c = dist < b
    a[c] = np.where(couche[..., None], bois_h, bois_v)[c]
    im = Image.fromarray(a)
    moulure(im, 0, 0, n - 1, n - 1, [(0, "brun_1", "brun_1"), (1, "terre_3", "roux_2"), (7, "roux_1", "terre_3"), (8, "bronze_3", "bronze_5"), (9, "bronze_4", "bronze_3"), (10, "brun_1", "brun_1")])
    a = np.asarray(im).copy()
    f = ferrure(40)[:24, :24]
    for my in (0, 1):
        for mx in (0, 1):
            q = f[::-1] if my else f
            q = q[:, ::-1] if mx else q
            poser(a, q, n - 24 if mx else 0, n - 24 if my else 0)
    return a


def bouton(presse):
    """Bouton : planchette de chêne veinée, chant éclairé, filet d'or ; enfoncé, il s'assombrit."""
    n = 80
    a = vide(n, n)
    noms = ("brun_1", "brun_2", "roux_1") if presse else ("peau_1", "roux_2", "roux_2", "roux_2", "terre_1")
    bois = np.roll(np.tile(chene(64, 64, 25, True, noms), (2, 2, 1)), (8, 8), (0, 1))[:n, :n]
    im = Image.new("L", (n, n), 0)
    ImageDraw.Draw(im).rounded_rectangle([0, 0, n - 1, n - 1], radius=5, fill=255)
    m = np.asarray(im) > 0
    a[m] = bois[m]
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=5, outline=rgba("brun_1"))
    d.rounded_rectangle([1, 1, n - 2, n - 2], radius=4, outline=rgba("bronze_4" if presse else "bronze_2"))
    d.rounded_rectangle([2, 2, n - 3, n - 3], radius=3, outline=rgba("brun_1" if presse else "roux_1"))
    if not presse:
        d.line([(5, 1), (n - 6, 1)], fill=rgba("bronze_4"))
        d.line([(1, 5), (1, n - 6)], fill=rgba("bronze_3"))
        d.line([(4, 3), (n - 5, 3)], fill=rgba("terre_2"))
        d.line([(4, n - 3), (n - 5, n - 3)], fill=rgba("brun_1"))
    for x in (4, n - 6):
        for y in (4, n - 6):
            d.rectangle([x, y, x + 1, y + 1], fill=rgba("bronze_3"))
            d.point([(x, y)], fill=rgba("bronze_5"))
    return im


def bulle():
    """Infobulle : bleu uni, filet d'or."""
    n = 80
    im = Image.new("RGBA", (n, n), rgba("guede_1"))
    d = ImageDraw.Draw(im)
    for k, c in ((0, "brun_1"), (1, "bronze_4"), (2, "bronze_2"), (3, "nuit_1")):
        d.rectangle([k, k, n - 1 - k, n - 1 - k], outline=rgba(c))
    for x, y in ((0, 0), (n - 1, 0), (0, n - 1), (n - 1, n - 1)):
        d.point([(x, y)], fill=(0, 0, 0, 0))
    return im


def frise():
    """Sous les titres : rinceau d'or aux fleurs de garance et d'azur (64 pixels fins répétés)."""
    a = vide(64, 12)
    r = rinceau(64, 12, 32, "bronze_3", "bronze_4", "bronze_5", (("garance_1", "garance_2", "bronze_5"), ("guede_2", "guede_3", "lin_4")), .24, 1)
    poser(a, r, 0, 0)
    return a


def cordon():
    """Séparation verticale : galon d'or tressé."""
    a = vide(8, 16)
    for y in range(16):
        for x in range(1, 7):
            k = (y + (x if y % 16 < 8 else -x)) % 8
            a[y, x] = rgba(("bronze_5", "bronze_4", "bronze_4", "bronze_3", "bronze_3", "bronze_2", "bronze_1", "bronze_1")[k])
    a[:, [0, 7]] = rgba("nuit_1")
    return a


def case(choisie):
    """Case du sac : creux de velours dans un chant de chêne ; choisie, le chant est d'or."""
    n = 32
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, n - 1, n - 1], radius=4, fill=rgba("brun_1"))
    haut, bas = ("bronze_5", "bronze_4") if choisie else ("terre_3", "terre_1")
    d.rounded_rectangle([1, 1, n - 2, n - 2], radius=3, fill=rgba(bas))
    d.line([(4, 1), (n - 5, 1)], fill=rgba(haut))
    d.line([(1, 4), (1, n - 5)], fill=rgba(haut))
    d.rounded_rectangle([3, 3, n - 4, n - 4], radius=2, fill=rgba("nuit_1"))
    d.rectangle([5, 5, n - 5, n - 5], fill=rgba("guede_1" if choisie else "nuit_2"))
    return im


def main():
    masque, bord = bord_tapisserie()
    for nom, a in {
        "tapisserie": tapisserie(), "masque": masque, "bord": bord, "champ": champ(), "mur": mur(), "cadre": cadre_ecran(),
        "licorne": etendre(licorne()),
        "cerf": etendre(tisse("sprites/cerf_pl.png", (0, 0, 104, 104), 112, True, ["bronze_1", "roux_3", "roux_4", "bronze_4", "bronze_5"], graine=5)),
        "lapin": etendre(tisse("sprites/lapin_pl.png", (0, 0, 28, 28), 30, False, ["gris_3", "lin_2", "lin_3", "lin_4"], graine=6)),
        "lievre": etendre(tisse("sprites/lievre_desert_pl.png", (0, 0, 36, 36), 34, True, ["roux_2", "roux_4", "bronze_4", "bronze_5"], graine=7)),
        "heron": etendre(tisse("sprites/heron_pl.png", (0, 0, 42, 40), 56, True, ["guede_1", "guede_3", "lin_3", "lin_4"], graine=8)),
    }.items():
        ecrire(a, ARBRE + nom + ".png")
    f = fenetre()
    ecrire(f, FENETRE + "fenetre_sculptee.png")
    ecrire(couronne(), FENETRE + "couronne.png")
    ecrire(bouton(False), FENETRE + "bouton_chene.png")
    ecrire(bouton(True), FENETRE + "bouton_chene_presse.png")
    ecrire(bulle(), FENETRE + "bulle_velours.png")
    ecrire(frise(), FENETRE + "frise_rinceau.png")
    ecrire(cordon(), FENETRE + "cordon_or.png")
    ecrire(case(False), FENETRE + "case_chene.png")
    ecrire(case(True), FENETRE + "case_or.png")
    pal = json.load(open(PALETTE))
    pal["assets"] = sorted(set(pal["assets"]) | set(ECRITS))
    with open(PALETTE, "w") as f:
        json.dump(pal, f, ensure_ascii=False, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
