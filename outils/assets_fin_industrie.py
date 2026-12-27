#!/usr/bin/env python3
"""Seconde moitié de la révolution industrielle (docs/industriel.md) : aciérie, hôpital, cabinet de physique,
bureau du télégraphe et ses poteaux, puits de pétrole, halle aux dynamos ; acier et pétrole.

Même moteur, même échelle et même palette que outils/assets_industrie.py, qui dessine et range le tout
(DESSINS, pieces) : rien à lancer ici, sinon une planche pour regarder.

Usage : python3 outils/assets_fin_industrie.py sortie.png [noms]
"""
import sys

import numpy as np

import assets_age_bronze as B
import assets_maisons_medievales as M
from assets_age_bronze import Iso, _bruit, planches, uni

CREME, VERRE, LAITON, VERT = (222, 210, 184), (106, 126, 146), (186, 146, 86), (66, 92, 88)


def I():
    """outils/assets_industrie.py, qui importe déjà ce module."""
    import assets_industrie
    return assets_industrie


def vitrage(pas=8, haut=9, teinte=(104, 122, 136), g=4, lit=False):
    """Verrière à petits bois de fer."""
    t = np.array((214, 196, 146) if lit else teinte, float)

    def f(u, z):
        c = t * (0.84 + 0.3 * _bruit(np.floor(u / pas), np.floor(z / haut), g))[..., None]
        return np.where(((u % pas < 1.2) | (z % haut < 1.2))[..., None], np.array((62, 74, 82.)), c)
    return f


def arcade(t, face, plan, a, r, haut, peindre, cadre=None, z0=0, marge=3):
    """Baie en plein cintre centrée en a, sur le mur de gauche ou de droite."""
    w, z = (M.plan_g if face == "g" else M.plan_d)(t, plan)
    z = z - z0

    def forme(q):
        return (np.abs(w - a) < q) & (z >= 0) & ((z < haut) | (np.hypot(w - a, z - haut) < q))
    if cadre is not None:
        t._poser(forme(r + marge), np.array(cadre, float))
    m = forme(r)
    t._poser(m, peindre(w - a + r, z))
    return m, w - a, z


def acierie():
    """Aciérie Bessemer : halle de brique ouverte, convertisseur basculé dans sa lueur, cheminée, lingots."""
    k = I()
    t = Iso(320, 320, 138, 190)
    U, V, H = 136, 70, 64
    fum = k.cheminee_usine(t, 22, -14, 150, 11, k.SOMBRE, 91)
    k.cheminee_usine(t, 60, -14, 104, 9, k.BRUNE, 92)
    t.boite(-2, U + 2, -2, V + 2, 0, 6, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 6, H, k.brique(k.SOMBRE, 93, 0.4))
    t.droite(U, 0, V, 6, H, k.brique(k.SOMBRE, 94, 0.4))
    for a in (2, 24, 46, 88, 112, 128):
        t.gauche(V, a, a + 6, 6, H, k.brique([c * 1.12 for c in k.SOMBRE], 95), False)
    for a in (0, 32, 64):
        t.droite(U, a, a + 6, 6, H, k.brique([c * 1.12 for c in k.SOMBRE], 96), False)
    # la grande baie : le noir de la halle, le convertisseur et sa coulée
    m, w, z = arcade(t, "g", V, 68, 27, 32, uni((36, 28, 36)), k.PIERRE)
    t._poser(m & (z < 5), np.array((92, 78, 78.)), False)
    for q in (-20, 20):                                                     # tourillons
        t._poser(m & (np.abs(w - q) < 2.6) & (z < 27), np.array((104, 104, 116.)), False)
    t._poser(m & (np.abs(z - 27) < 2) & (np.abs(w) < 20), np.array((132, 132, 142.)), False)
    b = np.deg2rad(28)
    a1, a2 = w * np.cos(b) + (z - 27) * np.sin(b), -w * np.sin(b) + (z - 27) * np.cos(b)
    r = np.where(a2 > 0, 11.5 - 0.42 * a2, 11.5 - 0.05 * a2 ** 2 * 0.8)
    poire = m & (np.abs(a1) < r) & (a2 > -12) & (a2 < 15)
    t._poser(poire, k.tole((112, 112, 124), 5, 7)(a1 + 40, a2 + 40) * (1.18 - 0.5 * np.clip(a1 / 12 + 0.4, 0, 1))[..., None], False)
    t._poser(poire & (np.abs(a2 - 1) < 1.6), np.array((72, 70, 82.)), False)
    gueule = m & (np.hypot((a1) / 6, (a2 - 15) / 2.6) < 1)
    t._poser(gueule, np.array((246, 214, 140.)), False)
    gerbe = m & (a2 > 14) & (np.abs(a1) < 2.5 + (a2 - 14) * 0.45) & (_bruit(np.floor(w), np.floor(z), 6) > 0.3 + (a2 - 14) * 0.018)
    t._poser(gerbe, np.where((np.abs(a1) < 2.5 + (a2 - 14) * 0.14)[..., None], np.array((246, 214, 140.)), np.array((222, 150, 74.))), False)
    t._poser(m & (z < 9) & (z > 4) & (np.abs(w - 15) < 7), np.array((86, 80, 90.)), False)
    t._poser(m & (z < 9.5) & (z > 7) & (np.abs(w - 15) < 5.5), np.array((230, 160, 80.)), False)
    for a in (14, 36, 101, 121):
        arcade(t, "g", V, a, 5, 22, vitrage(5, 6), k.PIERRE, 16, 2)
    for a in (19, 51):
        arcade(t, "d", U, a, 8, 22, vitrage(5, 6), k.PIERRE, 14, 2)
    k.comble_v(t, U, V, H, 26, k.tole((96, 98, 112), 41, 14), k.brique(k.SOMBRE, 97, 0.4))
    # lanterneau d'aération
    t.boite(16, 120, 28, 42, H + 20, H + 34, lambda u, z: np.where((z % 4 < 1.6)[..., None], np.array((52, 48, 58.)), np.array((112, 110, 122.))), uni((112, 114, 128)))
    # lingots empilés et wagonnet
    for i, (u, v, z0) in enumerate(((104, 84, 0), (115, 84, 0), (126, 84, 0), (109, 84, 8), (120, 84, 8))):
        t.boite(u, u + 9, v, v + 20, z0, z0 + 7, uni((122, 126, 140), 5, 0.12), uni((168, 172, 184), 6, 0.1))
    k.tas(t, 96, 256, 25, 19, g=12)
    return M.peindre(t), fum


