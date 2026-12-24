#!/usr/bin/env python3
"""Petit atelier de volume : on modèle une forme en 3D (boules, cônes, boîtes, plans) et on la peint
en pixels fins, comme un dessin fait main (lumière en paliers, contour sombre, traits intérieurs).

Sert quand PixelLab n'est pas disponible : une bête, une coque ou un moulin gardent leur volume d'une
image à l'autre et d'une vue à l'autre (profil, face, dos, trois quarts). Seulement numpy et Pillow.

Repère : x vers l'avant, y vers la gauche de la bête, z vers le haut ; unité = 1 pixel d'art.
Utilisé par outils/betes_relief.py, outils/sol_relief.py, outils/moulins_relief.py, outils/barque_relief.py.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab"))
import palette_pl as pp

V = lambda *a: np.array(a, dtype=np.float32)


def rot(axe, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    m = {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axe]
    return np.array(m, dtype=np.float32)


# ------------------------------------------------------------------ bruit régulier (toujours le même)
def _h(i, j, k, g):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + g * 974711) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65535.0


def bruit(p, e=1.0, g=0):
    """Bruit lisse 0..1 au point p (N,3), e = taille d'une tache (nombre ou triplet)."""
    q = p / np.asarray(e, dtype=np.float32)
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                r = r + w * _h(i[:, 0] + a, i[:, 1] + b, i[:, 2] + c, g)
    return r


def hasard(i, j, g=0):
    return _h(np.asarray(i, dtype=np.int64), np.asarray(j, dtype=np.int64), 0, g)


# ------------------------------------------------------------------ formes (distance signée)
def cone(a, b, ra, rb=None):
    """Tige d'un point à l'autre, rayon ra puis rb."""
    a, b = V(*a), V(*b)
    rb = ra if rb is None else rb
    ba = b - a
    l2 = max(1e-6, float(ba @ ba))

    def d(p):
        pa = p - a
        h = np.clip(pa @ ba / l2, 0, 1)
        return np.sqrt(((pa - h[:, None] * ba) ** 2).sum(1)) - (ra + (rb - ra) * h)
    return d


def boule(c, r, m=None):
    """Ellipsoïde de rayons r, tourné par m."""
    c, r = V(*c), V(*(r if np.ndim(r) else (r, r, r)))

    def d(p):
        q = p - c
        if m is not None:
            q = q @ m
        k0 = np.sqrt(((q / r) ** 2).sum(1))
        k1 = np.sqrt(((q / (r * r)) ** 2).sum(1)) + 1e-6
        return np.where(k0 < 1e-3, -r.min(), k0 * (k0 - 1) / k1)
    return d


def boite(c, r, m=None, rond=0.0):
    c, r = V(*c), V(*r)

    def d(p):
        q = p - c
        if m is not None:
            q = q @ m
        q = np.abs(q) - r + rond
        return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - rond
    return d


def tube(a, b, r, trou=0.0):
    """Cylindre à bouts plats (creux si trou > 0)."""
    a, b = V(*a), V(*b)
    n = (b - a) / np.linalg.norm(b - a)
    m, l = (a + b) / 2, np.linalg.norm(b - a) / 2

    def d(p):
        q = p - m
        h = q @ n
        rad = np.sqrt(np.maximum(0, (q * q).sum(1) - h * h))
        e = np.maximum(rad - r, np.abs(h) - l)
        return np.maximum(e, trou - rad) if trou else e
    return d


def coupe(f, *plans):
    """La forme f, ôtée de ce qui dépasse des plans (point, normale vers l'extérieur)."""
    ps = [(V(*o), V(*n) / np.linalg.norm(n)) for o, n in plans]

    def d(p):
        e = f(p)
        for o, n in ps:
            e = np.maximum(e, (p - o) @ n)
        return e
    return d


def moins(f, g):
    return lambda p: np.maximum(f(p), -g(p))


def chaine(pts, r):
    """Suite de cônes le long de points ; r : liste de rayons."""
    return [cone(pts[i], pts[i + 1], r[i], r[i + 1]) for i in range(len(pts) - 1)]


# ------------------------------------------------------------------ rendu
class Scene:
    """formes : (distance, matière, fondu). Les formes d'un même fondu > 0 se soudent en douceur."""

    def __init__(self):
        self.f = []

    def plus(self, d, mat, k=0.0, groupe="corps"):
        for e in (d if isinstance(d, list) else [d]):
            self.f.append((e, mat, k, groupe))
        return self

    def distance(self, p, mats=False):
        groupes = {}
        n = len(p)
        mieux, qui = np.full(n, 1e9, np.float32), np.zeros(n, np.int16)
        for i, (d, _, k, g) in enumerate(self.f):
            e = d(p)
            if mats:
                m = e < mieux
                mieux = np.where(m, e, mieux)
                qui[m] = i
            if k <= 0:
                g = None
            if g not in groupes:
                groupes[g] = e
            elif g is None:
                groupes[g] = np.minimum(groupes[g], e)
            else:
                a = groupes[g]
                h = np.maximum(k - np.abs(a - e), 0) / k
                groupes[g] = np.minimum(a, e) - h * h * k / 4
        r = None
        for e in groupes.values():
            r = e if r is None else np.minimum(r, e)
        return (r, qui) if mats else r


