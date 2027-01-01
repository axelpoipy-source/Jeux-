"""Les murs, les sols et les escaliers des grands bâtiments, d'après plans_interieurs.py : piece_<plan>.glb, escalier_<matière>.glb.
python grands_interieurs.py dossier [plans]. Le milieu de la porte à l'origine, le fond vers -z, en mètres, sans plafond.
Deux matières : « bati_mur » (s'efface entre l'oeil et le personnage, la coupe se peint en sombre) et « vitre » (le jour)."""
import os
import sys
from architecture import *
from glb import ecrire
from plans_interieurs import CAGE, EP, NIVEAU, PALIER, VOLEE, batiments

COUPE = "3b302a"                # le dessus des murs, comme tranché
PORTE_H = 2.1
TEINTES = ("e6dcc4", "cfdccb", "e3cdb4", "c6d3da", "e4d3a8", "d9c3bf", "d6d2c4", "bccdbb")
RIDEAUX = ("a8483c", "c9a24a", "4f7389", "7a8f5a", "b9795a", "80607a")
BOIS_P = "6b4630"


class Coque:
    def __init__(s, p, sous=0.):
        s.p, s.b, s.v, s.sous = p, Bat(0), [], sous
        s.H = p.h - (.25 if p.h >= 3 else 0)
        s.logis = p.nom.startswith(("tour_jardin_a", "tour_jardin_b", "tour_jardin_c", "immeuble_a", "immeuble_b", "immeuble_haut"))
        s.meubles = p.corps()[0]

    # ------------------------------------------------ les couleurs d'une salle
    def salle_de(s, x, y):
        for i, (x0, y0, x1, y1) in enumerate(s.p.salles):
            if x0 - .03 <= x <= x1 + .03 and y0 - .03 <= y <= y1 + .03:
                return i
        return -1

    def mouille(s, i):
        x0, y0, x1, y1 = s.p.salles[i]
        return any(n in ("wc", "baignoire", "lavabo") and x0 < x < x1 and y0 < y < y1 for n, x, y, _r in s.p.mob)

    def cuisine(s, i):
        x0, y0, x1, y1 = s.p.salles[i]
        return s.logis and (x1 - x0) * (y1 - y0) < 9 and any(n.startswith("cuisine") and x0 < x < x1 and y0 < y < y1 for n, x, y, _r in s.p.mob)

    def habit(s, i):
        """(mur, soubassement) d'une salle."""
        p = s.p
        pied = p.pied or p.mur + (0.,)
        if i < 0:
            return p.mur, pied
        if s.mouille(i):
            return ("enduit", "e4e2d6"), ("carreau", ("b9cfd0", "d9cdb0", "a9c0a6")[i % 3], 1.45)
        if s.logis:
            return ("enduit", TEINTES[(i * 5 + len(p.nom) + ord(p.nom[-1])) % len(TEINTES)]), ("enduit", "efe9da", .0)
        return p.mur, pied

    # ------------------------------------------------ une face de mur, percée
    def face(s, P, W, l, H, trous, coupes=(), y0=0., vers=.10):
        """P : le coin bas ; W : direction (le dehors de la face à droite de W vu d'en haut... normale = W x Y)."""
        P, W = np.asarray(P, float), np.asarray(W, float)
        n = np.cross(W, Y)
        ts = sorted({0., l, *[t for t in coupes if .02 < t < l - .02], *[t for q in trous for t in q[:2] if 0 < t < l]})
        for a, b in zip(ts[:-1], ts[1:]):
            if b - a < .004:
                continue
            m = P + W * (a + b) / 2 + n * vers
            mur, pied = s.habit(s.salle_de(m[0], m[2]))
            hp = min(pied[2], H)
            ys = sorted({y0, min(.14, H), min(.45, H), hp if hp > .2 else H, H, *[y for q in trous if q[0] < (a + b) / 2 < q[1] for y in q[2:4] if y0 < y < H]})
            for c, d in zip(ys[:-1], ys[1:]):
                my = (c + d) / 2
                if d - c < .004 or any(q[0] < (a + b) / 2 < q[1] and q[2] < my < q[3] for q in trous):
                    continue
                if my < .14:
                    mat, coul, g = "planche", s.p.plinthe, .25
                elif my < hp:
                    mat, coul, g = pied[0], pied[1], .55 if pied[0] == "carreau" else .15
                else:
                    mat, coul, g = mur[0], mur[1], .1
                ao = lambda y: .62 + .38 * min(max(y, 0) / .45, 1) - .22 * max(0, (y - 1.9) / 1.2)
                s.b.poly([P + W * a + Y * c, P + W * b + Y * c, P + W * b + Y * d, P + W * a + Y * d], mat, coul, g, o=P - Y * P[1], ao=np.array([ao(c), ao(c), ao(d), ao(d)]), u=W)

    def dessus(s, x0, z0, x1, z1, y):
        s.b.poly([(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)], "enduit", COUPE, 0)

    # ------------------------------------------------ les murs du tour
    def tour(s):
        p, H = s.p, s.H
        a = p.l / 2
        for cote, P, W, l in (("n", (-a, 0, -p.p), (1, 0, 0), p.l), ("s", (a, 0, 0), (-1, 0, 0), p.l), ("o", (-a, 0, 0), (0, 0, -1), p.p), ("e", (a, 0, -p.p), (0, 0, 1), p.p)):
            P, W = np.array(P, float), np.array(W, float)
            lieu = lambda t: {"n": t + a, "s": a - t, "o": -t, "e": t + p.p}[cote]
            trous, fen_ = [], []
            for c, t, lf, y0, y1, rideau in p.fen:
                if c == cote:
                    m = lieu(t)
                    y1 = min(y1, H - .12)
                    trous.append((m - lf / 2, m + lf / 2, y0, y1))
                    fen_.append((m, lf, y0, y1, rideau))
            if cote == "s" and p.porte:
                trous.append((a - .8, a + .8, 0, 2.3))
            coupes = []
            for c in p.cl:
                if c["bas"]:
                    continue
                droit = c["a"][0] != c["b"][0]
                if cote in "ns" and not droit:
                    coupes.append(lieu(c["a"][0]))
                if cote in "oe" and droit:
                    coupes.append(lieu(c["a"][1]))
            s.face(P, W, l, H, trous, coupes)
            n = np.cross(W, Y)
            e = .24
            if p.air:                                                  # un parapet a son dehors
                s.b.poly([P + W * (l + e) - n * e - Y * 1., P - W * e - n * e - Y * 1., P - W * e - n * e + Y * H, P + W * (l + e) - n * e + Y * H], p.mur[0], p.mur[1])
            q = np.array([P - W * e, P + W * (l + e), P + W * (l + e) - n * e, P - W * e - n * e])
            if p.air:
                s.b.bloc((q[:, 0].mean(), H + .04, q[:, 2].mean()), (np.ptp(q[:, 0]) + .06, .09, np.ptp(q[:, 2]) + .06), "taille", "c9c0ac", g=.2)
            else:
                s.dessus(q[:, 0].min(), q[:, 2].min(), q[:, 0].max(), q[:, 2].max(), H)
            for m, lf, y0, y1, rideau in fen_:
                s.fenetre(P + W * m, W, n, lf, y0, y1, rideau)
        if p.porte:
            s.cadre(np.array([0, 0, 0.]), np.array([1., 0, 0]), 1.6, 2.3, .24, .12)
            s.b.bloc((0, -.06, .35), (2.2, .12, 1.0), "taille", "a79f8c")
            s.b.poly([(-.62, .012, -.15), (.62, .012, -.15), (.62, .012, -.85), (-.62, .012, -.85)], "paille", "7d6a48")
            for q in (-1, 1):                                          # les deux battants, rabattus
                if not s.pris(q * 1.22 - .38, -.1, q * 1.22 + .38, 0):
                    s.b.bloc((q * 1.22, 1.12, -.035), (.76, 2.2, .05), "planche", p.portes_c, g=.3, sans=(5,))
                    s.b.rond((q * 1.52, 1.05, -.06), .03, .03, .04, "metal", "c39a45", 8, .8, axe=(0, 0, -1))

    def fenetre(s, M, W, n, l, y0, y1, rideau):
        """Une embrasure, son châssis, sa vitre, son appui et ses rideaux. n : vers la salle."""
        b = s.b
        f = .13
        A, B = M - W * l / 2, M + W * l / 2
        r = lambda q, y, d=0.: q + Y * y - n * d
        for pts in ([r(A, y0, 0), r(A, y0, f), r(A, y1, f), r(A, y1, 0)], [r(B, y0, f), r(B, y0, 0), r(B, y1, 0), r(B, y1, f)], [r(A, y0, 0), r(B, y0, 0), r(B, y0, f), r(A, y0, f)], [r(A, y1, f), r(B, y1, f), r(B, y1, 0), r(A, y1, 0)]):
            b.poly(pts, "enduit", "e9e2d0", ao=np.array([.9, .9, .9, .9]))
        pane = [r(A, y0, f - .02), r(B, y0, f - .02), r(B, y1, f - .02), r(A, y1, f - .02)]
        if rideau == "vitrail":
            b.poly(pane, "vitrail", "ffffff", .6)
        else:
            v = Bat(0)
            v.poly(pane, "verre", "dfeaf0", .5)
            s.v += v.b
        c = "f0ece0" if s.logis else s.p.portes_c
        cad = lambda p0, p1, e=.05: b.barre(p0, p1, e, e, "enduit", c, cote=n)
        q = f - .04
        cad(r(A, y0 + .025, q), r(B, y0 + .025, q)), cad(r(A, y1 - .025, q), r(B, y1 - .025, q))
        cad(r(A, y0, q), r(A, y1, q)), cad(r(B, y0, q), r(B, y1, q))
        if rideau != "vitrail":
            k = max(1, int(round(l / .75)))
            for i in range(1, k):
                cad(r(A + W * l * i / k, y0, q), r(A + W * l * i / k, y1, q), .04)
            if y1 - y0 > 1.0:
                cad(r(A, y0 + (y1 - y0) * .68, q), r(B, y0 + (y1 - y0) * .68, q), .035)
        t = np.array([l + .16, .05, .17]) if abs(W[0]) > .5 else np.array([.17, .05, l + .16])
        b.bloc(M + Y * (y0 - .02) + n * .045, t, "planche" if not s.p.air else "taille", "d9cfb8" if s.logis else s.p.plinthe, g=.3)
        if isinstance(rideau, int):
            coul = rgb(RIDEAUX[rideau % len(RIDEAUX)])
            b.barre(M - W * (l / 2 + .3) + Y * (y1 + .14) + n * .09, M + W * (l / 2 + .3) + Y * (y1 + .14) + n * .09, .03, .03, "metal", "c39a45", cote=n, g=.7)
            for sg in (-1, 1):
                for i in range(4):                                      # des plis
                    x = sg * (l / 2 + .20 - i * .085)
                    c0, d0 = M + W * (x - .045) + n * (.06 + .03 * (i % 2)), M + W * (x + .045) + n * (.09 - .03 * (i % 2))
                    b.poly([c0 + Y * (y0 - .25), d0 + Y * (y0 - .25), d0 + Y * (y1 + .13), c0 + Y * (y1 + .13)], "enduit", coul * (.92 + .16 * (i % 2)), .05, u=W)

    def pris(s, x0, z0, x1, z1):
        return any(min(x1, m[2]) - max(x0, m[0]) > .02 and min(z1, m[3]) - max(z0, m[1]) > .02 for m in s.meubles) or x0 < -s.p.l / 2 or x1 > s.p.l / 2 or z0 < -s.p.p or z1 > .01 \
            or any(min(x1, m[2]) - max(x0, m[0]) > .09 and min(z1, m[3]) - max(z0, m[1]) > .09 for m in s.p.murs())

    def cadre(s, M, W, l, h, ep, large=.07, c=None):
        """L'encadrement d'une porte, dans l'épaisseur du mur et un peu devant."""
        c = c or s.p.portes_c
        n = np.cross(W, Y)
        t = lambda a, y, z: np.abs(W) * a + Y * y + np.abs(n) * z
        for q in (-1, 1):
            s.b.bloc(M + W * q * (l / 2 + large / 2 - .02) + Y * (h + .04) / 2, t(large, h + .04, ep + .05), "planche", c, g=.3, sans=(2,))
        s.b.bloc(M + Y * (h + .05), t(l + large * 2 - .04, .1, ep + .05), "planche", c, g=.3)

    # ------------------------------------------------ les cloisons
    def cloisons(s):
        p = s.p
        for c in p.cl:
            (x0, y0), (x1, y1) = c["a"], c["b"]
            droit = x0 != x1
            W = np.array([1., 0, 0]) if droit else np.array([0, 0, 1.])
            n = np.cross(W, Y)                                          # droit : +z
            l = (x1 - x0 if droit else y1 - y0) + EP
            P = np.array([x0, 0, y0]) - W * EP / 2
            bas = c["bas"]
            H = bas or s.H
            or_ = x0 if droit else y0
            hp = 2.35 if c["libre"] else PORTE_H
            trous = [(q - or_ + EP / 2 - c["l"] / 2, q - or_ + EP / 2 + c["l"] / 2, 0, H + .01 if bas else hp) for q in c["portes"]]
            coupes = [(d["a"][0] if droit else d["a"][1]) - or_ + EP / 2 for d in p.cl if (d["a"][0] != d["b"][0]) != droit and not d["bas"]]
            s.face(P + n * EP / 2, W, l, H, trous, coupes)
            s.face(P + W * l - n * EP / 2, -W, l, H, [(l - b, l - a, u, v) for a, b, u, v in trous], [l - t for t in coupes])
            for t, sg in ((0, -1), (l, 1)):
                e = P + W * t
                q = [e + n * EP / 2 * sg, e - n * EP / 2 * sg]
                # le bout du mur
                s.b.poly([q[1], q[0], q[0] + Y * H, q[1] + Y * H][::1] if sg > 0 else [q[1], q[0], q[0] + Y * H, q[1] + Y * H], p.mur[0], p.mur[1])
            z = sorted([0, l] + ([t for q in trous for t in q[:2]] if bas else []))
            for a, b in zip(z[::2], z[1::2]):
                A_, B_ = P + W * a, P + W * b
                x = sorted((A_[0], B_[0])) if droit else [x0 - EP / 2, x0 + EP / 2]
                y = [y0 - EP / 2, y0 + EP / 2] if droit else sorted((A_[2], B_[2]))
                if bas:
                    s.b.bloc(((x[0] + x[1]) / 2, H + .03, (y[0] + y[1]) / 2), (x[1] - x[0] + .06, .06, y[1] - y[0] + .06), "planche", p.portes_c, g=.4)
                else:
                    s.dessus(x[0], y[0], x[1], y[1], H)
            if bas:
                continue
            for i, q in enumerate(c["portes"]):
                M = P + W * (q - or_ + EP / 2)
                s.cadre(M, W, c["l"], hp, EP)
                s.b.poly([M - W * c["l"] / 2 + n * EP * .5 + Y * .008, M + W * c["l"] / 2 + n * EP * .5 + Y * .008, M + W * c["l"] / 2 - n * EP * .5 + Y * .008, M - W * c["l"] / 2 - n * EP * .5 + Y * .008], "planche", p.portes_c, .3)
                if c["libre"]:
                    continue
                lw = c["l"] - .04
                dehors = None
                for v in ((1, -1) if s.salle_de(*(M + n * .5)[[0, 2]]) >= 0 else (-1, 1)):
                    for g in (1, -1):                                    # le battant ouvert, à plat contre le mur, là où rien ne gêne
                        C = M + W * g * (c["l"] / 2 + .05 + lw / 2) + n * v * (EP / 2 + .05)
                        e = np.abs(W) * lw / 2 + np.abs(n) * .03
                        if dehors is None and s.salle_de(C[0], C[2]) >= 0 and not s.pris(C[0] - e[0], C[2] - e[2], C[0] + e[0], C[2] + e[2]):
                            dehors = C
                            s.b.bloc(C + Y * 1.03, np.abs(W) * lw + Y * 2.02 + np.abs(n) * .045, "planche", p.portes_c, g=.3)
                            for y in (.62, 1.5):
                                s.b.bloc(C + Y * y + n * v * .024, np.abs(W) * lw * .66 + Y * (.7 if y > 1 else .6) + np.abs(n) * .012, "enduit", rgb(p.portes_c) * 1.18, g=.4)
                            s.b.rond(C + W * g * (lw / 2 - .08) + Y * 1.02 + n * v * .02, .026, .03, .05, "metal", "c39a45", 8, .8, axe=n * v)
                if c["numero"]:
                    v = -1 if s.salle_de(*(M + n * .5)[[0, 2]]) >= 0 else 1
                    s.numero(M - W * v * 0 + W * (c["l"] / 2 + .24) * v + Y * 1.62 + n * v * (EP / 2 + .012), W * v, n * v, c["numero"])

    def numero(s, C, W, n, k):
        """La plaque de laiton et son chiffre."""
        s.b.bloc(C, np.abs(W) * .20 + Y * .24 + np.abs(n) * .02, "metal", "c39a45", g=.7)
        seg = {1: "cf", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg"}[k]
        for q, (x, y, h) in {"a": (0, .07, 0), "g": (0, 0, 0), "d": (0, -.07, 0), "b": (.04, .035, 1), "c": (.04, -.035, 1), "f": (-.04, .035, 1), "e": (-.04, -.035, 1)}.items():
            if q in seg or (k == 1 and q == "b"):
                if k == 1 and q == "f":
                    continue
                s.b.bloc(C + W * x + Y * y + n * .012, np.abs(W) * (.018 if h else .09) + Y * (.085 if h else .018) + np.abs(n) * .008, "enduit", "2a2018")

    def masse(s, x0, z0, x1, z1, H, y0=0.):
        m = .004                                                      # deux masses voisines : jamais deux faces au même endroit
        for P, W, l in (((x0, 0, z1 - m), (1, 0, 0), x1 - x0), ((x1, 0, z0 + m), (-1, 0, 0), x1 - x0), ((x1 - m, 0, z1), (0, 0, -1), z1 - z0), ((x0 + m, 0, z0), (0, 0, 1), z1 - z0)):
            s.face(P, W, l, H, [], y0=y0)
        s.dessus(x0, z0, x1, z1, H)
        if y0 == 0.:
            s.dessus(x0, z0, x1, z1, .025)                            # coupée, elle reste pleine : on n'y voit pas de plancher

    # ------------------------------------------------ la cage d'escalier
    def cage(s):
        if not s.p.esc:
            return []
        x, y, haut, bas = s.p.esc
        d, f, b = CAGE / 2, y - VOLEE - PALIER, s.b
        c = s.p.portes_c
        for q in (-1, 1):
            s.masse(x + q * (d + EP / 2) - EP / 2, f, x + q * (d + EP / 2) + EP / 2, y, s.H)
        if bas:                                                        # le puits, sous le plancher
            g = s.p.mur
            for P, Q in (((x - d, f), (x + d, f)), ((x - d, y), (x - d, f)), ((x + d, f), (x + d, y)), ((x + d, y), (x - d, y))):
                b.poly([(P[0], -NIVEAU, P[1]), (Q[0], -NIVEAU, Q[1]), (Q[0], 0, Q[1]), (P[0], 0, P[1])], *g, ao=np.array([.35, .35, .9, .9]))
            b.poly([(x - d, -NIVEAU, y), (x + d, -NIVEAU, y), (x + d, -NIVEAU, f), (x - d, -NIVEAU, f)], *s.p.sol, ao=.3)
        else:                                                          # un placard sous la volée
            b.bloc((x + d / 2 + .05, 1.45, y - .03), (d - .1, 2.9, .06), "planche", c, g=.25)
            b.bloc((x + d / 2 + .05, 1.0, y + .004), (.8, 1.9, .03), "enduit", rgb(c) * 1.2, g=.4)
            b.rond((x + d / 2 + .36, 1.0, y + .02), .025, .03, .05, "metal", "c39a45", 8, .8, axe=(0, 0, 1))
        if not haut:                                                   # une balustrade au bord du vide
            s.garde((x - d, 0, y - .03), (x - .1, 0, y - .03), c)
            s.garde((x - .05, 0, y), (x - .05, 0, y - VOLEE), c)
        if bas:
            return [(x - d, f, x + d, y) if not haut else None, (x + .0, f, x + d, y) if haut else None]
        return []

    def garde(s, a, e, c, h=1.0):
        a, e = np.asarray(a, float), np.asarray(e, float)
        l = np.linalg.norm(e - a)
        k = max(1, int(l / .16))
        for i in range(k + 1):
            q = a + (e - a) * i / k
            g = .05 if i in (0, k) else .022
            s.b.bloc(q + Y * h / 2, (g, h, g), "metal", "35363a", g=.4, sans=(2,))
        s.b.barre(a + Y * h, e + Y * h, .07, .05, "planche", c, cote=Y, g=.45)

    # ------------------------------------------------ le sol
    def sol(s, trous):
        p = s.p
        a = p.l / 2
        R = [(-a, -p.p, a, 0.)]
        for t in [t for t in trous if t]:
            N = []
            for r in R:
                x0, y0, x1, y1 = max(r[0], t[0]), max(r[1], t[1]), min(r[2], t[2]), min(r[3], t[3])
                if x0 >= x1 or y0 >= y1:
                    N.append(r)
                    continue
                N += [q for q in ((r[0], r[1], r[2], y0), (r[0], y1, r[2], r[3]), (r[0], y0, x0, y1), (x1, y0, r[2], y1)) if q[2] - q[0] > .01 and q[3] - q[1] > .01]
            R = N
        plan = lambda q, h, m, c, g, ao=1.: s.b.poly([(q[0], h, q[3]), (q[2], h, q[3]), (q[2], h, q[1]), (q[0], h, q[1])], m, c, g, ao=ao)
        m, c = p.sol
        g = {"planche": .32, "carreau": .5, "beton": .25}.get(m, .12)
        for r in R:
            plan(r, 0, m, c, g, .88)
        for i, (x0, y0, x1, y1) in enumerate(p.salles):                # chaque salle : son sol, sombre au pied des murs
            if any(t and min(x1, t[2]) - max(x0, t[0]) > .05 and min(y1, t[3]) - max(y0, t[1]) > .05 for t in trous) or (p.esc and x0 < p.esc[0] < x1 and y0 < p.esc[1] - 1 < y1):
                continue
            mi, ci, gi = m, c, g
            if s.mouille(i):
                mi, ci, gi = "carreau", ("c9d3d0", "d8ccb4", "b9c8b4")[i % 3], .55
            elif s.cuisine(i):
                mi, ci, gi = "carreau", "c9a98a", .45
            elif s.logis:
                ci = ("a9794c", "8f633e", "b98a58", "9a7350")[(i * 3 + len(s.p.mob)) % 4]
            e = min(.45, (x1 - x0) / 3, (y1 - y0) / 3)
            o, q = [(x0, y1), (x1, y1), (x1, y0), (x0, y0)], [(x0 + e, y1 - e), (x1 - e, y1 - e), (x1 - e, y0 + e), (x0 + e, y0 + e)]
            h = .006
            for k in range(4):
                A_, B_, C_, D_ = o[k], o[(k + 1) % 4], q[(k + 1) % 4], q[k]
                s.b.poly([(A_[0], h, A_[1]), (B_[0], h, B_[1]), (C_[0], h, C_[1]), (D_[0], h, D_[1])], mi, ci, gi, ao=np.array([.55, .55, 1, 1]), u=(1, 0, 0))
            plan((x0 + e, y0 + e, x1 - e, y1 - e), h, mi, ci, gi)

    def dehors(s):
        """Vu d'un toit : le sol loin en bas, des maisons, des arbres."""
        b, h, r = s.b, -s.sous, np.random.default_rng(len(s.p.nom))
        b.rond((0, h - .1, -s.p.p / 2), 190, 190, .1, "enduit", "6f8a4e", 40, 0)
        z0 = -s.p.p / 2
        for i in range(130):
            a, d = r.uniform(0, 6.28), r.uniform(26, 150)
            x, z = np.cos(a) * d, z0 + np.sin(a) * d
            if i % 3:
                t = r.uniform(3, 6)
                b.rond((x, h, z), t * .45, .2, t * 1.3, "enduit", ("3f6a30", "55803c", "6f9348")[i % 3], 9, .05, False, galbe=[(0, .2), (.18, t * .5), (.55, t * .48), (.85, t * .26), (1, .05)])
            else:
                l, p_, e, c = r.uniform(6, 11), r.uniform(6, 9), r.uniform(4, 7), ("8f4a34", "7a4a3c", "5f6268")[i // 3 % 3]
                b.bloc((x, h + e / 2, z), (l, e, p_), "enduit", ("d9cdb0", "c9b08c", "b98a6a")[i // 3 % 3], sans=(2, 3))
                l, p_, u, w = l / 2 + .3, p_ / 2 + .3, h + e - .1, h + e + 2.6
                for q in (1, -1):
                    b.poly([(x - l * q, u, z + p_ * q), (x + l * q, u, z + p_ * q), (x + l * q, w, z), (x - l * q, w, z)], "tuile", c)
                    b.poly([(x + l * q, u, z + p_ * q), (x + l * q, u, z - p_ * q), (x + l * q, w, z)], "enduit", "d9cdb0")

    def rendre(s):
        s.tour()
        s.cloisons()
        for r in s.p.plein:
            s.masse(r[0], r[1], r[2], r[3], s.H)
        s.sol(s.cage())
        if s.p.air:
            s.dehors()
        o = {"bati_mur": assemble(*s.b.b)}
        if s.v:
            o["vitre"] = assemble(*s.v)
        return o


def escalier(mat):
    """Un tour complet : neuf marches à gauche vers le fond, un palier, neuf marches à droite en revenant. De 0 à 3,2 m."""
    b = Bat(0)
    m, c, lim, rc = {"bois": ("planche", "8c6240", "5d3f28", "6b4630"), "pierre": ("taille", "c6bda8", "a89f8c", "6b4630"), "fer": ("metal", "6f7478", "3b3f42", "2e3033")}[mat]
    d, n = CAGE / 2, 9
    dy, dz = NIVEAU / 2 / n, VOLEE / n
    for q, y0, sens in ((-1, 0., 1), (1, NIVEAU / 2, -1)):
        xm = q * (d + .1) / 2
        l = d - .1
        for i in range(n):
            z = -(i + .5) * dz if sens > 0 else -VOLEE + (i + .5) * dz
            y = y0 + (i + 1) * dy
            b.bloc((xm, y - .03, z + .02 * sens), (l, .06, dz + .05), m, c, g=.3)
            b.bloc((xm, y - .03 - dy / 2, z + sens * dz / 2), (l, dy, .03), m, lim, g=.15)
        for e in (q * .12, q * (d - .03)):                              # les limons
            A_, B_ = np.array([e, y0 - .04, 0 if sens > 0 else -VOLEE]), np.array([e, y0 + NIVEAU / 2 - .04, -VOLEE if sens > 0 else 0])
            b.barre(A_, B_, .06, .30, m, lim, cote=(0, 1, 0))
        # le dessous
        A_, B_ = np.array([0, y0 - .16, 0 if sens > 0 else -VOLEE]), np.array([0, y0 + NIVEAU / 2 - .16, -VOLEE if sens > 0 else 0])
        x0, x1 = (-d, -.1) if q < 0 else (.1, d)
        k = [(x0, *A_[1:]), (x1, *A_[1:]), (x1, *B_[1:]), (x0, *B_[1:])]
        b.poly(k if sens < 0 else k[::-1], "enduit", "cfc6b2" if mat != "fer" else "4a4e51", ao=.6, deux=True)
        # la rampe
        for i in range(n + 1):
            z = -i * dz if sens > 0 else -VOLEE + i * dz
            y = y0 + i * dy
            b.bloc((q * .07, y + .48, z), (.03 if 0 < i < n else .07, .96, .03 if 0 < i < n else .07), "metal" if mat != "bois" else "planche", "35363a" if mat != "bois" else lim, g=.4)
        b.barre((q * .07, y0 + .96, 0 if sens > 0 else -VOLEE), (q * .07, y0 + .96 + NIVEAU / 2, -VOLEE if sens > 0 else 0), .07, .06, "planche", rc, cote=(1, 0, 0), g=.5)
    b.bloc((0, NIVEAU / 2 - .08, -VOLEE - PALIER / 2), (CAGE, .16, PALIER), m, c, g=.3)
    return {"bati_mur": assemble(*b.b)}


def une(a):
    nom, p, sous, d = a
    o = escalier(nom) if p is None else Coque(p, sous).rendre()
    ecrire(f"{d}/{'escalier_' if p is None else 'piece_'}{nom}.glb", o)
    return nom, sum(len(m["f"]) for m in o.values())


if __name__ == "__main__":
    from multiprocessing import Pool
    d = sys.argv[1]
    os.makedirs(d, exist_ok=True)
    T = {}
    for b in batiments().values():
        for k, i in enumerate(b["suite"]):
            T[b["etages"][i].nom] = (b["etages"][i], k * NIVEAU)
    L = [(n, p, h, d) for n, (p, h) in T.items()] + [(m, None, 0, d) for m in ("bois", "pierre", "fer")]
    with Pool(4) as q:
        for n, t in q.imap_unordered(une, [x for x in L if not sys.argv[2:] or x[0] in sys.argv[2:]]):
            print(n, t, flush=True)