def hopital():
    """Hôpital du dix-neuvième siècle : pavillon de brique claire et de pierre, perron, fronton à croix, lanterne."""
    k = I()
    t = Iso(320, 300, 134, 178)
    U, V, H = 140, 58, 76
    mur, mur2 = k.brique(k.BLONDE, 101), k.brique(k.BLONDE, 102)
    t.boite(-2, U + 2, -2, V + 2, 0, 7, M.pierres(k.PIERRE, 32), uni((190, 180, 166)))
    t.gauche(V, 0, U, 7, H, mur)
    t.droite(U, 0, V, 7, H, mur2)
    for z in (41, H - 5):
        t.gauche(V, 0, U, z, z + 3, uni(CREME), False)
        t.droite(U, 0, V, z, z + 3, uni(CREME), False)
    for a in (0, U - 6):
        t.gauche(V, a, a + 6, 7, H, M.pierres(CREME, 35), False)
    t.droite(U, V - 6, V, 7, H, M.pierres(CREME, 36), False)
    for a in (10, 28, 103, 121):
        for z in (14, 48):
            k.croisee(t, "g", V, a, z, 10, 21, linteau=CREME, lit=(a, z) == (103, 48))
    for a in (9, 33):
        for z in (14, 48):
            k.croisee(t, "d", U, a, z, 10, 21, linteau=CREME)
    k.comble_v(t, U, V, H, 26, M.couverture("ardoise", 42), mur2)
    # avant-corps à fronton
    v0 = V + 9
    t.boite(48, 94, V - 2, v0, 0, H + 4, uni(CREME, 5, 0.08), uni(CREME))
    M.pignon_g(t, v0, 46, 96, H + 4, 19, uni(CREME, 6, 0.08))
    M.pente_u(t, 71, 26, 20, v0 + 1, H + 24, 20, M.couverture("ardoise", 43), 0.86, garde=lambda u, v, z: v > v0 - 2)
    w, z = M.plan_g(t, v0)
    t._poser(np.hypot(w - 71, z - H - 11) < 6.5, np.array((236, 228, 206.)))
    t.c[((np.abs(w - 71) < 1.6) & (np.abs(z - H - 11) < 4.6)) | ((np.abs(z - H - 11) < 1.6) & (np.abs(w - 71) < 4.6))] = (150, 58, 56)
    for a in (52, 67, 82):
        k.croisee(t, "g", v0, a, 50, 9, 20, linteau=k.PIERRE)
    k.porte(t, v0, 71, 20, 34, (74, 100, 98), marches=False)
    for u in (54, 88):
        t.gauche(v0, u - 2, u + 2, 3, 44, uni((236, 226, 204)), False)
    for i in range(3):
        t.boite(56 - i * 3, 86 + i * 3, v0, v0 + 14 - (2 - i) * 4, 0, 7 - i * 2.3, uni((168, 158, 148)), uni((204, 194, 178)))
    # lanterne au faîte
    x, y = t.cx + 71 - V / 2, t.cy + (71 + V / 2) / 2 - H - 26
    k.cylindre(t, x, y + 4, 8, 8, 16, lambda u, z: np.where((u % 5 < 1.4)[..., None], np.array(CREME, float), np.array((92, 110, 128.))))
    m = (t.y <= y - 10) & (t.y > y - 22) & (np.abs(t.x - x) < 10 * np.sqrt(np.clip((t.y - y + 22) / 12, 0, 1)))
    t._poser(m, np.array((104, 146, 132.)) * (1.12 - 0.04 * (t.x - x))[..., None])
    k.souche(t, 14, 12, H + 12, lambda u, v: H + 26 - abs(v - 29) * 26 / 29)
    k.souche(t, 114, 12, H + 12, lambda u, v: H + 26 - abs(v - 29) * 26 / 29)
    for u, v in ((22, V + 10), (118, V + 10)):                                # buis en boule
        x, y = t.cx + u - v, t.cy + (u + v) / 2
        d = np.hypot((t.x - x) / 9, (t.y - y + 8) / 9.5)
        t._poser(d < 1, np.array((74, 104, 66.)) * (0.8 + 0.5 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 9) - 0.02 * (t.x - x + t.y - y))[..., None])
    return M.peindre(t)


