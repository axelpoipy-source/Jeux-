"""La boîte à outils des choses bâties : rondins, cordes, chaume, peaux tendues, os, pierres, planches, poteries, vannerie.
Chaque pièce est un maillage de flore.py (points, normales, couleurs, lustre, ombre des creux) ; `poser` les réunit.

Repère : mètres, y vers le haut, la façade (porte, ouverture) regarde +z."""
import numpy as np
from argile import *
from argile import _v
from nature import _u, melange, feuilles, ecorce, _teinte, _sol, _mousse
from flore import allege, tige, rocher, UP, vide

BOIS = ("46321f", "94714e")
CLAIR = "c9a673"
CORDE = "c2a36c"
PAILLE = ("6b5230", "97794a", "b89a64", "d6bd8a")
OS = ("a39272", "e2d6b8")
TERRE = ("4a3524", "7d5d40")


def A(*x):
    return np.array(x, float)


def nu(v, n, f, c, g=.2, ao=1.):
    k = len(v)
    return {"v": np.asarray(v, float), "n": np.asarray(n, float), "f": np.asarray(f, np.int64), "c": np.broadcast_to(c, (k, 3)).astype(float).copy(),
            "g": np.full(k, float(g)), "ao": np.broadcast_to(ao, (k,)).astype(float).copy(), "s": np.zeros(k)}


def poser(m, p=(0, 0, 0), rot=(0, 0, 0), e=1.):
    """Une copie tournée (degrés), agrandie puis déplacée."""
    t = tourner(*rot)
    o = {k: x.copy() for k, x in m.items()}
    e = np.broadcast_to(np.asarray(e, float), (3,))
    o["v"] = (m["v"] * e) @ t.T + _v(p)
    o["n"] = _u(m["n"] / e) @ t.T
    if np.prod(e) < 0:
        o["f"] = o["f"][:, ::-1]
    return o


def souple(m, s=0.):
    if "s" not in m:
        m["s"] = np.full(len(m["v"]), float(s))
    return m


def tout(*ms):
    l = []
    for m in ms:
        if isinstance(m, (list, tuple)):
            m = tout(*m)
        if len(m["v"]):
            l.append(souple(m))
    return assemble(*l) if l else vide()


def _repere(d):
    a = _u(np.cross(d, UP if abs(d[1]) < .9 else A(1, 0, 0)))
    return a, np.cross(a, d)


# ------------------------------------------------------------------ bois
def rondin(a, b, ra, rb=None, L=0, graine=1, teintes=BOIS, courbe=.0, bout=CLAIR, noeuds=.10, pointe=False, cotes=None, coupe=True):
    """Un rondin d'écorce, un peu tordu, aux bouts sciés plus clairs ; pointe : son bout b est taillé."""
    r = np.random.default_rng(graine)
    a, b = _v(a), _v(b)
    rb = ra * .85 if rb is None else rb
    d = b - a
    l = np.linalg.norm(d)
    d = d / l
    x, z = _repere(d)
    q = cotes or [10, 6, 4][L]
    n = max(2, [min(9, 3 + int(l / .35)), 3, 2][L])
    if pointe:
        n += 1
    t = np.linspace(0, 1, n)
    if pointe:
        t = np.r_[np.linspace(0, 1 - min(.35, ra * 2.6 / l), n - 1), 1.]
    c = a + d * (t * l)[:, None]
    if courbe:
        w = r.uniform(-1, 1, 2) * courbe * l
        c = c + (x * w[0] + z * w[1]) * np.sin(np.pi * t)[:, None]
    ang = np.arange(q) / q * 2 * np.pi + r.uniform(0, 6)
    rr = np.linspace(ra, rb, n)
    if pointe:
        rr[-1] = rb * .10
    dirs = x * np.cos(ang)[:, None] + z * np.sin(ang)[:, None]
    bos = 1 + (r.normal(0, noeuds, (n, q)) if L == 0 else 0)
    v = c[:, None] + dirs[None] * (rr[:, None] * bos)[..., None]
    v = v.reshape(-1, 3)
    i, j = np.meshgrid(np.arange(n - 1), np.arange(q), indexing="ij")
    p0, p1 = (i * q + j).ravel(), (i * q + (j + 1) % q).ravel()
    f = np.r_[np.c_[p0, p1, p0 + q], np.c_[p1, p1 + q, p0 + q]]
    f = f[:, ::-1] if np.dot(np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]]), v[f[0, 0]] - c[0]) < 0 else f
    raie = .5 + .5 * np.sin(ang * 3 + r.uniform(0, 6)) * .5 + r.uniform(-.25, .25, q)
    k = np.clip(np.tile(raie, n) + .25 * bruit(v, 7, graine), 0, 1)
    col = melange(teintes, k) * r.uniform(.86, 1.12)
    if pointe:
        col[-q:] = rgb(bout) * 1.05
        col[-2 * q:-q] = rgb(bout) * .82
    m = nu(v, np.tile(dirs, (n, 1)), f, col, .18, .92)
    ms = [m]
    if coupe:
        for s, o, rad in ((-1, c[0], rr[0]), (1, c[-1], rr[-1])):
            if pointe and s > 0:
                continue
            w = np.r_[[o + d * s * rad * .08], o + dirs * (rad * .97)]
            ff = np.c_[np.zeros(q, int), 1 + np.arange(q), 1 + (np.arange(q) + 1) % q]
            nn = np.cross(w[ff[0, 1]] - w[0], w[ff[0, 2]] - w[0])
            if nn @ (d * s) < 0:
                ff = ff[:, ::-1]
            cc = np.tile(rgb(bout), (q + 1, 1)) * .9
            cc[0] *= .72
            ms.append(nu(w, np.tile(d * s, (q + 1, 1)), ff, cc, .15, .95))
    return assemble(*ms)


