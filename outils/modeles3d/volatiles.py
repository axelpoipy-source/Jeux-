"""Les oiseaux, la chauve-souris et les poissons, avec leurs mouvements. Un oiseau a deux paires d'ailes : repliées quand il
est posé, déployées en plumes quand il vole (l'une s'efface quand l'autre paraît).

    python volatiles.py ../../assets/modeles [noms…]"""
import json
import os
import sys
import numpy as np
from argile import Forme, assemble, boule, fuseau, meche, nuage, oeuf, rgb, tourner
from faune import _u, gaine, plie, portee, arc, spline, var
from glb import ecrire, quat, reanimer

S = lambda x: np.sin(2 * np.pi * x)
C = lambda x: np.cos(2 * np.pi * x)

# L : longueur du bec à la queue (m) ; le reste en parts de L. pattes : hauteur ; cou : longueur ; env : envergure d'une aile
OISEAU = dict(L=.46, corps=(.17, .175), haut=.30, cou=.13, rcou=.075, tete=.088, bec=(.13, .032, .0), aile=.98, corde=.30, queue=(.26, .10), pattes=.028, tri=1500,
              dos="1d1c22", ventre="232228", tete_c="17161b", bec_c="2a2626", patte_c="26211f", bout="121116", oeil="0c0908", penche=18, doigts=4, foulee=.75)
OISEAUX = {
    "corbeau": var(OISEAU),
    "choucas": var(OISEAU, L=.33, dos="26262c", ventre="35353b", tete_c="1f1f25", bec=(.10, .028, 0), oeil="cfd4d6"),
    "pigeon_ramier": var(OISEAU, L=.40, dos="77808c", ventre="a8899a", tete_c="6d7a8a", bout="33363d", bec=(.075, .022, 0), bec_c="d9954e", patte_c="b4514b", corps=(.18, .185), tete=.070, collier="e9ebec", haut=.26, foulee=.6),
    "perdrix": var(OISEAU, L=.30, dos="8a6a49", ventre="a89a86", tete_c="c07a45", bout="6b4d33", bec=(.075, .035, .02), bec_c="8f8577", patte_c="a99a86", corps=(.23, .235), tete=.090, queue=(.12, .09), aile=.75, corde=.30, haut=.36, penche=8, raies="54382a", foulee=.8),
    "ganga": var(OISEAU, L=.34, dos="b08a4c", ventre="d9b77d", tete_c="c98f45", bout="4a3826", bec=(.065, .026, 0), bec_c="7b7468", patte_c="9a8c78", corps=(.21, .21), tete=.078, queue=(.30, .05), aile=.85, haut=.26, penche=8, raies="5b4028", foulee=.7),
    "outarde": var(OISEAU, L=.92, dos="a5713c", ventre="efe7d8", tete_c="b7b3aa", bout="332a24", bec=(.075, .020, 0), bec_c="8d8778", patte_c="8b7d63", corps=(.165, .175), cou=.30, rcou=.060, tete=.056, queue=(.20, .11), aile=1.05, corde=.30, haut=.46, penche=6, raies="4a2f1d", pattes=.018, foulee=1.0),
    "heron": var(OISEAU, L=.95, dos="7f8d9b", ventre="d9dcdd", tete_c="e8e9e8", bout="2f343c", bec=(.17, .020, 0), bec_c="d7a13f", patte_c="7d7355", corps=(.095, .105), cou=.44, rcou=.036, tete=.042, queue=(.12, .06), aile=.98, corde=.30, haut=.62, penche=34, sourcil="23262d", pattes=.012, foulee=1.0),
    "goeland": var(OISEAU, L=.58, dos="a9b4bf", ventre="f3f3f0", tete_c="f5f5f2", bout="1f2126", bec=(.095, .024, .03), bec_c="e2b13c", patte_c="d9a58d", corps=(.135, .140), aile=1.15, corde=.22, queue=(.18, .09), haut=.25, penche=6, oeil="d8c66a", foulee=.7),
    "buse": var(OISEAU, L=.55, dos="5c4330", ventre="a88d6c", tete_c="6b4e38", bout="2d221b", bec=(.060, .034, .05), bec_c="3a3530", patte_c="d6ae3f", corps=(.165, .17), tete=.085, aile=1.12, corde=.36, queue=(.26, .15), haut=.30, penche=48, oeil="8a5a1c", raies="3e2c20", foulee=.6),
    "vautour": var(OISEAU, L=1.0, dos="8b6b49", ventre="a78560", tete_c="e6dccb", bout="2a221d", bec=(.062, .030, .05), bec_c="6d665c", patte_c="8b8275", corps=(.155, .16), cou=.20, rcou=.040, tete=.048, aile=1.28, corde=.34, queue=(.18, .11), haut=.32, penche=36, collerette="f0e8da", oeil="6b4a1c", foulee=.6),
}


