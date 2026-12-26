#!/usr/bin/env python3
"""L'atome, l'ordinateur, l'espace et le futur (docs/moderne.md, tranches 2 et 3) : centrale nucléaire, usine de
puces, champ solaire, pas de tir et ses fusées, centre de calcul, centrale à fusion, ferme verticale, tours-jardins ;
minerai d'uranium, puce, module d'habitation posés sur la peau.

Même moteur et mêmes sorties que outils/assets_moderne.py (jour, « _nuit »). Palettes : data/palettes/moderne.json
et futur.json. Usage : python3 outils/assets_futur.py [noms] [--planche sortie.png], puis dessins_objets.py,
assets_chantiers.py et emprises.py.
"""
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_moderne as M
from assets_moderne import AQ, B, C, DOSSIER, RACINE, OMBRE, Toile, _bruit, beton, briques, gravier, plan_d, plan_g, tole, uni, vitre

FUTUR = os.path.join(RACINE, "data", "palettes", "futur.json")
C.update({n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in json.load(open(FUTUR, encoding="utf-8"))["couleurs"].items()})
_p = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8"))
_t = np.array([c for n, c in C.items() if n not in _p["reservees_feu"] and c != OMBRE])
M.PALETTE = PALETTE = (_t, AQ.lab(_t))
CERAM = uni(C["ceram_4"], 5, 0.05)


# ------------------------------------------------------------------ formes de plus
def revolution(t, u, v, z0, z1, rayon, peindre, haut=None):
    """Tour ronde dont le rayon change avec la hauteur (rayon(k), k de 0 à 1)."""
    x0, y0 = t.cx + u - v, t.cy + (u + v) / 2
    corps, clair, coord = np.zeros((t.h, t.w), bool), np.zeros((t.h, t.w)), np.zeros((t.h, t.w))
    for i in range(int(z1 - z0) * 2):
        z = z0 + i / 2
        r = rayon((z - z0) / (z1 - z0))
        k = (t.x - x0) / (r * 1.414)
        bord = r * 0.707 * np.sqrt(np.clip(1 - k * k, 0, 1))
        m = (np.abs(k) < 1) & (np.abs(t.y - (y0 - z + bord)) < 1.2)
        corps |= m
        clair[m], coord[m] = k[m], z - z0
    lum = 0.60 + 0.56 * np.sqrt(np.clip(1 - (clair + 0.35) ** 2 / 1.9, 0, 1)) - 0.18 * (clair > 0.55)
    t._poser(corps, peindre(np.arcsin(np.clip(clair, -1, 1)) * 40 + 90, coord) * lum[..., None])
    if haut is not None:
        r = rayon(1)
        d = ((t.x - x0) / (r * 1.414)) ** 2 + ((t.y - y0 + z1) / (r * 0.707)) ** 2 < 1
        t._poser(d, np.array(haut, float) * (0.94 + 0.1 * _bruit(t.x, t.y, 4))[..., None])
        t._poser(d & (((t.x - x0) / (r * 1.24)) ** 2 + ((t.y - y0 + z1) / (r * 0.60)) ** 2 < 1), np.array(C["acier_1"], float))


def verre_bleu(larg, haut, pas=(9, 12)):
    return vitre(larg, haut, C["ceram_2"], pas)


def toit_plat(t, U, V, H, rebord, e=4):
    t.dessus(0, U, 0, V, H + 5, uni(rebord))
    t.dessus(e, U - e, e, V - e, H + 4, gravier)
    t.gauche(V, 0, U, H - 1, H + 5, uni(rebord))
    t.droite(U, 0, V, H - 1, H + 5, uni(rebord))


def socle(t, U, V, z=4):
    t.boite(-2, U + 2, -2, V + 2, 0, z, uni(C["beton_3"]), uni(C["beton_4"]))


def feuillage(t, m, g=3, sec=0.0):
    """De la verdure sur un masque : touffes éclairées d'en haut."""
    b = nd.gaussian_filter(_bruit(t.x, t.y, g), 1.1)
    k = (b - b[m].min()) / max(1e-6, np.ptp(b[m])) if m.any() else b
    rampe = np.array([C["jardin_1"], C["jardin_2"], C["jardin_2"], C["jardin_3"], C["jardin_3"], C["jardin_4"]], float)
    t._poser(m, rampe[np.clip(k * 6.4 - 0.2, 0, 5).astype(int)], trait=False)


