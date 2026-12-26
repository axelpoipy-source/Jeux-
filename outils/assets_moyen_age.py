#!/usr/bin/env python3
"""Les bâtiments du Moyen Âge (docs/moyen-age.md, « Compléter l'âge ») : monastère, château fort, hôtel de
ville à beffroi, université, cathédrale gothique, halle, hôtel-Dieu, draperie, nitrière et bombarde.

Même moteur et même palette que outils/assets_maisons_medievales.py : vue isométrique 2:1, lumière d'en haut
à gauche, dessinés tout de suite à leur taille en jeu (2 pixels pour 1 unité), sans ombre au sol.

Usage : python3 outils/assets_moyen_age.py [--planche sortie.png] [nom…]
puis assets_chantiers.py et emprises.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_age_bronze as B
import assets_maisons_medievales as M
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, uni
from assets_maisons_medievales import CHENE, couverture, pente_u, pente_v, pierres, plan_d, plan_g, poser

DOSSIER = "sprites/medieval"
TAILLE = (196, 182, 156)                 # pierre de taille, blonde
MOELLON = (150, 142, 138)
SOMBRE = (40, 34, 44)
VITRAIL = ((62, 84, 140), (150, 52, 58), (206, 164, 80), (76, 120, 92))


# ------------------------------------------------------------------ matières
def appareil(teinte=TAILLE, g=3, h=7, l=13):
    """Pierres de taille en assises régulières, patinées."""
    t = np.array(teinte, float)

    def f(u, z):
        r = np.floor(z / h)
        uu = u + (r % 2) * l / 2
        c = t * (0.88 + 0.20 * _bruit(np.floor(uu / l) * 5 + 3, r * 3 + 1, g))[..., None]
        c = c * (0.96 + 0.08 * _bruit(u, z, g + 1))[..., None]
        joint = ((z % h) < 1) | ((uu % l) < 1)
        c = np.where(joint[..., None], c * 0.80, c)
        tache = nd.gaussian_filter(_bruit(u, z, g + 2), 4)
        return np.where((tache > np.quantile(tache, 0.86))[..., None], c * np.array((0.86, 0.88, 0.90)), c)
    return f


def herbe(g=3, teinte=(118, 134, 78)):
    t = np.array(teinte, float)
    return lambda u, v: t * (0.86 + 0.26 * _bruit(np.floor(u / 2), np.floor(v / 2), g))[..., None]


def terre(g=3, teinte=(162, 134, 100)):
    t = np.array(teinte, float)
    return lambda u, v: t * (0.90 + 0.18 * _bruit(np.floor(u / 2), np.floor(v / 2), g))[..., None]


def dalles(g=5, teinte=(176, 164, 150)):
    t = np.array(teinte, float)

    def f(u, v):
        r = np.floor(v / 9)
        uu = u + (r % 2) * 6
        c = t * (0.86 + 0.24 * _bruit(np.floor(uu / 12), r, g))[..., None]
        return np.where((((v % 9) < 1) | ((uu % 12) < 1))[..., None], c * 0.78, c)
    return f


def tuiles_vernissees(g=9):
    """Toit de Bourgogne : losanges de tuiles vernissées."""
    noms = np.array([(178, 134, 66), (122, 58, 50), (70, 88, 66), (58, 50, 58)], float)

    def f(s, p):
        r, col = np.floor(p / 4), np.floor((s + (np.floor(p / 4) % 2) * 2) / 4)
        a, b = (col + r) % 10, (col - r) % 10
        i = np.where((a == 0) | (b == 0), 0, np.where((a == 5) & (b == 5), 2, np.where((a < 2) | (b < 2) | (a > 8) | (b > 8), 3, 1)))
        c = noms[i] * (0.86 + 0.26 * _bruit(col, r, g))[..., None]
        return np.where(((p % 4) >= 3)[..., None], c * 0.74, c)
    return f


# ------------------------------------------------------------------ formes
def face(t, f, plan, *k):
    return t.gauche(plan, *k) if f == "g" else t.droite(plan, *k)


def _repere(t, f, plan):
    return plan_g(t, plan) if f == "g" else plan_d(t, plan)


def ogive(t, f, plan, a, z, larg, haut, fond=None, cadre=TAILLE, meneau=True, g=3, bord=1.6):
    """Baie en arc brisé ; a : milieu, z : bas. fond : None = vitrail, sinon une teinte."""
    w, zz = _repere(t, f, plan)
    r = larg / 2
    k = 1.0 if f == "g" else 0.76

    def dedans(e):
        q, h = r + e, haut - larg * 0.95
        droit = (np.abs(w - a) < q) & (zz >= z - e) & (zz < z + h)
        d = np.abs(w - a) + q * 0.9                                        # deux arcs de cercle qui se croisent
        haut_ = (zz >= z + h) & (np.hypot(d, zz - z - h) < q * 1.9)
        return droit | haut_
    poser(t, dedans(bord), np.array(cadre, float) * 1.08 * k)
    m = dedans(0)
    if fond is None:
        cases = np.array(VITRAIL, float)
        i = (_bruit(np.floor((w - a + 50) / 2.5), np.floor(zz / 3), g) * 3.99).astype(int) % 4
        i = np.where((np.floor(zz / 3) % 4) == 0, 2, np.where(i == 2, 0, i))
        c = cases[i] * (0.80 + 0.35 * (zz - z) / haut)[..., None]
        c = np.where(((zz % 3) < 0.7)[..., None], c * 0.6, c)
    else:
        c = np.broadcast_to(np.array(fond, float), t.c.shape).copy()
    poser(t, m, c * k, trait=False)
    if meneau and larg >= 7:
        poser(t, m & (np.abs(w - a) < 0.8), np.array(cadre, float) * 0.95 * k, trait=False)


def portail(t, f, plan, a, larg, haut, g=3, bois=(112, 70, 48), voussures=3, cadre=TAILLE):
    for i in range(voussures, 0, -1):
        ogive(t, f, plan, a, 0, larg + 4 * i, haut + 3 * i, [c * (0.72 + 0.12 * (i % 2)) for c in cadre], cadre, False, g, 1)
    ogive(t, f, plan, a, 0, larg, haut, bois, cadre, False, g, 1)
    w, zz = _repere(t, f, plan)
    m = (np.abs(w - a) < larg / 2 - 1) & (zz > 0) & (zz < haut - larg * 0.7)
    t.c[m & (np.floor(w - a) % 4 == 0)] *= 0.72
    t.c[m & (np.abs(w - a) < 0.8)] *= 0.45
    for h in (0.2, 0.5):
        t.c[m & (np.abs(zz - haut * h) < 1)] = (52, 48, 58)


def rosace(t, f, plan, a, z, r, g=5):
    w, zz = _repere(t, f, plan)
    d, an = np.hypot(w - a, zz - z), np.arctan2(zz - z, w - a)
    k = 1.0 if f == "g" else 0.76
    poser(t, d < r + 2.5, np.array(TAILLE, float) * 1.1 * k)
    i = (np.floor((an + np.pi) / (np.pi / 6)) % 2).astype(int)
    c = np.array(VITRAIL, float)[np.where(d < r * 0.35, 2, np.where(d > r * 0.72, 1 - i, i))]
    c = np.where((np.abs(((an + np.pi) % (np.pi / 6)) - np.pi / 12) * d < 0.7)[..., None], np.array(TAILLE, float) * 0.8, c)
    c = np.where((np.abs(d - r * 0.62) < 0.8)[..., None], np.array(TAILLE, float) * 0.85, c)
    poser(t, d < r, c * k, trait=False)


def creneaux(t, u0, u1, v0, v1, z, mat, h=6, pas=8, larg=5, cotes="gdGD"):
    """Merlons d'un chemin de ronde : arrière (G, D) puis devant (g, d)."""
    def merlon(a, b, c, d):
        t.boite(a, b, c, d, z, z + h, mat, uni([min(255, x * 1.15) for x in TAILLE]))
    e = 3
    if "G" in cotes:
        for u in np.arange(u0, u1 - larg + 0.1, pas):
            merlon(u, u + larg, v0, v0 + e)
    if "D" in cotes:
        for v in np.arange(v0, v1 - larg + 0.1, pas):
            merlon(u0, u0 + e, v, v + larg)
    if "d" in cotes:
        for v in np.arange(v0, v1 - larg + 0.1, pas):
            merlon(u1 - e, u1, v, v + larg)
    if "g" in cotes:
        for u in np.arange(u0, u1 - larg + 0.1, pas):
            merlon(u, u + larg, v1 - e, v1)