def plume(a, d, l, w, c, n, courbe=0., k=5):
    """Une plume : une lame étroite, un peu cintrée, visible des deux côtés. d : son axe, n : sa face du dessus."""
    d, n = _u(d), _u(n)
    co = _u(np.cross(d, n))
    u = np.linspace(0, 1, k)
    w_ = w * np.array([.55, .95, 1., .85, .18])[:k] * .5
    ax = np.asarray(a) + np.outer(u * l, d) - np.outer(u ** 2 * l * courbe, n)
    v = np.concatenate([ax - co * w_[:, None], ax + n * w * .06, ax + co * w_[:, None]])
    f = []
    for i in range(k - 1):
        for o in (0, k):
            f += [(o + i, o + i + 1, o + k + i), (o + i + 1, o + k + i + 1, o + k + i)]
    f = np.array(f)
    c = np.asarray(c)
    col = np.concatenate([np.tile(c, (k, 1)) * .92, np.tile(c, (k, 1)) * .75, np.tile(c, (k, 1)) * 1.06]) * (1 - .12 * np.tile(u, 3))[:, None]
    m = {"v": v, "n": np.tile(n, (len(v), 1)), "f": f, "c": col, "g": np.full(len(v), .25), "ao": np.full(len(v), .95)}
    g = np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]])
    if g @ n < 0:
        m["f"] = f[:, ::-1]
    r = dict(m, n=-m["n"], f=m["f"][:, ::-1], c=m["c"] * .82, v=v - n * w * .02)
    return assemble(m, r)


def poser(m, rang, w=None):
    n = len(m["v"])
    m["j"] = np.tile([rang, 0, 0, 0], (n, 1))
    m["w"] = np.tile([1., 0, 0, 0], (n, 1))
    return m


def melanger(m, r0, r1, k):
    """k : part de l'os r1."""
    k = np.clip(k, 0, 1)
    m["j"] = np.tile([r0, r1, 0, 0], (len(m["v"]), 1))
    m["w"] = np.stack([1 - k, k, k * 0, k * 0], 1)
    return m