# ------------------------------------------------------------------ l'atome et l'ordinateur
def nucleaire():
    """Deux tours de refroidissement, le bâtiment du réacteur sous son dôme, la salle des machines."""
    U, V = 168, 120
    t = Toile(312, 316, U, V)
    socle(t, U, V)
    tour = beton(C["beton_5"], 41, 9)
    r = lambda k: 33 * (0.70 + 0.62 * (k - 0.72) ** 2 / 0.52 * 0.9 + 0.02)
    for u, v in ((36, 36), (112, 34)):
        revolution(t, u, v, 6, 176, r, tour, C["beton_6"])
        t.cylindre(u, v, 34, 4, 9, uni(C["beton_2"]))
    # réacteur
    t.cylindre(44, 92, 22, 4, 62, beton(C["calcaire_4"], 6, 20))
    t.dome(44, 92, 22, 62, 27, uni(C["calcaire_4"], 6, 0.05))
    t.cylindre(44, 92, 22.5, 56, 60, uni(C["email_3"]))
    # salle des machines
    t.boite(78, U, 84, V, 4, 50, beton(C["alu_2"], 9, 60), gravier)
    t.gauche(V, 78, U, 42, 50, uni(C["email_3"]))
    t.droite(U, 84, V, 42, 50, uni(C["email_3"]))
    for i in range(4):
        t.baie("g", V, 84 + i * 16, 22, 11, 14, C["beton_5"], 0.9, (6, 9))
    t.gauche(V, 148, 163, 4, 36, tole(C["acier_4"], 3, 4))
    t.baie("d", U, 92, 20, 18, 16, C["beton_5"], 0.9, (6, 9))
    t.trait((62, 100, 40), (80, 104, 40), C["alu_1"], 2.4)
    return t


def puces():
    """Usine de semi-conducteurs : blanche, étanche, ses gros tuyaux d'air sur le toit."""
    U, V, H = 128, 84, 46
    t = Toile(240, 220, U, V)
    socle(t, U, V)
    t.boite(0, U, 0, V, 4, H, beton(C["alu_3"], 8, 80), gravier)
    toit_plat(t, U, V, H, C["alu_2"])
    t.gauche(V, 0, U, 30, 34, uni(C["verre_3"]))
    t.droite(U, 0, V, 30, 34, uni(C["verre_3"]))
    for i in range(3):                                 # centrales d'air
        t.boite(12 + i * 38, 38 + i * 38, 12, 34, H + 4, H + 18, tole(C["alu_2"], 4 + i, 5), uni(C["alu_3"]))
        for v in (17, 27):
            t.cylindre(25 + i * 38, v, 5.2, H + 18, H + 20, uni(C["acier_3"]), C["acier_2"])
    for k in (46, 56, 66):
        t.trait((10, k, H + 9), (116, k, H + 9), C["alu_1"], 3.0)
        t.trait((10, k, H + 10.4), (116, k, H + 10.4), C["alu_3"], 1.0)
    m = t.baie("g", V, 8, 8, 62, 18, C["beton_6"], 0, (10, 30))
    t.nuit |= m
    t.porte(V, 88, 17, 41, C["verre_3"], C["alu_3"])
    t.boite(82, 111, V, V + 10, 43, 46, uni(C["alu_1"]), uni(C["alu_3"]))
    for a in (10, 46):
        t.baie("d", U, a, 8, 26, 18, C["beton_6"], 0.9, (9, 30))
    for v in (18, 38):                                 # cuves d'azote
        t.cylindre(U + 15, v, 8, 0, 44, uni(C["alu_3"], 3, 0.04))
        t.dome(U + 15, v, 8, 44, 7, uni(C["alu_3"], 3, 0.04))
        t.cylindre(U + 15, v, 8.3, 30, 33, uni(C["verre_3"]))
    return t


class Plasma(Toile):
    """La même toile, dont une partie luit en bleu la nuit."""
    plasma = None

    def lampes(self):
        a = np.array(super().lampes())
        a[self.plasma & self.op] = C["plasma_3"] + (255,)
        a[nd.binary_erosion(self.plasma)] = C["plasma_4"] + (255,)
        return Image.fromarray(a, "RGBA")


