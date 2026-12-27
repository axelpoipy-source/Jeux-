#!/usr/bin/env python3
"""Dessins des corrections « usage du jeu contre usage réel » (rapport du 27/12) : la forge de la cité, et les
matières laine et charbon de bois. Les bêtes (mouflon, mouton, cheval) sont dans outils/assets_elevage.py.

Même moteur et même palette que outils/assets_moyen_age.py.

Usage : python3 outils/assets_vrais_usages.py [--planche sortie.png] [nom…]
puis assets_chantiers.py et emprises.py pour la forge. Livre, sac et icônes des matières sont tirés de leur
pièce ici même, comme le ferait dessins_objets.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import assets_age_bronze as B
import assets_cavalerie as CV
import assets_maisons_medievales as M
import assets_moyen_age as Y
import dessins_objets as DO
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, uni
from assets_maisons_medievales import CHENE, couverture, pierres, poser

DOSSIER = "sprites/antiquite"
PREHISTOIRE = ("tombe_ocre", "jarres_eau")      # rangés avec le camp des premiers temps
BRAISE = (236, 128, 44)


def forge():
    """Le forgeron : un abri de pierre et de poteaux ouvert devant, le foyer et son soufflet, l'enclume sur
    son billot, le bac de trempe, des barres et des outils finis contre le mur."""
    t = Iso(180, 170, 84, 100)
    U, V, H = 62, 46, 34
    bois = B.planches((118, 82, 58), 5, 3)
    fer, fer_clair = (92, 92, 104), (150, 152, 164)
    t.boite(-2, U + 6, -2, V + 14, 0, 2, uni((128, 112, 98)), Y.terre(6, (120, 104, 92)))
    # le mur du fond et celui de droite en moellons, le devant ouvert sous l'auvent
    t.boite(0, U, 0, 5, 2, H, pierres((146, 138, 132), 6), uni((160, 150, 138)))
    t.boite(0, 5, 0, 18, 2, H, pierres((146, 138, 132), 8), uni((160, 150, 138)))
    # foyer maçonné, lit de braises, hotte et cheminée
    t.boite(10, 32, 6, 22, 2, 15, pierres((134, 124, 120), 9), uni((92, 84, 84)))
    t.dessus(13, 29, 9, 20, 15.2, lambda u, v: np.where((_bruit(np.floor(u / 2), np.floor(v / 2), 4) > 0.45)[..., None], np.array(BRAISE, float), np.array((92, 44, 40), float)))
    M.cheminee(t, 14, 6, H + 26, 26, lambda u, v: H - np.abs(v - 6) * 0.4, pierres((140, 130, 124), 4), 11)
    # soufflet de cuir et son bras
    t.boite(36, 50, 9, 18, 8, 12, bois, bois)
    t.boite(37, 49, 10, 17, 12, 17, uni((122, 66, 48)), uni((146, 84, 58)))
    t.boite(36, 51, 9, 18, 17, 19, bois, bois)
    # l'enclume sur son billot
    t.boite(30, 40, 32, 41, 2, 10, B.planches((134, 96, 66), 5, 3), uni((168, 128, 90)))
    t.boite(32, 38, 34, 39, 10, 13, uni(fer), uni(fer))
    t.boite(28, 41, 33, 40, 13, 17, uni(fer), uni(fer_clair))
    # le bac de trempe
    Y.tour(t, 54, 34, 7, 2, 12, B.planches((112, 78, 56), 5, 3))
    Y.dessus_rond(t, 54, 34, 7, 12, uni((140, 104, 74)))
    Y.dessus_rond(t, 54, 34, 5.2, 12, uni((74, 106, 124)))
    # poteaux et toit de tuiles sombres en appentis
    for u in (2, U - 4):
        t.boite(u, u + 3.4, 16, 19.4, 2, H, bois, bois)
    M.pente_v(t, 0, 20, -4, U + 4, H + 12, 10, couverture("tuile", 9), 1.0)
    return t


def _brins(t, m, g, clair, sombre, pas=3.2):
    """Mèches bouclées : de petits arcs clairs et sombres dans la masse."""
    x, y = t.x, t.y
    s = np.sin(x / pas * 2.2 + 2.2 * np.sin(y / pas * 1.3 + g)) + np.cos(y / pas * 2.4 + 1.8 * np.sin(x / pas * 1.1))
    t.c[m & (s > 1.05)] = clair
    t.c[m & (s < -1.05)] = sombre


def laine():
    """Une toison roulée, liée d'un brin, et une pelote filée devant."""
    t = Iso(64, 50, 0, 0)
    m = (np.hypot((t.x - 28) / 25, (t.y - 26) / 17) < 1 + 0.05 * np.sin(np.arctan2(t.y - 26, t.x - 28) * 11))
    B._vol(t, m, (222, 208, 180), 4, 0.7)
    _brins(t, m, 1.3, (242, 232, 208), (188, 170, 142))
    t.c[m] *= (np.interp(t.y - t.x * 0.2, (4, 20, 44), (1.05, 1.0, 0.72)))[m][:, None]
    lien = m & (np.abs(t.x - 27 - 3 * np.sin((t.y - 26) / 9)) < 1.6)
    t.c[lien] = (128, 88, 60)
    p = np.hypot(t.x - 49, t.y - 36) < 11
    B._vol(t, p, (198, 178, 146), 6, 0.7)
    fil = p & ((np.floor((t.x + t.y * 0.6) / 2.2) % 2 == 0) ^ (np.hypot(t.x - 45, t.y - 31) < 6))
    t.c[fil] *= 0.84
    t.c[p] *= (np.interp(np.hypot(t.x - 45, t.y - 31), (0, 6, 16), (1.12, 1.0, 0.70)))[p][:, None]
    return Y._objet(t)