def rendre(sc, taille, centre, yaw=0.0, pitch=20.0, ss=3, paliers=7, lumiere=(-0.45, -0.5, 0.95), portee=140,
           contour=True, traits=2.6, fond_noir=(26, 20, 28), pas=70, ombre=0.0, quantifier=True, facteur=0.92, recul=None, sauf=(), garde=None, contraste=1.0, echelle=1.0):
    """Image RGBA (taille en pixels d'art). centre : point du monde posé en (x, y) = centre[1] de l'image.
    yaw : 0 = profil tourné vers la droite, 90 = de face, -90 = de dos. lumiere : droite, vers nous, haut (vue écran).
    echelle : pixels d'art par unité du modèle ; le trait reste d'un pixel."""
    W, H = taille
    (cx, cy, cz), (ix, iy) = centre
    R = rot("z", -yaw)               # la bête tourne sur elle-même, la caméra reste au sud
    pr = np.radians(pitch)
    droite, haut = V(1, 0, 0), V(0, np.sin(pr), np.cos(pr))
    vers = V(0, np.cos(pr), -np.sin(pr))                 # direction du regard
    u = ((np.arange(W * ss) + 0.5) / ss - ix) / echelle
    v = (iy - (np.arange(H * ss) + 0.5) / ss) / echelle
    U, Vv = np.meshgrid(u, v)
    o = U.reshape(-1, 1) * droite + Vv.reshape(-1, 1) * haut - vers * portee
    M = R                                                  # monde -> vue : p_vue = R p ; donc p = R^T p_vue
    c0 = V(cx, cy, cz)
    o3 = (o @ M) + c0
    d3 = vers @ M
    n = len(o3)
    t = np.zeros(n, np.float32)
    vifs = np.arange(n)
    touche = np.zeros(n, bool)
    for _ in range(pas):
        e = sc.distance(o3[vifs] + t[vifs, None] * d3)
        fini = e < 0.04
        touche[vifs[fini]] = True
        t[vifs] += np.maximum(e, 0.03) * facteur
        vifs = vifs[~fini & (t[vifs] < 2 * portee)]
        if not len(vifs):
            break
    ids = np.nonzero(touche)[0]
    coul = np.zeros((n, 3), np.float32)
    alpha = np.zeros(n, np.float32)
    prof = np.full(n, 1e4, np.float32)
    tenu = np.zeros(n, np.float32)
    if len(ids):
        p = o3[ids] + t[ids, None] * d3
        _, qui = sc.distance(p, True)
        h = 0.12
        N = np.stack([sc.distance(p + V(*x)) - sc.distance(p - V(*x)) for x in ((h, 0, 0), (0, h, 0), (0, 0, h))], 1)
        N /= np.sqrt((N * N).sum(1, keepdims=True)) + 1e-6
        l = V(lumiere[0], lumiere[1], lumiere[2])
        l = (l / np.linalg.norm(l)) @ M
        lum = np.clip(N @ l, -1, 1)
        # creux : la forme voisine cache le ciel
        ao = np.clip(sc.distance(p + N * 3.0) / 3.0, 0, 1)
        lum = 0.5 + 0.5 * lum
        lum = lum * (0.55 + 0.45 * ao)
        if ombre:
            q = p + N * 0.8
            s = np.ones(len(p), np.float32)
            tt = np.full(len(p), 1.0, np.float32)
            for _ in range(28):
                e = sc.distance(q + tt[:, None] * l)
                s = np.minimum(s, np.clip(6 * e / tt, 0, 1))
                tt += np.clip(e, 0.4, 6)
            lum *= 1 - ombre * (1 - s)
        if recul:            # ce qui est derrière s'assombrit : (début, étendue, force)
            lum *= 1 - recul[2] * np.clip((t[ids] - t[ids].min() - recul[0]) / recul[1], 0, 1)
        c = np.zeros((len(p), 3), np.float32)
        for i in np.unique(qui):
            m = qui == i
            mat = sc.f[i][1]
            r = mat(p[m], N[m], lum[m]) if callable(mat) else (np.tile(V(*mat), (m.sum(), 1)), lum[m])
            c[m], lum[m] = r
        lum = 0.52 + (lum - 0.52) * contraste
        if paliers:
            lum = np.floor(np.clip(lum, 0, 0.999) * paliers + 0.5) / paliers
        coul[ids] = eclairer(c, lum)
        alpha[ids] = 1
        prof[ids] = t[ids]
        if garde is not None:       # seulement les pixels de cette partie (un calque à poser devant un personnage)
            tenu[ids] = garde(p)
    A = alpha.reshape(H, ss, W, ss).mean((1, 3))
    C = (coul * alpha[:, None]).reshape(H, ss, W, ss, 3).sum((1, 3)) / np.maximum(1, alpha.reshape(H, ss, W, ss).sum((1, 3)))[..., None]
    D = prof.reshape(H, ss, W, ss).min((1, 3))
    op = A >= 0.5
    D = np.where(op, D, 1e4)
    im = C
    def vois(a, vide):
        z = np.full((4,) + a.shape, vide, a.dtype)
        z[0, 1:], z[1, :-1], z[2, :, 1:], z[3, :, :-1] = a[:-1], a[1:], a[:, :-1], a[:, 1:]
        return z
    if traits:
        # un trait là où une forme passe devant une autre (saut de profondeur), pas sur une pente régulière
        dv = vois(D, 1e4)
        saut = D[None] - dv
        suite = np.where(dv[[1, 0, 3, 2]] < 9e3, dv[[1, 0, 3, 2]] - D[None], 0)
        creux = op & ((saut > traits) & (saut > 2.2 * np.maximum(suite, 0) + 0.8)).any(0)
        im = np.where(creux[..., None], im * 0.42 + np.array(fond_noir) * 0.12, im)
    if contour:
        bord = op & ~vois(op, False).all(0)
        im = np.where(bord[..., None], im * 0.16 + np.array(fond_noir) * 0.6, im)
    out = np.dstack([np.clip(im, 0, 255), op * 255.0]).astype(np.uint8)
    if garde is not None:
        out[..., 3] *= tenu.reshape(H, ss, W, ss).sum((1, 3)) * 2 >= np.maximum(1, alpha.reshape(H, ss, W, ss).sum((1, 3)))
    im = Image.fromarray(out, "RGBA")
    return couleurs(im, sauf) if quantifier else im


