"""Trains d'après la vapeur, wagons de toute sorte, camions, bus, et leurs lieux (docs/transports.md).
Les formes sont celles de outils/assets_vehicules.py, le dessin de la version à plat : chaque pièce y est décrite en volume,
ici elle devient une vraie surface. Un véhicule ne se décrit donc qu'une fois. Les roues sont à part : leur place s'écrit
dans data/vue3d.json « trains » (python transports.py roues). python transports.py dossier [noms]"""
import json
import os
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.dirname(ICI))                  # outils/, après les modèles 3D
import engins as E
from engins import *
from cites import brique, fen, por
from nature import _u
import assets_train as AT
import assets_vehicules as AV

M = AT.M


def _gammes():
    """Une couleur du dessin à plat -> (matière, couleur, lustre)."""
    t = [(AV.FONTE, "tole", FONTE, .3), (AV.FER, "metal", "7d878c", .55), (AV.VERRE, "vitre", "2a2d30", .7), (AV.LAITON, "metal", LAIT, .7), (AV.TOIT, "tole", "4d5357", .3),
         (AV.ROUGE, "tole", ROUGEW, .3), (AV.BOIS, "planche", "8a6442", .1), (M.BOIS, "planche", "8a6442", .1), (M.BOIS_SOMBRE, "planche", "6a4a33", .1), (M.PONT, "planche", "b8936a", .1),
         (M.CORDE, "enduit", "c2a36c", .1), (AV.CREME, "metal", "e2d6b6", .4), (AV.PNEU, "enduit", "1b1b1d", .15), (AV.VERT_E, "metal", "2f5a3e", .5), (AV.BLEU_V, "metal", "2f5480", .5),
         (AV.ACIER, "metal", "a9b2b7", .6), (AV.BLANC, "metal", "e4e7e6", .5), (AV.JAUNE, "metal", "c39a35", .4), (AV.GRENAT, "metal", "7d2634", .5), (AV.CUIVRE, "metal", "a8694a", .6),
         (AV.MINERAI, "terre", "8a4b36", .1), (AV.ROUILLE, "metal", "94483a", .3), (AV.PIERRE, "terre", "98948a", .1), (AV.ARGILE, "terre", "a87850", .1), (AV.TOILE_V, "toile", "46563a", .08),
         (AV.SOMBRE, "metal", "202226", .5), (AT.HOUILLE, "terre", "191a1c", .3)]
    return {id(g): (m, c, l) for g, m, c, l in t}


GAMMES = _gammes()


class Modele:
    """Le « Volume » du dessin à plat, qui construit de vraies surfaces."""
    def __init__(s, b):
        s.b, s.roues = b, []

    def _mat(s, g, decal=0.):
        m, c, l = GAMMES.get(id(g), ("lumiere", "ffe9bc", .6))
        return m, np.clip(rgb(c) * (1 + .13 * float(np.clip(decal, -1.5, 1.5))), 0, 1), l

    def boite(s, x0, x1, y0, y1, z0, z1, g, decal=0., objet=0, dessus=None):
        m, c, l = s._mat(g, decal)
        if s.b.L == 2 and sorted([x1 - x0, y1 - y0, z1 - z0])[1] < 1.2:
            return
        tb(s.b, x0, x1, y0, y1, z0, z1, m, c, l)
        if dessus is not None:
            m, c, l = s._mat(dessus)
            s.b.poly([T(x0, y0, z1 + .06), T(x1, y0, z1 + .06), T(x1, y1, z1 + .06), T(x0, y1, z1 + .06)], m, c, l, u=(1, 0, 0))

    def barre(s, a, d, r, g, decal=0., objet=0, r2=None):
        if s.b.L == 2 and r < .6:
            return
        m, c, l = s._mat(g, decal)
        n = [20, 12, 7][s.b.L] if r > 1.6 else [10, 6, 5][s.b.L] if r > .5 else [6, 4, 3][s.b.L]
        tr(s.b, a, d, r, m, c, l, r2, n)

    def boule(s, x, y, z, r, g, decal=0., objet=0, h=1.):
        if s.b.L == 2 and r < 1.2:
            return
        m, c, l = s._mat(g, decal)
        s.b.boule(T(x, y, z), r * KT, m, c, l, aplati=h, n=[14, 9, 6][s.b.L] if r > 1. else [8, 6, 5][s.b.L])

    def surface(s, f, nu, nv, g, decal=None, objet=0, garde=None):
        """f(u, v) -> x, y, z ; les raies d'une persienne (decal) deviennent des lames de deux tons."""
        m, c, l = s._mat(g)
        L = s.b.L
        q = lambda u, v: np.stack([np.broadcast_to(np.asarray(k, float), u.shape) for k in f(u, v)], -1)
        t = np.linspace(0, 1, 9)
        U, W = np.meshgrid(t, t, indexing="ij")
        P = q(U, W)
        droit = [np.abs(np.diff(P, 2, axis=a)).max() < 1e-3 for a in (0, 1)]
        D = np.zeros_like(U) if decal is None else np.broadcast_to(decal(U * .97 + .013, W * .97 + .013), U.shape)
        raie = [np.abs(np.diff(D, axis=a)).max() > .25 for a in (0, 1)] if decal is not None and L < 2 else [False, False]
        if garde is not None and all(droit):                       # un trou rond : son contour exact
            k = [28, 14, 8][L]
            bords = []
            for a in np.arange(k) / k * 2 * np.pi:
                lo, hi = 0., .5
                for _ in range(14):
                    mi = (lo + hi) / 2
                    e = f(np.array(.5 + np.cos(a) * mi), np.array(.5 + np.sin(a) * mi))
                    lo, hi = (mi, hi) if np.all(garde(*e)) else (lo, mi)
                bords.append(T(*[float(np.asarray(e)) for e in f(np.array(.5 + np.cos(a) * lo), np.array(.5 + np.sin(a) * lo))]))
            s.b.poly(bords, m, c, l, deux=True)
            return
        n = [(1 if droit[a] and not raie[a] else min((nu, nv)[a] - 1, ([26, 14, 1] if raie[a] and droit[a] else [18, 9, 5])[L])) for a in (0, 1)]
        grand = np.ptp(P.reshape(-1, 3), axis=0).max()             # une petite pièce n'a pas besoin de tant de facettes
        n = [min(k, max(1 if k == 1 else 4, int(grand * 3))) for k in n]
        u, v = np.linspace(0, 1, n[0] + 1), np.linspace(0, 1, n[1] + 1)
        U, W = np.meshgrid(u, v, indexing="ij")
        P = np.stack([T(*e) for e in q(U, W).reshape(-1, 3)]).reshape(n[0] + 1, n[1] + 1, 3)
        h = 1e-3
        A = lambda e: e[..., [1, 2, 0]]
        N = np.cross(A(q(np.minimum(U + h, 1), W) - q(np.maximum(U - h, 0), W)), A(q(U, np.minimum(W + h, 1)) - q(U, np.maximum(W - h, 0))))
        N = _u(N + 1e-15)
        V, NN, C, UV, F = [], [], [], [], []
        for i in range(n[0]):
            for j in range(n[1]):
                mi = (np.array((u[i] + u[i + 1]) / 2), np.array((v[j] + v[j + 1]) / 2))
                if garde is not None and not np.all(garde(*f(*mi))):
                    continue
                d = 0. if decal is None else float(np.broadcast_to(decal(*mi), ()))
                e = len(V)
                for a, k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    V.append(P[a, k])
                    NN.append(N[a, k])
                    C.append(np.clip(c * (1 + .16 * np.clip(d, -2, 2)), 0, 1))
                    UV.append((P[a, k][2], P[a, k][1]) if abs(N[a, k][1]) < .8 else (P[a, k][2], P[a, k][0]))
                F += [(e, e + 1, e + 2), (e, e + 2, e + 3)]
        if V:
            V, NN, F = np.array(V), np.array(NN), np.array(F)
            s.b.brut(V, NN, F, m, np.array(C), UV, l)
            s.b.brut(V, -NN, F[:, ::-1], m, np.array(C), UV, l)

    def roue(s, modele, x, r):
        if [modele, x, r] not in s.roues:
            s.roues.append([modele, x, r])