def solaire():
    """Quatre rangées de panneaux inclinés vers la lumière."""
    U, V = 128, 116
    t = Toile(256, 184, U, V)
    for i in range(4):
        v0 = 6 + i * 29
        for a in (8, 44, 82, 118):
            t.trait((a, v0 + 2, 0), (a, v0 + 2, 26), C["alu_1"], 1.2)
            t.trait((a, v0 + 20, 0), (a, v0 + 20, 10), C["alu_1"], 1.2)
        # pan incliné : z = 28 au fond, 8 devant
        X, Y = t.x - t.cx, t.y - t.cy
        p = 20 / 22
        vv = (2 * (Y + 28 + p * v0) - X) / (2 * (1 + p))
        uu = X + vv
        a, b = uu, vv - v0
        m = (a >= 2) & (a < U - 4) & (b >= 0) & (b < 22)
        k = (a * 0.7 + b * 1.6 + i * 23) % 92
        c = np.where((k < 20)[..., None], np.array(C["verre_3"], float), np.array(C["nuit_bleue_3"], float))
        c = np.where((k > 60)[..., None], np.array(C["nuit_bleue_2"], float), c)
        c = np.where((((a - 2) % 10 < 1) | (b % 7.4 < 0.9))[..., None], np.array(C["acier_4"], float), c)
        c = np.where((((a - 2) % 40 < 1.6) | (b < 1) | (b > 20.6))[..., None], np.array(C["alu_2"], float), c)
        t._poser(m, c)
    t.boite(U + 2, U + 14, 88, 104, 0, 22, uni(C["calcaire_4"]), uni(C["beton_6"]))
    t.droite(U + 14, 91, 101, 3, 17, uni(C["email_3"]))
    return t


def pas_de_tir():
    """L'aire de lancement : dalle, tour de service rouge et blanche, sphères de carburant, salle de contrôle.
    La fusée est un dessin à part (« fusee_* »), posé sur la dalle par scripts/espace.gd."""
    U, V = 152, 128
    t = Toile(300, 412, U, V)
    t.boite(0, U, 0, V, 0, 6, uni(C["beton_3"]), beton(C["beton_4"], 6, 30))
    d = 26                                             # la table de tir et sa fosse
    t.boite(60, 60 + 2 * d, 34, 34 + 2 * d, 6, 14, beton(C["beton_4"], 7), beton(C["beton_5"], 8, 26))
    t.dessus(70, 102, 44, 76, 14, uni(C["acier_1"]))
    for k in range(-1, 5):
        t.dessus(62 + k * 9, 66 + k * 9, 82, 86, 14, uni(C["laiton_4"]))
    # tour de service
    u0, v0, e, z1 = 40, 24, 9, 262
    n = 13
    for i in range(n):
        a, b = 6 + (z1 - 6) * i / n, 6 + (z1 - 6) * (i + 1) / n
        teinte = C["signal_2"] if i % 2 == 0 else C["calcaire_4"]
        sombre = tuple(int(c * 0.62) for c in teinte)
        pts = [(u0 - e, v0 - e), (u0 + e, v0 - e), (u0 + e, v0 + e), (u0 - e, v0 + e)]
        for j in (0, 1, 3, 2):
            t.trait(pts[j] + (a,), pts[j] + (b,), teinte if j != 0 else sombre, 1.3)
        for j, k in ((3, 2), (2, 1)):
            t.trait(pts[j] + (a,), pts[k] + (b,), sombre, 0.8)
            t.trait(pts[j] + (b,), pts[k] + (b,), teinte, 0.9)
    t.boite(u0 - e, u0 + e, v0 - e, v0 + e, z1, z1 + 5, uni(C["acier_3"]), uni(C["acier_4"]))
    t.trait((u0, v0, z1 + 5), (u0, v0, z1 + 26), C["alu_2"], 1.0)
    for z in (96, 164, 224):                           # bras
        t.boite(u0 + e, u0 + e + 26, v0 + 2, v0 + 8, z, z + 5, uni(C["acier_4"]), uni(C["acier_5"]))
    X, Y = t.cx + u0 - v0, t.cy + (u0 + v0) / 2 - z1 - 27
    m = np.hypot(t.x - X, t.y - Y) < 2.6
    t._poser(m, np.array(C["signal_3"], float))
    t.nuit |= m
    # sphères d'oxygène et d'hydrogène liquides
    for u, v in ((132, 26), (132, 62)):
        for a in range(4):
            k = a * np.pi / 2 + 0.6
            t.trait((u + 9 * np.cos(k), v + 9 * np.sin(k), 6), (u + 9 * np.cos(k), v + 9 * np.sin(k), 22), C["acier_3"], 1.2)
        X, Y = t.cx + u - v, t.cy + (u + v) / 2 - 28
        l = np.hypot(t.x - X + 6, t.y - Y + 7)
        t._poser(np.hypot(t.x - X, t.y - Y) < 17, np.array(C["alu_3"], float) * np.clip(1.1 - l / 52, 0.5, 1.08)[..., None])
    # salle de contrôle
    t.boite(10, 66, 100, V - 2, 6, 36, beton(C["calcaire_4"], 12, 50), gravier)
    t.gauche(V - 2, 10, 66, 32, 38, uni(C["verre_3"]))
    t.droite(66, 100, V - 2, 32, 38, uni(C["verre_3"]))
    m = t.baie("g", V - 2, 15, 14, 30, 13, C["alu_2"], 0, (7, 30))
    t.nuit |= m
    t.gauche(V - 2, 50, 62, 6, 34, uni(C["verre_2"]))
    t.dome(24, 110, 7, 38, 12, uni(C["alu_3"], 3, 0.04))
    return t


