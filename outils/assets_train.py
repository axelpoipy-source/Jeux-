#!/usr/bin/env python3
"""Le chemin de fer (docs/industriel.md) : la locomotive à vapeur, son tender, le wagon de houille, le wagon de
marchandises et la voiture des voyageurs, en volume, vus du même angle que les navires sous trente-deux caps ;
la bielle et les roues tournent en quatre images. Planche et découpe : data/trains_planches.json.

Les locomotives plus récentes, les autres wagons, les camions et les bus : outils/assets_vehicules.py.

Usage : python3 outils/assets_train.py [vignettes | apercu sortie.png [nom ...]]
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets_marine as M  # noqa: E402

RACINE = M.RACINE
G = M.gamme
CAPS = 17                # du nord au sud par l'est ; les quinze autres sont leur miroir
IMAGES = 4               # un tour de roue
TOUR = 19.6              # ce qu'il avance pendant ce tour (unités)
PAS = 5.2                # demi-écart des rails, avant grossissement
GROS = 1.4               # un mécanicien (30 unités) tient debout sous le toit de sa cabine

FONTE = G("nuit_1", "brun_1", "gris_1", "gris_1", "gris_2", "gris_3")
FER = G("gris_1", "gris_2", "gris_3", "gris_4", "gris_5", "neige_ombre")
VERT = G("nuit_1", "vegetation_1", "vegetation_1", "vegetation_2", "vegetation_2", "vegetation_3")
ROUGE = G("ocre_rouge_1", "ocre_rouge_1", "garance_1", "garance_1", "garance_2", "garance_2")
LAITON = M.OCRE
HOUILLE = G("nuit_1", "nuit_1", "brun_1", "gris_1", "gris_1", "gris_3")
BLEU = G("nuit_1", "guede_1", "guede_1", "guede_2", "guede_2", "guede_3")
VERRE = G("nuit_2", "lointain_1", "ciel_1", "ciel_2", "ciel_3", "ciel_4")
CREME = G("terre_3", "terre_4", "sable_2", "sable_3", "neige_1", "neige_1")
TOIT = G("brun_1", "gris_1", "gris_2", "gris_2", "gris_3", "gris_4")
BOIS = M.BOIS


class Volume(M.Volume):
    """Le même, aux surfaces plus serrées : tout est grossi avant d'être peint."""

    def surface(self, f, nu, nv, *a, **k):
        super().surface(f, int(nu * GROS) + 2, int(nv * GROS) + 2, *a, **k)


def roue(v, x, cote, r, tour, g=ROUGE, rayons=8):
    """Une roue de fer et ses rayons, à plat contre le châssis."""
    y = cote * PAS
    a = np.linspace(0, 2 * math.pi, int(r * 60), endpoint=False)
    for rr, gg, e in ((r, FER, 0.9), (r - 0.9, g, 0.7)):
        for q in np.arange(rr - e, rr, 0.25):
            for dy in (0.0, 0.5, 1.0):
                v.ajouter(x + q * np.cos(a), y + cote * dy, r + q * np.sin(a), 0.3 * np.cos(a), float(cote), 0.3 * np.sin(a) + 0.3, gg, 0.3)
    for i in range(rayons):
        b = 2 * math.pi * (i + tour) / rayons * 1.0
        s = np.linspace(0, r - 1, int(r * 5))
        for dy in (0.3, 0.8):
            v.ajouter(x + s * np.cos(b), y + cote * dy, r + s * np.sin(b), 0.0, float(cote), 0.4, g, 0.6)
    v.boule(x, y + cote * 1.0, r, 1.0, FER, 0.3)


def chassis(v, a, b, large=9.0, g=FONTE, z=5.0):
    v.boite(a, b, -large / 2, large / 2, z, z + 2.0, g)
    for x, s in ((a, -1), (b, 1)):                       # traverse, tampons et crochet
        v.boite(x - 0.8, x + 0.8, -large / 2 - 1.5, large / 2 + 1.5, z - 0.4, z + 2.6, ROUGE)
        for c in (-1, 1):
            v.barre((x, c * 4.6, z + 1.4), (x + s * 2.4, c * 4.6, z + 1.4), 0.6, FER)
            v.barre((x + s * 2.4, c * 4.6, z + 1.4), (x + s * 3.0, c * 4.6, z + 1.4), 1.5, FER)