def charbon_bois():
    """Des tronçons de branches carbonisées, noirs et craquelés, le bout clair encore cerné de ses cernes."""
    t = Iso(64, 48, 0, 0)
    for i, (x0, y0, x1, y1, r) in enumerate(((10, 36, 34, 40, 6), (30, 42, 56, 36, 6), (14, 26, 42, 30, 6.4), (36, 28, 56, 26, 5.4), (22, 16, 46, 18, 6.2))):
        d = M._segment(t.x, t.y, (x0, y0, x1, y1))
        m = d < r
        k = ((t.x - x0) * (x1 - x0) + (t.y - y0) * (y1 - y0)) / float((x1 - x0) ** 2 + (y1 - y0) ** 2)
        haut = np.clip((y0 + k * (y1 - y0) - t.y) / r, -1, 1)
        c = np.array((74, 70, 82.)) * (0.72 + 0.42 * haut + 0.22 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), i + 3))[..., None]
        poser(t, m, np.clip(c, 26, 235))
        fente = m & ((np.floor(t.x + 1.4 * np.sin(t.y + i)) % 7) == 0) & (d < r - 1)
        t.c[fente] = (30, 28, 38)
        reflet = m & (haut > 0.45) & (haut < 0.72) & (_bruit(np.floor(t.x / 3), i, 7) > 0.4)
        t.c[reflet] = (138, 136, 152)
        bout = np.hypot((t.x - x1) / (r * 0.62), (t.y - y1) / r) < 1
        poser(t, bout, np.array((96, 90, 100.)) * np.where(np.floor(np.hypot((t.x - x1) / 0.62, t.y - y1) / 1.8) % 2 == 0, 1.0, 0.66)[..., None])
    return Y._objet(t)


def _galet(t, x0, y0, r, teinte, g):
    m = np.hypot((t.x - x0) / r, (t.y - y0) / (r * 0.78)) < 1 + 0.1 * np.sin(np.arctan2(t.y - y0, t.x - x0) * 5 + g)
    haut = np.clip((y0 - t.y) / r + (x0 - t.x) / r * 0.4, -1, 1)
    poser(t, m, np.array(teinte, float) * (0.82 + 0.34 * haut + 0.14 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), g))[..., None])


def tombe_ocre():
    """Une fosse refermée : la terre retournée, poudrée d'ocre rouge, un cercle de galets, des bois de cerf couchés
    dessus et quelques coquillages percés (Qafzeh, Skhul)."""
    t = Iso(84, 60, 0, 0)
    a = np.arctan2((t.y - 32) / 20, (t.x - 42) / 36)
    d = np.hypot((t.x - 42) / 36, (t.y - 32) / 20)
    fond = d < 1 + 0.05 * np.sin(a * 7)
    poser(t, fond, np.array((112, 80, 60.)) * (0.78 + 0.34 * np.clip((40 - t.y) / 30, -0.6, 1) + 0.26 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 5))[..., None], None)
    bosse = np.hypot((t.x - 42) / 27, (t.y - 29) / 13) < 1 + 0.06 * np.sin(a * 9 + 1)
    poser(t, bosse, np.array((138, 98, 72.)) * (0.8 + 0.4 * np.clip((34 - t.y) / 16, -0.7, 1) + 0.22 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 8))[..., None], None)
    ocre = np.hypot((t.x - 42) / 21, (t.y - 28) / 9) < 0.62 + 0.5 * _bruit(np.floor(t.x / 3), np.floor(t.y / 2), 11)
    t.c[ocre & bosse] = (np.array((156, 66, 48.)) * (0.86 + 0.34 * _bruit(np.floor(t.x / 2), np.floor(t.y), 3))[..., None])[ocre & bosse]
    n = 15
    for i in sorted(range(n), key=lambda k: np.sin(2 * np.pi * k / n)):
        b = 2 * np.pi * i / n + 0.1 * np.sin(i * 5)
        _galet(t, 42 + 34 * np.cos(b), 32 + 19 * np.sin(b), 5.4 + 1.1 * np.sin(i * 3.1), ((150, 142, 134), (128, 122, 122), (166, 154, 138))[i % 3], i)
    for s, x0 in ((1, 40), (-1, 45)):                    # les deux bois, ramures ouvertes
        for seg in ((x0, 32, x0 - s * 9, 25, 1.7), (x0 - s * 9, 25, x0 - s * 17, 21, 1.4), (x0 - s * 6, 27, x0 - s * 8, 18, 1.2), (x0 - s * 12, 23, x0 - s * 13, 15, 1.1), (x0 - s * 17, 21, x0 - s * 18, 26, 1.1)):
            m = M._segment(t.x, t.y, seg[:4]) < seg[4]
            poser(t, m, np.array((214, 192, 156.)) * (0.86 + 0.26 * ((t.y - seg[1]) < 0))[..., None])
    for i, (x, y) in enumerate(((36, 37), (42, 39), (48, 37))):
        _galet(t, x, y, 2.4, (232, 216, 194), 40 + i)
    return t


def jarres_eau():
    """Trois grandes jarres serrées l'une contre l'autre, l'eau à ras du col ; un couvercle de bois sur l'une."""
    t = Iso(68, 56, 0, 0)
    for i, (x0, y0, k, teinte) in enumerate(((34, 42, 0.74, (172, 106, 74)), (17, 51, 0.7, (184, 122, 84)), (50, 52, 0.66, (158, 96, 70)))):
        h, r = 40 * k, 16 * k
        z = (y0 - t.y) / h                                # 0 au pied, 1 au col
        larg = r * np.interp(z, (0, 0.12, 0.5, 0.78, 0.9, 1.0), (0.5, 0.72, 1.0, 0.72, 0.5, 0.62))
        corps = (z >= 0) & (z <= 1) & (np.abs(t.x - x0) < larg)
        u = np.where(larg > 0, (t.x - x0) / np.maximum(larg, 1), 0)
        poser(t, corps, np.array(teinte, float) * (1.04 - 0.36 * np.clip(u + 0.25, -0.2, 1.3) ** 2 + 0.1 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), i + 2))[..., None])
        for zb in (0.60, 0.66):
            t.c[corps & (np.abs(z - zb + 0.02 * u * u) < 0.013) & (np.abs(u) < 0.94)] = np.array(teinte) * 0.55
        zig = corps & (np.abs(z - 0.53 - 0.03 * np.sign(np.sin(t.x * 0.9))) < 0.016)
        t.c[zig] = (226, 194, 150)
        col = np.hypot((t.x - x0) / (r * 0.62), (t.y - (y0 - h)) / (r * 0.27)) < 1
        poser(t, col, np.array(teinte, float) * 1.12 * np.ones(t.x.shape)[..., None])
        eau = np.hypot((t.x - x0) / (r * 0.48), (t.y - (y0 - h)) / (r * 0.18)) < 1
        if i == 0:
            couv = np.hypot((t.x - x0) / (r * 0.66), (t.y - (y0 - h - 1)) / (r * 0.28)) < 1
            poser(t, couv, np.array((146, 106, 72.)) * (0.9 + 0.2 * (np.floor(t.x / 4) % 2))[..., None])
        else:
            poser(t, eau, np.array((84, 128, 150.)) * (1.0 + 0.4 * (t.y < y0 - h))[..., None])
    return t


