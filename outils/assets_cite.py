#!/usr/bin/env python3
"""La ville de l'Antiquité, moins en grille (docs/gestion-cite.md, « Allure de la cité » ; critique du
24/12, remarque 6) : une maison à patio, d'autres allures pour les maisons de torchis, les huttes et les
champs, des cours murées, ce que les gens posent devant chez eux, et ce qui meuble une place (arbre à
l'ombre, étals). Même moteur et même palette que outils/assets_age_bronze.py.

Usage : python3 outils/assets_cite.py
"""
import json
import os

import numpy as np
from PIL import Image

import assets_age_bronze as B
import echelle_batiments as EB
from assets_age_bronze import AQ, ASSETS, PALETTE, Iso, enduit, natte, planches, rayures, uni

DOSSIER = "sprites/antiquite"
TERRE = (186, 142, 100)
BOIS = (122, 82, 54)


# Dessinés à la taille d'origine, puis mis à l'échelle de leur bâtiment (outils/echelle/batiments.json).
ECHELLE_DE = {"maison_cite": "maison_briques", "torchis_cite": "maison_torchis", "hutte_cite": "hutte_herbes",
              "champ_cite": "champ"}
ECHELLE_COUR = 1.3           # la cour d'une maison agrandie ; ce qu'on manie (étals, jarres) garde sa taille


def jeu(rel):
    """Un dessin du jeu à sa taille d'origine, même si outils/echelle_batiments.py l'a agrandi."""
    source = os.path.join(EB.DOSSIER, "sources", rel)
    return Image.open(source if os.path.isfile(source) else os.path.join(ASSETS, rel)).convert("RGBA")


def a_l_echelle(nom, img):
    famille = nom.rsplit("_", 1)[0]
    if famille != "cour" and famille not in ECHELLE_DE:
        return img
    k = ECHELLE_COUR if famille == "cour" else EB.facteur(ECHELLE_DE[famille])
    l, h = EB.cadre_mis((img.width / EB.ART, img.height / EB.ART), k)
    return EB.mettre(img, l * EB.ART, h * EB.ART)


def pied(img, mult=4):
    """Coupé au contenu, côtés multiples de 4, le bas du dessin au ras de l'image."""
    return AQ.recadrer(img, mult)


# ------------------------------------------------------------------ petites choses
def feuillage(n, part=1.0):
    """Couronne d'un arbuste du jeu, réduite s'il le faut."""
    a = jeu("bibliotheque/buisson/buisson_vert_%d_pl_3q.png" % n)
    a = a.crop(a.getbbox())
    return a if part == 1.0 else a.resize((round(a.width * part), round(a.height * part)), Image.NEAREST)


def arbre(t, x, y, haut=20, part=0.8):
    """Un petit arbre d'ombre : tronc clair qui fourche, couronne d'un arbuste du jeu."""
    tronc = np.abs(t.x - x - np.sin((y - t.y) * 0.16) * 1.6) < 2.4 + (y - t.y < 4) * 1.5
    m = tronc & (t.y <= y) & (t.y > y - haut - 8)
    t._poser(m, np.where((t.x < x)[..., None], np.array((150, 112, 80.)), np.array((104, 74, 58.))))
    t.coller(feuillage(1, part), x, y - haut + 10)


def jarre(t, cote, x, y):
    t.coller(B._pot(cote), x, y)


def linge(t, u0, u1, v, haut=20):
    """Corde entre deux perches, étoffes de lin et de laine qui sèchent."""
    for u in (u0, u1 - 2):
        t.gauche(v, u, u + 2, 0, haut + 3, uni((132, 88, 58)))
    t.gauche(v, u0, u1, haut, haut + 1, uni((92, 66, 52)))
    u = u0 + 4
    for larg, bas, teinte in ((9, 7, (222, 206, 174)), (7, 10, (150, 78, 64)), (9, 8, (206, 178, 132))):
        if u + larg < u1 - 2:
            t.gauche(v, u, u + larg, haut - bas - 3, haut, uni(teinte, 21, 0.2))
        u += larg + 2