def locomotive(tour):
    """À la façon des années 1830 : longue chaudière habillée de bois verni et cerclée de laiton, haute cheminée
    à couronne, dôme, cabine ouverte, deux grandes roues couplées et leur bielle."""
    v = Volume()
    chassis(v, -23, 23)
    phase = tour * 8 / IMAGES
    R = 6.4
    for c in (-1, 1):
        roue(v, 15.5, c, 4.0, tour * 8 / IMAGES * 1.5, rayons=6)
        for x in (1.5, -14.0):
            roue(v, x, c, R, phase)
        t = 2 * math.pi * tour / IMAGES                  # la bielle d'accouplement monte et descend
        dx, dz = 3.2 * math.cos(-t), 3.2 * math.sin(-t)
        v.barre((-14.0 + dx, c * (PAS + 2.0), R + dz), (1.5 + dx, c * (PAS + 2.0), R + dz), 0.65, FER, 0.8)
        v.barre((1.5 + dx, c * (PAS + 2.4), R + dz), (13.5, c * (PAS + 2.4), 8.0), 0.55, FER, 0.8)
        v.barre((12.5, c * (PAS + 1.2), 8.0), (19.5, c * (PAS + 1.2), 8.0), 2.3, FONTE, 0.6)      # le cylindre
        v.barre((12.3, c * (PAS + 1.2), 8.0), (12.8, c * (PAS + 1.2), 8.0), 2.5, LAITON)
        v.boite(-20, 9, c * 6.2 - 0.9, c * 6.2 + 0.9, 13.0, 13.6, FONTE, 0.6)                      # le tablier
    z = 14.6
    v.barre((-9, 0, z), (17, 0, z), 5.4, VERT)
    for x in (-8.5, -2.5, 3.5, 9.5, 15.0):
        v.barre((x, 0, z), (x + 0.9, 0, z), 5.7, LAITON, 0.2)
    v.barre((17, 0, z), (21.0, 0, z), 5.7, FONTE)                                                  # la boîte à fumée
    v.surface(lambda u, w: (21.0 + 0 * u, 5.7 * u * np.cos(w * 2 * math.pi), z + 5.7 * u * np.sin(w * 2 * math.pi)), 30, 130, FONTE, lambda u, w: 0.7 - 1.2 * (np.abs(u - 0.72) < 0.05))
    v.boule(21.3, 0, z, 1.1, LAITON)
    v.barre((18.8, 0, z + 4), (18.8, 0, z + 17), 1.9, FONTE, 0.2, 0, 2.3)                          # la cheminée
    v.barre((18.8, 0, z + 16), (18.8, 0, z + 18.4), 2.3, LAITON, 0.0, 0, 3.4)
    v.surface(lambda u, w: (18.8 + 2.6 * u * np.cos(w * 6.3), 2.6 * u * np.sin(w * 6.3), z + 18.5 + 0 * u), 12, 60, M.NUIT)
    v.barre((6.5, 0, z + 4), (6.5, 0, z + 8.6), 2.6, LAITON)                                       # le dôme
    v.boule(6.5, 0, z + 8.6, 2.6, LAITON, 0.2)
    v.barre((-3.5, 0, z + 4), (-3.5, 0, z + 8.4), 0.8, LAITON)                                     # le sifflet
    v.boule(-3.5, 0, z + 8.6, 1.1, LAITON, 0.4)
    v.boite(-15.5, -9, -5.6, 5.6, 8, 21.5, VERT)                                                   # le foyer
    v.boite(-15.9, -8.6, -5.9, 5.9, 20.9, 21.9, LAITON)
    v.boite(-23, -15, -6.6, 6.6, 7.2, 8.2, M.PONT)                                                 # la plate-forme
    for c in (-1, 1):
        v.boite(-22.5, -15, c * 6.6 - 0.35, c * 6.6 + 0.35, 8, 15.5, VERT)
        v.barre((-22.5, c * 6.6, 15.8), (-15, c * 6.6, 15.8), 0.55, LAITON, 0.3)
        v.barre((-22.3, c * 6.4, 15), (-22.3, c * 6.4, 36.0), 0.5, FER)
        v.barre((-14.5, c * 6.4, 15), (-14.5, c * 6.4, 36.0), 0.5, FER)
    v.surface(lambda u, w: (-23.5 + 10.5 * u, (w * 2 - 1) * 7.6, 36.0 + 1.5 * np.cos((w * 2 - 1) * 1.4)), 34, 60, TOIT, lambda u, w: -0.6 * ((w * 60) % 12 < 1) + 0.4)
    v.gens = [((-18.6, 1.2, 8.2), 0, 0.0, "debout")]
    return v


def tender(tour):
    v = Volume()
    chassis(v, -13, 13)
    for c in (-1, 1):
        for x in (-7.5, 7.5):
            roue(v, x, c, 4.2, tour * 6 / IMAGES * 1.5, rayons=6)
    v.boite(-13, 13, -7, 7, 7, 8, FONTE)
    for c in (-1, 1):
        v.boite(-13, 13, c * 7 - 0.4, c * 7 + 0.4, 8, 16, VERT)
        v.barre((-13, c * 7, 16.2), (13, c * 7, 16.2), 0.5, LAITON)
        v.boite(-11, 11, c * 7.45 - 0.05, c * 7.45 + 0.05, 9.4, 9.9, LAITON)
        v.boite(-11, 11, c * 7.45 - 0.05, c * 7.45 + 0.05, 14.1, 14.6, LAITON)
    v.boite(-13.4, -12.6, -7, 7, 8, 16, VERT)
    v.barre((-13, -7, 16.2), (-13, 7, 16.2), 0.5, LAITON)
    tas(v, -11.5, 11, 6.0, 12.5, 6.0)
    return v