def _cube(t, x, y, c, teinte, g):
    """Un cristal de pyrite : un cube posé sur une arête, trois faces nettes, striées."""
    dx, dy = t.x - x, t.y - y
    dessus = (np.abs(dx) / c + np.abs(dy) / (c * 0.5)) < 1
    gauche = (dx <= 0) & (dx > -c) & (dy >= c * 0.5 * (1 + dx / c) - 0.2) & (dy < c * 0.5 * (1 + dx / c) + c * 1.05)
    droite = (dx > 0) & (dx < c) & (dy >= c * 0.5 * (1 - dx / c) - 0.2) & (dy < c * 0.5 * (1 - dx / c) + c * 1.05)
    strie = 0.94 + 0.1 * (np.floor((dy + dx * 0.5 + g) / 2) % 2)
    for m, k in ((gauche, 0.98), (droite, 0.66), (dessus, 1.28)):
        poser(t, m, np.array(teinte, float) * (k * strie)[..., None])


def pyrite():
    """Un nodule de pyrite cassé : la gangue brune et ses cubes au reflet de laiton."""
    t = Iso(56, 46, 0, 0)
    m = np.hypot((t.x - 28) / 23, (t.y - 28) / 15) < 1 + 0.07 * np.sin(np.arctan2(t.y - 28, t.x - 28) * 6 + 1)
    B._vol(t, m, (120, 92, 72), 4, 0.8)
    t.c[m] *= np.interp(t.y, (12, 28, 44), (1.12, 1.0, 0.66))[m][:, None]
    for i, (x, y, c) in enumerate(((20, 12, 7), (36, 11, 8), (28, 18, 9), (13, 22, 6), (42, 23, 6.5), (25, 30, 5))):
        _cube(t, x, y, c, ((182, 162, 104), (168, 150, 98), (196, 176, 116))[i % 3], i)
    return Y._objet(t)


def lin():
    """Une gerbe de lin debout, liée au tiers : le pied serré, les têtes qui s'ouvrent avec leurs capsules, trois fleurs."""
    t = Iso(52, 58, 0, 0)
    g = np.random.default_rng(5)
    brins = sorted(((i % 13) / 6.0 - 1 + g.uniform(-0.06, 0.06), i) for i in range(39))
    for f, i in sorted(brins, key=lambda b: b[1]):
        teinte = np.array(((196, 172, 120), (164, 140, 92), (214, 194, 146), (146, 128, 82))[i % 4], float)
        haut = 6 + 9 * f * f + (12, 6, 0)[i // 13] + g.uniform(-2, 2)
        x1 = 26 + f * 16
        for seg in ((26 + f * 8, 55 - 2 * f * f, 26 + f * 4.5, 38), (26 + f * 4.5, 38, x1, haut)):
            poser(t, M._segment(t.x, t.y, seg) < 0.95, teinte * np.ones(t.x.shape)[..., None], None)
        d = np.hypot(t.x - x1, t.y - haut)
        if i % 9 == 4:
            poser(t, d < 2.7, np.array((108, 150, 210.)) * np.ones(t.x.shape)[..., None], None)
            t.c[d < 0.9] = (224, 222, 208)
        else:
            poser(t, d < 1.9, np.array((156, 116, 68.)) * np.where(t.y < haut, 1.3, 0.92)[..., None], None)
    lien = (np.abs(t.y - 38 - 0.06 * (t.x - 26)) < 2.6) & (np.abs(t.x - 26) < 6.4)
    poser(t, lien, np.array((116, 80, 50.)) * np.where(np.floor(t.x + t.y) % 3 == 0, 1.3, 0.9)[..., None])
    return Y._objet(t)


def _amphore(t, x0, pied, h, r, teinte, g, anses=True):
    """Une amphore debout : pied en pointe, épaule ronde, col étroit et deux anses. Rend la place de l'embouchure."""
    z = (pied - t.y) / h
    larg = r * np.interp(z, (0, 0.06, 0.3, 0.58, 0.74, 0.8, 0.95, 1.0), (0.2, 0.36, 0.84, 1.0, 0.56, 0.34, 0.32, 0.46))
    if anses:
        for s in (-1, 1):
            for seg in ((x0 + s * r * 0.3, pied - h * 0.93, x0 + s * r * 0.78, pied - h * 0.87), (x0 + s * r * 0.78, pied - h * 0.87, x0 + s * r * 0.74, pied - h * 0.68)):
                poser(t, M._segment(t.x, t.y, seg) < 1.5, np.array(teinte, float) * (1.1 if s < 0 else 0.8) * np.ones(t.x.shape)[..., None])
    corps = (z >= 0) & (z <= 1) & (np.abs(t.x - x0) < larg)
    u = (t.x - x0) / np.maximum(larg, 1)
    poser(t, corps, np.array(teinte, float) * (1.08 - 0.42 * np.clip(u + 0.3, -0.2, 1.3) ** 2 + 0.1 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), g))[..., None])
    for zb in (0.66, 0.7):
        t.c[corps & (np.abs(z - zb + 0.02 * u * u) < 0.014) & (np.abs(u) < 0.92)] = np.array(teinte) * 0.55
    return x0, pied - h


def huile():
    """Une amphore d'huile, sa coupelle pleine d'un filet doré, trois olives et leurs feuilles."""
    t = Iso(58, 60, 0, 0)
    _amphore(t, 22, 55, 50, 13, (196, 128, 84), 3)
    poser(t, np.hypot((t.x - 43) / 12, (t.y - 48) / 7) < 1, np.array((166, 102, 70.)) * (1.0 - 0.02 * (t.y - 44))[..., None])
    poser(t, np.hypot((t.x - 43) / 10, (t.y - 45.4) / 4.4) < 1, np.array((206, 168, 62.)) * (0.94 + 0.3 * (t.x + t.y < 86))[..., None])
    for i, (x, y) in enumerate(((31, 56), (37, 57), (50, 56))):
        poser(t, np.hypot((t.x - x) / 3.4, (t.y - y) / 2.8) < 1, np.array(((92, 108, 62), (74, 66, 82), (108, 122, 70))[i], float) * (1.0 + 0.4 * (t.x + t.y < x + y - 2))[..., None])
    poser(t, np.hypot((t.x - 44 - (t.y - 55) * 0.9) / 5.4, (t.y - 55) / 1.8) < 1, np.array((112, 134, 96.)) * np.ones(t.x.shape)[..., None])
    return Y._objet(t)


