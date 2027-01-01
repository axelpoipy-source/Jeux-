#!/usr/bin/env python3
"""La force à distribuer (data/vapeur.json, data/courant.json) : la salle de la machine à vapeur, dont le volant tourne,
le palier qui porte l'arbre de transmission, le pylône de la ligne électrique, leurs boutons, et les deux tableaux
qui ouvrent les fenêtres (l'atelier sous son arbre et ses courroies ; la ligne qui va de la centrale à la ville).

Mêmes formes que outils/assets_industrie.py et assets_moderne.py, palettes de la préhistoire, de l'Antiquité et du moderne.

Usage : python3 outils/assets_energie.py [--planche sortie.png]
puis assets_chantiers.py, assets_perils.py et emprises.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import assets_industrie as I
import assets_maisons_medievales as M
import assets_moderne as E
import icones_fines as F
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, planches, uni

DOSSIER = "sprites/energie"
LAITON, ACIER, CUIR = (186, 142, 78), (150, 154, 166), (122, 84, 58)
N = 8


# ------------------------------------------------------------------ la salle de la machine
def salle_machine(phase=0.0):
    """Maison de brique, chaudière à l'arrière, et sous l'auvent le cylindre couché, la bielle et le grand volant."""
    t = Iso(300, 300, 128, 178)
    U, V, H = 96, 54, 58
    fum = I.cheminee_usine(t, 14, -12, 138, 10, I.ROUGE, 85)
    # la chaudière dépasse du mur de droite : un long tambour de tôle dans sa maçonnerie
    t.boite(U, U + 40, 6, 44, 0, 18, I.brique(I.BRUNE, 71, 0.2), uni((112, 84, 76)))
    for k in range(0, 41, 2):
        x, y = t.cx + U + k - 25, t.cy + (U + k + 25) / 2 - 18
        m = np.hypot((t.x - x) / 17, (t.y - y + 8) / 15) < 1
        lum = 1.15 - 0.5 * np.clip((t.y - y + 20) / 26, 0, 1) - (0.22 if k % 14 == 0 else 0.0)
        t._poser(m, np.array((96, 98, 112.)) * lum[..., None], k in (0, 40))
    x, y = t.cx + U + 40 - 25, t.cy + (U + 65) / 2 - 18
    t._poser(np.hypot((t.x - x) / 14, (t.y - y + 8) / 12.5) < 1, np.array((72, 74, 88.)))
    t._poser(np.hypot((t.x - x), (t.y - y + 12)) < 3.5, np.array((206, 196, 176.)))         # le manomètre
    t._poser(np.hypot((t.x - x), (t.y - y + 12)) < 1, np.array((56, 48, 56.)), False)
    t.boite(-2, U + 2, -2, V + 2, 0, 6, M.pierres((140, 132, 128), 32), uni((158, 148, 140)))
    t.gauche(V, 0, U, 6, H, I.brique(I.ROUGE, 72, 0.3))
    t.droite(U, 0, V, 6, H, I.brique(I.ROUGE, 73, 0.3))
    for z in (52,):
        t.gauche(V, 0, U, z, z + 3, uni(I.PIERRE), False)
        t.droite(U, 0, V, z, z + 3, uni(I.PIERRE), False)
    for a in (6, 40, 74):
        I.croisee(t, "g", V, a, 24, 14, 22)
    I.croisee(t, "d", U, 20, 30, 12, 16)
    I.comble_v(t, U, V, H, 26, M.couverture("ardoise", 74), I.brique(I.ROUGE, 75, 0.3))
    # l'aire de la machine : dalle de pierre, bâti de fonte
    v0 = V + 26
    t.boite(-2, U + 6, V + 2, V + 48, 0, 4, M.pierres((150, 142, 134), 33), M.pierres((172, 162, 150), 34))
    t.boite(4, 88, v0 - 7, v0 + 3, 4, 11, I.tole((66, 82, 78), 7), uni((92, 112, 104)))
    # le cylindre à vapeur, cerclé de laiton, et son tuyau qui vient du mur
    zc = 20
    I.poutre(t, (14, V, 34), (14, v0 - 2, 34), 5, LAITON)
    I.poutre(t, (14, v0 - 2, 36), (14, v0 - 2, zc), 5, LAITON)
    I.poutre(t, (8, v0 - 2, zc), (32, v0 - 2, zc), 17, (84, 104, 98))
    for u in (9, 20, 31):                                 # cerclages : de fins anneaux, pas des boules
        p = (t.cx + u - v0 + 2, t.cy + (u + v0 - 2) / 2 - zc)
        le, tr = (t.x - p[0]) * 0.894 + (t.y - p[1]) * 0.447, (t.y - p[1]) * 0.894 - (t.x - p[0]) * 0.447
        t._poser((np.abs(le) < 1.4) & (np.abs(tr) < 9.3), np.array(LAITON, float) * (1.1 - 0.05 * tr)[..., None], False)
    # manivelle : la bielle va du piston au maneton
    th = -phase * 2 * np.pi
    c = (70.0, v0 - 2, 27.0)
    r = 10.0
    pin = (c[0] + r * np.cos(th), c[1] + 4, c[2] + r * np.sin(th))
    croix = pin[0] - np.sqrt(26.0 ** 2 - (pin[2] - zc) ** 2)
    I.poutre(t, (30, v0 - 2, zc), (croix, v0 - 2, zc), 3.4, ACIER)
    # le volant : jante épaisse, six rayons, moitié dans sa fosse
    t.dessus(c[0] - 26, c[0] + 26, v0 - 5, v0 + 1, 4.2, uni((40, 34, 42)))
    I.roue(t, c[0], v0 - 3, c[2], 25, (88, 92, 108), phase * 2 * np.pi, 6, 6.5)
    I.poutre(t, (croix, v0 + 2, zc), pin, 4.4, ACIER)
    t._poser(np.hypot(t.x - (t.cx + c[0] - v0), t.y - (t.cy + (c[0] + v0) / 2 - c[2])) < 4, np.array(LAITON, float))
    I.poutre(t, (croix - 3, v0 + 2, zc), (croix + 3, v0 + 2, zc), 8, (88, 92, 108))
    # l'arbre sort vers la droite : poulie de bois, et le bout qui attend
    I.poutre(t, (c[0], v0 - 2, c[2]), (U + 14, v0 - 2, c[2]), 4, ACIER)
    I.roue(t, U + 9, v0 + 1, c[2], 9, (168, 124, 84), phase * 2 * np.pi, 4, 5)
    I.poutre(t, (U + 4, v0 + 6, 4), (U + 4, v0 - 2, c[2]), 4, (66, 82, 78))
    # garde-corps, et la houille qui attend la pelle
    for u in range(0, 97, 16):
        I.poutre(t, (u, V + 46, 4), (u, V + 46, 15), 2, I.FONTE)
    I.poutre(t, (0, V + 46, 15), (96, V + 46, 15), 2, LAITON)
    I.tas(t, t.cx + U + 20, t.cy + 92, 24, 18, g=12)
    return M.peindre(t), fum


def palier():
    """Colonne de fonte à pied large, chaise en haut, coussinet de laiton : l'arbre passe à 34 unités du sol."""
    t = Iso(44, 92, 22, 72)
    x = t.x - 22
    z = 84 - t.y                                          # z = 0 au pied
    fonte = np.array((74, 88, 86.))
    clair = (1.14 - 0.11 * np.clip(x + 3, 0, 9))[..., None]
    t._poser(np.hypot(x / 12, (z - 0) / 5) < 1, np.array((132, 126, 122.)))                          # dé de pierre
    t._poser((np.abs(x) < 9 - np.clip(z, 0, 10) * 0.55) & (z > 1) & (z < 12), fonte * clair)
    t._poser((np.abs(x) < 3.2) & (z > 9) & (z < 60), fonte * clair)
    for a in (14, 36, 56):
        t._poser((np.abs(x) < 4.6) & (np.abs(z - a) < 1.6), fonte * 1.25)
    for s in (-1, 1):                                                                                 # la chaise
        t._poser((np.abs(x - s * (2 + (z - 54) * 0.55)) < 2.2) & (z > 54) & (z < 68), fonte * clair)
    t._poser((np.abs(x) < 10.5) & (z > 58) & (z < 63.5), fonte * 1.1)
    t._poser(np.hypot(x, z - 68) < 6.5, np.array(LAITON, float) * clair)
    t._poser(np.hypot(x, z - 68) < 3, np.array((58, 54, 64.)))
    t._poser((np.abs(x) < 2) & (z > 74) & (z < 78), np.array((206, 172, 104.)))                       # le godet à huile
    return M.peindre(t)