def ligature(p, axe, r, L=0, tours=4, e=.013, couleur=CORDE):
    """Quelques tours de corde autour d'une pièce de rayon r, au point p."""
    if L == 2:
        return vide()
    axe = _u(_v(axe))
    x, z = _repere(axe)
    n = [10, 6][L]
    t = np.linspace(0, tours * 2 * np.pi, tours * n + 1) if L == 0 else np.linspace(0, 2 * np.pi, n + 1)
    rr = r + e * .5
    pts = _v(p) + x * (np.cos(t) * rr)[:, None] + z * (np.sin(t) * rr)[:, None] + axe * ((t / t[-1] - .5) * tours * e * 1.9)[:, None]
    return tige(pts, e if L == 0 else e * tours * .8, e if L == 0 else e * tours * .8, couleur, 4, None, .15)


def corde(pts, e=.012, L=0, couleur=CORDE):
    return tige(np.asarray(pts, float), e, e, couleur, [7, 4, 3][L], None, .15)


def pendre(a, b, creux=.12, n=8):
    """Les points d'une corde qui pend de a à b."""
    t = np.linspace(0, 1, n)[:, None]
    return _v(a) + (_v(b) - _v(a)) * t - UP * creux * 4 * t * (1 - t)


def pave(c, t, rot=(0, 0, 0), L=0, graine=1, teintes=("6b4c30", "a97f55"), biseau=.012, lustre=.2):
    """Une planche, une poutre équarrie, une pierre de taille, aux arêtes adoucies ; ses fibres courent dans la longueur."""
    r = np.random.default_rng(graine)
    h = _v(t) / 2
    b = 0 if L == 2 else min(biseau, h.min() * .8)
    lon = int(np.argmax(h))
    V, N, F = [], [], []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        nu_ = 5 if L == 0 and u != lon and h[u] > .05 else 2              # des bandes dans la longueur : les fibres
        nw = 5 if L == 0 and w != lon and h[w] > .05 else 2
        for s in (-1, 1):
            o = len(V)
            for i in np.linspace(-1, 1, nu_):
                for j in np.linspace(-1, 1, nw):
                    p, n = np.zeros(3), np.zeros(3)
                    p[ax], p[u], p[w], n[ax] = s * h[ax], i * (h[u] - b), j * (h[w] - b), s
                    V.append(p)
                    N.append(n)
            for i in range(nu_ - 1):
                for j in range(nw - 1):
                    k = o + i * nw + j
                    F += [[k, k + nw, k + nw + 1], [k, k + nw + 1, k + 1]]
    if b > 0:
        for ax in range(3):                                            # les douze arêtes, puis les huit coins
            u, w = (ax + 1) % 3, (ax + 2) % 3
            for i in (-1, 1):
                for j in (-1, 1):
                    o = len(V)
                    for e in (-1, 1):
                        for q in ((i * h[u], j * (h[w] - b)), (i * (h[u] - b), j * h[w])):
                            p, n = np.zeros(3), np.zeros(3)
                            p[ax], p[u], p[w], n[u], n[w] = e * (h[ax] - b), *q, i, j
                            V.append(p)
                            N.append(n)
                    F += [[o, o + 1, o + 3], [o, o + 3, o + 2]]
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    g, o = A(sx, sy, sz), len(V)
                    for ax in range(3):
                        p = g * (h - b)
                        p[ax] = g[ax] * h[ax]
                        V.append(p)
                        N.append(g)
                    F.append([o, o + 1, o + 2])
    V, N, F = np.array(V), _u(np.array(N)), np.array(F)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    inv = np.sum(fn * N[F].sum(1), 1) < 0
    F[inv] = F[inv][:, ::-1]
    q = V.copy()
    q[:, lon] *= .25
    k = np.clip(.5 + .75 * bruit(q, 16, graine) + r.uniform(-.12, .12), 0, 1)
    col = melange(teintes, k) * r.uniform(.86, 1.12)
    m3 = tourner(*rot)
    return nu(V @ m3.T + _v(c), N @ m3.T, F, col, lustre, .95)


