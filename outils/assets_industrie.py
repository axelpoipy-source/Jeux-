#!/usr/bin/env python3
"""Temps modernes et révolution industrielle (docs/industriel.md) : houillère, pompe à feu, observatoire,
haut fourneau au coke, filature, atelier de machines et maisons de brique de la ville ouvrière.

Même moteur et même palette que outils/assets_maisons_medievales.py (vue isométrique 2:1, lumière d'en haut
à gauche, matières calculées dans le plan de chaque face), dessinés tout de suite à leur taille en jeu :
personnage = 60 pixels d'art, porte d'environ 40. PixelLab étant épuisé, à refaire avec lui s'il revient.

Usage : python3 outils/assets_industrie.py [--planche sortie.png]
puis assets_chantiers.py, assets_perils.py et emprises.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_age_bronze as B
import assets_fin_industrie as S
import assets_maisons_medievales as M
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, briques, planches, uni

DOSSIER = "sprites/industrie"
ROUGE, BRUNE, SOMBRE, BLONDE = (156, 84, 66), (132, 84, 68), (112, 72, 66), (186, 146, 104)
PIERRE, FONTE, SUIE, HOUILLE = (182, 170, 154), (74, 74, 86), (60, 54, 60), (44, 42, 52)
BOIS, BOIS_CLAIR, ARDOISE = (112, 78, 56), (150, 110, 76), (98, 100, 116)


# ------------------------------------------------------------------ matières et petites formes
def brique(teinte, g=1, suie=0.0):
    """Brique industrielle, régulière ; suie : part du haut du mur noircie par les fumées."""
    fond = briques(teinte, g, 4, 8)

    def f(u, z):
        c = fond(u, z)
        if suie:
            n = nd.gaussian_filter(_bruit(u, z, g + 7), 4)
            k = np.clip((z / max(1.0, float(np.max(z[np.isfinite(z)])))) * suie + (n - 0.5) * 0.5, 0, 0.45)
            c = c * (1 - k)[..., None]
        return c
    return f


def tole(teinte=FONTE, g=9, pas=12):
    """Tôle ou fonte rivetée."""
    t = np.array(teinte, float)

    def f(u, z):
        c = t * (0.92 + 0.16 * _bruit(np.floor(u / 2), np.floor(z / 2), g))[..., None]
        c = np.where(((u % pas) < 1)[..., None], c * 0.66, c)
        rivet = ((u % pas) > 2) & ((u % pas) < 4) & (z % 5 < 2)
        return np.where(rivet[..., None], c * 1.45, c)
    return f


def tas(t, x, y, rx, h, teinte=HOUILLE, g=5, eclat=1.9):
    """Tas de houille ou de minerai : un cône bosselé, pied en (x, y)."""
    d = np.abs(t.x - x) / rx
    bosse = nd.gaussian_filter(_bruit(t.x, t.y, g), 1.6) * 9 - 4.5
    haut = y - h * np.clip(1 - d ** 1.4, 0, 1) + bosse * np.clip(1 - d, 0, 1)
    bas = y + rx * 0.24 * np.sqrt(np.clip(1 - d * d, 0, 1))
    m = (d < 1) & (t.y >= haut) & (t.y < bas)
    n = _bruit(np.floor((t.x + t.y) / 3), np.floor((t.x - t.y) / 3), g + 1)
    c = np.array(teinte, float) * (0.72 + 0.6 * n)[..., None]
    c = np.where((n > 0.86)[..., None], np.array(teinte, float) * eclat, c)
    c = c * (1.14 - 0.4 * np.clip((t.x - x) / rx, 0, 1))[..., None]
    t._poser(m, c)


def poutre(t, a, b, e=4.0, teinte=BOIS, g=3):
    """Pièce de bois ou de fer d'un point (u, v, z) à l'autre."""
    p = [(t.cx + u - v, t.cy + (u + v) / 2 - z) for u, v, z in (a, b)]
    (x0, y0), (x1, y1) = p
    dx, dy = x1 - x0, y1 - y0
    k = np.clip(((t.x - x0) * dx + (t.y - y0) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
    qx, qy = t.x - x0 - k * dx, t.y - y0 - k * dy
    d = np.hypot(qx, qy)
    lum = 1.0 - 0.34 * (qx * 0.7 + qy * 0.7) / (e / 2)
    n = _bruit(np.floor(k * 40), np.floor(d), g)
    t._poser(d < e / 2, np.array(teinte, float) * (lum * (0.9 + 0.2 * n))[..., None])


def roue(t, u, v, z, r, teinte=FONTE, phase=0.0, rayons=6, e=2.6, axe="u"):
    """Roue à rayons debout, dans le plan u (de profil sur la face gauche) ou v."""
    s = 1 if axe == "u" else -1
    x0, y0 = t.cx + u - v, t.cy + (u + v) / 2 - z
    X = (t.x - x0) * s                                      # le long de l'axe horizontal du plan
    Z = y0 - t.y + X / 2 * 1.0
    d = np.hypot(X, Z)
    a = np.arctan2(Z, X) + phase
    bras = np.abs(np.sin(a * rayons / 2)) * d < 0.55 * rayons      # largeur constante, deux pixels pleins
    m = (np.abs(d - r) < e / 2 + 0.3) | (bras & (d < r)) | (d < 3)
    c = np.array(teinte, float) * (1.0 + 0.35 * (Z / r))[..., None]
    t._poser(m, c)


def cylindre(t, x, y, r0, r1, h, peindre, trait=True):
    """Tour ronde, pied en (x, y), rayon r0 au pied et r1 en haut, haute de h pixels."""
    k = np.clip((y - t.y) / h, 0, 1)
    r = r0 + (r1 - r0) * k
    d = (t.x - x) / r
    bord = np.sqrt(np.clip(1 - d * d, 0, 1))
    m = (np.abs(d) < 1) & (t.y < y + r0 * 0.5 * bord) & (t.y >= y - h)
    haut = (np.hypot((t.x - x) / r1, (t.y - y + h) / (r1 * 0.5)) < 1)
    ang = np.arcsin(np.clip(d, -1, 1))
    lum = 1.08 - 0.42 * np.clip(d * 0.9 + 0.25, 0, 1) - 0.16 * np.clip(-d - 0.55, 0, 1)
    z = y + r * 0.5 * bord - t.y
    t._poser(m & ~haut, peindre(ang * r0 + 200, z) * lum[..., None], trait)
    return haut


def cheminee_usine(t, u, v, h, r=10, teinte=ROUGE, g=81, z0=0):
    """Haute cheminée de brique ronde, cerclée, au couronnement évasé. Rend son sommet (x, y)."""
    x, y = t.cx + u - v, t.cy + (u + v) / 2 - z0
    t.boite(u - r - 3, u + r + 3, v - r - 3, v + r + 3, z0, z0 + 14, brique(teinte, g), uni(PIERRE))
    y -= 14
    cylindre(t, x, y, r, r * 0.68, h, brique(teinte, g + 1, 0.55))
    for q in (0.3, 0.55, 0.8):
        rr = r + (r * 0.68 - r) * q
        yy = y - h * q + rr * 0.5 * np.sqrt(np.clip(1 - ((t.x - x) / rr) ** 2, 0, 1))
        t.c[(np.abs(t.x - x) < rr) & (np.abs(t.y - yy) < 0.9)] = (66, 58, 64)
    rr = r * 0.68 + 2.5
    haut = cylindre(t, x, y - h + 2, rr, rr, 7, brique([c * 0.8 for c in teinte], g + 2))
    t._poser(haut, np.array((92, 78, 78.)))
    t._poser(np.hypot((t.x - x) / (rr - 3), (t.y - (y - h - 5)) / ((rr - 3) * 0.5)) < 1, np.array((34, 28, 36.)))
    return x, y - h - 5


def croisee(t, face, plan, a, z, larg=9, haut=16, bois=(214, 204, 186), linteau=PIERRE, arc=False, lit=False):
    """Fenêtre à guillotine : petits carreaux, linteau et appui de pierre."""
    p = (lambda *k: t.gauche(plan, *k)) if face == "g" else (lambda *k: t.droite(plan, *k))
    p(a - 1, a + larg + 1, z - 3, z - 1, uni([min(255, c * 1.05) for c in linteau]))
    p(a - 1, a + larg + 1, z + haut, z + haut + 3, uni(linteau))
    fond = np.array((206, 178, 118.)) if lit else np.array((70, 84, 104.))

    def verre(u, zz):
        c = np.where((u * 1.2 + zz < haut * 0.9)[..., None], fond, fond * 1.32)
        petits = (np.abs(u - larg / 2) < 0.6) | (np.abs(zz - haut / 2) < 1.1) | (u < 1) | (u >= larg - 1) | (zz >= haut - 1)
        return np.where(petits[..., None], np.array(bois, float), c)
    p(a, a + larg, z, z + haut, verre)


def porte(t, v, u, larg=16, haut=36, teinte=(64, 88, 84), imposte=True, marches=True):
    """Porte à panneaux peinte, imposte vitrée, encadrement de pierre et perron."""
    t.gauche(v, u - larg / 2 - 3, u + larg / 2 + 3, 0, haut + 11, uni(PIERRE, 12))
    b = np.array(teinte, float)

    def bois(w, z):
        c = b * (0.94 + 0.12 * _bruit(w, np.floor(z / 4), 13))[..., None]
        cadre = (np.abs(w - larg / 2) < 1) | (w < 2) | (w >= larg - 2) | (np.abs(z - haut * 0.42) < 1.5) | (z < 3) | (z >= haut - 2)
        c = np.where(cadre[..., None], c * 1.2, c * 0.82)
        return np.where((np.hypot(w - larg + 4, z - haut * 0.44) < 1.4)[..., None], np.array((206, 178, 118.)), c)
    t.gauche(v, u - larg / 2, u + larg / 2, 0, haut, bois)
    if imposte:
        t.gauche(v, u - larg / 2, u + larg / 2, haut + 1, haut + 8, lambda w, z: np.where((w % 5 < 1)[..., None], np.array((214, 204, 186.)), np.array((86, 100, 116.))))
    if marches:
        t.boite(u - larg / 2 - 4, u + larg / 2 + 4, v, v + 7, 0, 3, uni((158, 150, 142)), uni((196, 186, 172)))


def comble_v(t, U, V, H, R, tuiles, mur, deb=3, corniche=True):
    """Toit à deux pentes, faîte le long de u : long pan sur rue, pignon à droite."""
    d = V / 2
    M.pignon_d(t, U, 0, V, H, R, mur)
    M.pente_v(t, d, d + deb, -2, U + 2, H + R, R * (d + deb) / d, tuiles)
    if corniche:
        t.gauche(V + deb, -2, U + 2, H - 6, H - 3, uni(PIERRE))
    t.boite(-2, U + 2, d - 1, d + 1, H + R - 1, H + R + 1, uni((120, 122, 134)), uni((140, 142, 152)))
    return lambda u, v: H + R - np.abs(v - d) * R / d


def souche(t, u, v, zr, sur, h=10, pots=2, teinte=ROUGE):
    """Souche de cheminée de brique et ses mitres de terre cuite."""
    M.cheminee(t, u, v, zr, h, sur, brique(teinte, 73), 10)
    for i in range(pots):
        x, y = t.cx + (u + 3 + i * 5) - (v + 5), t.cy + (u + 3 + i * 5 + v + 5) / 2 - (zr + h + 3)
        cylindre(t, x, y, 2.2, 1.8, 6, uni((182, 122, 92)))


def reverbere(t, x, y, h=52):
    """Réverbère de fonte, pied en (x, y)."""
    t._poser((np.abs(t.x - x) < 1.4) & (t.y <= y) & (t.y > y - h), np.array(FONTE, float))
    t._poser((np.abs(t.x - x) < 3) & (t.y <= y + 1) & (t.y > y - 5), np.array(FONTE, float) * 0.9)
    m = (np.abs(t.x - x) < 4.5 - np.abs(t.y - y + h + 5) * 0.12) & (np.abs(t.y - y + h + 5) < 6)
    t._poser(m, np.array((222, 206, 160.)))
    t._poser((np.abs(t.x - x) < 5.5 - (y - h - 11 - t.y)) & (t.y <= y - h - 11) & (t.y > y - h - 16), np.array(FONTE, float))


# ------------------------------------------------------------------ les maisons de la ville ouvrière
def maison(U=74, V=60, H=72, R=24, teinte=ROUGE, toit="ardoise", etages=2, fen=(12, 46), fen_d=(14, 36), porte_u=30, peinte=(64, 88, 84), g=31,
           boutique=None, chem=((8, 24), (54, 24)), bandeau=True, lucarnes=(), dessus=None, chaine=False, enduit=None):
    """Maison de brique à étages, long pan sur rue, fenêtres à guillotine, souches à mitres."""
    t = Iso(200, 224, 100 + (V - U) // 2, 216 - (U + V) // 2)
    mur, mur2 = brique(teinte, g, 0.25), brique(teinte, g + 1, 0.25)
    t.boite(-2, U + 2, -2, V + 2, 0, 5, M.pierres((140, 132, 128), g + 2), uni((158, 148, 140)))
    t.gauche(V, 0, U, 5, H, mur)
    t.droite(U, 0, V, 5, H, mur2)
    if enduit:                                                             # rez-de-chaussée blanchi à la chaux
        t.gauche(V, 0, U, 5, 38, M.torchis(enduit, g + 3), False)
        t.droite(U, 0, V, 5, 38, M.torchis(enduit, g + 4), False)
    if chaine:
        for k in range(5, int(H) - 4, 9):
            l = 8 if (k // 9) % 2 else 5
            t.gauche(V, U - l, U, k, k + 8, uni(PIERRE), False)
            t.gauche(V, 0, l, k, k + 8, uni(PIERRE), False)
            t.droite(U, V - l, V, k, k + 8, uni(PIERRE), False)
    pas = (H - 8) / etages
    if bandeau:
        for e in range(1, etages):
            t.gauche(V, 0, U, 6 + pas * e - 2, 6 + pas * e + 1, uni(PIERRE), False)
            t.droite(U, 0, V, 6 + pas * e - 2, 6 + pas * e + 1, uni(PIERRE), False)
    for e in range(etages):
        z = 6 + pas * e + 10
        for a in fen:
            if e == 0 and (abs(a + 4 - porte_u) < 17 or boutique and boutique[0] - 10 < a < boutique[1]):
                continue
            croisee(t, "g", V, a, z, 9, min(17, pas - 15))
        if e > 0 and all(abs(a + 4 - porte_u) > 13 for a in fen):
            croisee(t, "g", V, porte_u - 4, z, 9, min(17, pas - 15))
        for a in fen_d:
            croisee(t, "d", U, a, z, 9, min(17, pas - 15))
    if boutique:
        u0, u1, c = boutique
        t.gauche(V, u0 - 2, u1 + 2, 5, 38, uni(c))
        t.gauche(V, u0, u1, 14, 31, lambda u, z: np.where((u % 9 < 1)[..., None], np.array((214, 204, 186.)), np.where((z < 6)[..., None], np.array((176, 132, 92.)) * (0.7 + 0.7 * _bruit(np.floor(u / 3), z * 0, g))[..., None], np.array((74, 84, 100.)))))
        t.gauche(V, u0, u1, 32, 37, lambda u, z: np.where(((np.abs(z - 2.5) < 1.2) & (_bruit(np.floor(u / 2), z * 0, g + 8) > 0.35))[..., None], np.array((222, 206, 170.)), np.array(c, float) * 0.8))
    porte(t, V, porte_u, teinte=peinte)
    tuiles = M.couverture(toit, g + 9)
    sur = comble_v(t, U, V, H, R, tuiles, mur2)
    d = V / 2
    for q in lucarnes:
        zb = H + R * 0.2
        vf = d + (H + R - zb) * d / R
        t.gauche(vf, q, q + 14, zb, zb + 14, uni((206, 196, 176)))
        croisee(t, "g", vf, q + 3, zb + 3, 8, 9)
        M.pignon_g(t, vf, q, q + 14, zb + 14, 7, uni((206, 196, 176)))
        M.pente_u(t, q + 7, 9, 0, vf + 2, zb + 22, 9, tuiles, 0.80, garde=lambda u, v, z: (z > sur(u, v)) & (v > d))
    for u, v in chem:
        souche(t, u, v, H + R, sur, teinte=teinte)
    if dessus:
        dessus(t, U, V)
    return M.peindre(t)


def _pieds(t, U, V):
    reverbere(t, t.cx - V - 2 + 14, t.cy + V / 2 + 12)


MAISONS = {
    # 1 : maison d'angle à deux étages, porte verte ; c'est aussi celle qu'on pose soi-même
    "maison_ouvriere": lambda: maison(g=31, dessus=_pieds),
    # 2 : étroite et haute, trois niveaux, brique brune
    "maison_ouvriere_1": lambda: maison(U=62, V=60, H=96, etages=3, teinte=BRUNE, fen=(8, 42), porte_u=30, peinte=(110, 60, 56), R=22, g=42, chem=((44, 25),)),
    # 3 : épicerie au rez-de-chaussée
    "maison_ouvriere_2": lambda: maison(U=78, V=60, fen=(10, 32, 56), porte_u=14, boutique=(29, 72, (54, 82, 74)), g=53, chem=((10, 24),), peinte=(54, 82, 74)),
    # 4 : rangée basse à lucarnes, soubassement chaulé
    "maison_ouvriere_3": lambda: maison(U=80, V=58, H=46, etages=1, R=34, toit="brune", lucarnes=(10, 54), fen=(10, 58), porte_u=39, enduit=(214, 204, 184), g=64,
                                        chem=((36, 24),), peinte=(84, 96, 120), bandeau=False, fen_d=(12, 34)),
    # 5 : bourgeoise, chaînes de pierre, brique blonde
    "maison_ouvriere_4": lambda: maison(U=80, V=62, H=78, teinte=BLONDE, chaine=True, fen=(12, 60), porte_u=40, lucarnes=(33,), g=75, peinte=(74, 56, 60), R=28),
    # 6 : deux portes, rangée d'ouvriers, toit de tuiles brunes
    "maison_ouvriere_5": lambda: maison(U=78, V=58, toit="brune", teinte=SOMBRE, fen=(8, 30, 58), porte_u=20, peinte=(140, 120, 84), g=86,
                                        dessus=lambda t, U, V: porte(t, V, 48, teinte=(70, 84, 110))),
    # 7 : taverne, enseigne et tonneaux
    "maison_ouvriere_6": lambda: maison(U=76, V=62, H=70, fen=(10, 34, 56), porte_u=58, boutique=(8, 42, (112, 52, 50)), g=97, chem=((50, 24),), peinte=(112, 52, 50),
                                        dessus=lambda t, U, V: (M.enseigne(t, V, 3, 52, (112, 52, 50), "rond"), M._tonneau(t, t.cx - V + 60, t.cy + V / 2 + 34))),
}


# ------------------------------------------------------------------ les grands bâtiments
def houillere():
    """Puits de mine : chevalement de bois et ses molettes, abri du treuil, wagonnet, tas de houille."""
    t = Iso(272, 232, 150, 116)
    t.dessus(-8, 104, -8, 96, 0, lambda u, v: np.array((158, 130, 98.)) * (0.84 + 0.3 * nd.gaussian_filter(_bruit(u, v, 7), 1))[..., None], False)
    # terre battue aux bords irréguliers
    bord = nd.gaussian_filter(_bruit(t.x, t.y, 12), 3)
    a, b = t.x - t.cx, 2 * (t.y - t.cy)
    u, v = (a + b) / 2, (b - a) / 2
    rive = np.minimum.reduce([u + 8, 104 - u, v + 8, 96 - v])
    t.op &= ~((rive < (bord - 0.42) * 90 + 4) & t.op)
    t.op &= nd.binary_opening(t.op, iterations=5)                # ni langue ni îlot de terre
    t.herbe |= t.op
    t.piece[:] = 0
    # abri du treuil, au fond : planches et bardeaux
    t.boite(2, 48, 2, 38, 0, 34, planches(BOIS_CLAIR, 5), uni(BOIS))
    t.droite(48, 10, 28, 0, 27, uni((40, 32, 40)))
    M.pignon_d(t, 48, 2, 38, 34, 16, planches(BOIS_CLAIR, 6))
    M.pente_v(t, 20, 22, -1, 52, 50, 20, M.couverture("bardeau", 15))
    # le puits : margelle de bois, noir au fond
    t.boite(58, 88, 40, 70, 0, 7, planches(BOIS, 8), planches(BOIS, 9))
    t.dessus(63, 83, 45, 65, 7, uni((26, 22, 30)))
    # chevalement : quatre jambes, deux contrefiches vers le treuil
    S = 112
    for p, q in (((58, 40), (67, 50)), ((88, 40), (79, 50)), ((58, 70), (67, 60)), ((88, 70), (79, 60))):
        poutre(t, (*p, 0), (*q, S), 5.5, BOIS, 3 + p[0])
    for z in (30, 62):
        k = z / S
        c = [(58 + 9 * k, 40 + 10 * k), (88 - 9 * k, 40 + 10 * k), (88 - 9 * k, 70 - 10 * k), (58 + 9 * k, 70 - 10 * k)]
        for i in range(4):
            poutre(t, (*c[i], z), (*c[(i + 1) % 4], z), 3.6, BOIS_CLAIR, 7 + i)
    poutre(t, (61, 67, 30), (82, 62, 62), 2.6, BOIS_CLAIR)
    poutre(t, (85, 67, 30), (64, 62, 62), 2.6, BOIS_CLAIR)
    poutre(t, (70, 52, S - 4), (46, 14, 30), 5, BOIS)
    poutre(t, (79, 52, S - 4), (55, 14, 8), 5, BOIS)
    t.boite(62, 84, 46, 64, S, S + 4, planches(BOIS, 11), planches(BOIS_CLAIR, 12))
    roue(t, 73, 56, S + 17, 13, FONTE)
    roue(t, 73, 50, S + 17, 13, [c * 0.8 for c in FONTE], 0.4)
    poutre(t, (73, 56, S + 4), (73, 56, S + 17), 3, BOIS)
    poutre(t, (68, 56, S + 28), (40, 20, 40), 1.4, (52, 48, 56))
    poutre(t, (75, 56, S + 6), (74, 56, 8), 1.4, (52, 48, 56))
    # wagonnet plein, sur deux longrines
    for v0 in (80, 90):
        poutre(t, (30, v0, 1), (100, v0, 1), 2.4, (92, 72, 60))
    t.boite(66, 88, 79, 91, 6, 18, planches(BOIS_CLAIR, 14), uni(HOUILLE, 8, 0.7))
    for q in (71, 83):
        x, y = t.cx + q - 92, t.cy + (q + 92) / 2 - 5
        t._poser(np.hypot(t.x - x, (t.y - y)) < 4.6, np.array(FONTE, float))
        t._poser(np.hypot(t.x - x, (t.y - y)) < 1.5, np.array((150, 146, 152.)))
    tas(t, 74, 178, 36, 32, g=5)
    tas(t, 40, 200, 22, 17, g=8)
    return M.peindre(t)


def pompe_a_feu(phase=0.0):
    """Machine atmosphérique de Newcomen : haute maison de brique, balancier qui sort du mur, chaudière et puits."""
    t = Iso(264, 290, 122, 168)
    U, V, H = 58, 60, 96
    bal = np.sin(phase * 2 * np.pi) * 0.17
    t.boite(-2, U + 2, -2, V + 2, 0, 6, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 6, H, brique(ROUGE, 33, 0.35))
    t.droite(U, 0, V, 6, H, brique(ROUGE, 34, 0.35))
    for z in (34, 66):
        t.gauche(V, 0, U, z, z + 3, uni(PIERRE), False)
        t.droite(U, 0, V, z, z + 3, uni(PIERRE), False)
    porte(t, V, 20, 16, 30, (84, 70, 62), False)
    croisee(t, "g", V, 38, 12, 10, 16)
    for a in (10, 38):
        croisee(t, "g", V, a, 42, 10, 18)
        croisee(t, "g", V, a, 72, 10, 16)
    # l'ouverture du balancier, dans la face de droite
    t.droite(U, 18, 42, 58, 90, uni(PIERRE))
    t.droite(U, 21, 39, 58, 87, uni((38, 30, 38)))
    croisee(t, "d", U, 6, 12, 10, 16)
    d = V / 2
    M.pignon_d(t, U, 0, V, H, 26, brique(ROUGE, 35, 0.3))
    sur = comble_v(t, U, V, H, 26, M.couverture("ardoise", 40), brique(ROUGE, 35, 0.3))
    # puits et son cuvelage
    pu = 118
    t.boite(pu - 14, pu + 14, d - 14, d + 14, 0, 7, planches(BOIS, 8), planches(BOIS_CLAIR, 9))
    t.dessus(pu - 9, pu + 9, d - 9, d + 9, 7, uni((26, 22, 30)))
    # balancier : grosse poutre armée, secteurs arrondis aux deux bouts, chaînes
    ax, z0 = U + 1, 70
    dz = np.sin(bal) * 56
    bout = (pu - 2, d, z0 + 4 - dz)
    for q in (-3, 3):
        poutre(t, (ax - 6, d + q, z0 + 4), (bout[0], d + q, bout[2]), 8, BOIS, 5)
    poutre(t, (ax - 4, d, z0 + 18), (pu - 14, d, bout[2] + 6), 2.2, FONTE)
    poutre(t, (ax + 1, d, z0 + 2), (ax + 1, d, z0 + 19), 4, FONTE)
    poutre(t, (pu, d, bout[2] + 13), (pu, d, bout[2] - 13), 7, BOIS_CLAIR, 6)
    poutre(t, (pu + 2, d, bout[2] - 12), (pu, d, 6), 1.8, (56, 52, 62))
    poutre(t, (pu - 3, d + 3, bout[2] - 12), (pu - 3, d + 3, 6), 1.8, (56, 52, 62))
    # goulotte où coule l'eau remontée
    t.boite(pu - 8, pu + 8, d + 14, d + 42, 8, 11, planches(BOIS, 10), B.eau)
    for v0 in (d + 20, d + 38):
        poutre(t, (pu, v0, 0), (pu, v0, 8), 3, BOIS)
    x, y = t.cx + pu - (d + 42), t.cy + (pu + d + 42) / 2 - 8
    # l'eau tombe au bout, dans sa flaque
    t._poser(np.hypot((t.x - x) / 13, (t.y - y - 10) / 5) < 1, np.array((92, 138, 150.)), False)
    m = (np.abs(t.x - x) < 4) & (t.y > y) & (t.y < y + 10)
    t._poser(m, np.array((136, 186, 184.)) * (0.8 + 0.4 * _bruit(t.x, np.floor(t.y / 3 + phase * 8), 23))[..., None], False)
    fum = cheminee_usine(t, 8, 10, 60, 7, ROUGE, 82, 84)
    tas(t, 52, 236, 26, 20, g=9)
    return M.peindre(t), fum


def observatoire():
    """Observatoire : tour ronde de pierre, coupole de cuivre verdi ouverte sur une lunette, petite aile."""
    t = Iso(208, 252, 92, 170)
    t.boite(26, 82, 4, 44, 0, 40, M.pierres((190, 178, 158), 21), uni((170, 160, 148)))
    for a in (36, 58):
        croisee(t, "g", 44, a, 13, 9, 17)
    croisee(t, "d", 82, 15, 13, 10, 17)
    comble_v(t, 82, 48, 40, 16, M.couverture("ardoise", 12), M.pierres((190, 178, 158), 23))
    x, y = 92, 206
    pierre = M.pierres((196, 184, 164), 25)
    cylindre(t, x, y, 42, 38, 104, pierre)
    for z in (6, 50, 98):
        r = 42 - 4 * z / 104 + (2 if z != 50 else 1)
        yy = y - z + r * 0.5 * np.sqrt(np.clip(1 - ((t.x - x) / r) ** 2, 0, 1))
        m = (np.abs(t.x - x) < r) & (t.y > yy - 4) & (t.y <= yy)
        t._poser(m, np.array((214, 204, 186.)) * (1.05 - 0.4 * np.clip((t.x - x) / r * 0.9 + 0.25, 0, 1))[..., None])

    def baie(dx, z, l, h, porte_=False):
        r = 40
        yb = y - z + r * 0.5 * np.sqrt(1 - (dx / r) ** 2)
        m = (np.abs(t.x - x - dx) < l / 2 + 2) & (t.y <= yb + 2) & (t.y > yb - h - l * 0.45) & ((t.y > yb - h) | (np.hypot(t.x - x - dx, (t.y - yb + h) * 1.1) < l / 2 + 2))
        t._poser(m, np.array((214, 204, 186.)))
        m = (np.abs(t.x - x - dx) < l / 2) & (t.y <= yb) & ((t.y > yb - h) | (np.hypot(t.x - x - dx, (t.y - yb + h) * 1.1) < l / 2))
        if porte_:
            t._poser(m, planches((92, 66, 52), 4, 4)(t.x, t.y))
        else:
            c = np.where((np.abs(t.x - x - dx) < 0.8)[..., None] | ((yb - t.y) % 7 < 1)[..., None], np.array((206, 196, 176.)), np.array((78, 92, 112.)))
            t._poser(m, c)
    baie(-14, 2, 17, 32, True)
    baie(16, 14, 10, 18)
    baie(-18, 60, 10, 20)
    baie(12, 60, 10, 20)
    # balustrade puis coupole
    yh = y - 104
    t._poser(np.hypot((t.x - x) / 44, (t.y - yh) / 21) < 1, np.array((176, 166, 150.)))
    cylindre(t, x, yh + 1, 44, 44, 5, uni((206, 196, 176)))
    cylindre(t, x, yh - 3, 35, 35, 12, uni((186, 174, 156)))
    r = 35
    yc = yh - 14
    d = (t.x - x) / r
    e = (yc - t.y) / (r * 0.98)
    m = (d * d + np.where(e > 0, e, e * 2) ** 2 < 1)
    lum = 1.05 - 0.42 * d + 0.22 * e
    cote = np.abs(((np.arcsin(np.clip(d / np.sqrt(np.clip(1 - np.clip(e, 0, 1) ** 2, 0.02, 1)), -1, 1)) + 3) * 3.2) % 1 - 0.5) > 0.44
    c = np.array((104, 146, 132.)) * (lum * (0.93 + 0.14 * _bruit(np.floor(t.x / 2), np.floor(t.y / 4), 8)))[..., None]
    t._poser(m, np.where(cote[..., None], c * 0.72, c))
    fente = m & (np.abs(t.x - (x - 13 + (yc - t.y) * 0.36)) < 6) & (e > -0.12) & (e < 0.93)
    t._poser(fente, np.array((36, 32, 46.)))
    # la lunette : tube de laiton pointé vers le ciel
    for (x0, y0, x1, y1, l, col) in ((x - 8, yc - 8, x - 34, yc - 34, 7, (176, 136, 78)), (x - 30, yc - 30, x - 39, yc - 39, 9.5, (206, 172, 104))):
        dx, dy = x1 - x0, y1 - y0
        k = ((t.x - x0) * dx + (t.y - y0) * dy) / (dx * dx + dy * dy)
        w = ((t.x - x0) * dy - (t.y - y0) * dx) / np.hypot(dx, dy)
        t._poser((k >= 0) & (k <= 1) & (np.abs(w) < l / 2), np.array(col, float) * (1.0 + 0.34 * w / (l / 2))[..., None])
    t._poser(np.hypot(t.x - x - 1, (t.y - yc + r + 2)) < 3, np.array((206, 172, 104.)))
    return M.peindre(t)


def haut_fourneau_coke():
    """Haut fourneau au coke : massif de brique cerclé de fer, halle de coulée, pont de chargement, tas."""
    t = Iso(330, 260, 152, 142)
    # halle de coulée devant à gauche
    a, b = 4, 62
    t.boite(a, b, 58, 104, 0, 34, brique(BRUNE, 41, 0.2), uni((90, 80, 80)))
    for u in (12, 34):
        cx = u + 8
        w, z = M.plan_g(t, 104)
        m = (np.abs(w - cx) < 8) & (z >= 0) & ((z < 18) | (np.hypot(w - cx, z - 18) < 8))
        t._poser(m, np.array((38, 28, 34.)))
        t._poser(m & (z < 7) & (np.abs(w - cx) < 5), np.array((222, 150, 74.)) * (0.7 + 0.5 * _bruit(w, z, 4))[..., None], False)
    d = 81
    M.pignon_d(t, b, 58, 104, 34, 16, brique(BRUNE, 42, 0.2))
    M.pente_v(t, d, 26, a - 2, b + 2, 50, 18, M.couverture("ardoise", 43))
    # le massif : pied carré puis cuve ronde
    t.boite(40, 100, 0, 60, 0, 42, brique(ROUGE, 44, 0.2), uni((150, 130, 118)))
    for z in (8, 24, 38):
        t.gauche(60, 40, 100, z, z + 2, uni(FONTE), False)
        t.droite(100, 0, 60, z, z + 2, uni(FONTE), False)
    w, z = M.plan_d(t, 100)
    m = (np.abs(w - 30) < 13) & (z >= 0) & ((z < 18) | (np.hypot(w - 30, z - 18) < 13))
    t._poser(m, np.array((190, 172, 150.)))
    m = (np.abs(w - 30) < 10) & (z >= 0) & ((z < 18) | (np.hypot(w - 30, z - 18) < 10))
    t._poser(m, np.array((34, 26, 34.)))
    m = (np.abs(w - 30) < 5) & (z >= 3) & (z < 11)
    t._poser(m, np.array((230, 160, 80.)), False)
    x, y = t.cx + 70 - 30, t.cy + 50 - 42
    cylindre(t, x, y, 34, 22, 100, brique(ROUGE, 45, 0.6))
    for q in (0.08, 0.26, 0.44, 0.62, 0.8, 0.95):
        r = 34 - 12 * q
        yy = y - 100 * q + r * 0.5 * np.sqrt(np.clip(1 - ((t.x - x) / r) ** 2, 0, 1))
        t.c[(np.abs(t.x - x) < r) & (np.abs(t.y - yy) < 1.3)] = (62, 60, 72)
    haut = cylindre(t, x, y - 98, 27, 27, 8, tole())
    t._poser(haut, np.array((96, 90, 98.)))
    t._poser(np.hypot((t.x - x) / 18, (t.y - y + 106) / 9) < 1, np.array((40, 30, 36.)))
    # pont de chargement : une passerelle de fer monte du fond à droite
    for k in range(5):
        u = 84 + k * 16
        poutre(t, (u + 12, 10, 0), (u + 12, 10, 146 - k * 27), 3, FONTE)
    poutre(t, (76, 10, 146), (158, 10, 16), 5, FONTE)
    poutre(t, (76, 10, 156), (158, 10, 26), 2, FONTE)
    for k in range(9):
        u = 80 + k * 9
        z = 146 - (u - 76) * 130 / 82
        poutre(t, (u, 10, z), (u, 10, z + 10), 1.6, FONTE)
    t.boite(108, 122, 4, 16, 98, 110, tole(), uni(HOUILLE, 8, 0.6))
    tas(t, 236, 226, 30, 24, (62, 58, 66), 6, 1.7)
    tas(t, 196, 240, 24, 17, (126, 70, 58), 11, 1.4)
    return M.peindre(t), (x, y - 106)


def filature():
    """Filature de coton : quatre niveaux de brique, rangées de fenêtres, cage d'escalier, haute cheminée."""
    t = Iso(288, 356, 124, 240)
    U, V, H = 128, 62, 104
    fum = cheminee_usine(t, 20, -14, 196, 11, ROUGE, 83)
    t.boite(-2, U + 2, -2, V + 2, 0, 6, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 6, H, brique(ROUGE, 36, 0.35))
    t.droite(U, 0, V, 6, H, brique(ROUGE, 37, 0.35))
    for e in range(4):
        z = 6 + e * 24.5
        if e:
            t.gauche(V, 0, U, z - 1, z + 1, uni(PIERRE), False)
            t.droite(U, 0, V, z - 1, z + 1, uni(PIERRE), False)
        for i in range(8):
            a = 5 + i * 15.4
            if e == 0 and i in (3, 4):
                continue
            croisee(t, "g", V, a, z + 6, 10, 13, lit=(i * 7 + e * 3) % 11 == 0)
        for a in (7, 26, 45):
            croisee(t, "d", U, a, z + 6, 10, 13, lit=(int(a) + e) % 9 == 0)
    w, z = M.plan_g(t, V)
    m = (np.abs(w - 62) < 15) & (z >= 0) & ((z < 16) | (np.hypot(w - 62, z - 16) < 15))
    t._poser(m, np.array(PIERRE, float))
    m = (np.abs(w - 62) < 12) & (z >= 0) & ((z < 16) | (np.hypot(w - 62, z - 16) < 12))
    t._poser(m, planches((66, 88, 82), 4, 6)(w, z))
    t.c[m & (np.abs(w - 62) < 0.8)] = (36, 40, 44)
    comble_v(t, U, V, H, 22, M.couverture("ardoise", 46), brique(ROUGE, 38, 0.3))
    # lanterneau vitré le long du faîte
    t.boite(26, 104, 27, 35, H + 21, H + 28, lambda u, z: np.where((u % 6 < 1)[..., None], np.array((206, 196, 176.)), np.array((104, 122, 136.))), uni(ARDOISE))
    # clocheton de l'heure du travail
    t.boite(58, 70, 25, 37, H + 26, H + 40, uni((206, 196, 176)), uni(ARDOISE))
    t.gauche(37, 61, 67, H + 29, H + 38, uni((44, 40, 50)))
    x, y = t.cx + 64 - 31, t.cy + 47.5 - H - 40
    m = (t.y <= y + 4) & (t.y > y - 14) & (np.abs(t.x - x) < (t.y - y + 14) * 0.62)
    t._poser(m, np.array(ARDOISE, float) * (1.1 - 0.4 * (t.x > x))[..., None])
    # ballots de coton devant la porte
    for u, v in ((92, 70), (106, 72), (99, 82)):
        t.boite(u, u + 11, v, v + 9, 0, 9, uni((214, 204, 184), 6, 0.3), uni((232, 222, 204)))
        t.gauche(v + 9, u + 5, u + 6.5, 0, 9, uni((132, 100, 74)), False)
    return M.peindre(t), fum