def oiseau(nom, t):
    L = t["L"]
    a, b = t["corps"]
    a, b = a * .72, b * .80
    H = t["haut"]
    inc = np.radians(t["penche"])
    ax = np.array([0, np.sin(inc), np.cos(inc)])                       # l'axe du corps, de la queue vers le poitrail
    ha = np.array([0, np.cos(inc), -np.sin(inc)])
    O = np.array([0, H + b * .75, -.02])                                # milieu du corps
    p = lambda u, h=0., x=0.: O + ax * u + ha * h + np.array([x, 0, 0])
    lc = .27
    f = Forme()
    f.ajoute(gaine([(*p(-lc * 1.35, .025), .018, .022), (*p(-lc * .80, .015), a * .58, b * .56), (*p(-.03), a, b), (*p(lc * .55, -.005), a * .92, b * .95), (*p(lc * 1.0, .02), a * .5, b * .55)]), t["dos"], .02)
    cb = p(lc * .72, .035)
    s_ = t["cou"]
    if s_ > .25:                                                        # long cou en S
        T = cb + np.array([0, s_ * .92, s_ * .30])
        f.ajoute(gaine([(*cb, t["rcou"] * 1.5, t["rcou"] * 1.7), (*(cb + (0, s_ * .30, s_ * .28)), t["rcou"], t["rcou"] * 1.1), (*(cb + (0, s_ * .62, s_ * .14)), t["rcou"] * .85, t["rcou"] * .9), (*T, t["tete"] * .85, t["tete"] * .85)]), t["tete_c"], .03)
    else:
        T = cb + _u(ax * .5 + np.array([0, .75, .25])) * s_
        f.ajoute(gaine([(*cb, t["rcou"] * 1.45, t["rcou"] * 1.5), (*((cb + T) / 2), t["rcou"] * 1.05, t["rcou"] * 1.1), (*T, t["tete"] * .9, t["tete"] * .9)]), t["tete_c"], .04)
    r = t["tete"]
    f.ajoute(oeuf(T + (0, .01, r * .15), (r * .86, r * .92, r * 1.12)), t["tete_c"], .012)
    lb, hb, crochet = t["bec"]
    b0 = T + np.array([0, -.002, r * .95])
    f.ajoute(gaine([(*(b0 - (0, 0, hb)), hb * .85, hb * 1.0), (*(b0 + (0, -.002, lb * .5)), hb * .62, hb * .74), (*(b0 + (0, -.008 - crochet * .4, lb)), hb * .12, hb * .16)]), t["bec_c"], .004, lustre=.6)
    f.creuse(fuseau(b0 + (hb, -hb * .25, 0), b0 + (hb * .2, -hb * .3 - .004, lb * .9), .0035, .002), "0d0a09", .002)
    f.creuse(fuseau(b0 + (-hb, -hb * .25, 0), b0 + (-hb * .2, -hb * .3 - .004, lb * .9), .0035, .002), "0d0a09", .002)
    if t.get("collerette"):
        rn = np.random.default_rng(3)
        for i in range(26):
            an = i / 26 * 2 * np.pi
            d = np.array([np.cos(an), np.sin(an) * .8, .25])
            q = cb + (0, .03, .03)
            f.ajoute(meche([q + d * .03, q + d * .075, q + d * .10 + (0, -.02, -.02)], .018, .006), t["collerette"], .012)
    if t.get("sourcil"):
        for s in (-1, 1):
            f.ajoute(meche([T + (s * r * .75, r * .5, r * .4), T + (s * r * .6, r * .7, -r * .9), T + (s * r * .3, r * .1, -r * 3.0)], .010, .003), t["sourcil"], .003)
    # cuisses emplumées
    zp = p(-.02)[2]
    ex = .075 if a > .12 else .045
    for s in (-1, 1):
        f.ajoute(gaine([(s * ex, O[1] - b * .35, zp), (.042, .06)][0:1] and [(s * ex, O[1] - b * .35, zp, .045, .06), (s * ex, H * .62, zp - .01, .020, .024)]), t["ventre"], .03)
    m = f.maille(.0085, t["tri"], None)
    v, n = m["v"], m["n"]
    u = (v - O) @ ax
    h = (v - O) @ ha
    dos = np.linalg.norm(m["c"] - rgb(t["dos"]), axis=1) < .06
    fl = nuage(v, 14, 2) * .02
    k = np.clip((-h - .01 + fl) / .05, 0, 1) * dos
    m["c"] += (rgb(t["ventre"]) - m["c"]) * k[:, None]
    if t.get("raies"):
        k = np.clip((np.sin(u * 95 + nuage(v, 18, 5) * 3) - .25) * 3, 0, 1) * (u < lc * .8) * (h > -.03) * .75
        m["c"] += (rgb(t["raies"]) - m["c"]) * k[:, None]
    if t.get("collier"):
        q = np.linalg.norm(v - (cb * .55 + T * .45), axis=1)
        k = np.clip(1.6 - q / .055, 0, 1) * (np.abs(v[:, 0]) > .035)
        m["c"] += (rgb(t["collier"]) - m["c"]) * k[:, None]
    m["c"] *= (1 + .16 * nuage(v, 40, 5))[:, None]
    # ------------------------------------------------ os
    ep = p(lc * .42, b * .42)                                              # l'épaule (sans x)
    E = t["aile"]
    os_ = [("corps", None, O), ("cou", "corps", cb), ("tete", "cou", T), ("queue", "corps", p(-lc * .85, .02)), ("pliees", "corps", ep)]
    for c, s in (("g", 1), ("d", -1)):
        os_ += [("aile1." + c, "corps", ep + (s * a * .55, 0, 0)), ("aile2." + c, "aile1." + c, ep + (s * (a * .5 + E * .42), 0, E * .06))]
        g0, g1, g2 = np.array([s * ex, H * .66, zp - .01]), np.array([s * ex, H * .36, zp - .045 * H / .3]), np.array([s * ex, .014, zp + .015])
        os_ += [("cuisse." + c, "corps", g0), ("tarse." + c, "cuisse." + c, g1), ("doigts." + c, "tarse." + c, g2)]
    pos = {n_: q for n_, _, q in os_}
    rang = {n_: i for i, (n_, _, _) in enumerate(os_)}
    kt = np.clip(((v - cb) @ _u(T - cb)) / max(np.linalg.norm(T - cb), 1e-3), -.4, 1.6)
    m["j"] = np.tile([rang["corps"], rang["cou"], rang["tete"], 0], (len(v), 1))
    kc = np.clip((kt + .15) / .35, 0, 1) * (u > lc * .35)
    kh = np.clip((kt - .62) / .25, 0, 1) * kc
    m["w"] = np.stack([1 - kc, kc - kh, kh, kh * 0], 1)
    pieces = [m]
    # pattes, une à une
    pr = t["pattes"]
    for c in "gd":
        q = [pos[n_ + c] for n_ in ("cuisse.", "tarse.", "doigts.")]
        x = Forme().ajoute(gaine([(*q[0], pr * .9, pr * .9), (*(q[0] * .4 + q[1] * .6), pr * .6, pr * .6), (*q[1], pr * .62, pr * .62), (*q[2], pr * .42, pr * .42)], 2), t["patte_c"], .004, lustre=.35).maille(pr * .30, 130)
        k = np.clip((q[1][1] + pr - x["v"][:, 1]) / (2 * pr), 0, 1)
        pieces.append(melanger(x, rang["cuisse." + c], rang["tarse." + c], k))
        y = Forme()
        for an in (-28, 0, 28, 180):
            d = np.array([np.sin(np.radians(an)), 0, np.cos(np.radians(an))])
            l = (.10 if an != 180 else .055) * (1.25 if t.get("sourcil") else 1)
            y.ajoute(meche([q[2], q[2] + d * l * .55 + (0, -.002, 0), q[2] + d * l + (0, -.010, 0)], pr * .42, pr * .16), t["patte_c"], .004, lustre=.35)
        pieces.append(poser(y.maille(pr * .30, 150), rang["doigts." + c]))
    rn = np.random.default_rng(6)
    cd, cb_, cv = rgb(t["dos"]), rgb(t["bout"]), rgb(t["ventre"])
    # la queue
    lq, wq = t["queue"]
    for i in range(7):
        e = (i - 3) / 3
        d = _u(-ax + np.array([e * wq / lq * .95, 0, 0]) * 1.2)
        pieces.append(poser(plume(p(-lc * .80, .015 + .004 * (3 - abs(i - 3)), e * .02), d, lq * (1 - .10 * abs(e) + .10 * (lq > .28) * (1 - abs(e))), .055, cd * .4 + cb_ * .6 if i % 2 else cd * .55 + cb_ * .45, ha), rang["queue"]))
    # les ailes repliées, en plumes couchées sur le flanc
    for s in (-1, 1):
        for i in range(16):
            r_, col = divmod(i, 5)
            e = r_ / 3
            u_, h_ = lc * (.62 - .42 * e - .05 * col), b * (.52 - .24 * col)
            gros = np.interp(u_, [-lc * .8, 0, lc * .55, lc], [.60, 1, .93, .5])
            q = p(u_, h_, s * (a * gros * np.sqrt(max(.15, 1 - (h_ / (b * gros)) ** 2)) + .010 + .007 * (3 - r_)))
            d = _u(-ax * 1. - ha * (.10 - .05 * col) + np.array([-s * .16, 0, 0]))
            nn = _u(np.array([s, .30, 0]) - d * (d @ np.array([s, .30, 0])))
            pieces.append(poser(plume(q, d, .17 + .10 * e, .070, (cd * (1 - .75 * e ** 2) + cb_ * .75 * e ** 2) * rn.uniform(.85, 1.15), nn, .10), rang["pliees"]))
        for i in range(4):
            q = p(-lc * .20, b * (.42 - .16 * i), s * (a * .92 + .006))
            pieces.append(poser(plume(q, _u(-ax + ha * .03 + np.array([-s * .20, 0, 0])), .34 - .025 * i, .045, cb_, np.array([s * .9, .4, 0]), .05), rang["pliees"]))
    # les ailes déployées : le bras, puis rémiges et couvertures
    co = t["corde"]
    for c, s in (("g", 1), ("d", -1)):
        e0, e1 = pos["aile1." + c], pos["aile2." + c]
        bt = e1 + np.array([s * E * .22, 0, -.02])
        x = Forme().ajoute(gaine([(*(e0 - (s * .04, 0, 0)), .035, .030), (*(e0 * .5 + e1 * .5 + (0, 0, .015)), .034, .024), (*e1, .028, .020), (*bt, .012, .010)], 3), t["dos"], .004).maille(.011, 160)
        pieces.append(melanger(x, rang["aile1." + c], rang["aile2." + c], (s * (x["v"][:, 0] - e1[0]) + .02) / .04))
        up = np.array([0, 1., 0])
        def aile(q, d, l, w, coul, haut, os1):
            y = plume(q + up * haut, d, l, w, coul, up, .06)
            pieces.append(poser(y, rang[("aile2." if os1 else "aile1.") + c]))
        for i in range(9):                                     # rémiges du bras
            u_ = (i + .3) / 9
            aile(e0 * (1 - u_) + e1 * u_, np.array([s * .10 * u_, 0, -1.]), co * (.92 + .10 * u_), E * .075, cd * .45 + cb_ * .55, -.004, 0)
        for i in range(9):                                     # rémiges de la main, en éventail
            u_ = i / 8
            an = np.radians(8 + 72 * u_)
            aile(e1 * (1 - u_) + bt * u_, np.array([s * np.sin(an), 0, -np.cos(an)]), co * (.98 + .62 * u_ * (1 - .28 * u_)) + E * .13 * u_, E * .062, cb_ * rn.uniform(.9, 1.1), -.003 + .001 * i, 1)
        for i in range(8):                                     # couvertures
            u_ = (i + .3) / 8
            aile(e0 * (1 - u_) + e1 * u_, np.array([s * .12 * u_, 0, -1.]), co * .55, E * .088, cd * rn.uniform(.9, 1.15), .008, 0)
        for i in range(5):
            u_ = i / 4
            aile(e1 * (1 - u_) + bt * u_, np.array([s * (.25 + .9 * u_), 0, -1.]), co * .52, E * .070, cd * rn.uniform(.9, 1.1), .009, 1)
    for s in (-1, 1):                                          # les yeux
        o = T + np.array([s * r * .74, r * .22, r * .52])
        e = Forme().ajoute(boule(o, r * .22), t["oeil"], 0, lustre=1.).maille(r * .05, 90)
        q = (e["v"] - o) / (r * .22)
        if t["oeil"] != "0c0908":
            e["c"][q @ np.array([s, 0, 0.]) > .80] = rgb("0b0705")
        e["c"][q @ _u(np.array((s * .8, .7, .4))) > .93] = 1.
        pieces.append(poser(e, rang["tete"]))
    m = assemble(*pieces)
    m["v"] = m["v"] * L
    m["s"] = np.zeros(len(m["v"]))
    par = {n_: q for n_, q, _ in os_}
    loc = [(n_, q, (x - (pos[q] if q else 0)) * L) for n_, q, x in os_]

    def film(g, duree, vol, ips=24):
        k = int(round(duree * ips)) + 1
        R = {n_: [] for n_ in rang}
        B = []
        for i in range(k):
            d = g(i / (k - 1))
            W = {"corps": tourner(*d.get("corps", (0, 0, 0)))}
            oc = O + np.array(d.get("ou", (0, 0, 0)))
            B.append(oc * L)
            r_ = {"corps": W["corps"]}
            for n_ in ("cou", "tete", "queue"):
                r_[n_] = tourner(*d.get(n_, (0, 0, 0)))
            for c, s in (("g", 1), ("d", -1)):
                for j, n_ in enumerate(("aile1", "aile2")):
                    x, y, z = d.get(n_, (0, 0, 0))
                    r_[f"{n_}.{c}"] = tourner(x, s * y, s * z)
                if "pieds" in d:
                    dz, dy, inc_ = d["pieds"][c]
                    o0 = oc + W["corps"] @ (pos["cuisse." + c] - O)
                    but = pos["doigts." + c] + np.array([0, dy, dz])
                    q0, q1, q2 = (pos[n_ + c] for n_ in ("cuisse.", "tarse.", "doigts."))
                    l1, l2 = np.linalg.norm(q1 - q0), np.linalg.norm(q2 - q1)
                    ge, bo = plie(o0, portee(o0, but, l1 + l2), l1, l2, (0, 0, -1))
                    A = arc(q1 - q0, ge - o0)
                    M = arc(q2 - q1, bo - ge)
                    r_["cuisse." + c] = W["corps"].T @ A
                    r_["tarse." + c] = A.T @ M
                    r_["doigts." + c] = M.T @ tourner(inc_, 0, 0)
                else:
                    r_["cuisse." + c], r_["tarse." + c], r_["doigts." + c] = tourner(68, 0, 0), tourner(28, 0, 0), tourner(50, 0, 0)
            for n_ in rang:
                q = quat(r_[n_]) if n_ in r_ else np.array([0, 0, 0, 1.])
                if R[n_] and R[n_][-1] @ q < 0:
                    q = -q
                R[n_].append(q)
        ts = np.arange(k) / (k - 1) * duree
        un, z = np.ones((k, 3)), np.full((k, 3), .001)
        return ts, {n_: np.array(q) for n_, q in R.items()}, {"corps": np.array(B)}, {"pliees": z if vol else un, "aile1.g": un if vol else z, "aile1.d": un if vol else z}

    # jamais un pas plus grand que la jambe ne le permet
    jambe = np.linalg.norm(pos["tarse.g"] - pos["cuisse.g"]) + np.linalg.norm(pos["doigts.g"] - pos["tarse.g"])
    fo = min(t["foulee"], 2.7 * jambe)
    lp = H * .62
    lisse = lambda x: x * x * (3 - 2 * x)

    def pied(u):
        """Posé, il recule avec le sol ; il le quitte et s'y repose à la vitesse du sol."""
        u %= 1
        if u < .6:
            k = u / .6
            e = lisse(max(0, k - .7) / .3)
            return fo * .6 * (.5 - k), .02 * e, 40 * e
        k = (u - .6) / .4
        h = (k ** 3 - 2 * k * k + k) * -.667 + k * k * (3 - 2 * k) + (k ** 3 - k * k) * -.667
        a = np.sin(np.pi * k) ** 2
        return fo * .6 * (-.5 + h), lp * .30 * a + .02 * (1 - lisse(k)), 40 * (1 - lisse(k)) + 30 * a
    droit = {"pieds": {"g": (0, 0, 0), "d": (0, 0, 0)}}

    def regard(u):
        """Un oiseau regarde par à-coups."""
        suite = [(0, 0), (.10, 0), (.13, 32), (.34, 32), (.37, -18), (.55, -18), (.58, 8), (.80, 8), (.83, 0), (1, 0)]
        for (a, x), (b, y) in zip(suite, suite[1:]):
            if u <= b:
                return x + (y - x) * lisse((u - a) / (b - a))
        return 0.
    repos = lambda u: dict(ou=(0, .003 * S(3 * u), 0), cou=(1.5 * S(3 * u), regard(u) * .35, 0), tete=(4 * S(2 * u), regard(u), regard(u) * .25), queue=(4 * S(3 * u) + 14 * np.exp(-((u - .46) / .02) ** 2), 0, 0), **droit)

    def marche(u):
        q = (2 * u) % 1                                        # la tête attend, puis rattrape le corps
        av = (.5 - q) * .5 if q < .6 else -.05 + lisse((q - .6) / .4) * .30
        return dict(ou=(0, .008 * C(2 * u), 0), corps=(2 * S(2 * u), 2 * S(u), 3 * C(u)), cou=(30 * av, 0, -3 * C(u)), tete=(-30 * av, 0, 0), queue=(3 * S(2 * u), 0, 0), pieds={"g": pied(u), "d": pied(u + .5)})

    def picore(u):
        k = np.interp(u, [0, .08, .16, .20, .24, .28, .33, .45, .60, .68, .72, .76, .84, 1], [0, 0, 1, .82, 1, .82, 1, 0, 0, 1, .85, 1, 0, 0])
        k = lisse(k)
        lo = s_ > .25
        return dict(ou=(0, -.03 * k, 0), corps=((38 if not lo else 30) * k, 0, 0), cou=((58 if not lo else 105) * k, 0, 0), tete=((18 if not lo else -48) * k, regard(u) * (1 - k), 0), queue=(-16 * k, 0, 0), **droit)

    haut = -t["penche"] + 4

    def vol(u):
        b1, b2 = C(u), C(u - .16)
        return dict(ou=(0, -.05 * S(u - .02), 0), corps=(-haut + 3 * S(u), 0, 0), aile1=(-6 * S(u), 4, 34 * b1 + 6), aile2=(-10 * S(u - .1), -6 - 14 * max(0, S(u + .5)), 24 * b2 - 8 - 16 * max(0, S(u + .5))),
                    cou=(26 if s_ < .25 else 40, 0, 0), tete=(-26 + haut * .2, 0, 0), queue=(3 * S(u), 0, 0))

    def plane(u):
        return dict(ou=(0, .01 * S(u), 0), corps=(-haut, 0, 2.5 * S(u)), aile1=(0, 0, 9 + 1.5 * S(2 * u)), aile2=(0, 0, 3 + 2.5 * S(2 * u + .2)), cou=(24, 0, 0), tete=(-20, 14 * S(u + .1), 0), queue=(0, 0, 9 * S(u + .3)))
    # tombe à terre, une aile ouverte
    def tombe(u):
        k = lisse(min(1, u / .6))
        return dict(ou=(.10 * k, -(O[1] - a * .85) * k, 0), corps=(8 * k, 0, -86 * k), cou=(20 * k, 0, 18 * k), tete=(10 * k, 0, 0), aile1=(0, 30, 30 * k), aile2=(0, -60, 0), queue=(0, 0, 0))
    k = L ** .5
    A = {"repos": film(repos, 5., False, 40), "marche": film(marche, .75 * k + .12, False, 60), "broute": film(picore, 3.4, False, 40), "vol": film(vol, .52 * k + .06, True, 60), "plane": film(plane, 4., True, 20), "tombe": film(tombe, .7, False, 60)}
    return m, loc, A, round(fo * L * .5 / .6 * .6 * 2, 3)