def tas(v, a, b, large, z, haut, g=HOUILLE, graine=3):
    r = np.random.default_rng(graine)
    n = int((b - a) * large / 1.6)
    for _ in range(n):
        x, y = r.uniform(a, b), r.uniform(-large, large)
        u = (x - a) / (b - a) * 2 - 1
        h = haut * max(0.0, (1 - abs(u) ** 2.4)) * max(0.0, 1 - (abs(y) / large) ** 2)
        v.boule(x, y, z + h * 0.8, r.uniform(1.1, 1.9), g, r.uniform(-0.5, 1.3))
    v.surface(lambda u, w: (a + (b - a) * u, (w * 2 - 1) * large, z + 0 * u), int((b - a) * 3), int(large * 6), g)


def wagon_houille(tour, charge=True):
    """La berline des houillères, évasée, planches et ferrures."""
    v = Volume()
    chassis(v, -14, 14)
    for c in (-1, 1):
        for x in (-8, 8):
            roue(v, x, c, 4.2, tour * 6 / IMAGES * 1.5, FONTE, 6)
        v.surface(lambda u, w: (-14.5 + 29 * u, c * (5.8 + 2.4 * w), 7.5 + 10 * w), 90, 34, BOIS, lambda u, w: -1.1 * ((w * 10) % 2.5 < 0.35) + 0.3)
        for x in (-13.6, -4.8, 4.8, 13.6):
            v.barre((x, c * 6.1, 7.5), (x, c * 8.5, 17.4), 0.6, FONTE, 0.8)
        v.barre((-14.5, c * 8.2, 17.6), (14.5, c * 8.2, 17.6), 0.55, FONTE, 1.0)
        v.surface(lambda u, w: (-14.0 + 28 * u, c * (5.2 + 2.4 * w), 7.5 + 10 * w), 60, 24, M.BOIS_SOMBRE)
    for s in (-1, 1):
        v.surface(lambda u, w: (s * 14.5 + 0 * u, (u * 2 - 1) * (5.8 + 2.4 * w), 7.5 + 10 * w), 54, 34, BOIS, lambda u, w: -1.1 * ((w * 10) % 2.5 < 0.35))
        v.barre((s * 14.5, -8.2, 17.6), (s * 14.5, 8.2, 17.6), 0.55, FONTE, 1.0)
    if charge:
        tas(v, -13.4, 13.4, 6.9, 15.0, 4.8, graine=5)
    return v


def wagon_couvert(tour):
    v = Volume()
    chassis(v, -17, 17)
    for c in (-1, 1):
        for x in (-10.5, 10.5):
            roue(v, x, c, 4.2, tour * 6 / IMAGES * 1.5, FONTE, 6)
        v.surface(lambda u, w: (-17 + 34 * u, c * 7.4 + 0 * u, 7 + 15 * w), 104, 46, ROUGE, lambda u, w: -0.9 * ((u * 34) % 2.8 < 0.35))
        v.boite(-5.2, 5.2, c * 7.7 - 0.25, c * 7.7 + 0.25, 7.6, 20.5, ROUGE, 0.8)                  # la porte coulissante
        for x in (-5.4, 5.4, 0.0):
            v.barre((x, c * 8.0, 7.6), (x, c * 8.0, 20.8), 0.4, FONTE, 0.8)
        v.barre((-5.2, c * 8.0, 8.4), (5.2, c * 8.0, 20.0), 0.35, FONTE, 0.8)
        v.barre((-11, c * 7.9, 21), (11, c * 7.9, 21), 0.45, FER)
        for x in (-16.6, 16.6):
            v.barre((x, c * 7.5, 7), (x, c * 7.5, 22), 0.5, FONTE, 0.8)
    for s in (-1, 1):
        v.surface(lambda u, w: (s * 17.0 + 0 * u, (u * 2 - 1) * 7.4, 7 + (15 + 2.2 * np.cos((u * 2 - 1) * 1.5)) * w), 50, 50, ROUGE, lambda u, w: -0.9 * ((u * 14.8) % 2.8 < 0.35))
    toit(v, 17.8, 8.3, 22)
    return v


def toit(v, long, large, z, h=2.6):
    v.surface(lambda u, w: ((u * 2 - 1) * long, (w * 2 - 1) * large, z + h * np.cos((w * 2 - 1) * 1.45)), int(long * 6), int(large * 7), TOIT,
              lambda u, w: 0.5 - 0.9 * ((u * long * 2) % 8.9 < 0.4))


