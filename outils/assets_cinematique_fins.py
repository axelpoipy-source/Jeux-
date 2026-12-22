#!/usr/bin/env python3
"""Grands décors détaillés de la cinématique d'ouverture (demande d'Axel, 22/12 : « épique », « beaucoup
de détail », la tribu ancrée dans son décor). Peints au pixel fin (1280 x 456 : le tableau de 640 x 228
unités), en composant les arbres, herbes et bâtiments déjà dessinés pour le jeu avec des sols, murailles et
foules peints ici ; tout est ramené aux palettes de data/palettes/.
Repère : x en pixels fins (640 = milieu du tableau), y depuis le haut.
Usage : python3 outils/assets_cinematique_fins.py [nom…]"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "cinematique")
L, H = 1280, 456
PAL = {}
for nom in ("prehistoire", "prehistoire_pixellab", "antiquite", "antiquite_pixellab", "cinematique"):
    with open(os.path.join(RACINE, "data", "palettes", nom + ".json"), encoding="utf-8") as f:
        PAL.update(json.load(f)["couleurs"])
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32
Y, X = np.mgrid[0:H, 0:L].astype(float)
HERBE = ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"]


def rvb(nom):
    c = PAL[nom]
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


TEINTES = np.array(sorted({rvb(n)[:3] for n in PAL}), np.int32)
_proche = np.zeros((64, 64, 64), np.uint8)
_g = np.stack(np.meshgrid(*[np.arange(64) * 4 + 2] * 3, indexing="ij"), -1).reshape(-1, 3)
_proche[:] = np.concatenate([((b[:, None] - TEINTES[None]) ** 2 @ np.array([3, 4, 2])).argmin(1)
                             for b in np.array_split(_g, 64)]).reshape(64, 64, 64)


def ramener(a):
    """Chaque pixel prend la teinte la plus proche des palettes ; la transparence est franche."""
    exact = {t: i for i, t in enumerate(map(tuple, TEINTES))}
    plat = a[..., 0].astype(int) << 16 | a[..., 1].astype(int) << 8 | a[..., 2]
    connus = np.isin(plat, [t[0] << 16 | t[1] << 8 | t[2] for t in exact])
    r = TEINTES[_proche[a[..., 0] >> 2, a[..., 1] >> 2, a[..., 2] >> 2]].astype(np.uint8)
    out = a.copy()
    out[..., :3] = np.where(connus[..., None], a[..., :3], r)
    out[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    out[out[..., 3] == 0] = 0
    return out


def grille(graine, u, v):
    """Bruit doux de 0 à 1 lu en des points quelconques."""
    g = np.random.default_rng(graine).random((256, 256))
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
    tu, tv = u - iu, v - iv
    tu, tv = tu * tu * (3 - 2 * tu), tv * tv * (3 - 2 * tv)
    f = lambda a, b: g[(iv + b) & 255, (iu + a) & 255]
    return (f(0, 0) * (1 - tu) + f(1, 0) * tu) * (1 - tv) + (f(0, 1) * (1 - tu) + f(1, 1) * tu) * tv


def bruit(graine, maille, octaves=5, etire=1.0, x=None, y=None):
    x, y = X if x is None else x, Y if y is None else y
    t, p, r = 0.0, 0.0, 1.0
    for k in range(octaves):
        t = t + r * grille(graine + 31 * k, x / (maille * etire) + 9.7 * k, y / maille + 5.3 * k)
        p, r, maille = p + r, r * 0.52, maille / 2
    return t / p


def crete(graine, base, ampl, maille):
    return base + (bruit(graine, maille, 5, 1.0, np.arange(L, dtype=float), np.zeros(L)) - 0.5) * 2 * ampl


def relief(b, dx=0, dy=-1, force=9.0):
    y = np.clip(np.arange(b.shape[0]) - dy * 2, 0, b.shape[0] - 1)
    x = np.clip(np.arange(b.shape[1]) - dx * 2, 0, b.shape[1] - 1)
    return (b - b[y][:, x]) * force


def lisse(v, a, b):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Toile:
    def __init__(self, l=L, h=H):
        self.p = np.zeros((h, l, 4), np.uint8)

    def rampe(self, v, noms, masque=None):
        h, l = self.p.shape[:2]
        v = np.clip(np.broadcast_to(v, (h, l)), 0, 0.9999) * (len(noms) - 1)
        s = np.tile(BAYER, (h // 4 + 1, l // 4 + 1))[:h, :l]
        t = np.array([rvb(n) for n in noms], np.uint8)[np.clip(np.floor(v) + (v % 1 > s), 0, len(noms) - 1).astype(int)]
        if masque is None:
            self.p[:] = t
        else:
            self.p[masque] = t[masque]

    def aplat(self, masque, nom):
        self.p[masque] = rvb(nom)

    def rect(self, x, y, l, h, nom):
        x0, y0 = max(0, int(x)), max(0, int(y))
        self.p[y0:max(y0, int(y + h)), x0:max(x0, int(x + l))] = rvb(nom)

    def ombrer(self, masque, force):
        """Assombrit vers le bleu de la nuit ce qui est déjà peint (force de 0 à 1, par pixel ou unique)."""
        f = np.broadcast_to(force, masque.shape)[masque][:, None]
        n = np.array(rvb("nuit_1")[:3])
        self.p[masque, :3] = (self.p[masque, :3] * (1 - f) + n * f).astype(np.uint8)

    def poser(self, im, x, y, ombre=0.45, teinte=None):
        """Pose une image par son pied (x, y), avec l'ombre de son contact au sol."""
        a = np.array(im.convert("RGBA"))
        if teinte:
            c, k = np.array(rvb(teinte[0])[:3]), teinte[1]
            a[..., :3] = (a[..., :3] * (1 - k) + c * k).astype(np.uint8)
        h, l = a.shape[:2]
        x0, y0 = int(x - l / 2), int(y - h)
        if ombre:
            base = np.nonzero(a[-max(4, h // 6):, :, 3].max(0) > 0)[0]
            if len(base):
                bx, bl = x0 + (base[0] + base[-1]) / 2, (base[-1] - base[0]) / 2 + 6
                hh, ll = self.p.shape[:2]
                yy, xx = np.mgrid[0:hh, 0:ll]
                d = np.hypot((xx - bx - bl * 0.18) / (bl * 1.15), (yy - y + 3) / max(4, bl * 0.3))
                m = (d < 1) & (self.p[..., 3] > 0)
                self.ombrer(m, ombre * np.clip(1.6 - 1.4 * d, 0, 1))
        self.coller(a, x0, y0)

    def coller(self, a, x0, y0):
        h, l = a.shape[:2]
        hh, ll = self.p.shape[:2]
        sy, sx = max(0, -y0), max(0, -x0)
        a = a[sy:max(sy, min(h, hh - y0)), sx:max(sx, min(l, ll - x0))]
        if a.size == 0:
            return
        z = self.p[y0 + sy:y0 + sy + a.shape[0], x0 + sx:x0 + sx + a.shape[1]]
        m = a[..., 3] > 127
        z[m] = a[m]

    def sauver(self, nom, palette=True):
        a = ramener(self.p) if palette else self.p
        Image.fromarray(a).save(os.path.join(SORTIE, nom + ".png"))
        print(nom, a.shape[1], a.shape[0])


def dessin(chemin, cadre=None, retourne=False):
    im = Image.open(os.path.join(RACINE, "assets", chemin + ".png")).convert("RGBA")
    if cadre:
        im = im.crop(cadre)
    im = im.crop(im.getbbox())
    return im.transpose(Image.FLIP_LEFT_RIGHT) if retourne else im


def plante(nom, retourne=False):
    return dessin("bibliotheque/%s_pl_3q" % nom, None, retourne)


# ------------------------------------------------------------------ la clairière de la tribu
SOL = 236               # l'horizon proche de la clairière
FEU = (640, 372)        # le foyer, au centre


def plan_du_sol(graine=200):
    """Coordonnées du sol vu en perspective : u en travers, v en profondeur."""
    h0 = crete(graine, SOL, 7, 260)
    p = np.clip((Y - h0) / (H - h0), 0, 1)
    d = 1 / (p + 0.22)
    return h0, p, (X - 640) * d * 0.55, 420 * d


def clairiere():
    """Le sol où la tribu s'installe : l'herbe, la terre battue autour du feu, les sentiers, les cailloux."""
    t = Toile()
    h0, p, u, v = plan_du_sol()
    sol = Y > h0
    g = bruit(201, 60, 5, 1.0, u, v)
    fin = bruit(202, 10, 3, 1.0, u, v)
    val = 0.42 + relief(g, 0, -1, 1.2) + (g - 0.5) * 0.7 + (fin - 0.5) * 0.5 - 0.20 * p + 0.16 * np.exp(-p * 9)
    val -= 0.35 * lisse(np.abs(X - 640), 380, 660)
    t.rampe(val, HERBE, sol)
    # la terre battue : une aire autour du feu, des sentiers vers les abris et vers la vallée
    aire = np.hypot((X - FEU[0]) / 300, (Y - FEU[1] - 2) / 58)
    for x1, y1, l in ((300, 300, 20), (980, 304, 20), (478, 268, 13), (820, 268, 13), (560, 470, 46)):
        s = np.clip(((X - FEU[0]) * (x1 - FEU[0]) + (Y - FEU[1]) * (y1 - FEU[1]) * 9) / ((x1 - FEU[0]) ** 2 + 9 * (y1 - FEU[1]) ** 2), 0, 1)
        cx, cy = FEU[0] + (x1 - FEU[0]) * s, FEU[1] + (y1 - FEU[1]) * s
        cx = cx + 26 * np.sin(s * 5.0 + x1) * s                    # un sentier ne va jamais droit
        aire = np.minimum(aire, np.hypot((X - cx) / (l * (1.15 - 0.5 * s)), (Y - cy) / (l * 0.42)) * (0.92 + 0.12 * s))
    # le chemin qui part vers la rivière, au loin
    aire = np.minimum(aire, np.abs(X - (640 + 60 * np.sin((Y - SOL) / 40.0))) / (3 + 40 * p) + 40 * np.clip(0.0 - p, 0, 1))
    aire = aire + (bruit(203, 34, 4, 1.6) - 0.5) * 0.75
    terre = sol & (aire < 1)
    grain = 0.5 * bruit(204, 5, 3, 1.2, X, Y * 2.4) + 0.5 * bruit(206, 42, 4, 1.0, u, v)
    vt = 0.52 + (grain - 0.5) * 1.5 + relief(grain, 0, -1, 0.9) + 0.22 * (1 - np.clip(aire, 0, 1)) - 0.12 * p
    t.rampe(vt, ["terre_1", "terre_2", "terre_3", "terre_4", "sable_2"], terre)
    t.ombrer(sol & (aire >= 1) & (aire < 1.10), 0.25)
    # les cailloux, chacun avec sa lumière et son ombre
    rng = np.random.default_rng(205)
    for _ in range(420):
        x, y = rng.uniform(0, L), SOL + (H - SOL) * rng.random() ** 0.8
        k = 0.5 + 2.6 * (y - SOL) / (H - SOL)
        if not (0 <= int(y) < H) or not terre[int(y), int(x)] and rng.random() < 0.75:
            continue
        w, h = k * rng.uniform(0.8, 2.0), k * rng.uniform(0.6, 1.1)
        t.rect(x - w, y, 2 * w + 1, 1, "terre_1")
        t.rect(x - w, y - h, 2 * w, h, "pierre_1")
        t.rect(x - w, y - h, 2 * w - 1, max(1, h * 0.45), "pierre_2")
    # l'herbe se dresse en touffes, de plus en plus hautes vers nous
    for _ in range(5200):
        y = SOL + 2 + (H - SOL + 6) * rng.random() ** 0.75
        x = rng.uniform(0, L)
        yy, xx = min(H - 1, int(y)), int(x)
        if not sol[yy, xx] or terre[yy, xx]:
            continue
        k = (y - SOL) / (H - SOL)
        haut = int(3 + 9 * k * rng.uniform(0.5, 1.2))
        ton = int(np.clip(1.6 + 3.2 * rng.random() - 1.4 * lisse(abs(x - 640), 380, 660), 1, 5))
        for b in range(int(2 + 3 * k)):
            bx, pen = x + rng.uniform(-3, 3) * (0.6 + k), rng.uniform(-0.35, 0.35)
            for j in range(haut):
                px, py = int(bx + pen * j), int(y - j)
                if 0 <= px < L and 0 <= py < H:
                    t.p[py, px] = rvb(HERBE[max(0, min(5, ton - 1 + (j > haut * 0.35) + (j > haut * 0.8)))])
    # des buissons et des touffes brisent la ligne d'horizon
    for x in range(250, 1040, 9):
        k = rng.uniform(3, 9) * (0.6 + 0.8 * grille(207, np.array([x / 60.0]), np.array([0.5]))[0])
        if abs(x - 650) > 14 and rng.random() < 0.75:
            arbres_ronds(t, 2000 + x, 1, x - 3, x + 3, h0[x] + 2, h0[x] + 6, (k, k + 2))
    # de vraies plantes du jeu, à la lisière
    for nom, x, y in (("herbe/herbe_haute_1", 96, 318), ("herbe/fougere_1", 190, 286), ("buisson/buisson_vert_1", 60, 292), ("buisson/genet_1", 1190, 300),
                      ("herbe/herbe_haute_2", 1110, 330), ("buisson/buisson_vert_3", 1234, 326), ("herbe/fougere_2", 1046, 282), ("herbe/herbe_haute_3", 420, 264),
                      ("herbe/fougere_3", 1150, 392), ("herbe/herbe_haute_2", 120, 398), ("buisson/buisson_vert_2", 24, 384)):
        t.poser(plante(nom), x, y)
    t.sauver("clairiere")


def lisiere():
    """Les arbres de part et d'autre de la clairière, à trois profondeurs."""
    t = Toile()
    h0, _, _, _ = plan_du_sol()
    rng = np.random.default_rng(210)
    for loin, n, k in ((0.62, 26, 0.42), (0.36, 14, 0.7)):
        for i in range(n):
            x = rng.uniform(0, 1) ** 1.3 * 330
            x = x if i % 2 else L - x
            nom = ["arbre/pin_1", "arbre/sapin_2", "arbre/chene_2", "arbre/bouleau_1", "arbre/pin_3", "arbre/hetre_1"][int(rng.integers(0, 6))]
            im = plante(nom, rng.random() < 0.5)
            im = im.resize((int(im.width * k), int(im.height * k)), Image.NEAREST)
            t.poser(im, x, h0[int(np.clip(x, 0, L - 1))] + 6 + 14 * (1 - loin), 0, ("lointain_1", loin))
    for nom, x, y in (("arbre/chene_2", 60, 276), ("arbre/pin_1", 196, 262), ("arbre/bouleau_1", 1218, 280), ("arbre/pin_2", 1096, 264), ("arbre/sapin_1", 1160, 270)):
        t.poser(plante(nom), x, y, 0)
    t.sauver("lisiere")


def groupe(nom, pieces, touffes):
    """Un morceau du camp : bâtiments posés dans l'herbe (ombre au sol, touffes et pierres au pied)."""
    t = Toile()
    rng = np.random.default_rng(len(nom) * 7 + 11)
    for chemin, x, y, r in sorted(pieces, key=lambda q: q[2]):
        im = dessin(chemin, None, r)
        l = im.width / 2
        # l'ombre couchée, peinte pleine puis tramée : elle laisse voir le sol
        d = np.hypot((X - x - l * 0.25) / (l * 1.22), (Y - y + 4) / (l * 0.30))
        seuil = np.tile(BAYER, (H // 4, L // 4))
        t.aplat((d < 1) & (1.35 - d > seuil) & (t.p[..., 3] == 0), "nuit_1")
        t.poser(im, x, y, 0)
        for _ in range(int(l * touffes)):          # l'herbe recouvre le pied
            bx = x + rng.uniform(-1.05, 1.05) * l
            by = y + 2 - 0.10 * l * (abs(bx - x) / l) ** 2 * 2 + rng.uniform(-1, 3)
            for j in range(int(rng.integers(3, 9))):
                px, py = int(bx + rng.uniform(-0.3, 0.3) * j), int(by - j)
                if 0 <= px < L and 0 <= py < H:
                    t.p[py, px] = rvb(HERBE[min(5, 1 + j // 2)])
    t.sauver(nom)


def camp():
    groupe("camp_a", [("sprites/camp/hutte_mammouth_pl", 292, 312, False), ("sprites/camp/tas_bois_pl", 392, 322, False)], 0.5)
    groupe("camp_b", [("sprites/camp/hutte_herbes_pl", 984, 314, False), ("sprites/camp/sechoir_pl", 872, 312, False), ("sprites/camp/cadre_tanner_pl", 1082, 340, False)], 0.5)
    groupe("camp_c", [("sprites/tente_peaux", 492, 278, False), ("sprites/camp/hutte_herbes_pl", 796, 276, True), ("sprites/camp/hutte_mammouth_pl", 168, 356, True)], 0.5)


def avant_plan():
    """Tout près de nous, à contre-jour : un tronc et ses branches, de hautes herbes."""
    t = Toile()
    for nom, x, y, k, r in (("arbre/chene_4", -30, 500, 2, False), ("arbre/pin_2", 1296, 500, 2, True)):
        im = plante(nom, r).resize([d * k for d in plante(nom).size], Image.NEAREST)
        t.poser(im, x, y, 0, ("nuit_1", 0.80))
    for nom, x, y, k in (("herbe/herbe_haute_1", 150, 476, 2), ("herbe/fougere_1", 270, 492, 2), ("herbe/herbe_haute_2", 1120, 480, 2), ("herbe/fougere_2", 1010, 494, 2),
                         ("buisson/buisson_vert_1", 30, 486, 2), ("buisson/buisson_vert_2", 1240, 490, 2), ("herbe/herbe_haute_3", 400, 500, 2), ("herbe/herbe_haute_1", 880, 502, 2)):
        im = plante(nom)
        t.poser(im.resize((im.width * k, im.height * k), Image.NEAREST), x, y, 0, ("nuit_1", 0.72))
    t.sauver("avant_plan")


def cadre():
    """Les bords assombris du tableau, par paliers."""
    a = np.zeros((228, 480, 4), np.uint8)
    a[..., :3] = rvb("nuit_1")[:3]
    y, x = np.mgrid[0:228, 0:480]
    d = np.hypot((x - 239.5) / 300, (y - 113.5) / 175)
    a[..., 3] = np.round(lisse(d, 0.62, 1.12) * 14) / 14 * 150
    Image.fromarray(a).resize((960, 456), Image.NEAREST).save(os.path.join(SORTIE, "cadre.png"))
    print("cadre")


# ------------------------------------------------------------------ bâtir
PIERRE = ("pierre_2", "pierre_1", "roche_ombre", "gris_2")
DORE = ("or_4", "or_3", "or_2", "or_1")
BRIQUE = ("brique_3", "brique_2", "brique_1", "suie_1")
TUILE = ("brique_3", "brique_2", "brique_1")
CHAUME = ("sable_3", "sable_2", "sable_1")
ARDOISE = ("lointain_1", "ciel_1", "nuit_2")


def maconnerie(t, x, y, l, h, tons, graine=0, joint=(9, 5)):
    """Un pan de mur : lumière à gauche, ombre à droite, joints décalés et pierres inégales."""
    rng = np.random.default_rng(graine + int(x) * 3 + int(y))
    clair, moyen, ombre, noir = tons
    x, y, l, h = int(x), int(y), int(l), int(h)
    t.rect(x, y, l, h, moyen)
    for j, yy in enumerate(range(y, y + h, joint[1])):
        for xx in range(x - (joint[0] // 2 if j % 2 else 0), x + l, joint[0]):
            r = rng.random()
            a, b = max(x, xx), min(x + l, xx + joint[0] - 1)
            if b > a and r < 0.36:
                t.rect(a, yy, b - a, min(joint[1] - 1, y + h - yy), clair if r < 0.16 else ombre)
            if xx > x:
                t.rect(xx - 1, yy, 1, min(joint[1], y + h - yy), ombre)
        t.rect(x, min(y + h - 1, yy + joint[1] - 1), l, 1, ombre)
    t.rect(x, y, min(4, max(1, l // 14)), h, clair)
    o = min(10, max(1, l // 6))
    t.rect(x + l - o, y, o, h, ombre)
    t.rect(x + l - 1, y, 1, h, noir)


def fenetre(t, x, y, l, h, allumee, tons, arc=False):
    t.rect(x - 1, y - 1, l + 2, h + 2, tons[2])
    t.rect(x, y, l, h, "ampoule_2" if allumee else "nuit_2")
    if arc:
        t.rect(x, y, 1, 1, tons[2]); t.rect(x + l - 1, y, 1, 1, tons[2])
    if allumee:
        t.rect(x, y + h // 2, l, 1, "ampoule_1")
    t.rect(x + l // 2, y, 1, h, tons[2])
    t.rect(x - 1, y + h + 1, l + 2, 1, tons[0])


def maison(t, x, pied, l, h, tons, toit, graine, allume=0.3, pente=0.55, colombage=False):
    """Une maison de face : murs, fenêtres, porte, toit à deux pans de tuiles ou de chaume, cheminée."""
    rng = np.random.default_rng(graine)
    pied = int(pied)
    x, y = int(x), int(pied - h)
    if colombage:
        t.rect(x, y, l, h, "sable_3"); t.rect(x + l - l // 6, y, l // 6, h, "terre_4")
        for k in range(0, l + 1, max(8, l // 4)):
            t.rect(min(x + k, x + l - 2), y, 2, h, "terre_1")
        for yy in (y, y + h // 2):
            t.rect(x, yy, l, 2, "terre_1")
        for k in range(h // 2):
            t.rect(x + k * (l // 4) / max(1, h // 2), y + h // 2 - k, 2, 1, "terre_1")
    else:
        maconnerie(t, x, y, l, h, tons, graine)
    for yy in range(y + 6, pied - 16, 15):
        for xx in range(x + 6, x + l - 8, 13):
            fenetre(t, xx, yy, 5, 7, rng.random() < allume, tons)
    px = x + int(rng.integers(4, max(5, l - 9)))
    t.rect(px - 1, pied - 14, 10, 14, tons[3]); t.rect(px, pied - 13, 8, 13, "terre_1"); t.rect(px + 1, pied - 12, 2, 12, "terre_2")
    ht = int(l * pente)
    if rng.random() < 0.7:
        cx = x + l * (0.2 if rng.random() < 0.5 else 0.72)
        t.rect(cx, y - ht * 0.85, 6, ht * 0.7, tons[2]); t.rect(cx, y - ht * 0.85, 2, ht * 0.7, tons[1]); t.rect(cx - 1, y - ht * 0.85 - 2, 8, 2, tons[0])
    for j in range(ht):
        demi = (l / 2 + 4) * (j + 1) / ht
        yy = y - ht + j
        t.rect(x + l / 2 - demi, yy, demi * 2, 1, toit[1] if j % 4 else toit[2])
        t.rect(x + l / 2 - demi, yy, demi * 0.75, 1, toit[0] if j % 4 else toit[1])
        for xx in range(int(x + l / 2 - demi) + (j // 4 % 2) * 3, int(x + l / 2 + demi), 6):
            t.rect(xx, yy, 1, 1, toit[2])
    t.rect(x - 4, y, l + 8, 2, toit[2]); t.rect(x - 3, y + 2, l + 6, 1, tons[3])


def creneaux(t, x, y, l, tons, pas=8):
    for k in range(0, int(l), pas):
        t.rect(x + k, y - 5, pas * 0.6, 6, tons[1]); t.rect(x + k, y - 5, pas * 0.6, 1, tons[0]); t.rect(x + k, y - 5, 1, 6, tons[0])


def tour(t, x, pied, l, h, tons, graine=0, pointe=None, allume=0.4):
    rng = np.random.default_rng(graine + 77)
    y = pied - h
    maconnerie(t, x, y, l, h, tons, graine)
    t.rect(x - 3, y, l + 6, 7, tons[1]); t.rect(x - 3, y, l + 6, 1, tons[0]); t.rect(x - 3, y + 7, l + 6, 1, tons[3])
    creneaux(t, x - 3, y, l + 6, tons)
    for yy in range(int(y) + 18, int(pied) - 14, 24):
        fenetre(t, x + l // 2 - 2, yy, 4, 9, rng.random() < allume, tons, True)
    if pointe:
        for j in range(int(l * 1.15)):
            d = (l / 2 + 4) * (j + 1) / (l * 1.15)
            yy = y - l * 1.15 + j - 4
            t.rect(x + l / 2 - d, yy, 2 * d, 1, pointe[1]); t.rect(x + l / 2 - d, yy, d * 0.7, 1, pointe[0]); t.rect(x + l / 2 + d * 0.5, yy, d * 0.5, 1, pointe[2])


def arbres_ronds(t, graine, n, x0, x1, y0, y1, r=(4, 9)):
    rng = np.random.default_rng(graine)
    for x, y in sorted(((rng.uniform(x0, x1), rng.uniform(y0, y1)) for _ in range(n)), key=lambda q: q[1]):
        k = rng.uniform(*r)
        t.rect(x - 1, y - k, 2, k, "terre_1")
        for dx, dy, f in ((0, 0, 1), (-0.6, 0.35, 0.7), (0.65, 0.3, 0.7)):
            d = np.hypot(X - x - dx * k, (Y - y + k * 1.7 - dy * k) * 1.1)
            m = d < k * f
            t.rampe(0.55 - (X - x) / k * 0.22 - (Y - y + k * 1.7) / k * 0.28 + (grille(graine, X / 2, Y / 2) - 0.5) * 0.5, HERBE[:5], m)


# ------------------------------------------------------------------ les champs
def foin(t, x, y, k=1.0):
    """Une gerbe dressée, liée à mi-hauteur."""
    h = int(20 * k)
    for j in range(h):
        d = k * (7.5 - 4.5 * np.sin(np.pi * min(1, j / h * 1.05)) * (1 if j < h * 0.55 else 0.4) + (j > h * 0.7) * 1.5)
        t.rect(x - d, y - j, 2 * d, 1, "sable_2"); t.rect(x - d, y - j, d * 0.8, 1, "sable_3"); t.rect(x + d * 0.5, y - j, d * 0.5, 1, "sable_1")
        if j % 3 == 0:
            t.rect(x - d * 0.2, y - j, 1, 2, "terre_3")
    t.rect(x - 4 * k, y - h * 0.5, 8 * k, 2, "terre_2")


def champs():
    """Les blés mûrs d'un village : collines en parcelles, clocher, moulin, gerbes, chemin."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 860, (Y - 150) * 1.25) / 560, 0, 1) ** 1.7
    t.rampe(Y / 260 + (bruit(300, 60, 4, 6.0) - 0.5) * 0.12 + halo * 0.42, ["ciel_1", "ciel_2", "lointain_2", "futur_3", "ciel_3", "ciel_4", "sable_3", "blanc_chaud"])
    b = bruit(301, 70, 6, 3.6)
    m = b > 0.55 + 0.25 * np.abs(Y - 74) / 90
    t.rampe(0.60 + relief(b, 0, -1, 9.0) + halo * 0.3, ["lointain_2", "ciel_3", "ciel_4", "blanc_chaud", "blanc_chaud"], m)
    t.aplat(np.hypot(X - 860, Y - 140) < 20, "blanc_chaud")
    for g, base, a, c in ((302, 176, 26, "lointain_2"), (303, 196, 18, "lointain_1")):
        t.aplat(Y > crete(g, base, a, 230), c)
    # les collines, découpées en parcelles
    for n, (g, base, a) in enumerate(((304, 214, 18), (305, 236, 14), (306, 262, 10))):
        c = crete(g, base, a, 300)
        zone = Y > c
        u, v = X / (120 + 40 * n) + 0.4 * bruit(g + 9, 160), (Y - c) / (26 + 12 * n) + X / 700
        parcelle = np.floor(u) * 7 + np.floor(v) * 13
        ton = np.random.default_rng(g).random(512)[(parcelle.astype(int)) & 511]
        raie = 0.5 + 0.5 * np.sin((X * (0.25 + ton * 0.5) + (Y - c) * (2.0 - ton * 3)) * (0.9 - n * 0.2))
        val = 0.38 + 0.30 * raie * (0.4 + ton) + 0.18 * np.exp(-(Y - c) / 9) + halo * 0.2
        ble = zone & (ton > 0.45)
        t.rampe(val, HERBE[1:], zone & ~ble)
        t.rampe(val, ["terre_3", "sable_1", "sable_2", "sable_3", "sable_3"], ble)
        haie = zone & ((u % 1 < 0.035) | (v % 1 < 0.10)) & (bruit(g + 5, 7, 2) > 0.36)
        t.aplat(haie, "vegetation_1"); t.aplat(np.roll(haie, -1, 0) & zone & ~haie, "vegetation_3")
        arbres_ronds(t, g, 26 - 6 * n, 0, L, base - 2, base + 26, (3 + n, 6 + 2 * n))
    # le village et son clocher
    for x, l, h, k in ((250, 40, 24, 1), (296, 46, 26, 2), (468, 44, 24, 3), (516, 38, 22, 4), (212, 34, 20, 5)):
        maison(t, x, 288 + k % 3 * 4, l, h, PIERRE, CHAUME if k % 2 else TUILE, 310 + k, 0.0, 0.6, k % 2 == 0)
    maconnerie(t, 366, 246, 78, 46, PIERRE, 3)
    for j in range(30):
        t.rect(362 + j * 0.9, 246 - j, 86 - j * 1.0, 1, "brique_3" if j % 4 else "brique_1"); t.rect(362 + j * 0.9, 246 - j, 30, 1, "roux_5" if j % 4 else "brique_2")
    for k in range(4):
        fenetre(t, 374 + k * 17, 258, 5, 16, False, PIERRE, True)
    tour(t, 346, 292, 24, 96, PIERRE, 8, ARDOISE, 0.0)
    t.rect(357, 146, 2, 14, "gris_2"); t.rect(353, 150, 10, 2, "gris_2")
    arbres_ronds(t, 320, 16, 190, 600, 296, 306, (7, 12))
    # le grand champ, moissonné à droite, encore debout à gauche
    c = crete(307, 300, 5, 420)
    p = np.clip((Y - c) / (H - c), 0, 1)
    d = 1 / (p + 0.2)
    u = (X - 700) * d * 0.5
    zone = Y > c
    rang = 0.5 + 0.5 * np.sin(u * 0.42)
    grain = bruit(308, 5, 3, 0.8, X, Y * 1.4)
    t.rampe(0.30 + 0.38 * rang + (grain - 0.5) * 0.7 + halo * 0.16 - 0.12 * p, ["terre_2", "terre_3", "sable_1", "sable_2", "sable_3"], zone)
    debout = zone & (X < 470 + 130 * (bruit(309, 60)[:, :1] - 0.5) - p * 210)
    t.rampe(0.46 + (bruit(311, 4, 2, 0.35) - 0.5) * 1.3 + 0.2 * np.exp(-p * 14) - 0.2 * p, ["terre_3", "sable_1", "sable_2", "sable_3", "or_4"], debout)
    # le chemin et ses ornières
    ch = np.abs(X - (1010 + 210 * p ** 0.8 * np.sin(p * 2.2) - 60 * p)) / (10 + 70 * p)
    t.rampe(0.55 + (grain - 0.5) * 0.9 - 0.35 * np.exp(-((ch - 0.5) / 0.12) ** 2), ["terre_1", "terre_2", "terre_3", "terre_4", "sable_2"], zone & (ch < 1))
    rng = np.random.default_rng(312)
    for _ in range(900):                 # le chaume coupé et l'herbe du chemin
        x, y = rng.uniform(0, L), rng.uniform(306, H)
        q = zone[int(y), int(x)] and not debout[int(y), int(x)]
        if q:
            hh = 1 + 5 * (y - 300) / 156
            t.rect(x, y - hh, 1, hh, ["sable_3", "sable_2", "terre_3"][int(rng.integers(0, 3))])
    for x, y, k in ((560, 324, 0.8), (640, 318, 0.7), (720, 326, 0.8), (806, 320, 0.7), (880, 330, 0.85), (600, 356, 1.2), (742, 366, 1.3), (900, 372, 1.4), (1120, 340, 1.0), (1060, 326, 0.8)):
        t.ombrer((np.hypot((X - x - 8 * k) / (14 * k), (Y - y) / (4 * k)) < 1), 0.4)
        foin(t, x, y, k); foin(t, x + 9 * k, y + 2, k * 0.9); foin(t, x - 8 * k, y + 1, k * 0.85)
    t.sauver("champs")


def figure(t, x, y, k, tunique, pique=0, casque="gris_4", arme=None, sens=1):
    """Un homme minuscule dans la foule."""
    t.rect(x - k, y - 2 * k, k, 2 * k, "brun_1"); t.rect(x + 1, y - 2 * k, k, 2 * k, "brun_1")
    t.rect(x - k, y - 5 * k, 2 * k + 1, 3 * k, tunique[0]); t.rect(x - k if sens < 0 else x + k, y - 5 * k, 1, 3 * k, tunique[1])
    t.rect(x - k + 1, y - 7 * k, 2 * k - 1, k, "peau_4"); t.rect(x - k, y - 8 * k, 2 * k + 1, k + 1, casque)
    if pique:
        for j in range(int(pique)):
            t.rect(x + sens * (2 + j * 0.18), y - 2 * k - j, 1, 1, "terre_3" if j < pique - 4 else "pierre_2")


def banniere(t, x, y, h, tons):
    t.rect(x, y - h, 2, h, "terre_2")
    for j in range(int(h * 0.42)):
        o = 2.5 * np.sin(j * 0.35)
        t.rect(x + 2 + o * 0.3, y - h + j, h * 0.30 + o, 1, tons[0] if j % 7 else tons[1])
    t.rect(x + h * 0.12, y - h + 3, 3, h * 0.3, "or_4")


ROUGE = ("ocre_rouge_2", "ocre_rouge_1")
BLEU = ("neon_2", "neon_1")


def troupes():
    """Deux armées en marche, rang après rang."""
    for nom, tons, sens, graine in (("troupe_rouge", ROUGE, 1, 330), ("troupe_bleue", BLEU, -1, 331)):
        t = Toile(720, 120)
        rng = np.random.default_rng(graine)
        for rangee in range(7):
            y = 62 + rangee * 9
            k = 1 + (rangee > 2) + (rangee > 5) * 0
            for x in range(10 + rangee * 3, 700, 7 + 2 * k):
                if rng.random() < 0.9:
                    figure(t, x + rng.integers(-1, 2), y + rng.integers(-1, 2), k, tons, (16 + 9 * k) * (rng.random() < 0.75), ["gris_4", "gris_3", "pierre_2"][int(rng.integers(0, 3))], None, sens)
            for x in range(60 + rangee * 37, 700, 190):
                banniere(t, x, y - 4, 40 + 5 * k, tons)
        t.sauver(nom)


def chateau(t, sol):
    """Une forteresse sur sa colline, une brèche dans le rempart."""
    pied = lambda x: int(sol[int(np.clip(x, 0, L - 1))]) + 8
    for x, l, h in ((742, 44, 128), (800, 60, 168), (872, 40, 140)):         # le donjon
        tour(t, x, 214, l, h, PIERRE, x, ARDOISE if l < 60 else None, 0.7)
    maison(t, 700, 216, 56, 50, PIERRE, ARDOISE, 41, 0.6, 0.8)
    maison(t, 912, 218, 64, 46, PIERRE, ARDOISE, 42, 0.6, 0.8)
    for x0, x1, y in ((560, 700, 206), (690, 960, 200), (960, 1130, 210)):
        maconnerie(t, x0, y, x1 - x0, 64, PIERRE, x0)
        creneaux(t, x0, y, x1 - x0, PIERRE)
    for x, h in ((548, 88), (676, 98), (954, 98), (1116, 86)):
        tour(t, x, 272, 34, h, PIERRE, x, None, 0.6)
    maconnerie(t, 800, 206, 60, 70, PIERRE, 5)                             # la porte
    t.aplat((np.abs(X - 830) < 16) & (Y < 274) & (Y > 236 - np.sqrt(np.clip(256 - (X - 830) ** 2, 0, None)) + 8), "nuit_1")
    for x in range(816, 846, 5):
        t.rect(x, 226, 1, 48, "gris_3")
    # la brèche, mordue dans le mur
    br = np.abs(X - 742 - 6 * np.sin(Y / 5.0)) < 20 - np.clip((Y - 200) / 5, 0, 16) + 7 * (bruit(340, 9) - 0.3)
    t.rampe(0.3 + 0.5 * bruit(341, 16), ["nuit_1", "suie_1", "brique_1"], br & (Y > 194) & (Y < 262))
    rng = np.random.default_rng(342)
    for _ in range(120):
        x, y = 742 + rng.normal(0, 26), 262 + abs(rng.normal(0, 9))
        k = rng.uniform(2, 7)
        t.rect(x, y, k, k * 0.7, "pierre_1"); t.rect(x, y, k, 1, "pierre_2"); t.rect(x, y + k * 0.7, k, 1, "roche_ombre")
    for x in (565, 693, 971, 1133, 830):
        banniere(t, x, 186 if x != 830 else 48, 34, BLEU)


def bataille():
    """Un siège au crépuscule : forteresse en feu, ciel de fumée, plaine labourée par les boulets."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 800, (Y - 232) * 1.3) / 620, 0, 1) ** 1.5
    t.rampe(Y / 420 + halo * 0.55 + (bruit(350, 70, 5, 5.0) - 0.5) * 0.2, ["nuit_1", "suie_1", "suie_2", "brique_1", "brique_2", "brique_3", "roux_5", "or_3"])
    b = bruit(351, 90, 6, 2.2)
    t.rampe(0.30 + relief(b, 1, 1, 8.0) + halo * 0.45, ["nuit_1", "suie_1", "suie_2", "suie_3", "brique_2", "brique_3"], (b > 0.50 + 0.12 * Y / 200) & (Y < 230))
    for g, base, a, c in ((352, 196, 22, "suie_3"), (353, 222, 14, "suie_2")):
        t.aplat(Y > crete(g, base, a, 200), c)
    sol = 262 - 40 * np.exp(-((X[0] - 840) / 330) ** 2) + (crete(354, 0, 4, 90))
    t.rampe(0.44 + relief(bruit(355, 26, 5, 2.0), 0, -1, 4.0) - (Y - sol) / 260, ["nuit_1", "vegetation_0", "terre_1", "vegetation_2", "terre_2"], Y > sol)
    chateau(t, sol)
    # la plaine : boue, ornières, cratères
    c = crete(356, 284, 5, 300)
    p = np.clip((Y - c) / (H - c), 0, 1)
    d = 1 / (p + 0.22)
    u, v = (X - 640) * d * 0.55, 420 * d
    g = bruit(357, 44, 5, 1.6, u, v)
    zone = Y > c
    t.rampe(0.40 + (g - 0.5) * 1.1 + (bruit(358, 5, 3) - 0.5) * 0.5 + 0.30 * np.exp(-p * 7) * halo ** 0.4 - 0.18 * p, ["nuit_1", "brun_2", "terre_1", "vegetation_1", "terre_2", "terre_3", "brique_3"], zone)
    rng = np.random.default_rng(359)
    for x, y in ((330, 330), (520, 352), (760, 336), (980, 356), (640, 392), (1090, 326), (220, 372)):
        k = 0.4 + (y - 290) / 110
        q = np.hypot((X - x) / (40 * k), (Y - y) / (10 * k))
        t.rampe(0.25 + 0.5 * q, ["nuit_1", "brun_2", "terre_1"], q < 1)
        t.aplat((q > 0.92) & (q < 1.12) & (Y < y), "terre_2"); t.aplat((q > 0.92) & (q < 1.15) & (Y >= y), "terre_3")
    for _ in range(90):                   # ce qui reste sur le champ : lances, boucliers, pierres
        x, y = rng.uniform(0, L), rng.uniform(300, H)
        k = 0.5 + (y - 300) / 110
        r = rng.random()
        if r < 0.45:
            pen = rng.uniform(-0.8, 0.8)
            for j in range(int(16 * k)):
                t.rect(x + pen * j, y - j * 0.9, max(1, k), 1, "terre_3" if j < 13 * k else "pierre_2")
        elif r < 0.6:
            t.aplat(np.hypot(X - x, (Y - y) * 2) < 5 * k, ["ocre_rouge_1", "neon_1"][int(rng.integers(0, 2))]); t.rect(x - 1, y - 1, 3, 2, "or_3")
        else:
            t.rect(x, y, 5 * k, 3 * k, "roche_ombre"); t.rect(x, y, 5 * k, 1, "pierre_1")
    t.sauver("bataille")


def canon():
    """Un canon de bronze sur son affût, tourné vers la droite."""
    t = Toile(150, 84)
    y, x = np.mgrid[0:84, 0:150].astype(float)
    a = np.deg2rad(-13)
    u, v = (x - 62) * np.cos(a) + (y - 34) * np.sin(a), -(x - 62) * np.sin(a) + (y - 34) * np.cos(a)
    # l'affût
    aff = (np.abs((y - 46) - (62 - x) * 0.42) < 5) & (x > 4) & (x < 74)
    t.rampe(0.6 - ((y - 46) - (62 - x) * 0.42) / 14, ["roux_1", "roux_2", "roux_3", "roux_4"], aff)
    for q in (18, 34, 52):
        t.aplat(aff & (np.abs(x - q) < 1.6), "gris_3")
    r = 11.5 - (u + 30) * 0.045
    tube = (np.abs(v) < r) & (u > -30) & (u < 72)
    t.rampe(0.55 - v / r * 0.5, ["bronze_1", "bronze_2", "bronze_3", "or_3", "or_4"] if "bronze_3" in PAL else ["or_1", "or_2", "or_3", "or_4"], tube)
    for q, l in ((-27, 2), (-8, 2), (16, 2), (44, 1.5), (69, 3)):
        b = (np.abs(v) < r + 2) & (np.abs(u - q) < l)
        t.rampe(0.65 - v / r * 0.45, ["or_1", "or_2", "or_3", "or_4"], b)
    t.aplat(np.hypot(u + 34, v) < 5, "or_2"); t.aplat(np.hypot(u + 35, v + 1.5) < 2, "or_4")
    # la roue
    d, an = np.hypot(x - 62, y - 56), np.arctan2(y - 56, x - 62)
    t.aplat((d < 23) & (np.abs(np.sin(an * 5)) < 0.9 / np.maximum(d * 0.32, 1)), "roux_3")
    t.rampe(0.55 - (y - 56) / 50 - (x - 62) / 60, ["roux_1", "roux_2", "roux_3", "roux_4", "roux_5"], (d < 25) & (d > 19))
    t.aplat((d < 26.5) & (d > 25), "gris_3")
    t.aplat(d < 5.5, "roux_2"); t.aplat(d < 3, "gris_4")
    t.sauver("canon")


def tour_brisee():
    """La tour qui tombe : seule, à part, pour basculer (pied au bas de l'image)."""
    t = Toile(72, 150)
    tour(t, 14, 150, 44, 128, PIERRE, 9, None, 0.8)
    a = t.p
    rng = np.random.default_rng(12)
    for y in range(118, 150):
        for x in range(72):
            if a[y, x, 3] and y > 128 + 10 * np.sin(x * 0.5) + rng.integers(0, 5):
                a[y, x] = 0
    t.sauver("tour")


def habits(source, sortie, chapeau, tunique, pique=False):
    """Un personnage du jeu rhabillé pour son époque : chapeau de paille ou casque, tunique, pique."""
    im = np.array(Image.open(os.path.join(RACINE, "assets", "sprites", source + ".png")).convert("RGBA"))[:, :720]
    lignes = im.shape[0] // 80
    hh = 150 if pique else 88
    out = np.zeros((lignes * hh, 720, 4), np.uint8)
    lum = im[..., :3].astype(int).sum(-1) / 3
    tons = np.array([rvb(n) for n in tunique], np.uint8)
    for j in range(lignes):
        for i in range(9):
            f = im[j * 80:j * 80 + 80, i * 80:i * 80 + 80].copy()
            ys, xs = np.nonzero(f[..., 3])
            if len(ys) < 60:
                continue
            haut = ys.min()
            cou, bas = haut + 21, ys.max() - 14
            r, g, b = [f[..., k].astype(int) for k in range(3)]
            l = lum[j * 80:j * 80 + 80, i * 80:i * 80 + 80]
            yy = np.mgrid[0:80, 0:80][0]
            tissu = (f[..., 3] > 0) & (yy > cou) & (yy < bas) & (l > 34) & ((r - b < 62) | (l > 190) | (l < 92))
            f[tissu] = tons[np.clip((l[tissu] - 34) / 150 * len(tons), 0, len(tons) - 1).astype(int)]
            tete = xs[ys < haut + 12]
            cx = int(round((tete.min() + tete.max()) / 2))
            c = np.zeros((hh, 80, 4), np.uint8)
            c[hh - 80:] = f
            o = hh - 80 + haut
            def r_(x, y, w, h, n):
                c[max(0, y):y + h, max(0, x):x + w] = rvb(n)
            if chapeau == "paille":
                r_(cx - 5, o - 3, 11, 6, "sable_2"); r_(cx - 4, o - 4, 9, 1, "sable_3"); r_(cx - 5, o + 1, 11, 2, "terre_2")
                r_(cx - 11, o + 3, 23, 2, "sable_2"); r_(cx - 11, o + 3, 13, 1, "sable_3"); r_(cx - 9, o + 5, 19, 1, "terre_3")
            elif chapeau == "casque":
                r_(cx - 6, o, 13, 7, "gris_4"); r_(cx - 5, o - 2, 11, 2, "gris_4"); r_(cx - 4, o - 2, 5, 6, "gris_5"); r_(cx + 4, o, 3, 7, "gris_3")
                r_(cx - 9, o + 6, 19, 2, "gris_3"); r_(cx - 9, o + 6, 10, 1, "gris_5"); r_(cx - 1, o - 4, 2, 3, "gris_5")
            if pique:
                mx = cx + 7
                for k in range(120):
                    x, y = int(mx + (k - 40) * 0.10), hh - 14 - k
                    if y >= 0:
                        r_(x, y, 2, 1, "terre_3" if k < 110 else "pierre_2")
                r_(int(mx + 6.6), hh - 14 - 122, 3, 9, "pierre_2")
            out[j * hh:j * hh + hh, i * 80:i * 80 + 80] = c
    a = ramener(out)
    Image.fromarray(a).save(os.path.join(SORTIE, sortie + ".png"))
    print(sortie, a.shape[1], a.shape[0], "%d lignes" % lignes)


def gens():
    habits("tribu_pl_homme_vetement_leger", "paysan", "paille", ["terre_1", "terre_2", "aiguille_2", "vegetation_3", "vegetation_4"])
    habits("tribu_pl_femme_vetement_leger", "paysanne", "paille", ["neon_1", "ciel_1", "lointain_1", "ciel_2", "ciel_4"])
    habits("tribu_pl_homme_vetement_chaud", "piquier", "casque", ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_3"], True)
    habits("tribu_pl_homme_vetement_chaud", "artilleur", "casque", ["brun_2", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_2"])


def oiseaux():
    """Un oiseau au loin, quatre temps du battement d'ailes."""
    t = Toile(64, 12)
    for i, h in enumerate((-4, -1, 3, -1)):
        for d in range(-7, 8):
            y = 6 + h * (abs(d) / 7) ** 0.8 - (1.4 if 1 < abs(d) < 5 else 0)
            t.rect(i * 16 + 8 + d, y, 1, 2 if abs(d) < 4 else 1, "nuit_2")
    t.sauver("oiseau")


def bouffees():
    """Des volutes de fumée en gris, teintées par le jeu : 18 grosseurs (2 à 36 px) sur 4 formes, sans jamais agrandir un pixel."""
    im = np.zeros((4 * 84, 18 * 84, 4), np.uint8)
    y, x = np.mgrid[-42:42, -42:42] + 0.5
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    for v in range(4):
        rng = np.random.default_rng(60 + v)
        lobes = [(0.0, 0.0, 0.62)] + [(0.52 * np.cos(a), 0.46 * np.sin(a), rng.uniform(0.3, 0.5)) for a in np.arange(9) * 0.7 + rng.uniform(0, 0.5, 9)]
        for i in range(18):
            r = 2.0 * (i + 1)
            haut = np.full(x.shape, -1.0)       # la hauteur du nuage, pour l'éclairer d'en haut à gauche
            jour = np.zeros(x.shape)
            for lx, ly, lr in lobes:
                dx, dy = (x / r - lx) / lr, (y / r - ly) / lr
                z = np.sqrt(np.clip(1 - dx * dx - dy * dy, 0, 1)) * lr
                m = (dx * dx + dy * dy < 1) & (z > haut)
                haut = np.where(m, z, haut)
                jour = np.where(m, 0.5 - 0.3 * dx - 0.42 * dy, jour)
            n = jour * 3 + (np.tile(trame, (21, 21)) - 0.5) * 0.9
            gris = np.select([n > 2.1, n > 1.2, n > 0.45], [255, 222, 186], 150)
            case = im[v * 84:v * 84 + 84, i * 84:i * 84 + 84]
            case[..., :3] = gris[..., None]
            case[..., 3] = (haut >= 0) * 255
    Image.fromarray(im).save(os.path.join(SORTIE, "bouffees.png"))


# ------------------------------------------------------------------ la même clairière, d'âge en âge
def place(t, tons, graine, joint=(12, 6)):
    """Le sol de la ville : pavé jusqu'aux murs, usé par les pas, une rosace autour du feu."""
    h0, p, u, v = plan_du_sol()
    m = Y > h0 + 4
    rang = np.floor(v / joint[1] * 0.55)
    col = u / joint[0] * 0.8 + 0.5 * (rang % 2)
    ton = np.random.default_rng(graine).random(1024)[(np.nan_to_num(np.floor(col) * 37 + rang * 101)).astype(int) & 1023]
    use = bruit(graine, 70, 4, 1.8)
    val = 0.30 + 0.34 * ton + 0.45 * (use - 0.5) - 0.12 * p - 0.30 * lisse(np.abs(X - 640), 360, 680)
    t.rampe(val, tons[::-1], m)
    joints = m & (((col % 1) < 0.08) | (((v / joint[1] * 0.55) % 1) < 0.14)) & (p > 0.06)
    t.ombrer(joints, 0.45)
    d = np.hypot((X - FEU[0]) / 150, (Y - FEU[1] - 2) / 32)                 # la rosace
    an = np.arctan2((Y - FEU[1] - 2) / 32, (X - FEU[0]) / 150)
    r = (d < 1) & m
    t.rampe(0.35 + 0.3 * ((np.floor(d * 5) + np.floor((an + np.pi) / (np.pi / 10))) % 2) + 0.3 * (use - 0.5), tons[::-1], r)
    t.ombrer(m & ((np.abs(d - 1) < 0.03) | (np.abs(d - 0.6) < 0.02)), 0.5)


def temple(t, x, pied, l, h, tons):
    clair, moyen, ombre, noir = tons
    for k in range(4):
        t.rect(x - 10 + k * 3, pied - 4 * (k + 1), l + 20 - k * 6, 4, moyen); t.rect(x - 10 + k * 3, pied - 4 * (k + 1), l + 20 - k * 6, 1, clair)
    y0, y1 = pied - h, pied - 16
    t.rect(x + 2, y0 + 10, l - 4, y1 - y0 - 10, noir)
    n = int(l // 17)
    for i in range(n + 1):
        cx = x + i * (l - 9) / n
        t.rect(cx, y0 + 12, 9, y1 - y0 - 12, moyen); t.rect(cx, y0 + 12, 3, y1 - y0 - 12, clair); t.rect(cx + 5, y0 + 12, 1, y1 - y0 - 12, ombre); t.rect(cx + 8, y0 + 12, 1, y1 - y0 - 12, ombre)
        t.rect(cx - 2, y0 + 10, 13, 3, clair); t.rect(cx - 2, y1 - 3, 13, 3, clair)
    t.rect(x - 5, y0, l + 10, 10, moyen); t.rect(x - 5, y0, l + 10, 2, clair)
    for k in range(int(l // 8)):
        t.rect(x + k * 8, y0 + 4, 3, 5, ombre)
    ht = int(l * 0.2)
    for j in range(ht):
        d = (l / 2 + 8) * (j + 1) / ht
        t.rect(x + l / 2 - d, y0 - ht + j, 2 * d, 1, ombre); t.rect(x + l / 2 - d, y0 - ht + j, 4, 1, clair); t.rect(x + l / 2 + d - 4, y0 - ht + j, 4, 1, moyen)


def vetir(sorte, sortie, tissu, jambes, robe=False, coiffe=None, ceinture="terre_1", bord=None):
    """Un personnage au manteau long rhabillé pour son époque, dans ses trois vues : le manteau devient une tunique
    ou une robe, les jambes des chausses. Peau, visage et gestes restent ceux du jeu."""
    peau = [(222, 148, 103), (147, 72, 60), (120, 52, 52), (189, 98, 72)]
    ton_t, ton_j = (np.array([rvb(n) for n in noms], np.uint8) for noms in (tissu, jambes))
    for vue in ("", "_face", "_dos"):
        im = np.array(Image.open(os.path.join(RACINE, "assets", "sprites", "tribu_pl_%s_vetement_chaud%s.png" % (sorte, vue))).convert("RGBA"))[:400, :720]
        c = im.shape[1] // 9
        out = np.zeros((5 * (c + 8), 9 * c, 4), np.uint8)
        yy, xx = np.mgrid[0:c, 0:c]
        for j in range(5):
            for i in range(9):
                f = im[j * c:j * c + c, i * c:i * c + c].copy()
                plein = f[..., 3] > 0
                if plein.sum() < 60:
                    continue
                ys, xs = np.nonzero(plein)
                haut, bas = ys.min(), ys.max()
                taille = bas - haut
                cou, ourlet = haut + int(taille * 0.31), bas - int(taille * 0.24)
                l = f[..., :3].astype(int).sum(-1) / 3
                chair = np.zeros((c, c), bool)
                for t in peau:
                    chair |= np.abs(f[..., :3].astype(int) - t).sum(-1) < 14
                rang = lambda n: np.clip((l - 22) / 112 * n, 0, n - 1).astype(int)
                corps = plein & ~chair & (yy > cou) & (yy <= ourlet) & (l > 14)
                f[corps] = ton_t[rang(len(ton_t))][corps]
                bas_ = plein & ~chair & (yy > ourlet) & (yy < bas - 5) & (l > 14)
                f[bas_] = ton_j[rang(len(ton_j))][bas_]
                if robe and j != 2:          # le tissu tombe droit jusqu'aux chevilles
                    g = (yy > ourlet - 3) & plein
                    hx = np.nonzero(g[ourlet - 2:ourlet + 1].any(0))[0]
                    if len(hx):
                        for y in range(ourlet - 1, bas - 2):
                            q = (y - ourlet) / max(1, bas - ourlet)
                            px = np.nonzero(plein[y])[0]
                            a = min(hx[0] - q * 2, px[0] if len(px) else 99); b = max(hx[-1] + q * 2, px[-1] if len(px) else 0)
                            a, b = int(round(a)), int(round(b))
                            for x in range(max(0, a), min(c - 1, b) + 1):
                                k = (x - a) / max(1, b - a)
                                n = len(ton_t) - 1.4 - 2.6 * k + 0.9 * np.sin(x * 1.5 + q)
                                f[y, x] = rvb("brun_1") if x in (a, b) or y == bas - 3 else ton_t[int(np.clip(n, 0, len(ton_t) - 1))]
                            if bord and y in (bas - 5, bas - 6):
                                f[y, a + 1:b] = rvb(bord)
                elif bord:
                    f[(yy == ourlet - 1) & corps] = rvb(bord)
                if ceinture:
                    mil = (xs.min() + xs.max()) / 2
                    f[(yy == haut + int(taille * 0.56)) & corps & ((np.abs(xx - mil) < 8) | (vue == ""))] = rvb(ceinture)
                d = np.zeros((c + 8, c, 4), np.uint8); d[8:] = f
                tete = xs[ys < haut + 12]
                cx, o = int(round((tete.min() + tete.max()) / 2)), haut + 8
                def r_(x, y, w, h, n):
                    d[max(0, y):max(0, y + h), max(0, x):max(0, x + w)] = rvb(n)
                if coiffe == "paille":
                    r_(cx - 5, o - 3, 11, 6, "sable_2"); r_(cx - 4, o - 4, 9, 1, "sable_3"); r_(cx - 5, o + 1, 11, 2, "terre_2")
                    r_(cx - 11, o + 3, 23, 2, "sable_2"); r_(cx - 11, o + 3, 13, 1, "sable_3"); r_(cx - 9, o + 5, 19, 1, "terre_3")
                elif coiffe:                 # un linge ou un capuchon sur les cheveux
                    clair, moyen, ombre = coiffe
                    chev = (d[..., 3] > 0) & (np.mgrid[0:c + 8, 0:c][0] < o + int(taille * 0.27))
                    v = d[..., :3].astype(int).sum(-1) / 3
                    for t in peau:
                        chev &= np.abs(d[..., :3].astype(int) - t).sum(-1) >= 14
                    yy2, xx2 = np.mgrid[0:c + 8, 0:c]
                    if vue != "_dos":
                        visage = (yy2 > o + 8) & ((xx2 > cx + 1) if vue == "" else (np.abs(xx2 - cx) < 6))
                        chev &= ~visage
                    lum = (cx - xx2) * 0.05 + (o + 8 - yy2) * 0.06
                    for m, n in ((lum > 0.35, clair), ((lum <= 0.35) & (lum > -0.3), moyen), (lum <= -0.3, ombre)):
                        d[chev & m] = rvb(n)
                    creux = chev & ~np.roll(d[..., 3] > 0, 1, 0)
                    d[creux] = rvb("brun_1")
                out[j * (c + 8):(j + 1) * (c + 8), i * c:i * c + c] = d
        a = ramener(out)
        Image.fromarray(a).save(os.path.join(SORTIE, sortie + vue + ".png"))
    print(sortie, a.shape[1], a.shape[0])


LIN = ["terre_2", "terre_4", "sable_2", "sable_3", "blanc_chaud"]
BLANC = ["or_1", "or_3", "or_4", "blanc_chaud", "blanc_chaud"]
BLEU = ["neon_1", "ciel_1", "lointain_1", "ciel_2", "ciel_3"]
GARANCE = ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_3", "ocre_rouge_3"]
OCRE = ["terre_1", "terre_2", "or_1", "or_2", "or_3"]
OLIVE = ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
CHAUSSE = ["brun_1", "terre_1", "terre_2", "terre_3"]
LINGE = ("blanc_chaud", "blanc_chaud", "ciel_4")


def costumes():
    # Moyen Âge : sarrau de laine, chausses, chapeau de paille ; robe longue et linge sur les cheveux
    vetir("homme", "serf_a", BLEU, CHAUSSE, False, "paille")
    vetir("homme", "serf_b", OLIVE, CHAUSSE, False, ("vegetation_4", "vegetation_3", "vegetation_1"))
    vetir("femme", "serve_a", GARANCE, CHAUSSE, True, LINGE)
    vetir("femme", "serve_b", OCRE, CHAUSSE, True, "paille")
    # le village des premiers cultivateurs : lin et laine tissés
    vetir("homme", "tisse_h", LIN, CHAUSSE, False, None, "terre_1", "ocre_rouge_2")
    vetir("homme", "tisse_h2", OCRE, CHAUSSE, False, None, "brun_1", "sable_3")
    vetir("femme", "tisse_f", LIN, CHAUSSE, True, None, "ocre_rouge_2", "ocre_rouge_2")
    vetir("femme", "tisse_f2", GARANCE, CHAUSSE, True, None, "sable_3", "sable_3")
    vetir("enfant", "tisse_e", LIN, CHAUSSE, False, None, "terre_1")
    # la cité antique : drapés clairs, bords de couleur
    vetir("homme", "cite_h", BLANC, ["terre_1", "peau_3", "peau_3", "peau_4"], True, None, None, "ocre_rouge_2")
    vetir("homme", "cite_h2", BLEU, ["terre_1", "peau_3", "peau_3", "peau_4"], False, None, "or_3", "or_3")
    vetir("femme", "cite_f", BLANC, CHAUSSE, True, None, "or_3", "ciel_2")
    vetir("femme", "cite_f2", GARANCE, CHAUSSE, True, None, "or_3", "or_3")
    vetir("enfant", "cite_e", BLANC, ["terre_1", "peau_3", "peau_3", "peau_4"], False, None, "or_3")


def attelage():
    """Un cheval au collier d'épaule tire une charrette de gerbes : 9 temps du pas, les roues tournent."""
    src = Image.open(os.path.join(RACINE, "assets", "sprites", "cheval_pl.png")).convert("RGBA")
    l, h = 330, 160
    out = np.zeros((h, 9 * l, 4), np.uint8)
    for i in range(9):
        t = Toile(l, h)
        sol = h - 8
        roue = lambda cx, r: [(cx + r * np.cos(a), sol - r + r * np.sin(a)) for a in np.arange(8) * np.pi / 4 + i * np.pi / 36]
        xx, yy = np.mgrid[0:h, 0:l][1] + 0.5, np.mgrid[0:h, 0:l][0] + 0.5
        # le chargement de blé, la caisse et ses ridelles
        dome = 104 - 52 * np.clip(1 - ((xx - 80) / 78) ** 2, 0, 1) ** 0.6 + 7 * (bruit(870, 9, 3, 1.0, xx, yy * 0) - 0.5)
        tas = (yy > dome) & (yy < 112) & (np.abs(xx - 80) < 78)
        brins = bruit(871, 5, 3, 0.4, xx + yy * 0.7, yy)
        t.aplat((yy > dome - 1.5) & (yy < 112) & (np.abs(xx - 80) < 79), "terre_2")
        t.rampe(0.62 + 1.1 * (brins - 0.5) - (yy - dome) / 130 - (xx - 80) / 420, ["terre_2", "terre_3", "sable_1", "sable_2", "sable_3", "blanc_chaud"], tas)
        rng = np.random.default_rng(872)
        for _ in range(60):                             # les épis qui dépassent
            x = int(rng.uniform(8, 152)); y = int(dome[0, x])
            for q in range(int(rng.uniform(3, 8))):
                t.rect(x + q * (x - 80) / 160, y - q, 1, 1, "sable_3" if q % 2 else "sable_2")
        d = Image.fromarray(t.p); p = ImageDraw.Draw(d)
        def barre(a, b, e, tons):
            p.line([a, b], rvb("brun_1"), e + 2); p.line([a, b], rvb(tons[1]), e); p.line([(a[0], a[1] - e // 2 + 1), (b[0], b[1] - e // 2 + 1)], rvb(tons[0]), 1)
        BOIS = ("terre_4", "terre_3", "terre_2")
        barre((8, 116), (156, 110), 5, BOIS); barre((6, 98), (154, 92), 3, BOIS)
        for k in range(9):
            barre((14 + k * 17, 115 - k * 0.7), (10 + k * 17.4, 86 - k * 0.7), 2, BOIS)
        # la grande roue à rayons
        r = 27; cx, cy = 78, sol - r
        for a in np.arange(5) * np.pi / 5 + i * np.pi / 5 / 9 * 2:
            p.line([(cx - r * np.cos(a), cy - r * np.sin(a)), (cx + r * np.cos(a), cy + r * np.sin(a))], rvb("terre_2"), 3)
            p.line([(cx - r * np.cos(a), cy - r * np.sin(a) - 1), (cx + r * np.cos(a), cy + r * np.sin(a) - 1)], rvb("terre_4"), 1)
        t.p = np.array(d)
        q = np.hypot(xx - cx, yy - cy)
        t.aplat((q < r + 1) & (q > r - 6), "brun_1"); t.aplat((q < r) & (q > r - 5), "terre_3"); t.aplat((q < r) & (q > r - 2) & (yy < cy), "terre_4"); t.aplat((q < r + 1) & (q > r - 1), "gris_3")
        t.aplat(q < 6, "brun_1"); t.aplat(q < 5, "terre_4"); t.aplat(q < 2, "gris_4")
        # le cheval, à droite, ses pieds au même sol
        ax = 156
        c = src.crop((i * 152, 152, i * 152 + 152, 304))
        a = np.array(c); pied = np.nonzero(a[..., 3])[0].max(); t.coller(a, ax, sol - pied - 1)
        d = Image.fromarray(t.p); p = ImageDraw.Draw(d)
        ys, xs = np.nonzero(a[..., 3])
        dos = lambda x: int(np.nonzero(a[:, x, 3])[0].min()) + sol - pied - 1
        hx = ax + 80; ye = sol - 60                        # l'épaule
        barre((150, 111), (hx + 2, ye + 8), 4, BOIS)         # le brancard, de la charrette à l'épaule
        for e, n in ((9, "brun_1"), (6, "ocre_rouge_2"), (2, "ocre_rouge_3")):      # le collier rembourré
            p.line([(hx - 4, dos(80) + 6), (hx + 4, ye - 6), (hx + 6, ye + 12)], rvb(n), e, joint="curve")
        for x in (ax + 56,):                               # la dossière et la sous-ventrière
            p.line([(x, dos(56) + 1), (x + 1, ye + 24)], rvb("brun_1"), 4); p.line([(x, dos(56) + 1), (x + 1, ye + 24)], rvb("terre_2"), 2)
        tx, ty = ax + 108, sol - pied - 1 + int(ys[(xs > 104) & (xs < 112)].min()) + 16
        p.line([(hx + 2, ye - 10), (tx, ty)], rvb("terre_1"), 2)
        out[:, i * l:i * l + l] = np.array(d)
    Image.fromarray(ramener(out)).save(os.path.join(SORTIE, "attelage.png"))
    print("attelage", out.shape[1], out.shape[0])


# ------------------------------------------------------------------ des maisons en volume, plantées dans leur sol
def poly(t, points, tons, val, trait="brun_1"):
    """Un pan (mur de côté, toit) : ses pixels prennent la rampe « tons » selon val, cerné d'un trait sombre."""
    im = Image.new("L", (t.p.shape[1], t.p.shape[0]))
    ImageDraw.Draw(im).polygon([(int(a), int(b)) for a, b in points], fill=255)
    m = np.array(im) > 0
    t.rampe(val, tons, m)
    dedans = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)
    if trait:
        t.aplat(m & ~dedans, trait)
    return m


def batisse(t, x, pied, l, h, sens, tons, toit, graine, etages=1, colombage=False, chaume=False, part=0.5, boutique=None):
    """Une maison vue de trois quarts : la façade, le pignon tourné vers le feu (il en prend la lumière), le toit et son
    débord ; à son pied, l'ombre portée, les pierres de seuil et l'herbe ou la poussière qui montent sur le mur."""
    rng = np.random.default_rng(graine)
    c = Toile()
    g = X if sens > 0 else L - 1 - X                 # tout se peint pignon à droite, puis se retourne
    x = x if sens > 0 else L - x - l
    s, ht = int(l * 0.52), int(l * (0.46 if chaume else 0.32))
    fuite = 0.30                                      # le pignon s'enfuit vers le fond
    y = pied - h
    # le pignon
    v0 = (Y - pied) + (X - x - l) * fuite
    lueur = 0.66 + 0.12 * (bruit(graine, 9, 3) - 0.5) * 2 - 0.10 * (X - x - l) / s
    if not colombage:
        rang = np.floor(v0 / 5)
        lueur = lueur - 0.22 * ((v0 % 5 < 1) | (((X + (rang % 2) * 5) % 10) < 1)) + 0.22 * (np.random.default_rng(graine).random(997)[((rang * 31 + np.floor((X + (rang % 2) * 5) / 10)).astype(int)) % 997] - 0.5)
    poly(c, [(x + l, pied), (x + l + s, pied - s * fuite), (x + l + s, y - s * fuite), (x + l + s / 2, y - ht - s * fuite / 2), (x + l, y)], tons[::-1], lueur)
    if colombage:
        d = Image.fromarray(c.p); p = ImageDraw.Draw(d)
        for k in (0, 0.33, 0.66, 1):
            q = x + l + s * k
            p.line([(q, pied - s * k * fuite), (q, y - s * k * fuite)], rvb("terre_1"), 3)
        for hh in (0.0, 0.5, 1.0):
            p.line([(x + l, pied - h * hh), (x + l + s, pied - h * hh - s * fuite)], rvb("terre_1"), 3)
        p.line([(x + l + s / 2, y - ht - s * fuite / 2), (x + l + s / 2, y - s * fuite / 2)], rvb("terre_1"), 3)
        c.p = np.array(d)
    if h > 45:
        for e in range(etages):
            for k in ((0.5,) if colombage else (0.28, 0.72)):
                fx, fy = x + l + s * k, pied - s * k * fuite - h * (e + 0.42 + 0.12 * (not colombage)) / etages
                w, hh = 5, min(9, h / etages * 0.16)
                pts = lambda m: [(fx - w - m, fy - hh - m + w * fuite), (fx + w + m, fy - hh - m - w * fuite), (fx + w + m, fy + hh + m - w * fuite), (fx - w - m, fy + hh + m + w * fuite)]
                vif = rng.random() < part
                poly(c, pts(2), [tons[2]], 0, "terre_1"); poly(c, pts(0), ["ampoule_1", "ampoule_2"] if vif else ["nuit_1", "nuit_2"], 0.7 - (Y - fy) / 30, None)
                c.rect(fx, fy - hh, 1, hh * 2, tons[2])
    # la façade
    if colombage:
        c.rampe(0.52 + 0.3 * (bruit(graine + 1, 12, 3) - 0.5) - 0.18 * (Y > pied - 8), tons[::-1], (X >= x) & (X < x + l) & (Y >= y) & (Y < pied))
        for k in range(0, l, max(14, l // 5)):
            c.rect(x + k, y, 3, h, "terre_1"); c.rect(x + k, y, 1, h, "terre_2")
        c.rect(x + l - 3, y, 3, h, "terre_1")
        for hh in (0, h // 2, h - 3):
            c.rect(x, y + hh, l, 3, "terre_1"); c.rect(x, y + hh, l, 1, "terre_2")
    else:
        maconnerie(c, x, y, l, h, tons, graine, (12, 6))
    he = h / etages
    for e in range(etages):
        for k in range(max(1, l // 34)):
            fx = x + 12 + k * 34
            if fx + 12 < x + l and not (e == 0 and k == 1):
                e_y = int((etages - 1 - e) * he + he * 0.26)
                fenetre(c, fx, y + e_y, 9, int(min(18, he * 0.42)), rng.random() < part, tons, not chaume)
                c.rect(fx - 6, y + e_y - 1, 4, int(min(18, he * 0.42)) + 2, "terre_2"); c.rect(fx + 11, y + e_y - 1, 4, int(min(18, he * 0.42)) + 2, "terre_2")
    px, ph = x + int(l * 0.46), int(min(52, he * 0.80))
    c.rect(px - 3, pied - ph - 3, 26, ph + 3, tons[2]); c.rect(px, pied - ph, 20, ph, "brun_1"); c.rect(px + 1, pied - ph + 1, 11, ph - 1, "terre_2"); c.rect(px + 1, pied - ph + 1, 3, ph - 1, "terre_3"); c.rect(px + 9, pied - ph // 2, 2, 2, "or_3")
    c.rect(px - 6, pied - 3, 32, 5, tons[1]); c.rect(px - 6, pied - 3, 32, 1, tons[0]); c.rect(px - 6, pied + 1, 32, 1, tons[3])
    # le toit : la pente de façade, puis le débord du pignon
    yh = y - ht - s * fuite / 2
    pente = [(x - 8, y + 6), (x + l + 4, y + 6), (x + l + s / 2 + 5, yh - 3), (x + s / 2 - 5, yh - 3)]
    rang = np.floor((Y - yh) / (4 if chaume else 5))
    if chaume:
        val = 0.55 + 0.55 * (bruit(graine + 2, 5, 3, 0.35, X + (Y - y) * 0.5, Y) - 0.5) + 0.25 * (yh + ht * 0.5 - Y) / ht - 0.2 * ((Y - yh) % 13 < 1.5)
    else:
        biais = X + (Y - y) * (s / 2) / max(1, ht)
        val = 0.55 + 0.35 * (np.random.default_rng(graine + 3).random(997)[((rang * 57 + np.floor((biais + rang % 2 * 4) / 8)).astype(int)) % 997] - 0.5) - 0.28 * ((Y - yh) % 5 < 1) - 0.15 * (((biais + rang % 2 * 4) % 8) < 1)
    poly(c, pente, toit[::-1], val)
    c.rect(x - 7, y + 7, l + 9, 3, "brun_1")
    d = Image.fromarray(c.p); p = ImageDraw.Draw(d)
    for e, n in ((7, "brun_1"), (5, toit[1]), (2, toit[0])):
        p.line([(x + l + 3, y + 5), (x + l + s / 2 + 2, yh - 1), (x + l + s + 5, y - s * fuite + 5)], rvb(n), e, joint="curve")
        p.line([(x + s / 2 - 4, yh - 2), (x + l + s / 2 + 3, yh - 2)], rvb(n), e)
    c.p = np.array(d)
    if boutique:                                      # l'auvent rayé d'un étal
        for k in range(15):
            for q in range(0, l // 2, 8):
                c.rect(x + 4 + q - k * 0.4, pied - ph - 6 + k, 9, 1, boutique if q // 8 % 2 else "blanc_chaud")
        c.rect(x + 3 - 6, pied - ph + 9, l // 2 + 8, 1, "brun_1")
    im = c.p if sens > 0 else c.p[:, ::-1]
    # l'ancrage dans le sol, avant de poser la maison : l'ombre couchée à l'opposé du feu, et la terre battue du seuil
    a, b = (x, x + l + s) if sens > 0 else (L - x - l - s, L - x)
    bas = pied + 2 - np.where((X - (a if sens < 0 else b - s)) * 1 > 0, 0, 0)
    if sens > 0:
        contour = np.where(X > b - s, pied - (X - (b - s)) * fuite, pied)
    else:
        contour = np.where(X < a + s, pied - (a + s - X) * fuite, pied)
    pris = t.p[..., 3] > 0
    loin = np.where(X < a, a - X, np.where(X > b, X - b, 0))
    prof = np.where(Y > contour, (Y - contour) * 2.6, 0)
    t.ombrer(pris & (np.hypot(loin, prof) < 26) & (Y > contour - 12), np.clip(0.55 - np.hypot(loin, prof) / 50, 0, 1))
    dehors = (a - X) if sens > 0 else (X - b)
    t.ombrer(pris & (dehors > 0) & (dehors < h * 0.9) & (Y < contour + 3) & (Y > contour - h * 0.30 + dehors * 0.1), 0.42)
    t.coller(im, 0, 0)
    return a, b, contour


def pied_de_mur(t, a, b, contour, graine, herbe=True):
    """L'herbe folle, les cailloux et la poussière qui cachent la ligne du mur."""
    rng = np.random.default_rng(graine)
    for _ in range(int((b - a) * 1.1)):
        x = int(np.clip(rng.uniform(a - 6, b + 6), 0, L - 1))
        y = contour[0, x] + rng.uniform(-1, 4)
        if herbe:
            k = rng.uniform(2, 9) * (0.4 + (y - 240) / 160)
            ton = HERBE[int(rng.integers(0, 4))]
            for j in range(int(k)):
                t.rect(x + (rng.random() - 0.5) * 0.6 * j, y - j, 1, 1, ton)
        elif rng.random() < 0.45:
            t.rect(x, y, rng.integers(1, 4), 1, ("or_1", "terre_2", "or_2")[int(rng.integers(0, 3))])
    for _ in range(int((b - a) / 14)):
        x = int(np.clip(rng.uniform(a, b), 0, L - 1)); y = contour[0, x] + rng.uniform(1, 5); k = rng.uniform(2, 5)
        t.rect(x, y - k * 0.6, k, k * 0.7, "pierre_1"); t.rect(x, y - k * 0.6, k * 0.7, 1, "pierre_2")


def chemin(t, depart, graine, tons=("terre_1", "terre_2", "terre_3", "terre_4")):
    """Un sentier de terre battue, d'un seuil jusqu'à la place."""
    x0, y0 = depart
    f = np.clip((Y - y0) / max(1.0, 358 - y0), 0, 1)
    axe = x0 + (640 + (x0 - 640) * 0.42 - x0) * lisse(f, 0, 1) + 9 * np.sin(Y / 14 + graine)
    larg = (8 + 26 * (Y - 236) / 200) * (0.8 + 0.5 * bruit(graine, 14, 3))
    m = (Y >= y0 - 2) & (Y < 366) & (np.abs(X - axe) < larg)
    t.rampe(0.55 + 0.7 * (bruit(graine + 1, 8, 4, 2.0) - 0.5) - 0.25 * (np.abs(X - axe) / larg) ** 3, list(tons), m)


CHAUX = ("sable_3", "terre_4", "terre_3", "terre_1")


def age_village():
    """Le premier village, bâti autour du même feu : maisons de torchis et de chaume, enclos, puits, jardins."""
    t = Toile()
    dos = [(300, 262, 74, 34, 1, 1), (420, 254, 62, 28, 1, 2), (800, 254, 62, 28, -1, 3), (912, 262, 74, 34, -1, 4)]
    devant = [(196, 300, 104, 50, 1, 5), (980, 300, 104, 50, -1, 6), (40, 352, 134, 74, 1, 7), (1106, 352, 134, 74, -1, 8)]
    for x, y, l, h, s, k in dos + devant:
        chemin(t, (x + l * 0.5, y), 640 + k)
    sol = t.p.copy()
    for x in range(60, 1230, 7):                      # la palissade, plantée dans son talus
        if not 604 < x < 684:
            h = 24 + (x * 7 % 6); b = 246 + 2 * np.sin(x / 40)
            t.rect(x, b - h, 6, h + 3, "terre_2"); t.rect(x, b - h, 2, h + 3, "terre_3"); t.rect(x + 5, b - h, 1, h + 3, "terre_1"); t.rect(x + 2, b - h - 2, 2, 2, "terre_3")
    for x in (600, 684):                              # la porte du village
        t.rect(x, 196, 8, 56, "terre_2"); t.rect(x, 196, 2, 56, "terre_4"); t.rect(x + 7, 196, 1, 56, "brun_1")
    t.rect(592, 198, 108, 6, "terre_3"); t.rect(592, 198, 108, 1, "terre_4"); t.rect(592, 203, 108, 2, "brun_1")
    fond = Toile()
    rng = np.random.default_rng(650)
    for x in range(56, 1236, 3):
        if not 604 < x < 688:
            k = rng.uniform(3, 8)
            t.rect(x, 250 - k, 1, k, HERBE[int(rng.integers(0, 4))])
    for x, y, l, h, s, k in dos:
        pied_de_mur(t, *batisse(t, x, y, l, h, s, CHAUX, CHAUME, 660 + k, 1, True, True, 0.5), 670 + k)
    t.poser(dessin("sprites/camp/grenier_pl"), 520, 282, 0.5)
    # le jardin clos et ses rangs
    for j in range(5):
        for x in range(716 + j * 3, 800 + j * 5, 6):
            hh = 4 + (x * 13 + j * 7) % 4
            t.rect(x, 274 + j * 6 - hh, 3, hh, HERBE[2 + (x + j) % 3]); t.rect(x, 274 + j * 6, 5, 1, "terre_1")
    for x in range(708, 836, 9):
        t.rect(x, 294, 2, 13, "terre_3"); t.rect(x + 1, 294, 1, 13, "terre_1")
    t.rect(706, 298, 130, 2, "terre_3"); t.rect(706, 303, 130, 1, "terre_2")
    for x, y, l, h, s, k in devant:
        pied_de_mur(t, *batisse(t, x, y, l, h, s, CHAUX, CHAUME, 660 + k, 1, True, True, 0.7), 670 + k)
    t.poser(dessin("sprites/camp/puits_pl"), 880, 338, 0.55)
    t.poser(dessin("sprites/antiquite/charrette_bois"), 398, 338, 0.55)
    t.sauver("age_village")


def age_cite():
    """La cité, toujours autour du même feu : la place dallée, le temple sur ses degrés, l'aqueduc, les rues qui montent."""
    t = Toile()
    place(t, DORE, 420)
    colline = 232 - 30 * np.exp(-((X - 640) / 330) ** 2) + 5 * (bruit(680, 60, 3) - 0.5)
    m = (Y > colline) & (Y < 262)
    t.rampe(0.5 + 0.9 * (bruit(681, 18, 4) - 0.5), HERBE[1:5], m)
    t.rect(40, 170, 1200, 6, "or_2"); t.rect(40, 170, 1200, 1, "or_4"); t.rect(40, 175, 1200, 1, "or_1")
    for i in range(30):
        x = 40 + i * 40
        maconnerie(t, x, 176, 10, 72, DORE, i)
        t.aplat((np.hypot(X - x - 25, Y - 192) > 15) & (np.abs(X - x - 25) < 16) & (Y > 175) & (Y < 192), "or_3")
    # les rues du fond : un premier rang de toits serrés, qui cache le pied de l'aqueduc
    rng = np.random.default_rng(682)
    for x in list(range(20, 520, 44)) + list(range(772, 1250, 44)):
        l = int(rng.uniform(40, 56))
        maison(t, x, 252 + rng.uniform(-5, 4), l, int(rng.uniform(28, 46)), DORE, TUILE, int(rng.integers(1 << 20)), 0.4, 0.34)
    arbres_ronds(t, 683, 16, 60, 1220, 252, 260, (7, 12))
    # le temple, sur un soubassement large de degrés qui descend jusqu'à la place
    for k in range(7):
        l = 236 + k * 12
        t.rect(640 - l / 2, 246 + k * 6, l, 6, DORE[1]); t.rect(640 - l / 2, 246 + k * 6, l, 2, "blanc_chaud"); t.rect(640 - l / 2, 251 + k * 6, l, 1, DORE[3])
        t.rect(640 + l / 2 - 14, 248 + k * 6, 14, 3, DORE[2])
    t.ombrer((np.abs(X - 640) < 176) & (Y >= 288) & (Y < 300), np.clip(0.5 - (Y - 288) / 26, 0, 1))
    temple(t, 540, 250, 200, 118, ("blanc_chaud", "or_4", "or_2", "or_1"))
    for x in (500, 780):                              # deux vasques sur leurs socles, au pied des degrés
        maconnerie(t, x - 11, 268, 22, 30, DORE, x); t.rect(x - 14, 264, 28, 5, "or_4"); t.rect(x - 14, 268, 28, 1, "or_1")
        t.ombrer((np.hypot((X - x) / 26, (Y - 299) / 6) < 1), 0.4)
        arbres_ronds(t, x, 1, x, x + 1, 264, 265, (9, 10))
    murs = [(330, 286, 84, 74, 1, 1, 2), (866, 286, 84, 74, -1, 2, 2), (176, 312, 112, 104, 1, 3, 2), (992, 312, 112, 104, -1, 4, 2), (12, 356, 150, 142, 1, 5, 2), (1118, 356, 150, 142, -1, 6, 2)]
    for x, y, l, h, s, k, e in murs:
        a, b, c = batisse(t, x, y, l, h, s, DORE, TUILE, 690 + k, e, False, False, 0.6, "ocre_rouge_2" if k % 2 else "ciel_2")
        pied_de_mur(t, a, b, c, 700 + k, False)
    # les étals, les jarres, les cyprès en bacs
    t.poser(dessin("sprites/antiquite/caravane_marchande_1"), 372, 352, 0.55)
    t.poser(dessin("sprites/antiquite/caravane_marchande_3", None, True), 922, 350, 0.55)
    for x, y in ((452, 312), (828, 312), (296, 336), (994, 336)):
        for j in range(52):
            d = 8 * np.sin(np.pi * min(1, (j + 5) / 60)) ** 0.7
            t.rect(x - d, y - 8 - j, 2 * d, 1, HERBE[1]); t.rect(x - d, y - 8 - j, d * 0.9, 1, HERBE[2 + (j * 7 % 3 == 0)])
        t.ombrer((np.hypot((X - x) / 16, (Y - y) / 5) < 1), 0.45)
        t.rect(x - 7, y - 10, 14, 11, "ocre_rouge_2"); t.rect(x - 7, y - 10, 5, 11, "ocre_rouge_3"); t.rect(x - 8, y - 11, 16, 2, "ocre_rouge_3"); t.rect(x - 7, y, 14, 1, "brun_1")
    t.sauver("age_cite")


# ------------------------------------------------------------------ le titre
def logo():
    """Le titre du jeu : lettres d'or taillées, le soleil qui se lève derrière, et sous elles la frise des âges.
    Lettres : Cinzel (Natanael Gama, licence libre OFL), passée en paramètre de l'environnement CINZEL."""
    from PIL import ImageFont
    l, h = 880, 330
    t = Toile(l, h)
    yy, xx = np.mgrid[0:h, 0:l].astype(float)
    cx, cy = l / 2 - 0.5, 132.0
    # l'aube : un demi-soleil et ses rayons ciselés, alternés longs et courts
    r, an = np.hypot(xx - cx, yy - cy), np.arctan2(cy - yy, xx - cx)
    haut = yy < cy
    k = an / np.pi * 24
    ecart = np.abs(k - np.round(k)) * np.pi / 24 * r
    long = np.where(np.round(k) % 2 == 0, 126, 96)
    rayon = haut & (r > 62) & (r < long) & (ecart < 5.5 * (1 - (r - 62) / (long - 62)) + 0.4)
    cerne = haut & (r > 60) & (r < long + 4) & (ecart < 5.5 * (1 - (r - 62) / (long - 60)) + 2.6)
    t.aplat(cerne, "nuit_1")
    t.rampe(0.95 - (r - 62) / 90 + 0.25 * np.sign(np.round(k) - k), ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], rayon)
    t.aplat(haut & (r < 57), "nuit_1"); t.rampe(1.0 - r / 74 + 0.1 * (cy - yy) / 55, ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], haut & (r < 54))
    t.aplat(haut & (np.abs(r - 47) < 1), "or_1"); t.aplat(haut & (np.abs(r - 36) < 0.8), "or_2")
    # les lettres
    police = ImageFont.truetype(os.environ["CINZEL"], 86); police.set_variation_by_axes([800])
    im = Image.new("L", (l, h)); d = ImageDraw.Draw(im); d.fontmode = "1"
    d.text((l / 2, 190), "L'AUBE DES ÂGES", 255, police, "mm")
    m = np.array(im) > 127
    from scipy.ndimage import binary_dilation, distance_transform_edt
    fond = binary_dilation(m, iterations=5)
    ombre = np.roll(fond, (5, 0), (0, 1))
    t.aplat(ombre, "nuit_1"); t.aplat(fond, "nuit_1"); t.aplat(binary_dilation(m, iterations=3), "or_1"); t.aplat(binary_dilation(m, iterations=2), "brun_1")
    prof = np.minimum(distance_transform_edt(m), 6)
    gy, gx = np.gradient(prof)
    b = bruit(900, 12, 4, 1.0, xx, yy)
    lum = 0.56 - 0.42 * gx - 0.62 * gy * 0 + 0.55 * gy + 0.30 * (190 - yy) / 40 * 0.5 + 0.35 * (b - 0.5)
    t.rampe(lum, ["or_1", "or_2", "or_2", "or_3", "or_4", "blanc_chaud"], m)
    fente = m & (np.abs(bruit(901, 26, 3, 1.0, xx, yy) - 0.5) < 0.008) & (prof > 1)
    t.aplat(fente, "or_1")
    # le filet et la frise des âges, en médaillons de pierre et d'or
    y0 = 276
    t.rect(70, y0 - 3, l - 140, 7, "nuit_1"); t.rect(74, y0 - 1, l - 148, 3, "or_2"); t.rect(74, y0 - 1, l - 148, 1, "or_4")
    for s in (-1, 1):                                  # les bouts en volute
        for a in np.linspace(0, 4.4 * np.pi, 240):
            q = 17 - a * 1.1
            x, y = cx + s * (l / 2 - 74 + 1 + q * np.sin(a) * 1.0), y0 - 17 + 17 - q * np.cos(a) + (q - 17) * 0 + 0
            t.rect(x - 2, y - 2 + 17 - 17, 5, 5, "nuit_1")
        for a in np.linspace(0, 4.4 * np.pi, 240):
            q = 17 - a * 1.1
            x, y = cx + s * (l / 2 - 74 + 1 + q * np.sin(a)), y0 - q * np.cos(a)
            t.rect(x - 1, y - 1, 3, 3, "or_2"); t.rect(x - 1, y - 1, 2, 1, "or_4")
    n = 7
    for i in range(n):
        x = cx + (i - 3) * 92
        r = np.hypot(xx - x, yy - y0)
        t.aplat(r < 27, "nuit_1"); t.rampe(0.6 + (x - xx + y0 - yy) / 60, ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], r < 24.5); t.aplat(r < 20.5, "or_1"); t.rampe(0.35 + 0.4 * (b - 0.5) + (yy - y0) / 90, ["nuit_1", "nuit_2", "brun_1"], r < 19.5)
        _signe(t, i, x, y0)
        if i < n - 1:
            q = np.abs(xx - x - 46) + np.abs(yy - y0)
            t.aplat(q < 9, "nuit_1"); t.aplat(q < 7, "or_2"); t.aplat((q < 7) & (yy < y0) & (xx < x + 46), "blanc_chaud"); t.aplat((q < 7) & (yy < y0) & (xx >= x + 46), "or_4")
    a = ramener(t.p)
    Image.fromarray(a).save(os.path.join(SORTIE, "logo.png")); print("logo", l, h)


def _signe(t, i, x, y):
    """Un signe par âge : la main, le feu, l'épi, la colonne, l'épée, la roue dentée, l'étoile."""
    h, l = t.p.shape[:2]
    im = Image.new("L", (l, h)); d = ImageDraw.Draw(im); d.fontmode = "1"
    x = int(x)
    if i == 0:
        d.ellipse((x - 6, y - 1, x + 6, y + 12), 255)
        for a, b in ((-6, -8), (-2, -12), (2, -12), (6, -8)):
            d.line([(x + a * 0.7, y + 4), (x + a, y + b)], 255, 3)
        d.line([(x - 4, y + 7), (x - 11, y)], 255, 3)
    elif i == 1:
        d.polygon([(x, y - 14), (x + 5, y - 5), (x + 8, y - 8), (x + 10, y + 4), (x + 5, y + 12), (x - 5, y + 12), (x - 10, y + 4), (x - 7, y - 5), (x - 3, y - 2)], 255)
    elif i == 2:
        d.line([(x, y + 14), (x, y - 12)], 255, 2)
        for k in range(5):
            for s in (-1, 1):
                d.ellipse((x + s * 5 - 3, y - 12 + k * 4, x + s * 5 + 3, y - 7 + k * 4), 255)
    elif i == 3:
        d.rectangle((x - 9, y - 13, x + 9, y - 10), 255); d.rectangle((x - 10, y + 10, x + 10, y + 13), 255)
        for k in (-6, 0, 6):
            d.rectangle((x + k - 1, y - 9, x + k + 1, y + 9), 255)
    elif i == 4:
        d.polygon([(x, y - 15), (x + 2, y - 12), (x + 2, y + 4), (x - 2, y + 4), (x - 2, y - 12)], 255); d.rectangle((x - 7, y + 4, x + 7, y + 6), 255); d.rectangle((x - 1, y + 6, x + 1, y + 13), 255); d.ellipse((x - 3, y + 11, x + 3, y + 16), 255)
    elif i == 5:
        for a in np.arange(8) * np.pi / 4:
            d.line([(x, y), (x + 14 * np.cos(a), y + 14 * np.sin(a))], 255, 5)
        d.ellipse((x - 10, y - 10, x + 10, y + 10), 255); d.ellipse((x - 4, y - 4, x + 4, y + 4), 0)
    else:
        d.polygon([(x, y - 15), (x + 3, y - 3), (x + 14, y), (x + 3, y + 3), (x, y + 15), (x - 3, y + 3), (x - 14, y), (x - 3, y - 3)], 255)
    m = np.array(im) > 127
    yy = np.mgrid[0:h, 0:l][0]
    t.aplat(np.roll(m, (1, 1), (0, 1)), "nuit_1"); t.rampe(0.85 - (yy - y + 12) / 36, ["or_2", "or_3", "or_4", "blanc_chaud"], m)


def cheminee(t, x, pied, h, l=16):
    for y in range(int(pied - h), int(pied)):
        d = l / 2 + (y - pied + h) / h * 4
        t.rect(x - d, y, 2 * d, 1, "brique_2" if y % 4 else "brique_1"); t.rect(x - d, y, d * 0.5, 1, "brique_3"); t.rect(x + d * 0.5, y, d * 0.5, 1, "brique_1")
    t.rect(x - l / 2 - 2, pied - h, l + 4, 5, "brique_3"); t.rect(x - l / 2 - 2, pied - h + 5, l + 4, 1, "suie_1")


def lampadaire(t, x, y, h):
    t.rect(x - 1, y - h, 2, h, "nuit_2"); t.rect(x - 3, y - 3, 6, 3, "nuit_2")
    t.rect(x - 3, y - h - 6, 6, 7, "ampoule_2"); t.rect(x - 4, y - h - 8, 8, 2, "nuit_2")


def age_usines():
    t = Toile()
    place(t, ("gris_4", "gris_3", "gris_2", "suie_1"), 440, (9, 5))
    for x, h in ((180, 190), (356, 170), (520, 186), (770, 200), (930, 172), (1090, 192)):
        cheminee(t, x, 262, h)
    for k, x in enumerate(range(120, 1180, 118)):                             # les halles et leurs verrières
        h = 46 + (k * 17) % 24
        maconnerie(t, x, 262 - h, 114, h, BRIQUE, k, (7, 4))
        for d in range(4):
            for j in range(16):
                t.rect(x + d * 28 + j * 1.75, 262 - h - j, 28 - j * 1.75, 1, "suie_2" if j % 3 else "suie_3")
            t.rect(x + d * 28 + 26, 262 - h - 15, 2, 15, "ampoule_1")
        for d in range(8):
            fenetre(t, x + 6 + d * 13, 262 - h + 8, 7, 14, (d * 7 + k) % 5 < 3, BRIQUE, True)
    for x, l, h, y, k in ((262, 90, 92, 326, 1), (930, 96, 90, 326, 2), (130, 96, 100, 364, 3), (1052, 98, 100, 364, 4)):
        maison(t, x - 16, y, l, h, BRIQUE, ARDOISE, 440 + k, 0.65, 0.34)
    t.poser(dessin("sprites/antiquite/horloge").resize((80, 180), Image.NEAREST), 640, 266, 0)
    for x, y, h in ((420, 340, 42), (860, 340, 42), (330, 402, 56), (950, 402, 56)):
        lampadaire(t, x, y, h)
    t.sauver("age_usines")


def gratte_ciel(t, x, pied, l, h, tons, graine, part, forme):
    """Une tour de verre : arêtes claires, étages, fenêtres allumées, couronnement."""
    rng = np.random.default_rng(graine)
    corps, clair, ombre = tons
    y = int(pied - h)
    t.rect(x, y, l, h, corps); t.rect(x + l * 0.68, y, l * 0.32, h, ombre)
    for yy in range(y + 5, int(pied) - 3, 6):
        etage = rng.random() < 0.10
        for xx in range(int(x) + 3, int(x + l) - 4, 5):
            r = rng.random()
            t.rect(xx, yy, 3, 3, ("ampoule_2" if r < part * 0.7 or etage else "ampoule_1" if r < part else "neon_3" if r < part + 0.08 else clair if r < part + 0.22 else ombre))
    t.rect(x, y, 1, h, clair); t.rect(x + int(l * 0.68), y, 1, h, clair); t.rect(x, y, l, 2, clair)
    if forme == 1:
        for k in range(3):
            t.rect(x + l * (0.12 + 0.13 * k), y - 9 * (k + 1), l * (0.76 - 0.26 * k), 9, corps); t.rect(x + l * (0.12 + 0.13 * k), y - 9 * (k + 1), l * (0.76 - 0.26 * k), 1, "neon_3")
        t.rect(x + l * 0.5, y - 62, 2, 36, clair); t.rect(x + l * 0.5, y - 64, 2, 3, "ocre_rouge_3")
    elif forme == 2:
        for j in range(int(l * 0.8)):
            t.rect(x, y - j, l - j / 0.8, 1, corps); t.rect(x + l - j / 0.8 - 2, y - j, 2, 1, "neon_3")
    elif forme == 3:
        m = np.hypot(X - x - l / 2, (Y - y) * 1.0) < l / 2
        t.aplat(m & (Y < y), corps); t.aplat(m & (Y < y) & (np.hypot(X - x - l / 2, Y - y) > l / 2 - 2), "futur_4")
    else:
        t.rect(x + 4, y - 6, l * 0.4, 6, ombre); t.rect(x + l * 0.7, y - 26, 1, 26, clair); t.rect(x + l * 0.7 - 1, y - 28, 3, 3, "ocre_rouge_3")


def age_ville():
    t = Toile()
    place(t, ("lointain_2", "ciel_2", "lointain_1", "nuit_2"), 460, (20, 10))
    rng = np.random.default_rng(461)
    for n, (h0, h1, tons, part, y, l0, l1) in enumerate(((150, 225, ("neon_1", "neon_2", "nuit_2"), 0.16, 262, 30, 56), (90, 215, ("nuit_2", "neon_2", "nuit_1"), 0.30, 268, 38, 66))):
        x = 60 + n * 20
        while x < 1210:
            l = int(rng.integers(l0, l1))
            creux = 0.40 + 0.60 * min(1, abs(x + l / 2 - 640) / 260)
            gratte_ciel(t, x, y, l, int(rng.uniform(h0, h1) * creux), tons, int(rng.integers(1 << 20)), part, int(rng.integers(0, 4)))
            x += l + int(rng.integers(0, 10))
    for x, l, h, y, f in ((250, 84, 190, 326, 1), (944, 88, 200, 326, 3), (120, 96, 250, 366, 0), (1066, 98, 240, 366, 2)):
        gratte_ciel(t, x, y, l, h, ("futur_1", "futur_2", "nuit_2"), x, 0.34, f)
        t.rect(x - 4, y - 8, l + 8, 8, "nuit_2"); t.rect(x - 4, y - 9, l + 8, 1, "futur_4")
        for k in range(5):
            t.rect(x + 4 + k * l / 5, y - 7, l / 5 - 5, 6, "ampoule_2")
    arbres_ronds(t, 462, 9, 370, 900, 296, 306, (8, 12))
    for x, y, h in ((420, 340, 46), (860, 340, 46), (330, 402, 60), (950, 402, 60)):
        t.rect(x - 1, y - h, 2, h, "lointain_1"); t.rect(x - 8, y - h, 16, 2, "lointain_2"); t.rect(x - 7, y - h + 2, 14, 1, "futur_4")
    t.sauver("age_ville")


# ------------------------------------------------------------------ les autres visions, en détail
def ciel_or(t, graine, halo, tons):
    t.rampe(Y / 300 + (bruit(graine, 60, 4, 6.0) - 0.5) * 0.12 + halo * 0.42, tons)
    b = bruit(graine + 1, 60, 6, 3.4)
    m = b > 0.55 + 0.25 * np.abs(Y - 90) / 100
    t.rampe(0.55 + relief(b, 0, -1, 9.0) + halo * 0.3, ["lointain_2", "ciel_3", "ciel_4", "blanc_chaud", "blanc_chaud"], m)


def cite():
    """Une cité antique au couchant : l'acropole et son temple, cent toits de tuiles, l'aqueduc, le rempart."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 960, (Y - 210) * 1.2) / 560, 0, 1) ** 1.7
    ciel_or(t, 500, halo, ["ciel_1", "ciel_2", "lointain_2", "ciel_3", "ciel_4", "or_4", "blanc_chaud"])
    t.aplat(np.hypot(X - 960, Y - 212) < 24, "blanc_chaud")
    for g, base, a, c in ((502, 236, 30, "lointain_2"), (503, 262, 20, "lointain_1")):
        t.aplat(Y > crete(g, base, a, 200), c)
    t.rect(660, 250, 620, 9, "or_2"); t.rect(660, 250, 620, 2, "or_4"); t.rect(660, 257, 620, 2, "or_1")
    for i in range(16):
        x = 664 + i * 40
        maconnerie(t, x, 259, 12, 90, DORE, i, (6, 5))
        t.aplat((np.hypot(X - x - 26, Y - 274) > 14) & (np.abs(X - x - 26) < 15) & (Y >= 259) & (Y < 274), "or_3")
    col = 350 - 128 * np.exp(-(np.abs(X[0] - 442) / 268) ** 3.6) + crete(504, 0, 6, 60)
    roc = bruit(505, 28, 5, 1.2)
    t.rampe(0.52 - (Y - col) / 260 + relief(roc, -1, -1, 5.0), ["vegetation_1", "terre_1", "terre_2", "or_1", "or_2", "or_3"], Y > col)
    herbe = (Y > col) & (bruit(506, 22, 4) > 0.52)
    t.rampe(0.5 + relief(roc, 0, -1, 5.0), HERBE[1:5], herbe)
    arbres_ronds(t, 507, 26, 250, 640, 246, 330, (4, 8))
    # le mur de l'acropole et ses temples
    maconnerie(t, 256, 228, 374, 24, DORE, 3)
    t.rect(252, 226, 382, 4, "or_4"); t.rect(252, 230, 382, 1, "or_1")
    temple(t, 356, 230, 172, 108, ("blanc_chaud", "or_4", "or_2", "or_1"))
    temple(t, 556, 228, 60, 46, ("blanc_chaud", "or_4", "or_2", "or_1"))
    temple(t, 270, 228, 56, 42, ("blanc_chaud", "or_4", "or_2", "or_1"))
    # les escaliers qui montent
    for k in range(22):
        t.rect(470 + 5 * np.sin(k * 0.7) + k * 2.2, 252 + k * 4, 26, 2, "or_4"); t.rect(470 + 5 * np.sin(k * 0.7) + k * 2.2, 254 + k * 4, 26, 2, "or_1")
    rng = np.random.default_rng(508)
    toits = []
    for _ in range(150):
        x = rng.uniform(-20, L)
        haut = float(col[int(np.clip(x + 14, 0, L - 1))])
        toits.append((max(haut + 14, 300 + rng.uniform(0, 72)) if 200 < x < 690 else 316 + rng.uniform(0, 56), x))
    for y, x in sorted(toits):
        if 440 < x < 540 and y < 330:
            continue
        k = 0.6 + (y - 290) / 160
        maison(t, x, y, int(rng.uniform(30, 48) * k), int(rng.uniform(24, 40) * k), DORE, TUILE, int(rng.integers(1 << 20)), 0.25, 0.32)
    arbres_ronds(t, 509, 22, 0, L, 330, 378, (6, 10))
    # le rempart, tout près
    maconnerie(t, 0, 392, L, 64, DORE, 12, (16, 8)); creneaux(t, 0, 392, L, DORE, 16)
    for x in (120, 470, 790, 1110):
        tour(t, x, 456, 70, 112, DORE, x, None, 0.4)
        banniere(t, x + 34, 340, 40, ROUGE)
    for _ in range(26):                      # la garde, sur le chemin de ronde
        x = rng.uniform(0, L)
        figure(t, x, 393, 2, ROUGE, 24 if rng.random() < 0.6 else 0, "or_3")
    t.sauver("cite")


def usines():
    """La révolution industrielle : hauts fourneaux, halles vitrées, cent cheminées, la voie ferrée."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 560, (Y - 330) * 1.2) / 640, 0, 1) ** 1.5
    t.rampe(Y / 520 + halo * 0.55 + (bruit(520, 70, 5, 5.0) - 0.5) * 0.2, ["nuit_1", "suie_1", "suie_2", "brique_1", "brique_2", "brique_3", "roux_5"])
    b = bruit(521, 90, 6, 2.2)
    t.rampe(0.30 + relief(b, 0, 1, 8.0) + halo * 0.4, ["nuit_1", "suie_1", "suie_2", "suie_3", "brique_2"], (b > 0.50) & (Y < 300))
    rng = np.random.default_rng(522)
    for _ in range(46):                      # au loin, une forêt de cheminées dans la brume
        x, h = rng.uniform(0, L), rng.uniform(50, 170)
        t.rect(x, 336 - h, 8, h, "suie_2"); t.rect(x, 336 - h, 2, h, "suie_3"); t.rect(x - 1, 336 - h, 10, 3, "suie_3")
    for k in range(18):
        x = rng.uniform(-30, L)
        l, h = rng.uniform(50, 110), rng.uniform(20, 46)
        t.rect(x, 340 - h, l, h, "suie_1"); t.rect(x, 340 - h, l, 1, "suie_3")
        for q in range(int(l // 9)):
            if rng.random() < 0.6:
                t.rect(x + 3 + q * 9, 346 - h, 4, 5, "ampoule_1")
    for x, h in ((250, 270), (940, 300), (1130, 240), (420, 200), (720, 230)):
        cheminee(t, x, 372, h, 26 if h > 220 else 20)
    # le haut fourneau, son monte-charge et sa gueule rouge
    for j in range(150):
        d = 26 + 18 * np.sin(np.pi * min(1, j / 120.0)) ** 2
        t.rect(570 - d, 226 + j, 2 * d, 1, "suie_2"); t.rect(570 - d, 226 + j, d * 0.4, 1, "suie_3"); t.rect(570 + d * 0.6, 226 + j, d * 0.4, 1, "suie_1")
        if j % 18 == 0:
            t.rect(570 - d - 2, 226 + j, 2 * d + 4, 3, "gris_3")
    t.rect(552, 212, 36, 14, "gris_2"); t.rect(552, 212, 36, 2, "gris_4")
    t.aplat((np.hypot((X - 570) / 13, (Y - 366) / 16) < 1) & (Y < 372), "feu_1"); t.aplat((np.hypot((X - 570) / 8, (Y - 368) / 10) < 1) & (Y < 372), "feu_2")
    for j in range(150):
        t.rect(610 + j * 0.75, 226 + j, 5, 2, "gris_3" if j % 8 else "gris_4")
    maconnerie(t, 430, 318, 230, 58, BRIQUE, 9, (8, 5))          # les fours, au pied du haut fourneau
    for q in range(10):
        if abs(441 + q * 22 - 566) > 26:
            fenetre(t, 438 + q * 22, 338, 9, 16, True, BRIQUE, True)
    t.aplat((np.hypot((X - 570) / 13, (Y - 366) / 16) < 1) & (Y < 376), "feu_1"); t.aplat((np.hypot((X - 570) / 8, (Y - 368) / 10) < 1) & (Y < 376), "feu_2")
    for k, x in enumerate(range(-30, L, 156)):      # les halles
        if 470 < x + 70 < 640:
            continue
        h = 66 + (k * 23) % 30
        maconnerie(t, x, 376 - h, 150, h, BRIQUE, k, (8, 5))
        for d in range(5):
            for j in range(20):
                t.rect(x + d * 30 + j * 1.5, 376 - h - j, 30 - j * 1.5, 1, "suie_2" if j % 4 else "suie_3")
            t.rect(x + d * 30 + 27, 376 - h - 18, 3, 18, "ampoule_1"); t.rect(x + d * 30 + 28, 376 - h - 12, 1, 12, "ampoule_2")
        for d in range(9):
            allumee = (d * 7 + k * 3) % 5 < 3
            fenetre(t, x + 7 + d * 16, 376 - h + 12, 9, 22, allumee, BRIQUE, True)
            t.rect(x + 7 + d * 16, 376 - h + 19, 9, 1, "brique_1"); t.rect(x + 7 + d * 16, 376 - h + 26, 9, 1, "brique_1")
            if h > 80:
                fenetre(t, x + 7 + d * 16, 376 - h + 46, 9, 12, not allumee, BRIQUE)
    t.rampe(0.4 + (bruit(523, 5, 3) - 0.5) * 1.2 - (Y - 376) / 200, ["nuit_1", "suie_1", "suie_2", "suie_3"], Y > 375)
    for y, h in ((420, 3), (430, 4)):
        t.rect(0, y, L, h, "gris_3"); t.rect(0, y, L, 1, "gris_5")
        for x in range(0, L, 14):
            t.rect(x, y + h, 8, 3, "roux_1")
    for x in range(40, L, 170):
        lampadaire(t, x, 412, 50)
    for _ in range(40):
        x = rng.uniform(0, L)
        figure(t, x, 398 + rng.uniform(-10, 10), 2, ("suie_2", "nuit_1"), 0, "brun_1")
    t.sauver("usines")


def ville():
    """Le présent : une mégapole la nuit, ses rangs de tours, ses ponts, son fleuve plein de reflets."""
    t = Toile()
    t.rampe(Y / 420 + (bruit(540, 60, 4, 6.0) - 0.5) * 0.1, ["nuit_1", "nuit_1", "nuit_2", "neon_1", "neon_1", "neon_2", "ciel_3"])
    rng = np.random.default_rng(541)
    for _ in range(260):
        t.rect(rng.integers(0, L), rng.integers(0, 190), 1, 1, ["ciel_4", "ciel_2", "neige_ombre"][int(rng.integers(0, 3))])
    for h0, h1, tons, part, l0, l1 in ((150, 270, ("neon_1", "neon_2", "neon_1"), 0.12, 26, 50), (150, 330, ("nuit_2", "neon_2", "nuit_1"), 0.26, 34, 62), (70, 190, ("futur_1", "futur_2", "nuit_2"), 0.34, 44, 78)):
        x = -20
        while x < L:
            l = int(rng.integers(l0, l1))
            c = 0.45 + 0.65 * np.exp(-((x + l / 2 - 660) / 330) ** 2)
            gratte_ciel(t, x, 372, l, int(rng.uniform(h0, h1) * c), tons, int(rng.integers(1 << 20)), part, int(rng.integers(0, 4)))
            x += l + int(rng.integers(-4, 8))
    # le quai, ses arbres, ses réverbères, ses vitrines
    t.rect(0, 366, L, 10, "nuit_2")
    for x in range(0, L, 16):
        t.rect(x, 360, 11, 6, ["ampoule_2", "ampoule_1", "neon_3", "futur_4"][int(rng.integers(0, 4))])
    arbres_ronds(t, 542, 40, 0, L, 368, 372, (5, 8))
    t.rect(0, 374, L, 4, "lointain_1"); t.rect(0, 374, L, 1, "neon_3")
    for x in range(10, L, 44):
        t.rect(x, 352, 1, 22, "lointain_1"); t.rect(x - 2, 350, 5, 3, "blanc_chaud")
    haut = t.p[:378].copy()
    for y in range(378, H):                 # le fleuve renverse la ville et la brise
        src = haut[max(0, 377 - int((y - 378) * 3.4))]
        dec = int(4 * np.sin(y * 0.9) + 3 * np.sin(y * 0.37))
        ligne = np.roll(src, dec, 0).astype(float)
        ligne[:, :3] = ligne[:, :3] * 0.72 + np.array(rvb("neon_1")[:3]) * 0.22
        ligne[:, 3] = 255
        t.p[y] = ligne.astype(np.uint8)
        ride = rng.random(L // 8 + 1).repeat(8)[:L] < 0.22 + 0.2 * ((y % 5) == 0)
        t.p[y][ride] = rvb("nuit_2")
    # le pont suspendu
    for x in (300, 980):
        t.rect(x, 262, 9, 150, "neon_2"); t.rect(x, 262, 2, 150, "neon_3"); t.rect(x + 14, 262, 7, 150, "neon_1"); t.rect(x, 290, 20, 4, "neon_2"); t.rect(x + 8, 256, 3, 6, "ocre_rouge_3")
    xs = np.arange(L)
    for x in xs:
        c = 266 + 118 * ((x - 645) / 340.0) ** 2 if 305 < x < 985 else 266 + 120 * min(1, abs((305 if x < 305 else 985) - x) / 300.0)
        c = 384 - (384 - 266) * abs((x - 645) / 340.0) ** 1.8 if 305 < x < 985 else c
        t.rect(x, c, 1, 2, "neon_3")
        if x % 12 == 0 and c < 384:
            t.rect(x, c, 1, 386 - c, "neon_2")
        if x % 24 == 0:
            t.rect(x, c - 1, 2, 2, "blanc_chaud")
    t.rect(0, 386, L, 7, "nuit_2"); t.rect(0, 386, L, 1, "neon_3"); t.rect(0, 393, L, 2, "nuit_1")
    t.sauver("ville")


# ------------------------------------------------------------------ ciels et lointains
def etoiles(t, graine, n, y_max):
    rng = np.random.default_rng(graine)
    for _ in range(n):
        t.rect(rng.integers(0, L), y_max * rng.random() ** 1.15, 1, 1, ["ciel_4", "ciel_2", "neige_ombre", "lointain_2"][int(rng.integers(0, 4))])
    for _ in range(n // 22):
        x, y = rng.integers(4, L - 4), rng.integers(4, int(y_max * 0.8))
        t.rect(x - 1, y, 3, 1, "neige_ombre"); t.rect(x, y - 1, 1, 3, "neige_ombre"); t.rect(x, y, 1, 1, "blanc_chaud")


def nuit():
    """La nuit des premiers temps : la Voie lactée, ses nuées et ses poussières."""
    t = Toile()
    axe = Y - 190 + (X - 640) * 0.30 + 60 * (bruit(103, 150) - 0.5)
    voie = np.clip(1 - np.abs(axe) / 105, 0, 1) ** 1.2
    nue = bruit(104, 60, 7)
    sombre = np.clip(1 - np.abs(axe + 10 * np.sin(X / 60.0)) / 26, 0, 1) * (bruit(110, 34, 5) > 0.45)
    t.rampe(Y / 620 + voie * (nue - 0.12) * 0.95 - sombre * 0.26, ["nuit_1", "nuit_1", "nuit_2", "ciel_1", "lointain_1", "ciel_2", "lointain_2", "neige_ombre"])
    etoiles(t, 105, 1500, 440)
    rng = np.random.default_rng(106)
    for _ in range(5200):
        x, y = int(rng.integers(0, L)), int(rng.integers(0, H))
        if rng.random() < voie[y, x] * nue[y, x] * 1.3:
            t.p[y, x] = rvb(["ciel_4", "neige_ombre", "lointain_2", "blanc_chaud"][int(rng.integers(0, 4))])
    t.sauver("nuit")


def aube():
    """Le ciel du premier matin : du bleu de la nuit à l'or, les nuages ourlés de lumière."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 940, (Y - 208) * 1.1) / 460, 0, 1) ** 1.6
    t.rampe(Y / 330 + (bruit(100, 70, 4, 6.0) - 0.5) * 0.12 + halo * 0.42, ["nuit_2", "ciel_1", "ciel_2", "lointain_2", "ciel_3", "ciel_4", "sable_3", "blanc_chaud"])
    etoiles(t, 101, 220, 90)
    for g, ym, ep, seuil in ((102, 70, 60, 0.55), (108, 150, 34, 0.56)):
        b = bruit(g, 66, 7, 4.2)
        m = b > seuil + 0.28 * np.abs(Y - ym) / ep
        t.rampe(0.42 + relief(b, 0, 1, 8.0) + halo * 0.5, ["ciel_1", "ciel_2", "lointain_2", "ciel_3", "ciel_4", "blanc_chaud"], m)
    t.aplat(np.hypot(X - 940, Y - 208) < 25, "blanc_chaud")
    t.sauver("aube")


def montagnes():
    """Trois chaînes de montagnes : parois à facettes, névés, forêts au pied (fond transparent)."""
    t = Toile()
    for n, (g, base, a, m, tons) in enumerate(((600, 190, 150, 330, ["lointain_1", "lointain_2", "neige_ombre", "blanc_chaud"]),
                                               (601, 250, 120, 250, ["ciel_1", "lointain_1", "lointain_2", "neige_ombre", "blanc_chaud"]))):
        x1 = np.arange(L, dtype=float)
        # des pics : la plus haute de plusieurs pentes, puis du bruit
        rng = np.random.default_rng(g)
        c = np.full(L, 400.0)
        for _ in range(9):
            sx, sy, p1, p2 = rng.uniform(-60, L + 60), base - rng.uniform(0.15, 1.0) * a, rng.uniform(0.5, 1.0), rng.uniform(0.5, 1.0)
            c = np.minimum(c, sy + np.where(x1 < sx, (sx - x1) * p1, (x1 - sx) * p2))
        c = c + (bruit(g + 5, 40, 6, 1.0, x1, np.zeros(L)) - 0.5) * 46
        zone = Y > c
        r = bruit(g + 7, 70, 7, 0.7, X + (Y - c) * 0.35, Y * 0.8)
        e = 0.5 + relief(r, -1, 0, 11.0) + (r - 0.5) * 0.5
        neige = (Y - c) < 58 + 70 * (bruit(g + 9, 34, 5, 0.6) - 0.35)
        t.rampe(e * 0.62, tons[:3], zone)
        t.rampe(0.35 + e * 0.75, tons[-3:], zone & neige & (e > 0.30))
        t.rampe(np.clip((Y - c) / 260, 0, 1) * 0.55 + e * 0.3, tons[:3], zone & (Y > c + 120))
    c = crete(604, 306, 16, 170)                    # la forêt au pied
    rng = np.random.default_rng(605)
    for y, k, ton in ((0, 0.7, "lointain_3"), (16, 1.0, "aiguille_2"), (36, 1.35, "aiguille_1")):
        for x in np.arange(-6, L + 6, 4.6 * k):
            x += rng.uniform(-2, 2)
            pied, h = c[int(np.clip(x, 0, L - 1))] + y + rng.uniform(-3, 3), rng.uniform(16, 30) * k
            for j in range(int(h)):
                d = (j % 5) * 0.45 * k + j / h * 4.6 * k
                t.rect(x - d, pied - h + j, 2 * d + 1, 1, ton)
            t.rect(x - 1, pied, 2, 4, "nuit_2")
        t.aplat(Y > c + y, ton)
    t.sauver("montagnes")


def plaine():
    """La vallée : collines qui se chevauchent, prés, bosquets, la rivière qui serpente (fond transparent)."""
    t = Toile()
    for n, (g, base, a, m) in enumerate(((610, 232, 26, 330), (611, 262, 24, 280), (612, 296, 22, 300), (613, 336, 16, 360))):
        c = crete(g, base, a, m)
        zone = Y > c
        b = bruit(g + 3, 30 + 16 * n, 6, 3.2, X, Y + 0.25 * X)
        fin = bruit(g + 4, 5, 3, 1.4)
        val = 0.40 + relief(b, 0, -1, 5.0) + (b - 0.5) * 0.7 + (fin - 0.5) * 0.35 + 0.24 * np.exp(-np.clip(Y - c, 0, None) / 12)
        tons = [["lointain_3", "lointain_4", "vegetation_3", "vegetation_4"], ["aiguille_2", "vegetation_3", "vegetation_4", "vegetation_5"], HERBE[1:], HERBE[1:]][n]
        t.rampe(val, tons, zone)
        arbres_ronds(t, g + 9, 30 - 3 * n, 0, L, base - 4, base + 40, (3 + 1.5 * n, 6 + 2.2 * n))
        if n == 2:                                    # la rivière
            p = np.clip((Y - 262) / 110, 0, 1)
            cx = 690 + 150 * np.sin(p * 5.2) * (0.25 + p) - 60 * p
            d = np.abs(X - cx) / (3 + 30 * p ** 1.4)
            eau = (d < 1) & (Y > 262) & (Y < 372)
            t.rampe(0.45 + (bruit(615, 6, 3, 5.0) - 0.5) * 1.5, ["eau_1", "eau_2", "neige_ombre", "blanc_chaud"], eau)
            t.aplat((d >= 1) & (d < 1.18) & (Y > 266) & (Y < 372), "terre_3")
    t.sauver("plaine")


# ------------------------------------------------------------------ la grotte et sa montagne
def paroi(graine, maille=92):
    """Une roche : grandes bosses, strates, grain, fissures ; rend (éclairage, fissures)."""
    g = bruit(graine, maille, 7, 1.5)
    s = bruit(graine + 1, 34, 6, 4.0, X, Y + 14 * np.sin(X / 130.0))
    f = bruit(graine + 3, 7, 3, 1.3)
    e = 0.5 + relief(g, -1, -1, 8.0) + relief(s, 0, -1, 4.0) + (g - 0.5) * 0.5 + (f - 0.5) * 0.18
    fissure = (np.abs(bruit(graine + 2, 120, 6, 0.8) - 0.5) < 0.0022) | (np.abs(bruit(graine + 12, 80, 6, 1.6) - 0.5) < 0.0016)
    return e, fissure


def peinture(t, chemin, x, y):
    """Reporte le pigment d'une paroi ornée du jeu, à sa finesse d'origine."""
    a = np.array(Image.open(os.path.join(RACINE, "assets", "sprites", "grotte", chemin + ".png")).convert("RGBA"))
    r, g, b = [a[..., k].astype(int) for k in range(3)]
    m = (a[..., 3] > 0) & ((r + g + b < 260) | (r - b > 45))
    m[:3], m[-3:], m[:, :3], m[:, -3:] = 0, 0, 0, 0
    ys, xs = np.nonzero(m)
    for yy, xx in zip(ys, xs):
        if 0 <= y + yy < H and 0 <= x + xx < L:
            t.p[y + yy, x + xx] = rvb("ocre_rouge_1" if r[yy, xx] - b[yy, xx] > 45 else "brun_1")


def grotte():
    """Le fond de la grotte, au feu du sol (640, 372) : bêtes peintes, stalactites, ossements, litière."""
    t = Toile()
    e, fis = paroi(11)
    feu = np.clip(1 - np.hypot(X - 640, (Y - 350) * 1.2) / 640, 0, 1) ** 1.25
    v = feu * (0.50 + 0.85 * e)
    t.rampe(v, ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4", "sable_2"])
    t.aplat(fis & (v > 0.10), "brun_1")
    for i, (c, x, y) in enumerate((("paroi_ornee_1", 300, 150), ("paroi_ornee_4", 450, 110), ("paroi_ornee_2", 780, 120), ("paroi_ornee_6", 900, 170), ("paroi_ornee_3", 620, 90), ("paroi_ornee_7", 170, 196), ("paroi_ornee_8", 1030, 130))):
        peinture(t, c, x, y)
    sol = crete(14, 322, 9, 130)
    ds = Y > sol
    es = bruit(15, 20, 6, 3.4)
    vs = np.clip(1 - np.hypot(X - 640, (Y - 380) * 2.4) / 620, 0, 1) ** 1.1 * (0.62 + relief(es, 0, -1, 5.0) + (es - 0.5) * 0.7)
    t.rampe(vs, ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4"], ds)
    t.ombrer((np.abs(Y - sol) < 5), 0.5)
    rng = np.random.default_rng(16)
    for _ in range(260):
        x, y = rng.uniform(100, 1180), rng.uniform(330, H)
        k = 1 + 3 * rng.random() * (y - 320) / 130
        if vs[int(y), int(x)] > 0.15:
            t.rect(x, y, 2 * k, k, "terre_2"); t.rect(x, y, 2 * k - 1, 1, "terre_4"); t.rect(x, y + k, 2 * k, 1, "brun_1")
    for nom, x, y, f in (("stalagmite_grande_1", 236, 372, .55), ("stalagmite_grande_3", 1040, 376, .55), ("stalagmite_petite_2", 330, 352, .45), ("stalagmite_grande_5", 1130, 402, .7), ("stalagmite_petite_4", 900, 346, .4),
                         ("stalagmite_grande_2", 150, 410, .7), ("ossements_1", 420, 398, .3), ("ossements_3", 860, 404, .3)):
        t.poser(dessin("sprites/grotte/" + nom), x, y, 0.5, ("nuit_1", f))
    t.poser(dessin("sprites/camp/tas_bois_pl"), 800, 362, 0.5, ("terre_1", 0.35))
    t.poser(dessin("sprites/couche_peaux"), 500, 356, 0.5, ("terre_1", 0.35))
    plafond = 26 + 26 * np.sin(X / 140.0) + 34 * bruit(17, 60)
    for _ in range(120):
        x, l, w = rng.uniform(0, L), rng.uniform(16, 120) * rng.random() ** 0.6, rng.uniform(3, 11)
        haut = plafond[0, int(min(L - 1, x))] - 4
        d = np.clip(1 - (Y - haut) / l, 0, 1) ** 0.75 * w + 0.4
        dans = (Y < haut + l) & (Y > haut - 4) & (np.abs(X - x) < d)
        prof = rng.random()
        t.aplat(dans, "nuit_1" if prof < 0.6 else "brun_1")
        cote = np.sign(640 - x) * (X - x) > d * 0.35
        t.aplat(dans & cote & (abs(x - 640) < 460), "terre_1" if prof > 0.6 else "brun_2")
    t.aplat(Y < plafond, "nuit_1")
    t.sauver("grotte")


def bouche():
    """La sortie vue de l'intérieur : la roche noire, ourlée de jour, encadre un trou transparent."""
    t = Toile()
    e, fis = paroi(23)
    a = np.arctan2(Y - 236, X - 640)
    bord = 1 + 0.10 * np.sin(a * 3 + 1.0) + 0.06 * np.sin(a * 7 + 2) + 0.42 * (bruit(24, 80, 6) - 0.5)
    d = np.hypot((X - 640) / 268, (Y - 236) / 196) / bord
    sol = crete(25, 372, 7, 90)
    mur = (d > 1) | (Y > sol)
    jour = np.clip(1.5 - (d - 1) * 1.25, 0, 1.5) / 1.5
    v = jour ** 2.2 * (0.25 + 1.0 * e)
    t.rampe(v, ["nuit_1", "nuit_1", "nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2", "ciel_4"], mur)
    t.aplat(mur & fis & (v > 0.12), "nuit_1")
    arete = (d > 1) & (d < 1.008 + 0.022 * e) & (Y < sol)
    t.aplat(arete & (e > 0.40), "blanc_chaud"); t.aplat(arete & (e <= 0.40), "pierre_2")
    s = Y > sol
    fl = np.clip(1.15 - np.abs(X - 640) / (230 + (Y - sol) * 3.0), 0, 1) * np.clip(1.25 - (Y - sol) / 100, 0, 1)
    b = bruit(26, 16, 6, 3.8)
    t.rampe(fl * (0.55 + relief(b, 0, -1, 6.0) + (b - 0.5) * 0.7), ["nuit_1", "nuit_2", "roche_ombre", "pierre_1", "pierre_2", "sable_3", "blanc_chaud"], s)
    rng = np.random.default_rng(27)
    for _ in range(170):
        x, y = rng.uniform(260, 1020), rng.uniform(376, H)
        k = 1 + 4 * rng.random() * (y - 360) / 96
        c = fl[int(y), int(x)]
        if c > 0.2:
            t.rect(x, y, 2 * k, k, "gris_3" if c < 0.6 else "pierre_1"); t.rect(x, y, 2 * k, 1, "blanc_chaud" if c > 0.6 else "pierre_2"); t.rect(x - 1, y + k, 2 * k + 1, 2, "nuit_2")
    for _ in range(46):                      # des racines et des stalactites pendent au bord
        x = rng.uniform(400, 890)
        col = np.nonzero(d[:236, int(x)] < 1)[0]
        if len(col):
            l = rng.uniform(5, 34)
            for j in range(int(l)):
                t.rect(x + 2.5 * np.sin(j * 0.2 + x) * j / l, col[0] - 2 + j, max(1, 3 * (1 - j / l)), 1, "nuit_1")
    t.sauver("bouche")


def falaise():
    """Dehors : le flanc de la montagne, l'entrée noire, un promontoire d'herbe au-dessus du vide."""
    t = Toile()
    e, fis = paroi(31, 110)
    droite = 440 + 120 * (bruit(32, 90, 6, 1.0, np.zeros((H, 1)), np.arange(H, dtype=float)[:, None]) - 0.5) * 2 - (Y - 80) * 0.10 + 60 * np.clip((Y - 270) / 110, 0, 1)
    x1 = np.arange(L, dtype=float)
    terr = crete(33, 372, 6, 160) + np.clip((x1 - 800) / 130, 0, 1) ** 2.2 * 150
    mur = (X < droite) & (Y < terr + 6)
    v = (0.10 + 0.85 * e) * (0.42 + 0.68 * np.clip(0.2 + X / 560, 0, 1))
    t.rampe(v, ["nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2", "gris_5", "ciel_4"], mur)
    t.aplat(mur & fis, "nuit_2")
    t.aplat(mur & (X > droite - 3 - 3 * e) & (e > 0.35), "blanc_chaud")
    b = 1 + 0.3 * (bruit(35, 34, 5) - 0.5)
    d = np.hypot((X - 250) / 62, np.clip(366 - Y, 0, None) / 104) / b
    t.aplat((d < 1.12) & (Y < terr + 6), "roche_ombre"); t.aplat((d < 1.05) & (Y < terr + 6), "nuit_2"); t.aplat((d < 0.98) & (Y < terr + 6), "nuit_1")
    m = (bruit(36, 40, 6) > 0.60) & mur & (d > 1.15) & (e > 0.42)
    t.rampe(e + (bruit(41, 4, 2) - 0.5) * 0.6, HERBE[1:5], m)
    rng = np.random.default_rng(42)
    for _ in range(150):                     # lianes et touffes accrochées
        x, y = int(rng.uniform(0, 520)), int(rng.uniform(4, 330))
        if mur[y, x] and d[y, x] > 1.2:
            for j in range(int(rng.uniform(5, 26))):
                t.rect(x + 2 * np.sin(j * 0.3 + x), y + j, 1 + (j % 4 == 0), 1, HERBE[1 + (j % 3)])
    s = Y > terr
    g = bruit(37, 26, 6, 2.6)
    vs = 0.38 + relief(g, 0, -1, 5.0) + (g - 0.5) * 0.7 + 0.35 * np.clip(1 - (Y - terr) / 16, 0, 1) - 0.22 * np.clip((Y - terr) / 80, 0, 1)
    t.rampe(vs, HERBE, s)
    escarpe = s & (Y > terr + 10 + 12 * bruit(43, 20)) & (X > 800 + 90 * bruit(44, 40, 4))
    t.rampe(0.15 + e * 0.6, ["nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2"], escarpe)
    pierre = s & (np.hypot((X - 270) / 250, (Y - terr) / 46) + 0.7 * (bruit(38, 24, 5) - 0.2) < 1.0)
    t.rampe(0.42 + relief(bruit(39, 16, 5, 2.0), 0, -1, 4.0) + X / 2200, ["nuit_2", "roche_ombre", "gris_3", "pierre_1", "pierre_2"], pierre)
    for _ in range(3000):
        x = rng.uniform(430, 940)
        y = terr[int(x)] + 74 * rng.random() ** 1.6
        if y < H and not pierre[int(min(H - 1, y)), int(x)] and not escarpe[int(min(H - 1, y)), int(x)]:
            h = rng.uniform(4, 12)
            for j in range(int(h)):
                t.rect(x + rng.uniform(-0.2, 0.3) * j, y - j, 1, 1, HERBE[min(5, 2 + int(3.4 * j / h))])
    for nom, x, y in (("buisson/buisson_vert_1", 470, 384), ("herbe/fougere_1", 524, 392), ("herbe/herbe_haute_1", 404, 392), ("arbre/pin_2", 90, 390), ("buisson/genet_1", 610, 388)):
        t.poser(plante(nom), x, y)
    t.sauver("falaise")


def mains():
    """La paroi des anciens : des dizaines de mains soufflées à l'ocre, des bisons, des signes."""
    t = Toile()
    e, fis = paroi(41)
    v = 0.12 + 0.72 * e
    t.rampe(v, ["brun_2", "terre_1", "terre_2", "terre_3", "terre_4", "sable_2", "sable_3"])
    t.aplat(fis, "terre_1")
    for c, x, y in (("paroi_ornee_1", 560, 20), ("paroi_ornee_4", 230, 40), ("paroi_ornee_2", 860, 36), ("paroi_ornee_6", 640, 350), ("paroi_ornee_3", 330, 360), ("paroi_ornee_8", 900, 356)):
        peinture(t, c, x, y)
    rng = np.random.default_rng(8)
    grain = rng.random((H, L))
    places = []
    for _ in range(400):
        x, y, k = rng.uniform(150, 1130), rng.uniform(70, 400), rng.uniform(1.5, 3.0)
        if all(np.hypot(x - a, y - b) > 17 * (k + c) for a, b, c in places):
            places.append((x, y, k))
    for i, (cx, cy, k) in enumerate(places):
        n = 4
        im = Image.new("L", (int(34 * k * n), int(38 * k * n)))
        dr = ImageDraw.Draw(im)
        q = lambda *z: tuple(w * k * n for w in z)
        dr.ellipse(q(10, 17, 23, 31), fill=255); dr.rectangle(q(13, 27, 20, 37), fill=255)
        for x0, y0, xx, yy, r in ((12, 20, 7.5, 9, 1.7), (15, 18, 13, 5, 1.8), (18, 18, 19, 5, 1.8), (21, 20, 24.5, 9, 1.6), (12, 26, 4, 19, 1.9)):
            for j in range(30):
                px, py = x0 + (xx - x0) * j / 29, y0 + (yy - y0) * j / 29
                rr = r * (1 - 0.18 * j / 29)
                dr.ellipse(q(px - rr, py - rr, px + rr, py + rr), fill=255)
        im = im.rotate(float(rng.uniform(-28, 28)), expand=True)
        im = im.resize((im.width // n, im.height // n), Image.BOX)
        if i % 2:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        zone = Image.new("L", (L, H)); zone.paste(im, (int(cx - im.width / 2), int(cy - im.height / 2)))
        from PIL import ImageFilter
        flou = np.array(zone.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(3.2 * k))) / 255.0
        m = np.array(zone) > 127
        souffle = (flou * 1.5 > grain) & ~m & (flou > 0.05)
        t.rampe(v, ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2"] if i % 4 else ["brun_1", "gris_1", "gris_2"], souffle)
    t.sauver("mains")


def toundra():
    """La steppe à mammouths : neige soufflée, herbes gelées, mares prises par la glace."""
    t = Toile()
    c = crete(620, 306, 8, 300)
    zone = Y > c
    p = np.clip((Y - c) / (H - c), 0, 1)
    dd = 1 / (p + 0.22)
    u, w = (X - 640) * dd * 0.55, 420 * dd
    g = bruit(621, 60, 6, 1.4, u, w)
    t.rampe(0.55 + relief(g, 0, -1, 3.0) + (g - 0.5) * 0.9 + (bruit(622, 5, 3) - 0.5) * 0.3 - 0.15 * p, ["lointain_1", "ciel_2", "lointain_2", "neige_ombre", "ciel_4", "blanc_chaud"], zone)
    sec = zone & (bruit(623, 44, 5, 1.6, u, w) > 0.60)
    t.rampe(0.5 + (bruit(624, 5, 3) - 0.5) * 1.3, ["terre_2", "terre_3", "sable_1", "sable_2", "ciel_4"], sec)
    rng = np.random.default_rng(625)
    for _ in range(4200):
        x, y = rng.uniform(0, L), 308 + 148 * rng.random() ** 0.8
        if zone[int(y), int(x)] and (sec[int(y), int(x)] or rng.random() < 0.05):
            h = 3 + 12 * (y - 300) / 156 * rng.random()
            for j in range(int(h)):
                t.rect(x + 0.35 * j, y - j, 1, 1, ["terre_2", "sable_1", "sable_2", "ciel_4"][min(3, int(4 * j / h))])
    t.sauver("toundra")


# ------------------------------------------------------------------ le futur
def pas_de_tir():
    """L'aube du futur : la plaine d'envol, sa tour de service, ses hangars, ses projecteurs."""
    t = Toile()
    halo = np.clip(1 - np.hypot(X - 640, (Y - 420) * 1.3) / 700, 0, 1) ** 1.4
    t.rampe(Y / 470 + halo * 0.22 + (bruit(80, 60, 4, 6.0) - 0.5) * 0.08, ["nuit_1", "nuit_2", "neon_1", "neon_2", "futur_2", "ciel_3", "ciel_4"])
    etoiles(t, 81, 700, 260)
    b = bruit(84, 60, 6, 5.0)
    t.rampe(0.35 + relief(b, 0, 1, 8.0), ["neon_1", "neon_2", "futur_2", "ciel_3", "ciel_4"], b > 0.56 + 0.25 * np.abs(Y - 300) / 60)
    for g, base, a, c in ((82, 352, 26, "futur_1"), (83, 378, 14, "neon_1")):
        t.aplat(Y > crete(g, base, a, 180), c)
    t.rampe(0.35 + (bruit(85, 6, 3, 3.0) - 0.5) * 0.9 - (Y - 404) / 160, ["nuit_1", "nuit_2", "neon_1", "neon_2"], Y > 404)
    for x in (716, 752):                        # la tour de service, en treillis
        t.rect(x, 130, 4, 278, "neon_2"); t.rect(x, 130, 1, 278, "futur_4")
    for i, y in enumerate(range(130, 406, 14)):
        t.rect(716, y, 40, 2, "futur_2"); t.rect(716, y, 40, 1, "futur_3")
        for k in range(36):
            t.rect(718 + (k if i % 2 else 35 - k), y + k * 14 / 36, 1, 1, "futur_2")
        if i % 3 == 0:
            t.rect(726, y + 4, 3, 3, "ampoule_2"); t.rect(744, y + 4, 3, 3, "ocre_rouge_3")
    for y in (176, 246, 316):
        t.rect(668, y, 50, 5, "neon_2"); t.rect(668, y, 50, 1, "futur_4")
        for k in range(0, 50, 7):
            t.rect(668 + k, y + 5, 1, 4, "neon_2")
        t.rect(668, y + 9, 50, 1, "neon_2")
    t.rect(735, 88, 2, 42, "futur_3"); t.rect(733, 86, 6, 3, "ocre_rouge_3")
    t.rect(560, 398, 170, 10, "nuit_2"); t.rect(560, 398, 170, 2, "futur_3")
    for x, r in ((170, 54), (300, 34), (1040, 62), (1170, 38), (960, 28)):     # coupoles
        d = np.hypot(X - x, (Y - 408) * 1.1)
        dome = (d < r) & (Y < 408)
        t.rampe(0.6 - (X - x) / r * 0.3 - (408 - Y) / r * 0.2, ["nuit_2", "futur_1", "futur_2", "futur_3"], dome)
        t.aplat(dome & (d > r - 2), "futur_4")
        for k in range(-3, 4):
            t.aplat(dome & (np.abs((X - x) - k * 0.3 * np.sqrt(np.clip(r * r - (408 - Y) ** 2 * 1.2, 0, None))) < 0.6), "futur_3")
            t.rect(x + k * r / 4, 400, 4, 5, "ampoule_2")
    for x in range(0, L, 30):
        t.rect(x, 414, 3, 2, "futur_4"); t.rect(x + 12, 436, 5, 2, "ampoule_2")
    rng = np.random.default_rng(86)
    for _ in range(30):                         # la foule venue voir
        figure(t, rng.uniform(170, 470) + (rng.random() < 0.5) * 640, 446 + rng.uniform(-4, 8), 2, ("nuit_1", "nuit_2"), 0, "nuit_1")
    t.sauver("envol")


def fusee():
    t = Toile(72, 224)
    y, x = np.mgrid[0:224, 0:72].astype(float)
    cx = 36
    larg = 17 * np.clip(y / 54, 0, 1) ** 0.62
    corps = (np.abs(x - cx) < larg) & (y < 200)
    t.rampe(0.98 - (x - cx + 6) / 34 * 0.9 * ((x - cx) > -6), ["ciel_1", "ciel_2", "neige_ombre", "ciel_4", "blanc_chaud"], corps)
    for q in (52, 56, 96, 136, 140, 176):
        t.aplat(corps & (np.abs(y - q) < 1), "ciel_2")
    t.aplat(corps & (y > 100) & (y < 112), "futur_2"); t.aplat(corps & (y > 100) & (y < 103), "futur_3")
    t.aplat(corps & (y < 16), "futur_2")
    for q, r in ((74, 6), (124, 4)):
        t.aplat(np.hypot(x - cx, y - q) < r, "nuit_2"); t.aplat(np.hypot(x - cx, y - q) < r - 1.6, "futur_4"); t.aplat(np.hypot(x - cx + 1, y - q + 1) < 1.5, "blanc_chaud")
    for k in range(60, 196, 8):
        t.rect(cx + 9, k, 1, 4, "ciel_2")
    for s in (-1, 1):                           # propulseurs et ailerons
        bx = cx + s * 21
        b = (np.abs(x - bx) < 6.5 * np.clip((y - 108) / 22, 0, 1) ** 0.6) & (y > 108) & (y < 204)
        t.rampe(0.9 - (x - bx) / 14, ["ciel_1", "ciel_2", "neige_ombre", "blanc_chaud"], b)
        t.aplat(b & (np.abs(y - 150) < 1.5), "futur_2")
        ail = (s * (x - bx) >= 4) & (s * (x - bx) < 4 + (y - 168) * 0.26) & (y > 168) & (y < 212)
        t.aplat(ail, "futur_2" if s < 0 else "neon_2"); t.aplat(ail & (y > 209), "nuit_2")
        t.rect(bx - 5, 204, 10, 8, "roche_ombre"); t.rect(bx - 5, 204, 4, 8, "pierre_1")
    t.rect(cx - 11, 200, 22, 14, "roche_ombre"); t.rect(cx - 11, 200, 8, 14, "pierre_1"); t.rect(cx - 12, 212, 24, 2, "gris_2")
    t.sauver("fusee")


def colonie():
    """Une autre planète : une cité sous verre, ses serres, ses routes, sous un monde aux anneaux."""
    t = Toile()
    neb = bruit(98, 130, 7, 1.6)
    t.rampe(Y / 560 + np.clip(neb - 0.45, 0, 1) * 1.1, ["nuit_1", "nuit_1", "nuit_2", "futur_1", "neon_2", "futur_2", "futur_3"])
    etoiles(t, 91, 1500, 380)
    cx, cy, r = 900, 150, 104
    d = np.hypot(X - cx, Y - cy)
    ax, ay = (X - cx) * 0.94 + (Y - cy) * 0.34, -(X - cx) * 0.34 + (Y - cy) * 0.94
    an = np.hypot(ax, ay * 4.4)
    anneau = (an > 134) & (an < 216) & ~((an > 176) & (an < 182))
    bandes = bruit(92, 46, 6, 2.4, ax, ay * 2)
    ombre = np.clip(1.15 - np.hypot(X - cx + 44, Y - cy + 38) / 156, 0, 1)
    boule = d < r
    t.rampe(ombre * (0.72 + 0.34 * np.sin(ay / 7.5 + bandes * 5) + 0.18 * np.sin(ay / 2.6 + bandes * 9)), ["nuit_1", "futur_1", "neon_2", "futur_2", "ciel_3", "ciel_4", "blanc_chaud"], boule)
    vus = anneau & (~boule | (ay > 0))
    t.rampe(0.9 - np.abs(an - 175) / 70 + 0.16 * np.sin(an * 0.9) + 0.1 * np.sin(an * 2.7), ["futur_1", "futur_2", "ciel_3", "ciel_4"], vus)
    for mx, my, mr in ((300, 96, 20), (470, 58, 8)):
        dm = np.hypot(X - mx, Y - my)
        t.rampe(0.8 - (X - mx) / mr * 0.4 + (bruit(99, 6, 3) - 0.5) * 0.6, ["neon_1", "ciel_1", "ciel_2", "neige_ombre", "ciel_4"], dm < mr)
    for g, base, a, c in ((93, 326, 44, "futur_1"), (94, 362, 24, "neon_1")):
        k = crete(g, base, a, 130)
        b = bruit(g + 40, 30, 6)
        t.rampe(0.35 + relief(b, -1, -1, 7.0), ["nuit_2", c, "neon_2", "futur_2"], Y > k)
    s = crete(95, 398, 6, 150)
    b = bruit(96, 26, 6, 3.4)
    t.rampe(0.5 + relief(b, 0, -1, 7.0) - (Y - s) / 150, ["nuit_1", "nuit_2", "neon_1", "neon_2", "ciel_2"], Y > s)
    rng = np.random.default_rng(97)
    for x, r in ((1130, 92), (250, 84), (640, 70), (452, 128)):
        base = 408
        d = np.hypot(X - x, Y - base)
        dome = (d < r) & (Y < base)
        t.rampe((base - Y) / r * 0.7, ["futur_3", "futur_2", "futur_1", "futur_1"], dome)
        for k in range(int(r / 5)):               # les tours sous le verre
            bx = x + rng.uniform(-0.78, 0.70) * r
            hb = np.sqrt(max(0, r * r - (bx + 6 - x) ** 2)) * rng.uniform(0.25, 0.78)
            lb = rng.uniform(8, 14)
            t.rect(bx, base - hb, lb, hb, "nuit_2"); t.rect(bx, base - hb, 1, hb, "futur_3"); t.rect(bx + lb * 0.7, base - hb, lb * 0.3, hb, "nuit_1")
            for wy in range(int(base - hb) + 3, base - 3, 4):
                for wx in range(int(bx) + 2, int(bx + lb) - 2, 3):
                    if rng.random() < 0.62:
                        t.rect(wx, wy, 2, 2, "ampoule_2" if rng.random() < 0.75 else "futur_4")
        arbres_ronds(t, x, int(r / 5), x - r * 0.85, x + r * 0.85, base - 3, base, (4, 9))
        ry = np.sqrt(np.clip(r * r - (Y - base) ** 2, 0, None))
        for k in range(-3, 4):
            t.aplat(dome & (np.abs((X - x) - k * 0.28 * ry) < 0.6), "futur_3")
        for q in (0.35, 0.68):
            t.aplat(dome & (np.abs(base - Y - q * r) < 0.6), "futur_3")
        t.aplat((d < r) & (d > r - 2.2) & (Y < base), "futur_4")
        ang = np.arctan2(base - Y, x - X)
        t.aplat((np.abs(d - r * 0.86) < 1.6) & (ang > 0.65) & (ang < 1.2) & (Y < base), "blanc_chaud")
        t.rect(x - r - 5, base - 2, 2 * r + 10, 8, "nuit_2"); t.rect(x - r - 5, base - 2, 2 * r + 10, 1, "futur_4")
        for k in range(int(r / 8)):
            t.rect(x - r + k * 16, base + 1, 5, 2, "ampoule_2")
    for x in range(700, 1040, 34):                # les panneaux solaires
        for j in range(16):
            t.rect(x - j * 0.6, 412 - 16 + j, 26, 1, "futur_2" if j % 5 else "futur_4")
        t.rect(x + 8, 412, 3, 8, "nuit_2")
    for _ in range(9):
        figure(t, rng.uniform(700, 1050), 440 + rng.uniform(-6, 8), 2, ("blanc_chaud", "ciel_2"), 0, "blanc_chaud")
    t.sauver("colonie")


def train():
    """Une locomotive à vapeur et ses voitures éclairées, vers la gauche."""
    t = Toile(560, 64)
    y, x = np.mgrid[0:64, 0:560].astype(float)
    c, r = "nuit_1", "gris_4"
    t.aplat((x > 16) & (x < 92) & (np.abs(y - 32) < 13), "suie_1"); t.rect(16, 20, 76, 2, r); t.rect(16, 25, 76, 1, "suie_3")
    for q in (28, 48, 68, 88):
        t.rect(q, 19, 2, 26, "or_2")
    t.aplat(np.hypot(x - 17, y - 32) < 13, "suie_2"); t.aplat(np.hypot(x - 15, y - 32) < 4, "ampoule_2")
    t.rect(26, 4, 11, 16, c); t.rect(23, 2, 17, 4, "suie_2"); t.rect(23, 2, 17, 1, r); t.rect(56, 13, 13, 8, "or_2"); t.rect(56, 13, 13, 2, "or_4")
    t.rect(92, 8, 38, 38, c); t.rect(87, 4, 48, 5, "suie_2"); t.rect(87, 4, 48, 1, r); t.rect(99, 15, 18, 13, "ampoule_2"); t.rect(107, 15, 2, 13, c)
    t.rect(4, 46, 130, 5, "suie_1"); t.rect(4, 46, 130, 1, "or_2"); t.aplat((x < 16) & (y > 46) & (x > (y - 46) * 0.2) & (y < 58), "brique_2")
    t.rect(138, 22, 44, 26, c); t.aplat((x > 140) & (x < 180) & (y > 14 + 5 * np.abs(np.sin(x / 5))) & (y < 24), "suie_2")
    for k in range(3):
        a = 190 + k * 122
        t.rect(a, 12, 114, 36, "brique_1"); t.rect(a, 12, 114, 1, "brique_3"); t.rect(a, 34, 114, 2, "or_2"); t.rect(a - 3, 8, 120, 5, "suie_2"); t.rect(a - 3, 8, 120, 1, r)
        for j in range(8):
            t.rect(a + 7 + j * 13, 17, 9, 13, "ampoule_2" if (j + k) % 5 else "ampoule_1"); t.rect(a + 7 + j * 13, 23, 9, 1, "brique_1")
            if (j * 3 + k) % 4 == 0:
                t.rect(a + 10 + j * 13, 23, 4, 7, "nuit_2")
    for q, rr in ((30, 6), (46, 6), (66, 10), (88, 10), (112, 7), (150, 6), (170, 6), (212, 6), (280, 6), (334, 6), (402, 6), (456, 6), (524, 6)):
        d = np.hypot(x - q, y - 62 + rr)
        t.aplat(d < rr, c); t.aplat((d < rr) & (d > rr - 1.6), r); t.aplat(d < 1.8, "or_2")
        t.aplat((d < rr) & ((np.abs(x - q) < 0.7) | (np.abs(y - 62 + rr) < 0.7)), "suie_3")
    t.rect(62, 51, 30, 2, r)
    t.sauver("train")


TOUT = [cadre, clairiere, lisiere, camp, avant_plan, champs, bataille, troupes, canon, tour_brisee, gens, costumes, attelage, logo, oiseaux, bouffees, age_village, age_cite, age_usines, age_ville, cite, usines, ville,
        nuit, aube, montagnes, plaine, grotte, bouche, falaise, mains, toundra, pas_de_tir, fusee, colonie, train]
if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    for f in TOUT:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