def calcul():
    """Centre de calcul : façade de verre sombre, voyants, paraboles et tour de relais."""
    U, V, H = 104, 76, 92
    t = Toile(200, 316, U, V)
    socle(t, U, V)
    t.boite(0, U, 0, V, 4, H, uni(C["acier_2"], 4, 0.06), gravier)
    toit_plat(t, U, V, H, C["alu_2"])
    u, _ = plan_g(t, V)
    for i in range(4):
        z = 24 + i * 17
        m = t.baie("g", V, 6, z, U - 12, 11, C["acier_3"], 0, (6, 30))
        m2 = t.baie("d", U, 6, z, V - 12, 11, C["acier_3"], 0, (6, 30))
        t.nuit |= (m | m2) & (_bruit(np.floor(t.x / 6), t.y * 0 + i, 5) > 0.34)
    t.gauche(V, 0, 4, 4, H, uni(C["verre_4"]))
    t.gauche(V, U - 4, U, 4, H, uni(C["verre_4"]))
    t.porte(V, 42, 19, 40, C["verre_3"], C["alu_2"])
    # tour de relais
    uu, vv = 78, 26
    for a, b, r, c in ((H + 4, H + 120, 3.2, C["alu_3"]), (H + 120, H + 160, 1.4, C["signal_2"])):
        t.cylindre(uu, vv, r, a, b, uni(c, 3, 0.05), c)
    for z in (H + 74, H + 100):
        t.cylindre(uu, vv, 10, z, z + 4, uni(C["alu_2"]), C["alu_1"])
        for a in (-9, 0, 9):
            X, Y = t.cx + uu - vv + a, t.cy + (uu + vv) / 2 - z + 6
            t._poser((np.abs(t.x - X) < 2.6) & (np.abs(t.y - Y) < 7), np.array(C["calcaire_4"], float))
    X, Y = t.cx + uu - vv, t.cy + (uu + vv) / 2 - H - 162
    m = np.hypot(t.x - X, t.y - Y) < 2.4
    t._poser(m, np.array(C["signal_3"], float))
    t.nuit |= m
    for a, b, r in ((26, 40, 17), (54, 54, 12)):       # paraboles
        t.trait((a, b, H + 4), (a, b, H + 4 + r * 0.8), C["acier_3"], 1.8)
        X, Y = t.cx + a - b, t.cy + (a + b) / 2 - H - 4 - r
        k, w = (t.x - X) * 0.86 + (t.y - Y) * 0.5, -(t.x - X) * 0.5 + (t.y - Y) * 0.86
        d = np.hypot(k / (r * 0.62), w / r)
        t._poser(d < 1, np.array(C["alu_3"], float) * np.clip(0.78 + 0.24 * k / r + 0.12 * d, 0.5, 1.05)[..., None])
        t.trait((a, b, H + 4 + r), (a - 9, b + 3, H + 10 + r), C["acier_3"], 0.9)
    return t


