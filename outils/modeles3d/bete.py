"""Les bêtes à quatre pattes, d'après des mesures : même argile, même squelette, mêmes allures."""
import numpy as np
from argile import *
from argile import _v
from nature import _u, melange


CERF = dict(garrot=1.25, long=1.32, poitrail=.235, ventre=.20, croupe=.215, cou=(.62, .41), rcou=(.170, .108), tete=.40, rtete=.098, museau=.041,
            patte=(.085, .042, .030), sabot=.036, queue=.14, oreille=.17, dos="5f3820", flanc="8d5830", bas="d8bd93", patte_c="5c3a24", nez="2a1c18",
            crins="4a2c1b", bois=1)


def construire(t, tri=1.0):
    f = Forme()
    G, Lg = t["garrot"], t["long"]
    zE, zH = Lg * .40, -Lg * .42                                   # épaules, hanches
    yp, yv, yc = G - t["poitrail"], G - t["ventre"] - .02, G - t["croupe"] - .01
    d, fl, b = t["dos"], t["flanc"], t["bas"]
    f.ajoute(oeuf((0, yp - .02, zE - .04), (t["poitrail"] * .80, t["poitrail"] * 1.10, .34)), fl, .02)
    f.ajoute(oeuf((0, yv - .02, 0), (t["ventre"] * .92, t["ventre"] * 1.0, .46)), fl, .1)
    f.ajoute(oeuf((0, yc, zH + .05), (t["croupe"] * .84, t["croupe"] * 1.02, .29)), fl, .1)
    f.ajoute(fuseau((0, G - .055, zE), (0, G - .05, zH + .08), .06, .06), d, .07)
    cb = np.array([0, G - .12, zE + .10])
    ct = cb + (0, t["cou"][1], t["cou"][0] * .62)
    f.ajoute(fuseau(cb, ct, *t["rcou"]), fl, .10)
    f.ajoute(fuseau(cb + (0, -.12, .06), (cb + ct) / 2 + (0, -.05, .05), t["rcou"][0] * .8, t["rcou"][1] * .9), t["crins"], .08)
    # tête
    dt = _u(np.array([0, -.42, 1.]))
    T = ct + (0, .035, .02)
    N = T + dt * t["tete"]
    r = t["rtete"]
    f.ajoute(oeuf(T, (r * .92, r, r * 1.15)), d, .05)
    mu = t["museau"]
    hb = np.array([0, dt[2], -dt[1]])                              # le dessus du museau
    f.ajoute(fuseau(T + dt * .05, N - dt * .03 + hb * .008, r * .80, mu * .92), fl, .05)
    f.ajoute(fuseau(T + dt * .06 - hb * r * .42, N - dt * .05 - hb * mu * .55, r * .52, mu * .62), b, .035)      # mâchoire
    f.ajoute(oeuf(N - dt * .035, (mu * 1.06, mu * .92, mu * 1.15), (23, 0, 0)), b, .02)
    f.ajoute(oeuf(N + dt * mu * .42 + hb * mu * .38, (mu * .80, mu * .56, mu * .50), (23, 0, 0)), t["nez"], .010, lustre=.8)
    for s in (-1, 1):
        f.creuse(oeuf(N + dt * mu * .78 + hb * mu * .36 + (s * mu * .52, 0, 0), (mu * .17, mu * .13, mu * .3), (23, s * 25, 0)), "070404", .003)
        f.creuse(fuseau(N + dt * mu * .62 - hb * mu * .34, N - dt * .11 - hb * mu * .30 + (s * mu * .98, 0, 0), .0035, .002), "3a2418", .005)
    if t["bois"]:                                                  # la crinière du cou, en mèches qui tombent
        rn = np.random.default_rng(4)
        for i in range(30):
            u, a = rn.uniform(.0, .92), rn.uniform(-1.9, 1.9)
            p = cb + (ct - cb) * u
            rr = t["rcou"][0] + (t["rcou"][1] - t["rcou"][0]) * u
            dv = np.array([np.sin(a), -.45 * np.cos(a), np.cos(a) * .9])
            p = p + dv * rr * .90
            f.ajoute(meche([p, p + dv * .035 + (0, -.06, 0), p + dv * .035 + (0, -.14 - .05 * rn.random(), -.01)], .030, .006), t["crins"], .022)
    f.ajoute(oeuf(T + dt * t["tete"] * .45 + (0, -.055, -.02), (r * .5, r * .42, .12), (23, 0, 0)), b, .04)
    for s in (-1, 1):
        x = lambda p: np.array(p) * (s, 1, 1)
        f.ajoute(oeuf(T + x((r * .62, .022, .06)), (.036, .026, .044)), d, .02)                                   # arcade
        o0 = T + x((r * .75, r * .55, -.035))
        dr = _u(x((.95, .52, -.22)))
        o1 = o0 + dr * t["oreille"]
        f.ajoute(oeuf((o0 + o1) / 2, (t["oreille"] * .54, .046, .02), (0, s * 14, s * 28)), d, .015)
        f.creuse(oeuf((o0 + o1) / 2 + (0, 0, .024), (t["oreille"] * .42, .028, .014), (0, s * 14, s * 28)), "c9a58a", .008)
        # pattes
        for av in (1, 0):
            z = zE if av else zH
            h = yp if av else yc
            w = t["poitrail"] * .56 if av else t["croupe"] * .56
            a, m, q = t["patte"]
            pc = t["patte_c"]
            if av:
                P = [(w, h - .06, z - .02), (w * .98, G * .50, z + .01), (w * .96, G * .27, z + .02), (w * .96, .075, z), (w * .96, .0, z + .045)]
            else:
                P = [(w, h - .04, z + .02), (w * 1.02, G * .53, z + .09), (w * .98, G * .335, z - .115), (w * .98, .075, z - .07), (w * .98, .0, z - .03)]
            P = [x(p) for p in P]
            f.ajoute(oeuf((P[0] + P[1]) / 2 + (0, .04, 0), (a * .78, abs(P[0][1] - P[1][1]) * .72, a * (1.25 if av else 1.7))), fl, .06)
            f.ajoute(fuseau(P[0], P[1], a * .9, a * .62), fl, .04)
            f.ajoute(fuseau(P[1], P[2], a * .60, m), fl, .03)
            f.ajoute(boule(P[2], m * 1.08), pc, .02)
            f.ajoute(fuseau(P[2], P[3], m * .86, q), pc, .015)
            f.ajoute(boule(P[3], q * 1.22), pc, .015)
            f.ajoute(fuseau(P[3], P[4] + (0, .035, -.01), q, q * .9), pc, .01)
            for e in (-1, 1):
                f.ajoute(oeuf(P[4] + (e * .017, .026, .0), (t["sabot"] * .52, .034, t["sabot"] * 1.15), (12, 0, 0)), t["nez"], .004, lustre=.5)
    zq = zH - t["croupe"] - .06
    f.ajoute(oeuf((0, yc - .0, zq + .06), (.12, .15, .05)), b, .04)
    f.ajoute(meche([(0, G - .13, zq + .06), (0, G - .20, zq - .01), (0, G - .20 - t["queue"], zq + .0)], .036, .018, .008), d, .015)
    if t["bois"]:
        for s in (-1, 1):
            x = lambda p: T + np.array(p) * (s, 1, 1)
            tr = [x((.045, .085, -.03)), x((.10, .22, -.10)), x((.23, .40, -.15)), x((.29, .60, -.10)), x((.25, .78, .0))]
            f.ajoute(meche(tr, .022, .008), "c9ad85", .006, lustre=.35)
            for i, (p, v) in enumerate(((tr[0], (.03, .06, .20)), (tr[1], (.05, .07, .20)), (tr[2], (.07, .12, .19)), (tr[3], (.13, .14, -.03)), (tr[3], (.02, .20, -.12)))):
                p = np.array(p) + np.array((0, .03, 0)) * (i == 0)
                v = np.array(v) * (s, 1, 1)
                f.ajoute(meche([p, p + v * .55 + (0, -.01, 0), p + v + (0, .05, 0)], .0145, .004), "dcc6a0", .006, lustre=.35)
    m = f.maille(.0125, int(15000 * tri), lambda p: .0035 * nuage(p * (1, 1, .5), 26, 3) * (p[:, 1] > G * .45))
    v, n = m["v"], m["n"]
    # robe : dos sombre, ventre clair
    k = np.clip((v[:, 1] - (G - .30)) / .28 + .10 * nuage(v, 7, 1), 0, 1) * (np.abs(v[:, 2]) < Lg * .62)
    corps_ = (v[:, 1] > G * .52) & (v[:, 2] < zE + .24)
    m["c"][corps_] += ((rgb(d) - m["c"][corps_]).T * k[corps_] * .8).T
    q = np.clip((-n[:, 1] - .25) * 1.8, 0, 1) * corps_ * (np.abs(v[:, 0]) < .16)
    m["c"] += ((rgb(b) - m["c"]).T * q * .8).T
    m["c"] *= (1 + .16 * nuage(v * (1, 1, .4), 30, 5))[:, None]
    ex = []
    for s in (-1, 1):
        o = T + np.array((s * r * .80, .012, .062))
        e = Forme().ajoute(boule(o, .0275), "17100c", 0, lustre=1.).maille(.003, 260)
        h = _u(np.array((s * .8, .75, .5)))
        k = (e["v"] - o) @ h / .0275 > .94
        e["c"][k] = 1.
        ex.append(e)
    m = assemble(m, *ex)
    # os : tronc, cou, tête, quatre pattes de trois segments
    return m, dict(cb=cb, ct=ct, T=T, N=N, zE=zE, zH=zH, G=G)