def cordon(t, u0, u1, v0, v1, z, h=2.5, teinte=(214, 198, 168)):
    """Moulure qui souligne un étage, sur les deux faces visibles."""
    t.gauche(v1 + 1, u0 - 1, u1 + 1, z, z + h, uni(teinte))
    t.droite(u1 + 1, v0, v1 + 1, z, z + h, uni(teinte))


def fleche(t, u0, u1, v0, v1, z, h, mat, deb=2):
    """Toit en pavillon (quatre pans) ou flèche."""
    uc, vc, d = (u0 + u1) / 2, (v0 + v1) / 2, (u1 - u0) / 2 + deb
    e = (v1 - v0) / 2 + deb
    pente_u(t, uc, d, v0 - deb, v1 + deb, z + h, h, mat, 0.76, lambda u, v, zz: np.abs(v - vc) <= (u - uc) * e / d + 0.5)
    pente_v(t, vc, e, u0 - deb, u1 + deb, z + h, h, mat, 1.04, lambda u, v, zz: np.abs(u - uc) <= (v - vc) * d / e + 0.5)


def pointe(t, u, v, z, h=9, boule=(206, 172, 96), croix=False):
    x, y = t.cx + u - v, t.cy + (u + v) / 2 - z
    poser(t, (np.abs(t.x - x) < 1) & (t.y <= y) & (t.y > y - h), np.array((70, 64, 74.)), False)
    if croix:
        poser(t, (np.abs(t.x - x) < 3.2) & (np.abs(t.y - y + h - 4) < 1), np.array(boule, float), False)
        poser(t, (np.abs(t.x - x) < 1) & (np.abs(t.y - y + h - 3) < 5), np.array(boule, float), False)
    else:
        poser(t, np.hypot(t.x - x, t.y - y + h * 0.3) < 2, np.array(boule, float), False)


def drapeau(t, u, v, z, h=24, teinte=(58, 84, 138), sens=1):
    x, y = t.cx + u - v, t.cy + (u + v) / 2 - z
    poser(t, (np.abs(t.x - x) < 1) & (t.y <= y) & (t.y > y - h), np.array((92, 66, 52.)))
    q = (t.x - x) * sens
    onde = 1.6 * np.sin(q * 0.42)
    m = (q >= 1) & (q < 20) & (t.y > y - h + 1 + onde) & (t.y < y - h + 12 + onde - np.where(q > 14, (q - 14) * 0.7, 0))
    c = np.array(teinte, float) * (1.0 + 0.20 * np.sin(q * 0.42 + 0.8))[..., None]
    poser(t, m, np.where((np.abs(t.y - (y - h + 6.5 + onde)) < 1.2)[..., None], np.array((214, 178, 96.)), c))


def toit_u(t, u0, u1, v0, v1, z, h, mat, pignon=None, deb=4, faite=(150, 96, 78)):
    """Toit à deux pans, faîte le long de u ; pignon visible à droite (u1)."""
    d = (v1 - v0) / 2
    vc = v0 + d
    if pignon:
        M.pignon_d(t, u1, v0, v1, z, h, pignon)
    pente_v(t, vc, d + deb, u0 - 2, u1 + deb - 1, z + h, h * (d + deb) / d, mat)
    # l'épaisseur du toit au-dessus du pignon
    w, zz = plan_d(t, u1 + deb - 1)
    ligne = z + h - np.abs(w - vc) * h / d
    poser(t, (np.abs(w - vc) < d + deb) & (zz < ligne + 1) & (zz > ligne - 3) & (w > vc - d - 1), np.array(faite, float) * 0.72)
    t.boite(u0 - 2, u1 + deb, vc - 1.5, vc + 1.5, z + h - 1, z + h + 1.5, uni(faite), uni([min(255, c * 1.2) for c in faite]))


def toit_v(t, u0, u1, v0, v1, z, h, mat, pignon=None, deb=4, faite=(150, 96, 78)):
    """Toit à deux pans, faîte le long de v ; pignon visible à gauche (v1)."""
    d = (u1 - u0) / 2
    uc = u0 + d
    if pignon:
        M.pignon_g(t, v1, u0, u1, z, h, pignon)
    pente_u(t, uc, d + deb, v0 - 2, v1 + deb - 1, z + h, h * (d + deb) / d, mat)
    w, zz = plan_g(t, v1 + deb - 1)
    ligne = z + h - np.abs(w - uc) * h / d
    poser(t, (np.abs(w - uc) < d + deb) & (zz < ligne + 1) & (zz > ligne - 3) & (w > uc - d - 1), np.array(faite, float))
    t.boite(uc - 1.5, uc + 1.5, v0 - 2, v1 + deb, z + h - 1, z + h + 1.5, uni(faite), uni([min(255, c * 1.2) for c in faite]))


def tour(t, u, v, r, z0, z1, mat, evase=0):
    """Tour ronde de rayon r (dans le plan du sol)."""
    X, Y = t.cx + u - v, t.cy + (u + v) / 2
    a = r * 1.35
    b = a / 2
    dx = t.x - X
    s = np.sqrt(np.clip(1 - (dx / a) ** 2, 0, 1))
    z = Y + b * s - t.y
    m = (np.abs(dx) < a) & (z >= z0) & (z < z1)
    ombre = np.interp(dx / a, (-1, -0.45, 0.15, 1), (0.86, 1.10, 0.96, 0.60))
    poser(t, m, mat(a * np.arcsin(np.clip(dx / a, -1, 1)) + 80, z) * ombre[..., None])
    return X, Y, a, b


def dessus_rond(t, u, v, r, z, c):
    X, Y = t.cx + u - v, t.cy + (u + v) / 2 - z
    a = r * 1.35
    poser(t, np.hypot((t.x - X) / a, (t.y - Y) / (a / 2)) < 1, c(t.x, t.y))


def cone(t, u, v, r, z, h, mat, deb=2.5):
    X, Y = t.cx + u - v, t.cy + (u + v) / 2 - z - h
    a = (r + deb) * 1.35
    b = a / 2
    dx, yy = t.x - X, t.y - Y
    q = yy ** 2 * h ** 2 - (h ** 2 - b ** 2) * (yy ** 2 + (b / a) ** 2 * dx ** 2)
    k = (yy * h - np.sqrt(np.clip(q, 0, None))) / (h ** 2 - b ** 2)
    m = (q >= 0) & (yy > 0) & (k >= 0) & (k <= 1)
    s = np.clip(dx / np.maximum(k * a, 0.5), -1, 1)
    ombre = np.interp(s, (-1, -0.45, 0.15, 1), (0.90, 1.16, 0.94, 0.56))
    poser(t, m, mat(np.arcsin(s) * a + 80, k * np.hypot(h, a)) * ombre[..., None])