# ------------------------------------------------------------------ poissons
POISSON = dict(L=.34, h=.26, e=.42, dos="4e5a3e", flanc="a8a878", bas="e6e2c8", nageoire="8d7a4a", museau=.0, voile=.30, dorsale=(.02, .30, .11), queue=.20, tri=900)
POISSONS = {
    "poisson": var(POISSON), "poisson_saumon": var(POISSON, L=.72, h=.215, dos="4b5a66", flanc="b9c2c6", bas="eef0ee", nageoire="6a7278", points="2b3238", dorsale=(.0, .16, .10)),
    "poisson_brochet": var(POISSON, L=.74, h=.155, e=.60, dos="3f4d2a", flanc="7c8a48", bas="e2deba", nageoire="8a5a34", points="c9cf8c", museau=.10, dorsale=(-.30, .13, .11)),
    "poisson_carpe": var(POISSON, L=.52, h=.33, dos="54431f", flanc="a37d3a", bas="e0c98c", nageoire="8a4f2c", dorsale=(.08, .42, .11), ecailles=1),
    "poisson_tanche": var(POISSON, L=.38, h=.29, dos="2f3a1c", flanc="67703a", bas="b9a552", nageoire="3c4224", dorsale=(.02, .20, .12)),
    "poisson_bar": var(POISSON, L=.55, h=.245, dos="4d5a66", flanc="b3bec4", bas="f0f2f0", nageoire="7f8a90", dorsale=(.12, .20, .12), dorsale2=(-.14, .16, .10)),
    "poisson_maquereau": var(POISSON, L=.36, h=.19, dos="1f5560", flanc="a9c0c2", bas="f0f4f2", nageoire="5c7378", rayures="10262e", dorsale=(.10, .13, .09), dorsale2=(-.18, .08, .05)),
    "poisson_dorade": var(POISSON, L=.40, h=.39, e=.34, dos="5b6470", flanc="b7bcc0", bas="eceeea", nageoire="8f8580", bandeau="d8b24a", dorsale=(.10, .46, .11)),
}