# ------------------------------------------------------------------ les pièces, refaites pour de vraies surfaces
def coque(v, a, d, zb, demi, haut, bandes, rond=.3, galbe=.42, decal=None):
    """Une caisse galbée, coupée net à chaque bande de couleur."""
    b = v.b
    D = demi if callable(demi) else (lambda x, k=demi: k + 0 * x)
    H = haut if callable(haut) else (lambda x, k=haut: k + 0 * x)
    X = np.linspace(a, d, 61)
    plat = max(np.ptp(D(X)), np.ptp(H(X))) < 1e-6
    if not plat:                                            # des sections serrées là où la forme tourne
        L_ = np.r_[0, np.cumsum(np.hypot(np.diff(X) * .35, 2.5 * np.hypot(np.diff(D(X)), np.diff(H(X)))))]
        X = np.interp(np.linspace(0, L_[-1], [22, 11, 6][b.L] + 1), L_, X)
    else:
        X = np.array([a, d], float)
    dm, ht = np.asarray(D(X), float), np.maximum(np.asarray(H(X), float), zb + .05)
    e = 1e-3
    dd, dh = (np.asarray(D(X + e), float) - D(X - e)) / (2 * e), (np.asarray(H(X + e), float) - H(X - e)) / (2 * e)
    bouts = {0: [], len(X) - 1: []}
    for z0, z1, g in bandes:
        m, c, l = v._mat(g)
        k = [9, 5, 3][b.L] if z1 > ht.max() - .01 else [3, 2, 1][b.L]
        q0 = np.clip((max(z0, zb) - zb) / (ht - zb), 0, 1)
        q1 = np.clip((min(z1, 1e3) - zb) / (ht - zb), 0, 1)
        t0, t1 = np.arcsin(q0 ** (1 / galbe)), np.arcsin(q1 ** (1 / galbe))
        # des pas égaux le long du profil
        w = np.linspace(0, 1, 400)[:, None]
        tt = t0 + (t1 - t0) * (w ** 3 / (w ** 3 + (1 - w) ** 3))
        yy, zz = dm * np.clip(np.cos(tt), 0, 1) ** rond, (ht - zb) * np.sin(tt) ** galbe
        s_ = np.r_[np.zeros((1, len(X))), np.cumsum(np.hypot(np.diff(yy, axis=0), np.diff(zz, axis=0)), 0)]
        G = np.zeros((k + 1, len(X)))
        for i in range(len(X)):
            G[:, i] = np.interp(np.linspace(0, s_[-1, i], k + 1), s_[:, i], tt[:, i]) if s_[-1, i] > 1e-6 else t0[i]
        cs, sn = np.clip(np.cos(G), 0, 1), np.sin(G)
        y, z = dm * cs ** rond, zb + (ht - zb) * sn ** galbe
        ny, nz = (2 / rond) * cs ** (2 - rond) / dm, (2 / galbe) * np.maximum(sn, 1e-9) ** (2 - galbe) / (ht - zb)
        nx = -(2 / rond) * cs ** 2 * dd / dm - (2 / galbe) * sn ** 2 * dh / (ht - zb)
        for sg in (-1, 1):
            P = np.stack([sg * y * KT, z * KT + E.HR, np.broadcast_to(X, y.shape) * KT], -1)
            N = _u(np.stack([sg * ny, nz, nx], -1) + 1e-12)
            i, j = np.meshgrid(np.arange(k), np.arange(len(X) - 1), indexing="ij")
            o = (i * len(X) + j).ravel()
            F = np.r_[np.c_[o, o + 1, o + len(X) + 1], np.c_[o, o + len(X) + 1, o + len(X)]]
            if sg > 0:
                F = F[:, ::-1]
            haut_ = np.abs(N[..., 1]) > .8
            uv = np.stack([P[..., 2], np.where(haut_, P[..., 0], P[..., 1])], -1).reshape(-1, 2)
            b.brut(P.reshape(-1, 3), N.reshape(-1, 3), F, m, c, uv, l)
        for i in bouts:
            p = [T(X[i], y[r, i], z[r, i]) for r in range(k + 1)] + [T(X[i], -y[r, i], z[r, i]) for r in range(k, -1, -1)]
            if z[-1, i] - z[0, i] > .05:
                b.poly(p[::-1] if i == 0 else p, m, c, l)
    b.poly([T(a, -dm[0], zb), T(a, dm[0], zb), T(d, dm[-1], zb), T(d, -dm[-1], zb)], "enduit", "1c1d1f")


