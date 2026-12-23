#!/usr/bin/env python3
"""Compléments de l'âge du bronze (docs/antiquite.md, « Compléter l'âge du bronze », 23/12) : maison de
briques (dehors et dedans), stèle des lois, four à pain, grand bain, et les objets posés sur la peau
(briques, balance, soufflet, lance de bronze, araire, pain, disque du ciel).

PixelLab étant épuisé, les bâtiments sont dessinés ici dans son style : vue isométrique 2:1, lumière d'en
haut à gauche, matières calculées dans le plan de chaque face, contour sombre, puis chaque pixel ramené à la
palette permise de l'Antiquité (assets_antiquite.permises). La lance et la brique partent d'une pièce
PixelLab déjà en jeu (lance de silex, lingot de bronze), reteintée.

Usage : python3 outils/assets_age_bronze.py   puis dessins_objets.py, outils_en_main.py,
assets_chantiers.py et emprises.py (dans cet ordre).
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets_antiquite as AQ  # noqa: E402
from atelier_art import RACINE, hache  # noqa: E402
from dessins_objets import OMBRE, piece, sans_ombre  # noqa: E402

ASSETS = os.path.join(RACINE, "assets")
NOIR = (34, 28, 36)
ECRITS = []


# ------------------------------------------------------------------ toile isométrique
class Iso:
    """Toile en pixels d'art. Un point (u, v, z) tombe en x = cx + u - v, y = cy + (u + v) / 2 - z :
    u descend vers la droite, v vers la gauche, z monte."""

    def __init__(self, w, h, cx, cy):
        self.w, self.h, self.cx, self.cy = w, h, cx, cy
        self.c = np.zeros((h, w, 3))
        self.op = np.zeros((h, w), bool)
        self.herbe = np.zeros((h, w), bool)     # brins : jamais cernés
        self.piece = np.zeros((h, w), int)      # numéro de la face : un trait sépare deux faces
        self.y, self.x = np.mgrid[:h, :w].astype(float)
        self.n = 0

    def _poser(self, m, couleur, trait=True):
        self.n += 1
        self.c[m] = np.broadcast_to(couleur, self.c.shape)[m]
        self.op |= m
        if trait:
            self.piece[m] = self.n

    def gauche(self, v, u0, u1, z0, z1, peindre, trait=True):
        """Face tournée vers le bas à gauche (plan v constant), u de u0 à u1."""
        u = self.x - self.cx + v
        z = self.cy + (u + v) / 2 - self.y
        m = (u >= u0) & (u < u1) & (z >= z0) & (z < z1)
        self._poser(m, peindre(u - u0, z - z0), trait)

    def droite(self, u, v0, v1, z0, z1, peindre, trait=True):
        """Face tournée vers le bas à droite (plan u constant), v de v0 à v1."""
        v = u - (self.x - self.cx)
        z = self.cy + (u + v) / 2 - self.y
        m = (v > v0) & (v <= v1) & (z >= z0) & (z < z1)
        self._poser(m, peindre(v1 - v, z - z0) * 0.74, trait)

    def dessus(self, u0, u1, v0, v1, z, peindre, trait=True):
        a, b = self.x - self.cx, 2 * (self.y - self.cy + z)
        u, v = (a + b) / 2, (b - a) / 2
        m = (u >= u0) & (u < u1) & (v >= v0) & (v < v1)
        self._poser(m, peindre(u - u0, v - v0), trait)

    def boite(self, u0, u1, v0, v1, z0, z1, mur, haut):
        self.dessus(u0, u1, v0, v1, z1, haut)
        self.gauche(v1, u0, u1, z0, z1, mur)
        self.droite(u1, v0, v1, z0, z1, mur)

    def coller(self, img, x, y):
        """Pose une image (pied au centre bas en x, y)."""
        a = np.asarray(img.convert("RGBA"))
        x0, y0 = int(x - img.width // 2), int(y - img.height)
        s = a[..., 3] > 128
        yy, xx = np.nonzero(s)
        yy, xx, k = yy + y0, xx + x0, s.nonzero()
        ok = (yy >= 0) & (yy < self.h) & (xx >= 0) & (xx < self.w)
        self.n += 1
        self.c[yy[ok], xx[ok]] = a[k[0][ok], k[1][ok], :3]
        self.op[yy[ok], xx[ok]] = True
        self.piece[yy[ok], xx[ok]] = 0

    def image(self):
        """Trait sombre entre deux faces et autour du dessin, puis couleurs de la palette."""
        p, c = self.piece, self.c.copy()
        for dy, dx in ((0, 1), (1, 0)):
            q = np.roll(p, (dy, dx), (0, 1))
            c[(p != q) & (p > 0) & (q > 0) & self.op] *= 0.55
        plein = self.op & ~self.herbe
        bord = plein & ~nd.binary_erosion(np.pad(plein, 1))[1:-1, 1:-1]
        c[bord] = NOIR
        a = np.dstack([c.clip(0, 255), self.op * 255]).astype("uint8")
        return AQ.quantifier(Image.fromarray(a, "RGBA"), PALETTE)


PALETTE = AQ.permises(list(json.load(open(AQ.PAL_PL))["couleurs"].values()))
# la teinte de l'ombre portée est réservée : dessins_objets.sans_ombre effacerait ces pixels d'une pièce
PALETTE = tuple(p[(PALETTE[0] != OMBRE).any(1)] for p in PALETTE)


# ------------------------------------------------------------------ matières (u le long du mur, z vers le haut)
def _bruit(u, z, g):
    n = hache(256, 256, g)
    return n[np.floor(z).astype(int) % 256, np.floor(u).astype(int) % 256]


def briques(teinte=(176, 108, 74), g=1, hb=4, lb=8, usure=0.0):
    """Assises de briques cuites : joints clairs de bitume et de terre, briques inégales."""
    t = np.array(teinte, float)

    def f(u, z):
        rang = np.floor(z / hb)
        uu = u + (rang % 2) * lb / 2
        col = np.floor(uu / lb)
        ton = 0.84 + 0.30 * _bruit(col * 3 + 7, rang * 5 + 3, g)
        fin = 0.95 + 0.10 * _bruit(u, z, g + 1)
        lum = ton * fin * (1 + 0.10 * ((z % hb) >= hb - 1))      # arête haute éclairée
        c = t * lum[..., None]
        joint = ((z % hb) < 1) | ((uu % lb) < 1)
        c = np.where(joint[..., None], np.array((112, 72, 56)) * fin[..., None], c)
        if usure:                                                # enduit de terre encore accroché
            tache = nd.gaussian_filter(_bruit(u, z, g + 9), 4)
            m = tache > np.quantile(tache, 1 - usure)
            c = np.where(m[..., None], np.array((196, 152, 108)) * fin[..., None], c)
        return c
    return f


def uni(teinte, g=3, grain=0.12):
    t = np.array(teinte, float)
    return lambda u, z: t * (1 - grain / 2 + grain * _bruit(u, z, g))[..., None]


def planches(teinte=(122, 82, 54), g=5, larg=4):
    t = np.array(teinte, float)

    def f(u, z):
        c = t * (0.86 + 0.26 * _bruit(np.floor(u / larg) * 5, z * 0 + 2, g))[..., None]
        c = c * (0.94 + 0.12 * _bruit(u, np.floor(z / 3), g + 1))[..., None]
        return np.where(((u % larg) < 1)[..., None], c * 0.6, c)
    return f


def natte(u, v):
    """Natte de roseaux tressée."""
    k = (np.floor(u / 3) + np.floor(v / 3)) % 2
    c = np.where((k > 0)[..., None], np.array((206, 170, 104.)), np.array((178, 138, 82.)))
    return c * (0.9 + 0.2 * _bruit(u, v, 31))[..., None]


def terrasse(u, v):
    c = np.array((190, 148, 104.)) * (0.9 + 0.16 * _bruit(u, v, 17))[..., None]
    fissure = _bruit(np.floor(u / 2), np.floor(v / 2), 19) > 0.95
    return np.where(fissure[..., None], c * 0.78, c)


# ------------------------------------------------------------------ bâtiments
def _pot(cote):
    from dessins_objets import reduire
    return reduire(sans_ombre(Image.open(os.path.join(ASSETS, "props/atelier/pot_0.png"))), cote)


def _touffes(t, pts):
    for i, (x, y) in enumerate(pts):
        for k in range(5):
            dx, h = k * 2 - 4, 3 + (i * 7 + k * 5) % 4
            for j in range(h):
                xx, yy = int(x + dx + (k - 2) * j * 0.25), int(y - j)
                if 0 <= xx < t.w and 0 <= yy < t.h:
                    t.c[yy, xx] = (84, 108, 58) if j < h - 1 else (128, 144, 78)
                    t.herbe[yy, xx] |= not t.op[yy, xx]
                    t.op[yy, xx], t.piece[yy, xx] = True, 0


def _porte_gauche(t, v, u, larg, haut):
    """Porte en plein cintre dans une face gauche : claveaux de briques, ombre dedans."""
    U = t.x - t.cx + v
    Z = t.cy + (U + v) / 2 - t.y
    d = np.where(Z > haut, np.hypot(U - u, Z - haut), np.abs(U - u))
    r = larg / 2
    ok = (Z >= 0)
    arc = ok & (d < r + 4)
    t._poser(arc, np.array((206, 134, 92.)) * (0.82 + 0.3 * _bruit(np.floor((U + Z) / 3), np.floor(Z / 3), 41))[..., None])
    t._poser(ok & (d < r), np.array((40, 30, 38.)))
    t._poser(ok & (d < r) & (U > u + r - 3), np.array((92, 62, 46.)))      # épaisseur du mur, éclairée


def maison(dedans=False):
    """Maison de briques à toit plat : murs, porte cintrée, fenêtres hautes, poutres qui dépassent,
    parapet, natte tendue sur la terrasse, escalier. Dedans : murs coupés, foyer, nattes, jarres."""
    t = Iso(144, 144, 72, 60)
    U, V, H = 62, 52, 46
    t.boite(-3, U + 3, -3, V + 3, 0, 3, briques((150, 94, 68), 51), uni((168, 120, 86)))
    if dedans:
        bas = 14
        t.dessus(0, U, 0, V, 3, lambda u, v: briques((196, 140, 100), 61, 6, 12)(u, v))
        # murs du fond, vus de l'intérieur : plan v = 0 (à droite au fond) et u = 0 (à gauche au fond)
        t.gauche(0, 0, U, 3, H, briques((188, 122, 86), 52, usure=0.35))
        t.droite(0, 0, V, 3, H, briques((200, 128, 90), 53, usure=0.35))
        for u in (10, 26, 42):                                             # niches
            t.gauche(0, u, u + 9, 22, 34, uni((74, 48, 44)))
        t.droite(0, 18, 32, 20, 34, uni((92, 60, 52)))
        t.dessus(-4, U, -4, 0, H, uni((214, 160, 116)))
        t.dessus(-4, 0, 0, V, H, uni((214, 160, 116)))
        t.dessus(6, 24, 6, 34, 4, natte)
        t.dessus(6, 24, 6, 14, 6, uni((222, 200, 160)))
        t.dessus(40, 57, 4, 20, 4, natte)
        foyer = np.hypot(t.x - 82, (t.y - 92) * 2)
        t._poser(foyer < 13, np.array((128, 118, 116.)) * (0.8 + 0.4 * _bruit(np.floor(t.x / 4), np.floor(t.y / 3), 8))[..., None])
        t._poser(foyer < 8, np.array((48, 38, 42.)))
        t.coller(_pot(17), 118, 78)
        t.coller(_pot(13), 128, 87)
        # murs de devant, coupés bas
        for v0, v1 in ((0, V),):
            t.droite(U, v0, v1, 0, bas, briques((172, 104, 72), 54))
            t.dessus(U - 4, U, v0, v1, bas, uni((214, 160, 116)))
        for u0, u1 in ((0, 24), (42, U)):
            t.gauche(V, u0, u1, 0, bas, briques((172, 104, 72), 55))
            t.dessus(u0, u1, V - 4, V, bas, uni((214, 160, 116)))
        t.dessus(24, 42, V - 4, V + 3, 3, uni((180, 132, 94)))
    else:
        t.gauche(V, 0, U, 3, H, briques(g=54, usure=0.10))
        t.droite(U, 0, V, 3, H, briques(g=55, usure=0.10))
        # bandeau de cônes d'argile peints (rouge, noir, crème) sous le parapet, comme à Uruk
        teintes = np.array([(206, 178, 132), (150, 72, 56), (206, 178, 132), (62, 48, 52)], float)
        for f, a in ((t.gauche, (V, 0, U)), (t.droite, (U, 0, V))):
            f(*a, 37, 41, lambda u, z: teintes[((np.floor(u / 2) + np.floor(z)) % 4).astype(int)])
        for u in range(6, U, 11):                                          # têtes de poutres
            t.gauche(V, u, u + 4, 31, 35, uni((116, 76, 50)))
        for v in range(6, V, 11):
            t.droite(U, v, v + 4, 31, 35, uni((132, 88, 58)))
        _porte_gauche(t, V, 33, 15, 17)
        for v in (12, 31):
            t.droite(U, v, v + 8, 17, 27, uni((206, 150, 108)))
            t.droite(U, v + 1, v + 7, 18, 26, lambda u, z: np.where(((np.floor(u) % 3) == 0)[..., None],
                                                                np.array((150, 104, 70.)), np.array((44, 34, 42.))))
        # terrasse creuse derrière le parapet
        t.dessus(0, U, 0, V, H, uni((214, 156, 112)))
        t.dessus(4, U - 4, 4, V - 4, H, terrasse)
        t.gauche(4, 4, U - 4, H - 5, H, briques((150, 94, 68), 56))
        t.droite(4, 4, V - 4, H - 5, H, briques((190, 120, 84), 57))
        # auvent de nattes sur quatre perches
        for u, v in ((10, 8), (36, 8), (10, 32)):
            t.dessus(u, u + 2, v, v + 2, H + 11, uni((120, 80, 52)))
            t.gauche(v + 2, u, u + 2, H, H + 11, uni((132, 88, 58)))
        t.dessus(7, 41, 6, 36, H + 12, natte)
        t.gauche(36, 7, 41, H + 9, H + 12, uni((166, 124, 74)))
        t.droite(41, 6, 36, H + 9, H + 12, uni((166, 124, 74)))
        t.gauche(35, 37, 39, H - 1, H + 9, uni((132, 88, 58)))
        t.coller(_pot(13), 100, 53)
    t.gauche(V + 12, 25, 41, 0, 2, uni((190, 140, 100)))                   # seuil
    t.dessus(25, 41, V + 3, V + 12, 2, uni((214, 164, 120)))
    if not dedans:
        t.coller(_pot(19), 26, 112)
        t.coller(_pot(14), 38, 120)
    _touffes(t, [(12, 98), (124, 102), (108, 112), (90, 121)])
    return t.image()


def stele():
    """Stèle des lois (Hammurabi, vers 1750 av. n. è.) : dalle de diorite sombre au sommet arrondi, le roi
    devant le dieu assis, puis les colonnes de signes ; socle de briques à deux marches."""
    t = Iso(72, 100, 34, 66)
    t.boite(-6, 30, -6, 22, 0, 6, briques(g=71), uni((206, 152, 110)))
    t.boite(0, 24, 0, 16, 6, 11, briques((190, 118, 82), 72), uni((214, 162, 118)))
    U0, U1, V, E, haut = 2, 22, 12, 7, 56
    dalle = np.array((86, 84, 96.))
    # tranche : le profil du sommet, reculé de l'épaisseur
    for k in range(E, -1, -1):
        v = V - k
        U = t.x - t.cx + v
        Z = t.cy + (U + v) / 2 - t.y
        c = (U0 + U1) / 2
        r = (U1 - U0) / 2
        m = (U >= U0) & (U < U1) & (Z >= 11) & (Z < haut + np.sqrt(np.clip(r * r - (U - c) ** 2, 0, None)) * 0.8)
        lum = 0.62 if k else 1.0
        t.piece[m] = 0
        t._poser(m, dalle * (lum * (0.9 + 0.2 * _bruit(U, Z, 73)))[..., None], trait=(k == 0))
    U = t.x - t.cx + V
    Z = t.cy + (U + V) / 2 - t.y
    face = m
    clair, sombre = np.array((150, 146, 152.)), np.array((56, 52, 66.))
    bord = face & ~nd.binary_erosion(face, iterations=2)
    t.c[bord] = dalle * 1.28
    # colonnes de signes en coins
    ecrit = face & (Z > 13) & (Z < 42) & (U > U0 + 2) & (U < U1 - 2)
    signe = (np.floor(Z) % 3 != 0) & (_bruit(U, Z, 77) > 0.42)
    t.c[ecrit & signe] = clair * 0.92
    t.c[ecrit & ~signe] = sombre * 1.15
    t.c[face & (np.abs(Z - 43) < 0.8)] = clair
    # relief : le roi debout à gauche, le dieu assis à droite
    def tache(u, z, ru, rz, col=clair):
        t.c[face & (((U - u) / ru) ** 2 + ((Z - z) / rz) ** 2 < 1)] = col
    t.c[face & (Z > 44) & ~bord] = sombre * 1.2
    tache(8, 49, 1.9, 5.5)
    tache(8, 56, 1.7, 1.8)
    t.c[face & (np.abs(Z - 52) < 0.7) & (U > 8) & (U < 12)] = clair
    tache(15.5, 49, 2.6, 3.4)
    tache(16, 54.5, 1.8, 3.2)
    tache(16, 59, 1.7, 2.0)
    t.c[face & (U > 14) & (U < 19) & (Z > 44) & (Z < 47)] = clair * 0.8
    _touffes(t, [(10, 80), (58, 84), (30, 93)])
    return t.image()


def eau(u, v):
    """Eau calme : fond de briques deviné, rides claires."""
    ride = np.sin(u * 0.55 + 2.2 * np.sin(v * 0.23)) + np.sin(v * 0.7 + u * 0.2)
    c = np.array((66, 124, 138.)) * (0.94 + 0.12 * _bruit(np.floor(u / 2), np.floor(v / 2), 23))[..., None]
    return np.where((ride > 1.35)[..., None], np.array((136, 186, 184.)), np.where((ride < -1.3)[..., None], c * 0.82, c))


def four_pain():
    """Four à pain : coupole d'argile sur un socle de briques, bouche basse, miches qui refroidissent."""
    t = Iso(88, 80, 42, 34)
    t.boite(0, 38, 0, 34, 0, 9, briques(g=81), uni((206, 150, 108)))
    h = ((t.x - 45) / 25) ** 2 + ((t.y - 34) / 24) ** 2
    dome = (h < 1) & (t.y < 38) | ((np.hypot((t.x - 45) / 25, (t.y - 38) / 9) < 1) & (t.y >= 38))
    _vol(t, dome, (188, 128, 88), 82, 0.5)
    t.c[dome] *= (1.12 - 0.34 * ((t.x - 20) / 50).clip(0, 1))[dome][:, None]
    fissures = dome & (nd.gaussian_filter(_bruit(t.x, t.y, 83), 1.2) > 0.68)
    t.c[fissures] *= 0.8
    bouche = (np.hypot((t.x - 34) / 9, (t.y - 41) / 10) < 1) & (t.y < 44)
    t._poser(nd.binary_dilation(bouche, iterations=3) & (t.y < 45), np.array((214, 150, 108.)) * (0.8 + 0.3 * _bruit(np.floor(t.x / 4), np.floor(t.y / 4), 84))[..., None])
    t._poser(bouche, np.array((40, 28, 32.)))
    _vol(t, np.hypot((t.x - 46) / 5, (t.y - 12) / 2.4) < 1, (60, 42, 42), 85, 0)       # évent
    for x, y in ((24, 47), (33, 51), (43, 55)):
        m = np.hypot((t.x - x) / 5.4, (t.y - y) / 3.4) < 1
        _vol(t, m, (206, 148, 82), 86, 0.8)
        t.c[m & (np.abs(t.x - x) < 0.8)] = (238, 206, 146)
    t.coller(_pot(17), 74, 62)
    for i, (x, y) in enumerate(((8, 62), (16, 66), (12, 60))):                                 # bois prêt
        _vol(t, _ligne(t, (x - 6, y - 3), (x + 8, y + 4), 4), (126, 84, 56), 87 + i)
    _touffes(t, [(28, 72), (62, 74)])
    return t.image()


