"""Ce que laissent les gens et les événements : éboulis, front de taille, tessons, souche brûlée, cendres, éclats de
taille, corps enveloppé d'une peau. python traces.py dossier [noms]"""
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from village import *
from village import _r, _u, un_, V


def eboulis(L):
    r = _r(5)
    o = []
    for i in range([26, 14, 7][L]):
        a, q = i * 2.4, .78 * np.sqrt((i + .3) / 26 * [1, 1.8, 3.6][L])
        s = r.uniform(.05, .10) + .13 * max(0, 1 - q / .5) ** .8
        o.append(pierre((np.cos(a) * q, .03 + s * .55 + .16 * max(0, 1 - q / .4), np.sin(a) * q * .72), (s * 1.15, s * .8, s), L, i + 3, ("4d4943", "85806f")))
    return tout(*o)


def front_taille(L):
    r = _r(8)
    o = []
    for i in range([70, 32, 12][L]):
        a, q = i * 2.4, np.sqrt((i + .5) / [70, 32, 12][L])
        s = r.uniform(.10, .27) * (1.25 - .7 * q) * [1, 1.25, 1.8][L]
        o.append(pierre((np.cos(a) * q * 2.75, .05 + s * .35, np.sin(a) * q * 1.15), (s * 1.3, s * .65, s), min(2, L + (s < .09)), i, ("4f4a42", "88806f")))
    return tout(*o)


def tessons(L):
    o = []
    pot = ("6e3322", "a55a38", "c57e54")
    for i, (x, z, e, a, b, rx, ry) in enumerate(((-.13, .02, .24, .0, 2.3, -58, 20), (.14, -.08, .13, .4, 1.5, 78, 130), (.10, .15, .14, 1., 2.3, 96, 250), (-.06, -.20, .09, .2, 1.4, 88, 80), (.27, .06, .06, .1, 1.6, 95, 10))):
        rr = _r(i)
        ph = rr.uniform(0, 6, 3)

        def f(u, v, a=a, b=b, ph=ph):
            # un morceau de panse : bords cassés, pas droits
            t = a + (b - a) * (u + .13 * np.sin(v * 9 + ph[0]) * u ** 4 - .13 * np.sin(v * 7 + ph[1]) * (1 - u) ** 4)
            h = v + .16 * np.sin(u * 8 + ph[2]) * (1 - v) ** 4
            q = .72 + .28 * np.sin(h * 2.2 + .3)
            return np.stack([np.cos(t) * q, h * .95, np.sin(t) * q], 1) - A(np.cos((a + b) / 2) * .8, .5, np.sin((a + b) / 2) * .8)
        c = lambda p, u, v, g=i: melange(pot, np.clip(.55 + .4 * nuage(p, 3, g) - .35 * ((v > .80) & (v < .88)), 0, 1))
        m = nappe(f, [14, 7, 3][L], [10, 5, 2][L], c, .045, False, .3)
        m = poser(m, (0, 0, 0), (rx, ry, 0), e)
        o.append(poser(m, (x, -m["v"][:, 1].min() - .008, z)))
    return tout(*o)


def souche_calcinee(L):
    m = flore.souche(L, 4)["argile"]
    k = nuage(m["v"], 9, 2)
    # le bois brûlé se craquelle en carreaux luisants, un peu de cendre dessus
    q = m["v"]
    fente = np.minimum(np.abs(np.sin(q[:, 1] * 42 + 2 * k)), np.abs(np.sin(np.arctan2(q[:, 2], q[:, 0]) * 11 + 2 * k)))
    m["c"] = melange(("0d0b0a", "231e1b", "3d3631"), np.clip(.5 + .4 * k, 0, 1)) * (.45 + .55 * np.clip(fente * 4, 0, 1))[:, None]
    haut = np.clip((m["n"][:, 1] - .6) * 2.5, 0, 1) * np.clip(.4 + .8 * nuage(q, 14, 5), 0, 1) * .6
    m["c"] = m["c"] * (1 - haut)[:, None] + (rgb("8d8882") * haut[:, None])
    m["g"] = .42 * np.clip(fente * 3, 0, 1)
    return tout(m, *[rondin((np.cos(a) * .32, .03, np.sin(a) * .30), (np.cos(a + .5) * .60, .03, np.sin(a + .5) * .55), .024, .016, L, i, ("100d0c", "37302b"), .06, "4b443e") for i, a in enumerate((.4, 2.6, 4.7))][:3 - L])