def poutre(a, b, l, e, L=0, graine=1, cote=None, **k):
    """Une planche ou une poutre équarrie allant de a à b : l de large, e d'épaisseur (dans le sens « cote »)."""
    a, b = _v(a), _v(b)
    d = _u(b - a)
    c = _u(np.cross(d, UP if abs(d[1]) < .9 else A(0, 0, 1))) if cote is None else _u(_v(cote) - d * (_v(cote) @ d))
    m = pave((0, 0, 0), (l, np.linalg.norm(b - a), e), (0, 0, 0), L, graine, **k)
    t = np.stack([c, d, np.cross(c, d)], 1)
    m["v"], m["n"] = m["v"] @ t.T + (a + b) / 2, m["n"] @ t.T
    return m


# ------------------------------------------------------------------ toiles, peaux, chaume
def nappe(f, nu_, nv, couleur, ep=.012, ferme=False, lustre=.12, trous=None, ao=None):
    """Une surface f(u, v) -> points (n,3), avec son épaisseur : peau, étoffe, mur de torchis, vannerie. couleur(p, u, v)
    -> (n,3). ferme : u fait le tour. trous(u, v) -> vrai là où il n'y a rien. Le côté visible est celui de du x dv."""
    uu, vv = np.linspace(0, 1, nu_ + 1), np.linspace(0, 1, nv + 1)
    U, V_ = np.meshgrid(uu, vv, indexing="ij")
    U, V_ = U.ravel(), V_.ravel()
    P = f(U, V_)
    h = 1e-3
    du = f(np.clip(U + h, 0, 1 + h), V_) - f(U - h * (not ferme) * (U > h), V_)
    dv = f(U, np.minimum(V_ + h, 1)) - f(U, np.maximum(V_ - h, 0))
    n = np.cross(du, dv)
    plat = np.linalg.norm(n, axis=1) < 1e-9 * max(1., np.abs(P).max())        # une pointe (milieu d'une peau) : la pente d'à côté
    n = _u(n + 1e-15)
    n[plat] = n[np.minimum(np.flatnonzero(plat) + 1, len(n) - 1)]
    i, j = np.meshgrid(np.arange(nu_), np.arange(nv), indexing="ij")
    k = (i * (nv + 1) + j).ravel()
    F = np.stack([np.c_[k, k + nv + 1, k + nv + 2], np.c_[k, k + nv + 2, k + 1]], 1)
    if trous is not None:
        garde = ~trous((i.ravel() + .5) / nu_, (j.ravel() + .5) / nv)
        F = F[garde]
    F = F.reshape(-1, 3)
    c = couleur(P, U, V_)
    a_ = np.ones(len(P)) if ao is None else ao(U, V_)
    m1 = nu(P, n, F, c, lustre, a_)
    m2 = nu(P - n * ep, -n, F[:, ::-1], c * .72, lustre * .5, a_ * .8)
    # la tranche, tout autour des bords
    e = np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]
    clef = {}
    for x, y in e:
        clef[(x, y)] = 1
    b = np.array([(x, y) for x, y in e if (y, x) not in clef])
    ms = [m1, m2]
    if len(b):
        if ferme:                                      # la couture n'est pas un bord
            s = np.abs(U[b[:, 0]] - U[b[:, 1]]) + np.minimum(U[b[:, 0]], 1 - U[b[:, 0]]) > 1e-6
            b = b[s]
        p, q = b[:, 0], b[:, 1]
        w = np.stack([P[p], P[q], P[q] - n[q] * ep, P[p] - n[p] * ep], 1).reshape(-1, 3)
        g = np.arange(len(b))[:, None] * 4
        ff = np.stack([g + 1, g, g + 2, g, g + 3, g + 2], 2).reshape(-1, 3)
        nn = np.repeat(_u(np.cross(P[q] - P[p], n[p]) + 1e-12), 4, 0)
        ms.append(nu(w, nn, ff, np.repeat(c[p], 4, 0) * 1.12, lustre, .95))
    return assemble(*ms)