def vin():
    """Une amphore de vin bouchée de cire, un gobelet plein et une grappe."""
    t = Iso(60, 60, 0, 0)
    x, y = _amphore(t, 21, 55, 48, 13, (170, 100, 72), 7)
    poser(t, np.hypot((t.x - x) / 5.4, (t.y - y) / 3.2) < 1, np.array((120, 46, 48.)) * np.ones(t.x.shape)[..., None])
    z = (56 - t.y) / 17
    larg = np.interp(z, (0, 0.12, 0.3, 1), (6, 3.2, 5.5, 8))
    poser(t, (z >= 0) & (z <= 1) & (np.abs(t.x - 41) < larg), np.array((198, 134, 90.)) * (1.06 - 0.03 * (t.x - 36))[..., None])
    poser(t, np.hypot((t.x - 41) / 8, (t.y - 39) / 3) < 1, np.array((208, 146, 100.)) * np.ones(t.x.shape)[..., None])
    poser(t, np.hypot((t.x - 41) / 6.4, (t.y - 39.4) / 2.1) < 1, np.array((112, 36, 58.)) * np.ones(t.x.shape)[..., None])
    for i, (gx, gy) in enumerate(((50, 46), (54, 47), (48, 50), (52, 50), (56, 51), (50, 54), (54, 54.5), (52, 57))):
        poser(t, np.hypot(t.x - gx, t.y - gy) < 2.7, np.array(((104, 62, 108), (86, 50, 94))[i % 2], float) * (1.0 + 0.5 * (t.x + t.y < gx + gy - 2))[..., None])
    return Y._objet(t)


def fromage():
    """Une tomme entamée, sa croûte dorée, la part coupée devant, sur une claie de jonc."""
    t = Iso(64, 46, 0, 0)
    poser(t, np.hypot((t.x - 32) / 30, (t.y - 33) / 12) < 1, np.array((176, 146, 92.)) * np.where(np.floor((t.x + t.y * 2) / 4) % 2 == 0, 1.0, 0.8)[..., None])
    haut = np.hypot((t.x - 29) / 21, (t.y - 17) / 9.5) < 1
    flanc = (np.abs(t.x - 29) < 21) & (t.y >= 17) & (np.hypot((t.x - 29) / 21, (t.y - 30) / 9.5) < 1) | (np.abs(t.x - 29) < 21) & (t.y >= 17) & (t.y < 30)
    poser(t, flanc, np.array((198, 150, 84.)) * (1.06 - 0.012 * (t.x - 8) + 0.16 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 5))[..., None])
    poser(t, haut, np.array((222, 184, 118.)) * (0.95 + 0.12 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 6))[..., None])
    a = np.arctan2((t.y - 17) / 9.5, (t.x - 29) / 21)
    part = (a > 0.12) & (a < 1.0)
    pate = np.array((240, 220, 168.))
    vide = part & (haut | flanc) & (t.x > 29)
    poser(t, vide & (t.y < 17 + (t.x - 29) * 0.62 + 12), pate * (0.94 + 0.1 * (_bruit(np.floor(t.x / 2), np.floor(t.y / 2), 9) > 0.8))[..., None])
    for x, y, r in ((36, 25, 1.5), (41, 29, 1.2), (34, 31, 1.1)):
        t.c[np.hypot(t.x - x, t.y - y) < r] = (206, 176, 118)
    poser(t, B._polygone(t, [(40, 36), (60, 31), (57, 41), (44, 43)]), pate * np.ones(t.x.shape)[..., None])
    poser(t, B._polygone(t, [(58, 30), (62, 32), (59, 42), (56, 41)]), np.array((190, 142, 80.)) * np.ones(t.x.shape)[..., None])
    return Y._objet(t)


def sel():
    """Le pain de sel démoulé, blanc et grenu, son moule de terre cassé en deux et le tas qui s'égrène (briquetage)."""
    t = Iso(60, 48, 0, 0)
    tas = (t.y > 45 - 15 * np.exp(-((t.x - 38) / 13) ** 2) - 1.5 * np.sin(t.x * 0.9)) & (t.y < 45) & (np.abs(t.x - 36) < 23)
    B._vol(t, tas, (222, 222, 226), 3, 0.7)
    z = (43 - t.y) / 38
    pain = (z > 0) & (z < 1) & (np.abs(t.x - 20) < np.interp(z, (0, 1), (11, 5.5)))
    B._vol(t, pain, (234, 232, 230), 5, 0.8)
    t.c[pain & (_bruit(np.floor(t.x / 2), np.floor(t.y / 2), 6) > 0.8)] = (196, 202, 214)
    for k, (pts) in enumerate(([(2, 44), (4, 30), (11, 27), (13, 34), (16, 45)], [(44, 45), (47, 34), (57, 31), (58, 40), (55, 46)])):
        m = B._polygone(t, pts)
        poser(t, m, np.array((184, 104, 72.)) * (0.86 + 0.3 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 8 + k))[..., None])
    grains = (t.y > 42) & (t.y < 47) & (_bruit(np.floor(t.x / 2), np.floor(t.y / 2), 12) > 0.82)
    poser(t, grains, np.array((226, 226, 230.)) * np.ones(t.x.shape)[..., None], None)
    return Y._objet(t)