def vitre(v, x0, x1, y, z0, z1, g=None):
    b, s = v.b, 1 if y > 0 else -1
    m, c, l = v._mat(AV.VERRE if g is None else g)
    w = .07
    b.poly([T(x0, y + s * w, z0), T(x1, y + s * w, z0), T(x1, y + s * w, z1), T(x0, y + s * w, z1)][::-s], "verre" if m == "vitre" else m, "33464e" if m == "vitre" else c, .9)
    if b.L == 0:                                            # le joint tout autour, et le montant
        e = .17
        for a, d, p, q in ((x0 - e, x1 + e, z0 - e, z0 + e), (x0 - e, x1 + e, z1 - e, z1 + e), (x0 - e, x0 + e, z0, z1), (x1 - e, x1 + e, z0, z1)):
            tb(b, a, d, y - .12, y + .12 + .1 * s, p, q, "metal", "24272a", .5)


def face(v, x, y0, y1, z0, z1, g=None, recul=0.):
    b, s = v.b, 1 if x > 0 else -1
    m, c, l = v._mat(AV.VERRE if g is None else g)
    P = lambda y, t: T(x - recul * t + s * .05, y, z0 + (z1 - z0) * t)
    b.poly([P(y0, 0), P(y1, 0), P(y1, 1), P(y0, 1)][::-s] if False else ([P(y0, 0), P(y1, 0), P(y1, 1), P(y0, 1)] if s > 0 else [P(y1, 0), P(y0, 0), P(y0, 1), P(y1, 1)]), "verre" if m == "vitre" else m, "33464e" if m == "vitre" else c, .9 if m == "vitre" else l)
    if b.L == 0 and m == "vitre":
        for a, d in (((y0, 0), (y1, 0)), ((y1, 0), (y1, 1)), ((y1, 1), (y0, 1)), ((y0, 1), (y0, 0))):
            b.barre(P(*a), P(*d), .032, .03, "metal", "24272a", cote=(0, 0, 1), g=.5)
        m_ = (y0 + y1) / 2
        b.barre(P(m_ - .2, .02) + (0, 0, .015 * s), P(m_ + (y1 - y0) * .3, .62) + (0, 0, .02 * s), .016, .012, "metal", "18191b", cote=(0, 0, 1))      # l'essuie-glace


def phare(v, x, y, z, r=1.):
    s = 1 if x > 0 else -1
    tr(v.b, (x - s * r * .9, y, z), (x + s * .15, y, z), r * .8, "metal", "a9b2b7", .7, r2=r * 1.16)
    tr(v.b, (x + s * .15, y, z), (x + s * .5, y, z), r * .96, "lumiere", "ffe9bc", .7, r2=r * .6)


def bogie(v, x, tour, r=3.6, g=None):
    b = v.b
    for d in (-4.6, 4.6):
        v.roue("roue_wagon", x + d, r)
    for c in (-1, 1):
        tb(b, x - 7.2, x + 7.2, c * 7. - .5, c * 7. + .5, 4.0, 5.6, "tole", FONTE, .3)
        if b.L < 2:
            for d in (-4.6, 4.6):                            # les boîtes d'essieu et leurs ressorts
                tb(b, x + d - 1.1, x + d + 1.1, c * 7.3 - .6, c * 7.3 + .6, 2.6, 4.8, "tole", "34383b", .4)
            for d in (-1.1, 1.1):
                tr(b, (x + d, c * 7., 2.4), (x + d, c * 7., 4.4), .75, "metal", FERC, .5, n=8)
            tb(b, x - 2.2, x + 2.2, c * 7. - .7, c * 7. + .7, 2.0, 2.6, "tole", FONTE, .3)
    tb(b, x - 1.6, x + 1.6, -7, 7, 3.6, 6.2, "tole", FONTE, .2)


def essieux(v, xs, tour):
    for x in xs:
        v.roue("train_roue", x, 4.2)
        for c in (-1, 1) if v.b.L < 2 else ():
            tb(v.b, x - 1.3, x + 1.3, c * 7. - .5, c * 7. + .5, 3.2, 5.4, "tole", "34383b", .4)
            for i in range(3):
                tb(v.b, x - 3.4 + i * .9, x + 3.4 - i * .9, c * 7. - .3, c * 7. + .3, 5.4 + i * .36, 5.72 + i * .36, "metal", "3c4145", .4)