def atelier_machines():
    """Atelier de machines : halle de brique à toits en dents de scie, grande porte, cheminée, roues et tuyaux."""
    t = Iso(280, 288, 128, 180)
    U, V, H = 108, 72, 46
    fum = cheminee_usine(t, 16, -13, 136, 10, BRUNE, 84)
    t.boite(-2, U + 2, -2, V + 2, 0, 5, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 5, H, brique(BRUNE, 47, 0.25))
    t.droite(U, 0, V, 5, H, brique(BRUNE, 48, 0.25))
    # dents de scie : pan vitré vers la gauche du faîte, ardoise de l'autre côté
    n = 4
    p = U / n
    for i in range(n):
        u0, u1 = i * p, (i + 1) * p
        w, z = M.plan_g(t, V)
        m = (w >= u0) & (w < u1) & (z >= H) & (z < H + 24 * (1 - (w - u0) / p))
        # versant d'ardoise, le long de v
        M.pente_u(t, u0, p, 0, V + 1, H + 24, 24, M.couverture("ardoise", 50 + i), 0.92)
        t._poser(m, brique(BRUNE, 60 + i, 0.2)(w - u0, z))
        poutre(t, (u0, V, H + 24), (u1, V, H), 2.4, PIERRE)
        poutre(t, (u0, 0, H + 24), (u0, V, H + 24), 2.4, (140, 142, 152))
    for a in (6, 84):
        croisee(t, "g", V, a, 14, 14, 20)
    for a in (8, 30, 52):
        croisee(t, "d", U, a, 14, 12, 20)
    w, z = M.plan_g(t, V)
    m = (np.abs(w - 52) < 21) & (z >= 0) & (z < 38)
    t._poser(m, np.array(PIERRE, float))
    m = (np.abs(w - 52) < 18) & (z >= 0) & (z < 35)
    t._poser(m, np.array((36, 28, 36.)))
    t._poser(m & (w < 40), planches((66, 82, 104), 4, 5)(w, z))
    t._poser(m & (w > 64), planches((66, 82, 104), 5, 5)(w, z))
    # au fond, une machine : bâti de fonte, volant et bielle qui luisent dans l'ombre
    t._poser(m & (z < 9) & (np.abs(w - 52) < 9), np.array((78, 80, 92.)), False)
    d = np.hypot(w - 53, z - 15)
    t._poser(m & (np.abs(d - 8) < 1.5), np.array((112, 116, 128.)), False)
    t._poser(m & (np.abs(d - 0) < 2), np.array((186, 142, 78.)), False)
    # devant : volant de fonte et tuyaux
    roue(t, 88, 90, 17, 15, FONTE, 0.3, 8, 4)
    for k in range(3):
        poutre(t, (6 + k, 84 + k * 6, 4 + (k == 1) * 1), (34 + k, 84 + k * 6, 4 + (k == 1) * 1), 6, (104, 104, 116), 5 + k)
    return M.peindre(t), fum


