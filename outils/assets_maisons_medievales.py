#!/usr/bin/env python3
"""Les maisons du Moyen Âge (longue partie du 24/12, remarque 6 : « des maisons à colombages et à toits
pentus, qui remplacent peu à peu les anciennes »). Soubassement de pierre, étage en pans de bois et torchis
qui avance sur la rue, toit pentu de tuiles, d'ardoises, de bardeaux ou de chaume.

Même moteur et même palette que outils/assets_age_bronze.py (PixelLab épuisé), mais dessinées tout de
suite à leur taille en jeu, au pixel fin : pas de facteur dans outils/echelle/batiments.json.

Usage : python3 outils/assets_maisons_medievales.py [--planche sortie.png]
puis assets_chantiers.py, assets_perils.py, assets_vignettes.py et emprises.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_age_bronze as B
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, briques, uni

DOSSIER = "sprites/medieval"
CADRE = (200, 204)                       # comme les autres maisons de la cité
CHENE, CHENE_GRIS, CHENE_ROUX = (88, 58, 44), (104, 86, 74), (112, 68, 46)
# ni rose vif ni rouge clair : une tuile de terre cuite n'en a pas
_r = B.PALETTE[0].astype(int)
_garde = ~((_r[:, 0] > 176) & (_r[:, 1] < 136) & (_r[:, 2] > 84))
PALETTE = tuple(p[_garde] for p in B.PALETTE)
CHAUX, OCRE, ROSE, PAILLE = (226, 212, 182), (206, 166, 112), (198, 142, 116), (214, 190, 140)


# ------------------------------------------------------------------ matières
def pierres(teinte=(150, 142, 138), g=11):
    """Moellons à joints de chaux, de tailles inégales."""
    t = np.array(teinte, float)

    def f(u, z):
        rang = np.floor(z / 6)
        large = 9 + 4 * (rang % 3)
        uu = u + rang * 5
        col = np.floor(uu / large)
        c = t * (0.80 + 0.36 * _bruit(col * 3 + 5, rang * 7 + 2, g))[..., None]
        c = c * (0.94 + 0.12 * _bruit(u, z, g + 1))[..., None]
        c = np.where(((z % 6) >= 5)[..., None], c * 1.12, c)
        joint = ((z % 6) < 1) | ((uu % large) < 1)
        return np.where(joint[..., None], t * 0.62, c)
    return f


def torchis(teinte, g):
    t = np.array(teinte, float)

    def f(u, z):
        tache = nd.gaussian_filter(_bruit(u, z, g + 5), 2.5)
        c = t * (0.95 + 0.08 * _bruit(np.floor(u / 2), np.floor(z / 2), g))[..., None]
        return np.where((tache > np.quantile(tache, 0.9))[..., None], c * 0.90, c)
    return f


def _segment(u, z, s):
    x0, y0, x1, y1 = s[:4]
    dx, dy = x1 - x0, y1 - y0
    k = np.clip(((u - x0) * dx + (z - y0) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
    return np.hypot(u - x0 - k * dx, z - y0 - k * dy)


def pans(mur, bois, segments, g=21):
    """Un mur de torchis et ses pièces de bois : segments (u0, z0, u1, z1[, épaisseur])."""
    b = np.array(bois, float)

    def f(u, z):
        c = mur(u, z)
        for i, s in enumerate(segments):
            e = (s[4] if len(s) > 4 else 3.4) / 2
            d = _segment(u, z, s)
            c = np.where(((d >= e) & (d < e + 1))[..., None], c * 0.74, c)         # le bois ressort du torchis
            grain = b * (0.84 + 0.26 * _bruit(np.floor((u + z) / 3), np.floor((u - z) / 2), g + i % 7))[..., None]
            c = np.where((d < e)[..., None], grain, c)
        return c
    return f


def ossature(long, haut, motif, pas=17, trous=()):
    """Sablières, poteaux et décharges d'un étage ; trous : (u0, u1) laissés aux fenêtres."""
    s = []
    n = max(2, round(long / pas))
    xs = [long * i / n for i in range(n + 1)]
    for i in range(n):
        a, b = xs[i], xs[i + 1]
        if any(a < t1 and b > t0 for t0, t1 in trous):
            continue
        m = (a + b) / 2
        if motif == "croix":
            s += [(a, 0, b, haut, 2.6), (a, haut, b, 0, 2.6)]
        elif motif == "chevron":
            s += [(m, haut, a, haut * 0.45, 2.4), (m, haut, b, haut * 0.45, 2.4), (m, haut * 0.55, a, 0, 2.4), (m, haut * 0.55, b, 0, 2.4)]
        elif motif == "decharge":
            s += [(a, 0, b, haut, 2.8) if i % 2 == 0 else (a, haut, b, 0, 2.8)]
        elif motif == "losange":
            q = haut / 2
            s += [(m, 0, a, q, 2.4), (a, q, m, haut, 2.4), (m, haut, b, q, 2.4), (b, q, m, 0, 2.4)]
        else:                                                              # grille : une traverse à mi-hauteur
            s += [(a, haut / 2, b, haut / 2, 2.4)]
    s += [(x, 0, x, haut, 3.4) for x in xs]
    return s + [(0, 1.5, long, 1.5, 3.6), (0, haut - 1.5, long, haut - 1.5, 3.6)]