def bains():
    """Grand bain façon Mohenjo-Daro : bassin de briques étanche au bitume, marches, piliers tout autour."""
    t = Iso(168, 128, 84, 38)
    N, H = 74, 8
    t.boite(0, N, 0, N, 0, H, briques(g=91), briques((206, 146, 104), 92, 5, 10))
    a, b = 17, 60
    trou = np.zeros_like(t.op)
    X, Y = t.x - t.cx, 2 * (t.y - t.cy + H)
    uu, vv = (X + Y) / 2, (Y - X) / 2
    trou = (uu >= a) & (uu < b) & (vv >= a) & (vv < b)
    f = Iso(168, 128, 84, 38)                                                                   # dedans du bassin
    f.dessus(a, b + 20, a, b + 20, -4, eau)
    f.gauche(a, a, b, -4, H, briques((156, 98, 70), 93))
    f.droite(a, a, b, -4, H, briques((190, 122, 86), 94))
    f.gauche(a, a, b, -4, -2, uni((52, 42, 46)))                                               # bitume au ras de l'eau
    f.droite(a, a, b, -4, -2, uni((60, 48, 50)))
    for k in range(4):                                                                         # marches
        f.boite(a + 4 * k, a + 4 * k + 4, 28, 50, -4, H - 2 - 3 * k, uni((184, 122, 86)), uni((222, 170, 126)))
    t.n += 1
    t.c[trou], t.piece[trou] = f.c[trou], f.piece[trou] + 500
    bord = nd.binary_dilation(trou, iterations=2) & ~trou
    t._poser(bord, np.array((186, 126, 90.)) * (0.86 + 0.24 * _bruit(np.floor(t.x / 5), np.floor(t.y / 3), 95))[..., None])
    z1 = H + 22
    for q in (4, 24, 44, 64):                                                                  # deux rangs de piliers au fond
        t.boite(3, 9, q, q + 6, H, z1, briques((180, 112, 78), 96 + q), uni((214, 160, 116)))
    for q in (24, 44, 64):
        t.boite(q, q + 6, 3, 9, H, z1, briques((180, 112, 78), 97 + q), uni((214, 160, 116)))
    t.boite(1, 11, 2, 72, z1, z1 + 4, planches((132, 90, 58), 98), natte)
    t.boite(11, 72, 1, 11, z1, z1 + 4, planches((132, 90, 58), 99), natte)
    t.coller(_pot(19), 84, 106)
    t.coller(_pot(13), 97, 104)
    _touffes(t, [(14, 84), (154, 84), (50, 104), (122, 104)])
    return t.image()