def roue_(v, x, cote, r, tour, g=None, rayons=8):
    v.roue("roue_motrice" if r > 4.8 else "train_roue", x, r)


def tas(v, a, d, large, z, haut, g=None, graine=3):
    b = v.b
    m, c, l = v._mat(AT.HOUILLE if g is None else g)
    r = np.random.default_rng(graine)
    n = [9, 5, 3][b.L]
    X, W = np.linspace(a, d, n * 2 + 1), np.linspace(-large, large, n + 1)
    h = lambda x, y: z + haut * max(0, 1 - abs((x - (a + d) / 2) / ((d - a) / 2)) ** 2.6) * max(0, 1 - (y / large) ** 2) ** .8
    for x0, x1 in zip(X[:-1], X[1:]):
        for y0, y1 in zip(W[:-1], W[1:]):
            b.poly([T(x0, y0, h(x0, y0)), T(x1, y0, h(x1, y0)), T(x1, y1, h(x1, y1)), T(x0, y1, h(x0, y1))], "terre", c * .8, l)
    for i in range([70, 20, 5][b.L]):
        x, y = r.uniform(a + 2.4, d - 2.4), r.uniform(-large * .74, large * .74)
        t = r.uniform(.11, .24) * [1, 1.4, 2.2][b.L]
        q = pierre(T(x, y, h(x, y) + .2), (t, t * .8, t), 1, i + graine, tuple(''.join('%02x' % int(255 * x) for x in np.clip(c * k, 0, 1)) for k in (.62, 1.25)))
        q["g"][:] = l
        b.a.append(q)


def toit(v, long, large, z, h=2.6):
    toit_train(v.b, -long, long, large, z, h, "4d5357")


def chassis(v, a, d, large=9., g=None, z=5.):
    chassis_train(v.b, a, d, large, z)


def berline(tour, charge=True):
    v = AT.Volume()
    for x in (-8, 8):
        v.roue("train_roue", x, 4.2)
    wagon_houille(v.b, False)
    return v


def caisse_longue(v, a, d, demi, z0, z1, g, cotes=None):
    """Un conteneur : sa tôle est vraiment pliée."""
    b = v.b
    m, c, l = v._mat(g)
    tb(b, a + .3, d - .3, -demi + .3, demi - .3, z0 + .2, z1 - .25, "metal", c * .8, l)
    if b.L < 2:
        pas = 1.9 * (1 if b.L == 0 else 2)
        def plis(p0, dr, lo, n):                             # une face pliée : creux, pente, bosse, pente
            k = max(2, int(round(lo / pas)))
            for i in range(k):
                e = [(i + f) * lo / k for f in (0, .3, .5, .8, 1)]
                r = [0, 0, .42, .42, 0]
                for j in range(4):
                    A_, B_ = p0 + dr * e[j] + n * r[j], p0 + dr * e[j + 1] + n * r[j + 1]
                    yield A_, B_
        Z = np.array([0, 0, 1.])
        V_ = lambda *k: np.array(k, float)
        for n, p0, dr, lo in ((V_(0, 1, 0), V_(d - .5, demi - .36, 0), V_(-1, 0, 0), d - a - 1), (V_(0, -1, 0), V_(a + .5, -demi + .36, 0), V_(1, 0, 0), d - a - 1), (V_(1, 0, 0), V_(d - .36, -demi + .5, 0), V_(0, 1, 0), 2 * demi - 1)):
            for p, q in plis(p0, dr, lo, n):
                b.poly([T(*(p + Z * (z0 + .6))), T(*(q + Z * (z0 + .6))), T(*(q + Z * (z1 - .4))), T(*(p + Z * (z1 - .4)))], "metal", c, l)
        for p, q in plis(V_(a + .5, 0, z1 - .3), V_(1, 0, 0), d - a - 1, V_(0, 0, .6)):
            b.poly([T(p[0], -demi + .4, p[2]), T(q[0], -demi + .4, q[2]), T(q[0], demi - .4, q[2]), T(p[0], demi - .4, p[2])], "metal", c * 1.06, l)
    for s in (a, d):
        for k in (-1, 1):
            tb(b, s - .45, s + .45, k * demi - .45, k * demi + .45, z0, z1 + .3, "metal", c * .84, l)
        for z in (z0 + .4, z1):
            tb(b, s - .45, s + .45, -demi, demi, z - .4, z + .3, "metal", c * .84, l)
    for k in (-1, 1):
        for z in (z0 + .4, z1):
            tb(b, a, d, k * demi - .4, k * demi + .4, z - .4, z + .3, "metal", c * .84, l)
    if b.L == 0:
        for y in (-3.4, -1.2, 1.2, 3.4):
            tr(b, (a - .5, y, z0 + .6), (a - .5, y, z1 - .6), .22, "metal", "a9b2b7", .6, n=6)
            tb(b, a - .9, a - .5, y - .2, y + 1.2, z0 + 5.2, z0 + 5.7, "metal", "a9b2b7", .6)


def pneu(v, x, cote, tour, r=3.5, y=5.2, double=False):
    v.roue("roue_camion_jumelee" if double else "roue_camion", x, r)