def tour_crenelee(t, u, v, r, z, mat, toit=None, h=30, fentes=(0.5,)):
    X, Y, a, b = tour(t, u, v, r, 0, z, mat)
    tour(t, u, v, r + 2, z, z + 5, mat)
    dessus_rond(t, u, v, r + 2, z + 5, uni((176, 164, 150)))
    dessus_rond(t, u, v, r - 1.5, z + 5, uni((108, 98, 98)))
    for k, dx in enumerate((-0.8, -0.3, 0.25, 0.75)):                      # merlons de devant
        x = X + dx * a
        y = Y - z - 5 + b * np.sqrt(1 - dx * dx)
        poser(t, (np.abs(t.x - x) < 3) & (t.y <= y + 1) & (t.y > y - 6), np.array(TAILLE, float) * (1.05 - 0.13 * k))
    if toit:
        cone(t, u, v, r + 1, z + 9, h, toit)
        pointe(t, u, v, z + 9 + h, 8)
    for f in fentes:
        poser(t, (np.abs(t.x - X + a * 0.35) < 1.3) & (np.abs(t.y - (Y - z * f)) < 5), np.array(SOMBRE, float), False)
        poser(t, (np.abs(t.x - X - a * 0.45) < 1.2) & (np.abs(t.y - (Y - z * (f + 0.14))) < 5), np.array(SOMBRE, float), False)


def arbuste(t, u, v, r=6, z=0, fruit=None, g=1):
    x, y = t.cx + u - v, t.cy + (u + v) / 2 - z
    m = (np.hypot(t.x - x, (t.y - y + r * 0.7) * 1.1) + 2.4 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), g)) < r + 1
    lum = np.clip(((t.x - x) * -0.5 + (y - t.y)) / r, -0.4, 1.4)
    c = np.array((78, 102, 58.)) * (0.74 + 0.36 * lum + 0.24 * _bruit(t.x, t.y, g + 1))[..., None]
    if fruit:
        c = np.where((_bruit(np.floor(t.x / 2), np.floor(t.y / 2), g + 4) > 0.86)[..., None], np.array(fruit, float), c)
    poser(t, m, c)


def tonneau(t, u, v, h=15):
    M._tonneau(t, t.cx + u - v, t.cy + (u + v) / 2, h)


# ------------------------------------------------------------------ les bâtiments
def cathedrale():
    U, V = 88, 176
    t = Iso(300, 424, 190, 288)
    mur, ard = appareil(TAILLE, 11), couverture("ardoise", 17)
    plat = uni((184, 170, 146))
    t.boite(-6, U + 14, -6, V + 8, 0, 3, appareil((160, 148, 134), 5), dalles(3))
    # chevet, puis bas-côté de droite et la nef, plus haute
    n0, n1, HN, HB = 18, 70, 104, 44
    fond = 34                                                              # les tours de façade commencent ici
    t.boite(0, U, 0, V - fond, 3, HB, mur, plat)
    pente_u(t, n1, U - n1 + 3, 0, V - fond, HB + 16, 18, ard, 0.80)
    t.boite(n0, n1, 0, V - fond, HB + 14, HN, mur, plat)
    travees = [16 + i * 28 for i in range(5)]
    for v in travees:                                                      # hautes fenêtres et bas-côté
        ogive(t, "d", n1, v, HB + 20, 13, 34, g=int(v))
        ogive(t, "d", U, v, 12, 12, 26, g=int(v) + 3)
    toit_v(t, n0, n1, 0, V - fond, HN, 40, ard, deb=3, faite=(112, 114, 128))
    # flèche sur la croisée
    fleche(t, 38, 50, 56, 68, HN + 34, 52, uni((112, 116, 132), 5, 0.3), 1)
    pointe(t, 44, 62, HN + 86, 10, croix=True)
    # contreforts et arcs-boutants
    for v in [2] + [x + 14 for x in travees]:
        for k in range(16):                                                # l'arc : de la nef au contrefort
            a = k / 15
            u = n1 + a * (U + 6 - n1)
            z = HN - 6 - 40 * a ** 1.5
            t.droite(u + 1.5, v - 2, v + 2, z - 5, z, uni((190, 176, 150), 3, 0.08), False)
        t.boite(U, U + 10, v - 3, v + 3, 0, HB + 14, mur, plat)
        fleche(t, U + 2, U + 9, v - 3, v + 3, HB + 14, 14, uni((168, 156, 138)), 0)
    # façade : deux tours et le pignon à la rose
    HT = 142
    for u0, u1 in ((-2, 26), (62, 90)):
        if u0 > 0:                                                         # le milieu, devant la tour de gauche
            t.boite(26, 62, V - fond, V, 3, HN + 12, mur, plat)
            M.pignon_g(t, V, 26, 62, HN + 12, 26, mur)
            rosace(t, "g", V, 44, 86, 14)
            for a in (33, 44, 55):
                ogive(t, "g", V, a, 48, 7, 20, meneau=False, g=a)
        t.boite(u0, u1, V - fond - 2, V + 2, 3, HT, mur, plat)
        for z in (44, 74, 106):                                            # cordons
            cordon(t, u0, u1, V - fond - 2, V + 2, z)
        m = (u0 + u1) / 2
        ogive(t, "g", V + 2, m, 50, 9, 20, g=3)
        ogive(t, "g", V + 2, m, 80, 9, 22, g=4)
        for a in (-6, 6):
            ogive(t, "g", V + 2, m + a, 111, 7, 26, SOMBRE, meneau=False)
            ogive(t, "d", u1, V - 15 + a, 111, 7, 26, SOMBRE, meneau=False)
        ogive(t, "d", u1, V - 15, 80, 9, 22, g=6)
        creneaux(t, u0, u1, V - fond - 2, V + 2, HT, uni((200, 186, 158)), 5, 6, 3)
        fleche(t, u0 + 5, u1 - 5, V - fond + 4, V - 4, HT + 1, 34, ard, 0)
        pointe(t, m, V - 15, HT + 35, 10, croix=True)
        # contreforts d'angle
        for a in (u0, u1 - 4):
            t.boite(a, a + 4, V + 1, V + 5, 3, 100, mur, plat)
    portail(t, "g", V + 1, 44, 19, 44, 7)
    portail(t, "g", V + 3, 12, 13, 37, 8, voussures=2)
    portail(t, "g", V + 3, 76, 13, 37, 9, voussures=2)
    for k in range(3):
        t.boite(8, 80, V + 3, V + 14 - k * 4, k, k + 2, uni((170, 158, 142)), uni((192, 180, 160)))
    return t