def arbre_calcine(L, chaud=False):
    """Ce qui reste debout d'un arbre brûlé (Axel, 1er janvier : « un arbre qui a fini de brûler devient un feu de camp, c'est
    pas normal ») : le tronc noirci, ses moignons, la cendre et les branches tombées ; chaud : la braise couve encore."""
    m = flore.mort(L, 6, 4.6, tronc=.30, nb=6, fin=0)["argile"]
    m.pop("uv2", None)
    _, c = connected_components(coo_matrix((np.ones(m["f"].size), (m["f"].ravel(), np.roll(m["f"], 1, 1).ravel())), shape=[len(m["v"])] * 2))
    m["f"] = m["f"][np.isin(c[m["f"][:, 0]], np.nonzero(np.bincount(c) > .05 * len(c))[0])]
    q = m["v"]
    m["c"] = melange(("0a0807", "171310", "2a2420"), np.clip(.45 + .45 * nuage(q, 5, 2), 0, 1))
    cendre = np.clip((m["n"][:, 1] - .35) * 2, 0, 1) * np.clip(.3 + .9 * nuage(q, 9, 5), 0, 1) * .55
    m["c"] = m["c"] * (1 - cendre)[:, None] + rgb("86817b") * cendre[:, None]
    m["g"] = np.full(len(q), .22)
    flore.ecorcer(m, "calcine", 2.2)
    if chaud:
        m["uv2"][:, 0] -= .001
    s = terre(1.05, .95, L, 11, .05, ("6f6b66", "b9b3ab"))
    s["c"] = melange(("1a1715", "4b4641", "8f8982"), np.clip(.45 + .5 * nuage(s["v"], 5, 3), 0, 1))
    s["g"][:] = .02
    o = [m, s]
    for i in range([7, 5, 3][L]):
        t = i * 2.4 + .5
        u = t + [.9, -.7, 1.3][i % 3]
        o.append(rondin((np.cos(t) * .48, .06, np.sin(t) * .44), (np.cos(u) * (.95 + .12 * (i % 3)), .05, np.sin(u) * .9), .045 - .003 * i, .02, L, i, ("0c0a09", "332c27"), .10, "56504a"))
    o += eclats(L, 12, 9, .9, .045, ("100e0d", "3a332e"), .35, .03)
    if chaud:
        r = _r(3)
        for i in range([30, 16, 7][L]):
            t, q_ = i * 2.4, .36 + .62 * np.sqrt((i + .5) / [30, 16, 7][L])
            e = r.uniform(.010, .026) * [1, 1.3, 1.9][L]
            o.append(_braise((np.cos(t) * q_, .05 * (1.3 - q_), np.sin(t) * q_ * .9), (e * 1.3, e, e), r))
    for x in o:
        x.setdefault("uv2", np.zeros((len(x["v"]), 2)))
    return tout(*o)


def _braise(p, s, r):
    """Un tison qui luit (UV2.x = -305 : la matière l'éclaire d'elle-même)."""
    b = flore._bille(np.asarray(p, float), 1., "ff6a1c")
    b["v"] = np.asarray(p) + (b["v"] - np.asarray(p)) * s
    b["c"] = b["c"] * r.uniform(.10, .45)
    b["uv2"] = np.tile([-305., 0.], (len(b["v"]), 1))
    return b


def cendres(L):
    m = terre(.62, .48, L, 11, .075, ("8d8a86", "d0ccc4"))
    n = nuage(m["v"], 7, 3)
    m["c"] = melange(("35312e", "68645f", "95908a"), np.clip(.55 + .5 * n - .25 * (np.hypot(m["v"][:, 0], m["v"][:, 2]) > .5), 0, 1))
    m["g"][:] = .02
    o = [m]
    for i, (a, b) in enumerate((((-.50, .07, -.16), (-.05, .11, .05)), ((.10, .10, .02), (.50, .06, -.20)), ((-.20, .07, .28), (.16, .12, .10)), ((.05, .11, -.05), (-.14, .07, -.32)), ((.22, .08, .16), (.44, .05, .26)))[:[5, 4, 3][L]]):
        o.append(rondin(a, b, .040, .024, L, i, ("0e0b0a", "3b332d"), .08, "6b625a"))
    return tout(*o, *eclats(L, 6, 14, .52, .030, ("12100f", "3a332e"), .35, .035))