def cabinet_physique():
    """Cabinet de physique : pavillon de pierre à grande verrière ; sur la table, une pile de disques, au toit un paratonnerre."""
    k = I()
    t = Iso(240, 270, 104, 172)
    U, V, H = 88, 66, 58
    p = M.pierres((198, 186, 166), 51)
    t.boite(-3, U + 3, -3, V + 3, 0, 6, M.pierres((150, 142, 136), 52), uni((176, 166, 152)))
    t.gauche(V, 0, U, 6, H, p)
    t.droite(U, 0, V, 6, H, M.pierres((198, 186, 166), 53))
    # la verrière et le banc d'expérience derrière
    m, w, z = arcade(t, "g", V, 60, 19, 20, uni((74, 84, 104)), CREME, 11)
    t._poser(m & (z < 9), np.array((112, 78, 56.)), False)
    t._poser(m & (np.abs(z - 9.5) < 1.2), np.array((168, 122, 84.)), False)
    colonne = m & (np.abs(w + 6) < 3.4) & (z > 10) & (z < 33)
    t._poser(colonne, np.where((np.floor(z / 2) % 3 == 0)[..., None], np.array((196, 128, 84.)), np.where((np.floor(z / 2) % 3 == 1)[..., None], np.array((176, 180, 192.)), np.array((92, 84, 96.)))), False)
    for q in (-10.5, -1.5):
        t._poser(m & (np.abs(w - q) < 0.8) & (z > 10) & (z < 35), np.array((206, 178, 118.)), False)
    t._poser(m & (np.abs(z - 35) < 1) & (np.abs(w + 6) < 5.5), np.array((206, 178, 118.)), False)
    ballon = m & (np.hypot(w - 9, z - 16) < 5.5)
    t._poser(ballon, np.array((150, 182, 186.)), False)
    t._poser(m & (np.abs(w - 9) < 1.2) & (z > 21) & (z < 27), np.array((150, 182, 186.)), False)
    t.c[m & (((w + 19) % 12.7 < 1.2) | (np.abs(z - 20) < 0.7))] = np.array(CREME)
    k.porte(t, V, 19, 17, 36, (96, 62, 58))
    for a in (10, 40):
        k.croisee(t, "d", U, a, 16, 13, 24, linteau=CREME)
    t.gauche(V, -2, U + 2, H - 5, H, uni(CREME))
    t.droite(U, -2, V + 2, H - 5, H, uni(CREME))
    # toit à quatre pentes et lanterneau vitré
    M.pente_v(t, V / 2, V / 2 + 3, -2, U + 2, H + 22, 23, M.couverture("ardoise", 54))
    M.pignon_d(t, U, 0, V, H, 22, M.pierres((198, 186, 166), 55))
    t.boite(24, 62, 25, 41, H + 16, H + 30, vitrage(6, 7), vitrage(7, 7, (132, 152, 160)))
    # paratonnerre, boule de cuivre et fil jusqu'à terre
    k.poutre(t, (78, 33, H + 20), (78, 33, H + 66), 2.0, (92, 84, 92))
    x, y = t.cx + 78 - 33, t.cy + (78 + 33) / 2 - H - 68
    t._poser(np.hypot(t.x - x, t.y - y) < 3.6, np.array((206, 146, 92.)))
    t._poser((np.abs(t.x - x) < 1.1) & (t.y < y) & (t.y > y - 11), np.array((206, 178, 118.)))
    k.poutre(t, (78, 33, H + 24), (U + 1, V - 6, H - 2), 1.3, (92, 84, 92))
    k.poutre(t, (U + 1, V - 6, H - 2), (U + 1, V - 6, 0), 1.3, (92, 84, 92))
    k.souche(t, 6, 12, H + 10, lambda u, v: H + 22 - abs(v - 33) * 22 / 33)
    return M.peindre(t)