def betes(v, xs, z):
    """Des vaches qu'on voit entre les planches."""
    b = v.b
    for i, x in enumerate(xs):
        c = ("6a4630", "d8d2c4", "4a3226", "b98a5c")[i % 4]
        y = (-2.6, 2.4, -2.2, 2.8)[i % 4]
        L_ = [16, 9, 6][b.L]
        tr(b, (x - 3.6, y, z + 6.4), (x + 3.4, y, z + 6.8), 2.3, "enduit", c, .15, r2=2.4, n=L_)
        for e in (-3.6, 3.4):
            b.boule(T(x + e, y, z + 6.6), 2.35 * KT, "enduit", c, .15, n=L_)
        tr(b, (x + 3.8, y, z + 7.4), (x + 6.0, y, z + 9.4), 1.5, "enduit", c, .15, r2=1.15, n=L_)
        tr(b, (x + 5.4, y, z + 9.6), (x + 8.4, y, z + 8.4), 1.3, "enduit", c, .15, r2=.8, n=L_)
        if b.L < 2:
            tr(b, (x + 8.2, y, z + 8.5), (x + 8.8, y, z + 8.2), .85, "enduit", "c9a08c", .2, n=8)
            for s in (-1, 1):
                b.barre(T(x + 5.6, y + s * .8, z + 10.3), T(x + 5.9, y + s * 1.9, z + 11.6), .04, .04, "enduit", "e0d8c0")
                b.barre(T(x + 5.2, y + s * 1.1, z + 9.8), T(x + 5.0, y + s * 2.3, z + 9.5), .09, .03, "enduit", c)
        for dx in (-3.2, 3.0):
            for dy in (-1.2, 1.2):
                tr(b, (x + dx, y + dy, z), (x + dx, y + dy, z + 5.4), .55, "enduit", rgb(c) * .85, .1, r2=.75, n=6)


def _brancher(b):
    """Les modules du dessin à plat construisent maintenant dans b."""
    AT.Volume = lambda: Modele(b)
    AT.roue, AT.chassis, AT.tas, AT.toit, AT.wagon_houille = roue_, chassis, tas, toit, berline
    for f in (coque, vitre, face, phare, bogie, essieux, caisse_longue, pneu, betes):
        setattr(AV, f.__name__, f)


def vehicule(b, n):
    _brancher(b)
    E.HR = 0. if n in AV.SUR_ROUTE else .10
    v = AV.VEHICULES[n][0](0)
    return v


# ------------------------------------------------------------------ les roues
def roue_wagon(b, r=3.6):
    """Une paire de roues pleines de bogie."""
    R, k = r * KT, [26, 14, 8][b.L]
    for s in (-1, 1):
        x = s * 5.2 * KT
        b.rond((x - .055, 0, 0), R, R, .11, "metal", "8b9499", k, .7, bas=True, c_haut="34383b", axe=(1, 0, 0))
        b.rond((x - s * .055 - .015, 0, 0), R * 1.10, R * 1.10, .03, "metal", "6d767c", k, .6, bas=True, axe=(1, 0, 0))
        b.rond((x + s * .05 - .02, 0, 0), R * .42, R * .42, .05, "metal", "4a5054", 12, .5, bas=True, axe=(1, 0, 0))
        if b.L == 0:
            for i in range(5):                              # les trous de la toile : on voit qu'elle tourne
                a = i / 5 * 2 * np.pi
                b.rond((x + s * .058 - .004, np.sin(a) * R * .66, np.cos(a) * R * .66), R * .11, R * .11, .008, "enduit", "141516", 8, bas=True, axe=(1, 0, 0))
    b.rond((-5.2 * KT, 0, 0), .06, .06, 10.4 * KT, "metal", FONTE, 8, .4, axe=(1, 0, 0))


def roue_camion(b, double=False, r=3.5):
    """Deux pneus, leurs jantes et leurs écrous, sur l'essieu."""
    R, l, k = r * KT, (2.7 if double else 1.8) * KT, [28, 16, 9][b.L]
    for s in (-1, 1):
        d = 5.4 * KT
        for e in ((0., 1.25 * KT), (1.45 * KT, 1.25 * KT)) if double and b.L < 2 else ((0., l),):
            x0 = d - e[0] - e[1]
            b.rond((s * x0, 0, 0), R, R, e[1], "enduit", "1d1d1f", k, .18, axe=(s, 0, 0), bas=True, galbe=[(0, R * .60), (.04, R * .90), (.16, R * .985), (.3, R), (.7, R), (.84, R * .985), (.96, R * .90), (1, R * .60)])
            if b.L == 0:
                for i in range(k):                          # les sculptures
                    a = i / k * 2 * np.pi
                    p, q = np.array([0, np.sin(a), np.cos(a)]), np.array([0, np.cos(a), -np.sin(a)])
                    b.bloc((s * (x0 + e[1] * (.3 if i % 2 else .7)), *(p[1:] * R)), (e[1] * .34, .022, .045), "enduit", "161618", repere=np.stack([np.array([1., 0, 0]), p, q]))
        b.rond((s * (d - .03), 0, 0), R * .60, R * .52, .025, "metal", "a9b2b7", k, .6, axe=(s, 0, 0), haut=False)
        b.rond((s * (d - .05), 0, 0), R * .55, R * .55, .02, "metal", "8b9499", k, .5, axe=(s, 0, 0))
        b.rond((s * (d - .04), 0, 0), R * .2, R * .15, .05, "metal", "5a6166", 12, .5, axe=(s, 0, 0))
        for i in range(6 if b.L < 2 else 0):
            a = i / 6 * 2 * np.pi
            b.rond((s * (d - .03), np.sin(a) * R * .36, np.cos(a) * R * .36), .016, .016, .016, "metal", "3c4145", 6, .6, axe=(s, 0, 0))
    b.rond((-5. * KT, 0, 0), .05, .05, 10. * KT, "metal", FONTE, 8, .4, axe=(1, 0, 0))