# ------------------------------------------------------------------ le futur
def fusion():
    """Centrale à fusion : une enceinte ronde de céramique, l'anneau de plasma visible par ses hublots, les bobines."""
    U, V = 150, 132
    t = Plasma(300, 236, U, V)
    socle(t, U, V)
    t.boite(0, 46, 84, V, 4, 40, beton(C["ceram_4"], 8, 60), gravier)
    cx, cv = 88, 62
    t.cylindre(cx, cv, 60, 4, 18, beton(C["ceram_3"], 9, 60), C["ceram_3"])
    t.cylindre(cx, cv, 52, 18, 60, beton(C["ceram_4"], 10, 60), C["ceram_4"])
    x0, y0 = t.cx + cx - cv, t.cy + (cx + cv) / 2
    # bandeau de plasma, vu à travers le mur
    k = (t.x - x0) / (52 * 1.414)
    bord = 52 * 0.707 * np.sqrt(np.clip(1 - k * k, 0, 1))
    z = y0 + bord - t.y
    m = (np.abs(k) < 0.985) & (z > 30) & (z < 45) & (t.y > y0 - 60)
    a = np.arcsin(np.clip(k, -1, 1))
    onde = np.abs(z - 37.5 - 1.6 * np.sin(a * 21)) / 7.5
    r = np.array([C["plasma_4"], C["plasma_3"], C["plasma_2"], C["plasma_1"]], float)
    t._poser(m, r[np.clip(onde * 3.6, 0, 3).astype(int)])
    t.plasma = m & (onde < 0.62)
    for i in range(-7, 8):                             # bobines supraconductrices
        s = (np.abs(a - i * 0.205) < 0.030) & (z > 18) & (z < 62) & (t.y > y0 - 62) & (np.abs(k) < 1)
        t._poser(s, np.array(C["ceram_2"] if i % 2 else C["cuivre_3"], float))
    t.dome(cx, cv, 40, 60, 26, uni(C["ceram_4"], 4, 0.04))
    X, Y = t.x - x0, t.y - y0 + 60
    for q in range(3):
        b = np.hypot(X / (40 * 1.414), Y / 26)
        t.c[(t.piece == t.n) & (np.abs(b - 0.45 - q * 0.22) < 0.018)] = C["ceram_2"]
    t.cylindre(cx, cv, 8, 82, 94, uni(C["ceram_3"]), C["plasma_3"])
    t.plasma |= t.piece == t.n
    t.nuit &= ~t.plasma
    t.gauche(V, 0, 46, 34, 44, uni(C["plasma_2"]))
    t.droite(46, 84, V, 34, 44, uni(C["plasma_2"]))
    t.dessus(0, 46, 84, V, 44, uni(C["ceram_3"]))
    m = t.baie("g", V, 5, 12, 16, 15, C["ceram_2"], 0, (6, 30))
    t.nuit |= m
    t.porte(V, 25, 16, 38, C["plasma_2"], C["ceram_2"])
    return t


def ferme():
    """Ferme verticale : six étages de verre, des salades et du blé sous des lampes roses."""
    U, V, H = 92, 72, 168
    t = Toile(180, 268, U, V)
    socle(t, U, V)
    t.boite(0, U, 0, V, 4, H, CERAM, uni(C["ceram_3"]))
    for i in range(6):
        z = 26 + i * 23
        for face, plan, large in (("g", V, U), ("d", U, V)):
            m = t.baie(face, plan, 4, z, large - 8, 18, C["ceram_3"], 0, (22, 60), False)
            w, zz = plan_g(t, V) if face == "g" else plan_d(t, U)
            bas = m & (zz - z < 4 + 6 * _bruit(np.floor(w / 3), w * 0 + i, 6 + i))
            feuillage(t, bas, 20 + i)
            t.nuit |= m & ~bas & (zz - z > 13)
    t.dessus(0, U, 0, V, H + 4, uni(C["ceram_4"], 3, 0.04))
    t.gauche(V, 0, U, H - 2, H + 4, CERAM)
    t.droite(U, 0, V, H - 2, H + 4, CERAM)
    t.dessus(7, U - 7, 7, V - 7, H + 4, vitre(80, 60, C["ceram_2"], (12, 12)))
    a, b = t.x - t.cx, 2 * (t.y - t.cy + H + 4)
    u, v = (a + b) / 2, (b - a) / 2
    feuillage(t, (u > 10) & (u < U - 10) & (v > 10) & (v < V - 10) & (_bruit(np.floor(u / 12), np.floor(v / 12), 3) > 0.35) & ((u % 12) > 2) & ((v % 12) > 2), 9)
    t.porte(V, U / 2 - 9, 18, 40, C["jardin_2"], C["ceram_3"])
    for a in (8, 66):
        t.boite(a, a + 18, V + 2, V + 9, 0, 6, uni(C["ceram_2"]), uni(C["terre_1"]))
        w, z = plan_g(t, V + 6)
        feuillage(t, (w > a) & (w < a + 18) & (z > 3) & (z < 13 + 3 * np.sin(w)), 31)
    return t