def pylone():
    """Pylône de treillis : quatre montants qui se rejoignent, deux traverses, leurs isolateurs de verre."""
    t = E.Toile(84, 196, 20, 20, 4)
    a, b = E.C["acier_3"], E.C["acier_5"]
    s = E.C["acier_2"]
    x0, pied = 42, 188

    def trait(p, q, teinte, e):
        (xa, za), (xb, zb) = p, q
        ax, ay, bx, by = x0 + xa, pied - za, x0 + xb, pied - zb
        k = np.clip(((t.x - ax) * (bx - ax) + (t.y - ay) * (by - ay)) / max(1e-6, (bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        t._poser(np.hypot(t.x - ax - k * (bx - ax), t.y - ay - k * (by - ay)) < e, np.array(teinte, float), trait=False)
    for dx in (-13, 13):                                  # les dés de béton
        t._poser(np.hypot((t.x - x0 - dx) / 5, (t.y - pied) / 3) < 1, np.array(E.C["beton_5"], float))
    demi = lambda z: 12.5 - 9.0 * min(1.0, z / 118.0)
    for z in range(0, 150, 15):                           # croisillons, ceux du fond plus sombres
        z1 = z + 15
        trait((-demi(z) * 0.55, z + 3), (demi(z1) * 0.55, z1 + 3), s, 0.9)
        trait((-demi(z), z), (demi(z1), z1), a, 1.0)
        trait((demi(z), z), (-demi(z1), z1), a, 1.0)
        trait((-demi(z1), z1), (demi(z1), z1), a, 1.0)
    for cote, teinte in ((-1, b), (1, a)):
        trait((cote * demi(0), 0), (cote * demi(118), 118), teinte, 1.5)
        trait((cote * demi(118), 118), (cote * 1.5, 182), teinte, 1.5)
    for z, l in ((150, 22), (178, 31)):                   # traverses, deux points de fixation par côté
        trait((-l, z + 2), (l, z + 2), b, 1.6)
        for cote in (-1, 1):
            trait((cote * l, z + 2), (cote * 2.5, z + 9), a, 1.0)
            trait((cote * l, z), (cote * l, z - 9), E.C["verre_2"], 1.4)
            for k in (2, 5, 8):
                trait((cote * l - 2.4, z - k), (cote * l + 2.4, z - k), E.C["verre_5"], 0.9)
    return t.image()


# ------------------------------------------------------------------ boutons
def volant():
    """Le volant d'une machine, pour les comptes de la cité."""
    t = F.Icone(24)
    t.poser(t.disque(24, 24, 21) & ~t.disque(24, 24, 14.5), "gris", 4, 0.1)
    for k in range(3):
        a = np.radians(20 + 60 * k)
        t.poser(t.tige((24 - 15 * np.cos(a), 24 - 15 * np.sin(a)), (24 + 15 * np.cos(a), 24 + 15 * np.sin(a)), r=2.3), "gris", 2, 0.16)
    t.poser(t.disque(24, 24, 5.6), "bronze", 4, 0.1)
    return t.rendre()


def icone_arbre():
    """Un arbre, deux poulies, une courroie qui descend."""
    t = F.Icone(24)
    t.poser(t.poly([(29, 12), (33, 12), (39, 40), (35, 40)]), "bois", 1.5, 0.05)
    t.poser(t.poly([(43, 12), (46, 12), (46, 40), (43, 40)]), "bois", 1.5, 0.15)
    t.poser(t.tige((3, 13), (45, 13), r=3.2), "gris", 3, 0.16)
    t.poser(t.rect(6, 4, 15, 22), "bronze", 5)
    t.poser(t.rect(28, 5, 37, 21), "bois_clair", 5)
    t.poser(t.rect(18, 13, 23, 44), "gris", 2, -0.14)
    t.poser(t.disque(20.5, 13, 5), "bronze", 3, 0.1)
    t.poser(t.disque(40, 40, 6.5), "gris", 4, 0.1)
    return t.rendre()


def icone_ligne():
    """Un pylône et ses fils."""
    t = F.Icone(24)
    for z, creux in ((13, 5), (23, 4)):                    # les fils filent des deux côtés
        for x0, x1 in ((-2, 7), (41, 50)):
            t.poser(t.tige((x0, z + (creux if x0 < 0 else 2)), (x1, z + (creux if x1 > 48 else 2)), r=0.9), "nuit", 1, trait=0)
    t.poser(t.tige((13, 46), (22, 14), (24, 3), r=2.0), "gris", 2, 0.2)
    t.poser(t.tige((35, 46), (26, 14), (24, 3), r=2.0), "gris", 2, 0.1)
    for a, b in (((15, 40), (31, 31)), ((33, 40), (17, 31)), ((19, 31), (29, 22)), ((29, 31), (19, 22))):
        t.poser(t.tige(a, b, r=1.1), "gris", 1, 0.0, trait=0.3)
    for z, l in ((11, 18), (21, 15)):
        t.poser(t.tige((24 - l, z), (24 + l, z), r=1.6), "gris", 2, 0.24)
        for s in (-1, 1):
            t.poser(t.disque(24 + s * (l - 1), z + 3.5, 2.3), "eau", 2, 0.2)
    return t.rendre()


# ------------------------------------------------------------------ les tableaux des fenêtres
def toile_plate(w, h, teinte):
    t = Iso(w, h, 0, 0)
    t.c[:] = teinte
    t.op[:] = True
    return t


def tableau_atelier():
    """Un atelier de 1860 : l'arbre court sous le plafond, ses courroies tombent sur les tours et les métiers."""
    w, h = 624, 132
    t = toile_plate(w, h, (72, 52, 54))
    x, y = t.x, t.y
    t.c[:] = I.brique((112, 74, 66), 91)(x, h - y) * (0.72 + 0.28 * np.clip(y / 90, 0, 1))[..., None]
    for k in range(7):                                    # grandes fenêtres cintrées, le jour entre de biais
        cx = 46 + k * 89
        m = (np.abs(x - cx) < 25) & (y > 40) & (y < 92) | (np.hypot(x - cx, (y - 40) * 1.3) < 25)
        t._poser(m, np.array((88, 62, 58.)))
        m = (np.abs(x - cx) < 22) & (y > 40) & (y < 89) | (np.hypot(x - cx, (y - 40) * 1.3) < 22)
        jour = np.array((176, 196, 200.)) * (0.82 + 0.3 * np.clip((60 - y) / 50 + (x - cx) / 90, 0, 1))[..., None]
        bois = ((x - cx + 22) % 11 < 1.2) | (y % 12 < 1.2)
        t._poser(m, np.where(bois[..., None], np.array((70, 72, 84.)), jour), False)
    sol = y > 108
    t.c[sol] = (planches((116, 84, 62), 8, 9)(y * 2.2, x) * (0.8 + 0.3 * np.clip((y - 108) / 24, 0, 1))[..., None])[sol]
    for k in range(7):                                    # la lumière des fenêtres, à plat sur le plancher
        cx = 46 + k * 89 + (y - 100) * 1.1
        m = sol & (np.abs(x - cx) < 20)
        t.c[m] = np.clip(t.c[m] * 1.28, 0, 255)
    ligne = lambda p, q, e, c: t._poser(np.hypot(x - p[0] - np.clip(((x - p[0]) * (q[0] - p[0]) + (y - p[1]) * (q[1] - p[1])) / ((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2), 0, 1) * (q[0] - p[0]),
                                                 y - p[1] - np.clip(((x - p[0]) * (q[0] - p[0]) + (y - p[1]) * (q[1] - p[1])) / ((q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2), 0, 1) * (q[1] - p[1])) < e, np.array(c, float))
    # poutre du plafond et chaises de fonte
    t._poser(y < 9, planches((92, 64, 50), 5, 9)(y, x))
    for k in range(9):
        cx = 20 + k * 74
        t._poser((np.abs(x - cx) < 5 - (y - 9) * 0.12) & (y >= 9) & (y < 26), np.array((66, 82, 78.)))
    # l'arbre
    yy = 27
    m = np.abs(y - yy) < 3
    t._poser(m, np.array((150, 154, 168.)) * (1.25 - 0.14 * (y - yy + 3))[..., None])
    # le grand volant, à gauche, et la courroie maîtresse
    cx, cy, r = 62, 92, 36
    d, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
    for dx in (-9, 9):
        ligne((cx + dx, cy), (96 + dx * 0.9, yy), 2.6, (140, 96, 64) if dx < 0 else (118, 78, 54))
    m = (np.abs(d - r) < 5) | ((np.abs(np.sin(a * 3 + 0.5)) * d < 3.2) & (d < r)) | (d < 7)
    t._poser(m, np.array((92, 96, 112.)) * (1.2 - 0.5 * np.clip((y - cy + r) / (2 * r), 0, 1))[..., None])
    t._poser(d < 3.5, np.array(LAITON, float))
    t._poser((np.abs(x - 96) < 11) & (np.abs(y - yy) < 11), np.array((196, 150, 104.)) * (1.2 - 0.045 * (y - yy + 11))[..., None])
    # machines et courroies
    for i, mx in enumerate((168, 258, 346, 436, 528)):
        px = mx + (10 if i % 2 else -12)
        for dx in (-5, 5):
            ligne((px + dx * 1.2, yy), (mx + dx, 84), 2.0, (140, 96, 64) if dx < 0 else (118, 78, 54))
        t._poser((np.abs(px - x) < 8) & (np.abs(y - yy) < 9), np.array((196, 150, 104.)) * (1.2 - 0.05 * (y - yy + 9))[..., None])
        vert, sombre = np.array((78, 100, 94.)), np.array((54, 70, 70.))
        if i % 2 == 0:                                    # un tour : banc, poupée, mandrin, copeaux
            t._poser((np.abs(x - mx - 14) < 42) & (np.abs(y - 99) < 4), vert)
            for s in (-20, 46):
                t._poser((np.abs(x - mx - s) < 5 + (y - 100) * 0.3) & (y > 101) & (y < 120), sombre)
            t._poser((np.abs(x - mx + 2) < 15) & (y > 78) & (y < 96), vert * 1.12)
            t._poser((np.abs(x - mx) < 8) & (np.abs(y - 84) < 7), np.array((168, 124, 84.)))
            t._poser((np.abs(x - mx - 18) < 5) & (np.abs(y - 88) < 7), np.array((150, 154, 168.)))
            t._poser((np.abs(x - mx - 34) < 15) & (np.abs(y - 88) < 2.4), np.array((206, 212, 220.)))
            t._poser((np.abs(x - mx - 50) < 5) & (y > 81) & (y < 96), vert)
        else:                                             # une presse : montants, volant, mandrin qui descend
            t._poser((np.abs(x - mx) < 21) & (y > 110) & (y < 120), sombre)
            t._poser((np.abs(x - mx) < 16) & (y > 74) & (y < 112), vert)
            t._poser((np.abs(x - mx) < 9) & (y > 92) & (y < 106), np.array((38, 30, 38.)))
            t._poser((np.abs(x - mx) < 3) & (y > 90) & (y < 101), np.array((206, 212, 220.)))
            t._poser(np.hypot(x - mx, y - 84) < 11, np.array((92, 96, 112.)))
            t._poser(np.hypot(x - mx, y - 84) < 6, vert * 0.8)
            t._poser(np.hypot(x - mx, y - 84) < 2.5, np.array(LAITON, float))
    return M.peindre(t)


def reduire(im, e):
    """Plus petit sans perdre la netteté : moyenne, puis couleurs de la palette et bords francs."""
    if e == 1.0:
        return im
    a = np.asarray(im.convert("RGBA")).astype(float)
    a[..., :3] *= a[..., 3:] / 255                        # la transparence ne noircit pas les bords
    n = (max(1, round(im.width * e)), max(1, round(im.height * e)))
    p = np.dstack([np.asarray(Image.fromarray(a[..., k].astype(np.float32)).resize(n, Image.BOX)) for k in range(4)])
    p[..., :3] = p[..., :3] / np.maximum(p[..., 3:], 1) * 255
    p[..., 3] = np.where(p[..., 3] > 110, 255, 0)
    return AQ.quantifier(Image.fromarray(p.clip(0, 255).astype(np.uint8), "RGBA"), E.PALETTE)


def tableau_ligne():
    """La nuit tombe : de la centrale qui fume, la ligne franchit les collines jusqu'à la ville allumée."""
    w, h = 624, 132
    C = E.C
    rng = np.random.default_rng(31)
    y, x = np.mgrid[:h, :w]
    bandes = [C[n] for n in ("nuit_1", "nuit_bleue_1", "nuit_bleue_2", "nuit_bleue_3", "lointain_1", "lointain_2")]
    trame = np.array([[0, 2], [3, 1]])[y % 2, x % 2] / 4
    a = np.array(bandes, float)[np.clip((y / 92 * (len(bandes) - 1) + trame - 0.5).astype(int), 0, len(bandes) - 1)]
    for _ in range(80):
        a[int(rng.integers(50)), int(rng.integers(w))] = C["neige_2"]
    for base, amp, per, teinte, g in ((84, 12, 150., "nuit_bleue_2", 1), (98, 9, 96., "nuit_bleue_1", 2), (114, 5, 210., "nuit_2", 3)):
        crete = base - amp * (np.sin(x / per * 6.28 + g * 2) * 0.6 + np.sin(x / per * 15 + g) * 0.25) - 2 * _bruit(x // 3, x * 0, g)
        a[y > crete] = C[teinte]
    im = Image.fromarray(np.dstack([a.astype(np.uint8), np.full((h, w), 255, np.uint8)]), "RGBA")
    nuit = np.array((0.44, 0.48, 0.68, 1))

    def poser(nom, cx, pied, ech=1.0, sombre=1.0, lampes=True):
        b = Image.open(os.path.join(ASSETS, nom + ".png")).convert("RGBA")
        couches = [AQ.quantifier(Image.fromarray((np.asarray(b) * (nuit * (sombre, sombre, sombre, 1))).astype(np.uint8), "RGBA"), E.PALETTE)]
        if lampes and os.path.exists(os.path.join(ASSETS, nom + "_nuit.png")):
            couches.append(Image.open(os.path.join(ASSETS, nom + "_nuit.png")).convert("RGBA"))
        for c in couches:
            c = reduire(c, ech)
            im.paste(c, (cx - c.width // 2, pied - c.height), c)
    poser("sprites/moderne/centrale_electrique", 74, 130, 0.42)
    pyl = np.asarray(pylone()) * (0.5, 0.54, 0.72, 1)
    places = [(168, 128, 0.62), (272, 120, 0.56), (372, 116, 0.5), (462, 122, 0.5)]
    fils = np.asarray(im).copy()
    bouts = [(112, 92, 3)] + [(px, pied - 180 * e, 31 * e) for px, pied, e in places] + [(536, 82, 3)]
    for (xa, ya, la), (xb, yb, lb) in zip(bouts, bouts[1:]):
        for s in (-1, 1):
            for k in np.linspace(0, 1, 400):
                px, py = xa + s * la + (xb + s * lb - xa - s * la) * k, ya + (yb - ya) * k + 34 * k * (1 - k)
                fils[int(py), int(px), :3] = C["acier_2"]
    im = Image.fromarray(fils, "RGBA")
    for px, pied, e in places:
        c = reduire(Image.fromarray(pyl.astype(np.uint8), "RGBA"), e)
        im.paste(c, (px - c.width // 2, pied - c.height), c)
    for nom, cx, pied in (("immeuble_4", 534, 124), ("immeuble_6", 602, 126), ("immeuble_5", 566, 132), ("immeuble_2", 500, 131)):
        poser("sprites/moderne/" + nom, cx, pied, 0.42)
    return im


# ------------------------------------------------------------------
def ecrire():
    faits, ind, mod = [], [], []

    def un(im, rel, ou):
        chemin = os.path.join(ASSETS, rel)
        os.makedirs(os.path.dirname(chemin), exist_ok=True)
        im.save(chemin)
        ou.append(rel)
    brut = [salle_machine(k / N)[0] for k in range(N)]
    ims, _ = I.serrer(brut)
    un(I.planche_images([I.boucher(i) for i in ims]), DOSSIER + "/salle_machine.png", ind)
    print("cadre", ims[0].width // 2, ims[0].height // 2, "fumée", I.sommet(brut, salle_machine()[1]))
    un(palier().crop((8, 4, 36, 90)), DOSSIER + "/palier.png", ind)
    un(pylone(), DOSSIER + "/pylone.png", mod)
    un(volant(), "ui/energie/volant.png", ind)
    un(icone_arbre(), "ui/energie/icone_arbre.png", ind)
    un(icone_ligne(), "ui/energie/icone_ligne.png", ind)
    un(tableau_atelier(), "ui/energie/tableau_atelier.png", ind)
    un(tableau_ligne(), "ui/energie/tableau_ligne.png", mod)
    for f, l in ((AQ.PAL_PL, ind), (AQ.AB.PAL_ANTIQ, ind), (E.FICHIER, mod)):
        d = json.load(open(f, encoding="utf-8"))
        neufs = [q for q in l if q not in d["assets"]]
        if neufs:                                         # à la suite, sans rebrasser la liste
            brut = open(f, encoding="utf-8").read()
            dernier = '"%s"' % d["assets"][-1]
            k = brut.rindex(dernier) + len(dernier)
            creux = brut[brut.rindex("\n", 0, k):k - len(dernier)]
            brut = brut[:k] + "".join(',%s"%s"' % (creux, q) for q in neufs) + brut[k:]
            assert set(json.loads(brut)["assets"]) == set(d["assets"]) | set(l)
            with open(f, "w", encoding="utf-8") as s:
                s.write(brut)


if __name__ == "__main__":
    if "--planche" in sys.argv:
        heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
        a = salle_machine(0.1)[0]
        vues = [a, salle_machine(0.35)[0], palier(), pylone(), heros, volant(), icone_arbre(), icone_ligne(), tableau_atelier(), tableau_ligne()]
        E.planche(vues, sys.argv[sys.argv.index("--planche") + 1], 1300)
    else:
        ecrire()
