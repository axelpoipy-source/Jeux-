#!/usr/bin/env python3
"""Habillage de l'ère moderne : l'Art déco. Laque bleu nuit à grands éventails, chrome en gradins, filets de laiton,
une ampoule allumée au fronton ; l'arbre des savoirs est une affiche de voyage crème, dans un hall lambrissé.

Usage : python3 outils/assets_deco.py   (depuis la racine du projet)
Écrit dans assets/ui/arbre_moderne/ (affiche, son bord, ses vignettes, le mur, le cadre d'écran) et assets/ui/moderne/
(fenêtres, frises, boutons, cases, médaillon, cadran, calendrier, niche, rebut, fond des bâtiments), plus le socle
de assets/ui/voisins/. L'atelier est peint par outils/atelier_ages.py moderne.
Rien n'est quadrillé (Axel, 24/12). Couleurs : préhistoire, Antiquité et data/palettes/moderne.json.
Les fonctions « annexes » et « declarer » servent aussi à outils/assets_orbite.py (le futur).
"""
import bisect
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

import assets_medieval as A
from assets_medieval import COIN, H, L, MARGE, MILIEU, TUILE, bruit_boucle, cercle, chene, etendre, moulure, poser, relief, rgba, tons, vide
from assets_arbre_grotte import bruit
from assets_victorien import N, forme

ARBRE, FENETRE = "ui/arbre_moderne/", "ui/moderne/"
PALETTES = os.path.join(A.RACINE, "data", "palettes")
for _n in ("moderne", "futur"):
    A.PAL.update(json.load(open(os.path.join(PALETTES, _n + ".json"), encoding="utf-8"))["couleurs"])
LAITON = ["laiton_4", "laiton_4", "laiton_3", "laiton_2", "laiton_1"]
CHROME = ["alu_3", "alu_2", "acier_5", "acier_4", "acier_3"]
CLAIR = ["lampe_3", "lampe_2", "lampe_2", "lampe_1"]


# ------------------------------------------------------------------ ce qui sert aux deux habillages
def declarer(rels):
    """Inscrit chaque image dans les palettes dont elle emploie une couleur propre (tests/test_assets.gd)."""
    for nom in ("antiquite", "moderne", "futur"):
        chemin = os.path.join(PALETTES, nom + ".json")
        brut = open(chemin, encoding="utf-8").read()
        d = json.loads(brut)
        siennes = {tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in d["couleurs"].values()}
        for rel in rels:
            a = np.asarray(Image.open(os.path.join(A.RACINE, "assets", rel)).convert("RGBA"))
            vues = {tuple(c) for c in np.unique(a[a[..., 3] > 0][:, :3], axis=0).tolist()}
            if vues & siennes and rel not in d["assets"]:
                bisect.insort(d["assets"], rel)         # à son rang, sans remanier le reste de la liste
        with open(chemin, "w", encoding="utf-8") as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=2) + ("\n" if brut.endswith("\n") else ""))


def neuf_tranches(fond, poutre, cote, b, e=5):
    """Panneau des fenêtres : « fond » (tuile de MILIEU), cadre de « b » pixels fait de « poutre(dist) » et, sur chaque
    côté, d'une bande « cote » (MILIEU de long) ; la lumière vient toujours du haut à gauche."""
    n = COIN * 2 + MILIEU
    a = vide(n, n)
    f = np.tile(fond, (3, 3, 1))[MILIEU - COIN:][:n, MILIEU - COIN:][:, :n]
    a[e:n - e, e:n - e] = f[e:n - e, e:n - e]
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x - e, n - 1 - e - x, y - e, n - 1 - e - y])
    haut = np.minimum(x, y) <= np.minimum(n - 1 - x, n - 1 - y)
    for k, (clair, sombre) in enumerate(poutre):
        a[(dist == k) & haut] = rgba(clair)
        a[(dist == k) & ~haut] = rgba(sombre)
    if cote is not None:
        r = (b - cote.shape[0]) // 2
        for i in (-1, 0, 1):
            d0 = COIN + i * MILIEU - e - b
            z = a[:, e + b:n - e - b]
            poser(z, cote, d0, e + r)
            poser(z, cote, d0, n - e - b + r)
            z = a[e + b:n - e - b]
            v = np.transpose(cote, (1, 0, 2))
            poser(z, v, e + r, d0)
            poser(z, v, n - e - b + r, d0)
    return a


def coins(a, f):
    n, t = a.shape[0], f.shape[0]
    for my in (0, 1):
        for mx in (0, 1):
            q = f[::-1] if my else f
            poser(a, q[:, ::-1] if mx else q, n - t if mx else 0, n - t if my else 0)
    return a


def contourer(a, nom):
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    a[~m & (p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2])] = rgba(nom)
    return a


