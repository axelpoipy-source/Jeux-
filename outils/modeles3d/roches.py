"""Les grandes roches en 3D : entrées de grotte, blocs et craies à casser, flancs à minerais. python roches.py dossier [noms]"""
from prehistoire import *
from prehistoire import _r, un as un_
from argile import _v
from nature import _u, _teinte, _sol, _mousse


def pan(c, t, graine, facettes=11, plat=.10):
    """Un bloc cassé : une boule coupée de plans, demi-tailles t, au point c."""
    r = np.random.default_rng(graine)
    c, t = _v(c), _v(t)
    pl = _u(r.normal(0, 1, (facettes, 3)) * (1, .7, 1))
    pd = r.uniform(.60, .88, facettes)

    def f(p):
        q = (p - c) / t
        d = np.linalg.norm(q, axis=1) - 1
        for a, b in zip(pl, pd):
            e = q @ a - b
            h = np.clip(.5 + .5 * (e - d) / plat, 0, 1)
            d = d + (e - d) * h + plat * h * (1 - h)
        return d * t.min()
    return f, c - t * 1.1, c + t * 1.1


def caisse(c, t, rot=0., rond=.06):
    c, t = _v(c), _v(t)
    co, si = np.cos(rot), np.sin(rot)

    def f(p):
        q = p - c
        q = np.stack([q[:, 0] * co - q[:, 2] * si, q[:, 1], q[:, 0] * si + q[:, 2] * co], 1)
        e = np.abs(q) - t + rond
        return np.linalg.norm(np.maximum(e, 0), axis=1) + np.minimum(e.max(1), 0) - rond
    R = np.array([abs(co) * t[0] + abs(si) * t[2], t[1], abs(si) * t[0] + abs(co) * t[2]])
    return f, c - R, c + R


def orgue(x, z, r, h, tour_=0., penche=0.):
    """Une colonne de basalte, à six pans."""
    a = np.arange(6) / 6 * 2 * np.pi + tour_
    nx = np.stack([np.cos(a), np.sin(a)], 1)

    def f(p):
        q = np.stack([p[:, 0] - x - penche * p[:, 1], p[:, 2] - z], 1)
        return np.maximum((q @ nx.T).max(1) - r, p[:, 1] - h - .25 * r * np.sin(p[:, 0] * 9 + x * 7))
    return f, _v((x - r * 1.2 - abs(penche) * h, -.3, z - r * 1.2)), _v((x + r * 1.2 + abs(penche) * h, h + .1, z + r * 1.2))


def finir(F, L, teintes, graine, ech=1.3, strates=0., veine=None, mousse="66793a", pas=.055, tri=5200, creux=.5, rel=1.):
    """Le relief, la couleur, les bancs, la veine de minerai, la mousse."""
    def relief(p):
        z = .05 * nuage(p, 1.6, graine) + .02 * nuage(p, 6, graine + 5)
        if strates:
            y = p[:, 1] / strates + .35 * nuage(p, .7, graine + 2)
            z = z * .5 + .045 * (np.abs(y - np.floor(y) - .5) * 2) ** 3 * -1
        return z * rel
    m = F.maille(pas, tri, relief)
    noir = m["c"].copy()
    fond = noir.sum(1) < .03                       # l'intérieur d'une grotte garde son noir
    _teinte(m, *teintes, ech, graine, creux)
    p = m["v"]
    if strates:
        y = p[:, 1] / strates + .35 * nuage(p, .7, graine + 2)
        m["c"] *= (.72 + .5 * (.5 + .5 * np.sin(np.floor(y) * 2.4)) - .25 * (np.abs(y - np.round(y)) < .10))[:, None]
    m["c"] *= (.60 + .40 * np.clip(np.abs(bruit(p, 1.7, graine + 9)) * 7, 0, 1))[:, None]
    m["g"] = np.full(len(p), .22)
    if veine:
        for coul, freq, large, lustre in veine:
            q = np.abs(nuage(p * (1, 1.6, 1), freq, graine + int(freq * 10), 2))
            k = np.clip((large - q) / (large * .35), 0, 1) * ~fond
            m["c"] += (rgb(coul) * (1 + .5 * bruit(p, 14, 3))[:, None] - m["c"]) * k[:, None]
            m["g"] += (lustre - m["g"]) * k
    if mousse:
        _mousse(m, mousse, .72, .85, graine)
    m["c"][fond] = noir[fond]
    m = _sol(m)
    return allege(m, [tri, 1300, 380][L])