def couverture(sorte, g):
    """Le toit vu à plat : s le long du faîte, p en pixels depuis le faîte."""
    def tuiles(teinte, rang, large, creux):
        t = np.array(teinte, float)

        def f(s, p):
            r = np.floor(p / rang)
            ss = s + (r % 2) * large / 2
            c = t * (0.80 + 0.38 * _bruit(np.floor(ss / large) * 3 + 1, r * 5 + 2, g))[..., None]
            c = c * (0.95 + 0.10 * _bruit(s, p, g + 1))[..., None]
            q = p % rang
            c = np.where((q < 1)[..., None], c * 1.14, c)
            c = np.where(((q >= rang - 1) | ((ss % large) < 1) & (q > 0))[..., None], c * creux, c)
            mousse = nd.gaussian_filter(_bruit(s, p, g + 3), 3.2)
            m = (mousse > np.quantile(mousse, 0.93)) & (_bruit(s, p, g + 4) > 0.35)
            return np.where(m[..., None], np.array((104, 112, 72.)) * (0.8 + 0.4 * _bruit(s, p, g + 5))[..., None], c)
        return f

    def chaume(s, p):
        c = np.array((186, 152, 96.)) * (0.74 + 0.46 * _bruit(np.floor(s / 1.5), np.floor(p / 6), g))[..., None]
        c = np.where(((p % 13) < 1.4)[..., None], c * 0.72, c)
        gris = nd.gaussian_filter(_bruit(s, p, g + 3), 4)
        return np.where((gris > np.quantile(gris, 0.8))[..., None], c * np.array((0.84, 0.88, 0.92)), c)
    return {"tuile": tuiles((158, 88, 68), 5, 6, 0.66), "brune": tuiles((128, 82, 66), 5, 6, 0.66),
            "ardoise": tuiles((98, 100, 116), 4, 6, 0.70), "bardeau": tuiles((140, 116, 94), 6, 5, 0.64), "chaume": chaume}[sorte]


# ------------------------------------------------------------------ formes
def poser(t, m, c, trait=True):
    t._poser(m, c, trait)


def pente_u(t, ur, du, v0, v1, zr, dz, peindre, lum=0.80, garde=None):
    """Versant tourné vers la droite : faîte en u = ur, le long de v."""
    X, Y = t.x - t.cx, t.y - t.cy
    k = (Y + zr - ur + X / 2) / (du / 1.0 + dz)
    v = ur + k * du - X
    m = (k >= 0) & (k < 1) & (v >= v0) & (v < v1)
    if garde is not None:
        m &= garde(ur + k * du, v, zr - k * dz)
    poser(t, m, peindre(v1 - v, k * np.hypot(du, dz)) * lum)