def gare():
    """Gare des premières lignes : bâtiment de brique et de pierre, corps central à horloge, marquise de verre sur
    colonnes de fonte, quai pavé devant et bagages qui attendent."""
    t = Iso(368, 330, 150, 175)
    U, V, H = 168, 46, 70
    t.boite(-6, U + 6, -2, V + 40, 0, 7, M.pierres((150, 142, 136), 33), M.pierres((178, 168, 156), 34))
    t.gauche(V, 0, U, 7, H, brique(ROUGE, 86, 0.12))
    t.droite(U, 0, V, 7, H, brique(ROUGE, 87, 0.12))
    for a in (0, 56, 106, U - 6):                                                # chaînes de pierre aux angles
        t.gauche(V, a, a + 6, 7, H, M.pierres(PIERRE, 35 + a), False)
    t.droite(U, V - 6, V, 7, H, M.pierres(PIERRE, 41), False)

    def baie(u, larg=11, haut=30, ouverte=False):
        w, z = M.plan_g(t, V)
        for marge, teinte in ((3, np.array(PIERRE, float)), (0, None)):
            d = larg / 2 + marge
            m = (np.abs(w - u) < d) & (z >= 7) & ((z < 7 + haut) | (np.hypot(w - u, z - 7 - haut) < d))
            if teinte is not None:
                t._poser(m, teinte)
            elif ouverte:
                t._poser(m, planches((58, 84, 88), 5, 5)(w, z))
                t.c[m & (np.abs(w - u) < 0.8)] = (34, 40, 46)
                v = m & (z > 7 + haut)
                t.c[v] = (206, 178, 118)
                t.c[v & ((np.abs(w - u) % 4) < 1)] = (206, 196, 176)
            else:
                t._poser(m, np.where((w * 1.2 + z < u * 1.2 + 24)[..., None], np.array((72, 88, 108.)), np.array((106, 126, 146.))))
                t.c[m & ((np.abs(w - u) < 0.7) | (np.abs(z - 20) < 0.7) | (np.abs(z - 7 - haut) < 0.7))] = (214, 204, 186)
    for u in (17, 41, 127, 149):
        baie(u)
    for u in (70, 84, 98):
        baie(u, 9, 31, True)
    for a in (8, 26):
        croisee(t, "d", U, a, 22, 11, 26)
    comble_v(t, U, V, H, 22, M.couverture("ardoise", 47), brique(ROUGE, 88, 0.12))
    # le corps central : pignon à redents, horloge
    w, z = M.plan_g(t, V + 3)
    fronton = (np.abs(w - 84) < 28) & (z >= H - 6) & (z < H + 34 - np.floor(np.abs(w - 84) / 7) * 7)
    t._poser(fronton, brique(ROUGE, 89, 0.1)(w, z))
    t.c[fronton & ((z > H + 32 - np.floor(np.abs(w - 84) / 7) * 7) | (np.abs(z - H + 3) < 1.6))] = PIERRE
    d = np.hypot(w - 84, z - H - 13)
    t._poser(d < 10, np.array(PIERRE, float))
    t._poser(d < 8, np.array((236, 228, 206.)), False)
    a = np.arctan2(z - H - 13, w - 84)
    t.c[(d > 6) & (d < 7.6) & (np.abs(np.sin(a * 6)) < 0.3)] = (60, 54, 60)
    t.c[((np.abs(w - 84) < 0.8) & (z > H + 13) & (z < H + 19)) | ((np.abs(z - H - 13) < 0.8) & (w > 84) & (w < 88.5))] = (50, 46, 56)
    souche(t, 22, 12, H + 14, lambda u, v: H + 22 - abs(v - 23) * 22 / 23)
    souche(t, 138, 12, H + 14, lambda u, v: H + 22 - abs(v - 23) * 22 / 23)
    # la marquise : verre et fonte, sur des colonnes au bord du quai
    zc = 60
    for u in np.linspace(3, U - 3, 7):
        poutre(t, (u, V + 19, 7), (u, V + 19, zc), 3.2, (66, 92, 88))
        poutre(t, (u, V + 19, zc - 8), (u, V + 10, zc), 1.8, (66, 92, 88))
    M.pente_v(t, V, 23, -2, U + 2, zc + 8, 8, lambda u, z: np.where(((u % 12 < 1.4) | (z % 14 < 1.2))[..., None], np.array((78, 104, 100.)),
              np.array((128, 152, 162.)) * (0.86 + 0.28 * _bruit(np.floor((u + z) / 7), 0 * u, 5))[..., None]))
    w, z = M.plan_g(t, V + 23)
    lambrequin = (w > -2) & (w < U + 2) & (z < zc + 1) & (z > zc - 5 + 2.2 * np.abs(np.sin(w * np.pi / 7)))
    t._poser(lambrequin, np.array((78, 104, 100.)))
    # sur le quai : malles, chariot, réverbère
    for u, v, c, h in ((116, V + 34, (150, 110, 76), 9), (127, V + 35, (112, 78, 56), 7), (118, V + 34.5, (132, 60, 56), 14)):
        t.boite(u, u + 9, v, v + 5, 7 if h != 14 else 16, 7 + h, planches(c, 6, 4), uni([min(255, k * 1.25) for k in c]))
    x, y = t.cx + 156 - V - 36, t.cy + (156 + V + 36) / 2 - 7
    reverbere(t, x, y, 44)
    return M.peindre(t)