def pied(L, graine, rx, rz, n, t, teintes, avant=.4):
    """Les éboulis au pied."""
    r = _r(graine)
    o = []
    for i in range(max(2, int(n * [1, .6, .25][L]))):
        a = r.uniform(-.25, np.pi + .25)
        s = t * r.uniform(.4, 1.1)
        k = r.uniform(.98, 1.18)
        o.append(pierre((np.cos(a) * rx * k, s * .35, np.sin(a) * rz * k + avant * .1), (s, s * .75, s * .9), min(2, L + 1), i + graine, teintes))
    return o


def lierre(L, graine, lignes):
    """Du lierre qui pend : lignes (départ, longueur)."""
    r = _r(graine)
    o = []
    for (p, l) in lignes:
        n = int(l * [46, 20, 8][L])
        t = np.linspace(0, 1, n)
        q = np.array(p) + np.stack([.12 * np.sin(t * 5 + p[0] * 9) + r.normal(0, .07, n), -t * l, .05 + r.uniform(0, .07, n)], 1)
        c = melange(("24391c", "3f6129", "6d8c3c"), r.uniform(0, 1, n))
        o.append(feuilles(q, _u(np.c_[r.normal(0, .5, n), -np.ones(n), r.uniform(.1, .7, n)]), np.tile((0., .3, 1.), (n, 1)), r.uniform(.13, .22, n) * [1, 1.4, 2.2][L], c, np.ones(n), np.zeros(n), r, .25, 1.0, sorte="f_lierre"))
    return o


GRANIT, CALC, GRES, BASALTE, CRAIE = ("6a675f", "a8a295"), ("8d8677", "cfc7b0"), ("96703e", "d3ac6a"), ("2f343f", "667080"), ("bfb08c", "f0e8d2")


def grotte(L, graine=1, teintes=GRANIT):
    """Une bouche de roche où l'on entre debout : gros blocs entassés, couloir noir, mousse et lierre."""
    r = _r(graine * 7)
    F = Forme()
    c = teintes[0]
    for i, (x, y, z, a, b, d) in enumerate([(-1.45, .75, .10, .95, 1.25, 1.05), (1.45, .70, .05, .95, 1.2, 1.1), (0, 2.45, -.05, 1.75, .85, 1.15), (0, 1.2, -1.2, 1.9, 1.9, .95),
                                            (-1.0, 2.0, -.35, .95, .95, 1.0), (1.05, 1.95, -.3, .95, .9, 1.0), (.2 * r.choice([-1, 1]), 3.0, -.5, 1.05, .62, .9)]):
        j = r.uniform(-.12, .12, 3)
        F.ajoute(pan((x + j[0], y + j[1], z + j[2]), (a * r.uniform(.92, 1.1), b * r.uniform(.92, 1.08), d), graine * 20 + i), c, .07)
    F.creuse(meche([(0, .35, 1.6), (0, .45, .6), (.05, .5, -.5)], .62, .50), "000000", .05)      # le bas du couloir
    F.creuse(meche([(0, 1.15, 1.6), (0, 1.15, .6), (.05, 1.0, -.55)], .60, .45), "000000", .05)
    m = finir(F, L, teintes, graine, pas=.06, tri=5600)
    k = np.clip((m["v"][:, 2] - .25) / .8, 0, 1) * (np.abs(m["v"][:, 0]) < .75) * (m["v"][:, 1] < 1.85)   # la lumière entre un peu
    m["c"] = np.maximum(m["c"], rgb(c) * (.35 * k)[:, None] * (m["c"].sum(1) < .03)[:, None])
    o = [m, poser(terre(.62, .75, L, graine, .02), (0, 0, .85))] + pied(L, graine, 2.15, 1.25, 11, .26, teintes)
    f = lierre(L, graine, [((x, 2.45 + .5 * np.cos(x), .98 - .12 * abs(x)), r.uniform(.5, 1.25)) for x in r.permutation(np.linspace(-1.6, 1.6, 9))[:6]])
    return {"argile": tout(*o), "feuillage": assemble(*f)}