def pente_v(t, vr, dv, u0, u1, zr, dz, peindre, lum=1.04, garde=None):
    """Versant tourné vers la gauche : faîte en v = vr, le long de u."""
    X, Y = t.x - t.cx, t.y - t.cy
    k = (Y + zr - vr - X / 2) / (dv / 1.0 + dz)
    u = X + vr + k * dv
    m = (k >= 0) & (k < 1) & (u >= u0) & (u < u1)
    if garde is not None:
        m &= garde(u, vr + k * dv, zr - k * dz)
    poser(t, m, peindre(u - u0, k * np.hypot(dv, dz)) * lum)


def plan_g(t, v):
    u = t.x - t.cx + v
    return u, t.cy + (u + v) / 2 - t.y


def plan_d(t, u):
    v = u - (t.x - t.cx)
    return v, t.cy + (u + v) / 2 - t.y


def pignon_g(t, v, u0, u1, z, haut, peindre):
    """Triangle du pignon dans la face gauche."""
    u, zz = plan_g(t, v)
    m = (zz >= z) & (zz < z + haut * (1 - np.abs(u - (u0 + u1) / 2) / ((u1 - u0) / 2)))
    poser(t, m, peindre(u - u0, zz - z))


def pignon_d(t, u, v0, v1, z, haut, peindre):
    v, zz = plan_d(t, u)
    m = (zz >= z) & (zz < z + haut * (1 - np.abs(v - (v0 + v1) / 2) / ((v1 - v0) / 2)))
    poser(t, m, peindre(v1 - v, zz - z) * 0.74)


def rives(t, face, plan, a0, a1, z, haut, bois, deb=5):
    """Planches de rive : les deux bords du toit, devant le pignon."""
    w, zz = (plan_g if face == "g" else plan_d)(t, plan)
    m = (a0 + a1) / 2
    demi = (a1 - a0) / 2 + deb
    bas = z - deb * haut / ((a1 - a0) / 2)
    ligne = z + haut - (np.abs(w - m) / demi) * (z + haut - bas)
    e = 4.2
    dehors = (w < m) if face == "g" else (w > m)                           # du côté caché, le toit dépasse à peine
    ok = (np.abs(w - m) < np.where(dehors, (a1 - a0) / 2 + 1.5, demi)) & (zz < ligne + 1) & (zz >= ligne - e)
    c = np.array(bois, float) * (0.95 + 0.25 * _bruit(np.floor(w / 3), zz * 0, 77))[..., None]
    poser(t, ok, c * (1.05 if face == "g" else 0.80))


def fenetre(t, face, plan, a, z, larg=9, haut=13, bois=CHENE, volets=None):
    """Petite croisée à losanges de plomb ; volets : teinte."""
    p = (lambda *k: t.gauche(plan, *k)) if face == "g" else (lambda *k: t.droite(plan, *k))
    if volets:
        for x in (a - 6, a + larg + 1):
            p(x, x + 5, z, z + haut, B.planches(volets, 9, 3))
    p(a - 1, a + larg + 1, z - 1, z + haut + 1, uni([c * 0.8 for c in bois]))

    def verre(u, zz):
        plomb = (np.floor(u + zz) % 4 == 0) | (np.floor(u - zz) % 4 == 0)
        c = np.where((u + zz < larg * 1.1)[..., None], np.array((66, 78, 96.)), np.array((104, 122, 136.)))
        c = np.where(plomb[..., None], np.array((44, 40, 52.)), c)
        return np.where((np.abs(u - larg / 2) < 0.8)[..., None], np.array(bois, float), c)
    p(a, a + larg, z, z + haut, verre)
    p(a - 2, a + larg + 2, z - 3, z - 1, uni([min(255, c * 1.5) for c in bois]))