# ------------------------------------------------------------------ les lieux
def sac_(b, p, c="cdb88c"):
    sac(b, p, .24, c)


def quai_marchandises(b, l=6.2, p=2.6, h=.62):
    b.bloc((0, h / 2 - .1, -p / 2), (l, h + .2, p), "moellon", "a29a8a", sans=(2, 3))
    b.poly([(-l / 2, h, 0), (l / 2, h, 0), (l / 2, h, -p), (-l / 2, h, -p)], "pave", "9a9385")
    b.bloc((0, h - .05, -.06), (l + .1, .14, .26), "taille", "bdb4a2")                                    # le bord, usé
    for s in (-1, 1):
        b.bloc((s * (l / 2 - .06), h - .05, -p / 2), (.26, .14, p), "taille", "bdb4a2")
    b.marches(-l / 2 + .7, 0, .9, 3, h / 3 - .01, .24)
    # l'abri de bois et sa tôle, ce qui craint la pluie au sec
    x0, x1, z0, z1 = -l / 2 + .25, .35, -p + .15, -p + 1.65
    for x in (x0, (x0 + x1) / 2, x1):
        b.barre((x, h, z1), (x, h + 2.35, z1), .13, .13, "planche", "5f4330")
        b.barre((x, h + 1.8, z1), (x, h + 2.3, z1 + .45), .08, .08, "planche", "5f4330")
        b.barre((x, h, z0), (x, h + 2.9, z0), .13, .13, "planche", "5f4330")
    b.bloc(((x0 + x1) / 2, h + 1.35, z0 - .03), (x1 - x0, 2.7, .06), "clin", "7a5638")
    b.bloc((x0 - .03, h + 1.2, (z0 + z1) / 2), (.06, 2.4, z1 - z0), "clin", "6e4f36")
    b.pan((x0 - .3, h + 2.3, z1 + .55), (x1 + .3, h + 2.3, z1 + .55), (x1 + .3, h + 3.0, z0 - .25), (x0 - .3, h + 3.0, z0 - .25), "tole", "77838a", .05)
    for x, y, t, c in ((x0 + .45, 0, .6, "a37a48"), (x0 + 1.15, 0, .6, "8f6a40"), (x0 + .8, .51, .52, "b08a58")):
        b.caisse((x, h + y, z0 + .42), t, c, 6 * x)
    for x, z in ((.0, z0 + .45), (-.52, z0 + .5), (-.25, z0 + 1.0)):
        b.tonneau((x, h, z), .24, .62)
    # la grue à bras : un fût de fers croisés, sa flèche, sa chaîne et le ballot
    gx, gz, gc = 1.35, -p + .85, "b08a30"
    b.bloc((gx, h + .12, gz), (.8, .24, .8), "beton", "a8a59c")
    k = 7 if b.L == 0 else 4
    for i in range(k):
        y0, y1 = h + .24 + 3.1 * i / k, h + .24 + 3.1 * (i + 1) / k
        r0, r1 = .24 - .14 * i / k, .24 - .14 * (i + 1) / k
        for a in range(4):
            q = lambda a_, r: np.array([np.cos(a_ * np.pi / 2 + .78) * r * 1.4, 0, np.sin(a_ * np.pi / 2 + .78) * r * 1.4])
            o = np.array([gx, 0, gz])
            b.barre(o + q(a, r0) + Y * y0, o + q(a, r1) + Y * y1, .055, .055, "metal", gc, g=.4)
            if b.L < 2:
                b.barre(o + q(a + i % 2, r0) + Y * y0, o + q(a + 1 - i % 2, r1) + Y * y1, .03, .03, "metal", gc, g=.4)
    pied, bout = np.array([gx, h + 3.3, gz]), np.array([gx + 1.55, h + 3.75, gz + 1.0])
    for s in (-1, 1):
        d = np.array([-.54, 0, .84]) * .09 * s
        b.barre(pied + d - Y * .25, bout + d * .5, .06, .06, "metal", gc, g=.4)
        b.barre(pied + d + Y * .15, bout + d * .5 + Y * .05, .05, .05, "metal", gc, g=.4)
    b.barre(pied - Y * .3, pied + Y * .65, .08, .08, "metal", gc, g=.4)
    b.barre(pied + Y * .62, bout + Y * .05, .022, .022, "metal", FERC, g=.5)
    b.rond(bout - (.02, 0, .03), .12, .12, .05, "metal", FONTE, 14, .5, bas=True, axe=(-.54, 0, .84))
    b.barre(bout - Y * .08, bout - Y * 1.75, .025, .025, "metal", "4a5054", g=.5)
    c = bout - Y * 2.25
    b.bloc(c, (.62, .46, .52), "planche", "a87c4c", (0, 12, 0))
    for s in (-1, 1):
        for e in (-1, 1):
            b.barre(c + (s * .28, .24, e * .22), bout - Y * 1.72, .018, .018, "metal", "4a5054", g=.5)
    b.bloc((gx - .42, h + .55, gz + .1), (.34, .4, .4), "metal", "3f6a68", g=.4)                              # le treuil et sa manivelle
    b.rond((gx - .65, h + .6, gz + .1), .22, .22, .04, "metal", FONTE, 16, .4, bas=True, axe=(1, 0, 0))
    b.barre((gx - .68, h + .6, gz + .1), (gx - .68, h + .85, gz + .22), .03, .03, "metal", FERC)
    # devant : des grumes, des sacs, une lanterne
    for x, y in ((-.75, 0), (-.42, 0), (-.58, .27)):
        b.rond((x * 1. - .55, h + .15 + y, -.72), .15, .14, 0.001, "planche", "6e4f36", 8)
        b.rond((-2.0, h + .16 + y, -.42 + (x + .58) * .95), .155, .145, 1.9, "planche", "6a4a33", [14, 8, 6][b.L], bas=True, c_haut="c9a673", axe=(1, 0, .02))
    for x, z, y in ((2.35, -.55, 0), (2.75, -.6, 0), (2.55, -.95, 0), (2.56, -.68, .33)):
        sac_(b, (x, h + y, z), ["cdb88c", "bfa878"][int(x * 10) % 2])
    b.reverbere((l / 2 - .25, h, -p + .3), 2.3)