def chateau_fort():
    U = V = 124
    t = Iso(330, 330, 165, 196)
    mur, plat = pierres((158, 150, 142), 13), dalles(9, (150, 138, 126))
    ard = couverture("ardoise", 23)
    t.dessus(-12, U + 12, -12, V + 12, 0, herbe(5))
    t.gauche(V + 12, -12, U + 12, -8, 0, terre(4, (128, 104, 80)))
    t.droite(U + 12, -12, V + 12, -8, 0, terre(4, (128, 104, 80)))
    H = 44
    tour_crenelee(t, 0, 0, 13, 62, mur, ard, 34)
    t.boite(0, U, -4, 4, 0, H, mur, plat)
    t.boite(-4, 4, 0, V, 0, H, mur, plat)
    creneaux(t, 10, U, -4, 4, H, mur, 6, 9, 5, "G")
    creneaux(t, -4, 4, 10, V, H, mur, 6, 9, 5, "D")
    t.dessus(4, U, 4, V, 0, terre(8))
    # logis au toit de tuiles contre le mur du fond
    t.boite(70, 112, 6, 34, 0, 34, pierres((176, 164, 148), 31), plat)
    for a in (80, 96):
        M.fenetre(t, "g", 34, a, 14, 8, 12)
    toit_u(t, 70, 112, 6, 34, 34, 24, couverture("tuile", 5), pierres((176, 164, 148), 31))
    # le donjon carré
    a, b, HD = 26, 76, 128
    don = pierres((176, 166, 150), 37)
    t.boite(a - 3, b + 3, a - 3, b + 3, 0, 8, don, plat)
    t.boite(a, b, a, b, 0, HD, don, plat)
    for u in (a, b - 7):
        t.boite(u, u + 7, b, b + 3, 0, HD - 4, don, uni((190, 178, 160)))
    for v in (a, b - 7):
        t.boite(b, b + 3, v, v + 7, 0, HD - 4, don, uni((190, 178, 160)))
    for z in (52, 88):
        ogive(t, "g", b, 51, z, 9, 18, SOMBRE)
        ogive(t, "d", b, 51, z, 9, 18, SOMBRE)
    portail(t, "g", b, 51, 12, 24, voussures=1)
    t.boite(a - 3, b + 4, a - 3, b + 4, HD, HD + 5, don, plat)             # hourd de pierre
    creneaux(t, a - 3, b + 4, a - 3, b + 4, HD + 5, don, 8, 9.5, 6)
    # tourelle d'escalier et bannière
    tour_crenelee(t, a + 8, a + 8, 8, HD + 24, don, None, fentes=())
    drapeau(t, a + 8, a + 8, HD + 28, 34)
    # courtines de devant et tours
    tour_crenelee(t, U, 0, 13, 58, mur, ard, 34)
    tour_crenelee(t, 0, V, 13, 58, mur, ard, 34)
    t.boite(U - 4, U + 4, 10, V - 8, 0, H, mur, plat)
    creneaux(t, U - 4, U + 4, 10, V - 8, H, mur, 6, 9, 5, "dD")
    t.boite(10, U - 8, V - 4, V + 4, 0, H, mur, plat)
    creneaux(t, 10, U - 8, V - 4, V + 4, H, mur, 6, 9, 5, "gG")
    for v in (36, 62, 88):
        t.droite(U + 4, v, v + 2, 18, 29, uni(SOMBRE))
    # châtelet d'entrée : deux tourelles, la herse et le pont
    tour_crenelee(t, 42, V + 4, 8, 52, mur, None)
    tour_crenelee(t, 78, V + 4, 8, 52, mur, None)
    t.boite(46, 74, V - 2, V + 9, 26, 52, mur, plat)
    creneaux(t, 46, 74, V - 2, V + 9, 52, mur, 6, 8, 5, "g")
    portail(t, "g", V + 9, 60, 20, 38, voussures=1, bois=(58, 46, 48))
    w, zz = plan_g(t, V + 9)
    t.c[(np.abs(w - 60) < 8) & (zz > 10) & (zz < 24) & ((np.floor(w) % 4 == 0) | (np.floor(zz) % 5 == 0))] = (104, 98, 104)
    t.boite(51, 69, V + 9, V + 21, -3, 1, B.planches((112, 80, 56)), B.planches((150, 108, 74), 5, 4))
    tour_crenelee(t, U, V, 13, 58, mur, ard, 34)
    return t