def papyrus():
    """Une botte de tiges coupées, vertes et triangulaires, liée ; les ombelles dépassent en plumeaux."""
    t = Iso(56, 60, 0, 0)
    for i in range(11):
        f = (i - 5) / 5.0
        x1, y1 = 28 + f * 17, 17 + 8 * f * f + (i % 3) * 2
        for k in range(13):
            a = -np.pi / 2 + f * 0.7 + (k - 6) * 0.19
            poser(t, M._segment(t.x, t.y, (x1, y1, x1 + 10 * np.cos(a), y1 + 10 * np.sin(a))) < 0.62, np.array(((132, 152, 74), (164, 176, 96))[k % 2], float) * np.ones(t.x.shape)[..., None], None)
        poser(t, M._segment(t.x, t.y, (28 + f * 8, 57 - 3 * f * f, x1, y1)) < 1.7, np.array(((96, 132, 70), (122, 156, 84), (80, 112, 62))[i % 3], float) * np.ones(t.x.shape)[..., None])
        t.c[np.hypot(t.x - 28 - f * 8, t.y - 56 + 3 * f * f) < 1.5] = (220, 216, 172)
    poser(t, (np.abs(t.y - 42) < 2.6) & (np.abs(t.x - 28) < 12), np.array((156, 112, 70.)) * np.where(np.floor(t.x + t.y) % 3 == 0, 1.3, 0.9)[..., None])
    return Y._objet(t)


def rouleau_papyrus():
    """Un rouleau déplié à demi : les fibres croisées, des colonnes d'encre noire et une ligne rouge, le calame posé."""
    t = Iso(66, 44, 0, 0)
    for x0 in (9, 57):
        poser(t, (np.abs(t.x - x0) < 6.5) & (t.y > 6) & (t.y < 38), np.array((196, 164, 106.)) * (1.18 - 0.09 * np.abs(t.x - x0 + 2))[..., None])
        poser(t, np.hypot((t.x - x0) / 6.5, (t.y - 6) / 2.8) < 1, np.array((226, 200, 146.)) * np.where(np.floor(np.hypot((t.x - x0) / 1.0, (t.y - 6) / 0.43) / 1.7) % 2 == 0, 1.0, 0.66)[..., None])
    page = (t.x > 15) & (t.x < 51) & (t.y > 8 + 1.5 * np.sin((t.x - 15) / 36 * np.pi)) & (t.y < 36 + 1.5 * np.sin((t.x - 15) / 36 * np.pi))
    poser(t, page, np.array((224, 200, 150.)) * (0.96 + 0.05 * (np.floor(t.x) % 3 == 0) - 0.05 * (np.floor(t.y) % 4 == 0))[..., None])
    for c, x0 in enumerate((19, 31, 42)):
        for y in range(13, 34, 3):
            l = 8 - (3 if y > 29 else (y * 7 + c) % 3)
            t.c[(t.x >= x0) & (t.x < x0 + l) & (np.floor(t.y) == y) & (_bruit(np.floor(t.x / 2), y, c) > 0.18)] = (154, 58, 44) if y == 13 else (58, 46, 48)
    poser(t, M._segment(t.x, t.y, (24, 42, 56, 33)) < 1.2, np.array((126, 96, 58.)) * np.ones(t.x.shape)[..., None])
    return Y._objet(t)


def pain_de_singe():
    """Le fruit du baobab : une gousse de velours brun-vert, une autre ouverte sur sa pulpe blanche et ses graines."""
    t = Iso(60, 50, 0, 0)
    d = np.array(((0.86, 0.5), (-0.5, 0.86)))
    p = (t.x - 21) * d[0, 0] + (t.y - 19) * d[0, 1]
    q = (t.x - 21) * d[1, 0] + (t.y - 19) * d[1, 1]
    B._vol(t, np.hypot(p / 20, q / 11) < 1, (138, 130, 84), 4, 0.8)
    poser(t, M._segment(t.x, t.y, (4, 9, 1, 3)) < 1.3, np.array((112, 82, 58.)) * np.ones(t.x.shape)[..., None])
    B._vol(t, np.hypot((t.x - 41) / 16, (t.y - 36) / 11) < 1, (116, 104, 70), 6, 0.6)
    poser(t, np.hypot((t.x - 41) / 13, (t.y - 34.5) / 8) < 1, np.array((236, 224, 200.)) * (0.94 + 0.1 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 7))[..., None])
    for x, y in ((34, 33), (39, 37), (43, 32), (47, 36), (38, 30), (50, 32), (43, 39)):
        poser(t, np.hypot((t.x - x) / 2.4, (t.y - y) / 1.8) < 1, np.array((104, 62, 48.)) * (1 + 0.4 * (t.x + t.y < x + y - 1))[..., None])
    return Y._objet(t)


def perche():
    """Trois longues perches droites, écorcées, le fil du bois visible ; un nœud, les bouts clairs."""
    t = Iso(64, 58, 0, 0)
    for i, (x0, y0, x1, y1) in enumerate(((5, 53, 50, 5), (12, 55, 57, 9), (21, 55, 61, 17))):
        d = M._segment(t.x, t.y, (x0, y0, x1, y1))
        cote = ((t.x - x0) * (y1 - y0) - (t.y - y0) * (x1 - x0)) / np.hypot(x1 - x0, y1 - y0)
        poser(t, d < 2.8, np.array(((206, 160, 104), (184, 136, 86), (214, 174, 120))[i], float) * (1.0 - 0.09 * np.clip(cote * -1, -2.8, 2.8) + 0.1 * (_bruit(np.floor((t.x - t.y) / 9), i, 3) > 0.6))[..., None])
        poser(t, np.hypot(t.x - x0, t.y - y0) < 2.5, np.array((232, 204, 152.)) * np.ones(t.x.shape)[..., None])
    t.c[np.hypot(t.x - 33, t.y - 33) < 1.6] = (128, 86, 56)
    return Y._objet(t)


