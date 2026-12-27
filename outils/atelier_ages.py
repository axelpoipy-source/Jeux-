#!/usr/bin/env python3
"""L'atelier après la préhistoire (demande d'Axel du 24/12 : « très carré, très quadrillé »).

Même principe que l'atelier de la préhistoire (outils/atelier_prairie.py) : un vrai sol peint sans motif
visible, et dessus une surface de travail au contour naturel, qui a ses plis, ses cassures et son ombre.

- bronze   : toile de lin froissée, galon de laine et franges, sur la terre battue d'une maison ;
- fer      : épais plateau de chêne encore bordé d'écorce, sur le sol noirci d'une forge ;
- classique: dalle de marbre veiné aux bords ébréchés, frise de vagues, sur un dallage où l'herbe pousse ;
- industriel : tablier de cuir riveté, sur un sol d'atelier jonché de limaille et de copeaux.
- medieval : peau de vélin au rinceau peint, sur un pavé de galets jonché de paille.
- moderne  : plateau de bouleau moulé en galet, sur un sol de granito aux éclats de marbre ;
- futur    : nacre de céramique bordée d'un trait de lumière, sur le sable de Mars où la mousse a pris.

Chaque époque a aussi son cadre d'écran (tresse, chaîne, rameau d'olivier, vigne) et ses écuelles, où sont
posées les choses du stock à la place des cases carrées.

Usage : python3 outils/atelier_ages.py [époque…]   (écrit assets/ui/<époque>/atelier_*.png)
"""
import bisect
import functools
import json
import math
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw

import atelier_prairie as ap
import atelier_sols as sols
from atelier_prairie import bruit, flou
from atelier_sols import UN, Sol, dalles, marche

pp = ap.pp
W, H = ap.PEAU_W, ap.PEAU_H
PALETTES = ("antiquite", "antiquite_pixellab", "prehistoire_pixellab", "cinematique_pixellab")
DOSSIERS = {"bronze": "antiquite", "fer": "fer", "classique": "classique", "medieval": "medieval",
            "industriel": "industriel", "moderne": "moderne", "futur": "futur"}
EN_PLUS = {"moderne": ("moderne",), "futur": ("moderne", "futur")}      # couleurs propres à ces époques seules
epoque_en_cours = ""
Y, X = np.mgrid[0:H, 0:W].astype(float)
U0, V0 = X - W / 2, Y - H / 2
TRAME = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16


# ------------------------------------------------------------------ couleurs
@functools.lru_cache
def _table(epoque=""):
    feu = {(222, 148, 103), (234, 169, 119), (226, 118, 106)}       # paillettes saumon, comme dans atelier_prairie
    p = set(pp.couleurs_permises())
    for nom in PALETTES + EN_PLUS.get(epoque, ()):
        d = json.load(open(os.path.join(ap.RACINE, "data/palettes/%s.json" % nom)))
        p |= {pp._rgb(c) for c in d["couleurs"].values()}
    p = np.array(sorted(c for c in p if c not in feu and not pp.est_feu(c)))
    return p, pp.lab(p).astype(np.float32)


def quantifier(im):
    """Chaque pixel opaque prend la couleur permise la plus proche (par parts, pour la mémoire)."""
    rgb, lab = _table(epoque_en_cours)
    a = np.asarray(im.convert("RGBA")).copy()
    op = a[..., 3] > 128
    code = a[op][:, :3].astype(np.int64) @ np.array([65536, 256, 1])
    uniq, inv = np.unique(code, return_inverse=True)
    c = np.stack([uniq >> 16, (uniq >> 8) & 255, uniq & 255], -1)
    res = np.empty((len(uniq), 3), np.uint8)
    for i in range(0, len(uniq), 20000):
        q = pp.lab(c[i:i + 20000]).astype(np.float32)
        d = (q ** 2).sum(1)[:, None] - 2 * q @ lab.T + (lab ** 2).sum(1)[None]
        res[i:i + 20000] = rgb[d.argmin(1)]
    a[op, :3] = res[inv.reshape(-1)]
    a[~op] = 0
    a[op, 3] = 255
    return Image.fromarray(a, "RGBA")


ap.couleurs = quantifier            # les sols de Sol.image() prennent la même table


# ------------------------------------------------------------------ outils communs
def onde(graine, pas, force):
    return (bruit(H, W, graine, pas) - .5) * 2 * force


def eclairage(relief, force=1.0):
    """Lumière d'un relief en pixels, soleil en haut à gauche."""
    gy, gx = np.gradient(relief)
    return np.clip(1 + (gx * .75 + gy) * force, .5, 1.45)


def pli(relief, x0, y0, x1, y1, creux, large=7):
    """Un faux pli : une crête étroite qui s'efface à ses deux bouts."""
    ux, uy = x1 - x0, y1 - y0
    n = math.hypot(ux, uy)
    u = ((U0 - x0) * ux + (V0 - y0) * uy) / n / n
    v = (-(U0 - x0) * uy + (V0 - y0) * ux) / n + 7 * np.sin(u * 3.4)
    relief += creux * np.exp(-(v / large) ** 2) * np.clip(1 - np.abs(u - .5) / .6, 0, 1)