def poteau(t, x, y, h=92, bras=3, k=None):
    """Poteau du télégraphe, pied en (x, y) : ses bras et leurs isolateurs de porcelaine."""
    lum = (1.16 - 0.24 * (t.x - x))[..., None]
    t._poser((np.abs(t.x - x) < 2.2) & (t.y <= y) & (t.y > y - h), np.array((128, 92, 66.)) * lum * (0.9 + 0.2 * _bruit(t.x, np.floor(t.y / 5), 4))[..., None])
    for i in range(bras):
        yb = y - h + 8 + i * 9
        t._poser((np.abs(t.x - x) < 13 - i * 1.5) & (np.abs(t.y - yb - (t.x - x) * 0.18) < 1.3), np.array((112, 78, 56.)))
        for q in (-11 + i * 1.5, -6, 6, 11 - i * 1.5):
            t._poser((np.abs(t.x - x - q) < 1.4) & (t.y < yb + q * 0.18 - 1) & (t.y > yb + q * 0.18 - 5.5), np.array((214, 222, 216.)))


def fil(t, a, b, creux=8, teinte=(66, 62, 72)):
    """Un fil tendu d'un point de l'image à l'autre."""
    (x0, y0), (x1, y1) = a, b
    q = np.clip((t.x - x0) / (x1 - x0), 0, 1)
    y = y0 + (y1 - y0) * q + creux * 4 * q * (1 - q)
    t._poser((t.x >= min(x0, x1)) & (t.x <= max(x0, x1)) & (np.abs(t.y - y) < 0.75), np.array(teinte, float), False)