def pelage(graine, teintes=("4b3121", "8a6242", "b98f64"), ech=3., bord=None):
    """La couleur d'une peau : taches larges, dos plus sombre, coutures."""
    def f(p, u, v):
        k = .5 + .6 * nuage(p, ech, graine) + .12 * bruit(p, 30, graine)
        c = melange(teintes, np.clip(k, 0, 1))
        if bord:
            for x in bord:                            # les pièces cousues : un trait sombre
                c = c * (1 - .45 * np.exp(-((u - x) / .008) ** 2))[:, None]
        return c
    return f


def chaume(pt, nr, au, L=0, graine=1, teintes=PAILLE, long=.42, larg=.055, ep=.03, tour=2 * np.pi, dense=1.):
    """Un toit de paille : rangs de bottes posées comme des tuiles, du bas vers le haut. pt(a, k) -> (point, dehors, vers
    le bas) pour l'angle ou la place a (0 à 1) et la hauteur k (0 en bas, 1 en haut) ; au(k) : longueur du rang (m)."""
    r = np.random.default_rng(graine)
    o = []
    for i in range(nr):
        k = i / nr
        n = int(max(6, au(k) / larg * [1.5, .7, .3][L] * dense))
        a = (np.arange(n) + r.uniform(-.4, .4, n)) / n
        for couche_ in range([2, 1, 1][L]):
            p, d, b = pt(np.clip(a + couche_ * .5 / n, 0, 1), np.full(n, k + couche_ * .35 / nr))
            l = long * r.uniform(.75, 1.2, n)[:, None]
            w = larg * [1, 1.9, 4.2][L] * r.uniform(.7, 1.3, n)[:, None]
            t = _u(np.cross(b, d))
            b = _u(b + t * r.normal(0, .07, (n, 1)) + d * r.normal(.10, .05, (n, 1)))
            haut_ = p - b * l * .35 + d * ep * .2
            mil = p + b * l * .25 + d * ep * 1.1
            bas = p + b * l * .65 + d * ep * (.9 + r.uniform(-.4, .6, n)[:, None])
            q = np.stack([haut_ - t * w * .5, haut_ + t * w * .5, mil - t * w * .55, mil + d * ep * .35, mil + t * w * .55, bas - t * w * .42, bas + t * w * .42], 1).reshape(-1, 3)
            g = np.arange(n)[:, None] * 7
            F = np.stack([g + x for x in (0, 3, 1, 0, 2, 3, 1, 3, 4, 2, 5, 3, 3, 5, 6, 3, 6, 4)], 2).reshape(-1, 3)
            nn = np.repeat(d, 7, 0) + np.stack([-t * .3, t * .3, -t * .7, t * 0, t * .7, -t * .5, t * .5], 1).reshape(-1, 3)
            s = np.clip(.5 + .3 * nuage(p, 1.6, graine) + r.normal(0, .17, n), 0, 1)
            c = np.repeat(melange(teintes, s), 7, 0) * np.tile([.55, .55, .8, .98, .8, 1.12, 1.12], n)[:, None]
            fn = np.cross(q[F[:, 1]] - q[F[:, 0]], q[F[:, 2]] - q[F[:, 0]])
            if np.sum(fn * nn[F[:, 0]]) < 0:
                F = F[:, ::-1]
            o.append(nu(q, _u(nn), F, c, .3, np.tile([.5, .5, .85, 1, .85, 1, 1], n)))
    return assemble(*o)