def buches(t, u0, v0, long=16, rangs=3):
    """Bois rangé, bouts clairs vers nous."""
    for r in range(rangs):
        for k in range(4 - r):
            v = v0 + k * 5 + r * 2.5
            t.boite(u0, u0 + long, v, v + 4, r * 4, r * 4 + 4, planches(BOIS, 11 + k), planches((140, 98, 66), 14 + r))
            t.droite(u0 + long, v, v + 4, r * 4, r * 4 + 4, uni((226, 186, 134), 9 + k))


def panier(t, u, v, plein):
    t.boite(u, u + 9, v, v + 9, 0, 6, natte, uni((150, 112, 70)))
    t.dessus(u + 1, u + 8, v + 1, v + 8, 7, uni(plein, 27, 0.5), trait=False)


# ------------------------------------------------------------------ bâtiments
def maison_patio():
    """Maison autour de sa cour : quatre ailes basses, un arbre au milieu, la porte sur la rue."""
    t = Iso(144, 168, 72, 84)
    U, V, H, A = 62, 52, 32, 17
    mur = enduit((210, 178, 132), 190, 0.08)
    t.boite(-3, U + 3, -3, V + 3, 0, 3, B.briques((150, 94, 68), 51), uni((168, 120, 86)))
    t.gauche(V, 0, U, 3, H, mur)
    t.droite(U, 0, V, 3, H, enduit((210, 178, 132), 192, 0.08))
    for f, a in ((t.gauche, (V, 0, U)), (t.droite, (U, 0, V))):              # soubassement rouge
        f(*a, 3, 9, uni((150, 84, 64)))
    for u in range(5, U, 12):
        t.gauche(V, u, u + 4, H - 10, H - 6, uni((116, 76, 50)))
    B._porte_gauche(t, V, 18, 14, 15)
    B._baies(t, t.gauche, V, (40,), 13)
    B._baies(t, t.droite, U, (8, 32), 13)
    t.dessus(0, U, 0, V, H, uni((224, 186, 140)))
    t.dessus(3, U - 3, 3, V - 3, H, B.terrasse)
    a0, a1, b0, b1 = A, U - A + 4, A - 3, V - A + 5                         # la cour, creusée dans le toit
    t.dessus(a0 - 2, a1 + 2, b0 - 2, b1 + 2, H, uni((224, 186, 140)))
    X, Y = t.x - t.cx, 2 * (t.y - t.cy + H)
    u, v = (X + Y) / 2, (Y - X) / 2
    trou = (u >= a0) & (u < a1) & (v >= b0) & (v < b1)
    avant_c, avant_p = t.c.copy(), t.piece.copy()
    t.dessus(a0, a1, b0, b1, 3, uni((176, 132, 94)))
    t.gauche(b0, a0, a1, 3, H, enduit((198, 160, 116), 194, 0.05))
    t.droite(a0, b0, b1, 3, H, enduit((222, 190, 146), 195, 0.05))
    t.gauche(b0, a0 + 9, a0 + 18, 3, 20, uni((52, 38, 42)))
    t.c[~trou], t.piece[~trou] = avant_c[~trou], avant_p[~trou]
    x, y = t.cx + (a0 + a1) / 2 - (b0 + b1) / 2, t.cy + (a0 + a1 + b0 + b1) / 4 - 3
    arbre(t, x, y + 2, 16, 0.45)
    t.dessus(46, 58, 6, 40, H + 1, natte)
    jarre(t, 13, 106, 82)
    t.gauche(V + 12, 10, 26, 0, 2, uni((190, 140, 100)))
    t.dessus(10, 26, V + 3, V + 12, 2, uni((214, 164, 120)))
    jarre(t, 16, 26, 134)
    return t.image().crop((0, 0, 144, 148))


def _hsv(img, f):
    """Change les teintes d'un dessin du jeu sans toucher à ses traits."""
    a = np.asarray(img).astype(float)
    c = a[..., :3] / 255
    lum = c @ np.array((0.30, 0.59, 0.11))
    a[..., :3] = f(c, lum) * 255
    return Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")