def bureau_telegraphe():
    """Bureau du télégraphe : petite maison de brique à guichet et à cadran, son poteau et ses fils qui entrent sous le toit."""
    k = I()
    t = Iso(230, 260, 96, 172)
    U, V, H = 76, 54, 56
    t.boite(-2, U + 2, -2, V + 2, 0, 5, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 5, H, k.brique(k.ROUGE, 111, 0.1))
    t.droite(U, 0, V, 5, H, k.brique(k.ROUGE, 112, 0.1))
    for a in (0, U - 5):
        t.gauche(V, a, a + 5, 5, H, M.pierres(CREME, 113), False)
    k.porte(t, V, 17, 16, 35, VERT)
    # le guichet : large fenêtre, auvent rayé, enseigne au grand « fil »
    t.gauche(V, 33, 69, 12, 38, uni(CREME))
    t.gauche(V, 35, 67, 14, 36, lambda u, z: np.where(((u % 10.6 < 1.2) | (np.abs(z - 14) < 0.7))[..., None], np.array(VERT, float), np.array((206, 178, 118.)) * (0.8 + 0.3 * _bruit(np.floor(u / 5), np.floor(z / 7), 3))[..., None]))
    M.pente_v(t, V, 12, 32, 70, 47, 7, lambda u, z: np.where((np.floor(u / 5) % 2 == 0)[..., None], np.array((222, 210, 184.)), np.array((74, 104, 100.))))
    t.gauche(V, 30, 72, H - 9, H - 1, uni((54, 70, 84)))
    w, z = M.plan_g(t, V)
    t.c[(w > 33) & (w < 69) & (np.abs(z - H + 5) < 1.1) & ((np.floor(w / 2) % 7).astype(int) % 3 != 1)] = (222, 206, 170)      # points et traits
    k.croisee(t, "d", U, 9, 16, 10, 20)
    k.croisee(t, "d", U, 34, 16, 10, 20)
    sur = k.comble_v(t, U, V, H, 24, M.couverture("ardoise", 114), k.brique(k.ROUGE, 115, 0.1))
    k.souche(t, 10, 12, H + 12, sur)
    # le poteau, à droite, et ses fils
    x, y = t.cx + 88 - 40, t.cy + (88 + 40) / 2
    poteau(t, x + 26, y + 8, 128)
    xt, yt = t.cx + U - V / 2, t.cy + (U + V / 2) / 2 - H - 8
    for i in range(3):
        fil(t, (xt, yt + i * 5), (x + 26 - 11 + i * 2, y + 8 - 128 + 1 + i * 9), 5)
    t._poser(np.abs(t.x - xt) + np.abs(t.y - yt - 5) < 6, np.array((112, 78, 56.)))
    return M.peindre(t)


def puits_petrole(phase=0.0):
    """Puits de pétrole : tour de planches et de poutres, balancier qui pompe, machine à vapeur sous abri, tonneaux et cuve."""
    k = I()
    t = Iso(300, 320, 122, 196)
    b = np.sin(phase * 2 * np.pi)
    # sol noirci
    bord = B._bruit(np.floor(t.x / 3), np.floor(t.y / 3), 12)
    a, c = t.x - t.cx, 2 * (t.y - t.cy)
    u, v = (a + c) / 2, (c - a) / 2
    rive = np.minimum.reduce([u + 10, 130 - u, v + 6, 84 - v])
    t._poser(rive > 6 + 9 * bord, np.array((112, 88, 72.)) * (0.8 + 0.3 * bord)[..., None], False)
    t.piece[:] = 0
    # derrick : quatre jambes, ceintures, croix
    S, L = 176, 52
    x0, y0 = 4, 8

    def coin(i, z):
        q = z / S * 0.37
        p = ((0, 0), (1, 0), (1, 1), (0, 1))[i % 4]
        return (x0 + L * (q + p[0] * (1 - 2 * q)), y0 + L * (q + p[1] * (1 - 2 * q)), z)
    etages = [0, 40, 76, 108, 136, 158, S]
    for face in (0, 3, 1, 2):                                                 # le fond d'abord
        i, j = face, (face + 1) % 4
        loin = face in (0, 3)
        teinte = [c * (0.66 if loin else 1.0) for c in k.BOIS_CLAIR]
        for z0, z1 in zip(etages, etages[1:]):
            k.poutre(t, coin(i, z0), coin(j, z1), 2.4, teinte, 5)
            k.poutre(t, coin(j, z0), coin(i, z1), 2.4, teinte, 6)
            k.poutre(t, coin(i, z1), coin(j, z1), 3.4, teinte, 7)
    for i in (0, 1, 3, 2):
        k.poutre(t, coin(i, 0), coin(i, S), 5, k.BOIS, 8 + i)
    t.boite(x0 + L * 0.37 - 3, x0 + L * 0.63 + 3, y0 + L * 0.37 - 3, y0 + L * 0.63 + 3, S, S + 4, planches(k.BOIS, 11), planches(k.BOIS_CLAIR, 12))
    cu, cv = x0 + L / 2, y0 + L / 2
    k.roue(t, cu, cv, S + 10, 7, k.FONTE, 0.3, 4)
    # le tube de forage et la tige
    k.poutre(t, (cu, cv, 0), (cu, cv, 20), 6, (92, 92, 104))
    k.poutre(t, (cu, cv, 20), (cu, cv, 54 + 8 * b), 2, (62, 60, 72))
    # balancier porté par un poteau, machine sous l'abri
    pu = cu + 50
    # derrière lui, l'abri de la machine
    t.boite(pu + 10, pu + 48, cv - 34, cv - 6, 0, 34, planches(k.BOIS_CLAIR, 21), uni(k.BOIS))
    M.pignon_d(t, pu + 48, cv - 34, cv - 6, 34, 12, planches(k.BOIS_CLAIR, 22))
    M.pente_v(t, cv - 20, 17, pu + 8, pu + 51, 46, 13, k.tole((112, 106, 112), 23, 9))
    x, y = t.cx + (pu + 20) - (cv - 26), t.cy + (pu + 20 + cv - 26) / 2 - 36
    k.cylindre(t, x, y, 4.5, 4, 40, k.tole((78, 74, 84), 24, 9))
    fum = (x, y - 42)
    for q in (-6, 6):
        k.poutre(t, (pu + q, cv + 6, 0), (pu, cv, 50), 4, k.BOIS, 14)
    k.poutre(t, (cu, cv, 54 + 8 * b), (pu + 38, cv, 48 - 7 * b), 7, k.BOIS_CLAIR, 15)
    k.poutre(t, (cu, cv, 59 + 8 * b), (cu, cv, 48 + 8 * b), 7, k.BOIS, 16)
    k.poutre(t, (pu + 36, cv, 48 - 7 * b), (pu + 36 + 5 * np.cos(phase * 2 * np.pi), cv + 2, 20 - 6 * b), 3, k.FONTE)
    k.roue(t, pu + 36, cv + 4, 18, 14, k.FONTE, -phase * 2 * np.pi, 6, 4)
    # cuve de bois cerclée et tonneaux
    x, y = t.cx + 18 - 78, t.cy + (18 + 78) / 2
    haut = k.cylindre(t, x + 14, y - 2, 19, 18, 26, planches((132, 96, 68), 25, 5))
    t._poser(haut, np.array((52, 44, 52.)))
    for z in (5, 20):
        yy = y - 2 - z + 9.3 * np.sqrt(np.clip(1 - ((t.x - x - 14) / 18.6) ** 2, 0, 1))
        t.c[(np.abs(t.x - x - 14) < 18.6) & (np.abs(t.y - yy) < 1)] = (72, 70, 82)
    for u, v in ((52, 72), (64, 72), (58, 82), (72, 82)):
        x, y = t.cx + u - v, t.cy + (u + v) / 2
        haut = k.cylindre(t, x, y, 6.5, 6.5, 15, planches((72, 100, 128), 26, 4))
        t._poser(haut, np.array((104, 136, 158.)))
    t.herbe |= t.op & (t.piece == 0)                                          # le sol n'est jamais cerné
    return M.peindre(t), fum