def voiture(tour):
    """La voiture des voyageurs : trois caisses de diligence sur un même châssis, portières et vitres."""
    v = Volume()
    chassis(v, -20, 20)
    for c in (-1, 1):
        for x in (-12.5, 12.5):
            roue(v, x, c, 4.2, tour * 6 / IMAGES * 1.5, FONTE, 6)
        v.boite(-19, 19, c * 8.6 - 0.8, c * 8.6 + 0.8, 5.6, 6.2, BOIS)                             # le marchepied
        for i in range(3):
            x0 = -19.5 + 13 * i
            v.surface(lambda u, w: (x0 + 0.4 + 12.2 * u, c * (7.6 - 0.9 * np.maximum(0, 0.35 - w) * 2), 7 + 7.6 * w), 40, 26, BLEU, lambda u, w: 0.2)
            v.surface(lambda u, w: (x0 + 0.4 + 12.2 * u, c * 7.6 + 0 * u, 14.6 + 8.4 * w), 40, 28, CREME, lambda u, w: 0.0)
            for a, b in ((1.2, 4.0), (4.9, 7.9), (8.8, 11.6)):
                v.surface(lambda u, w: (x0 + a + (b - a) * u, c * 7.8 + 0 * u, 15.8 + 5.4 * w), 12, 20, VERRE, lambda u, w: 0.8 * (w + u > 1.1) - 0.3)
            for a in (4.4, 8.4):                                                                   # la portière
                v.barre((x0 + a, c * 7.8, 7.6), (x0 + a, c * 7.8, 22.4), 0.3, LAITON, -0.4)
            v.boule(x0 + 7.6, c * 8.1, 13.4, 0.6, LAITON, 0.6)
        v.boite(-19.6, 19.6, c * 7.75 - 0.1, c * 7.75 + 0.1, 14.2, 14.9, LAITON)
    for s in (-1, 1):
        v.surface(lambda u, w: (s * 19.7 + 0 * u, (u * 2 - 1) * 7.6, 7 + 7.6 * w), 50, 26, BLEU)
        v.surface(lambda u, w: (s * 19.7 + 0 * u, (u * 2 - 1) * 7.6, 14.6 + (8.4 + 2.2 * np.cos((u * 2 - 1) * 1.5)) * w), 50, 34, CREME)
        v.boite(s * 19.8 - 0.1, s * 19.8 + 0.1, -7.6, 7.6, 14.2, 14.9, LAITON)
    toit(v, 20.4, 8.4, 23)
    for x in (-13, 0, 13):                                                                         # les lampes à huile
        v.barre((x, 0, 25), (x, 0, 27.6), 0.9, FONTE, 0.5)
    return v


VEHICULES = {"locomotive": (locomotive, 46), "tender": (tender, 26), "houille": (wagon_houille, 29), "vide": (lambda t: wagon_houille(t, False), 29),
             "couvert": (wagon_couvert, 34), "voiture": (voiture, 40)}


def completer():
    """Les autres machines, wagons, camions et bus (outils/assets_vehicules.py)."""
    sys.modules.setdefault("assets_train", sys.modules[__name__])
    import assets_vehicules
    VEHICULES.update(assets_vehicules.VEHICULES)


def cap(i):
    return -math.pi / 2 + math.pi * i / (CAPS - 1)


def peindre(v, a):
    t = M.Toile(v, a)
    p, n, g, d, o, _ = v.tableaux()
    p = p * GROS
    t.points(p, n, g, d, o)
    t.cerner()
    if v.gens:                                           # le mécanicien, habillé comme à terre
        img, (x, y) = t.image()
        qui, (gx, gy) = t.gens([(np.array(q[0], float) * GROS,) + tuple(q[1:]) for q in v.gens], "industriel")
        f = Image.new("RGBA", (max(x + img.width, gx + qui.width) - min(x, gx), max(y + img.height, gy + qui.height) - min(y, gy)))
        o_ = (min(x, gx), min(y, gy))
        f.alpha_composite(img, (x - o_[0], y - o_[1]))
        f.alpha_composite(qui, (gx - o_[0], gy - o_[1]))
        return f, o_
    return t.image()


def un(nom):
    f, long = VEHICULES[nom]
    images = [peindre(f(t), cap(i)) for t in range(IMAGES) for i in range(CAPS)]
    planche, cases = M.ranger(images, 1400)
    planche.save(os.path.join(M.ASSETS, "sprites/industriel/train_%s.png" % nom))
    return nom, {"planche": "sprites/industriel/train_%s.png" % nom, "long_u": round(long * GROS, 1), "caps": [cases[t * CAPS:(t + 1) * CAPS] for t in range(IMAGES)]}