def hache_cuivre():
    """Une lame de cuivre martelée, plate et évasée, prise dans un manche d'if coudé, ligaturée de cuir (celle d'Ötzi)."""
    t = Iso(56, 64, 0, 0)
    for x0, y0, x1, y1, r in ((14, 58, 33, 17, 2.8), (33, 17, 41, 21, 3.4)):
        d = M._segment(t.x, t.y, (x0, y0, x1, y1))
        haut = np.clip((x0 + (t.y - y0) * (x1 - x0) / (y1 - y0) - t.x) / r, -1, 1)
        poser(t, d < r, np.array((158, 112, 72.)) * (0.9 + 0.24 * haut + 0.14 * _bruit(np.floor(t.x / 2), np.floor(t.y / 5), 4))[..., None])
    k = (t.x - 38) / 13                              # la lame s'évase vers le tranchant
    lame = (k > 0) & (k < 1 - 0.0016 * (t.y - 23) ** 2) & (np.abs(t.y - 21 - 3 * k) < 3.6 + 6.0 * np.clip(k, 0, 1) ** 1.7)
    c = np.array((196, 112, 74.)) * (1.12 - 0.022 * (t.y - 12) + 0.10 * _bruit(np.floor(t.x / 3), np.floor(t.y / 3), 9))[..., None]
    poser(t, lame, np.clip(c, 0, 255))
    t.c[lame & (k > 0.82)] = (236, 176, 132)
    lien = (np.hypot((t.x - 38) / 5, (t.y - 20.5) / 6) < 1)
    poser(t, lien, np.where((np.floor((t.x + t.y * 0.7) / 2) % 2 == 0)[..., None], (112, 78, 54.), (150, 108, 74.)))
    return Y._objet(t)


def plume():
    """Trois rémiges barrées, posées en éventail."""
    t = Iso(60, 52, 0, 0)
    for i, (x0, y0, a, l) in enumerate(((20, 44, -76, 38), (22, 45, -48, 40), (25, 46, -20, 36))):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        u, v = (t.x - x0) * c + (t.y - y0) * s, -(t.x - x0) * s + (t.y - y0) * c
        k = u / l
        v = v - 3 * k * k
        large = 5.4 * np.clip(np.sin(np.clip(k - 0.16, 0, 1) / 0.86 * np.pi), 0, 1) ** 0.6
        m = (k > 0.16) & (k < 1) & (np.abs(v) < large)
        barre = np.floor((u + np.abs(v) * 0.8) / 4.2) % 2 == 0
        col = np.where(barre[..., None], ((196, 172, 140.), (222, 206, 180.), (176, 150, 120.))[i], ((120, 92, 72.), (150, 122, 96.), (98, 76, 64.))[i])
        poser(t, m, col * (1.06 - 0.16 * (v > 0))[..., None])
        poser(t, (k > 0) & (k < 0.97) & (np.abs(v) < 0.9), np.broadcast_to(np.array((236, 224, 200.)), t.c.shape), None)
    return Y._objet(t)


def plume_seule(angle):
    """Une plume au sol, 20 x 20 pixels fins."""
    im = Image.new("RGBA", (20, 20))
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    for y in range(20):
        for x in range(20):
            u, v = (x - 9.5) * c + (y - 12) * s + 8, -(x - 9.5) * s + (y - 12) * c
            large = 2.7 * np.sin(np.clip((u - 2) / 14, 0, 1) * np.pi) ** 0.6
            if 0 <= u < 16 and abs(v) < 0.6:
                im.putpixel((x, y), (232, 216, 192, 255))
            elif u > 2 and abs(v) < large:
                im.putpixel((x, y), ((108, 102, 96, 255) if int(u) % 5 < 2 else (184, 175, 162, 255)) if v < 0 else (74, 70, 68, 255) if int(u) % 5 < 2 else (146, 138, 128, 255))
    return im


def _poule(t, x, y, k, teinte, crete=True, sens=1):
    """Une poule de profil : corps en goutte, queue dressée, crête et barbillon."""
    X, Z = (t.x - x) / k * sens, (t.y - y) / k
    corps = np.hypot(X / 9, (Z + 9) / 6.6) < 1
    queue = (X < -4) & (X > -13) & (Z < -9 - (X + 4) * 0.1) & (Z > -9 + (X + 4) * 1.25)
    cou = np.hypot((X - 7 - (Z + 14) * -0.25) / 3.4, (Z + 14) / 6) < 1
    tete = np.hypot((X - 9) / 3.4, (Z + 19) / 3.2) < 1
    m = corps | queue | cou | tete
    for px in (-1.5, 2.5):
        poser(t, (np.abs(X - px) < 0.8) & (Z > -4) & (Z < 0.3) | (np.abs(Z) < 0.6) & (X > px - 1) & (X < px + 2.6), np.broadcast_to(np.array((206, 152, 82.)), t.c.shape), None)
    poser(t, m, np.array(teinte, float) * (1.0 - 0.035 * (Z + 12) + 0.16 * (_bruit(np.floor(X / 2), np.floor(Z / 1.6), 6) - 0.5))[..., None])
    aile = np.hypot((X + 1) / 5.6, (Z + 9.4) / 3.6) < 1
    t.c[aile] *= 0.84
    t.c[aile & (np.floor(Z / 1.4 + X / 6) % 2 == 0)] *= 0.88
    t.c[queue] *= 0.7
    if crete:
        poser(t, (np.hypot((X - 8.6) / 2.6, (Z + 22.6) / 1.7) < 1) | (np.hypot((X - 11.6) / 1.1, (Z + 16) / 1.7) < 1), np.broadcast_to(np.array((178, 58, 52.)), t.c.shape), None)
    poser(t, (X > 11.6) & (X < 14.6) & (np.abs(Z + 19) < 1.5 - (X - 11.6) * 0.45), np.broadcast_to(np.array((222, 172, 92.)), t.c.shape), None)
    t.c[np.hypot(X - 10, Z + 19.6) < 0.8] = (34, 24, 26)


def poule():
    """Une poule rousse et une blanche, telles qu'un marchand les vend."""
    t = Iso(64, 58, 0, 0)
    _poule(t, 42, 44, 1.25, (226, 210, 180), sens=-1)
    _poule(t, 24, 52, 1.5, (172, 104, 62))
    return Y._objet(t)


def oeuf():
    """Trois œufs dans un creux de paille."""
    t = Iso(60, 44, 0, 0)
    r = np.hypot((t.x - 30) / 26, (t.y - 30) / 12) < 1 + 0.08 * np.sin(np.arctan2(t.y - 30, t.x - 30) * 13)
    poser(t, r, np.array((186, 148, 88.)) * (0.72 + 0.5 * _bruit(np.floor((t.x + t.y) / 2), np.floor((t.x - t.y) / 5), 3))[..., None])
    for x, y, c in ((22, 24, (226, 196, 160)), (39, 25, (238, 222, 198)), (30, 29, (206, 160, 122))):
        v = (t.y - y) / 10
        m = np.hypot((t.x - x) / (7.4 + v * 1.2), v) < 1
        poser(t, m, np.array(c, float) * np.clip(1.08 - 0.20 * np.hypot((t.x - x + 3) / 7, (t.y - y + 4) / 9) ** 1.6, 0.6, 1.1)[..., None])
    return Y._objet(t)