def porte(t, v, u, larg=18, haut=39, bois=(118, 76, 52), arc=True, pierre=(176, 164, 152)):
    """Porte de planches ferrées sous un linteau ou un arc de pierre."""
    w, z = plan_g(t, v)
    r = larg / 2
    h = haut - r * 0.6
    d = np.where((z > h) & arc, np.hypot(w - u, (z - h) * 1.6), np.abs(w - u))
    top = z < haut + 4 if not arc else True
    cadre = (z >= 0) & (d < r + 3) & top
    poser(t, cadre, np.array(pierre, float) * (0.82 + 0.3 * _bruit(np.floor((w + z) / 4), np.floor(z / 5), 41))[..., None])
    creux = (z >= 0) & (d < r) & (arc | (z < haut))
    poser(t, creux, B.planches(bois, 13, 4)(w - u + r, z))
    for zz in (8, 22):                                                     # pentures de fer
        t.c[creux & (np.abs(z - zz) < 1) & (w < u + r - 4)] = (52, 48, 58)
    t.c[creux & (np.hypot(w - u - r + 4, z - 15) < 1.5)] = (196, 172, 120)
    t.c[creux & (d > r - 1.2)] *= 0.5


def solives(t, U, V, z, bois, a=0, b=0):
    """Bouts des solives sous l'étage qui avance, et son ombre sur le mur."""
    for u in range(3, int(U) - 2, 9):
        t.gauche(V, u, u + 4, z - 4, z, uni([c * 1.25 for c in bois]))
    for v in range(3, int(V) - 2, 9):
        t.droite(U, v, v + 4, z - 4, z, uni([c * 1.25 for c in bois]))


def cheminee(t, u, v, zr, h, sur, matiere=None, cote=9):
    """Souche de cheminée qui sort du toit ; sur(u, v) : hauteur du toit à cet endroit."""
    mat = matiere or briques((158, 104, 84), 71, 4, 6)
    u1, v1 = u + cote, v + cote
    w, z = plan_g(t, v1)
    m = (w >= u) & (w < u1) & (z >= sur(w, v1 + 0 * w)) & (z < zr + h)
    poser(t, m, mat(w - u, z))
    w, z = plan_d(t, u1)
    m = (w >= v) & (w < v1) & (z >= sur(u1 + 0 * w, w)) & (z < zr + h)
    poser(t, m, mat(v1 - w, z) * 0.74)
    t.boite(u - 1, u1 + 1, v - 1, v1 + 1, zr + h, zr + h + 3, uni((168, 152, 140)), uni((190, 176, 162)))
    t.dessus(u + 2, u1 - 2, v + 2, v1 - 2, zr + h + 3, uni((44, 36, 42)))


def lierre(t, x, y, h, l, g=5):
    """Lierre qui monte au coin d'un mur."""
    b = nd.gaussian_filter(_bruit(t.x, t.y, g), 1.2)
    f = 1 - (y - t.y) / h
    m = (np.abs(t.x - x - 3 * np.sin(t.y * 0.2)) < l * np.sqrt(np.clip(f, 0, 1))) & (t.y < y) & (b > 0.47) & t.op
    poser(t, m, np.where((b > 0.55)[..., None], np.array((112, 130, 72.)), np.array((66, 88, 54.))), trait=False)


def enseigne(t, v, u, z, teinte, forme):
    """Enseigne de fer et de bois pendue au-dessus de la rue."""
    X, Y = t.cx + u - v, t.cy + (u + v) / 2 - z
    x, y = int(X), int(Y)
    t._poser((np.abs(t.y - y - (x - t.x) * 0.5) < 0.9) & (t.x <= x) & (t.x > x - 15), np.array((46, 42, 52.)))
    cx, cy = x - 10, y + 13
    m = (np.abs(t.x - cx) < 6) & (np.abs(t.y - cy) < 6) if forme == "carre" else np.hypot(t.x - cx, t.y - cy) < 6.5
    t._poser(m, np.array(teinte, float) * (0.9 + 0.2 * _bruit(t.x, t.y, 5))[..., None])
    t.c[(np.hypot(t.x - cx, (t.y - cy) * 0.8) < 2.6)] = (226, 206, 160)