def annexes(age, cadran, rivets, encre, rebut, mur, liseres, vignette, socle):
    """Cadran des saisons, calendrier, rebut, niche de la tenue, fond des bâtiments et socle, par les outils communs."""
    import assets_cadran as K
    import assets_reserve as R
    import assets_tenue as T
    import assets_vignettes as V
    import assets_voisins as O
    ecrits = []

    def ecrire(im, rel):
        A.ecrire(im, rel)
        ecrits.append(rel)
    chemin = "ui/%s/cadran_saisons.png" % age
    K.COULEURS.update(A.PAL)
    K.AGES[chemin], K.RIVETS[chemin], K.ENCRE_SIGNES[chemin] = cadran, rivets, encre
    ecrits += K.faire(chemin)
    A.ECRITS.extend(ecrits)
    R.P.update({n: rgba(n) for n in A.PAL})
    t = R.Toile(R.P, 28, 28)
    rebut(t)
    t.contour()
    ecrire(t.img, "ui/%s/rebut.png" % age)
    T.P.update({n: rgba(n) for n in A.PAL})
    T.MURS[age], T.CADRES[age] = mur, liseres
    ecrire(T.niche(age).img, "ui/%s/tenue_niche.png" % age)
    V.PAL.update({n: rgba(n) for n in A.PAL})
    ecrire(V.vignette(**vignette), "ui/%s/vignette.png" % age)
    O.F.P.update({n: np.array(A.rgb(n), float) for n in A.PAL})
    ecrire(O._plaque(48, 48, socle, couture=False), "ui/voisins/socle_%s.png" % age)
    ecrire(O._plaque(48, 48, socle, True, False), "ui/voisins/socle_%s_choisi.png" % age)
    return ecrits


# ------------------------------------------------------------------ fenêtres
def eventail(d, x, y, r, a0, ouverture, n, k=1, teinte=255):
    """Éventail Art déco : arcs concentriques et rayons."""
    for q in (r, r * .82, r * .3):
        d.arc([(x - q) * k, (y - q) * k, (x + q) * k, (y + q) * k], math.degrees(a0 - ouverture), math.degrees(a0 + ouverture), fill=teinte, width=max(1, int(1.6 * k)))
    for i in range(n + 1):
        a = a0 - ouverture + 2 * ouverture * i / n
        d.line([((x + math.cos(a) * r * .3) * k, (y + math.sin(a) * r * .3) * k), ((x + math.cos(a) * r * .82) * k, (y + math.sin(a) * r * .82) * k)], fill=teinte, width=max(1, int(1.6 * k)))


def laque(l, h, graine):
    """Laque bleu nuit où luisent, ton sur ton, de grands éventails semés librement ; se raccorde."""
    im = Image.new("L", (l, h), 0)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(graine)
    poses = []
    for _ in range(4000):
        x, y, q = r.uniform(0, l), r.uniform(0, h), r.uniform(26, 44)
        if all(min(abs(x - p), l - abs(x - p)) ** 2 + min(abs(y - o), h - abs(y - o)) ** 2 > (q + s) ** 2 * 1.05 for p, o, s in poses):
            poses.append((x, y, q))
    for x, y, q in poses:
        a0, ouv, n = -math.pi / 2 + r.normal(0, .5), r.uniform(.75, 1.15), int(r.integers(6, 10))
        for ox in (-l, 0, l):
            for oy in (-h, 0, h):
                eventail(d, x + ox, y + oy + q * .4, q, a0, ouv, n)
    motif = np.asarray(im) > 100
    a = vide(l, h)
    a[:] = rgba("acier_1")
    a[r.random((h, l)) > .985] = rgba("nuit_1")
    a[motif] = rgba("verre_1")
    return a


def coin_fenetre(t):
    """Coin : trois gradins de laque et de laiton d'où s'ouvre un éventail."""
    a = vide(t, t)
    y, x = np.mgrid[0:t, 0:t]
    s = np.maximum(x, y)
    m = np.zeros((t, t), bool)
    for bout, large in ((t - 1, 22), (t - 7, 27), (t - 13, 31)):          # gradins
        m |= (np.minimum(x, y) < large) & (s < bout) & (x > 1) & (y > 1)
    a = relief(m, "laiton_4", "acier_1", "laiton_2")
    p = np.pad(m, 1)
    dedans = m & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
    a[dedans] = rgba("acier_1")
    r = np.hypot(x - 4, y - 4)
    an = np.arctan2(y - 4, x - 4)
    rayon = np.floor(an / (math.pi / 2) * 9).astype(int)
    soleil = dedans & (r < 25) & (r > 8) & (x >= 4) & (y >= 4)
    a[soleil] = rgba("laiton_2")
    a[soleil & (rayon % 2 == 0)] = rgba("laiton_4")
    a[dedans & (r >= 25) & (r < 26.2)] = rgba("laiton_3")
    a[dedans & (r <= 8)] = rgba("alu_2")
    a[dedans & (r <= 6) & (x + y < 13)] = rgba("alu_3")
    a[dedans & (r <= 8) & (r > 6.8)] = rgba("acier_3")
    return a