def _lingots(teintes, g, places, L=30, l=9, h=9):
    """Des saumons de métal coulés dans le sable : longs, bombés, au dessus grenu."""
    t = Iso(76, 60, 38, 26)
    for i, (u, v, z) in enumerate(places):
        cote = lambda a, b, i=i: np.array(teintes[0], float) * (0.9 + 0.25 * _bruit(np.floor(a / 2), np.floor(b / 2), g + i))[..., None]
        haut = lambda a, b, i=i: np.array(teintes[1], float) * np.where(_bruit(np.floor(a / 2), np.floor(b / 2), g + 9 + i) > 0.8, 0.8, 1.0)[..., None]
        t.boite(u, u + L, v, v + l, z, z + h, cote, haut)
        t.dessus(u + 3, u + L - 3, v + 2, v + l - 3, z + h, uni(teintes[2]))
    return Y._objet(t)


def fonte():
    """Des gueuses de fonte, sombres et grenues, telles qu'elles sortent du sable."""
    return _lingots(((62, 60, 66), (92, 90, 98), (116, 112, 116)), 3, ((-10, -8, 0), (-10, 3, 0), (-10, 14, 0), (-7, -2, 9), (-7, 9, 9)))


def plomb():
    """Trois saumons de plomb, courts, gris bleu, un bout frais qui brille."""
    return _lingots(((96, 104, 122), (136, 146, 164), (176, 186, 200)), 8, ((-8, -5, 0), (-8, 8, 0), (-5, 1, 8)), 24, 11, 8)


def coton():
    """Une branche de cotonnier : quatre capsules éclatées, leur bourre blanche, l'étoile brune des coques."""
    t = Iso(60, 60, 0, 0)
    for p in ((30, 58, 28, 30), (28, 40, 14, 26), (29, 44, 45, 28), (28, 32, 31, 14)):
        poser(t, M._segment(t.x, t.y, p) < 1.3, np.array((112, 78, 54.)) * np.ones(t.x.shape)[..., None])
    for i, (x, y, r) in enumerate(((31, 14, 9.5), (13, 24, 9), (46, 27, 9), (28, 36, 8))):
        for k in range(5):
            a = np.pi * (0.1 + 0.2 * k)
            poser(t, M._segment(t.x, t.y, (x, y + 2, x + (r + 3) * np.cos(a), y + 2 + (r + 1) * np.sin(a))) < 1.9, np.array((132, 94, 62.)) * np.ones(t.x.shape)[..., None])
        m = np.zeros(t.x.shape, bool)
        for k in range(4):
            a = k * np.pi / 2 + 0.5 + i
            m |= np.hypot(t.x - x - 0.42 * r * np.cos(a), t.y - y - 0.36 * r * np.sin(a)) < r * 0.62
        B._vol(t, m, (236, 234, 230), 20 + i, 0.6)
    return Y._objet(t)


def poulailler():
    """Une cabane de clayonnage sur quatre pieux, à l'abri du renard, son échelle, un toit de chaume, des poules devant."""
    t = Iso(148, 116, 62, 70)
    bois = B.planches((132, 94, 64), 5, 3)
    clayon = lambda a, b: np.array((168, 128, 82.)) * np.where((np.floor(a / 3) + np.floor(b / 2.2)) % 2 == 0, 1.0, 0.76)[..., None] * (1 - 0.3 * (np.floor(b / 2.2 + 0.5) % 1))[..., None]
    t.boite(-8, 52, -2, 50, 0, 1, uni((146, 122, 90)), Y.terre(6, (150, 126, 94)))
    for u, v in ((4, 4), (34, 4), (4, 24), (34, 24)):
        t.boite(u, u + 3, v, v + 3, 1, 14, bois, bois)
    t.boite(2, 39, 2, 29, 14, 32, clayon, bois)
    t.boite(16, 25, 28.4, 29.6, 14, 25, uni((52, 38, 36)), bois)
    M.pente_v(t, -2, 36, -2, 43, 46, 17, couverture("chaume", 5), 1.0)
    for k in range(7):
        t.boite(17 + 0.2 * k, 24, 30 + k * 2.2, 31.2 + k * 2.2, 13 - k * 2.0, 14 - k * 2.0, bois, bois)
    x, y = t.cx, t.cy
    _poule(t, x - 26, y + 34, 0.72, (172, 104, 62))
    _poule(t, x + 34, y + 22, 0.72, (226, 210, 180), sens=-1)
    _poule(t, x + 8, y + 40, 0.66, (112, 78, 62))
    return t


def pressoir():
    """Le pressoir à levier : le grand tronc calé dans le mur, chargé de pierres au bout, écrase une pile de cabas
    sur sa pierre à rigole ; le jus coule dans une jarre enterrée. Un auvent de perches, une meule à olives."""
    t = Iso(180, 130, 76, 70)
    bois, sombre = B.planches((132, 94, 64), 5, 3), B.planches((106, 74, 52), 5, 3)
    t.boite(-4, 66, -4, 48, 0, 2, uni((150, 132, 110)), Y.terre(6, (146, 124, 100)))
    t.boite(0, 7, 2, 36, 2, 40, pierres((168, 156, 142), 6), uni((180, 168, 152)))             # le mur où se cale le tronc
    Y.tour(t, 28, 20, 13, 2, 8, pierres((176, 166, 152), 5))                                  # la pierre à rigole
    Y.dessus_rond(t, 28, 20, 13, 8, uni((192, 182, 166)))
    Y.dessus_rond(t, 28, 20, 11, 8.1, uni((120, 64, 66)))
    for k in range(5):                                                                          # les cabas de jonc tressé
        Y.tour(t, 28, 20, 9, 8 + k * 3, 11 + k * 3, uni(((176, 146, 88), (154, 124, 74))[k % 2]))
    Y.dessus_rond(t, 28, 20, 9, 23, uni((184, 152, 94)))
    Y.tour(t, 28, 20, 7, 23, 26, bois)
    Y.dessus_rond(t, 28, 20, 7, 26, uni((156, 114, 78)))
    t.boite(5, 74, 17, 23, 26, 32, bois, bois)                                                  # le levier
    for u in (58, 67):                                                                          # les pierres qui le tirent
        t.boite(u, u + 1.4, 22, 23.4, 14, 26, uni((206, 178, 128)), uni((206, 178, 128)))
        t.boite(u - 3, u + 4, 17, 24, 6, 15, pierres((150, 146, 142), 9), uni((166, 160, 154)))
    Y.tour(t, 42, 36, 6, 2, 5, uni((186, 116, 78)))                                            # la jarre enterrée
    Y.dessus_rond(t, 42, 36, 6, 5, uni((198, 128, 88)))
    Y.dessus_rond(t, 42, 36, 4.2, 5.1, uni((198, 160, 66)))
    t.boite(35, 42, 27, 30, 6, 7.6, uni((176, 166, 152)), uni((192, 182, 166)))
    Y.tour(t, 12, 42, 7, 2, 6, pierres((160, 152, 146), 4))                                    # la meule à olives
    Y.dessus_rond(t, 12, 42, 7, 6, uni((178, 170, 160)))
    Y.dessus_rond(t, 12, 42, 5, 6.1, uni((84, 78, 74)))
    x, y = t.cx + 58 - 44, t.cy + 51 - 2
    _amphore(t, x, y, 26, 7, (190, 120, 80), 4)
    _amphore(t, x + 13, y + 2, 24, 6.6, (170, 102, 72), 5)
    return t