# ------------------------------------------------------------------ les maisons
def maison(U=74, V=62, H1=44, H2=30, R=41, faite="v", toit="tuile", mur=CHAUX, bois=CHENE, motif="croix", socle=None,
           saillie=4, porte_u=22, arc=True, volets=None, g=31, lucarnes=(), chem=(0.62, 0.2), boutique=None, dessus=None,
           fen_g=(), fen_d=(), bas_d=(16,), bas_g=(), chaine=False):
    """faite « v » : pignon sur rue ; « u » : long pan sur rue. fen_* : fenêtres de l'étage, bas_* : du rez-de-chaussée."""
    t = Iso(CADRE[0], CADRE[1], 100 + (V - U) // 2, 196 - (U + V) // 2)
    pied = socle or pierres(g=g)
    # rez-de-chaussée
    t.boite(-2, U + 2, -2, V + 2, 0, 3, pierres((128, 120, 118), g + 2), uni((150, 140, 132)))
    t.gauche(V, 0, U, 3, H1, pied)
    t.droite(U, 0, V, 3, H1, pied)
    if chaine:                                                             # pierres d'angle
        for k in range(3, int(H1) - 3, 8):
            t.gauche(V, U - 7 - (k // 8 % 2) * 4, U, k, k + 8, uni((186, 176, 160)))
            t.droite(U, V - 7 - (k // 8 % 2) * 4, V, k, k + 8, uni((186, 176, 160)))
    if boutique:
        u0, u1, teinte = boutique
        t.gauche(V, u0, u1, 13, 31, uni((42, 34, 42)))
        t.gauche(V, u0 - 1, u0 + 2, 12, 32, uni(bois))
        t.gauche(V, u1 - 2, u1 + 1, 12, 32, uni(bois))
        t.gauche(V, u0 - 1, u1 + 1, 31, 34, uni(bois))
        for i, c in enumerate(((206, 172, 108), (150, 70, 62), (120, 134, 82), (222, 206, 170))):
            x = u0 + 4 + i * (u1 - u0 - 6) / 4
            t.gauche(V, x, x + 4, 13, 18, uni(c, 7 + i, 0.4))
        t.boite(u0 - 1, u1 + 1, V, V + 7, 11, 13, B.planches((130, 92, 62), 3), B.planches((166, 124, 86), 5))
        raye = B.rayures((222, 206, 170), teinte, 5)
        pente_v(t, V, 11, u0 - 3, u1 + 3, 37, 8, raye, 1.0)
    for a in bas_g:
        fenetre(t, "g", V, a, 14, 9, 12, bois)
    for a in bas_d:
        fenetre(t, "d", U, a, 14, 9, 12, bois)
    if saillie:
        porte(t, V, porte_u, arc=arc)
    t.gauche(V + 9, porte_u - 10, porte_u + 10, 0, 2, uni((140, 130, 124)))
    t.dessus(porte_u - 10, porte_u + 10, V + 2, V + 9, 2, uni((178, 168, 156)))
    # étage en encorbellement
    e = saillie
    Z = H1
    U2, V2 = U + e, V + e
    if e:
        t.c[t.op & (plan_g(t, V)[1] > H1 - 6) & (plan_g(t, V)[1] < H1) & (t.x < t.cx + U - V)] *= 0.72
        solives(t, U2, V2, H1 + 2, bois)
    m1, m2 = torchis(mur, g + 4), torchis(mur, g + 5)
    if H2:
        t.gauche(V2, 0, U2, Z, Z + H2, pans(m1, bois, ossature(U2, H2, motif, trous=[(a - 3, a + 12) for a in fen_g])))
        t.droite(U2, 0, V2, Z, Z + H2, pans(m2, bois, ossature(V2, H2, motif, trous=[(V2 - a - 12, V2 - a + 3) for a in fen_d])))
        for a in fen_g:
            fenetre(t, "g", V2, a, Z + 10, 9, 15, bois, volets)
        for a in fen_d:
            fenetre(t, "d", U2, a, Z + 10, 9, 15, bois, volets)
    if not saillie:                                                        # basse : la porte monte dans les pans de bois
        porte(t, V, porte_u, arc=False, pierre=[c * 1.1 for c in bois])
    H = Z + H2
    tuiles = couverture(toit, g + 9)
    deb = 5
    if faite == "v":
        d = U2 / 2
        pig = ossature(U2, R, "aucun", trous=[(-9, 999)])[:0]
        pig = [(d, 0, d, R, 3.2), (0, 1.5, U2, 1.5, 3.6), (d * 0.5, R * 0.5, d * 1.5, R * 0.5, 3), (d * 0.5, 0, d * 0.5, R * 0.5, 2.8),
               (d * 1.5, 0, d * 1.5, R * 0.5, 2.8), (d * 0.5, 2, d, R * 0.5, 2.6), (d * 1.5, 2, d, R * 0.5, 2.6)]
        pignon_g(t, V2, 0, U2, H, R, pans(m1, bois, pig))
        fenetre(t, "g", V2, d - 4, H + 5, 8, 11, bois)
        pente_u(t, d, d + deb, -4, V2 + 5, H + R, R * (d + deb) / d, tuiles)
        toit_z = lambda u, v: H + R - np.abs(u - d) * R / d
        for q in lucarnes:                                                 # lucarne sur le versant de droite
            v0, larg, zb = q, 15, H + R * 0.30
            uf = d + (H + R - zb) * d / R
            t.droite(uf, v0, v0 + larg, zb, zb + 13, pans(m2, bois, [(0, 1, larg, 1, 3), (0, 0, 0, 13, 3), (larg, 0, larg, 13, 3)]))
            fenetre(t, "d", uf, v0 + 4, zb + 3, 7, 8, bois)
            pignon_d(t, uf, v0, v0 + larg, zb + 13, 11, pans(m2, bois, []))
            pente_v(t, v0 + larg / 2, larg / 2 + 2, 0, uf + 3, zb + 24, 14, tuiles, 1.04, garde=lambda u, v, z: (z > toit_z(u, v)) & (u > d))
            rives(t, "d", uf + 3, v0, v0 + larg, zb + 13, 11, bois, 2)
        rives(t, "g", V2 + 5, 0, U2, H, R, bois)
        if toit != "chaume":
            t.boite(d - 1.5, d + 1.5, -4, V2 + 6, H + R - 1, H + R + 1.5, uni((150, 96, 78) if toit != "ardoise" else (120, 122, 134)), uni((186, 122, 98) if toit != "ardoise" else (140, 142, 152)))
        cu, cv = U2 * chem[0], V2 * chem[1]
    else:
        d = V2 / 2
        pig = [(d, 0, d, R, 3.2), (0, 1.5, V2, 1.5, 3.6), (d * 0.5, R * 0.5, d * 1.5, R * 0.5, 3), (d * 0.5, 2, d, R * 0.5, 2.6), (d * 1.5, 2, d, R * 0.5, 2.6),
               (d * 0.5, 0, d * 0.5, R * 0.5, 2.8), (d * 1.5, 0, d * 1.5, R * 0.5, 2.8)]
        pignon_d(t, U2, 0, V2, H, R, pans(m2, bois, pig))
        fenetre(t, "d", U2, d - 4, H + 5, 8, 11, bois)
        pente_v(t, d, d + deb, -4, U2 + 5, H + R, R * (d + deb) / d, tuiles)
        toit_z = lambda u, v: H + R - np.abs(v - d) * R / d
        for q in lucarnes:
            u0, larg, zb = q, 15, H + R * 0.26
            vf = d + (H + R - zb) * d / R
            t.gauche(vf, u0, u0 + larg, zb, zb + 13, pans(m1, bois, [(0, 1, larg, 1, 3), (0, 0, 0, 13, 3), (larg, 0, larg, 13, 3)]))
            fenetre(t, "g", vf, u0 + 4, zb + 3, 7, 8, bois)
            pignon_g(t, vf, u0, u0 + larg, zb + 13, 11, pans(m1, bois, []))
            pente_u(t, u0 + larg / 2, larg / 2 + 2, 0, vf + 3, zb + 24, 14, tuiles, 0.80, garde=lambda u, v, z: (z > toit_z(u, v)) & (v > d))
            rives(t, "g", vf + 3, u0, u0 + larg, zb + 13, 11, bois, 2)
        rives(t, "d", U2 + 5, 0, V2, H, R, bois)
        if toit != "chaume":
            t.boite(-4, U2 + 6, d - 1.5, d + 1.5, H + R - 1, H + R + 1.5, uni((150, 96, 78) if toit != "ardoise" else (120, 122, 134)), uni((186, 122, 98) if toit != "ardoise" else (140, 142, 152)))
        cu, cv = U2 * chem[0], V2 * chem[1]
    cheminee(t, cu, cv, H + R, chem[2] if len(chem) > 2 else 3, toit_z, pierres((150, 138, 130), 73) if g % 2 else None)
    if dessus:
        dessus(t, U, V)
    return peindre(t)


def peindre(t):
    """L'image, dans notre palette."""
    avant, B.PALETTE = B.PALETTE, PALETTE
    try:
        return t.image()
    finally:
        B.PALETTE = avant


def _bois(t, U, V):
    from assets_cite import buches
    buches(t, U + 3, 8, 12, 3)


def _tonneau(t, x, y, h=17):
    """Tonneau cerclé, pied en (x, y)."""
    f = (y - t.y) / h
    r = 6.5 + 1.8 * np.sin(np.pi * np.clip(f, 0, 1))
    m = (np.abs(t.x - x) < r) & (t.y <= y + 2 * np.sqrt(np.clip(1 - ((t.x - x) / r) ** 2, 0, 1))) & (t.y > y - h)
    B._vol(t, m, (142, 98, 66), 5, 0.5)
    t.c[m & (np.floor(t.x - x) % 4 == 0)] *= 0.78
    for z in (0.2, 0.75):
        t.c[m & (np.abs(f - z) < 0.06)] = (74, 70, 80)
    B._vol(t, np.hypot((t.x - x) / 6.5, (t.y - y + h) / 3) < 1, (170, 126, 88), 6, 0.2)


DESSINS = {
    # 1 : pignon sur rue, croix de Saint-André ; c'est aussi la maison que l'on pose soi-même
    "maison_colombages": lambda: maison(fen_g=(33,), fen_d=(12, 40), porte_u=46, bas_g=(15,), lucarnes=(), g=31,
                                        dessus=lambda t, U, V: _tonneau(t, 58, 188)),
    # 2 : long pan sur rue, deux lucarnes, toit brun, torchis ocre
    "maison_medievale_1": lambda: maison(U=80, V=58, faite="u", toit="brune", mur=OCRE, motif="decharge", fen_g=(12, 58), fen_d=(24,), lucarnes=(12, 50),
                                         porte_u=40, bas_g=(12, 60), bas_d=(22,), R=40, H1=43, H2=28, g=42, chem=(0.8, 0.14, 2)),
    # 3 : échoppe au volet rabattu, ardoises, bois gris, deux étages étroits
    "maison_medievale_2": lambda: maison(U=68, V=60, faite="v", toit="ardoise", mur=CHAUX, bois=CHENE_GRIS, motif="chevron", fen_g=(12, 46), fen_d=(22,),
                                         porte_u=14, boutique=(28, 62, (96, 112, 134)), R=43, H1=44, H2=30, g=53, bas_d=(24,), chem=(0.56, 0.3, 4),
                                         dessus=lambda t, U, V: enseigne(t, V + 4, 3, 52, (92, 108, 132), "rond")),
    # 4 : basse, sous le chaume, bois de chauffe au mur
    "maison_medievale_3": lambda: maison(U=78, V=60, faite="u", toit="chaume", mur=PAILLE, motif="grille", H1=12, H2=34, saillie=0, R=48, porte_u=36,
                                         fen_g=(10, 56), fen_d=(26,), bas_d=(), lucarnes=(), g=64, chem=(0.14, 0.2, 3), dessus=_bois),
    # 5 : riche marchand, rez-de-chaussée de pierre de taille, losanges, volets verts
    "maison_medievale_4": lambda: maison(U=76, V=64, faite="v", toit="tuile", mur=ROSE, motif="losange", fen_g=(12, 34, 56), fen_d=(14, 42), porte_u=38,
                                         bas_g=(10, 58), bas_d=(12, 40), chaine=True, socle=pierres((188, 172, 148), 75), R=42, H1=43, H2=29, g=75, lucarnes=(24,)),
    # 6 : bardeaux, bois roux, lierre
    "maison_medievale_5": lambda: maison(U=72, V=62, faite="v", toit="bardeau", mur=CHAUX, bois=CHENE_ROUX, motif="decharge", fen_g=(14, 50), fen_d=(12, 38),
                                         porte_u=50, bas_g=(16,), bas_d=(14,), R=42, H1=44, H2=29, g=86, arc=False,
                                         dessus=lambda t, U, V: lierre(t, t.cx + U - V + 8, t.cy + (U + V) / 2 - 2, 66, 13)),
    # 7 : taverne : long pan, tuiles, tonneaux, enseigne
    "maison_medievale_6": lambda: maison(U=78, V=60, faite="u", toit="tuile", mur=PAILLE, bois=CHENE, motif="croix", fen_g=(10, 34, 58), fen_d=(24,),
                                         porte_u=24, boutique=(42, 74, (150, 72, 60)), lucarnes=(32,), R=40, H1=43, H2=28, g=97, bas_d=(22,), chem=(0.66, 0.14, 2),
                                         dessus=lambda t, U, V: (enseigne(t, V + 4, 12, 54, (150, 72, 60), "carre"), _tonneau(t, 31, 171), _tonneau(t, 44, 179, 15))),
}


def dessiner(nom):
    return DESSINS[nom]()


def main():
    os.makedirs(os.path.join(ASSETS, DOSSIER), exist_ok=True)
    ecrits = []
    for nom in DESSINS:
        rel = "%s/%s.png" % (DOSSIER, nom)
        dessiner(nom).save(os.path.join(ASSETS, rel))
        ecrits.append(rel)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ecrits))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ecrits), "images")


def planche(sortie):
    """Toutes les maisons à côté du personnage et d'une maison de briques, deux fois plus grandes."""
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    ims = [Image.open(os.path.join(ASSETS, "sprites/antiquite/maison_cite_2.png")).convert("RGBA")] + [dessiner(n) for n in DESSINS]
    p = Image.new("RGB", (4 * 210, 2 * 214), (104, 122, 74))
    for i, im in enumerate(ims):
        x, y = i % 4 * 210, i // 4 * 214 + 8
        p.paste(im, (x, y + 204 - im.height), im)
        p.paste(heros, (x + 150, y + 132), heros)
    p.resize((p.width * 2, p.height * 2), Image.NEAREST).save(sortie)


if __name__ == "__main__":
    if "--planche" in sys.argv:
        planche(sys.argv[-1])
    else:
        main()