def monastere():
    U, V = 128, 124
    t = Iso(290, 268, 148, 136)
    mur, tui = pierres((184, 172, 150), 19), couverture("tuile", 29)
    plat = uni((180, 168, 148))
    t.boite(-4, U + 4, -4, V + 4, 0, 2, appareil((150, 140, 128), 5), herbe(7))
    # le clocher, derrière la nef
    t.boite(14, 42, 0, 28, 0, 88, mur, plat)
    for a in (-6, 6):
        ogive(t, "g", 28, 28 + a, 66, 7, 17, SOMBRE, meneau=False)
        ogive(t, "d", 42, 14 + a, 66, 7, 17, SOMBRE, meneau=False)
    fleche(t, 14, 42, 0, 28, 88, 30, tui, 3)
    pointe(t, 28, 14, 118, 11, croix=True)
    # l'église, faîte le long de u
    t.boite(8, U, 4, 40, 2, 46, mur, plat)
    for a in (58, 76, 94, 112):
        ogive(t, "g", 40, a, 27, 7, 14, meneau=False, g=a)
    toit_u(t, 8, U, 4, 40, 46, 28, tui, mur)
    portail(t, "d", U, 22, 15, 38, voussures=2)
    rosace(t, "d", U, 22, 46, 7)
    # l'aile des moines, le long de v
    t.boite(0, 32, 40, V, 2, 38, mur, plat)
    for a in (56, 74, 92, 110):
        M.fenetre(t, "d", 32, a - 4, 24, 7, 10)
    M.fenetre(t, "g", V, 6, 20, 8, 12)
    M.fenetre(t, "g", V, 19, 20, 8, 12)
    toit_v(t, 0, 32, 40, V, 38, 24, tui, mur)
    # le cloître : dallage, colonnettes et appentis contre les deux murs
    t.dessus(32, U, 40, V, 2, herbe(9, (124, 142, 80)))
    t.dessus(32, U, 40, 52, 2, dalles(4))
    t.dessus(32, 44, 40, V, 2, dalles(4))
    for u in range(46, U, 10):
        t.boite(u, u + 2.5, 50, 52.5, 2, 15, uni((206, 194, 170)), plat)
    pente_v(t, 40, 14, 32, U + 1, 24, 9, tui, 1.0)
    for v in range(54, V, 10):
        t.boite(42, 44.5, v, v + 2.5, 2, 15, uni((206, 194, 170)), plat)
    pente_u(t, 32, 14, 52, V + 1, 24, 9, tui, 0.82)
    # quatre carrés de simples autour du puits
    for i, (u, v) in enumerate(((54, 62), (90, 62), (54, 95), (90, 95))):
        t.boite(u, u + 26, v, v + 20, 2, 5, B.planches((120, 86, 60)), terre(3 + i, (112, 84, 64)))
        for k in range(8):
            arbuste(t, u + 4 + k % 4 * 6, v + 6 + k // 4 * 9, 3.6, 5, ((150, 120, 170), (222, 196, 110), (196, 90, 84), None)[i], 7 * i + k)
    tour(t, 85, 88, 7, 2, 10, appareil(TAILLE, 3, 4, 6))
    dessus_rond(t, 85, 88, 7, 10, uni((196, 184, 162)))
    dessus_rond(t, 85, 88, 5, 10, uni((62, 82, 104)))
    # petit mur de clôture
    t.boite(U, U + 4, 40, V + 4, 0, 11, mur, plat)
    t.boite(44, 74, V, V + 4, 0, 11, mur, plat)
    t.boite(94, U + 4, V, V + 4, 0, 11, mur, plat)
    for u in (72, 92):
        t.boite(u, u + 5, V - 1, V + 5, 0, 17, mur, uni((200, 188, 164)))
    return t


def hotel_de_ville():
    U, V = 112, 62
    t = Iso(230, 300, 92, 200)
    mur, ard = appareil((204, 186, 156), 41), couverture("ardoise", 43)
    plat = uni((190, 176, 154))
    t.boite(-5, U + 5, -5, V + 10, 0, 3, appareil((150, 140, 128), 5), dalles(3))
    t.boite(0, U, 0, V, 3, 62, mur, plat)
    for a in (14, 31, 81, 98):                                             # les arcades du marché
        ogive(t, "g", V, a, 3, 12, 24, (58, 48, 52), meneau=False)
        ogive(t, "g", V, a, 37, 8, 18, g=a)
    for a in (16, 46):
        ogive(t, "d", U, a, 8, 9, 20, SOMBRE)
        ogive(t, "d", U, a, 37, 8, 18, g=a)
    cordon(t, 0, U, 0, V, 31)
    toit_u(t, 0, U, 0, V, 62, 38, ard, mur, faite=(112, 114, 128))
    for a in (16, 88):                                                     # lucarnes
        vf = V - 9
        t.gauche(vf, a, a + 12, 68, 82, mur)
        ogive(t, "g", vf, a + 6, 70, 6, 11, SOMBRE, meneau=False)
        M.pignon_g(t, vf, a - 1, a + 13, 82, 11, mur)
    # le beffroi, au milieu de la façade
    a, b, HB = 41, 71, 128
    t.boite(a, b, V - 22, V + 8, 0, HB, mur, plat)
    for z in (33, 64, 96):
        cordon(t, a, b, V - 22, V + 8, z)
    portail(t, "g", V + 8, 56, 15, 38, voussures=2)
    ogive(t, "g", V + 8, 56, 49, 9, 17)
    ogive(t, "g", V + 8, 56, 70, 8, 20, SOMBRE)
    ogive(t, "d", b, V - 7, 70, 8, 20, SOMBRE)
    for k in (-7, 7):
        ogive(t, "g", V + 8, 56 + k, 102, 8, 20, SOMBRE, meneau=False)
        ogive(t, "d", b, V - 7 + k, 102, 8, 20, SOMBRE, meneau=False)
    for k in (-7, 7):                                                      # la cloche, dans l'ombre des baies
        w, zz = plan_g(t, V + 8)
        t.c[(np.hypot((w - 56 - k) / 2.6, (zz - 109) / 4) < 1)] = (198, 150, 78)
    creneaux(t, a - 2, b + 2, V - 24, V + 10, HB, mur, 6, 7.5, 4)
    fleche(t, a + 4, b - 4, V - 18, V + 4, HB + 1, 44, ard, 0)
    pointe(t, 56, V - 7, HB + 45, 12)
    drapeau(t, 56, V - 7, HB + 44, 22, (150, 52, 58))
    return t


def universite():
    U, V = 122, 112
    t = Iso(280, 262, 142, 134)
    mur, tui = appareil((198, 176, 146), 51), couverture("brune", 53)
    plat = uni((186, 170, 146))
    t.boite(-4, U + 4, -4, V + 4, 0, 2, appareil((150, 140, 128), 5), dalles(13))
    # grande salle au fond, baies hautes et contreforts
    t.boite(0, U, 0, 42, 2, 62, mur, plat)
    for a in (46, 64, 82, 100):
        ogive(t, "g", 42, a, 24, 10, 32, g=a)
    ogive(t, "d", U, 21, 20, 15, 38, g=71)
    toit_u(t, 0, U, 0, 42, 62, 32, tui, mur, faite=(140, 94, 78))
    for a in (55, 73, 91, 111):
        t.boite(a - 2, a + 2, 42, 47, 2, 48, mur, uni((206, 190, 162)))
    # l'aile des chambres, à galerie
    t.boite(0, 38, 42, V, 2, 50, mur, plat)
    for a in (58, 76, 94):
        ogive(t, "d", 38, a, 2, 12, 22, (62, 52, 56), meneau=False)
        M.fenetre(t, "d", 38, a - 5, 31, 9, 13)
    portail(t, "g", V, 19, 14, 38, voussures=1)
    toit_v(t, 0, 38, 42, V, 50, 28, tui, mur, faite=(140, 94, 78))
    ogive(t, "g", V, 19, 47, 9, 18, g=19)
    # tourelle d'escalier dans l'angle
    tour(t, 42, 47, 9, 2, 78, mur)
    for z in (28, 52, 66):
        x, y = t.cx - 5 - 3, t.cy + 44.5 - z
        poser(t, (np.abs(t.x - x) < 1.6) & (np.abs(t.y - y) < 4.5), np.array(SOMBRE, float), False)
    cone(t, 42, 47, 9, 78, 34, couverture("ardoise", 7))
    pointe(t, 42, 47, 112, 8)
    # la leçon dans la cour : une chaire et ses bancs
    t.boite(66, 78, 58, 66, 2, 9, B.planches((112, 76, 52)), B.planches((150, 106, 72), 5))
    t.boite(68, 76, 64, 67, 9, 19, B.planches((128, 88, 58)), B.planches((170, 126, 88), 5))
    t.dessus(68, 76, 63, 68, 20, uni((232, 220, 190)))
    for v in (78, 88, 98):
        t.boite(58, 88, v, v + 4, 2, 7, B.planches((118, 82, 56)), B.planches((164, 120, 82), 5))
    # muret et porche ouvert
    t.boite(U, U + 4, 47, V + 4, 0, 13, mur, plat)
    t.boite(38, 60, V, V + 4, 0, 13, mur, plat)
    t.boite(86, U + 4, V, V + 4, 0, 13, mur, plat)
    for u in (58, 84):
        t.boite(u, u + 6, V - 1, V + 5, 0, 24, mur, plat)
        fleche(t, u, u + 6, V - 1, V + 5, 24, 9, uni((206, 190, 162)), 1)
    return t


def halle():
    U, V = 126, 78
    t = Iso(250, 190, 104, 84)
    tui = couverture("tuile", 61)
    t.boite(-4, U + 4, -4, V + 4, 0, 3, appareil((160, 150, 136), 5), dalles(17))
    H = 32
    poteau = B.planches((112, 78, 56), 7, 3)
    etals = (((206, 172, 108), (150, 70, 62), (120, 134, 82)), ((62, 84, 140), (176, 72, 66), (214, 190, 140)), ((196, 150, 84), (168, 104, 74), (226, 212, 182)))
    for v in (2, 38):
        for u in range(2, U, 24):
            t.boite(u, u + 5, v, v + 5, 3, H, poteau, poteau)
    for i in range(4):                                                     # les étals sous la charpente
        u, v = 12 + i * 29, 50
        t.boite(u, u + 21, v, v + 11, 3, 14, B.planches((124, 88, 60), 5 + i), B.planches((166, 122, 84), 6 + i))
        for k in range(6):
            c = etals[i % 3][k % 3]
            t.boite(u + 1 + k % 3 * 7, u + 6 + k % 3 * 7, v + 1 + k // 3 * 5, v + 5 + k // 3 * 5, 14, 17 + (k * 5 % 3), uni(c, k), uni([min(255, x * 1.2) for x in c], k))
    for v in (V - 7,):
        for u in list(range(2, U - 4, 24)) + [U - 7]:
            t.boite(u, u + 5, v, v + 5, 3, H, poteau, poteau)
            for s in (-1, 1):                                              # les liens de la charpente
                for k in range(8):
                    t.gauche(v + 4, u + 2.5 + s * k - 1, u + 2.5 + s * k + 1.5, H - 9 + k, H - 6 + k, uni((130, 92, 64)), False)
    for v in (38, 20, 2):
        t.boite(U - 7, U - 2, v, v + 5, 3, H, poteau, poteau)
    t.gauche(V - 2, 0, U, H - 3, H + 2, B.planches((128, 90, 62), 9, 5))
    t.droite(U - 1, 0, V - 2, H - 3, H + 2, B.planches((128, 90, 62), 9, 5))
    # grand toit à croupes
    d, h, vc = V / 2 + 7, 50, V / 2 - 1
    zt = H + 44
    pente_u(t, U - 26, 33, -8, V + 8, zt, h, tui, 0.80, lambda u, v, z: np.abs(v - vc) <= (u - U + 26) * d / 33 + 0.5)
    pente_v(t, vc, d, -8, U + 8, zt, h, tui, 1.04,
            lambda u, v, z: (u <= U - 26 + (v - vc) * 33 / d + 0.5) & (u >= 24 - (v - vc) * 33 / d - 0.5))
    t.boite(24, U - 25, vc - 1.5, vc + 1.5, zt - 1, zt + 1.5, uni((150, 96, 78)), uni((186, 122, 98)))
    # lanternon et sa cloche
    um = U / 2
    t.boite(um - 7, um + 7, vc - 7, vc + 7, zt - 7, zt + 10, B.planches((128, 90, 62), 9), uni((120, 84, 60)))
    ogive(t, "g", vc + 7, um, zt - 3, 7, 11, SOMBRE, (150, 108, 74), False)
    ogive(t, "d", um + 7, vc, zt - 3, 7, 11, SOMBRE, (150, 108, 74), False)
    fleche(t, um - 7, um + 7, vc - 7, vc + 7, zt + 10, 16, couverture("ardoise", 5), 2)
    pointe(t, um, vc, zt + 26, 7)
    # paniers et tonneaux au bord
    tonneau(t, U - 4, V + 1, 15)
    tonneau(t, U - 14, V + 3, 13)
    return t


def hotel_dieu():
    U, V = 132, 106
    t = Iso(280, 240, 138, 122)
    mur, ver = pierres((196, 184, 164), 71), tuiles_vernissees()
    plat = uni((190, 176, 156))
    chene = B.planches((124, 86, 60), 5)
    t.boite(-4, U + 4, -4, V + 4, 0, 2, appareil((150, 140, 128), 5), dalles(19))
    # la grande salle des malades
    t.boite(0, U, 0, 42, 2, 40, mur, plat)
    for a in (60, 82, 104):
        M.fenetre(t, "g", 42, a, 14, 9, 14)
    portail(t, "d", U, 21, 15, 38, voussures=1)
    rosace(t, "d", U, 21, 44, 6)
    toit_u(t, 0, U, 0, 42, 40, 42, ver, mur, faite=(196, 154, 84))
    fleche(t, 100, 108, 17, 25, 78, 34, couverture("ardoise", 7), 0)
    pointe(t, 104, 21, 112, 10, croix=True)
    # l'aile sur galerie de bois
    t.boite(0, 36, 42, V, 2, 40, mur, plat)
    M.fenetre(t, "g", V, 13, 22, 10, 14)
    toit_v(t, 0, 36, 42, V, 40, 36, ver, mur, faite=(196, 154, 84))
    for v in (58, 82):                                                     # lucarnes à pignon de bois
        uf, z = 32, 44
        t.droite(uf, v, v + 14, z, z + 14, chene)
        M.fenetre(t, "d", uf, v + 3, z + 2, 8, 9)
        M.pignon_d(t, uf, v - 1, v + 15, z + 14, 14, chene)
        pente_v(t, v + 7, 10, 20, uf + 3, z + 29, 18, couverture("ardoise", 9), 1.04, lambda u, vv, zz: zz > 76 - np.abs(u - 18) * 2.0)
        pointe(t, uf + 2, v + 7, z + 28, 6)
    for v in range(44, V - 2, 12):
        t.boite(43, 45.5, v, v + 2.5, 2, 22, uni((132, 94, 66)), plat)
    pente_u(t, 36, 12, 42, V + 1, 30, 9, ver, 0.82)
    # la cour : le puits de fer forgé, un carré de plantes, du linge
    tour(t, 78, 70, 8, 2, 11, appareil(TAILLE, 3, 4, 6))
    dessus_rond(t, 78, 70, 8, 11, uni((200, 188, 166)))
    dessus_rond(t, 78, 70, 5.8, 11, uni((62, 82, 104)))
    x, y = t.cx + 8, t.cy + 74 - 11
    for s in (-1, 1):
        q = (y - t.y) / 26
        poser(t, (np.abs((t.x - x) * s - 9 * np.sqrt(np.clip(1 - q ** 2, 0, 1))) < 1.1) & (q >= 0) & (q < 1), np.array((64, 58, 68.)), False)
    t.boite(96, 124, 54, 72, 2, 5, B.planches((120, 86, 60)), terre(3, (112, 84, 64)))
    for k in range(8):
        arbuste(t, 101 + k % 4 * 6, 59 + k // 4 * 8, 3.6, 5, ((150, 120, 170), (222, 196, 110))[k % 2], 31 + k)
    for u in (62, 96):
        t.boite(u, u + 2, 92, 94, 2, 24, uni((112, 78, 56)), plat)
    for i, u in enumerate((66, 76, 86)):
        t.gauche(93, u, u + 8, 9, 22, uni((228, 220, 204), 3 + i, 0.06))
    t.boite(U, U + 4, 42, V + 4, 0, 12, mur, plat)
    t.boite(100, U + 4, V, V + 4, 0, 12, mur, plat)
    t.boite(36, 64, V, V + 4, 0, 12, mur, plat)
    return t


def draperie(n=0):
    """L'atelier du drapier : le métier à pédales sous l'auvent, les pièces de drap qui sèchent sur les rames."""
    choix = ((150, 58, 60), (58, 84, 140), (196, 154, 84), (86, 118, 82))
    t = Iso(210, 210, 104, 130)
    U, V, H = 74, 52, 40
    mur = M.torchis(M.CHAUX if n == 0 else M.OCRE, 4)
    t.boite(-2, U + 24, -2, V + 26, 0, 2, uni((150, 134, 116)), terre(6))
    t.boite(0, U, 0, V, 2, H, pierres((158, 148, 138), 6), uni((160, 140, 120)))
    t.gauche(V, 0, U, 16, H, M.pans(mur, CHENE, M.ossature(U, H - 16, "croix", trous=[(8, 52)])))
    t.droite(U, 0, V, 16, H, M.pans(mur, CHENE, M.ossature(V, H - 16, "decharge")))
    t.gauche(V, 8, 50, 4, 34, uni((48, 40, 46)))                           # l'atelier ouvert sur la rue
    M.porte(t, V, 62, 15, 32, arc=False, pierre=CHENE)
    toit_u(t, 0, U, 0, V, H, 36, couverture("tuile" if n == 0 else "bardeau", 9), M.pans(mur, CHENE, [(V / 2, 0, V / 2, 36, 3), (0, 1.5, V, 1.5, 3.6)]))
    M.cheminee(t, 50, 8, H + 36, 2, lambda u, v: H + 36 - np.abs(v - V / 2) * 36 / (V / 2))
    # le métier à tisser horizontal
    bois = B.planches((138, 98, 66), 5, 3)
    for u in (13, 42):
        t.boite(u, u + 3, V - 6, V + 9, 2, 28, bois, bois)
    t.boite(13, 45, V - 6, V - 3, 24, 28, bois, bois)
    t.dessus(16, 42, V - 3, V + 7, 17, B.rayures(choix[n], [min(255, c * 1.25) for c in choix[n]], 3))
    t.boite(13, 45, V + 6, V + 9, 13, 18, uni(choix[n]), uni([min(255, c * 1.15) for c in choix[n]]))
    t.boite(13, 45, V + 1, V + 3, 24, 28, bois, bois)
    t.boite(22, 38, V + 14, V + 18, 2, 10, bois, bois)                      # le banc
    # les rames, à droite, où le drap foulé sèche tendu
    for i, u in enumerate((U + 8, U + 18)):
        c = choix[(n + 1 + i) % 4]
        for v in (2, V + 8):
            t.boite(u, u + 2, v, v + 2, 2, 28, bois, bois)
        t.boite(u, u + 2, 2, V + 10, 26, 28, bois, bois)
        w, zz = plan_d(t, u + 2)
        m = (w > 6) & (w < V + 6) & (zz > 8 + 1.2 * np.sin(w * 0.3)) & (zz < 26)
        poser(t, m, np.array(c, float) * (0.98 + 0.12 * np.sin(w * 0.45))[..., None])
    # le cuvier de teinture
    tour(t, 6, V + 16, 7, 2, 12, B.planches((126, 88, 60), 5, 3))
    dessus_rond(t, 6, V + 16, 7, 12, uni((150, 110, 76)))
    dessus_rond(t, 6, V + 16, 5.4, 12, uni(choix[n]))
    return t


def nitriere():
    """Un appentis sur des couches de terre, de fumier et de cendre ; la cuve et son chaudron."""
    t = Iso(160, 126, 74, 62)
    U, V = 74, 44
    t.boite(-2, U + 4, -2, V + 16, 0, 2, uni((140, 122, 104)), terre(6, (156, 130, 100)))
    bois = B.planches((124, 90, 64), 5, 3)
    for u in (2, U - 5):
        t.boite(u, u + 3, 2, 5, 2, 38, bois, bois)
    for i in range(2):                                                     # deux couches, fleuries de sel blanc
        u = 8 + i * 32

        def tas(a, z, g=i):
            c = np.array((120, 92, 68.)) * (0.8 + 0.4 * _bruit(np.floor(a / 2), np.floor(z / 3), g + 3))[..., None]
            c = np.where(((z % 6) < 1.5)[..., None], np.array((166, 146, 108.)), c)
            return np.where((_bruit(a, z, g + 9) > 0.82)[..., None], np.array((228, 224, 214.)), c)
        t.boite(u, u + 27, 6, V - 6, 2, 17, tas, tas)
    for u in (2, U / 2 - 1, U - 5):
        t.boite(u, u + 3, V - 4, V - 1, 2, 28, bois, bois)
    pente_v(t, 0, V + 5, -4, U + 5, 44, 18, couverture("chaume", 9), 1.0)
    w, zz = plan_d(t, U + 5)
    poser(t, (w > 0) & (w < V + 5) & (np.abs(zz - (42 - w * 18 / (V + 5))) < 2), np.array((140, 108, 70.)))
    # le chaudron sur son foyer éteint et un seau de cristaux
    tour(t, 26, V + 10, 8, 2, 7, pierres((140, 130, 124), 3))
    dessus_rond(t, 26, V + 10, 8, 7, uni((70, 60, 60)))
    tour(t, 26, V + 10, 7, 7, 17, uni((74, 70, 80)))
    dessus_rond(t, 26, V + 10, 7, 17, uni((104, 98, 108)))
    dessus_rond(t, 26, V + 10, 5.4, 17, uni((206, 206, 200), 5, 0.3))
    tour(t, 48, V + 10, 5, 2, 11, B.planches((142, 100, 68), 5, 3))
    dessus_rond(t, 48, V + 10, 5, 11, uni((232, 228, 218), 5, 0.2))
    return t


def bombarde():
    """Tube de fer cerclé, couché sur son affût de chêne ; les boulets de pierre à côté."""
    t = Iso(124, 84, 66, 34)
    bois = B.planches((126, 90, 62), 5, 4)
    t.dessus(-2, 58, -6, 40, 0, terre(5, (158, 134, 104)))
    t.boite(4, 20, 2, 38, 0, 6, bois, bois)
    t.boite(1, 23, 30, 34, 0, 8, bois, bois)
    t.boite(1, 23, 6, 10, 0, 8, bois, bois)
    # le tube, le long de v, bouche vers nous
    x0, y0 = t.cx + 12 - 4, t.cy + 8 - 13
    x1, y1 = t.cx + 12 - 42, t.cy + 27 - 15
    L = np.hypot(x1 - x0, y1 - y0)
    dx, dy = (x1 - x0) / L, (y1 - y0) / L
    a = (t.x - x0) * dx + (t.y - y0) * dy
    b = -(t.x - x0) * dy + (t.y - y0) * dx
    r = np.where(a < L * 0.36, 6.2, 9.0) + np.where((np.floor(a) % 8) < 2, 1.0, 0)
    m = (a >= -1) & (a < L) & (np.abs(b) < r)
    lum = np.interp(-b * np.sign(dx) / r, (-1, -0.4, 0.3, 1), (0.62, 0.86, 1.22, 0.90))
    c = np.array((104, 100, 112.)) * (lum * (0.92 + 0.16 * _bruit(np.floor(a / 2), np.floor(b), 5)))[..., None]
    poser(t, m, np.where(((np.floor(a) % 8) < 2)[..., None], c * 1.18, c))
    bouche = np.hypot((t.x - x1) / 7.0, (t.y - y1) / 9.6)
    poser(t, bouche < 1, np.array((128, 122, 132.)))
    poser(t, bouche < 0.68, np.array((38, 32, 40.)))
    t.boite(6, 18, 0, 4, 0, 20, bois, bois)                                 # le heurtoir qui retient le recul
    for i, (u, v, z) in enumerate(((40, 20, 0), (50, 20, 0), (45, 29, 0), (45, 23, 8))):
        x, y = t.cx + u - v, t.cy + (u + v) / 2 - z - 5
        q = np.hypot(t.x - x, t.y - y)
        poser(t, q < 5.6, np.array((170, 160, 150.)) * (1.12 - 0.09 * ((t.x - x) + (t.y - y)) / 2)[..., None])
    return t


DESSINS = {
    "monastere": monastere, "chateau_fort": chateau_fort, "hotel_de_ville": hotel_de_ville, "universite": universite,
    "cathedrale": cathedrale, "halle": halle, "hotel_dieu": hotel_dieu, "draperie": draperie, "draperie_2": lambda: draperie(1),
    "nitriere": nitriere, "bombarde": bombarde,
}


# ------------------------------------------------------------------ les objets posés sur la peau
def _objet(t):
    im = t.image()
    return im.crop(im.getbbox())


def manuscrit():
    """Codex ouvert : une lettrine peinte, des lignes d'encre, une marge ornée."""
    t = Iso(72, 52, 0, 0)
    B._vol(t, B._polygone(t, [(3, 18), (34, 27), (69, 14), (66, 40), (36, 51), (6, 43)]), (118, 66, 48), 2, 0.6)
    for pts, k in (([(6, 14), (22, 13), (35, 22), (35, 46), (22, 38), (8, 39)], 1.0), ([(35, 22), (47, 11), (65, 10), (64, 35), (48, 37), (35, 46)], 0.94)):
        m = B._polygone(t, pts)
        poser(t, m, np.array((234, 218, 178.)) * (k * (0.95 + 0.08 * _bruit(t.x, t.y, 4)))[..., None])
    page = t.op & (t.c.sum(-1) > 480)
    for i in range(6):                                                     # les lignes suivent la page
        g = np.abs(t.y - (19 + i * 3.6 + np.abs(t.x - 14) * 0.26)) < 0.7
        t.c[page & g & (t.x > (20 if i < 3 else 11)) & (t.x < 31) & (_bruit(t.x, t.y * 0 + i, 9) > 0.2)] = (84, 60, 56)
        g = np.abs(t.y - (22 + i * 3.6 - np.abs(t.x - 40) * 0.30)) < 0.7
        t.c[page & g & (t.x > 40) & (t.x < 58) & (_bruit(t.x, t.y * 0 + i, 8) > 0.2)] = (84, 60, 56)
    t.c[page & (np.abs(t.x - 14) < 4.5) & (np.abs(t.y - 21) < 4.8)] = (58, 84, 140)
    t.c[page & (np.abs(np.hypot(t.x - 14, t.y - 21) - 2.6) < 1)] = (222, 178, 92)
    t.c[page & (np.abs(t.x - 61) < 1.4) & (np.floor(t.y) % 5 < 3)] = (160, 56, 58)
    t.c[page & (np.abs(t.x - 61) < 1.4) & (np.floor(t.y) % 5 >= 3)] = (92, 120, 78)
    return _objet(t)


def drap():
    """Pièces de drap foulé, pliées : écarlate, bleu de pastel, et leur sceau de plomb."""
    t = Iso(64, 52, 34, 26)
    for i, c in enumerate(((58, 84, 140), (196, 154, 84), (154, 54, 58))):
        z = i * 7
        d = i * 1.5

        def pli(u, zz, c=c):
            return np.array(c, float) * np.where((zz % 3.5) < 1, 0.72, 1.04)[..., None]
        t.boite(d, 28 - d, d, 22 - d, z, z + 7, pli, uni([min(255, x * 1.16) for x in c], 4 + i, 0.10))
    a = plan_g(t, 19)
    poser(t, np.hypot(a[0] - 14, a[1] - 13) < 3.2, np.array((176, 176, 186.)))
    return _objet(t)


def vitrail():
    """Un panneau de verre coloré serti au plomb."""
    t = Iso(48, 60, 0, 0)
    m = ((np.abs(t.x - 24) < 19) & (t.y > 24) & (t.y < 56)) | ((np.hypot(np.abs(t.x - 24) + 17, t.y - 25) < 36) & (t.y <= 25))
    poser(t, m, np.array((62, 58, 70.)))
    dedans = nd.binary_erosion(m, iterations=3)
    d, an = np.hypot(t.x - 24, t.y - 33), np.arctan2(t.y - 33, t.x - 24)
    part = np.floor((an + np.pi) / (np.pi / 4)).astype(int) % 8
    c = np.array(VITRAIL, float) * 1.18
    i = np.where(d < 5, 2, np.where(d < 13, part % 2, np.where((np.floor(t.x / 7) + np.floor(t.y / 7)) % 2 == 0, 0, 3)))
    col = c[i] * np.where(t.x + t.y < 50, 1.22, 0.96)[..., None]
    plomb = (np.abs(d - 5) < 0.8) | (np.abs(d - 13) < 0.9) | ((d < 13) & (d > 5) & (np.abs(((an + np.pi) % (np.pi / 4)) - np.pi / 8) * d > np.pi / 8 * d - 0.7)) \
        | ((d > 13) & (((t.x % 7) < 1) | ((t.y % 7) < 1)))
    poser(t, dedans, np.where(plomb[..., None], np.array((48, 44, 56.)), col))
    return _objet(t)


def _tas(teinte, clair, g, cristaux):
    """Un petit tas de poudre ou de cristaux."""
    t = Iso(60, 42, 0, 0)
    haut = 34 * np.exp(-((t.x - 29) / 15) ** 2) + 2.5 * _bruit(np.floor(t.x / 3), t.y * 0, g)
    m = (t.y > 38 - haut) & (np.hypot((t.x - 29) / 28, (t.y - 32) / 8.5) < 1) | ((t.y > 38 - haut) & (t.y < 33) & (np.abs(t.x - 29) < 26))
    B._vol(t, m, teinte, g, 0.7)
    t.c[m] *= (np.interp(t.x - 29, (-22, -6, 20), (1.08, 1.12, 0.74)) * (0.88 + 0.26 * _bruit(t.x, t.y, g + 2)))[m][:, None]
    rng = np.random.default_rng(g)
    for _ in range(cristaux):
        x, y = rng.uniform(8, 50), rng.uniform(10, 37)
        r = rng.uniform(1.8, 4.0)
        q = np.abs(t.x - x) + np.abs(t.y - y) * 0.8 < r
        if m[int(y), int(x)]:
            poser(t, q & (t.x + t.y * 0.3 < x + y * 0.3), np.array(clair, float))
            poser(t, q & (t.x + t.y * 0.3 >= x + y * 0.3), np.array(clair, float) * 0.78)
    return t


def poudre():
    """Un barillet défoncé d'où coulent des grains noirs."""
    t = Iso(60, 48, 0, 0)
    M._tonneau(t, 18, 42, 24)
    B._vol(t, (np.abs(t.x - 18) < 10.5) & (t.y > 16) & (t.y < 43 + 3 * np.sqrt(np.clip(1 - ((t.x - 18) / 10.5) ** 2, 0, 1))), (142, 98, 66), 5, 0.6)
    corps = t.op.copy()
    t.c[corps & (np.floor(t.x - 18) % 5 == 0)] *= 0.74
    for y in (22, 37):
        t.c[corps & (np.abs(t.y - y - 2.4 * np.sqrt(np.clip(1 - ((t.x - 18) / 10.5) ** 2, 0, 1))) < 1.5)] = (84, 80, 92)
    poser(t, np.hypot((t.x - 18) / 10.8, (t.y - 16) / 4.4) < 1, np.array((168, 124, 86.)))
    poser(t, np.hypot((t.x - 18) / 8.8, (t.y - 16) / 3.2) < 1, np.array((60, 56, 64.)) * (0.7 + 0.8 * _bruit(t.x, t.y, 3))[..., None])
    haut = 20 * np.exp(-((t.x - 41) / 9) ** 2)
    m = (t.y > 43 - haut) & (np.hypot((t.x - 41) / 17, (t.y - 37) / 8) < 1)
    B._vol(t, m, (66, 62, 70), 8, 0.6)
    t.c[m] *= (np.interp(t.x - 41, (-14, -4, 14), (1.15, 1.3, 0.7)) * (0.7 + 0.6 * _bruit(t.x, t.y, 9)))[m][:, None]
    return _objet(t)


OBJETS = {"manuscrit": manuscrit, "drap": drap, "vitrail": vitrail, "poudre_noire": poudre,
          "salpetre": lambda: _objet(_tas((206, 202, 194), (242, 240, 232), 5, 16)),
          "soufre": lambda: _objet(_tas((206, 180, 82), (238, 216, 122), 11, 12))}


def dessiner(nom):
    """L'image, au ras de son pied, aux côtés multiples de 4 (contrat des chantiers)."""
    im = M.peindre(DESSINS[nom]())
    x0, y0, x1, y1 = im.getbbox()
    w, h = -(-(x1 - x0 + 4) // 4) * 4, -(-(y1 - y0 + 2) // 4) * 4
    res = Image.new("RGBA", (w, h))
    res.paste(im.crop((x0, y0, x1, y1)), ((w - x1 + x0) // 2, h - (y1 - y0)))
    return res


def main(noms):
    os.makedirs(os.path.join(ASSETS, DOSSIER), exist_ok=True)
    ecrits = []
    for nom in [n for n in noms if n in DESSINS] if noms else DESSINS:
        rel = "%s/%s.png" % (DOSSIER, nom)
        im = dessiner(nom)
        im.save(os.path.join(ASSETS, rel))
        ecrits.append(rel)
        print(nom, im.size, "cadre", [im.width // 2, im.height // 2])
    for nom, f in OBJETS.items():
        if not noms or nom in noms:
            im = f()
            for i, x in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
                rel = "props/atelier/%s_%d.png" % (nom, i)
                B.piece(x).save(os.path.join(ASSETS, rel))
                ecrits.append(rel)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ecrits))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


def planche(sortie, noms):
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    ims = [dessiner(n) for n in noms or DESSINS] + ([] if noms else [f() for f in OBJETS.values()])
    maison = Image.open(os.path.join(ASSETS, DOSSIER, "maison_colombages.png")).convert("RGBA")
    ims = [maison] + ims
    p, x, y, haut = Image.new("RGB", (1300, 1400), (104, 122, 74)), 8, 8, 0
    for im in ims:
        if x + im.width > p.width:
            x, y, haut = 8, y + haut + 12, 0
        p.paste(im, (x, y), im)
        p.paste(heros, (x + im.width - 60, y + im.height - 64), heros)
        x, haut = x + im.width + 24, max(haut, im.height)
    p.crop((0, 0, 1300, y + haut + 8)).save(sortie)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "--planche":
        planche(a[1], a[2:])
    else:
        main(a)