# ------------------------------------------------------------------ objets de la peau
def _source(rid):
    return sans_ombre(Image.open(os.path.join(ASSETS, "props/atelier/%s_0.png" % rid)))


def _teinter(img, m, rampe):
    """Les pixels du masque passent dans la rampe (du sombre au clair) en gardant leur valeur."""
    a = np.asarray(img).copy()
    lum = a[..., :3] @ (0.3, 0.59, 0.11)
    v = (lum - lum[m].min()) / max(1.0, float(np.ptp(lum[m])))
    r = np.array(rampe, float)
    x = v * (len(r) - 1)
    i = np.clip(np.floor(x).astype(int), 0, len(r) - 2)
    c = r[i] + (r[i + 1] - r[i]) * (x - i)[..., None]
    a[m, :3] = c[m]
    return AQ.quantifier(Image.fromarray(a), PALETTE)


METAL = [(38, 28, 34), (92, 58, 34), (150, 104, 52), (200, 154, 84), (240, 214, 150)]
CUITE = [(44, 28, 32), (112, 62, 48), (164, 94, 68), (196, 122, 90), (222, 164, 126)]


def lance_bronze():
    img = _source("lance")
    a = np.asarray(img).astype(int)
    y, x = np.mgrid[:a.shape[0], :a.shape[1]]
    pointe = (a[..., 3] > 0) & (x - y * 0.8 > a.shape[1] * 0.47) & (a[..., 2] >= a[..., 0] - 14)    # silex : gris bleuté
    return _teinter(img, nd.binary_closing(pointe) & (a[..., 3] > 0), METAL)