def bloc_(L, graine, t, teintes, genre="", **k):
    F = Forme()
    c = teintes[0]
    x, y, z = t
    if genre == "strates":
        for i in range(4):
            F.ajoute(caisse(((i % 2 - .5) * .12 * x, y * (.12 + .25 * i), 0), (x * (1 - .06 * i), y * .15, z * (1 - .08 * i)), (i % 3 - 1) * .10), c, .02)
    elif genre == "orgues":
        r = _r(graine)
        s = .19
        for i in range(-6, 7):
            for j in range(-5, 6):
                a, b = (i + .5 * (j % 2)) * s * 1.8, j * s * 1.56
                q = (a / x) ** 2 + (b / z) ** 2
                if q < 1:
                    F.ajoute(orgue(a, b, s * .88, y * np.clip((1.12 - q * .75) * r.uniform(.72, 1.08), .2, 1.2), 0., .03), c, .006)
    else:
        F.ajoute(pan((0, y * .42, 0), (x, y * .72, z), graine), c)
        F.ajoute(pan((-x * .45, y * .25, z * .15), (x * .6, y * .5, z * .8), graine + 1), c, .05)
        F.ajoute(pan((x * .5, y * .22, .05), (x * .55, y * .45, z * .85), graine + 2), c, .05)
    m = finir(F, L, teintes, graine, **dict(dict(pas=.045, tri=2600, rel=.5 if genre == "orgues" else 1.), **k))
    return tout(m, *pied(L, graine, x * .98, z * .95, 5, .13, teintes))


def craie(L, graine, t):
    """La craie blanche et ses rognons de silex noirs."""
    m = bloc_(L, graine, t, CRAIE, "", mousse="8a9a4c", strates=.42)
    r = _r(graine)
    o = [m]
    v = np.flatnonzero((m["n"][:, 2] > .35) & (m["v"][:, 1] > .12))
    for i in range([9, 5, 0][L]):
        p = m["v"][v[r.integers(len(v))]]
        s = r.uniform(.05, .10)
        o.append(pierre(p, (s * 1.3, s * .8, s), min(2, L + 1), i, ("26221f", "5d564f")))
    return tout(*o)


def flanc(L, graine, t, teintes, genre="", veine=None, **k):
    """Un pan de montagne à miner : haut derrière, il descend vers la droite."""
    r = _r(graine)
    x, y, z = t
    F = Forme()
    c = teintes[0]
    if genre == "orgues":
        s = .27
        for i in range(-8, 9):
            for j in range(-5, 6):
                a, b = (i + .5 * (j % 2)) * s * 1.8, j * s * 1.56
                if (a / x) ** 4 + (b / z) ** 2 < 1:
                    F.ajoute(orgue(a, b, s * .88, y * np.clip((.95 - .28 * a / x - .35 * max(0, b / z) - .25 * (a / x) ** 4) * r.uniform(.82, 1.08), .15, 1.05)), c, .006)
        k = dict(dict(rel=.5), **k)
    elif genre == "strates":
        for i in range(6):
            F.ajoute(caisse((-.10 * i * x * .5, y * (.08 + .165 * i), -.08 * i), (x * (1 - .085 * i), y * .10, z * (1 - .06 * i)), (i % 3 - 1) * .06), c, .02)
    else:
        for i in range(8):
            u = i / 7 * 2 - 1
            h = y * (.98 - .33 * u - .22 * u * u) * r.uniform(.85, 1.08)
            F.ajoute(pan((u * x * .72, h * .42, r.uniform(-.25, .15) * z), (x * .42, h * .68, z * r.uniform(.75, .95)), graine * 9 + i), c, .06)
    m = finir(F, L, teintes, graine, veine=veine, **dict(dict(pas=.06, tri=5200), **k))
    o = [m] + pied(L, graine, x * .97, z * .95, 12, .20, teintes)
    if veine and L < 2:                                # des morceaux de minerai tombés au pied : on sait ce qu'on trouve là
        for i in range([7, 4][L]):
            a = r.uniform(.3, np.pi - .3)
            s = r.uniform(.06, .12)
            q = pierre((np.cos(a) * x * 1.05, s * .4, np.sin(a) * z * 1.12), (s, s * .8, s), 1, 40 + i, (veine[-1][0], veine[0][0]))
            q["g"][:] = veine[0][3]
            o.append(q)
    return tout(*o)