# ------------------------------------------------------------------ la voie et la vapeur
VOIE_CAPS = 32           # sur un demi-tour : une voie se lit dans les deux sens
VOIE_PAS = 7.0           # d'une traverse à l'autre (unités de sol)
VOIE_CASE = 76           # pixels
VARIANTES = 4


def voie():
    """Un pas de voie sous chaque cap : lit de pierres et traverse (quatre variantes), traverse seule (sur un
    pont), puis les deux rails. Le jeu les pose bout à bout le long du tracé (scripts/voies_ferrees.gd)."""
    c = VOIE_CASE
    f = np.zeros((c * (VARIANTES + 2) * 2, c * VOIE_CAPS // 2, 4), np.uint8)
    pierre = [M.PAL[n] for n in ("terre_2", "gris_2", "gris_3", "pierre_1", "gris_4", "pierre_2")]
    bois = [M.PAL[n] for n in ("brun_2", "roux_1", "roux_2", "terre_2", "roux_3")]
    yy, xx = np.mgrid[0:c, 0:c]
    X, Y = (xx - c / 2 + 0.5) / 2, (yy - c / 2 + 0.5) / 2 / M.KY
    ecart = PAS * GROS
    for i in range(VOIE_CAPS):
        a = math.pi * i / VOIE_CAPS
        x0, y0 = i % 16 * c, i // 16 * c * (VARIANTES + 2)
        long, large = X * math.cos(a) + Y * math.sin(a), -X * math.sin(a) + Y * math.cos(a)
        for v in range(VARIANTES + 1):
            r = np.random.default_rng(700 + v)
            case = f[y0 + v * c:y0 + (v + 1) * c, x0:x0 + c]
            if v < VARIANTES:                                    # des cailloux ronds, serrés, jamais en rang
                pts = np.stack([r.uniform(-VOIE_PAS * 0.72, VOIE_PAS * 0.72, 90), np.clip(r.normal(0, 7.2, 90), -13.5, 13.5)], 1)
                pts = pts[np.argsort(pts[:, 0] * math.sin(a) + pts[:, 1] * math.cos(a))]
                for k, (l, w) in enumerate(pts):
                    ray = r.uniform(1.1, 1.8)
                    d = (long - l) ** 2 + (large - w) ** 2
                    ton = int(r.integers(1, len(pierre) - 1))
                    case[d < ray ** 2] = pierre[max(0, ton - 1)] + (255,)
                    haut = (long - l + 0.35 * math.sin(a)) ** 2 + (large - w + 0.35 * math.cos(a)) ** 2
                    case[(d < ray ** 2) & (haut < (ray * 0.72) ** 2)] = pierre[ton] + (255,)
            lt = 1.75
            bout = 11.2 + r.uniform(-0.4, 0.6)
            t = (np.abs(long) < lt) & (np.abs(large) < bout)
            fil = np.floor((long + lt) / 0.9).astype(int) % 4
            grain = np.where(np.sin(large * 1.7 + fil * 2.1 + v) > 0.86, 0, np.array([2, 3, 2, 1])[fil])
            case[t] = np.concatenate([np.array(bois)[grain], np.full((c, c, 1), 255)], 2)[t]
            ombre = np.roll(t, 1, 0) & ~t & (case[..., 3] > 0)
            case[ombre] = M.PAL["brun_1"] + (255,)
        case = f[y0 + (VARIANTES + 1) * c:y0 + (VARIANTES + 2) * c, x0:x0 + c]
        rail = (np.abs(long) < VOIE_PAS / 2 + 0.7) & (np.abs(np.abs(large) - ecart) < 0.85)
        case[np.roll(rail, 1, 0)] = M.PAL["brun_1"] + (255,)
        case[rail] = M.PAL["gris_3"] + (255,)
        case[np.roll(rail, -1, 0)] = M.PAL["gris_5"] + (255,)
        case[np.roll(rail, -1, 0) & ~rail & np.roll(rail, 1, 0)] = M.PAL["neige_ombre"] + (255,)
    Image.fromarray(f).save(os.path.join(M.ASSETS, "sprites/industriel/voie_ferree.png"))
    return f


ROUTE_PAS, ROUTE_DEMI = 7.0, 13.5          # un pas de route goudronnée, et sa demi-largeur : deux voies


def route_goudronnee():
    """Un pas de route sous chaque cap : le bas-côté de gravier, le goudron (quatre variantes), le trait du milieu.
    Posés bout à bout par scripts/rues.gd (« goudronner »)."""
    c, lignes = VOIE_CASE, VARIANTES + 2
    f = np.zeros((c * lignes * 2, c * VOIE_CAPS // 2, 4), np.uint8)
    yy, xx = np.mgrid[0:c, 0:c]
    X, Y = (xx - c / 2 + 0.5) / 2, (yy - c / 2 + 0.5) / 2 / M.KY
    for i in range(VOIE_CAPS):
        a = math.pi * i / VOIE_CAPS
        x0, y0 = i % 16 * c, i // 16 * c * lignes
        long, large = X * math.cos(a) + Y * math.sin(a), -X * math.sin(a) + Y * math.cos(a)
        for v in range(lignes):
            r = np.random.default_rng(900 + v)
            case = f[y0 + v * c:y0 + (v + 1) * c, x0:x0 + c]
            grain = r.random((c, c))
            if v == 0:                                       # le bas-côté, mangé par l'herbe
                m = (np.abs(long) < ROUTE_PAS * 0.8) & (np.abs(large) < ROUTE_DEMI + 2.4 + (r.random((c, c)) - 0.6) * 2.4)
                case[m] = np.array([M.PAL[n] + (255,) for n in ("terre_2", "gris_3", "pierre_1", "gris_4")])[(grain * 4).astype(int)][m]
            elif v <= VARIANTES:
                m = (np.abs(long) < ROUTE_PAS * 0.8) & (np.abs(large) < ROUTE_DEMI + (r.random((c, c)) - 0.5) * 0.6)
                ton = np.where(grain < 0.05, 2, np.where(grain > 0.9, 0, 1))
                ornieres = np.abs(np.abs(large) - 5.5) < 4.2         # là où passent les roues, plus lisse et plus clair
                ton = np.where(ornieres & (ton == 0), 1, np.where(ornieres & (grain > 0.45) & (grain < 0.62), 2, ton))
                case[m] = np.array([M.PAL[n] + (255,) for n in ("gris_1", "gris_2", "gris_3")])[ton][m]
            else:
                m = (np.abs(long) < ROUTE_PAS / 2) & (np.abs(large) < 0.75) & (grain > 0.06)
                case[m] = M.PAL["lin_3"] + (255,)
    Image.fromarray(f).save(os.path.join(M.ASSETS, "sprites/industriel/route_goudronnee.png"))
    return f


def vapeur(n=10, c=48):
    """Une bouffée qui sort de la cheminée, s'ouvre et se défait."""
    f = np.zeros((c, c * n, 4), np.uint8)
    r = np.random.default_rng(12)
    boules = [(r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(0.5, 1)) for _ in range(9)]
    tons = [M.PAL[k] for k in ("gris_4", "neige_ombre", "neige_2", "neige_1")]
    yy, xx = np.mgrid[0:c, 0:c]
    trous = r.random((c // 2, c // 2)).repeat(2, 0).repeat(2, 1)
    for i in range(n):
        u = i / (n - 1)
        R = 4 + 15 * u ** 0.7
        case = f[:, i * c:(i + 1) * c]
        for x, y, q in sorted(boules, key=lambda b: b[1]):
            cx, cy, ray = c / 2 + x * R * 0.7, c / 2 + y * R * 0.5, max(1.5, R * 0.55 * q)
            d = np.hypot(xx - cx, yy - cy)
            m = d < ray
            l = np.clip((ray - np.hypot(xx - cx + ray * 0.35, yy - cy + ray * 0.4)) / ray * 2 + 1.9, 0, 3).astype(int)
            case[m] = np.concatenate([np.array(tons)[l], np.full((c, c, 1), 255)], 2)[m]
        case[trous < max(0.0, (u - 0.25) * 1.25)] = 0
    Image.fromarray(f).save(os.path.join(M.ASSETS, "sprites/industriel/vapeur_train.png"))


def icone():
    """Le bouton des voies ferrées : deux rails qui fuient sur leurs traverses."""
    import icones_fines as F
    t = F.Icone(24)
    for y, d in ((41, 21), (32, 17), (24, 13.5), (17, 10.5), (11, 8)):
        t.poser(t.rect(24 - d, y - d * 0.11, 24 + d, y + d * 0.11), "bois", 2, 0.1)
    for c in (-1, 1):
        t.poser(t.poly([(24 + c * 4, 5), (24 + c * 6, 5), (24 + c * 16.5, 46), (24 + c * 11.5, 46)]), "gris", 1.5, 0.35)
    t.rendre().save(os.path.join(M.ASSETS, "ui/icone_voie_ferree.png"))


ICONES = {"vapeur": "locomotive", "electrique": "electrique", "diesel": "diesel", "rapide": "rapide", "tombereau": "houille", "plat": "plat_bois", "couvert": "couvert", "bestiaux": "bestiaux",
          "voiture": "voiture", "postal": "postal", "citerne": "citerne", "voiture_acier": "voiture_acier", "frigorifique": "frigorifique", "conteneur": "conteneur", "voiture_rapide": "voiture_rapide",
          "camion_bache": "camion_bache", "camion_benne": "camion_benne_pierre", "camion_plateau": "camion_plateau_bois", "camion_citerne": "camion_citerne", "betaillere": "betaillere",
          "camion_frigo": "camion_frigo", "semi": "semi", "autobus": "autobus", "autocar": "autocar", "train": "locomotive", "camion": "camion_bache"}
GROS_RAME = 0.62         # la rame dessinée dans la fenêtre des transports


def petit(nom, a, gros):
    """Le même véhicule peint plus petit, sans personne aux commandes."""
    t = M.Toile(VEHICULES[nom][0](1), a)
    p, n, g, d, o, _ = t.vol.tableaux()
    t.points(p * gros, n, g, d, o)
    t.cerner()
    return t.image()[0]


def vignette(x):
    """Une icône (de trois quarts) ou une voiture de la rame (de profil) pour scripts/fenetre_transports.gd."""
    rel, nom = x
    if rel.startswith("ui/transports/rame/"):
        v = petit(nom, 0.0, GROS_RAME)          # au pas de la grille : le vide va au-dessus et de part et d'autre
        im = Image.new("RGBA", (v.width + 3 & ~3, v.height + 3 & ~3))
        im.alpha_composite(v, ((im.width - v.width) // 2, im.height - v.height))
    else:
        large, haut = (48, 40) if rel.endswith(("/train.png", "/camion.png")) else (84, 60)
        gros = 1.0
        for _ in range(4):
            im = petit(nom, 0.42, gros)
            k = min(large / im.width, haut / im.height)
            if k >= 1 and k < 1.04:
                break
            gros *= k * 0.985
        f = Image.new("RGBA", (large, haut))
        f.alpha_composite(im.crop((0, 0, min(large, im.width), min(haut, im.height))), (max(0, (large - im.width) // 2), max(0, haut - im.height)))
        im = f
    im.save(os.path.join(M.ASSETS, rel))
    return rel


def vignettes():
    os.makedirs(os.path.join(M.ASSETS, "ui/transports/rame"), exist_ok=True)
    return [("ui/transports/%s.png" % i, n) for i, n in ICONES.items()] + [("ui/transports/rame/%s.png" % n, n) for n in VEHICULES]


def paysage(l=612, h=100):
    """La voie ferrée et la route devant les collines, au matin."""
    P = M.PAL
    rng = np.random.default_rng(31)
    a = np.zeros((h, l, 3), np.uint8)
    y, x = np.mgrid[:h, :l]
    bandes = np.array([P["ciel_2"], P["ciel_3"], P["ciel_4"], P["lin_4"]], np.uint8)
    trame = np.array([[0, 2], [3, 1]])[y % 2, x % 2] / 4
    a[:] = bandes[np.clip((y / 46 * 3 + trame - 0.4).astype(int), 0, 3)]
    def colline(base, haut, teintes, ph):
        t = base - haut * (np.sin(x[0] / 47.0 + ph) * 0.5 + np.sin(x[0] / 19.0 + ph * 2) * 0.25 + 0.6)
        d = y - t[None]
        for k, c in enumerate(teintes):
            a[d > k * 5 + trame * 4] = P[c]
    colline(40, 13, ["lointain_2", "lointain_1"], 0.4)
    colline(50, 9, ["vegetation_4", "vegetation_3"], 2.2)
    a[60:] = P["vegetation_3"]
    for _ in range(520):                                # l'herbe du talus
        i, j = int(rng.integers(l)), int(rng.integers(52, h))
        a[j:j + 2, i] = P["vegetation_4" if rng.random() < 0.5 else "vegetation_2"]
    a[56:64] = P["pierre_2"]                            # le ballast, ses traverses, ses deux rails
    a[56:64][rng.random((8, l)) < 0.3] = P["gris_4"]
    a[58:63][:, (x[0] % 9) < 4] = P["brun_2"]
    for j in (58, 62):
        a[j], a[j + 1] = P["gris_5"], P["gris_1"]
    a[76:96] = P["pierre_2"]                            # la route
    a[76:96][rng.random((20, l)) < 0.12] = P["pierre_1"]
    a[75], a[96] = P["gris_5"], P["pierre_1"]
    a[86][(x[0] % 26) < 13] = P["lin_4"]
    im = Image.fromarray(np.dstack([a, np.full((h, l), 255, np.uint8)]), "RGBA")
    return im


def tableau():
    """La tête de la fenêtre des transports (un train, des camions, un bus), et les fonds sur lesquels on compose
    une rame : la même campagne, coupée au ras des rails ou de la route."""
    l, h = 612, 128
    im = paysage(l, 100)
    fond = Image.new("RGBA", (l, h), M.PAL["ciel_2"] + (255,))
    fond.alpha_composite(im, (0, 28))
    im = fond

    def poser(nom, gauche, pied, retourne=False):
        v = petit(nom, 0.0, 0.72)
        v = v.transpose(Image.FLIP_LEFT_RIGHT) if retourne else v
        im.alpha_composite(v, (gauche, pied + 28 - v.height))
        return gauche + v.width + 1
    gx = 20
    for nom in ("couvert", "citerne", "houille", "plat_bois", "voiture", "tender", "locomotive"):
        gx = poser(nom, gx, 63)
    avant = im.copy()                                # avant les moteurs : pas de route, un pré
    herbe = im.crop((0, 92, l, 102))
    for y in range(102, h, 10):
        avant.paste(herbe if y // 10 % 2 else herbe.transpose(Image.FLIP_LEFT_RIGHT), (0, y))
    avant.save(os.path.join(M.ASSETS, "ui/transports/tableau_fer.png"))
    poser("camion_benne_pierre", 420, 86, True)
    poser("camion_bache", 250, 95)
    poser("autobus", 60, 95)
    poser("camion_citerne", 540, 95)
    im.save(os.path.join(M.ASSETS, "ui/transports/tableau.png"))
    nu = paysage(624, 100)
    for nom, bas in (("fond_fer", 66), ("fond_route", 97)):
        f = Image.new("RGBA", (624, 84), M.PAL["ciel_2"] + (255,))
        f.alpha_composite(nu.crop((0, max(0, bas - 84), 624, bas)), (0, max(0, 84 - bas)))
        if nom == "fond_route":                      # la voie ferrée, derrière, disparaît sous l'herbe
            herbe = nu.crop((0, 64, 624, 75))
            for y in (52 - 13, 52 - 2):
                f.paste(herbe, (0, y))
        f.save(os.path.join(M.ASSETS, "ui/transports/%s.png" % nom))


def declarer(noms):
    """Aux mêmes palettes que les navires : l'âge, et celles des gens qu'on y voit (tests/test_assets.gd)."""
    M.declarer(noms)


def main():
    icone()
    declarer(["ui/icone_voie_ferree.png", "sprites/industriel/voie_ferree.png", "sprites/industriel/vapeur_train.png", "sprites/industriel/route_goudronnee.png"] + ["sprites/industriel/train_%s.png" % n for n in VEHICULES] + [r for r, _ in vignettes()] + ["ui/transports/%s.png" % n for n in ("tableau", "tableau_fer", "fond_fer", "fond_route")])
    tableau()
    voie()
    route_goudronnee()
    vapeur()
    from multiprocessing import Pool
    with Pool() as p:
        p.map(vignette, vignettes(), chunksize=2)
        if sys.argv[1:2] == ["vignettes"]:
            return
        d = dict(p.map(un, VEHICULES, chunksize=1))
    with open(os.path.join(RACINE, "data/trains_planches.json"), "w", encoding="utf-8") as f:
        f.write('{\n  "note": "Généré par outils/assets_train.py : pour chaque véhicule, %d images d\'un tour de roue (%g unités), chacune sous %d caps, du haut de l\'écran au bas par la droite, [x, y, largeur, hauteur, écart x, écart y] en pixels fins ; les autres caps sont leur miroir.",\n  "tour_u": %g,\n  "voie": {"planche": "sprites/industriel/voie_ferree.png", "case": %d, "caps": %d, "colonnes": 16, "pas_u": %g, "variantes": %d},\n  "route": {"planche": "sprites/industriel/route_goudronnee.png", "case": %d, "caps": %d, "colonnes": 16, "pas_u": %g, "variantes": %d},\n  "vapeur": {"planche": "sprites/industriel/vapeur_train.png", "case": 48, "images": 10},\n  "vehicules": {\n' % (IMAGES, TOUR, CAPS, TOUR, VOIE_CASE, VOIE_CAPS, VOIE_PAS, VARIANTES, VOIE_CASE, VOIE_CAPS, ROUTE_PAS, VARIANTES))
        f.write(",\n".join("    %s: %s" % (json.dumps(n), json.dumps(d[n])) for n in VEHICULES))
        f.write("\n  }\n}\n")
    print([(n, Image.open(os.path.join(M.ASSETS, d[n]["planche"])).size) for n in d])


def apercu(sortie, noms):
    noms = noms or list(VEHICULES)
    f = Image.new("RGBA", (1500, 10 + 138 * len(noms)), M.PAL["vegetation_3"] + (255,))
    y = 10
    for nom in noms:
        x, h = 10, 0
        for i in (8, 5, 2, 0, 11, 14, 16):
            im, _ = peindre(VEHICULES[nom][0](1), cap(i))
            if x + im.width > f.width:
                break
            f.alpha_composite(im, (x, y))
            x += im.width + 14
            h = max(h, im.height)
        y += min(h, 130) + 8
    f.save(sortie)


if __name__ == "__main__":
    completer()
    if sys.argv[1:2] == ["apercu"]:
        apercu(sys.argv[2], sys.argv[3:])
    else:
        main()