def tour_jardin(g=1, etages=8, U=66, V=58, tourne=0, verre=C["verre_4"], bandeau=None):
    """Une tour d'habitation : planchers blancs débordants, balcons plantés, verre ; une allure par graine."""
    t = Toile(200, 400, 78, 64)
    rng = np.random.default_rng(g)
    bandeau = bandeau or C["ceram_4"]
    socle(t, 78, 64)
    E = 34
    u0, v0 = 6, 4
    for n in range(etages):
        z = 4 + n * E
        k = tourne * n
        a, b = u0 + max(0, k) + (3 if n == etages - 1 else 0), u0 + U + min(0, k)
        c, d = v0 + (3 if n == etages - 1 else 0), v0 + V
        t.boite(a, b, c, d, z, z + E, vitre(b - a, E, C["ceram_2"], (11, 60)), uni(C["ceram_3"]))
        mg, md = t.piece == t.n - 1, t.piece == t.n
        w, _ = plan_g(t, d)
        w2, _ = plan_d(t, b)
        t.nuit |= mg & (_bruit(np.floor((w - a) / 11), w * 0 + n, g) > 0.42)
        t.nuit |= md & (_bruit(np.floor(w2 / 11), w2 * 0 + n, g + 9) > 0.5)
        av = 5
        t.boite(a - 1, b + av, c - 1, d + av, z + E - 5, z + E, uni(bandeau, 3, 0.05), uni(C["ceram_3"]))
        if n < etages - 1:                             # verdure au bord du balcon, elle retombe
            for face in (0, 1):
                w, zz = plan_g(t, d + av) if face == 0 else plan_d(t, b + av)
                debut, fin = (a, b + av) if face == 0 else (c, d + av)
                larg = 12 + int(rng.integers(14))
                p = debut + rng.random() * max(1, fin - debut - larg)
                haut = 6 + 3 * np.sin(w * 0.9 + n) + 2 * np.sin(w * 0.37)
                m = (w > p) & (w < p + larg) & (zz > z + E - 6 - 2.5 * (1 + np.sin(w * 1.3 + g))) & (zz < z + E + haut)
                feuillage(t, m, 40 + n + g)
    H = 4 + etages * E
    a, b = t.x - t.cx, 2 * (t.y - t.cy + H)
    u, v = (a + b) / 2, (b - a) / 2
    k = max(0, tourne * (etages - 1))
    x, y = (u - (u0 + k + U * 0.46)) / (U * 0.40), (v - (v0 + V * 0.52)) / (V * 0.38)
    feuillage(t, x * x + y * y < 1 + 0.2 * np.sin(np.arctan2(y, x) * 5), 60 + g)
    for i in range(3):                                 # petits arbres du toit
        uu, vv = u0 + k + U * (0.28 + 0.2 * i), v0 + V * (0.4 + 0.16 * (i % 2))
        X, Y = t.cx + uu - vv, t.cy + (uu + vv) / 2 - H
        t._poser((np.abs(t.x - X) < 1.2) & (t.y < Y) & (t.y > Y - 9), np.array(C["terre_1"], float), trait=False)
        feuillage(t, np.hypot((t.x - X) / 8, (t.y - Y + 14) / 7) < 1 + 0.12 * np.sin(np.arctan2(t.y - Y + 14, t.x - X) * 6), 70 + i + g)
    t.porte(v0 + V, u0 + U / 2 - 9, 18, 28, C["verre_3"], C["ceram_3"])
    return t