def cone_chaume(r0, y0, r1, y1, L=0, graine=1, nr=7, galbe=.0, **k):
    """pt et au d'un toit rond : de (r0, y0) en bas à (r1, y1) en haut ; galbe : ventre du profil."""
    def pt(a, h):
        w = a * 2 * np.pi
        R = r0 + (r1 - r0) * h + galbe * np.sin(np.pi * h)
        y = y0 + (y1 - y0) * h + galbe * .5 * np.sin(np.pi * h)
        dr, dy = (r1 - r0) + galbe * np.pi * np.cos(np.pi * h), (y1 - y0) + galbe * .5 * np.pi * np.cos(np.pi * h)
        e = np.stack([np.cos(w), 0 * w, np.sin(w)], 1)
        bas = _u(-(e * dr[:, None] + UP * dy[:, None]))
        d = _u(e * dy[:, None] - UP * dr[:, None])
        return e * R[:, None] + UP * y[:, None], d, bas
    fond = nappe(lambda u, v: pt(1 - u, v)[0] - pt(1 - u, v)[1] * .02, [28, 14, 8][L], [5, 3, 1][L], lambda p, u, v: np.tile(rgb(PAILLE[0]) * .55, (len(p), 1)), .03, True)
    return assemble(fond, chaume(pt, nr, lambda h: 2 * np.pi * (r0 + (r1 - r0) * h + galbe), L, graine, **k))


def pan_chaume(a, b, c, d, L=0, graine=1, nr=6, **k):
    """Un pan de toit : a-b le bord du bas (gauche, droite vu du dehors), d-c la faîtière au-dessus."""
    a, b, c, d = map(_v, (a, b, c, d))
    n = _u(np.cross(b - a, d - a))
    def pt(u, h):
        u, h = u[:, None], h[:, None]
        p = (a + (b - a) * u) * (1 - h) + (d + (c - d) * u) * h
        return p, np.tile(n, (len(p), 1)), np.tile(_u((a + b - c - d)), (len(p), 1))
    fond = nappe(lambda u, v: pt(u, v)[0] - n * .02, 4, 3, lambda p, u, v: np.tile(rgb(PAILLE[0]) * .55, (len(p), 1)), .04)
    l0, l1 = np.linalg.norm(b - a), np.linalg.norm(c - d)
    return assemble(fond, chaume(pt, nr, lambda h: l0 + (l1 - l0) * h, L, graine, **k))


# ------------------------------------------------------------------ pierre, terre, os
def pierre(p, t, L=0, graine=1, teintes=("6f6c66", "a39d90"), rot=None, mousse=None, tri=None):
    """Une pierre taillée par le temps, de demi-tailles t, posée au point p (son milieu)."""
    r = np.random.default_rng(graine)
    m = _PIERRES(graine % 9, L)
    c = m["c"] / max(m["c"].mean(), 1e-6)
    m = dict(m, c=melange(teintes, np.clip(.5 + .55 * nuage(m["v"], 2.2, graine) + r.uniform(-.22, .22), 0, 1)) * np.clip(c.mean(1), .6, 1.25)[:, None])
    m = poser(m, p, rot or (r.uniform(-20, 20), r.uniform(0, 360), r.uniform(-20, 20)), _v(t))
    if mousse:
        _mousse(m, mousse, .5, .8, graine)
    return m


_pierres = {}


def _PIERRES(i, L):
    if (i, L) not in _pierres:
        m = rocher(0, 100 + i, (1., .95, 1.), ("8a8a8a", "8f8f8f"), facettes=10, lisse=.07, seuil=9)["argile"]
        m["v"][:, 1] -= .40
        m["ao"] = np.ones(len(m["v"]))
        m = allege(m, [150, 48, 14][L])
        m["v"] = m["v"] / np.abs(m["v"]).max(0)
        _pierres[(i, L)] = m
    return _pierres[(i, L)]