def _poser_devant(img, *choses):
    a = img.copy()
    for quoi, x, y in choses:
        a.alpha_composite(quoi, (int(x - quoi.width // 2), int(y - quoi.height)))
    return a


def torchis(n):
    """La maison de torchis du jeu, vieillie : 1 vieux chaume gris où pousse la mousse, 2 murs chaulés,
    chaume neuf."""
    img = jeu("sprites/maison_torchis_pl.png")
    y, x = np.mgrid[:img.height, :img.width]
    mousse = B.nd.gaussian_filter(B.hache(256, 256, 71)[:img.height, :img.width], 4)
    mousse = mousse > np.quantile(mousse, 0.80)

    def vieux(c, lum):
        gris = lum[..., None] * np.array((1.02, 0.94, 0.86))
        toit = (y < 88) & (lum > 0.24)
        r = np.where(toit[..., None], gris * 0.92, c)
        return np.where((toit & mousse)[..., None], lum[..., None] * np.array((0.86, 1.02, 0.60)), r)

    def chaule(c, lum):
        murs = (y >= 84) & (x > 16) & (x < 128) & (y < 122) & (lum > 0.33) & (lum < 0.62)
        r = np.where((y < 88)[..., None], c * np.array((1.10, 1.04, 0.90)), c)
        return np.where(murs[..., None], 0.38 + lum[..., None] * np.array((0.92, 0.84, 0.70)), r)

    img = _hsv(img, vieux if n == 1 else chaule)
    img = _poser_devant(img, *((B._pot(19), 104, 134), (B._pot(14), 118, 138)) if n == 1 else ((B._pot(17), 40, 138),))
    return AQ.quantifier(img, PALETTE)


def hutte(n):
    """La hutte d'herbes : 1 herbes fraîches, 2 herbes grises."""
    f = {1: lambda c, lum: np.where((lum > 0.24)[..., None], lum[..., None] * np.array((1.08, 1.0, 0.62)), c),
         2: lambda c, lum: np.where((lum > 0.24)[..., None], lum[..., None] * np.array((1.04, 0.96, 0.84)) * 0.95, c)}[n]
    return AQ.quantifier(_hsv(jeu("sprites/camp/hutte_herbes_pl.png"), f), PALETTE)


def champ(n):
    """Le champ de pierres levées : 1 blé en herbe, 2 lin en fleur, 3 labour nu."""
    img = jeu("sprites/camp/champ_pl.png")
    a = np.asarray(img).astype(float) / 255
    c, lum = a[..., :3], a[..., :3] @ np.array((0.30, 0.59, 0.11))
    yy, xx = np.mgrid[:img.height, :img.width]
    dedans = (np.abs(xx - 71) / 57 + np.abs(yy - 51) / 38 < 0.96) & (a[..., 3] > 0.5)
    sat = c.max(-1) - c.min(-1)
    epi = dedans & (lum > 0.55) & (sat > 0.25)
    sol = dedans & ~epi & (sat > 0.10)
    b = B.hache(256, 256, 81)[:img.height, :img.width]
    r = c.copy()
    if n == 1:
        r[epi] = np.array((0.50, 0.66, 0.30))
        haut = np.roll(epi, -1, 0) | np.roll(epi, 1, 1)
        r[haut & sol] = np.array((0.33, 0.48, 0.24))
        r[sol & ~haut] *= np.array((0.86, 0.84, 0.80))
    elif n == 2:
        tige = np.roll(epi, 1, 0) | np.roll(epi, 2, 0) | np.roll(epi, 1, 1)
        r[tige & sol] = np.array((0.36, 0.52, 0.28))
        r[epi] = np.where((b > 0.55)[..., None], np.array((0.46, 0.58, 0.84)), np.array((0.46, 0.62, 0.36)))[epi]
        r[sol & ~tige] *= np.array((0.86, 0.86, 0.84))
    else:
        sillon = ((xx - 2 * yy) // 5) % 2 == 0
        terre = np.where(sillon[..., None], np.array((0.44, 0.31, 0.23)), np.array((0.32, 0.22, 0.19)))
        terre = terre * (0.88 + 0.24 * b)[..., None]
        r[epi | sol] = terre[epi | sol]
    out = np.dstack([r * 255, a[..., 3] * 255]).clip(0, 255).astype("uint8")
    return AQ.quantifier(Image.fromarray(out, "RGBA"), PALETTE)


# ------------------------------------------------------------------ cours, devantures, place
def cour(n):
    """Une cour murée entre deux maisons, ouverte sur la rue : 1 arbre et jarres, 2 linge, 3 potager,
    4 four et bois, 5 natte à l'ombre d'une toile."""
    t = Iso(96, 110, 48, 60)
    C, h, e = 38, 11, 4
    mur = enduit((198, 156, 112) if n % 2 else (212, 184, 142), 200 + n, 0.12)
    crete = uni((224, 184, 138))
    t.dessus(0, C, 0, C, 0, uni((170, 128, 92), 24, 0.16))
    t.gauche(e, e, C, 0, h, mur)                                           # murs du fond, vus de dedans
    t.droite(e, e, C, 0, h, mur)
    t.dessus(0, C, 0, e, h, crete)
    t.dessus(0, e, 0, C, h, crete)
    if n == 1:
        arbre(t, 48, 86, 22)
        jarre(t, 15, 30, 86)
        jarre(t, 12, 62, 78)
    elif n == 2:
        linge(t, 5, 36, 16, 23)
        panier(t, 22, 24, (222, 206, 174))
    elif n == 3:
        for k in range(4):
            v = 7 + k * 7
            t.dessus(7, 35, v, v + 4, 1, uni((108, 74, 56), 26 + k, 0.3))
            for u in range(8, 35, 4):
                X, Y = t.cx + u - v - 2, t.cy + (u + v + 2) / 2 - 2
                m = (np.abs(t.x - X) + np.abs(t.y - Y) * 1.2) < 2.8
                t._poser(m, np.where((t.y < Y)[..., None], np.array((128, 150, 80.)), np.array((74, 100, 58.))), trait=False)
    elif n == 4:
        four = Image.open(os.path.join(ASSETS, "sprites/antiquite/four_pain.png")).convert("RGBA")   # agrandi ensuite avec la cour
        four = four.crop(four.getbbox())
        t.coller(four.resize((four.width * 6 // 10, four.height * 6 // 10), Image.NEAREST), 38, 86)
        buches(t, 20, 6, 14, 3)
    else:
        t.dessus(10, 34, 10, 32, 1, natte)
        t.dessus(13, 20, 14, 28, 3, uni((150, 78, 64), 5, 0.2))
        B._auvent(t, 8, 34, 6, 26, 0, 25, rayures((206, 184, 144), (120, 112, 88), 4))
        jarre(t, 13, 30, 88)
    t.gauche(C, 0, 10, 0, h, mur)                                          # murs de devant, avec l'ouverture
    t.dessus(0, 10, C - e, C, h, crete)
    t.gauche(C, 25, C, 0, h, mur)
    t.dessus(25, C, C - e, C, h, crete)
    t.droite(C, 0, C, 0, h, mur)
    t.dessus(C - e, C, 0, C, h, crete)
    return pied(t.image())


def devant(n):
    """Ce qu'on pose au pied de son mur : 1 jarres, 2 bois rangé, 3 banc de terre, 4 paniers de grain,
    5 arbuste en caisse de briques, 6 étoffes sur un râtelier."""
    t = Iso(72, 72, 34, 40)
    if n == 1:
        jarre(t, 19, 26, 50)
        jarre(t, 15, 40, 55)
        jarre(t, 12, 50, 50)
    elif n == 2:
        buches(t, 2, 2, 15, 3)
    elif n == 3:
        t.boite(0, 22, 0, 8, 0, 6, enduit(TERRE, 7, 0.08), uni((214, 172, 126)))
        t.dessus(3, 13, 1, 7, 7, uni((150, 78, 64), 5, 0.2))
        jarre(t, 11, 50, 52)
    elif n == 4:
        panier(t, 0, 0, (222, 184, 104))
        panier(t, 11, 2, (176, 132, 82))
        panier(t, 4, 12, (150, 78, 64))
    elif n == 5:
        t.boite(0, 13, 0, 13, 0, 7, B.briques(g=8), uni((92, 66, 52)))
        t.coller(feuillage(1, 0.6), 34, 48)
    else:
        linge(t, 0, 25, 4, 19)
    return pied(t.image())


def place_arbre():
    """Le vieil arbre de la place, dans sa margelle de briques où l'on s'assoit."""
    t = Iso(150, 190, 74, 140)
    t.boite(-19, 19, -19, 19, 0, 7, B.briques((186, 126, 88), 91), uni((222, 178, 130)))
    t.dessus(-14, 14, -14, 14, 7, uni((112, 80, 58), 28, 0.3))
    x, y = 74, 135
    for dx, larg in ((0, 5.0), (-1, 4.0)):
        m = (np.abs(t.x - x - np.sin((y - t.y) * 0.09) * 3 - dx) < larg + np.clip(6 - (y - t.y), 0, 6) * 0.6) & (t.y <= y) & (t.y > y - 60)
        t._poser(m, np.where((t.x < x - 1)[..., None], np.array((158, 122, 88.)), np.array((92, 64, 52.)))
                 * (0.84 + 0.3 * B._bruit(np.floor(t.x / 2), np.floor(t.y / 5), 93))[..., None], trait=(dx != 0))
    a, b = feuillage(1), feuillage(3)
    for img, dx, dy in ((b, -26, -36), (b.transpose(Image.FLIP_LEFT_RIGHT), 27, -38), (a, 1, -52),
                        (a.transpose(Image.FLIP_LEFT_RIGHT), -16, -26), (a, 17, -27)):
        t.coller(img, x + dx, y + dy - 8)
    jarre(t, 14, 110, 144)
    return pied(t.image())


def etal(n):
    """Étal de marché : 1 grains et fruits sous une toile ocre rouge, 2 poteries et étoffes sous une natte."""
    t = Iso(96, 100, 46, 62)
    toile = rayures((206, 184, 144), (150, 78, 64), 6) if n == 1 else natte
    for u, v in ((0, 5), (32, 5)):
        t.gauche(v + 2, u, u + 2, 0, 32, uni((120, 80, 52)))
    t.boite(2, 32, 14, 28, 0, 10, planches(BOIS, 12), planches((168, 124, 82), 13))
    if n == 1:
        for k, teinte in enumerate(((222, 184, 104), (150, 62, 58), (110, 128, 70))):
            t.boite(4 + k * 9, 11 + k * 9, 16, 25, 10, 13, natte, uni(teinte, 40 + k, 0.5))
    else:
        jarre(t, 13, 28, 70)
        jarre(t, 11, 39, 73)
        t.boite(20, 30, 16, 25, 10, 14, uni((206, 178, 132)), uni((92, 108, 122), 6, 0.2))
    for u, v in ((-1, 21), (33, 21)):
        t.gauche(v + 2, u, u + 2, 0, 31, uni((132, 88, 58)))
    t.dessus(-2, 36, 4, 24, 33, toile)
    t.gauche(24, -2, 36, 29, 33, lambda u, z: toile(u, z * 0) * 0.8)
    t.droite(36, 4, 24, 29, 33, lambda v, z: toile(v, z * 0) * 0.8)
    if n == 1:
        jarre(t, 15, 20, 88)
    else:
        jarre(t, 18, 66, 92)
    return pied(t.image())


DESSINS = {"maison_cite_5": maison_patio,
           **{"torchis_cite_%d" % n: (lambda n=n: torchis(n)) for n in (1, 2)},
           **{"hutte_cite_%d" % n: (lambda n=n: hutte(n)) for n in (1, 2)},
           **{"champ_cite_%d" % n: (lambda n=n: champ(n)) for n in (1, 2, 3)},
           **{"cour_%d" % n: (lambda n=n: cour(n)) for n in range(1, 6)},
           **{"devant_%d" % n: (lambda n=n: devant(n)) for n in range(1, 7)},
           "place_arbre": place_arbre, "etal_1": lambda: etal(1), "etal_2": lambda: etal(2)}


def main():
    ecrits = []
    for nom, f in DESSINS.items():
        rel = "%s/%s.png" % (DOSSIER, nom)
        a_l_echelle(nom, f()).save(os.path.join(ASSETS, rel))
        ecrits.append(rel)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ecrits))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ecrits), "images")


if __name__ == "__main__":
    main()