_PALETTES = {}


def couleurs(im, sauf=()):
    """Couleurs permises de l'âge, sans celles de sauf (une robe fauve ne doit pas virer au rose)."""
    sauf = tuple(sauf)
    if sauf not in _PALETTES:
        c = np.array([x for x in pp.couleurs_permises() if tuple(x) not in sauf])
        _PALETTES[sauf] = {"rgb": c, "lab": pp.lab(c)}
    ancien, pp._TABLE = pp._TABLE, _PALETTES[sauf]
    try:
        return pp.quantifier(im)
    finally:
        pp._TABLE = ancien


def eclairer(c, lum):
    """Couleur de base c (0-255) sous la lumière lum (0..1) : ombres vers le violet sombre, clairs chauds."""
    l = lum[:, None]
    k = 0.20 + 1.18 * l
    teinte = np.where(l < 0.55, (0.55 - l) / 0.55, 0)
    froid = V(0.86, 0.80, 1.04)
    chaud = V(1.06, 1.02, 0.92)
    r = c * k * (1 + teinte * (froid - 1))
    haut = np.clip((l - 0.7) / 0.3, 0, 1)
    r = r * (1 + haut * (chaud - 1)) + haut * 10
    return np.clip(r, 0, 255)


def pelage(base, clair=None, sombre=None, tache=(5, 2, 2), force=0.22, poil=0.12, ventre=None, g=0):
    """Matière de poil : base, dos assombri ou éclairci, ventre clair, mèches."""
    base = V(*base)

    def m(p, N, lum):
        c = np.tile(base, (len(p), 1))
        if clair is not None:
            a = np.clip((bruit(p, tache, g) - 0.55) * 4, 0, 1)[:, None]
            c = c + (V(*clair) - c) * a * force * 2
        if sombre is not None:
            a = np.clip((0.42 - bruit(p, tache, g + 5)) * 4, 0, 1)[:, None]
            c = c + (V(*sombre) - c) * a * force * 2
        if ventre is not None:
            a = (np.clip(-N[:, 2] * 1.6 - 0.25, 0, 1) * np.clip(1.6 - 2 * np.abs(N[:, 0]), 0, 1))[:, None]
            c = c + (V(*ventre) - c) * a
        return c, lum + (bruit(p, (2.4, 0.9, 1.0), g + 9) - 0.5) * 2 * poil
    return m


def genou(a, c, la, lb, sens):
    """Articulation entre a et c (segments la, lb), pliée vers x*sens (dans le plan x-z)."""
    a, c = V(*a), V(*c)
    d = c - a
    n = min(float(np.linalg.norm(d)), (la + lb) * 0.999)
    k = (la * la - lb * lb + n * n) / (2 * n)
    h = np.sqrt(max(0.0, la * la - k * k))
    u = d / np.linalg.norm(d)
    perp = V(-u[2], 0, u[0]) / max(1e-6, float(np.hypot(u[0], u[2])))
    if perp[0] * sens < 0:
        perp = -perp
    return a + u * k + perp * h


def fond_vert(ims, k=4, larg=1500):
    """Planche de contrôle sur fond d'herbe."""
    x = y = h = 0
    o = Image.new("RGB", (larg, 4000), (143, 155, 91))
    for i in ims:
        i = i.resize((i.width * k, i.height * k), 0)
        if x + i.width > larg:
            x, y, h = 0, y + h, 0
        o.paste(i, (x, y), i)
        x, h = x + i.width, max(h, i.height)
    return o.crop((0, 0, larg, y + h))