def poisson(nom, t):
    f = Forme()
    h, e = t["h"], t["h"] * t["e"]
    mu = t["museau"]
    P = [(.485 + mu * .5, -.008, .20 - mu), (.455 + mu * .2, -.004, .42 - mu * 2), (.35, .005, .74 - mu * 2.4), (.20, .008, .92), (.04, .008, 1.), (-.12, .005, .82), (-.27, .0, .46), (-.36, .0, .26), (-.41, .0, .24)]
    f.ajoute(gaine([(0, y, z, e * .5 * k * (1 if z > -.2 else .7), h * .5 * k) for z, y, k in P]), t["flanc"], .01)
    f.creuse(fuseau((e * .3, -.03 * h / .26, .43), (.0, -.022, .52 + mu * .3), .004, .003), "2a1c18", .002)
    f.creuse(fuseau((-e * .3, -.03 * h / .26, .43), (.0, -.022, .52 + mu * .3), .004, .003), "2a1c18", .002)
    for s in (-1, 1):                                     # l'ouïe
        for i in range(5):
            a = -1.1 + i * .55
            f.creuse(boule((s * e * .47, np.sin(a) * h * .30, .24 + np.cos(a) * .03), .006), "3a2a24", .010)
    m = f.maille(.010, t["tri"])
    v = m["v"]
    k = v[:, 1] / (h * .5)
    fl = nuage(v, 12, 2) * .25
    for c, q in ((t["dos"], np.clip((k + fl - .15) * 2.2, 0, 1)), (t["bas"], np.clip((-k + fl - .25) * 2, 0, 1))):
        m["c"] += (rgb(c) - m["c"]) * q[:, None]
    if t.get("points"):
        q = np.clip((nuage(v, 30, 4, 1) - .30) * 9, 0, 1) * (k > -.4) * .8
        m["c"] += (rgb(t["points"]) - m["c"]) * q[:, None]
    if t.get("rayures"):
        q = np.clip((np.sin(v[:, 2] * 95 + np.sin(v[:, 1] * 60) * 1.2)) * 3, 0, 1) * np.clip((k - .05) * 4, 0, 1) * (v[:, 2] < .3)
        m["c"] += (rgb(t["rayures"]) - m["c"]) * q[:, None]
    if t.get("bandeau"):
        q = np.clip(1.5 - np.abs(v[:, 2] - .40) * 40, 0, 1) * (k > .1)
        m["c"] += (rgb(t["bandeau"]) - m["c"]) * q[:, None]
    if t.get("ecailles"):
        q = .5 + .5 * np.sin(v[:, 2] * 110 + v[:, 1] * 90) * np.sin(v[:, 2] * 110 - v[:, 1] * 90)
        m["c"] *= (.82 + .30 * q)[:, None]
    m["g"][:] = .75
    parts = [m]

    def nag(pts, n):
        """Une nageoire : une membrane rayonnée, des deux côtés."""
        base, bord = pts
        c = rgb(t["nageoire"])
        kk = len(base)
        v_ = np.concatenate([base, bord])
        f_ = []
        for i in range(kk - 1):
            f_ += [(i, i + 1, kk + i), (i + 1, kk + i + 1, kk + i)]
        f_ = np.array(f_)
        co = np.concatenate([np.tile(c * .8, (kk, 1)), np.tile(c * 1.15, (kk, 1))]) * np.tile(1 - .25 * (np.arange(kk) % 2), 2)[:, None]
        x = {"v": v_, "n": np.tile(n, (len(v_), 1)).astype(float), "f": f_, "c": co, "g": np.full(len(v_), .5), "ao": np.ones(len(v_))}
        y = dict(x, n=-x["n"], f=f_[:, ::-1])
        g = np.cross(v_[f_[0, 1]] - v_[f_[0, 0]], v_[f_[0, 2]] - v_[f_[0, 0]])
        if g @ np.asarray(n) < 0:
            x["f"], y["f"] = y["f"], x["f"]
        return assemble(x, y)
    yh = lambda z: np.interp(z, [p[0] for p in P][::-1], [(p[1] + h * .5 * p[2]) for p in P][::-1])
    for cle in ("dorsale", "dorsale2"):
        if t.get(cle):
            z0, l, hh = t[cle]
            z = np.linspace(z0 + l / 2, z0 - l / 2, 9)
            base = np.stack([z * 0, yh(z) - .012, z], 1)
            pr = np.array([.35, .85, 1, .95, .85, .74, .64, .56, .30]) * hh
            parts.append(nag((base, base + np.stack([z * 0, pr, -pr * .55], 1)), (1, 0, 0)))
    z = np.linspace(-.14, -.28, 6)                         # anale
    b_ = np.stack([z * 0, -yh(z) + .018, z], 1)
    pr = np.array([.5, 1, .9, .7, .5, .3]) * .09
    parts.append(nag((b_, b_ + np.stack([z * 0, -pr, -pr * .6], 1)), (1, 0, 0)))
    a = np.linspace(-1, 1, 11)                            # caudale
    q = t["queue"]
    b_ = np.stack([a * 0, a * .030, a * 0 - .40], 1)
    parts.append(nag((b_, np.stack([a * 0, a * q * .72, -.42 - q * (.50 + .50 * np.abs(a) ** 1.3)], 1)), (1, 0, 0)))
    for s in (-1, 1):                                      # pectorales et ventrales
        for (y0, z0, l) in ((-.16 * h / .26 * .5, .20, .12), (-.44 * h, .04, .08)):
            x0 = s * e * (.44 if l > .1 else .12)
            c0 = np.array([x0, y0, z0])
            an = np.linspace(-.5, .5, 6)
            d = np.stack([s * .55 * np.cos(an), -.35 + 0 * an, -.80 + an * .4], 1)
            bb = c0 + np.stack([an * 0, an * .02, -an * .02], 1)
            parts.append(nag((bb, bb + d / np.linalg.norm(d, axis=1)[:, None] * (l * (1 - .5 * np.abs(an)))[:, None]), (s * .5, .8, 0)))
    for s in (-1, 1):
        o = np.array([s * e * .5 * (.60 - mu), .030 * h / .26, .38 + mu * .2])
        x = Forme().ajoute(boule(o, .021), "d9c98f" if not t.get("bandeau") else "c9ccd0", 0, lustre=1.).maille(.005, 80)
        q_ = (x["v"] - o) / .021
        x["c"][q_ @ np.array([s, 0, 0.]) > .62] = rgb("080606")
        x["c"][q_ @ _u(np.array((s, .7, .35))) > .95] = 1.
        parts.append(x)
    m = assemble(*parts)
    zs = [.16, .0, -.16, -.32, -.42]
    os_ = [("corps", None, np.array([0, 0, zs[0]]))] + [(f"dos{i}", "corps" if i == 0 else f"dos{i - 1}", np.array([0, 0, z])) for i, z in enumerate(zs[1:])]
    v = m["v"]
    r = np.interp(-v[:, 2], [-zs[0], -zs[1], -zs[2], -zs[3], -zs[4]], [0, .5, 1.5, 2.5, 3.9])
    i = np.floor(r).astype(int)
    m["j"] = np.stack([i, np.minimum(i + 1, 4), i * 0, i * 0], 1)
    m["w"] = np.stack([1 - (r - i), r - i, r * 0, r * 0], 1)
    L = t["L"]
    m["v"] = m["v"] * L
    m["s"] = np.zeros(len(v))
    pos = {n_: q for n_, _, q in os_}
    loc = [(n_, p, (q - (pos[p] if p else 0)) * L) for n_, p, q in os_]

    def film(duree, amp, k=49):
        ts = np.arange(k) / (k - 1)
        R = {"corps": [quat(tourner(0, amp * .30 * S(u + .30), 0)) for u in ts]}
        for j in range(4):
            R[f"dos{j}"] = [quat(tourner(0, amp * (.45 + .32 * j) * S(u - .13 * j), 0)) for u in ts]
        return ts * duree, {n_: np.array(q) for n_, q in R.items()}, {}
    return m, loc, {"nage": film(.9, 11), "repos": film(2.2, 6), "course": film(.35, 20)}, .8 * L