def boucher(im):
    """Bouche les pointillés transparents d'un pixel que laissent deux plans qui se touchent (plinthes, égouts)."""
    a = np.array(im)
    for _ in range(2):
        o = np.pad(a[..., 3] > 0, 1)
        trou = ~o[1:-1, 1:-1] & ((o[:-2, 1:-1] & o[2:, 1:-1]) | (o[1:-1, :-2] & o[1:-1, 2:]))
        dessous, cote = np.roll(a, -1, 0), np.roll(a, -1, 1)
        a[trou] = np.where((dessous[..., 3:] > 0), dessous, cote)[trou]
    return Image.fromarray(a)


def serrer(ims, bas=5):
    """Rogne des images de même taille à leur partie peinte : cadre à multiples de 4, pied à « bas » pixels du bord."""
    ims = [boucher(i) for i in ims]
    b = [i.getbbox() for i in ims]
    x0, y0, x1, y1 = min(c[0] for c in b) - 4, min(c[1] for c in b) - 4, max(c[2] for c in b) + 4, max(c[3] for c in b) + bas
    x1 += -(x1 - x0) % 4
    y0 -= -(y1 - y0) % 4
    return [i.crop((x0, y0, x1, y1)) for i in ims], (x0, y0, x1, y1)


def sommet(ims, p):
    """Bouche de la cheminée, en unités depuis le pied du dessin (« fumees » de data/cite.json, « flammes » des objets)."""
    _, (x0, y0, x1, y1) = serrer(ims)
    return round((p[0] - (x0 + x1) / 2) / 2, 1), round((p[1] - y1) / 2 + 2.5, 1)