def brique():
    """Trois briques : deux à plat, une posée dessus."""
    src = _source("bronze")
    a = np.asarray(src)
    une = _teinter(src, a[..., 3] > 0, CUITE)
    une = une.resize((round(une.width * 0.8), round(une.height * 0.8)), Image.NEAREST)
    c = Image.new("RGBA", (64, 56))
    for x, y in ((0, 14), (17, 12 + 8), (9, 0)):
        c.alpha_composite(une, (x, y))
    return c.crop(c.getbbox())


def _vol(t, m, teinte, g=1, relief=1.0):
    """Matière en volume sur une forme de l'Iso : éclairée du haut à gauche, bords tournés plus sombres."""
    h = np.sqrt(nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1])
    gy, gx = np.gradient(nd.gaussian_filter(h, 0.7))
    lum = 1.0 + relief * 0.8 * (gx * 0.6 + gy)
    t._poser(m, np.array(teinte, float) * (lum * (0.93 + 0.14 * _bruit(t.x, t.y, g)))[..., None])


def _ligne(t, p0, p1, ep):
    (x0, y0), (x1, y1) = p0, p1
    dx, dy = x1 - x0, y1 - y0
    k = np.clip(((t.x - x0) * dx + (t.y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(t.x - x0 - k * dx, t.y - y0 - k * dy) <= ep / 2


def balance():
    """Balance à fléau de bronze, deux plateaux pendus à des cordelettes, trois poids de pierre polie."""
    t = Iso(64, 58, 0, 0)
    corde, bronze = (206, 172, 116), (188, 136, 66)
    for cx, y in ((13, 38), (51, 33)):
        haut = (cx, 14 if cx < 30 else 9)
        for dx in (-9, 0, 9):
            t._poser(_ligne(t, haut, (cx + dx, y), 1.1), np.array(corde, float), trait=False)
    _vol(t, _ligne(t, (32, 3), (32, 46), 4.2), (142, 94, 58), 3)
    _vol(t, _ligne(t, (11, 14), (53, 8), 3.6), bronze, 4)
    _vol(t, np.hypot(t.x - 32, t.y - 10) < 4.6, (214, 166, 88), 5)
    _vol(t, (np.hypot((t.x - 32) / 13, (t.y - 48) / 5) < 1), (128, 84, 54), 6)
    for cx, y in ((13, 38), (51, 33)):
        _vol(t, (np.hypot((t.x - cx) / 11, (t.y - y) / 7) < 1) & (t.y >= y), bronze, 7)
        _vol(t, np.hypot((t.x - cx) / 11, (t.y - y) / 2.6) < 1, (222, 178, 104), 8, 0.4)
    _vol(t, np.hypot((t.x - 13) / 5, (t.y - 35.5) / 3.6) < 1, (150, 146, 150), 9)
    _vol(t, np.hypot((t.x - 51) / 6, (t.y - 31) / 3) < 1, (178, 110, 84), 10)
    for x, y, r in ((9, 52, 4.6), (19, 54, 3.4), (54, 52, 3.8)):
        _vol(t, np.hypot((t.x - x) / r, (t.y - y) / (r * 0.8)) < 1, (134, 130, 138), 11)
    img = t.image()
    return img.crop(img.getbbox())


def soufflet():
    """Soufflet de forge : poche de cuir plissée entre deux planches, poignées, tuyère d'argile."""
    t = Iso(66, 52, 0, 0)

    def forme(pts):
        from PIL import ImageDraw
        im = Image.new("1", (t.w, t.h))
        ImageDraw.Draw(im).polygon(pts, fill=1)
        return np.array(im)
    _vol(t, _ligne(t, (4, 44), (14, 40), 4), (126, 82, 54), 2)             # poignées
    _vol(t, _ligne(t, (6, 18), (16, 16), 4), (138, 92, 60), 2)
    _vol(t, forme([(10, 38), (20, 47), (36, 44), (52, 32), (48, 28), (18, 34)]), (128, 84, 54), 3)
    poche = forme([(13, 18), (30, 14), (50, 26), (51, 31), (34, 41), (13, 39), (9, 29)])
    _vol(t, poche, (146, 92, 62), 4, 1.2)
    ang = np.arctan2(t.y - 29, 54 - t.x)                                   # plis en éventail depuis la tuyère
    t.c[poche & ((np.floor((ang + 2) * 9) % 2) == 0)] *= 0.72
    _vol(t, forme([(12, 16), (22, 8), (38, 11), (53, 25), (49, 29), (30, 21), (14, 21)]), (162, 112, 72), 5)
    for x, y in ((18, 16), (24, 12), (33, 13), (41, 19), (47, 25)):        # clous de bronze
        t.c[(np.hypot(t.x - x, t.y - y) < 1.4)] = (232, 190, 112)
    _vol(t, _ligne(t, (49, 28), (62, 34), 7), (196, 124, 86), 6)
    _vol(t, np.hypot(t.x - 62, t.y - 34) < 2.2, (52, 36, 40), 7, 0)
    _vol(t, _ligne(t, (49, 23), (47, 33), 3), (206, 172, 116), 8)
    img = t.image()
    return img.crop(img.getbbox())


def _polygone(t, pts):
    from PIL import ImageDraw
    im = Image.new("1", (t.w, t.h))
    ImageDraw.Draw(im).polygon(pts, fill=1)
    return np.array(im)


def araire():
    """Araire : timon, sep qui glisse au sol, manche tenu d'une main, pointe de bronze, liens de corde."""
    t = Iso(84, 60, 0, 0)
    bois = (138, 92, 58)
    _vol(t, _ligne(t, (80, 9), (52, 17), 4.4), bois, 2)
    _vol(t, _ligne(t, (52, 17), (33, 36), 5.0), bois, 2)
    _vol(t, _ligne(t, (10, 5), (22, 40), 4.6), (150, 102, 64), 3)
    _vol(t, _ligne(t, (4, 8), (15, 4), 4.2), (150, 102, 64), 4)
    _vol(t, _polygone(t, [(14, 40), (24, 35), (50, 44), (56, 50), (44, 52), (18, 47)]), (120, 78, 50), 5)
    _vol(t, _polygone(t, [(46, 43), (56, 45), (70, 54), (56, 54), (46, 51)]), (206, 154, 80), 6)
    for p, q in (((30, 32), (39, 39)), ((28, 35), (37, 42)), ((17, 35), (25, 32)), ((49, 14), (54, 21))):
        _vol(t, _ligne(t, p, q, 2.2), (208, 176, 118), 7, 0.3)
    img = t.image()
    return img.crop(img.getbbox())


def pain():
    """Deux miches levées : croûte dorée, fendue en croix, farine."""
    t = Iso(64, 46, 0, 0)
    for x, y, rx, ry in ((40, 17, 20, 13), (22, 28, 20, 14)):
        m = np.hypot((t.x - x) / rx, (t.y - y) / ry) < 1
        _vol(t, m, (202, 136, 70), int(x), 1.1)
        d = np.hypot((t.x - x + 3) / rx, (t.y - y + 4) / ry)
        t.c[m] *= (1.14 - 0.36 * d.clip(0, 1.2))[m][:, None]
        for a in ((-1, 1), (1, 1)):
            fente = m & _ligne(t, (x - 9 * a[0], y - 7), (x + 9 * a[0], y + 3), 3.0)
            t.c[fente] = (240, 212, 158)
            t.c[m & _ligne(t, (x - 9 * a[0], y - 5.6), (x + 9 * a[0], y + 4.4), 1.0)] = (134, 82, 48)
        t.c[m & (_bruit(t.x, t.y, 12) > 0.93) & (t.y < y)] = (244, 230, 200)
    img = t.image()
    return img.crop(img.getbbox())


def disque_ciel():
    """Disque de Nebra : bronze patiné, or du soleil, du croissant, des étoiles et des deux arcs d'horizon."""
    t = Iso(58, 58, 0, 0)
    d = np.hypot(t.x - 28, t.y - 28)
    _vol(t, d < 27.5, (58, 104, 104), 3, 0.5)
    t.c[(d < 27) & (nd.gaussian_filter(_bruit(t.x, t.y, 5), 1.5) > 0.62)] *= 0.82
    ang = np.degrees(np.arctan2(28 - t.y, t.x - 28))
    arc = (d > 23) & (d < 26.4)
    or_ = np.array((236, 190, 92.))
    formes = [arc & (np.abs(ang) < 41), arc & (np.abs(ang) > 139), np.hypot(t.x - 19, t.y - 26) < 7.4,
              (np.hypot(t.x - 37, t.y - 24) < 9) & (np.hypot(t.x - 33.5, t.y - 21) > 7.6),
              (np.abs(np.hypot(t.x - 28, t.y - 40) - 12) < 1.8) & (t.y > 47) & (d < 26)]
    for m in formes:
        t.c[m] = (or_ * (0.88 + 0.2 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), 6))[..., None])[m]
        t.c[nd.binary_dilation(m, structure=[[0, 0, 0], [0, 1, 0], [0, 1, 0]]) & ~m & (d < 27)] *= 0.6
    etoiles = [(28, 6), (18, 9), (38, 8), (10, 16), (28, 13), (47, 14), (27, 36), (9, 38), (17, 41), (39, 38), (47, 38), (35, 46), (22, 46),
               (27, 20), (30, 23), (26, 24), (29, 17), (25, 18), (32, 19)]
    for x, y in etoiles:
        t.c[(np.abs(t.x - x) <= 0.5) & (np.abs(t.y - y) <= 0.5)] = or_
        t.c[(t.x == x + (x % 2)) & (t.y == y)] = or_
    img = t.image()
    return img.crop(img.getbbox())


OR = [(52, 32, 22), (120, 78, 30), (184, 134, 44), (226, 186, 78), (250, 232, 160)]
ARGENT = [(30, 32, 44), (82, 88, 104), (136, 144, 158), (190, 198, 208), (238, 242, 246)]
AIRAIN = [(36, 22, 24), (84, 46, 32), (134, 80, 50), (176, 114, 72), (214, 160, 110)]


def pieces(rampe):
    """Le tas de pièces de PixelLab mêlait les métaux : un tas par métal (Axel, 23/12 : or, argent et bronze)."""
    img = sans_ombre(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab/bruts/pieces.png")).convert("RGBA"))
    return _teinter(img, np.asarray(img)[..., 3] > 0, rampe)


OBJETS = {"pieces": lambda: pieces(OR), "pieces_argent": lambda: pieces(ARGENT), "pieces_bronze": lambda: pieces(AIRAIN),
          "brique": brique, "balance": balance, "soufflet": soufflet, "lance_bronze": lance_bronze,
          "araire": araire, "pain": pain, "disque_ciel": disque_ciel}
BATIMENTS = {"maison_briques": maison, "maison_briques_interieur": lambda: maison(True), "stele_lois": stele,
             "four_pain": four_pain, "bains": bains}
HAUTEURS = {"maison_briques": 124, "maison_briques_interieur": 124, "stele_lois": 96,      # « cadre » x 2
            "four_pain": 76, "bains": 116}


def ecrire(img, rel):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS.append(rel)


def main():
    for nom, f in BATIMENTS.items():
        img = f()
        # pas de vide sous le pied : le jeu pose le bas de l'image au sol, l'ombre s'y accroche
        ecrire(img.crop((0, 0, img.width, HAUTEURS[nom])), "sprites/antiquite/%s.png" % nom)
    for nom, f in OBJETS.items():
        img = f()
        ecrire(piece(img), "props/atelier/%s_0.png" % nom)
        ecrire(piece(img.transpose(Image.FLIP_LEFT_RIGHT)), "props/atelier/%s_1.png" % nom)
    # ces images emploient la famille PixelLab de l'Antiquité : on les y déclare (tests/test_assets.gd)
    # et les couleurs du bronze : les deux palettes de l'âge les listent
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ECRITS))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ECRITS), "images")


if __name__ == "__main__":
    main()