def cercle_de_pierres(R, n, t, L=0, graine=1, y=.0, teintes=("6f6c66", "a39d90"), suie=0., aplati=1.):
    r = np.random.default_rng(graine)
    o = []
    for i in range(n):
        a = i / n * 2 * np.pi + r.uniform(-.06, .06)
        q = t * r.uniform(.85, 1.15)
        larg = np.pi * R / n * 1.12
        m = pierre((np.cos(a) * R, y + q * .55, np.sin(a) * R * aplati), (q * .9, q * .85, larg), L, graine * 31 + i, teintes, (r.uniform(-10, 10), -np.degrees(a), r.uniform(-12, 12)))
        if suie:
            k = np.clip(1.15 - np.hypot(m["v"][:, 0], m["v"][:, 2] / aplati) / R, 0, .85) * suie * 1.4
            m["c"] *= (1 - np.clip(k, 0, .85))[:, None]
        o.append(m)
    return assemble(*o)


def os_(a, b, r, L=0, graine=1, teintes=OS, cote=(0, 1, 0)):
    """Un os long : un fût un peu courbe et ses deux têtes."""
    a, b = _v(a), _v(b)
    d = _u(b - a)
    c = _u(np.cross(d, _v(cote)) + 1e-9)
    f = Forme()
    m = (a + b) / 2 + np.cross(c, d) * r * .4
    f.ajoute(meche([a, m, b], r * .72, r * .62), teintes[1], .01, lustre=.4)
    for p, s in ((a, -1), (b, 1)):
        for k in (-1, 1):
            f.ajoute(boule(p + c * r * .72 * k + d * s * r * .1, r * .78), teintes[1], r * .5, lustre=.4)
    m = f.maille(r * [.38, .7, 1.1][L], [420, 130, 40][L])
    return _teinte(m, *teintes, 8 / max(r * 20, .5), graine, .5)


def crane(p, e=1., rot=(0, 0, 0), L=0, cornes=None, graine=1, teintes=OS):
    """Un crâne de bête, long de .5 m, le museau vers +z ; cornes : « aurochs », « cerf » ou rien."""
    f = Forme()
    b = teintes[1]
    f.ajoute(oeuf((0, .13, -.10), (.105, .10, .14)), b, .02, lustre=.4)
    f.ajoute(meche([(0, .12, .0), (0, .10, .18), (0, .065, .36)], .082, .045), b, .04, lustre=.4)
    f.ajoute(bloc((0, .035, .12), (.055, .018, .20), .015), b, .02, lustre=.4)
    for s in (-1, 1):
        f.creuse(oeuf((s * .085, .145, .03), (.034, .038, .045)), "2b2018", .008)
        f.creuse(oeuf((s * .022, .085, .37), (.016, .022, .05)), "2b2018", .006)
        if cornes == "aurochs":
            f.ajoute(meche([(s * .08, .19, -.13), (s * .24, .22, -.13), (s * .36, .27, -.04), (s * .38, .36, .08), (s * .33, .42, .16)], .042, .010), "6d5c48", .015, lustre=.6)
        elif cornes == "cerf":
            t = [(s * .05, .21, -.14), (s * .13, .38, -.24), (s * .26, .56, -.26), (s * .28, .78, -.16)]
            f.ajoute(meche(t, .024, .011), "a08760", .01)
            for i, q in ((0, (.10, .30, .06)), (1, (.18, .52, -.02)), (2, (.40, .70, -.18))):
                f.ajoute(meche([t[i], (s * q[0], q[1], q[2])], .017, .006), "a08760", .01)
    m = f.maille([.0085, .016, .03][L], [2200, 520, 130][L])
    k = nuage(m["v"], 9, graine)
    m["c"] *= (1 + .16 * k)[:, None]
    m["c"] *= (.55 + .45 * m["ao"])[:, None]
    return poser(m, p, rot, e)


def tour_(profil, L=0, couleur=None, n=None, lustre=.3, bosses=.0, graine=1, dedans=True):
    """Un pot tourné autour de l'axe y : profil [(rayon, hauteur), …] de bas en haut."""
    q = np.array(profil, float)
    from scipy.interpolate import PchipInterpolator
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    s /= s[-1]
    fr, fy = PchipInterpolator(s, q[:, 0]), PchipInterpolator(s, q[:, 1])
    def f(u, v):
        a = -u * 2 * np.pi
        r = fr(np.clip(v, 0, 1))
        p = np.stack([np.cos(a) * r, fy(np.clip(v, 0, 1)), np.sin(a) * r], 1)
        if bosses:
            e = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
            p = p + e * (bosses * nuage(p, 5, graine))[:, None]
        return p
    return nappe(f, n or [24, 12, 7][L], [14, 7, 4][L], couleur, .012, True, lustre)