def accorder_objets():
    """Cadres et fumées de data/objets/industriel.json, d'après les dessins."""
    chemin = os.path.join(ASSETS, "../data/objets/industriel.json")
    d = json.load(open(chemin, encoding="utf-8"))
    for o in d["objets"]:
        if o["id"] not in GRANDS:
            continue
        w, h = Image.open(os.path.join(ASSETS, o["sprite"]["feuille"])).size
        n = max(a["frames"] for a in o["sprite"]["animations"].values())
        o["sprite"]["cadre"] = [w // n // 2, h // 2]
        f = {"pompe_a_feu": pompe_a_feu, "haut_fourneau_coke": haut_fourneau_coke, "filature": filature, "atelier_machines": atelier_machines,
             "acierie": S.acierie, "puits_petrole": S.puits_petrole, "halle_dynamos": S.halle_dynamos}.get(o["id"])
        if f:
            ims = [f(k / 8.0)[0] for k in range(8)] if n == 8 else [f()[0]]
            x, y = sommet(ims, f()[1])
            o["flammes"] = [{"type": "fumee_usine", "x": x, "y": y}]
            print(o["id"], "fumée en", x, y)
    with open(chemin, "w", encoding="utf-8") as sortie:
        sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


def planche_images(ims):
    """Les images d'une boucle côte à côte."""
    p = Image.new("RGBA", (sum(i.width for i in ims), ims[0].height))
    x = 0
    for i in ims:
        p.paste(i, (x, 0))
        x += i.width
    return p


GRANDS = {
    "houillere": lambda: serrer([houillere()])[0][0],
    "pompe_a_feu": lambda: planche_images(serrer([pompe_a_feu(k / 8.0)[0] for k in range(8)])[0]),
    "observatoire": lambda: serrer([observatoire()])[0][0],
    "haut_fourneau_coke": lambda: serrer([haut_fourneau_coke()[0]])[0][0],
    "filature": lambda: serrer([filature()[0]])[0][0],
    "atelier_machines": lambda: serrer([atelier_machines()[0]])[0][0],
    "gare": lambda: serrer([gare()])[0][0],
}
for _nom, (_f, _n) in S.GRANDS.items():                      # la seconde moitié de l'âge (outils/assets_fin_industrie.py)
    GRANDS[_nom] = lambda f=_f, n=_n: planche_images(serrer([(lambda r: r[0] if isinstance(r, tuple) else r)(f(k / 8.0) if n > 1 else f()) for k in range(n)])[0])
DESSINS = {**MAISONS, **GRANDS}


# ------------------------------------------------------------------ la houille : la falaise à filon noir
def flanc_houille():
    """La falaise d'hématite de PixelLab, ses veines rouges changées en lits de houille."""
    faits = []
    for n in range(1, 5):
        a = np.array(Image.open(os.path.join(ASSETS, "sprites/carte/flanc_fer_pl_%d.png" % n)).convert("RGBA")).astype(float)
        r, v, b = a[..., 0], a[..., 1], a[..., 2]
        h = a.shape[0] // 3
        rouge = (r > b + 14) & (a[..., 3] > 0)
        lum = a[..., :3] @ (0.3, 0.59, 0.11)
        y, x = np.mgrid[:a.shape[0], :a.shape[1]]
        ligne = y // h                                                       # stérile, pauvre, riche : de plus en plus de lits
        relief = nd.gaussian_filter(_bruit(x % 128, x * 0, 40 + n), (0, 9)) * 26 + (x % 128) * 0.07
        lit = np.zeros(rouge.shape, bool)
        for i, (haut, epais) in enumerate(((0.56, 5), (0.80, 9), (0.33, 7))):
            e = epais * (0.55 + 1.1 * nd.gaussian_filter(_bruit(x % 128, x * 0, 60 + n * 5 + i), (0, 6)) * np.where(ligne == 2, 1.5, 1.0))
            lit |= (np.abs(y % h - haut * h + 13 - relief) < e / 2 + (_bruit(x, y, 9) - 0.5) * 1.6) & (i <= ligne)
        eclat = _bruit(np.floor(x / 2), y, 6) > 0.95
        noir = np.array((38, 34, 40.)) * (0.7 + lum / 170)[..., None]
        noir = np.where((eclat & lit)[..., None], np.array((112, 108, 118.)), noir)
        gres = np.array((150, 140, 130.)) * (0.45 + lum / 110)[..., None]
        c = np.where(lit[..., None], noir, gres)
        a[..., :3] = np.where(rouge[..., None], c, a[..., :3])
        faits.append(("sprites/carte/flanc_houille_%d.png" % n, AQ.quantifier(Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA"), M.PALETTE)))
    return faits


def pieces():
    """Ce qu'on pose sur la peau de l'atelier : la houille (source de toutes ses icônes)."""
    res = {}
    for nom, teinte, g, eclat in (("houille", (52, 48, 60), 5, 2.6),):
        t = Iso(60, 48, 30, 20)
        for i, (x, y, r, h) in enumerate(((20, 36, 13, 14), (41, 37, 12, 13), (31, 40, 14, 20))):
            ang = np.arctan2(t.y - (y - h / 2), t.x - x)
            facette = np.floor((ang + np.pi) * (3 + i % 2) / np.pi)
            rr = 1 + 0.13 * np.sin(ang * 5 + i * 2) + 0.08 * np.sin(ang * 3 + g)
            m = np.hypot((t.x - x) / (r * rr), (t.y - (y - h / 2)) / (h * 0.62 * rr)) < 1
            lum = 1.25 - 0.13 * ((facette * 2 + i) % 5) - 0.012 * (t.x - x) + 0.02 * (y - h / 2 - t.y)
            n = _bruit(t.x, t.y, g + i)
            c = np.array(teinte, float) * (lum * (0.92 + 0.16 * n))[..., None]
            brille = ((np.floor((t.x + t.y * 2) / 3) + i) % 7 == 0) & (t.y < y - h * 0.4)
            c = np.where(brille[..., None], np.array(teinte, float) * eclat, c)
            t._poser(m, c)
        res[nom] = M.peindre(t)
    return {**res, **S.pieces()}


def icone_usine():
    """Le bouton du quartier des usines : halle à toits en dents de scie et sa cheminée."""
    import icones_fines as F
    t = F.Icone(24)
    for x, y, r in ((36, 7, 4.6), (42, 5, 3.6)):
        t.poser(t.disque(x, y, r), "gris", 4, 0.1)
    t.poser(t.poly([(28, 11), (36, 11), (38, 40), (26, 40)]), "garance", 5, matiere=F.briques)
    t.poser(t.poly([(4, 44), (4, 26), (14, 18), (14, 26), (24, 18), (24, 26), (34, 18), (34, 26), (44, 26), (44, 44)]), "garance", 3, 0.05, matiere=F.briques)
    for x in (8, 18, 28, 37):
        t.poser(t.rect(x, 31, x + 5, 37), "grain", 1.2, 0.1, trait=0.8)
    return t.rendre()


def fumee_usine(n=24, w=152, h=112):
    """Panache d'une cheminée d'usine, en boucle : des bouffées bosselées qui montent, enflent, pâlissent et se défont."""
    tons = np.array([(66, 62, 72), (86, 80, 88), (108, 102, 108), (132, 126, 130), (156, 150, 150), (182, 174, 170)], float)
    y, x = np.mgrid[:h, :w].astype(float)
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])[y.astype(int) % 4, x.astype(int) % 4] / 16.0
    ims = []
    for k in range(n):
        toile = np.zeros((h, w, 4))
        for i in range(8, -4, -1):
            v = (i + 3.0 * k / n) / 9.0                                          # âge de la bouffée, de 0 (la bouche) à 1
            if not 0 <= v < 1:
                continue
            q = i % 3                                                            # trois sortes de bouffées qui se suivent
            r = 3.4 + 12.5 * v ** 0.75 + (0, 1.4, -0.8)[q] * v
            cx = 76 + 48 * v ** 1.3 + (0, -3.5, 3.5)[q] * v
            cy = h - 5 - 84 * v ** 0.82
            haut = np.full((h, w), -9.0)
            for j in range(6):                                                   # des lobes autour d'un cœur
                a = j * np.pi / 3 + q * 0.7 + v * 1.5
                d = 0.0 if j == 0 else 0.52 * r
                rr = r * (0.72 if j == 0 else 0.5)
                e = 1 - ((x - cx - d * np.cos(a)) ** 2 + (y - cy - d * np.sin(a) * 0.9) ** 2) / rr ** 2
                lum = np.sqrt(np.clip(e, 0, 1)) * 0.2 - 0.42 * ((x - cx - d * np.cos(a)) + (y - cy - d * np.sin(a) * 0.9)) / rr / 2 - 0.35 * ((x - cx) + (y - cy)) / r / 2
                haut = np.where(e > 0, np.maximum(haut, lum), haut)
            m = (haut > -9) & (trame > (v - 0.66) * 3.1)
            t = np.clip(1.1 + haut * 4.2 + v * 1.9 + (trame - 0.5) * 0.35, 0, 5).round().astype(int)
            toile[m] = np.concatenate([tons[t[m]], np.full((m.sum(), 1), 255.0)], 1)
        ims.append(AQ.quantifier(Image.fromarray(toile.astype("uint8"), "RGBA"), M.PALETTE))
    return planche_images(ims)


def ecrire(im, rel, faits):
    chemin = os.path.join(ASSETS, rel)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    im.save(chemin)
    faits.append(rel)


def main():
    faits = []
    for nom, f in DESSINS.items():
        ecrire(boucher(f()), "%s/%s.png" % (DOSSIER, nom), faits)
    for rel, im in flanc_houille():
        ecrire(im, rel, faits)
    for nom, im in pieces().items():
        ecrire(im, "props/atelier/%s_0.png" % nom, faits)
        ecrire(im.transpose(Image.FLIP_LEFT_RIGHT), "props/atelier/%s_1.png" % nom, faits)
    ecrire(fumee_usine(), DOSSIER + "/fumee_usine.png", faits)
    ecrire(icone_usine(), "ui/icone_usine.png", faits)
    ecrire(S.poteau_seul(), "sprites/industriel/poteau_telegraphe.png", faits)
    accorder_objets()
    # tirées de la pièce de l'atelier par outils/dessins_objets.py
    faits += [r for q in ("houille", "acier", "petrole") for r in ("ui/objets/%s.png" % q, "ui/objets/sac/%s.png" % q, "ui/ressources/%s.png" % q) if os.path.exists(os.path.join(ASSETS, r))]
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(faits))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(faits), "images")


def planche(sortie, noms):
    """Les dessins demandés à côté du personnage, deux fois plus grands."""
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    ims = []
    for n in noms:
        im = DESSINS[n]()
        ims.append(im.crop((0, 0, im.width // 8, im.height)) if n in ("pompe_a_feu", "puits_petrole") else im)
    larg = sum(i.width + 60 for i in ims)
    haut = max(i.height for i in ims) + 16
    p = Image.new("RGB", (larg, haut), (104, 122, 74))
    x = 0
    for im in ims:
        p.paste(im, (x, haut - 8 - im.height), im)
        p.paste(heros, (x + im.width - 22, haut - 84), heros)
        x += im.width + 60
    p.resize((p.width * 2, p.height * 2), Image.NEAREST).save(sortie)


if __name__ == "__main__":
    if "--planche" in sys.argv:
        k = sys.argv.index("--planche")
        planche(sys.argv[k + 1], sys.argv[k + 2:] or list(DESSINS))
    else:
        main()