# ------------------------------------------------------------------ la chauve-souris
def chauve_souris():
    f = Forme()
    f.ajoute(gaine([(0, 0, -.05, .008, .008), (0, 0, -.03, .020, .019), (0, .002, .005, .024, .022), (0, .006, .035, .017, .017)]), "4a382c", .006)
    f.ajoute(oeuf((0, .012, .050), (.015, .014, .018)), "57432f", .006)
    f.ajoute(oeuf((0, .008, .066), (.007, .006, .008)), "2b1f1a", .005)
    for s in (-1, 1):
        f.ajoute(gaine([(s * .008, .020, .047, .006, .003), (s * .014, .036, .044, .007, .003), (s * .017, .048, .041, .002, .002)]), "3a2a24", .003)
        f.ajoute(boule((s * .010, .017, .062), .0028), "0a0605", 0, lustre=1.)
    m = f.maille(.0028, 700, lambda p: .0018 * nuage(p, 220, 3))
    os_ = [("corps", None, np.zeros(3))]
    for c, s in (("g", 1), ("d", -1)):
        os_ += [("aile1." + c, "corps", np.array([s * .018, .008, .015])), ("aile2." + c, "aile1." + c, np.array([s * .085, .012, .035]))]
    rang = {o[0]: i for i, o in enumerate(os_)}
    pieces = [poser(m, 0)]
    c0 = rgb("33251f")
    for c, s in (("g", 1), ("d", -1)):
        ep, po = os_[rang["aile1." + c]][2], os_[rang["aile2." + c]][2]
        bouts = [np.array(q) * (s, 1, 1) for q in ((.21, .012, .020), (.185, .008, -.035), (.135, .006, -.062), (.075, .005, -.060), (.016, .002, -.040))]
        haut = [ep]
        nerv = [(po, b) for b in bouts[:4]] + [(ep, bouts[4])]
        # la membrane : festons entre les doigts
        V, F = [po], []
        for i in range(4):
            a, b = bouts[i], bouts[i + 1]
            u = np.linspace(0, 1, 5)
            arcs = a[None] * (1 - u)[:, None] + b[None] * u[:, None]
            arcs += (np.array([po]) - arcs) * (.20 * np.sin(np.pi * u))[:, None]
            k = len(V)
            V += list(arcs)
            F += [(0, k + j, k + j + 1) for j in range(4)]
        k = len(V)
        V += [ep, np.array([s * .016, .002, -.04])]
        F += [(0, k + 1, k)]
        V, F = np.array(V), np.array(F)
        g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        F = np.where((g[:, 1] < 0)[:, None], F[:, ::-1], F)
        x = {"v": V, "n": np.tile([0, 1., 0], (len(V), 1)), "f": F, "c": np.tile(c0, (len(V), 1)) * np.linspace(.9, 1.5, len(V))[:, None], "g": np.full(len(V), .25), "ao": np.ones(len(V))}
        x = assemble(x, dict(x, n=-x["n"], f=F[:, ::-1]))
        for a, b in nerv + [(ep, po)]:
            x = assemble(x, Forme().ajoute(fuseau(a, b, .0030, .0014), "231812", 0).maille(.0022, 60))
        k = np.clip((s * x["v"][:, 0] - .070) / .03, 0, 1)
        k0 = np.clip((s * x["v"][:, 0] - .010) / .02, 0, 1)
        x["j"] = np.tile([rang["aile1." + c], rang["aile2." + c], 0, 0], (len(k), 1))
        x["w"] = np.stack([(1 - k) * k0, k * k0, 1 - k0, k * 0], 1)
        pieces.append(x)
    m = assemble(*pieces)
    m["v"] = m["v"] * 1.5
    m["s"] = np.zeros(len(m["v"]))
    pos = {n_: q for n_, _, q in os_}
    loc = [(n_, p, (q - (pos[p] if p else 0)) * 1.5) for n_, p, q in os_]
    ts = np.arange(17) / 16
    R = {n_: [] for n_ in rang}
    B = []
    for u in ts:
        R["corps"].append(quat(tourner(6 * S(u), 0, 0)))
        B.append((0, -.02 * S(u), 0))
        for c, s in (("g", 1), ("d", -1)):
            R["aile1." + c].append(quat(tourner(0, 0, s * (48 * C(u) + 5))))
            R["aile2." + c].append(quat(tourner(0, s * 30 * max(0, S(u + .5)), s * (32 * C(u - .15) - 10))))
    return m, loc, {"vol": (ts * .20, {n_: np.array(q) for n_, q in R.items()}, {"corps": np.array(B)})}, 1.


GESTES = "gestes" in sys.argv[2:]


def faire(a):
    nom, d = a
    if nom in OISEAUX:
        m, o, A, fo = oiseau(nom, OISEAUX[nom])
    elif nom in POISSONS:
        m, o, A, fo = poisson(nom, POISSONS[nom])
    else:
        m, o, A, fo = chauve_souris()
    if GESTES:                                             # seulement les gestes : le corps ne change pas
        reanimer(f"{d}/{nom}.glb", A)
    else:
        ecrire(f"{d}/{nom}.glb", {"argile": m}, o, A)
    return nom, len(m["f"]), {"marche": fo, "course": fo}


if __name__ == "__main__":
    from multiprocessing import Pool
    d, noms = sys.argv[1], [x for x in sys.argv[2:] if x != "gestes"] or [*OISEAUX, *POISSONS, "chauve_souris"]
    F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/vue3d_allures.json")
    J = json.load(open(F))
    with Pool(4) as p:
        for nom, n, f in p.imap_unordered(faire, [(x, d) for x in noms]):
            J[nom] = f
            print(nom, n, flush=True)
    json.dump(J, open(F, "w"), ensure_ascii=False, indent=1)