def halle_dynamos():
    """Halle aux dynamos : grandes baies où tournent les machines, charpente de fer vitrée, deux lampes à arc sur leurs mâts."""
    k = I()
    t = Iso(320, 330, 134, 206)
    U, V, H = 128, 68, 60
    fum = k.cheminee_usine(t, 18, -14, 160, 11, k.ROUGE, 121)
    t.boite(-2, U + 2, -2, V + 2, 0, 6, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 6, H, k.brique(k.ROUGE, 122, 0.2))
    t.droite(U, 0, V, 6, H, k.brique(k.ROUGE, 123, 0.2))
    t.gauche(V, 0, U, H - 6, H - 2, uni(CREME), False)
    t.droite(U, 0, V, H - 6, H - 2, uni(CREME), False)
    lueur = lambda u, z: np.array((214, 196, 146.)) * (0.86 + 0.2 * _bruit(np.floor(u / 6), np.floor(z / 6), 5))[..., None]
    for n, a in enumerate((23, 105)):
        m, w, z = arcade(t, "g", V, a, 16, 26, lueur, CREME, 6)
        # la dynamo : socle, deux bobines, l'induit et son collecteur de cuivre
        t._poser(m & (z < 5) & (np.abs(w) < 13), np.array((74, 74, 86.)), False)
        for q in (-7, 7):
            t._poser(m & (np.abs(w - q) < 3.6) & (z >= 5) & (z < 24), np.where((np.floor(z / 2) % 2 == 0)[..., None], np.array((186, 120, 78.)), np.array((132, 80, 58.))), False)
        t._poser(m & (np.abs(z - 25.5) < 2.4) & (np.abs(w) < 11), np.array((92, 92, 106.)), False)
        t._poser(m & (np.hypot(w, z - 11) < 6), np.array((112, 114, 128.)), False)
        t._poser(m & (np.hypot(w, z - 11) < 3), np.array((206, 146, 92.)), False)
        t.c[m & ((np.abs(w) < 0.6) & (z > 27) | (np.abs(np.abs(w) - 8) < 0.6) & (z > 27) | (np.abs(z - 27.5) < 0.7))] = (62, 74, 82)
    k.porte(t, V, 64, 22, 36, VERT)
    for a in (17, 51):
        arcade(t, "d", U, a, 10, 24, vitrage(5, 7, lit=True), CREME, 10)
    # comble vitré au-dessus d'une ferme de fer
    d = V / 2
    M.pignon_d(t, U, 0, V, H, 24, vitrage(8, 40, (128, 146, 156)))
    k.comble_v(t, U, V, H, 24, lambda u, z: np.where((np.abs(z - 15) < 9)[..., None], vitrage(9, 9, (132, 152, 162))(u, z), k.tole((98, 100, 114), 31, 9)(u, z)), vitrage(8, 40, (128, 146, 156)))
    # lampes à arc : hauts mâts courbés, globe blanc
    for u, v in ((26, V + 22), (112, V + 22)):
        x, y = t.cx + u - v, t.cy + (u + v) / 2
        t._poser((np.abs(t.x - x) < 1.6) & (t.y <= y) & (t.y > y - 84), np.array((82, 84, 98.)))
        t._poser((np.abs(t.x - x) < 3.6) & (t.y <= y + 1) & (t.y > y - 8), np.array((74, 74, 86.)))
        dd = np.hypot(t.x - x - 8, t.y - y + 84)
        t._poser((np.abs(dd - 8) < 1.3) & (t.y <= y - 84), np.array((82, 84, 98.)))
        t._poser((np.abs(t.x - x - 16) < 3) & (np.abs(t.y - y + 82) < 2.5), np.array((82, 84, 98.)))
        t._poser(np.hypot(t.x - x - 16, t.y - y + 75) < 5.4, np.array((240, 240, 232.)))
        t.c[np.hypot(t.x - x - 14.5, t.y - y + 77) < 2] = (252, 252, 248)
    return M.peindre(t), fum