def gare_routiere(b, l=7.0, p=2.6, H=3.0):
    """Années 1930 : un corps blanc à bandeaux, sa tour d'horloge, une longue marquise sur trois quais."""
    BL, VT = "ddd6c4", "3f6f63"
    b.dalle(l + .4, p + 3.1, z=2.7, h=.14, mat="beton", c="a5a298", bord="8f8c82")
    v = dict(cadre="59645f", appui="c9c2b0")
    av = [fen(.75, .75, 1.0, 1.5, **v), fen(1.95, .75, 1.0, 1.5, **v), por(l / 2 - .5, .95, 2.15, c=VT, mat="vitre", fer=False), por(l / 2 + .5, .95, 2.15, c=VT, mat="vitre", fer=False), fen(l - 1.95, .75, 1.0, 1.5, **v), fen(l - .75, .75, 1.0, 1.5, **v)]
    cote = [fen(p * .3, .8, .8, 1.3, **v), fen(p * .7, .8, .8, 1.3, **v)]
    b.boite(l, p, H, "enduit", BL, av, [fen((i + .5) / 5 * l, .9, .8, 1.2, **v) for i in range(5)], cote, cote, y0=.14)
    b.bloc((0, .36, -p / 2), (l + .06, .46, p + .06), "brique", "8c4a38", sans=(2,)) if False else None
    for s, t in ((1, l), (-1, l)):
        pass
    for y, h_, c, e in ((H + .1, .16, "efe9da", .30), (H - .28, .07, VT, .05), (H - .44, .07, VT, .05)):
        b.bloc((0, y + .1, -p / 2), (l + e, h_, p + e), "enduit", c)
    b.poly([(-l / 2, H + .30, 0), (l / 2, H + .30, 0), (l / 2, H + .30, -p), (-l / 2, H + .30, -p)], "terre", "8a867c")
    # la tour de l'horloge
    w, tz, T_ = 1.5, -.75, H + 2.7
    b.bloc((0, (H + T_) / 2, tz), (w, T_ - H + .3, w), "enduit", BL)
    for s in (-1, 1):
        for q in (-.52, 0, .52):
            b.bloc((q, H + .95, tz + s * (w / 2 + .03)), (.16, 1.3, .07), "enduit", "efe9da")
            b.bloc((s * (w / 2 + .03), H + .95, tz + q), (.07, 1.3, .16), "enduit", "efe9da")
    for y, e in ((T_ + .18, .22), (T_ + .32, .02), (T_ + .44, -.3)):
        b.bloc((0, y, tz), (w + e, .14, w + e), "enduit", "efe9da")
    for d in ((0, 0, 1), (1, 0, 0), (-1, 0, 0), (0, 0, -1)):
        d = np.array(d, float)
        b.horloge(np.array([0, T_ - .55, tz]) + d * (w / 2 + .01), .44, d)
    b.rond((0, T_ + .5, tz), .03, .012, 1.1, "metal", FERC, 6, .6)
    # la marquise, ses poteaux, un disque de couleur par quai
    y, z1 = 2.55, 2.45
    b.bloc((0, y, z1 / 2 + .02), (l + .3, .2, z1), "enduit", "efe9da")
    b.bloc((0, y, z1 + .04), (l + .34, .09, .05), "lumiere", "e8836a", g=.4)
    for i in range(5):
        x = -l / 2 + .2 + i * (l - .4) / 4
        b.rond((x, .14, z1 - .35), .075, .06, y - .2, "metal", VT, [12, 8, 6][b.L], .5)
        b.rond((x, .14, z1 - .35), .13, .09, .16, "metal", VT, [12, 8, 6][b.L], .5)
    for i, c in enumerate((VT, "a5432f", "c39a35", "2f5480")):
        x = -l / 2 + 1.05 + i * (l - 2.1) / 3
        b.barre((x, y - .1, z1 - .1), (x, y - .2, z1 - .1), .03, .03, "metal", FONTE)
        for s in (-1, 1):
            b.rond((x, y - .42, z1 - .1), .24, .24, .03, "metal", c, [22, 12, 8][b.L], .4, axe=(0, 0, s))
            b.rond((x, y - .42, z1 - .1 + s * .03), .15, .15, .006, "lumiere", "fff0cc", [20, 10, 8][b.L], .3, axe=(0, 0, s))
        b.bloc((x + .8, .145, 1.3), (.07, .02, 2.2), "enduit", "efe9da") if i < 3 else None
    for x in (-2.1, 2.1):
        b.bloc((x, .56, .75), (1.5, .06, .4), "clin", "8a6038")
        b.bloc((x, .82, .54), (1.5, .36, .05), "clin", "8a6038", (-12, 0, 0))
        for s in (-.6, .6):
            b.bloc((x + s, .34, .72), (.06, .42, .4), "metal", FONTE)
    b.bloc((.95, .36, 1.2), (.62, .44, .34), "planche", "7a2f24", (0, 15, 0))
    b.bloc((1.5, .30, 1.35), (.4, .32, .28), "planche", "9a7048", (0, -20, 0))