def fenetre():
    """Panneau : tubes de chrome en gradins, joint de laque noire, double filet de laiton, laque bleue."""
    poutre = [("nuit_1", "nuit_1"), ("alu_3", "acier_3"), ("alu_2", "acier_4"), ("acier_4", "acier_5"), ("acier_3", "alu_2"), ("nuit_1", "nuit_1"),
              ("alu_3", "acier_4"), ("alu_1", "alu_1"), ("acier_3", "alu_2"), ("nuit_1", "nuit_1"), ("nuit_1", "nuit_1"),
              ("laiton_4", "laiton_2"), ("laiton_2", "laiton_4"), ("nuit_1", "nuit_1"), ("nuit_1", "nuit_1"), ("nuit_1", "nuit_1"), ("nuit_1", "nuit_1"),
              ("laiton_3", "laiton_3"), ("nuit_1", "nuit_1"), ("nuit_1", "nuit_1")]
    cote = vide(MILIEU, 17)
    for k in range(4):                          # agrafes de laiton en chevrons
        x = 32 + k * 64
        for i, (dx, l, c) in enumerate(((-9, 3, "laiton_2"), (-5, 3, "laiton_3"), (0, 5, "laiton_4"), (6, 3, "laiton_3"), (10, 3, "laiton_2"))):
            h = 13 if i == 2 else 11 if i in (1, 3) else 9
            cote[(17 - h) // 2:(17 + h) // 2, x + dx:x + dx + l] = rgba(c)
            cote[(17 + h) // 2 - 1, x + dx:x + dx + l] = rgba("laiton_1")
    a = neuf_tranches(laque(MILIEU, MILIEU, 21), poutre, cote, 17)
    return coins(a, coin_fenetre(COIN))


def couronne():
    """Au milieu du haut : une ampoule allumée devant un soleil de laiton en gradins, deux ailes de chrome."""
    l, h = 100, 40
    a = vide(l, h)
    for i, (dx, y, ep) in enumerate(((48, 27, 3), (41, 22, 3), (34, 17, 3))):          # ailes
        def aile(d, k):
            d.rectangle([(50 - dx) * k, y * k, (50 + dx) * k, (y + ep) * k], fill=255)
        poser(a, relief(forme(l, h, aile), "alu_3", "alu_1", "acier_3"), 0, 0)

    def socle(d, k):
        d.polygon([(x * k, y * k) for x, y in ((26, 36), (30, 14), (36, 14), (36, 7), (42, 7), (42, 2), (58, 2), (58, 7), (64, 7), (64, 14), (70, 14), (74, 36))], fill=255)
    m = forme(l, h, socle)
    b = relief(m, "laiton_4", "laiton_2", "laiton_1")
    y, x = np.mgrid[0:h, 0:l]
    an = np.arctan2(34 - y, x - 49.5)
    p = np.pad(m, 2)
    dedans = m & p[4:, 2:-2] & p[:-4, 2:-2] & p[2:-2, 4:] & p[2:-2, :-4]
    b[dedans] = rgba("acier_1")
    b[dedans & (np.floor(an / math.pi * 17).astype(int) % 2 == 0)] = rgba("laiton_3")
    poser(a, b, 0, 0)

    def verre(d, k):
        d.ellipse([39 * k, 5 * k, 61 * k, 27 * k], fill=255)
        d.polygon([(q * k, r * k) for q, r in ((42, 22), (58, 22), (55, 31), (45, 31))], fill=255)
    m = forme(l, h, verre)
    poser(a, contourer(np.where(m[..., None], np.array(rgba("lampe_2"), np.uint8), 0).astype(np.uint8), "acier_1"), 0, 0)
    r = np.hypot(x - 50, y - 16)
    a[m & (r < 8)] = rgba("lampe_3")
    a[m & ((x - 50) + (y - 16) > 10)] = rgba("lampe_1")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    d.line([(47, 31), (46, 19), (48, 15), (50, 19), (52, 15), (54, 19), (53, 31)], fill=rgba("laiton_2"))
    for k, c in enumerate(("alu_3", "acier_4", "alu_2", "acier_3", "alu_1", "acier_2")):
        d.line([(45 + k // 3, 31 + k), (54 - k // 3, 31 + k)], fill=rgba(c))
    return contourer(np.asarray(im).copy(), "nuit_1")


def bouton(presse):
    """Bouton : laque noire, filet de laiton à coins en gradins."""
    n = 80

    def gradins(q):
        c = [(q + 6, q), (n - 1 - q - 6, q), (n - 1 - q - 6, q + 3), (n - 1 - q - 3, q + 3), (n - 1 - q - 3, q + 6), (n - 1 - q, q + 6)]
        c += [(n - 1 - q, n - 1 - q - 6), (n - 1 - q - 3, n - 1 - q - 6), (n - 1 - q - 3, n - 1 - q - 3), (n - 1 - q - 6, n - 1 - q - 3), (n - 1 - q - 6, n - 1 - q)]
        c += [(q + 6, n - 1 - q), (q + 6, n - 1 - q - 3), (q + 3, n - 1 - q - 3), (q + 3, n - 1 - q - 6), (q, n - 1 - q - 6)]
        return c + [(q, q + 6), (q + 3, q + 6), (q + 3, q + 3), (q + 6, q + 3)]
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    d.polygon(gradins(0), fill=rgba("nuit_1"), outline=rgba("nuit_1"))
    d.polygon(gradins(1), fill=rgba("nuit_1" if presse else "acier_1"), outline=rgba("laiton_4" if presse else "laiton_3"))
    d.polygon(gradins(3), outline=rgba("laiton_2" if not presse else "laiton_3"))
    if not presse:
        d.line([(7, 1), (n - 8, 1)], fill=rgba("laiton_4"))
        d.line([(1, 7), (1, n - 8)], fill=rgba("laiton_4"))
        d.line([(12, 5), (n - 13, 5)], fill=rgba("acier_2"))
    return im


def bulle():
    n = 80
    im = Image.new("RGBA", (n, n), rgba("acier_1"))
    d = ImageDraw.Draw(im)
    for k, c in ((0, "nuit_1"), (1, "alu_2"), (2, "acier_3"), (3, "nuit_1"), (5, "laiton_2")):
        d.rectangle([k, k, n - 1 - k, n - 1 - k], outline=rgba(c))
    for x, y in ((0, 0), (n - 1, 0), (0, n - 1), (n - 1, n - 1)):
        d.point([(x, y)], fill=(0, 0, 0, 0))
    return im


def frise():
    """Sous les titres : petites lampes à gradins sur un double fil de laiton."""
    a = vide(64, 12)
    a[4], a[7] = rgba("laiton_3"), rgba("laiton_1")
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for x in (16, 48):
        for k, h in ((10, 1), (7, 2), (4, 4)):
            d.rectangle([x - k, 5 - h, x + k - 1, 6 + h], fill=rgba("laiton_2"))
            d.line([(x - k, 5 - h), (x + k - 1, 5 - h)], fill=rgba("laiton_4"))
        d.rectangle([x - 2, 2, x + 1, 9], fill=rgba("lampe_2"))
        d.rectangle([x - 1, 3, x, 7], fill=rgba("lampe_3"))
    for x in (0, 32):
        d.rectangle([x, 4, x + 1, 7], fill=rgba("alu_2"))
        d.rectangle([(x - 2) % 64, 5, (x - 2) % 64 + 1, 6], fill=rgba("acier_4"))
        d.rectangle([x + 2, 5, x + 3, 6], fill=rgba("acier_4"))
    return np.asarray(im)


def cordon():
    a = vide(8, 16)
    for x, c in enumerate(("nuit_1", "acier_4", "alu_3", "alu_2", "alu_1", "acier_4", "acier_3", "nuit_1")):
        a[:, x] = rgba(c)
    a[4], a[5:7], a[7] = rgba("laiton_4"), rgba("laiton_3"), rgba("laiton_1")
    return a


def case(choisie):
    n = 32
    im = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(im)
    d.polygon([(4, 0), (n - 5, 0), (n - 1, 4), (n - 1, n - 5), (n - 5, n - 1), (4, n - 1), (0, n - 5), (0, 4)], fill=rgba("nuit_1"))
    haut, bas = ("laiton_4", "laiton_2") if choisie else ("alu_2", "acier_3")
    d.polygon([(4, 1), (n - 5, 1), (n - 2, 4), (n - 2, n - 5), (n - 5, n - 2), (4, n - 2), (1, n - 5), (1, 4)], outline=rgba(bas))
    d.line([(1, n - 5), (1, 4), (4, 1), (n - 5, 1)], fill=rgba(haut))
    d.rectangle([4, 4, n - 5, n - 5], fill=rgba("verre_1" if choisie else "acier_1"))
    return im


def medaillon():
    """Médaillon d'un savoir : anneau de chrome, douze rayons de laiton en gradins (le jeu y pose l'icône)."""
    y, x = np.mgrid[0:48, 0:48] - 23.5
    r, an = np.hypot(x, y), np.arctan2(y, x)
    a = vide(48, 48)
    sect = np.abs((an / math.tau * 12) % 1 - .5)
    a[(r < 21.4) & (r >= 17)] = rgba("laiton_2")
    for ray, q, c in ((23.8, .16, "laiton_4"), (22.6, .30, "laiton_3")):
        a[(r < ray) & (r > 20) & (sect < q) & (a[..., 3] == 0)] = rgba(c)
    a[(r < 21.4) & (r >= 20.4)] = rgba("nuit_1")
    a[(r < 20.4) & (r >= 18.2)] = rgba("alu_2")
    a[(r < 20.4) & (r >= 18.2) & (x + y > 12)] = rgba("acier_4")
    a[(r < 20.4) & (r >= 19) & (x + y < -14)] = rgba("alu_3")
    a[(r < 18.2) & (r >= 17)] = rgba("nuit_1")
    return a


# ------------------------------------------------------------------ l'arbre : l'affiche
def affiche():
    """Papier crème d'une affiche lithographiée : larges aplats de rayons à peine teintés, qui partent d'en bas."""
    y, x = np.mgrid[0:H, 0:L].astype(float)
    an = np.arctan2(H * 1.25 - y, x - L / 2)
    a = vide(L, H)
    a[:] = rgba("calcaire_4")
    a[np.floor(an / math.pi * 46).astype(int) % 2 == 0] = rgba("lin_4")
    v = bruit(L, H, 60, 5, 2, 2)
    a[(v > .74) & (np.random.default_rng(4).random((H, L)) > .93)] = rgba("calcaire_3")
    return a


def champ():
    """Le milieu de l'affiche, uni, cerné d'un filet de laiton à coins en gradins."""
    n, c = 32 * 2 + TUILE, 32
    a = vide(n, n)
    a[:] = rgba("calcaire_4")
    y, x = np.mgrid[0:n, 0:n]
    cx, cy = np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y)
    d = np.minimum(cx, cy)
    for s in (6, 12):
        d = np.minimum(d, np.maximum(cx - (18 - s), cy - s))
    for k, ton in ((0, "acier_2"), (1, "acier_2"), (2, "calcaire_4"), (4, "laiton_3")):
        a[d == k] = rgba(ton)
    a[d < 0] = 0
    return a


def bord_affiche():
    """Bord : baguette de chrome et de laque, passe-partout ivoire."""
    n, b = MARGE * 2 + TUILE, 22
    a = vide(n, n)
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x - 4, n - 5 - x, y - 4, n - 5 - y])
    haut = np.minimum(x, y) <= np.minimum(n - 1 - x, n - 1 - y)
    profil = [("nuit_1", "nuit_1"), ("alu_3", "acier_3"), ("alu_2", "acier_4"), ("alu_1", "alu_1"), ("acier_4", "alu_2"), ("acier_3", "alu_3"), ("nuit_1", "nuit_1"),
              ("acier_1", "acier_1"), ("acier_1", "acier_1"), ("laiton_4", "laiton_2"), ("laiton_2", "laiton_4"), ("nuit_1", "nuit_1")]
    for k, (c, s) in enumerate(profil):
        a[(dist == k) & haut] = rgba(c)
        a[(dist == k) & ~haut] = rgba(s)
    a[(dist >= len(profil)) & (dist < b)] = rgba("lin_4")
    a[dist == b - 3] = rgba("calcaire_2")
    a[dist == b - 1] = rgba("calcaire_3")
    # agrafes en gradins, au rythme de la partie répétée
    for k in range(-1, 3):
        p = MARGE + k * 96 + 48
        for dx, l, h in ((-12, 24, 12), (-8, 16, 16), (-4, 8, 19)):
            for y0 in (0, 1):
                z = relief(np.ones((h, l), bool), "laiton_4", "laiton_3" if l > 8 else "acier_1", "laiton_1")
                for flip in (0, 1):
                    w = np.transpose(z, (1, 0, 2)) if flip else z
                    if flip:
                        poser(a, w, 3 if not y0 else n - 3 - h, p + dx)
                    else:
                        poser(a, w, p + dx, 3 if not y0 else n - 3 - h)
    f = coin_fenetre(COIN)
    coins(a, f)
    masque = vide(n, n)
    masque[dist >= 0] = rgba("brun_1")
    return masque, a


def image(l, h, dessin, k=4):
    """Vignette d'affiche : « dessin(p, d, k) » en aplats sur un calque k fois plus grand, réduit au plus proche."""
    im = Image.new("RGBA", (l * k, h * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def p(nom, *pts):
        d.polygon([(x * k, y * k) for x, y in pts], fill=rgba(nom))
    dessin(p, d, k)
    return etendre(np.asarray(im.resize((l, h), Image.NEAREST)))


def voiler(a, fond, part):
    """Éteint un motif vers la teinte du fond : les noms des savoirs qui passent devant restent lisibles."""
    table = np.array([rgb for rgb in {A.rgb(n) for n in A.PAL if not n.startswith("feu")}], float)
    m = a[..., 3] > 0
    c, inv = np.unique(a[m][:, :3], axis=0, return_inverse=True)
    v = c * (1 - part) + np.array(A.rgb(fond), float) * part
    proche = table[((v[:, None] - table[None]) ** 2).sum(-1).argmin(1)]
    a[m, :3] = proche[inv.reshape(-1)]
    return a


def ellipse(d, k, nom, x0, y0, x1, y1):
    d.ellipse([x0 * k, y0 * k, x1 * k, y1 * k], fill=rgba(nom))


def trait(d, k, nom, ep, *pts):
    d.line([(x * k, y * k) for x, y in pts], fill=rgba(nom), width=max(1, int(ep * k)), joint="curve")


def e_gratte_ciel(p, d, k):
    """Trois tours à gradins dans le faisceau des projecteurs."""
    for x0, x1, x2 in ((30, -6, 26), (116, 118, 150)):
        p("lampe_2", (x0, 190), (x1, 6), (x2, 6))
    ellipse(d, k, "lampe_1", 50, 6, 96, 52)
    ellipse(d, k, "lampe_2", 55, 11, 91, 47)

    def tour(cx, base, etages, clair, sombre, vitre):
        y = 196
        for l, h in etages:
            p(clair, (cx - l, y), (cx - l, y - h), (cx, y - h), (cx, y))
            p(sombre, (cx, y), (cx, y - h), (cx + l, y - h), (cx + l, y))
            n = max(1, int(l // 5))
            for i in range(-n, n):
                x = cx + (i + .5) * l / n
                d.rectangle([(x - .8) * k, (y - h + 3) * k, (x + .8) * k, (y - 2) * k], fill=rgba(vitre))
            d.rectangle([(cx - l) * k, (y - h) * k, (cx + l) * k, (y - h + 1.2) * k], fill=rgba("laiton_3"))
            y -= h
        return y
    tour(28, 196, ((22, 44), (17, 26), (11, 14)), "verre_3", "verre_2", "verre_1")
    tour(120, 196, ((24, 58), (17, 22), (10, 12)), "verre_3", "verre_2", "verre_1")
    y = tour(74, 196, ((30, 70), (23, 34), (16, 24), (10, 14), (5, 8)), "acier_3", "acier_2", "acier_1")
    p("laiton_3", (71, y), (77, y), (74.6, y - 32), (73.4, y - 32))
    for i, c in ((0, "acier_1"), (1, "laiton_3"), (2, "acier_1")):
        d.rectangle([0, (194 + i * 2) * k, 150 * k, (196 + i * 2) * k], fill=rgba(c))


def e_avion(p, d, k):
    """Monoplan de ligne, trois quarts, dans trois rubans de nuage."""
    for y, x0, x1 in ((66, 4, 74), (74, 20, 110), (82, 50, 140)):
        d.rounded_rectangle([x0 * k, y * k, x1 * k, (y + 5) * k], radius=2 * k, fill=rgba("verre_5"))
    p("signal_2", (18, 34), (8, 12), (18, 12), (34, 34))
    p("alu_1", (14, 40), (2, 36), (4, 33), (28, 37))
    p("acier_4", (60, 34), (78, 6), (88, 6), (86, 34))
    d.rounded_rectangle([14 * k, 31 * k, 128 * k, 51 * k], radius=10 * k, fill=rgba("alu_2"))
    p("alu_2", (14, 36), (30, 32), (30, 50))
    d.rectangle([22 * k, 45 * k, 124 * k, 51 * k], fill=rgba("acier_5"))
    d.rounded_rectangle([26 * k, 43 * k, 126 * k, 45.4 * k], radius=k, fill=rgba("signal_2"))
    for x in range(42, 104, 9):
        ellipse(d, k, "acier_2", x, 36, x + 4.6, 41)
    p("acier_2", (110, 34), (120, 35), (124, 40), (110, 40))
    p("alu_3", (54, 46), (92, 46), (72, 78), (60, 78))
    p("alu_1", (84, 46), (92, 46), (72, 78), (68, 78))
    d.rounded_rectangle([70 * k, 52 * k, 98 * k, 62 * k], radius=5 * k, fill=rgba("acier_4"))
    ellipse(d, k, "signal_2", 93, 53, 101, 61)
    trait(d, k, "acier_2", 1.6, (99, 42), (99, 72))


def e_antenne(p, d, k):
    """Pylône de radio et ses ondes."""
    for r in (14, 24, 34):
        for a0 in (-45, 135):
            d.arc([(45 - r) * k, (38 - r) * k, (45 + r) * k, (38 + r) * k], a0, a0 + 90, fill=rgba("signal_2" if r != 24 else "laiton_3"), width=int(2.4 * k))
    for s in (-1, 1):
        trait(d, k, "acier_2", 2.4, (45 + s * 20, 150), (45 + s * 2, 40))
        for i in range(6):
            y0, y1 = 150 - i * 18, 132 - i * 18
            w0, w1 = 20 - i * 3, 17 - i * 3
            trait(d, k, "acier_3", 1.2, (45 - s * w0, y0), (45 + s * w1, y1))
            trait(d, k, "acier_2", 1.2, (45 - w1, y1), (45 + w1, y1))
    ellipse(d, k, "signal_2", 41, 34, 49, 42)
    ellipse(d, k, "signal_3", 42, 35, 46, 39)
    d.rectangle([18 * k, 150 * k, 72 * k, 154 * k], fill=rgba("acier_1"))
    d.rectangle([14 * k, 154 * k, 76 * k, 158 * k], fill=rgba("laiton_3"))


def e_barrage(p, d, k):
    """Un barrage en arc et ses trois chutes d'eau, collines derrière."""
    p("email_2", (0, 66), (0, 30), (34, 12), (62, 30), (62, 66))
    p("email_3", (104, 66), (104, 26), (136, 8), (176, 34), (176, 66))
    p("email_1", (0, 66), (0, 48), (30, 34), (44, 66))
    p("email_2", (134, 66), (150, 36), (176, 50), (176, 66))
    p("verre_4", (40, 34), (130, 34), (124, 40), (46, 40))
    p("beton_6", (30, 40), (142, 40), (124, 112), (48, 112))
    p("beton_4", (102, 40), (142, 40), (124, 112), (96, 112))
    d.rectangle([24 * k, 36 * k, 148 * k, 43 * k], fill=rgba("beton_5"))
    d.rectangle([24 * k, 41 * k, 148 * k, 43 * k], fill=rgba("beton_3"))
    for x in (56, 82, 108):
        d.rectangle([(x - 7) * k, 50 * k, (x + 7) * k, 112 * k], fill=rgba("verre_5"))
        d.rectangle([(x - 3) * k, 50 * k, (x - 1) * k, 112 * k], fill=rgba("alu_3"))
        d.rectangle([(x + 3) * k, 50 * k, (x + 5) * k, 112 * k], fill=rgba("verre_4"))
        d.rectangle([(x - 8) * k, 48 * k, (x + 8) * k, 51 * k], fill=rgba("beton_2"))
    for i, (c, m) in enumerate((("verre_5", 0), ("verre_4", 4), ("verre_3", 9), ("verre_2", 15))):
        d.rounded_rectangle([(6 + m) * k, (110 + i * 5) * k, (168 - m) * k, (117 + i * 5) * k], radius=2 * k, fill=rgba(c))


def e_voiture(p, d, k):
    """Automobile aérodynamique, vue de côté."""
    p("signal_2", (6, 42), (12, 30), (40, 26), (54, 10), (92, 8), (118, 26), (134, 34), (136, 44))
    p("signal_1", (6, 42), (136, 42), (136, 48), (4, 48))
    p("verre_5", (48, 25), (58, 13), (72, 12), (72, 25))
    p("verre_4", (76, 25), (76, 12), (90, 12), (106, 25))
    p("signal_3", (12, 31), (40, 27), (112, 27), (112, 29), (40, 29))
    d.rectangle([10 * k, 44 * k, 132 * k, 45.4 * k], fill=rgba("alu_3"))
    for x in (34, 106):
        ellipse(d, k, "nuit_1", x - 11, 37, x + 11, 59)
        ellipse(d, k, "alu_2", x - 6, 42, x + 6, 54)
        ellipse(d, k, "acier_4", x - 2.4, 45.6, x + 2.4, 50.4)
    ellipse(d, k, "lampe_2", 6, 33, 13, 40)
    d.rectangle([0, 58 * k, 142 * k, 60 * k], fill=rgba("acier_2"))


# ------------------------------------------------------------------ autour de l'affiche
def mur():
    """Hall d'un paquebot ou d'un grand hôtel : palissandre verni, marqueterie d'éventails de laiton, larges et rares."""
    l, h = 512, 256
    a = chene(l, h, 8, False, ("brun_1", "roux_1", "peau_1", "roux_1", "roux_2"))
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(5)
    for x, y, q, a0 in ((70, 90, 54, -1.5), (250, 210, 62, -1.2), (400, 70, 48, -1.9), (150, 250, 34, -1.6), (470, 190, 40, -1.4)):
        for ox in (-l, 0, l):
            for oy in (-h, 0, h):
                n = int(q // 7)
                for rr, c in ((q, "laiton_2"), (q * .82, "laiton_1"), (q * .3, "laiton_2")):
                    d.arc([x + ox - rr, y + oy - rr, x + ox + rr, y + oy + rr], math.degrees(a0 - .95), math.degrees(a0 + .95), fill=rgba(c))
                for i in range(n + 1):
                    t = a0 - .95 + 1.9 * i / n
                    d.line([(x + ox + math.cos(t) * q * .3, y + oy + math.sin(t) * q * .3), (x + ox + math.cos(t) * q * .82, y + oy + math.sin(t) * q * .82)], fill=rgba("laiton_1"))
    return np.asarray(im)


def cadre_ecran():
    """Cadre autour de l'écran : chrome en gradins et laque (coins de 24 pixels fins, 96 répétés)."""
    n = 24 * 2 + 96
    a = vide(n, n)
    y, x = np.mgrid[0:n, 0:n]
    dist = np.minimum.reduce([x, n - 1 - x, y, n - 1 - y])
    haut = np.minimum(x, y) <= np.minimum(n - 1 - x, n - 1 - y)
    for k, (c, s) in enumerate((("nuit_1", "nuit_1"), ("alu_3", "acier_3"), ("alu_2", "acier_4"), ("acier_4", "alu_2"), ("nuit_1", "nuit_1"), ("acier_1", "acier_1"),
                                ("acier_1", "acier_1"), ("acier_1", "acier_1"), ("laiton_4", "laiton_2"), ("laiton_2", "laiton_4"), ("nuit_1", "nuit_1"))):
        a[(dist == k) & haut] = rgba(c)
        a[(dist == k) & ~haut] = rgba(s)
    return coins(a, coin_fenetre(COIN)[:24, :24])


# ------------------------------------------------------------------ les petites pièces
def rebut(t):
    """Corbeille à papier de tôle ajourée, feuilles froissées et une ampoule grillée."""
    t.ellipse(14, 25, 9, 2.4, "terre_1")
    t.poly([(5, 11), (23, 11), (20, 26), (8, 26)], "acier_4")
    t.poly([(16, 11), (23, 11), (20, 26), (15, 26)], "acier_3")
    for x in (8, 11, 14, 17, 20):
        t.ligne((x, 15), (x + (14 - x) // 5, 22), "acier_1")
    t.ligne((5, 11), (22, 11), "alu_3")
    t.ellipse(10, 9, 4, 3.2, "calcaire_4")
    t.ligne((8, 9), (12, 8), "calcaire_2")
    t.ellipse(17, 9, 3.6, 3, "calcaire_3")
    t.ellipse(15, 5, 2.8, 2.8, "verre_4")
    t.rect(14, 7, 16, 9, "acier_5")


def mur_niche(t, rng):
    """Vestiaire de l'ère moderne : laque verte, frise en gradins, applique allumée, parquet en longueur."""
    import assets_tenue as T
    l, h, sol = T.L, T.H, T.SOL
    t.rect(0, 0, l - 1, sol, "email_2")
    for y, c in ((14, "laiton_3"), (16, "laiton_2"), (20, "email_1")):
        t.rect(0, y, l - 1, y, c)
    cx = l // 2
    for k, (d, y) in enumerate(((60, 14), (44, 24), (28, 34))):          # arc à gradins derrière le personnage
        t.rect(cx - d, y, cx + d, sol, ("email_1", "email_2", "email_3")[k])
        t.rect(cx - d, y, cx + d, y + 1, "laiton_3")
        t.rect(cx - d, y, cx - d, sol, "laiton_2")
        t.rect(cx + d, y, cx + d, sol, "laiton_2")
    for x in (11, l - 12):                                               # appliques
        t.poly([(x - 6, 62), (x + 6, 62), (x + 3, 76), (x - 3, 76)], "lampe_2")
        t.rect(x - 2, 62, x + 1, 74, "lampe_3")
        t.rect(x - 4, 76, x + 4, 78, "laiton_3")
        t.rect(x - 1, 78, x + 1, 88, "laiton_2")
    t.rect(0, sol - 12, l - 1, sol, "roux_2")
    t.rect(0, sol - 12, l - 1, sol - 11, "roux_4")
    t.rect(0, sol - 2, l - 1, sol, "roux_1")
    t.rect(0, sol, l - 1, h - 1, "terre_2")
    for y in range(sol + 8, h, 9):                                       # lames du parquet
        t.rect(0, y, l - 1, y, "terre_1")
        for x in range(rng.randint(0, 40), l, 64):
            t.rect(x, y - 8, x, y, "terre_1")
    for _ in range(60):
        x, y = rng.randint(0, l - 10), rng.randint(sol + 2, h - 2)
        t.rect(x, y, x + rng.randint(3, 9), y, "terre_3")


def main():
    masque, bord = bord_affiche()
    for nom, a in {
        "plan": affiche(), "masque": masque, "bord": bord, "champ": champ(), "mur": mur(), "cadre": cadre_ecran(),
        **{nom: voiler(image(l, h, dessin), "calcaire_4", .42) for nom, l, h, dessin in (
            ("gratte_ciel", 150, 200, e_gratte_ciel), ("avion", 144, 90, e_avion), ("antenne", 90, 158, e_antenne),
            ("barrage", 176, 132, e_barrage), ("voiture", 142, 60, e_voiture))},
    }.items():
        A.ecrire(a, ARBRE + nom + ".png")
    for nom, a in {
        "fenetre": fenetre(), "couronne": couronne(), "bouton": bouton(False), "bouton_presse": bouton(True), "bulle": bulle(),
        "frise": frise(), "cordon": cordon(), "case": case(False), "case_choisie": case(True), "medaillon": medaillon(),
    }.items():
        A.ecrire(a, FENETRE + nom + ".png")
    annexes("moderne", (["acier_4", "alu_1", "alu_2"], "acier_1", "laiton_3", "rivet"), ("laiton_4", "laiton_1"), ("acier_1", "acier_1"), rebut, mur_niche,
            ("nuit_1", "laiton_3", "laiton_4"), dict(fond="calcaire_4", grain="lin_4", ourlet="laiton_3", bord="acier_2", point="verre_3"),
            ("nuit_1", "alu_1", "alu_3", "calcaire_4", "lin_4", "calcaire_3", "verre_3"))
    declarer(A.ECRITS)
    print(len(A.ECRITS), "images")


if __name__ == "__main__":
    main()