def eclats_debitage(L):
    r = _r(3)
    o = []
    for i in range([17, 9, 4][L]):
        a, q = i * 2.4, .40 * np.sqrt((i + .4) / 17 * [1, 1.8, 4][L])
        s = r.uniform(.035, .085) * (1.5 if i % 6 == 0 else 1)
        # une lame de silex : longue, mince, une arête au milieu, le tranchant clair
        k = r.uniform(.38, .6)
        n = [9, 6, 4][L]
        t = np.linspace(0, 2 * np.pi, n, endpoint=False) + r.uniform(0, 1)
        q_ = 1 + r.uniform(-.22, .16, n)
        bord = np.stack([np.cos(t) * q_ * s, np.zeros(n), np.sin(t) * q_ * s * k * (1 - .45 * np.cos(t))], 1)
        ar = [A(-.45 * s, .20 * s, r.uniform(-.1, .1) * s), A(.40 * s, .13 * s, r.uniform(-.06, .06) * s)]
        haut_ = [ar[0] if np.cos(x) < 0 else ar[1] for x in t]
        v, c = [], []
        sombre, clair = (rgb("4a433e"), rgb("9b9085")) if i % 5 != 1 else (rgb("a89c86"), rgb("dcd2bc"))
        for j in range(n):
            g = (j + 1) % n
            for tri, z in (((haut_[j], bord[g], bord[j]), 0), ((haut_[j], haut_[g], bord[g]), 0)):
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) > 1e-9:
                    v += tri
                    e = r.uniform(.7, 1.25)
                    c += [(clair if abs(p_[1]) < 1e-6 else sombre) * e for p_ in tri]
        v, c = np.array(v), np.array(c)
        f = np.arange(len(v)).reshape(-1, 3)
        nn = _u(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]))
        retourne = nn[:, 1] < 0
        f[retourne] = f[retourne][:, ::-1]
        nn[retourne] *= -1
        m = {"v": v, "f": f, "n": np.repeat(nn, 3, 0), "c": c, "g": np.full(len(v), .15 if i % 5 == 1 else .8), "ao": np.ones(len(v))}
        o.append(poser(m, (np.cos(a) * q, s * .16 + .008, np.sin(a) * q * .8), (r.uniform(-14, 14), r.uniform(0, 360), r.uniform(-14, 14))))
    return tout(*o)


def corps(L):
    """Un des nôtres, couché, enveloppé dans une peau liée ; quelques fleurs posées dessus."""
    from argile import Forme, oeuf, fuseau
    f = Forme()
    f.ajoute(oeuf((-.70, .15, 0), (.17, .14, .14)), "7a5436", .05)
    f.ajoute(fuseau((-.46, .17, 0), (.10, .16, 0), .19, .17), "7a5436", .10)
    f.ajoute(fuseau((.10, .14, .05), (.82, .10, .04), .13, .075), "7a5436", .10)
    f.ajoute(fuseau((.10, .14, -.05), (.82, .10, -.04), .13, .075), "7a5436", .10)
    f.ajoute(oeuf((.90, .11, 0), (.09, .12, .11)), "7a5436", .06)
    liens = (-.55, -.18, .22, .60)
    m = f.maille([.02, .035, .06][L], [2600, 700, 160][L], lambda p: .012 * nuage(p * (1, 3, 3), 6, 3) - .022 * sum(np.exp(-((p[:, 0] - x) / .03) ** 2) for x in liens))
    m["c"] = pelage(4)(m["v"], 0, 0) * m["ao"][:, None]
    o = [m]
    if L < 2:
        for x in liens:
            k = np.abs(m["v"][:, 0] - x) < .05
            c = m["v"][k].mean(0)
            e = (np.ptp(m["v"][k], axis=0) / 2) if k.any() else A(.1, .1, .1)
            t = np.linspace(0, 2 * np.pi, 20)
            o.append(corde(np.stack([np.full(20, x), (m["v"][k][:, 1].min() + e[1]) + np.sin(t) * e[1] * .97, c[2] + np.cos(t) * e[2] * .97], 1), .013, L))
    return tout(*o)


TRACES = {"eboulis": (eboulis, {}), "front_taille": (front_taille, {}), "tessons": (tessons, {}), "souche_calcinee": (souche_calcinee, {}), "arbre_calcine": (arbre_calcine, {}), "braises_arbre": (arbre_calcine, V(chaud=True)),
          "cendres": (cendres, {}), "eclats_debitage": (eclats_debitage, {}), "corps": (corps, {})}


def un(a):
    return un_(a, TRACES)


if __name__ == "__main__":
    main(TRACES, un)