def poser(px, plein, ombre_c, portee=1.0):
    """L'image finale : la surface, et son ombre tramée sur le sol (jamais de demi-transparence)."""
    ombre = np.zeros((H, W))
    leve = bruit(H, W, 21, 38)
    for dx, dy, f in ((2, 3, 175), (4, 6, 130), (6, 10, 70)):
        dx, dy = round(dx * portee), round(dy * portee)
        dec = np.zeros((H, W), bool)
        dec[dy:, dx:] = plein[:-dy, :-dx]
        ombre = np.maximum(ombre, dec * f * (.75 + .4 * leve))
    for dx, dy in ((-1, 0), (0, -1), (1, 0)):
        ombre = np.maximum(ombre, np.roll(plein, (dy, dx), (0, 1)) * 90)
    trame = np.tile(TRAME, (H // 4, W // 4))
    out = np.zeros((H, W, 4))
    out[(ombre / 165 > trame + .06) & ~plein] = ombre_c + (255,)
    out[plein, :3] = px[plein]
    out[plein, 3] = 255
    return quantifier(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA"))


def bande(dessin, periode, haut, k=6):
    """Un galon répété : « dessin » peint une période en grand, réduite ensuite. -> tableau RGBA."""
    im = Image.new("RGBA", (periode * k, haut * k), (0, 0, 0, 0))
    dessin(ImageDraw.Draw(im), k)
    return np.asarray(im.convert("RGBa").resize((periode, haut), Image.BOX).convert("RGBA")).astype(float)


def border(px, galon, s, e, debut, lumiere=None, usure=None):
    """Peint le galon le long du bord : s, abscisse le long du bord ; e, distance au bord."""
    h, l = galon.shape[:2]
    i = np.floor(e - debut).astype(int)
    dans = (i >= 0) & (i < h)
    g = galon[np.clip(i, 0, h - 1), np.floor(s).astype(int) % l]
    a = (g[..., 3:] / 255) * dans[..., None]
    if usure is not None:
        a = a * usure[..., None]
    c = g[..., :3] if lumiere is None else g[..., :3] * lumiere[..., None]
    return px * (1 - a) + c * a


def teinte(c, m):
    return np.array(c, float)[None, None] * np.asarray(m)[..., None]


def degrade(v, arrets):
    return np.stack([np.interp(v, [a for a, _ in arrets], [c[k] for _, c in arrets]) for k in range(3)], -1)


# ------------------------------------------------------------------ âge du bronze
def sol_bronze():
    """Terre battue d'une maison : argile tassée et craquelée, cendre, paille, tessons et charbons."""
    s = Sol(61)
    use, cendre = s.bruit(1, 210), marche(s.bruit(2, 120), .62, .86)
    n, f = dalles(6100, 84)
    sec = marche(s.bruit(3, 150), .52, .7)
    s.fond(((116, 88, 62), 1), ((138, 108, 76), marche(use, .4, .8)), ((88, 66, 48), marche(use, .38, .1)),
           ((112, 102, 92), cendre * .55), relief=.2, grain=.05)
    s.eclairer(15 * s.bruit(4, 90) + 5 * s.bruit(5, 26) + np.minimum(f, 3) * sec, .1)
    s.px *= (1 - .3 * marche(1.6 - f, 0, 1.4) * sec)[..., None]                 # craquelures de séchage
    s.gravier(1500, [(150, 124, 94), (98, 76, 56), (128, 116, 102)], None, 3)
    s.gravier(420, [(52, 44, 40), (38, 32, 32)], cendre * .9 + .04, 3)           # charbons
    s.gravier(90, [(168, 98, 66), (146, 82, 56)], None, 5)                       # tessons
    paille = marche(s.bruit(6, 110), .5, .8) * .9 + .05
    s.brindilles(1700, [(206, 178, 116), (180, 148, 90), (222, 200, 144), (150, 122, 74)], paille, (6, 17))
    return s.image(.42)


def toile():
    """Toile de lin tissée à la main : froissée, un peu de travers, galon de laine teinte, franges aux deux bouts."""
    a = .022
    u = U0 * math.cos(a) + V0 * math.sin(a) + onde(1, 210, 9) + onde(2, 60, 3)
    v = -U0 * math.sin(a) + V0 * math.cos(a) + onde(3, 230, 13) + onde(4, 70, 4)
    lu, lv = 306, 178
    eu, ev = lu - np.abs(u), lv - np.abs(v)
    coin = 26 - np.hypot(np.clip(26 - eu, 0, None), np.clip(26 - ev, 0, None))   # coins ronds, pas équerrés
    e = np.minimum(np.minimum(eu, ev), coin)
    plein = e > 0
    rng = np.random.RandomState(5)
    relief = 8 * bruit(H, W, 6, 130) + 3 * bruit(H, W, 7, 48) + 4 * (1 - np.exp(-np.clip(e, 0, 99) / 5))
    for p in ((-300, -160, -90, -70, 4.2), (300, 165, 110, 60, 4.4), (290, -150, 150, -40, 3.2), (-290, 150, -170, 40, 3.4),
              (-60, 180, 30, 60, 3), (40, -180, -10, -90, 2.8), (-310, 10, -200, -14, 3), (120, 20, 230, -10, 2)):
        pli(relief, *p)
    lum = eclairage(flou(relief / 30, 1.4) * 30, .62)
    # tissage : fils de chaîne et de trame d'épaisseur inégale, usure plus claire au milieu
    iu, iv = np.floor(u).astype(int) + 400, np.floor(v).astype(int) + 300
    fil_u, fil_v = rng.normal(0, .045, 900), rng.normal(0, .05, 700)
    # (un fil plus gros ne se suit que sur quelques centimètres : de longues raies feraient un quadrillage)
    tissage = 1 + fil_u[iu // 2] * marche(bruit(H, W, 10, 34), .5, .8) + fil_v[iv // 2] * marche(bruit(H, W, 11, 34), .5, .8)
    tissage += np.where((iu // 2 + iv // 2) % 2, .03, -.03) + .02 * rng.uniform(-1, 1, (H, W))
    ton = bruit(H, W, 8, 90)
    px = degrade(ton, [(0, (176, 158, 122)), (.5, (201, 184, 148)), (1, (216, 202, 168))]) * tissage[..., None]
    tache = marche(bruit(H, W, 9, 60), .74, .95)
    px = px * (1 - .16 * tache[..., None])

    def galon(d, k):
        r1, r2, b, o = (110, 36, 32), (152, 58, 46), (50, 64, 104), (214, 182, 110)
        d.rectangle([0, 0, 40 * k, 2 * k], fill=b)
        d.rectangle([0, 4 * k, 40 * k, 20 * k], fill=r1)
        d.line([(i * k, (12 + 5 * math.sin(i / 40 * 2 * math.pi)) * k) for i in range(-2, 43)], fill=r2, width=4 * k)
        for x, y in ((10, 9), (30, 15)):                              # une spirale de fil clair dans chaque creux
            pts = [((x + r * .30 * math.cos(r * .9)) * k, (y + r * .30 * math.sin(r * .9)) * k) for r in np.arange(0, 13, .3)]
            d.line(pts, fill=o, width=int(1.3 * k))
        d.rectangle([0, 22 * k, 40 * k, 24 * k], fill=b)
    g = bande(galon, 40, 25)
    s = np.where(eu < ev, v, u)
    tour = np.where((eu < 60) & (ev < 60), 60 - np.hypot(60 - eu, 60 - ev), np.minimum(eu, ev))   # le galon tourne en rond
    px = border(px, g, s + 400, tour, 9, tissage)
    px *= lum[..., None]
    # franges de fils tors, aux deux bouts
    long = 15 + 5 * rng.rand(700)[np.floor(v / 5).astype(int) + 300]
    d_f = np.abs(u) - lu
    meche = (np.floor(v + 2.2 * np.sin(d_f / 6 + np.floor(v / 5) * 1.7)).astype(int) % 5) < 3
    franges = (d_f >= -1) & (d_f < long) & meche & (np.abs(v) < lv - 12)
    clair = .72 + .2 * ((np.floor(d_f).astype(int) // 2 + np.floor(v / 5).astype(int)) % 2)
    px[franges] = teinte((206, 188, 150), clair)[franges]
    return poser(px, plein | franges, (62, 44, 32), .8)


# ------------------------------------------------------------------ âge du fer
def sol_fer():
    """Sol d'une forge : terre noircie, cendres grises, scories, battitures de fer et charbon de bois."""
    s = Sol(62)
    noir, cendre = s.bruit(1, 170), marche(s.bruit(2, 100), .56, .84)
    s.fond(((74, 60, 50), 1), ((50, 42, 38), marche(noir, .4, .75)), ((98, 78, 60), marche(noir, .34, .08) * .8),
           ((112, 106, 100), cendre * .6), relief=.34, grain=.08)
    s.eclairer(14 * s.bruit(3, 80) + 6 * s.bruit(4, 22), .11)
    s.gravier(2600, [(94, 88, 84), (62, 56, 54), (118, 108, 98), (84, 66, 52)], None, 4)
    s.gravier(1500, [(34, 30, 32), (44, 40, 42), (26, 25, 32)], marche(noir, .35, .7) * .9 + .05, 6)
    s.gravier(260, [(122, 74, 48), (92, 58, 42)], None, 4)                        # rouille
    s.gravier(300, [(146, 146, 150), (122, 124, 132)], marche(noir, .5, .8), 2)   # battitures qui luisent
    s.brindilles(420, [(150, 122, 78), (112, 90, 60)], marche(s.bruit(5, 120), .55, .8), (5, 13))
    return s.image(.5)


def plateau():
    """Plateau de chêne fendu dans un tronc : écorce sur les deux longs côtés, nœuds, fentes, brûlures du métal chaud."""
    rng = np.random.RandomState(9)
    x1 = np.arange(W)

    def rive(graine, base):
        b = bruit(4, W, graine, 150)[0] * 30 + bruit(4, W, graine + 1, 48)[0] * 9
        return base + b + 7 * np.sin(x1 / W * 5 + graine)
    haut, bas = rive(31, 150)[None], rive(33, 154)[None]
    flanc = V0 + np.where(V0 < 0, haut, -bas)                         # > 0 (haut) ou < 0 (bas) : dans le bois
    ev = np.where(V0 < 0, V0 + haut, bas - V0) + onde(35, 9, 2.2)
    bout = 322 + 5 * np.sin(V0 / 60 + 1) - np.abs(U0 + V0 * np.where(U0 < 0, .05, -.03)) + onde(36, 12, 1.6)
    # le bout se fend : quelques entailles le long du fil
    for sens, y0, prof, large in ((-1, -46, 66, 3.6), (-1, 72, 40, 2.6), (1, 12, 84, 4), (1, -88, 38, 2.4)):
        d = 326 - sens * U0
        axe = y0 + 5 * np.sin(d / 23)
        bout = np.where((d < prof) & (np.abs(V0 - axe) < large * (1 - d / prof)), -1, bout)
    e = np.minimum(ev, bout)
    plein = e > 0
    # fil du bois : lignes presque droites, qui s'écartent autour des nœuds
    fil = V0 + onde(37, 260, 26) + onde(38, 90, 6)
    noeuds = [(-168, -52, 15), (96, 62, 19), (214, -76, 11), (-30, 96, 9)]
    proche = np.zeros((H, W))
    for nx, ny, r in noeuds:
        dx, dy = (U0 - nx) / 2.3, V0 - ny
        d = np.hypot(dx, dy)
        fil += np.sign(dy) * -r * 1.5 * np.exp(-(d / (r * 1.7)) ** 2) * np.minimum(1, np.abs(dy) / 4)
        proche = np.maximum(proche, np.exp(-(d / r) ** 2))
    cernes = np.interp(fil, np.arange(-400, 401), np.convolve(rng.normal(0, 1, 803), np.ones(3) / 3, "valid"))
    larges = np.interp(fil, np.arange(-400, 401, 13), rng.uniform(-1, 1, 62))
    fibres = np.zeros((H, W))                                         # petits vaisseaux sombres, allongés dans le fil
    fibres = np.repeat(rng.uniform(0, 1, (H, W // 14 + 1)), 14, 1)[:, :W]
    ton = .55 + .2 * larges + .15 * cernes - .5 * proche + .12 * (bruit(H, W, 39, 120) - .5)
    px = degrade(ton, [(0, (84, 58, 40)), (.3, (128, 94, 62)), (.55, (160, 124, 84)), (.8, (182, 146, 102)), (1.1, (200, 168, 124))])
    px *= np.where(fibres > .93, .84, 1)[..., None]
    # cernes des nœuds
    for nx, ny, r in noeuds:
        d = np.hypot((U0 - nx) / 1.5, V0 - ny) + onde(40, 16, 1.5)
        m = np.clip((r * .75 - d) / 2, 0, 1)[..., None]
        px = px * (1 - m) + teinte((92, 60, 40), .85 + .22 * np.sin(d * 1.9)) * m
    # aubier clair, puis écorce crevassée
    aubier = marche(24 - ev, 0, 9)[..., None] * .5
    px = px * (1 - aubier) + teinte((206, 178, 134), .92 + .1 * cernes) * aubier
    relief = 6 * (1 - np.exp(-np.clip(e, 0, 99) / 6)) + 3 * bruit(H, W, 41, 90) - .8 * np.abs(cernes)
    ecorce = ev < 11 + onde(42, 40, 3)
    crev = bruit(H, W, 43, 8) + .5 * bruit(H, W, 44, 18)
    px = np.where(ecorce[..., None], degrade(crev, [(.3, (40, 30, 26)), (.7, (78, 58, 44)), (1.2, (122, 98, 76))]), px)
    relief = np.where(ecorce, 9 * np.sqrt(np.clip(ev, 0, 12) / 12) + 3 * crev, relief + 5)
    # traces de travail : coups de marteau, brûlures rondes, entailles
    for _ in range(46):
        cx, cy, r = rng.uniform(-280, 280), rng.uniform(-120, 120), rng.uniform(2, 4.5)
        relief -= 1.5 * np.exp(-(((U0 - cx) ** 2 + (V0 - cy) ** 2) / r / r))
    for cx, cy, r in ((-236, 64, 15), (-214, 82, 9), (176, -14, 12), (30, -104, 14), (262, 60, 8)):
        d = np.hypot((U0 - cx) * .7 + (V0 - cy) * .25, V0 - cy) + onde(45, 22, 11) + onde(48, 7, 3)
        m = (np.clip((r - d) / 9, 0, 1) * .6)[..., None]
        px = px * (1 - m) + np.array((48, 36, 32)) * m
    for _ in range(38):
        cx, cy, t, n = rng.uniform(-270, 270), rng.uniform(-115, 115), rng.uniform(-1.2, 1.2), rng.randint(7, 24)
        for i in range(n):
            iy, ix = int(cy + H / 2 + math.sin(t) * i), int(cx + W / 2 + math.cos(t) * i)
            px[iy, ix] *= .72
            px[iy + 1, ix] *= 1.1
    px *= eclairage(relief, .34)[..., None]
    # la tranche du bas, dans l'ombre : le plateau a une épaisseur
    epais = np.zeros((H, W), bool)
    for k in range(1, 8):
        epais[k:] |= plein[:-k]
    epais &= ~plein
    px[epais] = (teinte((74, 52, 38), .8 + .35 * bruit(H, W, 46, 7)))[epais]
    return poser(px, plein | epais, (26, 24, 28), 1.2)


# ------------------------------------------------------------------ Antiquité classique
FLEURS = (0, 4, 10)                  # pâquerettes, bleuets, fleurs jaunes


def sol_classique():
    """Cour dallée de pierres irrégulières, blondes ; herbe rase, mousse et thym entre les joints."""
    s = Sol(63)
    n, f = dalles(6300, 118, .46)
    rng = np.random.RandomState(4)
    tons = np.array([(176, 156, 126), (188, 170, 140), (160, 142, 118), (180, 150, 116), (168, 158, 142)], float)
    s.px = tons[rng.randint(0, 5, n.max() + 1)][n] * rng.uniform(.9, 1.06, n.max() + 1)[n][..., None]
    s.px *= (1 + .26 * (s.bruit(1, 60) - .5) + .16 * (s.bruit(2, 14) - .5) + .035 * rng.uniform(-1, 1, n.shape))[..., None]
    s.eclairer(9 * (1 - np.exp(-f / 4)) + 7 * s.bruit(3, 40) + 2.5 * s.bruit(4, 12), .13)
    large = 5 + 5 * s.bruit(5, 90)
    joint = marche(large - f, 0, 2)
    vert = marche(s.bruit(6, 130), .3, .62)
    terre = np.array([92, 74, 54]) * (1 - vert[..., None]) + np.array([66, 78, 42]) * vert[..., None]
    s.px = s.px * (1 - joint[..., None]) + terre * joint[..., None] * (.85 + .3 * s.bruit(7, 9))[..., None]
    trous = marche(s.bruit(8, 7), .84, .92) * marche(s.bruit(9, 70), .4, .7)      # pierre piquée par le temps
    s.px *= (1 - .2 * trous)[..., None]
    s.gravier(700, [(150, 134, 110), (120, 104, 84)], joint * .9 + .03, 3)
    s.herbe(9000, sols.VERTS + sols.SEC[:1], joint * vert, (4, 9), .7)
    s.touffes(420, sols.VERTS + sols.SEC, joint * vert * .5, (7, 13))
    s.dessins(sols.details("herbe", *FLEURS), 16, 120, marche(joint * vert, .5, .9), sols.VERTS)
    return s.image(.3)


def marbre():
    """Dalle de marbre blanc veiné, bords éclatés, coin perdu ; une frise de vagues gravée, à demi usée."""
    rng = np.random.RandomState(12)
    n, f = dalles_locales(77, 34)
    a = -.016
    u = U0 * math.cos(a) + V0 * math.sin(a)
    v = -U0 * math.sin(a) + V0 * math.cos(a)
    lu, lv = 312, 176
    eu, ev = lu - np.abs(u) + 5 * np.sin(v / 70 + 2), lv - np.abs(v) + 4 * np.sin(u / 95)
    bord0 = np.minimum(eu, ev)
    # éclats : chaque facette de pierre du bord recule plus ou moins, certaines manquent
    recul = flou(np.minimum(np.maximum(0, rng.gamma(.8, 4.5, n.max() + 1) - 3), 9)[n] / 20, 1.6) * 20
    casse = np.clip(30 - np.hypot(np.clip(30 - eu, 0, None), np.clip(30 - ev, 0, None)), -99, 30)
    e = np.minimum(bord0, casse) - np.minimum(recul, 15) + onde(50, 7, 1.4)
    # coin bas droit cassé net, son morceau à côté
    c1 = (lu - u) * .62 + (lv - v) * .9 - 62 + onde(51, 30, 9)
    morceau = (c1 < -9) & (np.minimum(eu, ev) - 4 + onde(50, 7, 1.4) > 0) & (casse > 3)
    plein = ((e > 0) & (c1 > 0)) | morceau
    d = ap._distance(plein, 40)
    # veines : lignes de crête d'un bruit étiré en biais, fines et ramifiées, bordées d'un nuage gris
    b1 = (U0 * .55 - V0) / 190 + .8 * bruit(H, W, 52, 170) + .16 * bruit(H, W, 53, 40) + .05 * bruit(H, W, 54, 12)
    b2 = (U0 * .8 - V0 * .5) / 120 + .9 * bruit(H, W, 55, 120) + .2 * bruit(H, W, 56, 34) + .06 * bruit(H, W, 57, 10)
    crete = lambda b, large: np.abs((b + .3) % 1 - .5) * large           # distance approchée à la veine, en pixels
    v1, v2 = crete(b1, 170), crete(b2, 130)
    v1 = v1 + 5 * marche(bruit(H, W, 88, 90), .45, .75)                  # elles s'effacent par endroits
    v2 = v2 + 4 * marche(bruit(H, W, 89, 60), .35, .6)
    epaisse = bruit(H, W, 60, 60)
    nuage = bruit(H, W, 58, 130) * .6 + bruit(H, W, 87, 34) * .4 + .035 * rng.normal(0, 1, (H, W))
    px = degrade(nuage, [(.1, (196, 188, 174)), (.5, (214, 207, 193)), (.9, (228, 220, 204))])
    for m, c, k in ((marche(16 - v1, 0, 16), (176, 171, 164), .5), (marche(.4 + 1.8 * epaisse - v1, 0, 1), (136, 130, 126), .7),
                    (marche(1.5 * epaisse - .2 - v2, 0, .7), (150, 134, 116), .6)):
        m = (m * k)[..., None]
        px = px * (1 - m) + np.array(c) * m
    # frise gravée : vagues déferlantes (« postes »), creusée dans le relief
    def vagues(dr, k):
        dr.line([(0, 2 * k), (44 * k, 2 * k)], fill=(0, 0, 0, 255), width=int(1.6 * k))
        dr.line([(0, 22 * k), (44 * k, 22 * k)], fill=(0, 0, 0, 255), width=int(1.6 * k))
        for x0 in (-44, 0, 44):
            pts = []
            for t in np.linspace(0, 1, 60):                            # la pente, puis la volute qui s'enroule
                if t < .45:
                    q = t / .45
                    pts.append(((x0 + 34 * q - 2) * k, (18 - 11.5 * math.sin(q * math.pi / 2)) * k))
                else:
                    q = (t - .45) / .55
                    r, an = 6.2 * (1 - .8 * q), -math.pi / 2 + q * 3.1 * math.pi
                    pts.append(((x0 + 32 + r * math.cos(an)) * k, (12.6 + r * math.sin(an)) * k))
            dr.line(pts, fill=(0, 0, 0, 255), width=int(2.2 * k), joint="curve")
    g = bande(vagues, 44, 25)[..., 3] / 255
    i = np.floor(bord0 - 17).astype(int)
    s = np.floor(np.where(eu < ev, v, u) + 440).astype(int) % 44
    creux = np.where((i >= 0) & (i < 25), g[np.clip(i, 0, 24), s], 0)
    creux *= np.clip((np.maximum(eu, ev) - 19) / 2, 0, 1)
    creux *= .35 + .65 * marche(bruit(H, W, 61, 60), .3, .55)
    creux *= plein
    relief = 6 * (1 - np.exp(-d / 3.5)) + 2.5 * bruit(H, W, 62, 70) + 1.2 * bruit(H, W, 63, 16) - 1.7 * creux
    px *= eclairage(relief, .34)[..., None]
    px *= (1 - .26 * creux)[..., None]
    # une fêlure traverse la dalle depuis le coin cassé
    fel = np.abs((V0 - 40) - (U0 - 60) * .62 + onde(64, 40, 16) + onde(65, 10, 4))
    px[(fel < 1.1) & (U0 > 60) & plein] *= .62
    epais = np.zeros((H, W), bool)
    for k in range(1, 8):
        epais[k:] |= plein[:-k]
    epais &= ~plein
    px[epais] = teinte((142, 134, 126), .78 + .4 * bruit(H, W, 66, 9))[epais]
    return poser(px, plein | epais, (72, 60, 46), 1.1)


def dalles_locales(graine, cote):
    """Facettes de pierre à la taille de la surface de travail : (numéro, distance à l'arête)."""
    rng = np.random.RandomState(graine)
    nj, ni = H // cote + 1, W // cote + 1
    p = np.array([((i + rng.uniform(0, 1)) * cote, (j + rng.uniform(0, 1)) * cote) for j in range(nj) for i in range(ni)])
    d1, d2, n = np.full((H, W), 1e9), np.full((H, W), 1e9), np.zeros((H, W), int)
    for k, (cx, cy) in enumerate(p):
        d = np.hypot(X - cx, Y - cy)
        pres = d < d1
        d2 = np.where(pres, d1, np.minimum(d2, d))
        n[pres] = k
        d1 = np.minimum(d1, d)
    return n, d2 - d1


# ------------------------------------------------------------------ Moyen Âge
def sol_medieval():
    """Pavé de galets de rivière, polis par les pas, jonché de paille et d'un peu de terre."""
    s = Sol(64)
    n, f = dalles(6400, 44, .4)
    rng = np.random.RandomState(6)
    tons = np.array([(112, 106, 100), (128, 120, 110), (98, 92, 90), (122, 106, 90), (104, 100, 96), (136, 124, 106)], float)
    s.px = tons[rng.randint(0, 6, n.max() + 1)][n] * rng.uniform(.82, 1.08, n.max() + 1)[n][..., None]
    s.px *= (1 + .3 * (s.bruit(2, 14) - .5) + .05 * rng.uniform(-1, 1, n.shape))[..., None]
    galet = np.sqrt(np.clip(f, 0, 20) / 20)
    s.eclairer(17 * galet + 2 * s.bruit(4, 12), .12)
    sale = marche(s.bruit(5, 140), .5, .85)                                        # la terre recouvre par endroits
    joint = np.maximum(marche(4.5 - f, 0, 3), marche(sale * 14 - f, 0, 4) * .9)[..., None]
    s.px = s.px * (1 - joint) + teinte((66, 52, 40), .8 + .4 * s.bruit(7, 9)) * joint
    s.gravier(900, [(100, 84, 66), (80, 70, 60)], joint[..., 0] * .8, 3)
    paille = marche(s.bruit(8, 130), .42, .78)
    s.brindilles(4200, [(204, 174, 108), (178, 146, 84), (224, 200, 140), (146, 118, 68)], paille * .95 + .03, (8, 22))
    s.herbe(1400, sols.SOMBRE + sols.VERTS, joint[..., 0] * marche(s.bruit(9, 120), .6, .8), (4, 8), .7)
    return s.image(.45)


def velin():
    """Peau de vélin : bords tirés et courbes, un peu roulés ; rinceau de vigne peint à la main tout autour."""
    lu0, lv0 = 318, 186
    u = U0 + onde(71, 200, 7) + onde(72, 50, 2.4)
    v = V0 + onde(73, 220, 9) + onde(74, 56, 3)
    # la peau séchée se creuse entre ses points de tension
    qu, qv = np.clip(np.abs(u) / lu0, 0, 1), np.clip(np.abs(v) / lv0, 0, 1)
    ev = lv0 - 24 * (1 - qu ** 2) + 7 * np.cos(u / 52) * (1 - qu) - np.abs(v)
    eu = lu0 - 26 * (1 - qv ** 2) - np.abs(v * 0) - np.abs(u) + np.where(u < 0, 9 * np.cos(v / 46), 0)
    coin = 40 - np.hypot(np.clip(40 - eu, 0, None), np.clip(40 - ev, 0, None))
    e = np.minimum(np.minimum(eu, ev), coin) + onde(75, 16, 1.2)
    plein = e > 0
    relief = 7 * bruit(H, W, 76, 150) + 2 * bruit(H, W, 77, 44)
    relief += 2.2 * np.exp(-(np.clip(e, 0, 99) - 4) ** 2 / 18)                      # le bord roule un peu
    for p in ((-310, -170, -190, -90, 2.8), (310, -170, 200, -96, 2.6), (-305, 170, -200, 84, 2.6), (310, 172, 190, 92, 3), (-20, -165, 10, -90, 1.6)):
        pli(relief, *p, large=9)
    lum = eclairage(flou(relief / 30, 1.5) * 30, .6)
    rng = np.random.RandomState(15)
    px = degrade(bruit(H, W, 78, 140) * .7 + bruit(H, W, 79, 26) * .3,
                 [(.1, (210, 188, 146)), (.45, (220, 201, 160)), (.9, (230, 214, 178))])
    px *= (1 + .035 * rng.normal(0, 1, (H, W)) + .05 * (bruit(H, W, 86, 6) - .5))[..., None]
    brun = np.exp(-np.clip(e, 0, 200) / 13)[..., None] * .5
    px = px * (1 - brun) + np.array((160, 118, 74)) * brun
    pores = rng.rand(H, W) > .985 - .02 * marche(bruit(H, W, 80, 70), .5, .8)
    px[pores] *= .92
    veines = np.abs(np.sin((U0 * .3 + V0 * .4 + onde(81, 120, 70) + onde(82, 30, 10)) / 40)) < .035
    px[veines] *= .95

    encre, vert, rouge, bleu, or_ = (62, 44, 34), (82, 104, 62), (156, 58, 46), (63, 79, 122), (196, 154, 76)

    def feuille(d, k, x, y, an, r, c):
        pts = []
        for i in range(25):                                            # feuille de vigne à trois lobes
            t = -math.pi * .86 + i / 24 * math.pi * 1.72
            q = r * (.62 + .38 * abs(math.cos(1.5 * t)))
            pts.append(((x + q * math.cos(an + t)) * k, (y + q * math.sin(an + t)) * k))
        d.polygon(pts, fill=c)
        d.line(pts + pts[:1], fill=encre, width=max(1, int(.8 * k)))
        d.line([(x * k, y * k), ((x + r * .7 * math.cos(an)) * k, (y + r * .7 * math.sin(an)) * k)], fill=encre, width=int(.7 * k))

    P, B = 112, 38

    def rinceau(d, k):
        yy = lambda x: 19 + 8 * math.sin(x / P * 2 * math.pi)
        for cote, dec in ((1, 0), (-1, P / 2)):
            for x0 in (-P, 0, P):
                x = x0 + P / 4 + dec                                  # au sommet de l'onde : une vrille part vers le creux
                pts = [(x - 16, yy(x - 16))]
                for q in np.linspace(0, 1, 60):
                    r, an = 10.5 * (1 - .86 * q), cote * (-math.pi * .75 + q * 3.4 * math.pi)
                    pts.append((x + 4 + r * math.cos(an), 19 - cote * 3 + r * math.sin(an)))
                d.line([(a * k, b * k) for a, b in pts], fill=(92, 76, 46), width=int(1.5 * k), joint="curve")
                a, b = pts[-1]
                d.ellipse([(a - 2.4) * k, (b - 2.4) * k, (a + 2.4) * k, (b + 2.4) * k], fill=encre)
                d.ellipse([(a - 1.7) * k, (b - 1.7) * k, (a + 1.7) * k, (b + 1.7) * k], fill=(rouge, bleu)[cote > 0])
        d.line([(x * k, yy(x) * k) for x in range(-3, P + 4)], fill=encre, width=int(3 * k), joint="curve")
        d.line([(x * k, yy(x) * k) for x in range(-3, P + 4)], fill=(112, 128, 76), width=int(1.6 * k), joint="curve")
        for x, dy, an, c in ((4, -9, -1.9, rouge), (50, 9, 1.1, vert), (60, 9, 1.9, bleu), (106, -9, -1.2, vert), (28, 9, 1.4, vert), (84, -9, -1.4, vert)):
            for x0 in (-P, 0, P):
                d.line([((x + x0) * k, yy(x) * k), ((x + x0) * k, (yy(x) + dy * .6) * k)], fill=encre, width=int(1 * k))
                feuille(d, k, x + x0, yy(x) + dy * .4, an, 7.8, c)
    g = bande(rinceau, P, B)
    s = np.where(eu < ev, v, u)
    ailleurs = np.clip((np.maximum(eu, ev) - 47) / 3, 0, 1)                          # les coins ont leur propre fleur
    usure = ailleurs * (.8 + .2 * marche(bruit(H, W, 83, 20), .25, .5))
    px = border(px, g, s + P * 5, np.minimum(eu, ev), 9, None, usure)

    def fleur(d, k):
        for i in range(8):
            a = i * math.pi / 4
            c = (rouge, bleu)[i % 2]
            x, y = 24 + 11 * math.cos(a), 24 + 11 * math.sin(a)
            d.line([(24 * k, 24 * k), ((24 + 17 * math.cos(a)) * k, (24 + 17 * math.sin(a)) * k)], fill=encre, width=int(1.2 * k))
            d.ellipse([(x - 5.2) * k, (y - 5.2) * k, (x + 5.2) * k, (y + 5.2) * k], fill=encre)
            d.ellipse([(x - 4.2) * k, (y - 4.2) * k, (x + 4.2) * k, (y + 4.2) * k], fill=c)
            d.ellipse([(x - 1.6) * k, (y - 1.6) * k, (x + 1.2) * k, (y + 1.2) * k], fill=(218, 198, 156))
        d.ellipse([18.6 * k, 18.6 * k, 29.4 * k, 29.4 * k], fill=encre)
        d.ellipse([19.6 * k, 19.6 * k, 28.4 * k, 28.4 * k], fill=or_)
        for i in range(6):
            a = i * math.pi / 3
            d.ellipse([(24 + 2.6 * math.cos(a) - .8) * k, (24 + 2.6 * math.sin(a) - .8) * k, (24 + 2.6 * math.cos(a) + .8) * k, (24 + 2.6 * math.sin(a) + .8) * k], fill=(107, 74, 34))
    fl = bande(fleur, 48, 48)
    iu, iv = np.floor(eu - 6).astype(int), np.floor(ev - 6).astype(int)
    ici = (iu >= 0) & (iu < 48) & (iv >= 0) & (iv < 48)
    c = fl[np.clip(iv, 0, 47), np.clip(iu, 0, 47)]
    m = (c[..., 3:] / 255) * ici[..., None]
    px = px * (1 - m) + c[..., :3] * m
    px *= lum[..., None]
    # l'envers, plus sombre, se montre où le bord se relève
    leve = bruit(H, W, 84, 46)
    envers = np.zeros((H, W), bool)
    for k, seuil in ((1, .3), (2, .42), (3, .56), (4, .68)):
        dec = np.zeros((H, W), bool)
        dec[k:] = plein[:-k]
        envers |= dec & ~plein & (leve > seuil)
    px[envers] = teinte((150, 116, 78), .85 + .25 * bruit(H, W, 85, 7))[envers]
    return poser(px, plein | envers, (34, 28, 26), .9)


# ------------------------------------------------------------------ époque industrielle
def sol_industriel():
    """Sol d'un atelier de mécanique : terre battue et cendrée, huile, limaille, copeaux de laiton et sciure."""
    s = Sol(66)
    huile, sciure = marche(s.bruit(1, 150), .6, .74), marche(s.bruit(2, 130), .52, .8)
    s.fond(((86, 72, 60), 1), ((66, 58, 54), marche(s.bruit(3, 190), .4, .72)), ((108, 92, 74), marche(s.bruit(3, 190), .36, .1) * .7),
           ((150, 122, 84), sciure * .5), ((40, 34, 36), huile * .72), relief=.24, grain=.07)
    s.eclairer(9 * s.bruit(4, 90) + 4 * s.bruit(5, 24), .1)
    s.gravier(1500, [(104, 96, 90), (74, 66, 62), (126, 112, 98)], 1 - huile * .8, 3)
    s.gravier(700, [(36, 32, 36), (52, 46, 48)], None, 4)                          # escarbilles
    s.gravier(520, [(150, 150, 152), (184, 175, 162)], marche(s.bruit(6, 110), .5, .8), 2)      # limaille
    s.brindilles(900, [(178, 146, 84), (204, 174, 108), (146, 118, 68)], sciure * .9 + .02, (4, 10))
    s.brindilles(260, [(196, 154, 76), (227, 199, 126), (154, 112, 52)], marche(s.bruit(7, 100), .55, .8), (5, 9))      # copeaux de laiton
    return s.image(.4)


def tablier():
    """Grand tablier de cuir d'un mécanicien, étalé : bords coupés à la main, surpiqûre, rivets, taches d'huile."""
    u = U0 + onde(91, 230, 8) + onde(92, 60, 2.2)
    v = V0 + onde(93, 210, 8) + onde(94, 64, 2.4)
    qu = np.clip(np.abs(u) / 316, 0, 1)
    ev = 184 - 12 * np.cos(u / 118) * (1 - qu) - 10 * qu ** 3 - np.abs(v)
    eu = 316 - 10 * np.cos(v / 80) - np.abs(u)
    coin = 58 - np.hypot(np.clip(58 - eu, 0, None), np.clip(58 - ev, 0, None))
    e = np.minimum(np.minimum(eu, ev), coin) + onde(95, 12, .8)
    plein = e > 0
    relief = 9 * bruit(H, W, 96, 160) + 2.5 * bruit(H, W, 97, 40)
    for p in ((-300, -90, -60, -20, 3), (290, 120, 60, 40, 3.2), (-120, 170, -70, 40, 2.6), (150, -170, 90, -50, 2.6), (-280, 130, -160, 70, 2.4)):
        pli(relief, *p, large=8)
    relief += 2.6 * (1 - np.exp(-np.clip(e, 0, 99) / 4))
    relief -= 1.8 * np.exp(-((e - 13) / 2.2) ** 2)                                  # le cuir se creuse sous la couture
    rng = np.random.RandomState(17)
    px = degrade(bruit(H, W, 98, 150) * .7 + bruit(H, W, 99, 24) * .3,
                 [(.15, (112, 72, 46)), (.5, (134, 90, 58)), (.85, (156, 108, 72))])
    grain = bruit(H, W, 100, 5) - .5
    px *= (1 + .11 * grain + .03 * rng.normal(0, 1, (H, W)))[..., None]
    use = marche(bruit(H, W, 101, 90), .56, .82)[..., None] * .3                    # le cuir pâlit là où l'on travaille
    px = px * (1 - use) + np.array((184, 140, 98)) * use
    for cx, cy, r in ((-210, 88, 26), (186, -92, 20), (244, 66, 15), (-96, -118, 17), (40, 128, 22)):      # huile
        d = np.hypot(U0 - cx, (V0 - cy) * 1.2) + onde(102, 26, 10) + onde(103, 8, 2)
        m = (np.clip((r - d) / 7, 0, 1) * .5)[..., None]
        px = px * (1 - m) + np.array((54, 38, 34)) * m
    for _ in range(46):                                                             # griffures d'outils
        cx, cy, t, n = rng.uniform(-270, 270), rng.uniform(-140, 140), rng.uniform(-1.3, 1.3), rng.randint(8, 30)
        for i in range(n):
            iy, ix = int(cy + H / 2 + math.sin(t) * i), int(cx + W / 2 + math.cos(t) * i)
            px[iy, ix] *= .8
            px[iy + 1, ix] *= 1.1
    tour = np.arctan2(v / 184, u / 316) * 250                                       # abscisse le long du bord
    fil = (np.abs(e - 13) < 1.1) & (np.mod(tour, 7) < 4.6)
    px[fil] = (216, 190, 140)
    px[(e > 0) & (e < 2.4)] *= .72
    px *= eclairage(relief, .42)[..., None]
    for cx, cy in ((-292, -158), (292, -158), (-292, 158), (292, 158), (0, -168), (0, 164)):      # rivets et leur rosette
        d = np.hypot(U0 - cx, V0 - cy)
        lum = 1 - ((U0 - cx) * .6 + (V0 - cy) * .8) / 9
        px[d < 9] = teinte((98, 60, 40), np.ones((H, W)))[d < 9]
        px[d < 6.5] = np.clip(teinte((176, 134, 66), np.clip(lum, .5, 1.4)), 0, 255)[d < 6.5]
    return poser(px, plein, (28, 24, 26), 1.1)


# ------------------------------------------------------------------ ère moderne
def sol_moderne():
    """Granito : éclats de marbre de toutes tailles noyés dans un ciment clair, poli par les pas."""
    s = Sol(71)
    use = s.bruit(1, 220)
    s.fond(((118, 116, 112), 1), ((104, 106, 108), marche(use, .55, .85)), ((132, 128, 120), marche(use, .42, .12)), relief=.05, grain=.03)
    s.gravier(9000, [(146, 142, 132), (96, 98, 102), (160, 152, 136), (124, 120, 114)], None, 2)
    s.gravier(2600, [(196, 188, 170), (78, 82, 90), (150, 112, 96), (92, 116, 108), (172, 160, 138)], None, 4)
    s.gravier(620, [(212, 204, 186), (66, 72, 82), (160, 118, 100), (84, 112, 102)], None, 7)
    s.eclairer(5 * s.bruit(4, 130), .08)
    s.gravier(160, [(150, 122, 84), (184, 160, 116)], marche(s.bruit(6, 90), .6, .85), 2)          # sciure et rognures
    return s.image(.35)


def _galet(ru, rv, creux, graine):
    """Contour libre d'un plateau : grand galet au flanc creusé, comme une palette. -> distance au bord, en pixels."""
    u, v = U0 / ru, V0 / rv
    an = np.arctan2(v, u)
    r = (np.abs(u) ** 2.9 + np.abs(v) ** 2.9) ** (1 / 2.9)
    bord = 1 + .022 * np.cos(2 * an + 1) + .02 * np.cos(3 * an + graine) - creux * np.exp(-((an - 1.45) / .42) ** 2)
    return (bord - r) * min(ru, rv)


def contreplaque():
    """Plateau de bouleau moulé : chant feuilleté, fil du bois en long, nœuds pâles, ronds de tasse et traits de lame."""
    e = _galet(318, 188, .07, 2)
    plein = e > 0
    ond = bruit(H, W, 121, 170) * 60 + bruit(H, W, 122, 46) * 9
    fil = np.sin((V0 + ond) * .42) * .5 + np.sin((V0 + ond) * 1.7 + bruit(H, W, 123, 60) * 6) * .3
    for cx, cy, q in ((-170, -60, 15), (128, 84, 19), (226, -70, 12)):              # le fil contourne les nœuds
        d = np.hypot((U0 - cx) * .45, V0 - cy)
        fil = fil * (1 - np.exp(-(d / q) ** 2)) + np.sin(d * 1.3) * .6 * np.exp(-(d / q) ** 2)
    px = degrade(np.clip(.5 + fil * .22 + (bruit(H, W, 124, 120) - .5) * .7, 0, 1), [(0, (182, 152, 112)), (.5, (206, 180, 140)), (1, (226, 206, 172))])
    rng = np.random.RandomState(8)
    px *= (1 + .025 * rng.normal(0, 1, (H, W)))[..., None]
    for cx, cy, q in ((-236, 70, 21), (66, -120, 19)):                                # ronds de tasse
        d = np.abs(np.hypot(U0 - cx, V0 - cy) - q)
        px *= (1 - .16 * np.clip(1.6 - d, 0, 1) * marche(bruit(H, W, 125, 30), .3, .6))[..., None]
    for _ in range(26):
        cx, cy, t, n = rng.uniform(-230, 230), rng.uniform(-120, 120), rng.uniform(-.8, .8), rng.randint(10, 40)
        for i in range(n):
            iy, ix = int(cy + H / 2 + math.sin(t) * i), int(cx + W / 2 + math.cos(t) * i)
            px[iy, ix] *= .82
    chant = e < 9                                                                    # les plis collés, clairs et sombres
    px[chant] = np.where((np.floor(e / 1.5) % 2 == 0)[..., None], np.array((122, 84, 56), float), np.array((196, 160, 116), float))[chant]
    px[(e > 9) & (e < 10.6)] *= .72
    px[(e > 10.6) & (e < 12)] = (232, 220, 196)
    relief = 5 * (1 - np.exp(-np.clip(e, 0, 99) / 5)) + 3 * bruit(H, W, 126, 200)
    px *= eclairage(relief, .4)[..., None]
    return poser(px, plein, (30, 30, 34), 1.4)


# ------------------------------------------------------------------ le futur
def sol_futur():
    """Sable de Mars sous le dôme : rides du vent, cailloux de basalte, mousses et herbes que la colonie a semées."""
    s = Sol(74)
    y, x = np.mgrid[0:sols.H, 0:sols.L]
    vert = marche(s.bruit(1, 170), .6, .74)
    s.fond(((132, 74, 56), 1), ((112, 60, 48), marche(s.bruit(2, 180), .46, .75)), ((158, 94, 68), marche(s.bruit(2, 180), .42, .15) * .8),
           ((58, 88, 58), vert * .85), relief=.14, grain=.05)
    rides = np.sin(y / sols.H * math.tau * 34 + s.bruit(3, 120) * 11 + np.sin(x / sols.L * math.tau * 2) * 1.6)
    s.eclairer(12 * s.bruit(4, 110) + 1.5 * rides * (1 - vert), .12)
    s.gravier(1500, [(96, 52, 44), (172, 108, 80), (78, 46, 42)], 1 - vert * .7, 3)
    s.gravier(240, [(70, 60, 62), (88, 74, 72), (52, 44, 48)], 1 - vert, 7)
    mousse = [[(31, 68, 51), (54, 112, 74), (95, 158, 91), (156, 199, 122)], [(28, 56, 44), (46, 92, 62), (78, 134, 80), (130, 176, 106)]]
    s.herbe(15000, mousse, vert * .95, (4, 9), .7)
    s.touffes(110, mousse, vert * .8, (8, 15))
    return s.image(.4)


def nacre():
    """Table d'une seule coulée : céramique claire en forme de feuille, nervures à peine creusées, trait de lumière au bord."""
    e = _galet(318, 186, .05, 4)
    plein = e > 0
    t = np.clip(U0 / 300, -1, 1)
    relief = 5 * (1 - np.exp(-np.clip(e, 0, 99) / 7)) + 5 * bruit(H, W, 131, 210)
    axe = 16 * np.sin(U0 / 150)
    relief -= 1.8 * np.exp(-((V0 - axe) / 2.6) ** 2) * (1 - t ** 4)                   # la nervure, et ses branches
    for i in range(-5, 6):
        for s in (-1, 1):
            u0 = i * 54 + 12 * s
            d = U0 - u0 - (V0 - axe) * (1.5 if s > 0 else -.75)
            relief -= 1.1 * np.exp(-(d / 2.4) ** 2) * ((V0 - axe) * s > 0) * np.clip(1 - np.abs(V0) / 170, 0, 1)
    px = degrade(bruit(H, W, 132, 150) * .75 + bruit(H, W, 133, 40) * .25, [(.2, (172, 180, 196)), (.5, (197, 203, 214)), (.8, (222, 228, 238))])
    rng = np.random.RandomState(4)
    px *= (1 + .012 * rng.normal(0, 1, (H, W)))[..., None]
    irise = marche(bruit(H, W, 134, 120), .55, .85)[..., None] * .22
    px = px * (1 - irise) + np.array((185, 200, 251)) * irise
    px *= eclairage(relief, .34)[..., None]
    for a, b, c in ((0, 2, (89, 96, 110)), (2, 6, (237, 241, 246)), (6, 8, (143, 151, 166)), (8, 9.5, (42, 37, 96)), (9.5, 12.5, (125, 134, 224)), (12.5, 14, (42, 37, 96)), (14, 16, (237, 241, 246))):
        px[(e >= a) & (e < b)] = c
    px[(e >= 10.3) & (e < 11.7)] = (185, 200, 251)
    return poser(px, plein, (28, 20, 28), 1.8)


# ------------------------------------------------------------------ cadres d'écran (9 tranches, marge 24)
M, PER = 24, 240                      # la marge, et ce qui se répète entre deux coins
K = 5


def _reduire(im, w, h):
    a = np.asarray(im.convert("RGBa").resize((w, h), Image.BOX).convert("RGBA")).copy()
    a[..., 3] = np.where(a[..., 3] > 120, 255, 0)
    return a


def _cadre(tige, coin):
    """Assemble : « tige(d, k) » peint un côté horizontal (période PER, épaisseur M) ; « coin(d, k) » un angle."""
    im = Image.new("RGBA", (PER * K, M * K), (0, 0, 0, 0))
    tige(ImageDraw.Draw(im), K)
    cote = Image.fromarray(_reduire(im, PER, M), "RGBA")
    n = PER + 2 * M
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    for y in (0, n - M):
        out.paste(cote if y == 0 else cote.transpose(Image.FLIP_LEFT_RIGHT), (M, y))
    deb = cote.transpose(Image.ROTATE_90)
    out.paste(deb, (0, M))
    out.paste(deb.transpose(Image.FLIP_TOP_BOTTOM), (n - M, M))
    im = Image.new("RGBA", (M * K, M * K), (0, 0, 0, 0))
    coin(ImageDraw.Draw(im), K)
    c = Image.fromarray(_reduire(im, M, M), "RGBA")
    for x in (0, n - M):
        for y in (0, n - M):
            out.alpha_composite(c, (x, y))
    return quantifier(out)


def _trait(d, k, pts, tons, larg):
    """Tige ronde : du contour sombre à l'arête claire."""
    for i, c in enumerate(tons):
        w = larg * (1 - i / len(tons))
        d.line([((x - i * .35) * k, (y - i * .5) * k) for x, y in pts], fill=c, width=max(1, int(w * k)), joint="curve")


def _disque(d, k, x, y, r, tons):
    for i, c in enumerate(tons):
        q = r * (1 - i / len(tons))
        d.ellipse([(x - q - i * .3) * k, (y - q - i * .4) * k, (x + q - i * .3) * k, (y + q - i * .4) * k], fill=c)


BRONZE = [(59, 42, 23), (107, 74, 34), (154, 112, 52), (196, 154, 76), (227, 199, 126)]
FER = [(27, 26, 36), (58, 56, 60), (98, 94, 92), (146, 138, 128), (184, 175, 162)]


def cadre_bronze():
    """Tresse de laine à trois brins, serrée dans des anneaux de bronze."""
    brins = ([(74, 24, 24), (110, 36, 32), (156, 58, 46)], [(26, 34, 58), (50, 64, 104), (92, 108, 150)], [(110, 98, 74), (178, 162, 126), (216, 204, 170)])

    def tige(d, k):
        per = PER / 6                                                  # trois brins décalés d'un tiers de tour
        yb = lambda x, b: 12 + 5.2 * math.sin(2 * math.pi * (x / per + b / 3))
        pas = per / 6
        for i in range(-3, int(PER / pas) + 3):                        # par petits tronçons : celui qui plonge passe dessous
            x0 = i * pas
            profondeur = lambda b: math.cos(4 * math.pi * ((x0 + pas / 2) / per + b / 3))
            for b in sorted(range(3), key=profondeur):
                _trait(d, k, [(x, yb(x, b)) for x in np.linspace(x0 - 1.2, x0 + pas + 1.2, 8)], brins[b], 6.6)
        for x in (40, 160):
            for i, c in enumerate(BRONZE):
                d.rounded_rectangle([(x - 5 + i) * k, (3 + i * .7) * k, (x + 5 - i) * k, (21 - i * 1.6) * k], 3 * k, fill=c)

    def coin(d, k):
        _disque(d, k, 12, 12, 11.4, [BRONZE[0], BRONZE[1], BRONZE[2]])
        pts = [((12 + r * .72 * math.cos(r * .85)) * k, (12 + r * .72 * math.sin(r * .85)) * k) for r in np.arange(0, 13, .2)]
        d.line(pts, fill=BRONZE[4], width=int(1.5 * k), joint="curve")
    return _cadre(tige, coin)


def cadre_fer():
    """Chaîne de fer forgé : maillons vus de face et de tranche, pendus d'un anneau à l'autre."""
    def maillon(d, k, x, y, plat):
        for i, c in enumerate(FER[:4]):
            if plat:
                e = i * .55
                d.rounded_rectangle([(x - 10 + e) * k, (y - 6 + e) * k, (x + 10 - e) * k, (y + 6 - e) * k], int(6 * k), outline=c, width=int(max(.8, 3.6 - i * .95) * k))
            else:
                d.rounded_rectangle([(x - 9 + i) * k, (y - 2.4 + i * .5) * k, (x + 9 - i) * k, (y + 2.4 - i * .8) * k], int(2 * k), fill=c)

    def tige(d, k):
        n = PER // 15
        for tour in (True, False):
            for i in range(-1, n + 1):
                if (i % 2 == 0) == tour:
                    maillon(d, k, i * 15 + 7.5, 12 + 1.8 * math.sin(i / n * 4 * math.pi), tour)

    def coin(d, k):
        for i, c in enumerate(FER[:4]):
            d.ellipse([(1 + i * .8) * k, (1 + i * .8) * k, (23 - i * .8) * k, (23 - i * .8) * k], outline=c, width=int((6 - i * 1.5) * k))
        _disque(d, k, 12, 12, 4.4, FER)
    return _cadre(tige, coin)


def _feuille(d, k, x, y, an, lo, la, tons):
    """Une feuille simple : bord sombre, limbe, moitié éclairée, nervure."""
    def forme(lo, la, x=x, y=y):
        pts = [(q * lo, la * math.sin(q * math.pi) ** .8) for q in np.linspace(0, 1, 12)]
        pts += [(a, -b) for a, b in pts[::-1]]
        return [((x + a * math.cos(an) - b * math.sin(an)) * k, (y + a * math.sin(an) + b * math.cos(an)) * k) for a, b in pts]
    d.polygon(forme(lo, la), fill=tons[0])
    d.polygon(forme(lo - 1.2, la - .9), fill=tons[1])
    d.polygon(forme(lo - 1.8, max(.5, la - 1.7), x - .3, y - .6), fill=tons[2])
    d.line([(x * k, y * k), ((x + lo * .8 * math.cos(an)) * k, (y + lo * .8 * math.sin(an)) * k)], fill=tons[0], width=int(.5 * k))


def cadre_classique():
    """Rameau d'olivier : feuilles étroites, deux à deux, et quelques olives."""
    olive = [[(38, 50, 34), (84, 102, 62), (128, 142, 88)], [(44, 56, 42), (104, 118, 84), (156, 164, 116)], [(34, 46, 34), (70, 90, 58), (108, 126, 82)]]
    rng = np.random.RandomState(3)
    pieds = [(i * 12 + 3, rng.uniform(-.2, .2), rng.uniform(12, 15), rng.randint(3), rng.rand()) for i in range(PER // 12)]
    yy = lambda x: 12 + 2.2 * math.sin(x / PER * 4 * math.pi)

    def tige(d, k):
        _trait(d, k, [(x, yy(x)) for x in range(-4, PER + 5)], [(60, 44, 32), (112, 86, 58), (150, 122, 84)], 3.4)
        for x0 in (-PER, 0, PER):
            for x, da, lo, t, r in pieds:
                for cote in (-1, 1):
                    _feuille(d, k, x + x0 + (4 if cote > 0 else 0), yy(x), cote * .62 + da, lo, 3.1, olive[(t + (cote > 0)) % 3])
                if r < .3:
                    _disque(d, k, x + x0 + 8, yy(x) + (4 if r < .15 else -4), 3.2, [(34, 28, 44), (74, 62, 84), (118, 104, 122)])

    def coin(d, k):
        for i in range(10):
            _feuille(d, k, 12, 12, i * math.pi / 5 + .2, 11.6, 3, olive[i % 3])
        _disque(d, k, 12, 12, 4, [(110, 104, 98), (176, 170, 160), (224, 216, 200)])
    return _cadre(tige, coin)


def cadre_medieval():
    """Cep de vigne : bois tors, feuilles d'automne et de printemps, grappes et vrilles."""
    tons = [[(40, 52, 30), (78, 98, 52), (122, 138, 78)], [(74, 28, 24), (134, 54, 42), (170, 92, 66)], [(62, 48, 26), (150, 116, 58), (192, 158, 88)]]
    yy = lambda x: 12 + 4 * math.sin(x / PER * 6 * math.pi) + 1.2 * math.sin(x / PER * 14 * math.pi)

    def feuille(d, k, x, y, an, r, t):
        for i, q in enumerate((r, r - 1.1, r - 2.6)):
            pts = []
            for j in range(41):
                a = -math.pi * .9 + j / 40 * math.pi * 1.8
                rr = q * (.6 + .4 * abs(math.cos(1.6 * a)) + .06 * math.cos(11 * a))
                pts.append(((x - i * .2 + rr * math.cos(an + a)) * k, (y - i * .35 + rr * math.sin(an + a)) * k))
            d.polygon(pts, fill=t[i])
        for a in (-.9, 0, .9):
            d.line([(x * k, y * k), ((x + r * .7 * math.cos(an + a)) * k, (y + r * .7 * math.sin(an + a)) * k)], fill=t[0], width=int(.6 * k))

    def tige(d, k):
        _trait(d, k, [(x, yy(x)) for x in range(-4, PER + 5)], [(40, 28, 24), (86, 60, 42), (124, 92, 62), (156, 122, 84)], 5.4)
        for x0 in (-PER, 0, PER):
            for i in range(10):
                x = i * 24 + 8 + (i * 7) % 5
                c = 1 if yy(x) < 12 else -1
                if i in (3, 7):                                          # une grappe dans le creux
                    for gx, gy in ((-3, 0), (0, 0), (3, 0), (-1.6, 2.7), (1.6, 2.7), (0, 5)):
                        _disque(d, k, x + x0 + gx, 12 + c * 2 + gy, 2.1, [(38, 24, 44), (92, 48, 82), (150, 104, 138)])
                    continue
                feuille(d, k, x + x0, yy(x) + c * 3, c * 1.1 + (.5 if i % 2 else -.4), 7.6, tons[(0, 1, 0, 2, 0, 1, 2, 0, 0, 2)[i]])

    def coin(d, k):
        for i in range(5):
            feuille(d, k, 12 + 4.6 * math.cos(i * 1.257 + .3), 12 + 4.6 * math.sin(i * 1.257 + .3), i * 1.257 + .3, 7, tons[(0, 1, 0, 2, 1)[i]])
        _disque(d, k, 12, 12, 4, BRONZE)
    return _cadre(tige, coin)


def cadre_industriel():
    """Tuyaux de laiton boulonnés, une vanne rouge de loin en loin, coudes aux angles."""
    noir, rouge = (31, 25, 23), [(94, 24, 32), (154, 36, 48), (200, 52, 60)]

    def manchon(d, k, x, l=8):
        for i, c in enumerate(BRONZE):
            d.rounded_rectangle([(x - l / 2 + i * .3) * k, (4.6 + i * 1.1) * k, (x + l / 2 - i * .5) * k, (19.4 - i * 2) * k], radius=k, fill=c)

    def tige(d, k):
        _trait(d, k, [(-4, 12), (PER + 4, 12)], [noir] + BRONZE[1:], 11)
        for x in (18, 78, 162, 222):
            manchon(d, k, x)
        x = 120
        manchon(d, k, x, 14)
        d.rectangle([(x - 1.6) * k, 3 * k, (x + 1.6) * k, 12 * k], fill=BRONZE[2])
        for i, c in enumerate(rouge):
            d.ellipse([(x - 11 + i) * k, (1 + i * .6) * k, (x + 11 - i * 1.6) * k, (9 - i) * k], fill=c)
        for dx in (-5.4, 5.4):
            d.ellipse([(x + dx - 3) * k, 3 * k, (x + dx + 3) * k, 7 * k], fill=BRONZE[0])
        _disque(d, k, x, 5, 2.4, BRONZE)

    def coin(d, k):
        for i in range(10):
            a = i / 10 * math.tau
            _disque(d, k, 12 + 9 * math.cos(a), 12 + 9 * math.sin(a), 2.2, [noir] + BRONZE[2:])
        _disque(d, k, 12, 12, 10, [noir] + FER[1:])
        _disque(d, k, 12, 12, 5, BRONZE)
    return _cadre(tige, coin)


ALU = [(31, 39, 51), (79, 96, 117), (140, 152, 164), (192, 202, 210), (230, 236, 239)]
CERAMIQUE = [(27, 26, 36), (89, 96, 110), (143, 151, 166), (197, 203, 214), (237, 241, 246)]


def cadre_moderne():
    """Tube de chrome, agrafes de laiton en gradins, une lampe allumée au milieu de chaque côté."""
    def gradins(d, k, x, larges):
        for l, h, c in larges:
            d.rectangle([(x - l) * k, (12 - h) * k, (x + l) * k, (12 + h) * k], fill=c)
            d.line([((x - l) * k, (12 - h) * k), ((x + l) * k, (12 - h) * k)], fill=BRONZE[4], width=int(k * .8))

    def tige(d, k):
        _trait(d, k, [(-4, 12), (PER + 4, 12)], ALU, 10)
        for x in (40, 80, 160, 200):
            gradins(d, k, x, ((7, 5.5, BRONZE[1]), (4.5, 7, BRONZE[2]), (2, 8.5, BRONZE[3])))
        gradins(d, k, 120, ((17, 5, BRONZE[1]), (12, 7, BRONZE[2]), (8, 9, BRONZE[1])))
        d.ellipse([113 * k, 5 * k, 127 * k, 19 * k], fill=(31, 39, 51))
        d.ellipse([114 * k, 6 * k, 126 * k, 18 * k], fill=(217, 194, 122))
        d.ellipse([115 * k, 6.5 * k, 124 * k, 15.5 * k], fill=(244, 230, 172))
        d.ellipse([117 * k, 8 * k, 121 * k, 12 * k], fill=(255, 248, 220))

    def coin(d, k):
        d.rectangle([2 * k, 2 * k, 22 * k, 22 * k], fill=(31, 39, 51))
        d.rectangle([3 * k, 3 * k, 21 * k, 21 * k], outline=BRONZE[3], width=int(k * 1.2))
        for i in range(9):
            a = i / 8 * math.pi / 2
            d.line([(6 * k, 6 * k), ((6 + 12 * math.cos(a)) * k, (6 + 12 * math.sin(a)) * k)], fill=BRONZE[4 if i % 2 == 0 else 2], width=int(k * 1.4))
        _disque(d, k, 7, 7, 3.4, ALU)
    return _cadre(tige, coin)


def cadre_futur():
    """Conduite de céramique où court la lumière, manchons, et du feuillage qui sort des angles."""
    vert = [(31, 68, 51), (54, 112, 74), (95, 158, 91), (156, 199, 122)]

    def feuilles(d, k, x, y, r, n, graine):
        g = np.random.RandomState(graine)
        for i in range(n):
            a, q = g.uniform(0, math.tau), r * g.uniform(.55, 1)
            dx, dy = math.cos(a), math.sin(a)
            c = vert[min(3, i * 4 // n)]
            d.polygon([(p * k, w * k) for p, w in ((x, y), (x + dx * q * .5 - dy * 1.8, y + dy * q * .5 + dx * 1.8), (x + dx * q, y + dy * q),
                       (x + dx * q * .5 + dy * 1.8, y + dy * q * .5 - dx * 1.8))], fill=c)

    def tige(d, k):
        _trait(d, k, [(-4, 12), (PER + 4, 12)], CERAMIQUE, 12)
        d.rectangle([0, 11 * k, PER * k, 14.5 * k], fill=(42, 37, 96))
        d.rectangle([0, 11.8 * k, PER * k, 13.6 * k], fill=(125, 134, 224))
        d.rectangle([0, 12.2 * k, PER * k, 13 * k], fill=(185, 200, 251))
        for x in (24, 96, 168, 216):
            for i, c in enumerate(CERAMIQUE):
                d.rounded_rectangle([(x - 8 + i * .5) * k, (4.5 + i * .4) * k, (x + 8 - i * .9) * k, (20 - i * 1.3) * k], radius=3 * k, fill=c)
        feuilles(d, k, 132, 13, 10, 22, 5)

    def coin(d, k):
        _disque(d, k, 12, 12, 11, CERAMIQUE)
        _disque(d, k, 12, 12, 6.4, [(27, 26, 36), (42, 37, 96)])
        feuilles(d, k, 12, 12, 11, 30, 9)
    return _cadre(tige, coin)


# ------------------------------------------------------------------ écuelles (à la place des cases)
def ecuelle(sorte, n):
    """Ce qui porte une chose du stock, vu de dessus : corbeille, écuelle de bois, coupe de terre cuite, étain."""
    k = 6
    y, x = (np.mgrid[0:n * k, 0:n * k] + .5) / k - n / 2
    an = np.arctan2(y, x)
    rng = np.random.RandomState(n)
    onde_ = sum(rng.uniform(.1, .32) * np.cos(i * an + rng.uniform(0, 6)) for i in (2, 3, 5))
    r = (np.hypot(x, y) + onde_ * n / 40) / (n / 2 - .6)
    lum = -(x * .6 + y * .8) / (n / 2)                                  # +1 en haut à gauche
    tons = {"bronze": ((196, 164, 108), (112, 84, 52), (74, 54, 38)), "fer": ((150, 112, 74), (98, 68, 46), (60, 42, 32)),
            "classique": ((184, 112, 78), (128, 74, 52), (84, 48, 38)), "medieval": ((158, 152, 144), (104, 100, 98), (64, 60, 62)),
            "industriel": ((203, 191, 159), (63, 79, 122), (38, 48, 77)),
            "moderne": ((214, 222, 228), (150, 162, 174), (79, 96, 117)), "futur": ((237, 241, 246), (112, 120, 140), (89, 96, 110))}[sorte]
    rebord = r > .84
    px = np.empty(r.shape + (3,))
    px[:] = np.array(tons[1], float) * .74
    px *= (1 - lum * .2)[..., None]                                      # le creux : l'ombre est du côté du soleil
    px[rebord] = (np.array(tons[0], float) * (1 + lum * .28)[..., None])[rebord]
    if sorte == "bronze":                                               # brins tressés
        px *= np.where(np.sin(an * n * .8 + np.floor(r * n / 6) * math.pi) > 0, 1.08, .84)[..., None]
    elif sorte == "fer":                                                # fil du bois
        px *= (1 + .1 * np.sin(y * 2.2 + 1.5 * np.sin(x / 5)))[..., None]
    elif sorte == "classique":                                          # filet noir des potiers
        px[(r > .74) & (r < .8)] = (58, 38, 36)
    elif sorte == "industriel":                                         # fer émaillé : l'émail a sauté au bord
        px[(r > .84) & (np.sin(an * 3 + n) > .93)] = (58, 56, 60)
        px[(r > .8) & (r < .84)] = (38, 48, 77)
    elif sorte == "moderne":                                            # aluminium repoussé : cercles du tour
        px[r < .84] *= (1 + .07 * np.sin(r[r < .84] * n * 1.1))[..., None]
        px[(r > .8) & (r < .84)] = (52, 65, 82)
    elif sorte == "futur":                                              # céramique, un trait de lumière au ras du creux
        px[(r > .76) & (r < .85)] = (125, 134, 224)
        px[(r > .73) & (r < .76)] = (42, 37, 96)
    else:
        px[(r > .8) & (r < .84)] = (70, 66, 68)
    px[r > .95] = tons[2]
    a = np.where(r < 1, 255, 0)
    im = Image.fromarray(np.dstack([np.clip(px, 0, 255), a]).astype(np.uint8), "RGBA")
    return quantifier(Image.fromarray(_reduire(im, n, n), "RGBA"))


# ------------------------------------------------------------------
EPOQUES = {"bronze": (sol_bronze, toile, cadre_bronze), "fer": (sol_fer, plateau, cadre_fer),
           "classique": (sol_classique, marbre, cadre_classique), "medieval": (sol_medieval, velin, cadre_medieval),
           "industriel": (sol_industriel, tablier, cadre_industriel),
           "moderne": (sol_moderne, contreplaque, cadre_moderne), "futur": (sol_futur, nacre, cadre_futur)}


def faire(tache):
    global epoque_en_cours
    epoque, quoi = tache
    epoque_en_cours = epoque
    sol, table, cadre = EPOQUES[epoque]
    im = {"sol": sol, "table": table, "cadre": cadre, "ecuelle": lambda: ecuelle(epoque, 40),
          "ecuelle_choix": lambda: ecuelle(epoque, 60)}[quoi]()
    chemin = "ui/%s/atelier_%s.png" % (DOSSIERS[epoque], quoi)
    im.save(os.path.join(ap.ASSETS, chemin), optimize=True)
    return chemin


def main():
    taches = [(e, q) for q in ("sol", "table", "cadre", "ecuelle", "ecuelle_choix") for e in (sys.argv[1:] or EPOQUES)]
    with Pool(4) as p:
        ecrits = p.map(faire, taches, chunksize=1)
    for nom in PALETTES + tuple(sorted({n for e in sys.argv[1:] or EPOQUES for n in EN_PLUS.get(e, ())})):      # ces images peuvent employer ces familles
        f = os.path.join(ap.RACINE, "data/palettes/%s.json" % nom)
        brut = open(f).read()
        d = json.loads(brut)
        if not set(ecrits) <= set(d["assets"]):
            siens = [c for c in ecrits if nom in PALETTES or any(c.startswith("ui/%s/" % DOSSIERS[e]) and nom in EN_PLUS[e] for e in EN_PLUS)]
            for c in siens:                                             # à leur rang, sans remanier le reste de la liste
                if c not in d["assets"]:
                    bisect.insort(d["assets"], c)
            retrait = 2 if brut.startswith('{\n  "') else 1
            open(f, "w").write(json.dumps(d, indent=retrait, ensure_ascii=False) + ("\n" if brut.endswith("\n") else ""))
    print("%d images écrites" % len(ecrits))


if __name__ == "__main__":
    main()
