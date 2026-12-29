"""Le premier camp : foyer de pierres et bûches, abri de branches couvert de feuilles, bois, silex."""
import numpy as np
from argile import *
from nature import feuilles, rocher, melange, ecorce, _teinte, _sol, _u, _mousse


def buche(f, a, b, ra, rb, teinte="6b4f38", k=.01):
    f.ajoute(fuseau(a, b, ra, rb), teinte, k)
    return f


def _bouts(m, segs, teinte="c9a673"):
    """Le bout scié ou cassé d'une branche montre son bois clair."""
    for a, b, r in segs:
        for p, q in ((a, b), (b, a)):
            p, q = np.array(p, float), np.array(q, float)
            d = (p - q) / np.linalg.norm(p - q)
            e = (m["v"] - p) @ d
            k = (e > r * .45) & (np.linalg.norm(m["v"] - p, axis=1) < r * 1.6)
            m["c"][k] = rgb(teinte) * (.8 + .4 * np.random.default_rng(1).uniform(0, 1, k.sum()))[:, None]
    return m


def foyer(graine=1):
    r = np.random.default_rng(graine)
    ms = []
    n = 11
    for i in range(n):
        a = i / n * 2 * np.pi + r.uniform(-.08, .08)
        s = r.uniform(.125, .175)
        p = rocher(graine * 20 + i, (s * 1.15, s * .85, s), ("6f6c66", "9d978a"), None, 8, .016, 420)["argile"]
        m = tourner(0, r.uniform(0, 360), 0)
        p["v"], p["n"] = p["v"] @ m.T, p["n"] @ m.T
        p["v"] += (np.cos(a) * .52, -.03, np.sin(a) * .52)
        k = np.clip(1.25 - np.linalg.norm(p["v"] * (1, 0, 1), axis=1) / .5, 0, .8)        # noircies du côté du feu
        p["c"] *= (1 - k)[:, None]
        ms.append(p)
    f = Forme()
    segs = []
    for i in range(6):
        a = i / 6 * 2 * np.pi + r.uniform(-.2, .2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        A, B = d * .40 + (0, .05, 0), d * -.04 + (0, .36 + r.uniform(0, .06), 0)
        buche(f, A, B, .052, .040)
        segs.append((A, B, .05))
    b = f.maille(.011, 2600, ecorce(.008, 22, 3))
    _teinte(b, "3d2b1e", "7a5a3f", 9, 2)
    _bouts(b, segs)
    h = np.clip((b["v"][:, 1] - .12) / .16, 0, 1)
    b["c"] = b["c"] * (1 - h * .93)[:, None]
    ms.append(b)
    cendre = Forme().ajoute(oeuf((0, -.01, 0), (.46, .075, .46)), "4b4642", 0).maille(.03, 500, lambda p: .02 * nuage(p, 9, 4))
    cendre["c"] = melange(["2b2523", "8a847c"], .5 + .5 * nuage(cendre["v"], 12, 5))
    ms.append(cendre)
    return {"argile": assemble(*[dict(m, s=np.zeros(len(m["v"]))) for m in ms])}


def abri(graine=2, larg=2.3, prof=2.5, haut=1.85):
    """Deux pentes de branches sur une faîtière, couvertes de fougères et de feuilles ; l'ouverture regarde +z."""
    r = np.random.default_rng(graine)
    f, segs = Forme(), []

    def br(a, b, ra, rb):
        m = (np.array(a, float) + np.array(b, float)) / 2 + r.uniform(-.04, .04, 3)
        f.ajoute(meche([a, m, b], ra, rb), "7a5b40", .015)
        segs.append((a, b, ra))
    w, d = larg / 2, prof / 2
    for z in (d, -d):                                       # fourches
        for s in (-1, 1):
            br((s * w * 1.02, -.12, z + .05), (-s * .20, haut + .30, z), .062, .045)
    br((0, haut + .02, d + .42), (.03, haut - .04, -d - .35), .068, .052)
    for s in (-1, 1):                                       # chevrons et lattes
        for i in range(7):
            z = -d + (i + .5) / 7 * prof + r.uniform(-.05, .05)
            br((s * w * 1.03, -.08, z), (s * -.10, haut + r.uniform(.06, .22), z + r.uniform(-.06, .06)), .036, .024)
        for y in (.45, .95, 1.4):
            q = 1 - y / haut
            br((s * (w * q + .05), y, d + .16), (s * (w * q + .05), y + r.uniform(-.04, .04), -d - .1), .026, .02)
    for i in range(6):                                      # le fond est fermé de branches
        x = -w * .8 + i / 5 * w * 1.6
        br((x, -.1, -d - .02), (x * .3, haut * (1 - abs(x) / w * .55) + .05, -d), .035, .022)
    b = f.maille(.02, 9000, ecorce(.008, 16, 5))
    _teinte(b, "46321f", "94714e", 6, 3)
    _bouts(b, segs)
    b["s"] = np.zeros(len(b["v"]))
    for y in (haut + .02,):                                     # ligatures
        for z in (d, -d):
            l = Forme()
            for k in range(4):
                a = np.linspace(0, 2 * np.pi, 15)
                l.ajoute(meche([(np.cos(x) * .085, y + .02 + np.sin(x) * .085, z - .05 + k * .032 + .02 * np.cos(x)) for x in a], .014, .014), "c2a36c", .003)
            q = l.maille(.008, 900)
            q["s"] = np.zeros(len(q["v"]))
            b = assemble(b, q)
    # couverture : rangs de feuilles et de fougères du bas vers le haut, comme des tuiles
    cs = []
    pente = np.arctan2(haut, w)
    for s in (-1, 1):
        n = 2300
        u, z = r.uniform(0, 1, n) ** .92, r.uniform(-d - .12, d + .10, n)
        bord = .06 * np.sin(z * 9) + .05 * np.sin(z * 23)
        u = np.clip(u, .03 + np.abs(bord) * .6, 1)
        nor = np.array([s * np.sin(pente), np.cos(pente), 0])
        c = np.stack([s * w * 1.04 * (1 - u), haut * u + .02, z], 1) + nor * r.uniform(.035, .12, n)[:, None]
        dirs = np.array([s * np.cos(pente), -np.sin(pente), 0]) + r.normal(0, .33, (n, 3)) + nor * .18
        e = nuage(c, 1.3, graine + s)
        t = np.clip(.45 + .5 * e + r.normal(0, .16, n), 0, 1)
        col = melange(["3c3a1c", "5f6a2a", "8a8038", "a9793a", "7d4c26"], t) * (.8 + .35 * u)[:, None]
        cs.append(feuilles(c, dirs, np.tile(nor, (n, 1)), r.uniform(.16, .30, n), col, .55 + .4 * u, .004, r, .5, .75, sorte="f_chene"))
        # dessous sombre, pour qu'on ne voie pas le jour
        p = np.array([[s * w * 1.0, .02, -d], [s * w * 1.0, .02, d], [0, haut, d], [0, haut, -d]]) + nor * .03
        for k, fl in ((1, [[0, 1, 2], [0, 2, 3]]), (-1, [[0, 2, 1], [0, 3, 2]])):
            cs.append({"v": p - nor * .004 * (k < 0), "n": np.tile(nor * k, (4, 1)), "f": np.array(fl if s < 0 else [x[::-1] for x in fl]), "c": np.tile(rgb("3a3118"), (4, 1)),
                       "g": np.zeros(4), "ao": np.full(4, .5), "s": np.zeros(4)})
    n = 500
    x = r.uniform(-1, 1, n)
    y = r.uniform(0, 1, n) * (1 - np.abs(x))
    cs.append(feuilles(np.stack([x * w, y * haut, np.full(n, -d - .05)], 1), np.array([0, -1, 0]) + r.normal(0, .35, (n, 3)), np.tile([0, .25, -1.], (n, 1)), .24,
                       melange(["3c3a1c", "6b6a2c", "8c6a34"], r.uniform(0, 1, n)), .6, .004, r, sorte="f_ovale"))
    # litière au sol, à l'entrée
    n = 260
    a, q = r.uniform(0, 6.283, n), np.sqrt(r.uniform(0, 1, n))
    p = np.stack([np.cos(a) * q * w * 1.25, r.uniform(.01, .05, n), np.sin(a) * q * d * 1.35], 1)
    cs.append(feuilles(p, np.stack([np.cos(a * 7), np.zeros(n), np.sin(a * 7)], 1), np.tile([0, 1., 0], (n, 1)) + r.normal(0, .2, (n, 3)), .15,
                       melange(["8a5a2c", "a9793a", "6b6a2c"], r.uniform(0, 1, n)), .8, 0, r, sorte="f_chene"))
    return {"argile": _sol(b), "aiguilles": assemble(*cs)}          # la couverture ne tombe pas en automne


def fagot(graine=3):
    r = np.random.default_rng(graine)
    f, segs = Forme(), []
    for i in range(9):
        y = .07 + (i > 4) * .12 + (i > 7) * .11
        x = (i % 5 - 2 + (i > 4) * .5) * .13
        a, b = (x, y, -.55 + r.uniform(-.1, .1)), (x + r.uniform(-.08, .08), y + .01, .55 + r.uniform(-.1, .1))
        buche(f, a, b, .062, .05, k=.004)
        segs.append((a, b, .058))
    m = f.maille(.013, 3000, ecorce(.007, 18, 8))
    return {"argile": _sol(_bouts(_teinte(m, "46321f", "8d6b4a", 6, 3), segs))}