def arret_bus(b, l=2.5, p=1.15):
    VT, H = "3f6f63", 2.3
    b.dalle(l + .3, p + .5, z=.35, h=.13, mat="beton", c="aaa79d", bord="8f8c82")
    for x, z in ((-l / 2 + .08, -p + .1), (l / 2 - .08, -p + .1), (-l / 2 + .08, .1), (l / 2 - .08, .1)):
        b.rond((x, .13, z), .045, .045, H - .1, "metal", VT, [10, 6, 5][b.L], .5)
    k = 3
    for i in range(k):                                                                               # le fond et les côtés vitrés
        a, d = -l / 2 + .12 + i * (l - .24) / k, -l / 2 + .12 + (i + 1) * (l - .24) / k
        b.poly([(a + .03, .4, -p + .1), (d - .03, .4, -p + .1), (d - .03, H - .2, -p + .1), (a + .03, H - .2, -p + .1)], "verre", "7fa39c", .8, deux=True)
        b.barre((d, .3, -p + .1), (d, H - .1, -p + .1), .035, .035, "metal", VT) if i < k - 1 else None
    for y in (.38, H - .18):
        b.barre((-l / 2 + .08, y, -p + .1), (l / 2 - .08, y, -p + .1), .04, .04, "metal", VT, g=.4)
        b.barre((-l / 2 + .08, y, -p + .1), (-l / 2 + .08, y, .1), .04, .04, "metal", VT, g=.4)
    b.poly([(-l / 2 + .08, .42, -p + .14), (-l / 2 + .08, .42, .06), (-l / 2 + .08, H - .2, .06), (-l / 2 + .08, H - .2, -p + .14)], "verre", "7fa39c", .8, deux=True)
    b.bloc((0, H + .08, -p / 2 + .1), (l + .25, .12, p + .35), "enduit", "efe9da")
    b.bloc((0, H + .16, -p / 2 + .1), (l + .1, .06, p + .2), "metal", VT, g=.4)
    b.bloc((0, H + .09, .1 + .29), (l + .27, .05, .03), "metal", "a5432f", g=.4)
    b.bloc((-.15, .58, -p + .42), (1.6, .05, .36), "clin", "8a6038")
    for x in (-.8, .5):
        b.bloc((x, .35, -p + .42), (.05, .42, .3), "metal", FONTE)
    b.bloc((.72, 1.45, -p + .13), (.6, .75, .03), "enduit", "efe9da")                                     # le plan des lignes
    for i, c in enumerate(("a5432f", VT, "c39a35")):
        if b.L < 2:
            b.barre((.5, 1.66 - i * .2, -p + .155), (.94, 1.60 - i * .2, -p + .155), .03, .008, "enduit", c, cote=(0, 0, 1))
    x = l / 2 + .05
    b.rond((x, .1, .22), .035, .035, 2.75, "metal", "8b9499", [10, 6, 5][b.L], .6)
    for s in (-1, 1):
        b.rond((x, 2.95, .22), .33, .33, .025, "metal", "a5432f", [26, 14, 8][b.L], .4, axe=(0, 0, s))
        b.rond((x, 2.95, .22 + s * .025), .24, .24, .006, "lumiere", "fff0cc", [24, 12, 8][b.L], .3, axe=(0, 0, s))
        b.bloc((x, 2.97, .22 + s * .034), (.27, .14, .008), "enduit", VT)
        for q in (-.07, .07):
            b.rond((x + q, 2.89, .22 + s * .03), .035, .035, .012, "enduit", "1b1b1d", 10, axe=(0, 0, s))
        for q in (-.085, 0, .085):
            b.bloc((x + q, 2.99, .22 + s * .039), (.06, .05, .004), "enduit", "dfeae6")


def piece_trait(b):
    """Un trait blanc de la route, d'un mètre le long de z, à peine usé."""
    b.bloc((0, 0, 0), (.085, .05, .94), "enduit", "d9d6cb", g=.2, sans=(2,))


LIEUX = {"quai_marchandises": (quai_marchandises, {}), "gare_routiere": (gare_routiere, {}), "arret_bus": (arret_bus, {})}
TRANSPORTS = {"train_" + n: (vehicule, V(n=n)) for n in AV.VEHICULES}
TRANSPORTS |= {"piece_trait": (piece_trait, {}), "roue_wagon": (roue_wagon, {}), "roue_motrice": (train_roue, V(r=5.2, rais=10, c="7d2634")), "roue_camion": (roue_camion, {}), "roue_camion_jumelee": (roue_camion, V(double=True))} | LIEUX


def un_(a):
    from glb import ecrire
    nom, d = a
    f, k = TRANSPORTS[nom]
    dit = []
    for L in range(3):
        b = Bat(L)
        f(b, **k)
        o = b.rendre(-.2 if nom in LIEUX else 0.)
        if "argile" in o:
            o["argile"]["ao"] = np.clip(o["argile"]["ao"], 0, 1)
        ecrire(f"{d}/{nom}{['', '_moyen', '_loin'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
    return nom, dit


def roues():
    """La place des roues de chaque véhicule, à ranger dans data/vue3d.json « trains »."""
    o = {}
    for n in AV.VEHICULES:
        o[n] = {"roues": [[m, round(float(x), 1), r] for m, x, r in vehicule(Bat(2), n).roues]}
        if n in AV.SUR_ROUTE:
            o[n]["route"] = True
    return o


if __name__ == "__main__":
    if sys.argv[1] == "roues":
        print(json.dumps(roues()))
    else:
        from prehistoire import main
        main(TRANSPORTS, un_)
