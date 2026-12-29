"""La boîte à outils des choses bâties : rondins, cordes, chaume, peaux tendues, os, pierres, planches, poteries, vannerie.
Chaque pièce est un maillage de flore.py (points, normales, couleurs, lustre, ombre des creux) ; `poser` les réunit.

Repère : mètres, y vers le haut, la façade (porte, ouverture) regarde +z."""
import numpy as np
from argile import *
from nature import _u, melange, feuilles, ecorce, _teinte, _sol, _mousse
from flore import allege, tige, rocher, UP, vide

BOIS = ("46321f", "94714e")
CLAIR = "c9a673"
CORDE = "c2a36c"
PAILLE = ("7a5a26", "b08a3e", "d2ad5a", "ecd08a")
OS = ("b8a988", "f0e7d0")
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
    return tige(np.asarray(pts, float), e, e, couleur, [5, 4, 3][L], None, .15)


def pendre(a, b, creux=.12, n=8):
    """Les points d'une corde qui pend de a à b."""
    t = np.linspace(0, 1, n)[:, None]
    return _v(a) + (_v(b) - _v(a)) * t - UP * creux * 4 * t * (1 - t)


def pave(c, t, rot=(0, 0, 0), L=0, graine=1, teintes=("6b4c30", "a97f55"), biseau=.012, veines=(0, 1, 0), lustre=.2, sale=.25):
    """Une planche, une poutre équarrie, une pierre de taille : arêtes adoucies, veines dans la longueur."""
    r = np.random.default_rng(graine)
    h = _v(t) / 2
    if L == 2:
        biseau = 0
    ms = []
    m3 = tourner(*rot)
    V, N, F, C = [], [], [], []
    ton = r.uniform(.86, 1.12)
    lon = int(np.argmax(h))
    for ax in range(3):
        for s in (-1, 1):
            u, w = (ax + 1) % 3, (ax + 2) % 3
            q = []
            for (i, j) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3)
                p[ax], p[u], p[w] = s * h[ax], i * (h[u] - biseau), j * (h[w] - biseau)
                q.append(p)
            n = np.zeros(3)
            n[ax] = s
            V += q if s > 0 else q[::-1]
            N += [n] * 4
    V, N = np.array(V), np.array(N)
    F = [[4 * k + a, 4 * k + b, 4 * k + c_] for k in range(6) for a, b, c_ in ((0, 1, 2), (0, 2, 3))]
    if biseau > 0:                                 # les arêtes et les coins
        clef = {}
        for i, (p, n) in enumerate(zip(V, N)):
            clef.setdefault(tuple(np.sign(p).astype(int)), []).append(i)
        for k, l in clef.items():
            F.append(l[:3])
        for ax in range(3):
            u, w = (ax + 1) % 3, (ax + 2) % 3
            for i in (-1, 1):
                for j in (-1, 1):
                    q = [x for x in range(24) if np.sign(V[x][u]) == i and np.sign(V[x][w]) == j and abs(N[x][ax]) < .5]
                    q.sort(key=lambda x: (np.sign(V[x][ax]), N[x][u] * i))
                    F += [[q[0], q[1], q[3]], [q[0], q[3], q[2]]]
        N = _u(N * 1.6 + np.sign(V))
        F = np.array(F)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        inv = np.sum(fn * V[F].mean(1), 1) < 0
        F[inv] = F[inv][:, ::-1]
    F = np.array(F)
    if L == 0 and h[lon] > .2:                      # des tranches dans la longueur, pour que les veines se voient
        k = np.clip(.5 + .5 * np.sin(np.arange(len(V)) * 2.1 + r.uniform(0, 6)), 0, 1)
    else:
        k = np.full(len(V), .5)
    c = melange(teintes, np.clip(k * .7 + .15 + r.uniform(-.1, .1), 0, 1)) * ton
    v = V @ m3.T + _v(c_ := c * 0 + 0)[:0].sum() if False else V @ m3.T
    m = nu(v + _v(_c(c, None)) if False else v, N @ m3.T, F, c, lustre, 1 - sale * (N[:, 1] < -.5))
    m["v"] = m["v"] + _v(c_centre(t, c)) if False else m["v"]
    m["v"] = m["v"] + np.asarray(globals()["_centre"], float) if False else m["v"]
    return m