ROCHES = {
    "grotte": (grotte, V(graine=1)), "grotte2": (grotte, V(graine=2)), "grotte3": (grotte, V(graine=3, teintes=CALC)), "grotte4": (grotte, V(graine=5)),
    "bloc_granite": (bloc_, V(graine=1, t=(.92, 1.3, .7), teintes=GRANIT)), "bloc_gres": (bloc_, V(graine=2, t=(1.2, .8, .75), teintes=GRES, genre="strates")),
    "bloc_basalte": (bloc_, V(graine=3, t=(.8, 1.7, .65), teintes=BASALTE, genre="orgues")), "bloc_calcaire": (bloc_, V(graine=4, t=(1.05, 1.25, .75), teintes=CALC, strates=.38)),
    "craie_ronde": (craie, V(graine=1, t=(.95, 1.15, .75))), "craie_petite": (craie, V(graine=2, t=(.6, .85, .5))), "craie_eboulee": (craie, V(graine=3, t=(1.35, 1.3, .8))),
    "flanc_gris": (flanc, V(graine=1, t=(1.95, 2.4, 1.1), teintes=GRANIT)), "flanc_sombre": (flanc, V(graine=2, t=(1.75, 2.9, 1.0), teintes=BASALTE, genre="orgues")),
    "flanc_gres": (flanc, V(graine=3, t=(2.2, 1.7, 1.1), teintes=GRES, genre="strates")),
    "flanc_cuivre": (flanc, V(graine=4, t=(1.75, 2.8, 1.05), teintes=("4c4f55", "858a8a"), veine=[("3f8a74", .55, .16, .5), ("9a5f42", 1.1, .09, .8)])),
    "flanc_etain": (flanc, V(graine=5, t=(1.75, 2.8, 1.05), teintes=("8a857b", "c2bbae"), veine=[("1f1c1d", 1.3, .10, .95), ("f0ece2", .6, .06, .6)])),
    "flanc_fer": (flanc, V(graine=6, t=(1.75, 2.8, 1.05), teintes=("5a4238", "93705a"), veine=[("7c3a28", .5, .24, .3), ("3a2a2c", 1.0, .09, .8)])),
    "flanc_or": (flanc, V(graine=7, t=(1.75, 2.8, 1.05), teintes=("6f6b66", "a39d94"), veine=[("f2efe6", .5, .15, .6), ("e8b02e", .52, .035, 1.)])),
    "flanc_argent": (flanc, V(graine=8, t=(1.75, 2.8, 1.05), teintes=("7a6a4e", "b39d74"), veine=[("e4e6ea", .7, .08, 1.), ("4a4a55", 1.1, .07, .9)])),
    "flanc_houille": (flanc, V(graine=9, t=(1.9, 2.5, 1.15), teintes=("5c5a57", "938f88"), genre="strates", veine=[("141316", .45, .15, .9)])),
}


def un(a):
    return un_(a, ROCHES)


if __name__ == "__main__":
    main(ROCHES, un)