def terre_cuite(graine=1, teintes=("8a4a2a", "b8693d", "d48e5a"), bande=()):
    def f(p, u, v):
        c = melange(teintes, np.clip(.5 + .5 * nuage(p, 4, graine) + .12 * np.sin(p[:, 1] * 160), 0, 1))
        for y, e, t in bande:
            k = np.exp(-((p[:, 1] - y) / e) ** 4)[:, None]
            c = c + (rgb(t) - c) * k * .85
        return c
    return f


def terre(rx, rz, L=0, graine=1, h=.03, teintes=("3d2a1c", "6e4f34"), n=None, pierres_=0):
    """La terre battue sous une construction : une galette au bord irrégulier qui se perd dans l'herbe."""
    r = np.random.default_rng(graine)
    k = n or [30, 16, 10][L]
    def f(u, v):
        a = -u * 2 * np.pi
        e = 1 + .10 * np.sin(a * 3 + graine) + .06 * np.sin(a * 7 + graine * 2)
        q = v * e
        p = np.stack([np.cos(a) * rx * q, 0 * a, np.sin(a) * rz * q], 1)
        p[:, 1] = h * (1 - v ** 2.5) - .05 * v ** 6 + .008 * nuage(p, 6, graine) * (1 - v)
        return p
    def f2(u, v):
        return f(u, 1 - v)
    m = nappe(f2, k, [6, 3, 1][L], lambda p, u, v: melange(teintes, np.clip(.5 + .7 * nuage(p, 2.4, graine) + .2 * bruit(p, 16, 3), 0, 1)), .02, True, .1)
    o = [m]
    for i in range(int(pierres_ * [1, .4, 0][L])):
        a, q = r.uniform(0, 6.28), r.uniform(.5, .95)
        s = r.uniform(.02, .05)
        o.append(pierre((np.cos(a) * rx * q, h * .5, np.sin(a) * rz * q), (s, s * .6, s), min(2, L + 1), graine + i))
    return assemble(*o)


def braises(R, L=0, graine=1, y=.02):
    """Un lit de cendre et de charbons éteints."""
    r = np.random.default_rng(graine)
    m = terre(R, R, L, graine, .05, ("2b2623", "8d857b"))
    m["v"][:, 1] += y
    o = [m]
    for i in range([14, 6, 0][L]):
        a, q = i * 2.4, R * .8 * np.sqrt((i + .5) / 14)
        s = r.uniform(.02, .045)
        o.append(pierre((np.cos(a) * q, y + .05, np.sin(a) * q), (s * 1.5, s, s), 2, i, ("171311", "2f2825")))
    return assemble(*o)


def feuilles_mortes(n, rx, rz, L=0, graine=1, h=.0, taille=.13, teintes=("6b3d1e", "a0642c", "c98a3a", "8a7a34"), bombe=0.):
    """Des feuilles sèches posées à plat ou en tas (bombe : hauteur du tas)."""
    r = np.random.default_rng(graine)
    n = int(n * [1, .45, .14][L])
    a, q = r.uniform(0, 6.283, n), np.sqrt(r.uniform(0, 1, n))
    y = h + bombe * (1 - q ** 2) + r.uniform(0, .025, n)
    p = np.stack([np.cos(a) * q * rx, y, np.sin(a) * q * rz], 1)
    nor = np.stack([np.cos(a) * q * bombe * 2 / max(rx, .01), np.ones(n), np.sin(a) * q * bombe * 2 / max(rz, .01)], 1) + r.normal(0, .35, (n, 3))
    b = r.uniform(0, 6.283, n)
    return feuilles(p, np.stack([np.cos(b), r.normal(0, .2, n), np.sin(b)], 1), nor, taille * [1, 1.5, 2.6][L] * r.uniform(.7, 1.25, n), melange(teintes, r.uniform(0, 1, n)), .6 + .4 * np.sqrt(1 - q * .5), 0, r, .6, .7, sorte="f_chene")
