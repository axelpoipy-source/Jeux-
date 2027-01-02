"""Arbres, buissons, herbes, rochers : troncs et pierres en argile, feuilles vraies (une feuille = quatre points pliés),
éclairées comme la boule de feuillage qui les porte. Matières : « argile » (ne plie pas), « feuillage » (vent)."""
import numpy as np
from argile import *
from argile import _v
from feuilles_peintes import case


def _u(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def melange(couleurs, t):
    """Dégradé entre plusieurs teintes, t de 0 à 1 par point."""
    c = np.array([rgb(x) for x in couleurs])
    x = np.clip(t, 0, 1) * (len(c) - 1)
    i = np.minimum(x.astype(int), len(c) - 2)
    return c[i] + (c[i + 1] - c[i]) * (x - i)[:, None]


# la part de sa case qu'une feuille seule occupe en largeur
LARGE = {"f_ovale": .56, "f_chene": .56, "f_saule": .22, "f_ronde": .58, "f_dentee": .68, "f_palme": .98, "f_lierre": .98, "f_lame": .28}


def feuille_peinte(centres, dirs, normales, taille, couleurs, ao, souple, r, pli=.35, large=.55, sorte="f_ovale"):
    """Une feuille par centre : une petite carte pliée le long de sa nervure, avec ses vraies dents et ses nervures. normales : celles de la masse (lumière douce)."""
    n = len(centres)
    x0, y0, x1, y1 = case(sorte)
    rx = (x1 - x0) * .5 * LARGE[sorte]
    d = _u(dirs)
    t = _u(np.cross(d, _u(normales + r.normal(0, .55, (n, 3)))))
    h = np.cross(t, d)
    s = np.broadcast_to(np.asarray(taille, float), (n,))[:, None] * 1.12
    a, b = centres - d * s * .5, centres + d * s * .5
    g, m = t * s * large * .55, h * s * pli * .18
    v = np.stack([a - g + m, a, a + g + m, b - g + m, b, b + g + m], 1).reshape(-1, 3)
    i = np.arange(n)[:, None] * 6
    f = np.stack([i + 0, i + 1, i + 4, i + 0, i + 4, i + 3, i + 1, i + 2, i + 5, i + 1, i + 5, i + 4], 2).reshape(-1, 3)
    nn = np.repeat(_u(normales), 6, 0)
    fac = np.stack([_u(h + t * .8), h, _u(h - t * .8)] * 2, 1).reshape(-1, 3)
    fac *= np.sign(np.sum(fac * nn, 1, keepdims=True) + 1e-9)
    nn = _u(nn + fac * .45)
    c = np.repeat(couleurs, 6, 0)
    c[4::6] *= 1.12
    xm = (x0 + x1) / 2
    haut, bas = y0 + (y1 - y0) * .02, y1 - (y1 - y0) * .10
    uv = np.tile(np.array([(xm - rx, bas), (xm, bas), (xm + rx, bas), (xm - rx, haut), (xm, haut), (xm + rx, haut)]), (n, 1))
    k = lambda x: np.repeat(np.broadcast_to(np.asarray(x, float), (n,)), 6)
    return {"v": v, "n": nn, "f": f, "c": c, "g": np.full(n * 6, .25), "ao": k(ao), "s": k(souple), "uv2": uv}


def feuilles(centres, dirs, normales, taille, couleurs, ao, souple, r, pli=.35, large=.55, pointe=.5, sorte=None):
    """Une feuille par centre : un losange plié le long de sa nervure. normales : celles de la masse (lumière douce)."""
    if sorte:
        return feuille_peinte(centres, dirs, normales, taille, couleurs, ao, souple, r, pli, large, sorte)
    n = len(centres)
    d = _u(dirs)
    t = _u(np.cross(d, _u(normales + r.normal(0, .55, (n, 3)))))
    h = np.cross(t, d)
    s = np.broadcast_to(np.asarray(taille, float), (n,))[:, None]
    p0 = centres - d * s * .5
    p2 = centres + d * s * .5
    m = centres + d * s * (pointe - .5)
    p1 = m + t * s * large * .5 + h * s * pli * .25
    p3 = m - t * s * large * .5 + h * s * pli * .25
    v = np.stack([p0, p1, p2, p3], 1).reshape(-1, 3)
    i = np.arange(n)[:, None] * 4
    f = np.stack([i + 0, i + 1, i + 2, i + 0, i + 2, i + 3], 2).reshape(-1, 3)
    nn = np.repeat(_u(normales), 4, 0)
    # un soupçon de la vraie facette, pour que chaque feuille accroche la lumière à sa façon
    fac = np.stack([h, _u(h - t * .8), h, _u(h + t * .8)], 1).reshape(-1, 3)
    fac *= np.sign(np.sum(fac * nn, 1, keepdims=True) + 1e-9)
    nn = _u(nn + fac * .45)
    c = np.repeat(couleurs, 4, 0)
    c[2::4] *= 1.18                                                    # la pointe est plus claire
    c[0::4] *= .8
    k = lambda x: np.repeat(np.broadcast_to(np.asarray(x, float), (n,)), 4)
    return {"v": v, "n": nn, "f": f, "c": c, "g": np.full(n * 4, .25), "ao": k(ao), "s": k(souple)}


def rameaux(centres, dirs, normales, taille, couleurs, ao, souple, r, sorte, pli=.22, plat=False):
    """Un rameau peint par centre (feuilles_peintes.py) : une carte pliée le long de sa tige, le pied au centre de la masse."""
    n = len(centres)
    d = _u(dirs)
    t = _u(np.cross(d, _u(normales + r.normal(0, .40, (n, 3)))))
    h = np.cross(t, d)
    h *= np.sign(np.sum(h * normales, 1, keepdims=True) + 1e-9)
    s = np.broadcast_to(np.asarray(taille, float), (n,))[:, None]
    a, b = centres - d * s * .55, centres + d * s * .45
    b = b - h * s * .10                                                 # la pointe retombe
    g, m = t * s * .5, h * s * pli * .5
    v = np.stack([a - g - m * .6, a, a + g - m * .6, b - g - m, b, b + g - m], 1).reshape(-1, 3)
    i = np.arange(n)[:, None] * 6
    f = np.stack([i + 0, i + 1, i + 4, i + 0, i + 4, i + 3, i + 1, i + 2, i + 5, i + 1, i + 5, i + 4], 2).reshape(-1, 3)
    nn = np.repeat(_u(normales), 6, 0)
    fac = np.stack([_u(h - t * .7), h, _u(h + t * .7)] * 2, 1).reshape(-1, 3)
    nn = _u(nn + fac * .5)
    x0, y0, x1, y1 = case(sorte)
    x = np.array([x0, (x0 + x1) / 2, x1] * 2)
    uv = np.stack([np.tile(x, (n, 1)), np.tile([y1] * 3 + [y0] * 3, (n, 1))], 2)
    miroir = r.uniform(0, 1, n) < .5
    uv[miroir, :, 0] = x0 + x1 - uv[miroir, :, 0]
    c = np.repeat(couleurs, 6, 0)
    k = lambda x, m=(1,) * 6: (np.broadcast_to(np.asarray(x, float), (n,))[:, None] * np.array(m)).reshape(-1)
    o = {"v": v, "n": nn, "f": f, "c": c, "g": np.full(n * 6, .25), "ao": k(ao, (.82, .82, .82, 1, 1, 1)), "s": k(souple, (.8, .8, .8, 1.1, 1.1, 1.1)), "uv2": uv.reshape(-1, 2)}
    if plat:                                                            # à l'horizon, la carte n'est pas pliée : moitié moins de triangles
        q = (np.arange(n)[:, None] * 6 + np.array([0, 2, 3, 5])).reshape(-1)
        o = {k: x[q] for k, x in o.items() if k != "f"}
        i = np.arange(n)[:, None] * 4
        o["f"] = np.stack([i + 0, i + 1, i + 3, i + 0, i + 3, i + 2], 2).reshape(-1, 3)
    return o


def houppe(c, r3, n, taille, teintes, r, graine, souple=.03, retombe=.35, bosses=.22, sorte=None, plat=False):
    """Une masse de feuillage : cœur sombre et feuilles sur sa peau bosselée. -> (cœur, feuilles)."""
    c, r3 = _v(c), _v(r3)
    k = np.arange(n) + .5
    ph, th = np.arccos(1 - 2 * k / n), np.pi * (1 + 5 ** .5) * k
    d = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
    d = _u(d + r.normal(0, .05, (n, 3)))
    b = nuage(d * 1.0 + graine, 1.7, graine, 2)
    prof = r.uniform(.74, 1.06, n) if not sorte else np.where(np.arange(n) % 4 == 0, r.uniform(.60, .78, n), r.uniform(.80, 1.06, n))
    q = c + d * r3 * ((1 + bosses * b) * prof)[:, None]
    nor = _u(d / r3 + (0, .15 / r3.max(), 0))
    tang = _u(np.cross(nor, r.normal(0, 1, (n, 3))))
    dirs = _u(tang + nor * .55 + np.array([0, -retombe, 0]))
    haut = .5 + .5 * d[:, 1]
    t = .16 + .5 * haut + .26 * (prof - .8) / .26 + .16 * b + r.normal(0, .07, n)
    col = melange(teintes, t)
    ao = np.clip(.40 + .38 * haut + .35 * (prof - .74) / .3 + .15 * b, .3, 1)
    if sorte:
        fe = rameaux(q, dirs, nor, taille * r.uniform(.8, 1.2, n), col, ao, souple * (1 + .5 * haut), r, sorte, plat=plat)
    else:
        fe = feuilles(q, dirs, nor, taille * r.uniform(.75, 1.25, n), col, ao, souple * (1 + .5 * haut), r)
    # le cœur
    m = 260
    k = np.arange(m) + .5
    ph, th = np.arccos(1 - 2 * k / m), np.pi * (1 + 5 ** .5) * k
    dd = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
    from scipy.spatial import ConvexHull
    f = ConvexHull(dd).simplices
    g = np.einsum("ij,ij->i", np.cross(dd[f[:, 1]] - dd[f[:, 0]], dd[f[:, 2]] - dd[f[:, 0]]), dd[f[:, 0]]) < 0
    f[g] = f[g][:, ::-1]
    bb = nuage(dd + graine, 1.7, graine, 2)
    co = {"v": c + dd * r3 * ((.64 if sorte else .80) * (1 + bosses * bb))[:, None], "n": _u(dd / r3), "f": f,
          "c": melange(teintes, .02 + .22 * (.5 + .5 * dd[:, 1])) * (.55 if sorte else 1.), "g": np.zeros(m), "ao": .35 + .3 * (.5 + .5 * dd[:, 1]), "s": np.full(m, souple)}
    return co, fe


def ecorce(amp, ech, graine):
    """Crevasses verticales de l'écorce."""
    def f(p):
        q = p * (ech, ech * .16, ech)
        return amp * (1 - 2 * np.abs(bruit(q, 1, graine))) + amp * .5 * bruit(p, ech * 1.9, graine + 3)
    return f


def _sol(m):
    """Assombrit le pied : l'objet est posé, pas collé."""
    m["ao"] = m["ao"] * np.clip(.45 + m["v"][:, 1] * 2.2, .45, 1)
    return m


def _mousse(m, teinte, seuil=.35, force=.85, graine=1, haut=9):
    k = m["n"][:, 1] + .5 * nuage(m["v"], 2.2, graine)
    k = np.clip((k - seuil) * 3, 0, 1) * force * np.clip((haut - m["v"][:, 1]) / 1, 0, 1)
    m["c"] += (rgb(teinte) * (1 + .3 * bruit(m["v"], 9, graine))[:, None] - m["c"]) * k[:, None]
    return m


def _teinte(m, a, b, ech, graine, creux=.5):
    n = .5 + .5 * nuage(m["v"], ech, graine)
    c = melange([a, b], n)
    m["c"] = c * (1 - creux + creux * m["ao"])[:, None]
    return m


CHENE = ("1f3316", "35521f", "54742a", "7f9a38", "a9b84d")
HETRE = ("24401c", "3f6626", "5f8a30", "8bab40", "b9c95c")


def feuillu(graine=1, h=7.6, teintes=CHENE, ec=("4a3a2b", "7d6750"), feuille=.19, n=8200, large=1.0, tronc=.42, nb=9):
    r = np.random.default_rng(graine)
    f = Forme()
    yt = h * .36
    pli = r.uniform(-.22, .22, 2)
    base, fourche = np.array([0, -.15, 0.]), np.array([pli[0], yt, pli[1]])
    mil = fourche * (.35, .5, .35) + (r.uniform(-.1, .1), 0, r.uniform(-.1, .1))
    f.ajoute(meche([base, mil, fourche, fourche + (pli[0] * .6, h * .2, pli[1] * .6)], tronc, tronc * .45), "6b5641", .1)
    nr = 6
    for i in range(nr):                              # racines
        a = i / nr * 2 * np.pi + r.uniform(-.3, .3)
        d = np.array([np.cos(a), 0, np.sin(a)])
        l = r.uniform(.75, 1.25) * tronc * 2.3
        f.ajoute(meche([d * tronc * .5 + (0, .55, 0), d * tronc * 1.15 + (0, .16, 0), d * l + (0, -.03, 0), d * l * 1.35 + (0, -.16, 0)], tronc * .42, .05), "6b5641", .16)
    boules = []
    for i in range(nb):                              # maîtresses branches et leurs houppes
        a = i * 2.399 + r.uniform(-.35, .35)
        e = (i + .5) / nb
        ray = h * .27 * large * np.sqrt(1 - (e * 1.15 - .22) ** 2 if abs(e * 1.15 - .22) < 1 else .1) * r.uniform(.8, 1.12)
        c = np.array([np.cos(a) * ray, h * (.50 + .37 * e), np.sin(a) * ray]) + fourche * (1, 0, 1)
        dep = fourche + (0, (e - .35) * h * .16, 0)
        m = (dep + c) / 2 + (0, -h * .035, 0)
        f.ajoute(meche([dep, m, c], tronc * .42, .045), "6b5641", .08)
        s = h * .155 * r.uniform(.88, 1.18) * large ** .5
        boules.append((c, (s * 1.12, s * .86, s * 1.12)))
    boules.append((fourche + (0, h * .44, 0), (h * .17, h * .15, h * .17)))
    boules.append((fourche + (0, h * .26, 0), (h * .21, h * .17, h * .21)))
    m = f.maille(.045, 5200, ecorce(.035, 7, graine))
    _teinte(m, *ec, 3.0, graine)
    _mousse(m, "59702c", .25, .6, graine, 1.6)
    m["s"] = np.clip((m["v"][:, 1] - yt) / h, 0, 1) * .03
    fs, cs = [], []
    aire = sum(b[1][0] ** 2 for b in boules)
    for i, (c, s) in enumerate(boules):
        co, fe = houppe(c, s, int(n * s[0] ** 2 / aire), feuille, teintes, r, graine * 10 + i)
        cs.append(co)
        fs.append(fe)
    fo = assemble(*cs, *fs)
    # la lumière vient d'en haut : le dessous et l'intérieur de la couronne sont sombres
    o = fo["v"] - np.array([fourche[0], h * .62, fourche[2]])
    e = np.linalg.norm(o / (h * .42 * large, h * .36, h * .42 * large), axis=1)
    fo["ao"] *= np.clip(.35 + .7 * e, .3, 1)
    fo["n"] = _u(fo["n"] + _u(o) * .55)
    return {"argile": _sol(m), "feuillage": fo}


SAPIN = ("12261c", "1f3d29", "32583a", "4d7446", "7b9a58")


def conifere(graine=1, h=9., teintes=SAPIN, etages=13, large=.23, n=5200):
    r = np.random.default_rng(graine)
    f = Forme().ajoute(meche([(0, -.15, 0), (r.uniform(-.08, .08), h * .5, 0), (0, h * .93, 0)], .24, .012), "5d4433", .05)
    for i in range(5):
        a = i * 1.257 + r.uniform(-.3, .3)
        d = np.array([np.cos(a), 0, np.sin(a)])
        f.ajoute(meche([d * .1 + (0, .35, 0), d * .38 + (0, .02, 0), d * .6 + (0, -.12, 0)], .11, .03), "5d4433", .1)
    m = _teinte(f.maille(.04, 1600, ecorce(.022, 9, graine)), "3d2c22", "77583f", 4, graine)
    C, D, N, T, K, A = [], [], [], [], [], []
    for e in range(etages):
        t = e / (etages - 1)
        y = h * (.13 + .85 * t)
        R = h * large * (1 - t) ** .85 + .22
        nb = max(5, int(13 * (1 - t) + 4))
        for b in range(nb):
            a = b / nb * 2 * np.pi + e * 1.1 + r.uniform(-.15, .15)
            l = R * r.uniform(.8, 1.12)
            q = max(5, int(n * l / (etages * 9 * h * large * .55)))
            u = np.sort(r.uniform(.12, 1, q))
            d = np.array([np.cos(a), 0, np.sin(a)])
            lat = np.array([-d[2], 0, d[0]])
            tombe = -.26 * u - .22 * u ** 2 + .16 * u ** 4
            cote = r.uniform(-1, 1, q) * (1.08 - u) * .42 * l
            p = d * (u * l)[:, None] + lat * cote[:, None] + np.array([0, y, 0]) + np.outer(tombe * l, (0, 1, 0)) - np.outer(np.abs(cote) * .28, (0, 1, 0))
            C.append(p)
            D.append(d * .9 + lat * np.sign(cote)[:, None] * .75 + np.array([0, -.42, 0]) + r.normal(0, .12, (q, 3)))
            N.append(_u(d * .75 + lat * (cote / l)[:, None] + np.array([0, .75, 0])))
            K.append(.16 + .62 * u + .2 * r.uniform(-1, 1, q) + .1 * t)
            A.append(np.clip(.32 + .62 * u + .1 * t, 0, 1))
            T.append(np.full(q, .40 - .16 * t))
    q = 60                                   # la flèche
    u = r.uniform(0, 1, q)
    a = r.uniform(0, 6.283, q)
    d = np.stack([np.cos(a), np.zeros(q), np.sin(a)], 1)
    C.append(np.stack([np.zeros(q), h * (.90 + .12 * u), np.zeros(q)], 1) + d * (.10 * (1.1 - u))[:, None])
    D.append(d * .6 + np.array([0, .8, 0]))
    N.append(_u(d + np.array([0, .5, 0])))
    K.append(.6 + .4 * u)
    A.append(np.full(q, .95))
    T.append(np.full(q, .24))
    C, D, N, K, A, T = map(np.concatenate, (C, D, N, K, A, T))
    fo = feuilles(C, D, N, T * r.uniform(.8, 1.2, len(T)), melange(teintes, K), A, .02 + .03 * C[:, 1] / h, r, .5, .42, .45)
    return {"argile": _sol(m), "feuillage": fo}


def rocher(graine=1, t=(1.2, .8, 1.), teintes=("7c7a72", "aaa597"), mousse="66793a", facettes=11, pas=.035, tri=2600):
    """Bloc cassé en grands pans arrondis, strié, mousse sur le dessus."""
    r = np.random.default_rng(graine)
    t = np.array(t)
    pl = _u(r.normal(0, 1, (facettes, 3)) * (1, .8, 1))
    pd = r.uniform(.62, .92, facettes)

    def f(p):
        q = p / t
        d = np.linalg.norm(q, axis=1) - 1
        for a, b in zip(pl, pd):
            e = q @ a - b
            h = np.clip(.5 + .5 * (e - d) / .10, 0, 1)
            d = d + (e - d) * h + .10 * h * (1 - h)
        return d * t.min()
    a = Forme().ajoute((f, -t * 1.05, t * 1.05), teintes[0], 0)
    m = a.maille(pas * max(t) / 1.2, tri, lambda p: .045 * t.min() * nuage(p, 2.4 / t.min(), graine) + .016 * t.min() * nuage(p, 9 / t.min(), graine + 5))
    m["v"][:, 1] += t[1] * .42
    _teinte(m, *teintes, 1.4 / t.min(), graine, .55)
    c = np.clip(np.abs(bruit(m["v"], 3.4 / t.min(), graine + 9)) * 5, 0, 1)                 # fissures
    m["c"] *= (.62 + .38 * c)[:, None]
    if mousse:
        _mousse(m, mousse, .62, .9, graine)
    m["g"] = np.full(len(m["v"]), .22)
    return {"argile": _sol(m)}


def buisson(graine=1, t=1.0, teintes=HETRE, baies=None, n=1500):
    r = np.random.default_rng(graine)
    cs, fs = [], []
    nb = 6
    for i in range(nb):
        a = i * 2.4 + r.uniform(-.3, .3)
        q = 0 if i == 0 else r.uniform(.42, .62)
        s = r.uniform(.40, .56) * t * (1.15 if i == 0 else 1)
        co, fe = houppe((np.cos(a) * q * t, s * .78 + (.16 * t if i == 0 else 0), np.sin(a) * q * t), (s, s * .85, s), n // nb, .15 * t ** .5, teintes, r, graine * 10 + i, .02)
        cs.append(co)
        fs.append(fe)
    fo = assemble(*cs, *fs)
    k = fo["v"][:, 1] > .0
    fo["v"][~k, 1] = .0
    fo["ao"] *= np.clip(.4 + fo["v"][:, 1] / (.7 * t), .35, 1)
    out = {"feuillage": fo}
    if baies:
        v, l = [], []
        o = np.concatenate([x["v"][::4] for x in fs])
        nn = np.concatenate([x["n"][::4] for x in fs])
        for i in r.choice(len(o), 46, False):
            if o[i][1] < .15 * t:
                continue
            for k in range(3):
                l.append(_bille(o[i] + nn[i] * .05 + r.normal(0, .035, 3), .036 * t ** .5, baies))
        out["argile"] = assemble(*l)
        out["argile"]["s"] = np.full(len(out["argile"]["v"]), .02)
    return out


_ICO = None


def _bille(c, rr, couleur):
    global _ICO
    if _ICO is None:
        from scipy.spatial import ConvexHull
        k = np.arange(20) + .5
        ph, th = np.arccos(1 - 2 * k / 20), np.pi * (1 + 5 ** .5) * k
        d = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
        f = ConvexHull(d).simplices
        g = np.einsum("ij,ij->i", np.cross(d[f[:, 1]] - d[f[:, 0]], d[f[:, 2]] - d[f[:, 0]]), d[f[:, 0]]) < 0
        f[g] = f[g][:, ::-1]
        _ICO = (d, f)
    d, f = _ICO
    return {"v": np.asarray(c) + d * rr, "n": d.copy(), "f": f.copy(), "c": np.tile(rgb(couleur), (len(d), 1)) * (.75 + .25 * d[:, 1:2]),
            "g": np.full(len(d), .85), "ao": np.full(len(d), .95), "s": np.zeros(len(d))}


def touffe(graine=1, n=16, h=.42, largeur=.022, rayon=.16, courbe=.5, epi=None, etages=3):
    """Une touffe d'herbe : brins courbés. Leur couleur vient du sol (shader « herbe ») ; COLOR.r = clarté, UV.y = souplesse."""
    r = np.random.default_rng(graine)
    v, nn, f, c, s, g = [], [], [], [], [], []
    for i in range(n):
        a, q = r.uniform(0, 2 * np.pi), rayon * np.sqrt(r.uniform(0, 1))
        p = np.array([np.cos(a) * q, 0, np.sin(a) * q])
        b = r.uniform(0, 2 * np.pi)
        d = np.array([np.cos(b), 0, np.sin(b)]) * .6 + p / rayon * .6
        l = h * r.uniform(.55, 1.15)
        t = np.array([-np.sin(b), 0, np.cos(b)])
        k = r.uniform(.3, 1) * courbe
        o = len(v)
        for e in range(etages + 1):
            u = e / etages
            m = p + np.array([0, 1, 0]) * l * (u - .18 * k * u * u) + d * l * k * u ** 2
            w = largeur * (1 - u) ** .8 * (1 if e else .8)
            nor = _u(np.array([0, 1, 0]) + d * .25)
            pts = [m - t * w, m + t * w] if e < etages else [m]
            g += [0, 1] if e < etages else [.5]        # d'un bord à l'autre du brin : sa nervure
            for x in pts:
                v.append(x)
                nn.append(nor)
                c.append([.55 + (.45 if etages > 1 else .17) * u, r.uniform(0, 1) if e == 0 else c[o][1], 0])
                s.append(u ** 1.5)
        for e in range(etages):
            x = o + e * 2
            f += [[x, x + 1, x + 2]] if e == etages - 1 else [[x, x + 1, x + 3], [x, x + 3, x + 2]]
    n = len(v)
    return {"herbe": {"v": np.array(v), "n": np.array(nn), "f": np.array(f), "c": np.array(c), "g": np.array(g, float), "ao": np.ones(n), "s": np.array(s)}}


def fleurs(graine=1, couleur="e8e2d0", coeur="d9a93a", n=7, h=.32):
    r = np.random.default_rng(graine)
    tiges, p = [], []
    for i in range(n):
        a, q = r.uniform(0, 6.283), .22 * np.sqrt(r.uniform(0, 1))
        b = np.array([np.cos(a) * q, 0, np.sin(a) * q])
        l = h * r.uniform(.6, 1.1)
        t = b + (r.uniform(-.06, .06), l, r.uniform(-.06, .06))
        cen = np.array([b * (1 - u) + t * u for u in np.linspace(.12, .88, 4)])
        k = len(cen)
        tiges.append(feuilles(cen, np.tile(t - b, (k, 1)), r.normal(0, 1, (k, 3)) + (0, .5, 0), l * .36, np.tile(rgb("56752f"), (k, 1)), .8, .03, r, .2, .07))
        npt = 7
        an = np.arange(npt) / npt * 2 * np.pi
        up = _u(np.array([r.uniform(-.3, .3), 1, r.uniform(-.3, .3)]))
        x = _u(np.cross(up, (0, 0, 1.)))
        y = np.cross(up, x)
        d = x * np.cos(an)[:, None] + y * np.sin(an)[:, None]
        rr = .042
        p.append(feuilles(t + d * rr * .75 + up * .006, d + up * .25, np.tile(up, (npt, 1)), rr * 1.5, np.tile(rgb(couleur), (npt, 1)) * r.uniform(.85, 1.05, (npt, 1)), 1, .04, r, .2, .62, .62))
        b2 = _bille(t + up * .01, .0145, coeur)
        b2["s"][:] = .04
        p.append(b2)
    return {"feuillage": assemble(*tiges, *p)}