# ------------------------------------------------------------------ fusées
def _fusee(h, r, corps, pointe, bandes=(), ailerons=None, hublots=0, jupe=None, ailes=None):
    """Une fusée debout, de face ; h : hauteur, r : demi-largeur."""
    w = 4 * int(np.ceil((r + (ailerons or 0) + 6) / 2))
    hh = 4 * int(np.ceil((h + 6) / 4))
    y, x = np.mgrid[:hh, :w] + 0.5
    X, Z = x - w / 2, hh - 4 - y
    im = np.zeros((hh, w, 4), np.uint8)
    rampe = lambda n: np.array([C[k] for k in n], np.uint8)
    lum = np.clip(0.94 - np.abs(X / r + 0.32) * 0.62, 0, 0.99)

    def peindre(m, noms):
        q = rampe(noms)
        k = np.clip((lum * len(noms) + (np.array([[0, 2], [3, 1]])[y.astype(int) % 2, x.astype(int) % 2] / 4 - 0.4) * 0.5).astype(int), 0, len(noms) - 1)
        im[m] = np.dstack([q[k], np.full((hh, w), 255, np.uint8)])[m]
    if ailerons:
        for s in (-1, 1):
            m = (s * X > r - 2) & (s * X < r + ailerons) & (Z > 0) & (Z < h * 0.20 - (s * X - r) * 1.3)
            peindre(m, jupe or corps)
    if ailes:
        for s in (-1, 1):
            m = (s * X > r - 2) & (s * X < r + ailes[1]) & (Z > ailes[0]) & (Z < ailes[0] + ailes[2] - (s * X - r) * 1.0)
            peindre(m, jupe or corps)
    zp = h * 0.80
    prof = np.where(Z < zp, r, r * np.sqrt(np.clip(1 - ((Z - zp) / (h - zp)) ** 2, 0, 1)))
    m = (np.abs(X) < prof) & (Z > 5)
    peindre(m, corps)
    peindre(m & (Z > zp + 3), pointe)
    for z0, z1, noms in bandes:
        peindre(m & (Z > z0 * h) & (Z < z1 * h), noms)
    for i in range(hublots):
        d = np.hypot(X, Z - h * (0.66 - 0.055 * i))
        im[(d < 3.2)] = C["ceram_1"] + (255,)
        im[(d < 2.2)] = C["verre_4"] + (255,)
    for i in (-1, 0, 1):                               # tuyères
        t = (np.abs(X - i * r * 0.58) < 1.6 + (6 - Z) * 0.35) & (Z > 0) & (Z <= 6)
        im[t] = C["acier_2"] + (255,)
    plein = im[..., 3] > 0
    trait = plein & ~nd.binary_erosion(plein)
    im[trait] = C["nuit_1"] + (255,)
    return Image.fromarray(im, "RGBA")


def flammes():
    """Quatre images du jet des moteurs (32 x 96) : cœur blanc, puis les couleurs du feu."""
    n, w, h = 4, 32, 96
    y, x = np.mgrid[:h, :w] + 0.5
    im = np.zeros((h, w * n, 4), np.uint8)
    for i in range(n):
        d = np.abs(x - w / 2 + 1.6 * np.sin(y / 6 + i * 1.6) * (y / h))
        long = h * (0.78 + 0.18 * np.sin(i * 2.1 + 1))
        large = 9 * np.sqrt(np.clip(1 - y / long, 0, 1)) * (1 + 0.35 * np.sin(np.pi * np.clip(y / long, 0, 1)))
        for part, c in ((1.0, "feu_1"), (0.74, "feu_2"), (0.5, "feu_3"), (0.26, "neige_2")):
            im[:, w * i:w * (i + 1)][(d < large * part) & (y < long * (0.55 + 0.45 * part))] = C[c] + (255,)
    return Image.fromarray(im, "RGBA")


BLANC = ["ceram_1", "ceram_2", "ceram_3", "ceram_4", "ceram_4"]
NOIR = ["nuit_1", "acier_1", "acier_1", "acier_2"]
ACIER = ["acier_2", "alu_1", "alu_2", "alu_3", "alu_3"]
ROUGE = ["signal_1", "signal_2", "signal_2", "signal_3"]
FUSEES = {
    # l'orbite et la Lune : trois étages blancs à damiers noirs
    "fusee_etages": lambda: _fusee(236, 15, BLANC, BLANC, [(0.05, 0.10, NOIR), (0.34, 0.38, NOIR), (0.58, 0.61, NOIR), (0.13, 0.15, ROUGE), (0.70, 0.72, NOIR)], 9, 0, NOIR),
    # le futur : elle revient se poser debout
    "fusee_reutilisable": lambda: _fusee(240, 17, ACIER, NOIR, [(0.50, 0.53, NOIR), (0.09, 0.11, NOIR)], 12, 3, NOIR, (168, 9, 26)),
    # le vaisseau-colonie : la navette qui rejoint l'arche en orbite
    "vaisseau_colonie": lambda: _fusee(248, 20, BLANC, BLANC, [(0.16, 0.18, ["plasma_1", "plasma_2", "plasma_3", "plasma_3"]), (0.48, 0.50, ["plasma_1", "plasma_2", "plasma_3", "plasma_3"])], 16, 6, ["ceram_1", "ceram_2", "ceram_2", "ceram_3"], (120, 13, 40)),
}