BATIMENTS = {"forge": forge, "tombe_ocre": tombe_ocre, "jarres_eau": jarres_eau, "pressoir": pressoir, "poulailler": poulailler}


def cheval():
    """Un cheval sans harnais : le premier dessin de la bête née à l'enclos (outils/assets_elevage.py)."""
    im = Image.open(os.path.join(ASSETS, "sprites/elevage/cheval_domestique_bai.png")).convert("RGBA")
    c = json.load(open(os.path.join(ASSETS, "../data/objets/elevage.json"), encoding="utf-8"))
    cadre = next(o for o in c["objets"] if o["id"] == "cheval_domestique")["sprite"]["cadre"]
    im = im.crop((0, 0, cadre[0] * 2, cadre[1] * 2))
    return CV.permis(im.crop(im.getbbox()))


OBJETS = {"laine": laine, "charbon_bois": charbon_bois, "cheval": cheval, "pyrite": pyrite, "lin": lin,
          "huile": huile, "vin": vin, "fromage": fromage, "sel": sel, "papyrus": papyrus, "rouleau_papyrus": rouleau_papyrus,
          "pain_de_singe": pain_de_singe, "perche": perche, "hache_cuivre": hache_cuivre, "plume": plume, "poule": poule, "oeuf": oeuf, "fonte": fonte, "plomb": plomb, "coton": coton}


def main(noms):
    ecrits = []
    for nom, f in BATIMENTS.items():
        if not noms or nom in noms:
            rel = "%s/%s.png" % ("sprites/camp" if nom in PREHISTOIRE else DOSSIER, nom)
            im = image(f)
            im.save(os.path.join(ASSETS, rel))
            ecrits.append(rel)
            print(nom, "cadre", [im.width // 2, im.height // 2])
    for nom, f in OBJETS.items():
        if not noms or nom in noms:
            im = f()
            for i, x in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
                rel = "props/atelier/%s_%d.png" % (nom, i)
                B.piece(x).save(os.path.join(ASSETS, rel))
                ecrits.append(rel)
            if nom == "pyrite":                          # la même au sol, plus petite, trois cailloux différents
                petit = Image.open(os.path.join(ASSETS, "props/atelier/pyrite_0.png")).convert("RGBA")
                petit = DO.reduire(DO.sans_ombre(petit), 26)
                for i, x in enumerate((petit, petit.transpose(Image.FLIP_LEFT_RIGHT), petit.rotate(18, Image.NEAREST))):
                    c = Image.new("RGBA", (32, 32))
                    x = x.crop(x.getbbox())
                    c.paste(x, ((32 - x.width) // 2, 31 - x.height), x)
                    rel = "sprites/props/pyrite_sol_%d.png" % (i + 1)
                    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
                    c.save(os.path.join(ASSETS, rel))
                    ecrits.append(rel)
            if nom == "plume":                           # tombée dans l'herbe : une seule, petite
                for i, im2 in enumerate((plume_seule(-24), plume_seule(-150))):
                    rel = "props/plume_sol_%d.png" % (i + 1)
                    im2.save(os.path.join(ASSETS, rel))
                    ecrits.append(rel)
            p = DO.sans_ombre(Image.open(os.path.join(ASSETS, "props/atelier/%s_0.png" % nom)))
            for rel, x in (("ui/objets/%s.png", DO.centrer(p)), ("ui/objets/sac/%s.png", DO.centrer(DO.reduire(p, DO.SAC), DO.SAC)),
                           ("ui/ressources/%s.png", DO.centrer(DO.reduire(p, DO.ICONE), DO.ICONE))):
                x.save(os.path.join(ASSETS, rel % nom))
                ecrits.append(rel % nom)
    palettes = [AQ.PAL_PL, AQ.AB.PAL_ANTIQ]              # déclarées aux palettes de l'âge (tests/test_assets.gd)
    if any("cheval" in x for x in ecrits):
        palettes.append(os.path.join(CV.PALETTES, "prehistoire_pixellab.json"))
    for f in palettes:
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] += [x for x in ecrits if x not in d["assets"]]
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=1 if "prehistoire" in f else 2) + "\n")


def image(f):
    Y.DESSINS["_"] = f
    try:
        return Y.dessiner("_")
    finally:
        del Y.DESSINS["_"]


def planche(sortie):
    p = Image.new("RGB", (620, 260), (104, 122, 74))
    x = 8
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    temoin = Image.open(os.path.join(ASSETS, "sprites/medieval/draperie.png")).convert("RGBA")
    for im in [temoin, image(forge), heros] + [f() for f in OBJETS.values()]:
        p.paste(im, (x, 180 - im.height), im)
        x += im.width + 10
    p.resize((1240, 520), Image.NEAREST).save(sortie)


if __name__ == "__main__":
    a = sys.argv[1:]
    planche(a[1]) if a and a[0] == "--planche" else main(a)