def poteau_seul():
    """Le poteau planté le long des voies et des pistes, une fois le télégraphe connu (scripts/voies_ferrees.gd)."""
    t = Iso(40, 112, 20, 100)
    poteau(t, 20, 104, 98, 2)
    return M.peindre(t)


# ------------------------------------------------------------------ ce qu'on pose sur la peau de l'atelier
def pieces():
    res = {}
    t = Iso(60, 48, 26, 18)                                                    # deux lingots d'acier croisés
    for u, v, z in ((0, 6, 0), (0, 18, 0), (2, 12, 8)):
        t.boite(u, u + 26, v, v + 9, z, z + 8, uni((128, 134, 150), 5, 0.1), uni((186, 192, 204), 6, 0.08))
        t.dessus(u + 3, u + 23, v + 2, v + 7, z + 8, uni((210, 216, 224)), False)
    res["acier"] = M.peindre(t)
    t = Iso(48, 48, 24, 24)                                                    # bidon d'huile de roche et sa tache
    k = I()
    t._poser(np.hypot((t.x - 31) / 14, (t.y - 41) / 5) < 1, np.array((44, 36, 46.)))
    haut = k.cylindre(t, 21, 38, 12, 12, 24, planches((72, 100, 128), 26, 5))
    t._poser(haut, np.array((112, 144, 164.)))
    for z in (4, 18):
        yy = 38 - z + 6 * np.sqrt(np.clip(1 - ((t.x - 21) / 12) ** 2, 0, 1))
        t.c[(np.abs(t.x - 21) < 12) & (np.abs(t.y - yy) < 1)] = (62, 70, 88)
    t._poser(np.hypot((t.x - 26) / 3, (t.y - 14) / 1.7) < 1, np.array((36, 30, 38.)))
    res["petrole"] = M.peindre(t)
    return res


GRANDS = {
    "acierie": (lambda: acierie(), 1),
    "hopital": (lambda: hopital(), 1),
    "cabinet_physique": (lambda: cabinet_physique(), 1),
    "bureau_telegraphe": (lambda: bureau_telegraphe(), 1),
    "puits_petrole": (lambda p=0.0: puits_petrole(p), 8),
    "halle_dynamos": (lambda: halle_dynamos(), 1),
}


if __name__ == "__main__":
    I().planche(sys.argv[1], sys.argv[2:] or list(GRANDS))