# ------------------------------------------------------------------ objets posés sur la peau
def puce():
    """Une puce sur son socle de céramique noire, pattes dorées."""
    t = Toile(116, 88, 50, 50, 6)
    for i in range(7):
        k = 4 + i * 6.4
        t.boite(k, k + 3, 50, 57, 0, 2, uni(C["laiton_3"]), uni(C["laiton_4"]))
        t.boite(50, 57, k, k + 3, 0, 2, uni(C["laiton_3"]), uni(C["laiton_4"]))
        t.boite(-7, 0, k, k + 3, 0, 2, uni(C["laiton_3"]), uni(C["laiton_4"]))
        t.boite(k, k + 3, -7, 0, 0, 2, uni(C["laiton_3"]), uni(C["laiton_4"]))
    t.boite(0, 50, 0, 50, 2, 9, uni(C["acier_1"], 3, 0.05), uni(C["acier_2"], 3, 0.05))
    grille = lambda u, v: np.where((((u % 5) < 1) | ((v % 7) < 1))[..., None], np.array(C["laiton_3"], float),
                                   np.where((_bruit(np.floor(u / 5), np.floor(v / 7), 4) > 0.5)[..., None], np.array(C["verre_3"], float), np.array(C["plasma_2"], float)))
    t.dessus(10, 40, 10, 40, 9, uni(C["laiton_4"]))
    t.dessus(12, 38, 12, 38, 9, grille)
    return t


def module():
    """Module d'habitation : un cylindre couché de céramique, ses hublots, son sas."""
    t = Toile(128, 100, 74, 34, 6)
    v, r = 17, 19
    for u in np.arange(0, 70, 0.5):                    # tranches du cylindre couché, de l'arrière à l'avant
        x0, y0 = t.cx + u - v, t.cy + (u + v) / 2 - r - 4
        d = np.hypot((t.x - x0) / 0.80, t.y - y0 - (t.x - x0) * -0.42) / r
        m = d < 1
        lum = np.clip(1.02 - 0.5 * ((t.y - y0) / r + 0.55).clip(0, 1.4), 0.4, 1.05)
        bande = u % 17 < 1 or 30 < u < 34
        t._poser(m, np.array(C["plasma_3"] if 30 < u < 34 else C["ceram_2"] if bande else C["ceram_4"], float) * lum[..., None], trait=u == 0)
    t._poser(m, np.array(C["ceram_3"], float))
    for f, c in ((0.62, "ceram_2"), (0.52, "verre_2"), (0.2, "verre_4")):
        t._poser(d < f, np.array(C[c], float))
    for u in (12, 24, 46, 58):
        X, Y = t.cx + u - v - 8, t.cy + (u + v) / 2 - r + 1
        t._poser(np.hypot((t.x - X) / 0.8, t.y - Y) < 4.2, np.array(C["ceram_1"], float))
        t._poser(np.hypot((t.x - X) / 0.8, t.y - Y) < 3, np.array(C["verre_4"], float))
    for u in (8, 60):
        t.trait((u, v + 12, 6), (u, v + 18, 0), C["acier_3"], 2.0)
    return t


BATIMENTS = {
    "centrale_nucleaire": nucleaire, "usine_puces": puces, "champ_solaire": solaire, "centre_spatial": pas_de_tir, "centre_calcul": calcul,
    "centrale_fusion": fusion, "ferme_verticale": ferme,
    "tour_jardin": lambda: tour_jardin(1), "tour_jardin_1": lambda: tour_jardin(2, 7, 70, 56, 0, bandeau=C["calcaire_4"]),
    "tour_jardin_2": lambda: tour_jardin(3, 9, 62, 54, 1), "tour_jardin_3": lambda: tour_jardin(4, 8, 66, 58, -1),
}
OBJETS = {
    "uranium": lambda: M.minerai([C["acier_1"], C["beton_1"], C["beton_2"], C["beton_3"]], [C["laiton_3"], C["laiton_4"], C["jardin_3"], C["jardin_4"]], 33),
    "puce": puce, "module": module,
    "roche_lunaire": lambda: M.minerai([C["acier_1"], C["beton_2"], C["beton_3"], C["beton_5"]], [C["beton_6"], C["alu_3"]], 57),
}

if __name__ == "__main__":
    M.produire(BATIMENTS, OBJETS, {"%s/%s.png" % (DOSSIER, n): f for n, f in list(FUSEES.items()) + [("flammes_fusee", flammes)]}, (M.FICHIER, FUTUR))
