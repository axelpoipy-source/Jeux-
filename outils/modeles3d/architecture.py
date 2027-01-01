"""La boîte à outils de ce qui est bâti après le campement : murs percés de fenêtres et de portes, toits en rangs de tuiles,
tours, colonnes, colombages, cheminées. Les matières (briques, tuiles, verre…) sont dessinées par bati.gdshader, en mètres :
ici on ne fait que les volumes. La façade regarde +z et se tient sur z = 0 ; le bâtiment s'étend vers -z."""
import numpy as np
from bati import *
from argile import _v
from nature import _u, feuilles

_rgb = rgb


def rgb(c):
    return _rgb(c) if isinstance(c, str) else np.asarray(c, float)


MAT = {n: i for i, n in enumerate("enduit brique taille moellon tuile ardoise planche clin tole beton vitre paille pave vitrail solaire metal vernis carreau verre toile eau terre lumiere romaine parpaing jardin".split())}
BOISB = "6a4a30"
Y = np.array([0, 1., 0])


class Bat:
    def __init__(s, L):
        s.L, s.a, s.b = L, [], []

    # ---------------------------------------------------------------- les faces
    def brut(s, v, n, f, mat, c, uv, g=.1, ao=1.):
        k = len(v)
        c = np.broadcast_to(rgb(c) if isinstance(c, str) else np.asarray(c, float), (k, 3)).copy()
        s.b.append({"v": np.asarray(v, float), "n": _u(np.asarray(n, float)), "f": np.asarray(f, np.int64), "c": c, "g": np.full(k, float(g)), "ao": np.broadcast_to(ao, (k,)).astype(float).copy(),
                    "s": np.full(k, (MAT[mat] + .5) / 64), "uv2": np.asarray(uv, float)})

    def poly(s, pts, mat, c, g=.1, o=None, ao=1., deux=False, u=None):
        """Une face plate et convexe, tournant dans le sens inverse des aiguilles vue du dehors."""
        p = np.asarray(pts, float)
        n = _u(np.cross(p[1] - p[0], p[-1] - p[0]))
        if u is None:
            u = _u(np.cross(Y, n)) if abs(n[1]) < .98 else np.array([1., 0, 0])
        u = _u(np.asarray(u, float))
        w = np.cross(n, u)
        o = np.zeros(3) if o is None else np.asarray(o, float)
        uv = np.stack([(p - o) @ u, (p - o) @ w], 1)
        k = len(p)
        f = np.array([(0, i, i + 1) for i in range(1, k - 1)])
        s.brut(p, np.tile(n, (k, 1)), f, mat, c, uv, g, ao)
        if deux:
            s.brut(p - n * .004, np.tile(-n, (k, 1)), f[:, ::-1], mat, c, uv, g, ao)      # l'épaisseur d'une étoffe : deux faces au même endroit scintillent

    def bloc(s, c, t, mat, coul, rot=(0, 0, 0), g=.1, sans=(), ao=1., repere=None):
        """Une boîte ; sans : les faces à omettre (x- x+ y- y+ z- z+, numérotées de 0 à 5)."""
        c, h = np.asarray(c, float), np.asarray(t, float) / 2
        m = tourner(*rot).T if repere is None else repere
        for ax in range(3):
            i, j = (ax + 1) % 3, (ax + 2) % 3
            for sg in (0, 1):
                if ax * 2 + sg in sans:
                    continue
                e = np.eye(3)
                q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                if not sg:
                    q = q[::-1]
                p = np.array([e[ax] * h[ax] * (1 if sg else -1) + e[i] * h[i] * a + e[j] * h[j] * b for a, b in q])
                # le fil et les rangs suivent la boîte : v est « le haut » de la face
                n = e[ax] * (1 if sg else -1)
                w = e[1] if ax != 1 else e[2]
                u = np.cross(w, n)
                uv = np.stack([p @ u + (c @ u if repere is None and not any(rot) else 0), p @ w + (c @ w if repere is None and not any(rot) else 0)], 1)
                s.brut(p @ m + c, np.tile(n @ m, (4, 1)), [(0, 1, 2), (0, 2, 3)], mat, coul, uv, g, ao)

    def barre(s, a, b, l, e, mat="planche", c=BOISB, cote=None, g=.15):
        """Une poutre de a à b, large de l, épaisse de e vers « cote »."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        L_ = np.linalg.norm(d)
        if L_ < 1e-5:
            return
        d = d / L_
        z = np.array([0, 0, 1.]) if cote is None else np.asarray(cote, float)
        if abs(d @ _u(z)) > .95:
            z = np.array([1., 0, 0])
        z = _u(z - d * (z @ d))
        x = np.cross(d, z)
        s.bloc((a + b) / 2, (l, L_, e), mat, c, g=g, repere=np.stack([x, d, z]))

    def rond(s, p, r0, r1, h, mat, c, n=None, g=.1, haut=True, bas=False, matiere_haut=None, c_haut=None, axe=None, galbe=None, dedans=False):
        """Un fût, un cône, une tour : du rayon r0 au pied p à r1 en haut. galbe : liste (part, rayon)."""
        k = n or [28, 14, 8][s.L]
        p = np.asarray(p, float)
        prof = galbe or [(0, r0), (1, r1)]
        a = np.arange(k + 1) / k * 2 * np.pi
        e = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
        rm = max(x[1] for x in prof)
        V, N, U = [], [], []
        for i, (t, r) in enumerate(prof):
            q0, q1 = prof[max(i - 1, 0)], prof[min(i + 1, len(prof) - 1)]
            dr, dh = q1[1] - q0[1], (q1[0] - q0[0]) * h
            V.append(e * r + Y * t * h)
            N.append(_u(e * dh - Y * dr))
            U.append(np.stack([a * rm, np.full(k + 1, t * h if abs(dr) < abs(dh) * 2 else np.hypot(t * h, prof[0][1] - r))], 1))
        V, N, U = np.concatenate(V), np.concatenate(N), np.concatenate(U)
        i, j = np.meshgrid(np.arange(len(prof) - 1), np.arange(k), indexing="ij")
        q = (i * (k + 1) + j).ravel()
        F = np.r_[np.c_[q, q + 1, q + k + 2], np.c_[q, q + k + 2, q + k + 1]]
        m = np.eye(3)
        if axe is not None:
            d = _u(np.asarray(axe, float))
            x = _u(np.cross(d, Y if abs(d[1]) < .9 else np.array([0, 0, 1.])))
            m = np.stack([x, d, np.cross(x, d)])
        if dedans:
            N, F = -N, F[:, ::-1]
        s.brut(V @ m + p, N @ m, F, mat, c, U + (0, p[1] if axe is None else 0), g)
        for oui, t, r, sg in ((haut, prof[-1][0], prof[-1][1], 1), (bas, 0, prof[0][1], -1)):
            if oui and r > .01:
                w = np.r_[[[0, 0, 0]], e[:-1] * r] + Y * t * h
                f = np.array([(0, 1 + z, 1 + (z + 1) % k) for z in range(k)])
                s.brut(w @ m + p, np.tile(Y * sg @ m, (k + 1, 1)), f if sg > 0 else f[:, ::-1], matiere_haut or mat, c_haut or c, w[:, [0, 2]], g)

    def boule(s, p, r, mat, c, g=.1, demi=False, aplati=1., n=None):
        m = 7 if s.L == 0 else 4
        t = np.linspace(0 if demi else -np.pi / 2 + .02, np.pi / 2 - .02, m)
        h = r * aplati
        g_ = [((np.sin(x) - (0 if demi else -1)) / (1 if demi else 2), np.cos(x) * r) for x in t]
        s.rond(np.asarray(p, float) - (0 if demi else Y * h), r, 0, h * (1 if demi else 2), mat, c, n, g, False, False, galbe=g_)

    # ---------------------------------------------------------------- les murs
    def mur(s, a, b, h, mat, c, trous=(), y0=0., pignon=0., ep=.14, g=.1, pend=None):
        """Un mur du pied a au pied b (de gauche à droite vu du dehors), percé ; pignon : la pointe au-dessus."""
        a, b = np.array([a[0], 0, a[1]], float), np.array([b[0], 0, b[1]], float)
        W = np.linalg.norm(b - a)
        u = (b - a) / W
        n = np.cross(u, Y)
        P = lambda x, y, z=0.: a + u * x + Y * (y + y0) + n * z
        o = -(P(W / 2, 0)) * 0
        def face(q, m=mat, k=c, gg=g, z=0.):
            s.poly([P(x, y, z) for x, y in q], m, k, gg)
        trous = [dict(t) for t in trous]
        for t in trous:
            t["x0"], t["x1"] = t["x"] - t["l"] / 2, t["x"] + t["l"] / 2
            t["y1"] = t["y"] + t["h"]
        if s.L < 2 and trous:
            X = sorted({0., W, *[t["x0"] for t in trous], *[t["x1"] for t in trous]})
            for x0, x1 in zip(X[:-1], X[1:]):
                m_, y = (x0 + x1) / 2, 0.
                for t in sorted((t for t in trous if t["x0"] < m_ < t["x1"]), key=lambda t: t["y"]):
                    if t["y"] > y + 1e-4:
                        face([(x0, y), (x1, y), (x1, t["y"]), (x0, t["y"])])
                    y = t["y1"]
                if h > y + 1e-4:
                    face([(x0, y), (x1, y), (x1, h), (x0, h)])
        else:
            face([(0, 0), (W, 0), (W, h), (0, h)])
        if pignon:
            face([(0, h), (W, h), (W / 2, h + pignon)])
        for t in trous:
            s._ouvrir(t, P, u, n, mat, c, ep, g)
        return P

    def _ouvrir(s, t, P, u, n, mat, c, ep, g):
        x0, x1, y0, y1, l, h = t["x0"], t["x1"], t["y"], t["y1"], t["l"], t["h"]
        R = np.stack([u, Y, n])
        def loc(x, y, z, tx, ty, tz, m, k, gg=.12, **o):
            s.bloc(P(x, y, z), (tx, ty, tz), m, k, repere=R, g=gg, **o)
        porte = t.get("porte")
        cadre = t.get("cadre", "5b4029" if porte else "d8d0c0")
        fond = ("enduit", "120e0c") if porte == "ouverte" else ((t.get("mat", "planche"), t.get("c", "6b4428")) if porte else (t.get("verre", "vitre"), cadre))
        z = -ep if s.L < 2 else .012
        q = [P(x0, y0, z), P(x1, y0, z), P(x1, y1, z), P(x0, y1, z)]
        s.poly(q, *fond, g=.12, o=P((x0 + x1) / 2, y0, 0) if not porte else P(x0, y0, 0))
        if s.L == 2:
            return
        arc = t.get("arc", 0)                                       # flèche de l'arc
        jamb = t.get("jambage", c)
        s.poly([P(x0, y0, 0), P(x0, y0, z), P(x0, y1, z), P(x0, y1, 0)], "enduit", rgb(jamb) * .8)
        s.poly([P(x1, y0, z), P(x1, y0, 0), P(x1, y1, 0), P(x1, y1, z)], "enduit", rgb(jamb) * .8)
        s.poly([P(x0, y0, 0), P(x1, y0, 0), P(x1, y0, z), P(x0, y0, z)], "enduit", rgb(jamb) * .9)
        if not arc:
            s.poly([P(x0, y1, z), P(x1, y1, z), P(x1, y1, 0), P(x0, y1, 0)], "enduit", rgb(jamb) * .6)
        else:
            k = [10, 6][s.L]
            w = np.linspace(np.pi, 0, k + 1)
            if t.get("ogive"):                                       # brisé : deux arcs qui se croisent
                X = np.linspace(-1, 1, k + 1)
                C = [(x0 + (x + 1) / 2 * l, y1 - arc + arc * np.sqrt(max(0, 1 - ((abs(x) + .55) / 1.55) ** 2)) / np.sqrt(1 - (.55 / 1.55) ** 2)) for x in X]
            else:
                C = [((x0 + x1) / 2 + np.cos(v) * l / 2, y1 - arc + np.sin(v) * arc) for v in w]
            for (xa, ya), (xb, yb) in zip(C[:-1], C[1:]):
                s.poly([P(xa, ya), P(xb, yb), P(xb, y1 + 1e-3), P(xa, y1 + 1e-3)], mat, c, g)
                s.poly([P(xa, ya, z), P(xb, yb, z), P(xb, yb, 0), P(xa, ya, 0)], "enduit", rgb(jamb) * .6)
            if t.get("claveaux") and s.L == 0:                       # l'encadrement suit l'arc
                e = t.get("large", .13)
                for (xa, ya), (xb, yb) in zip(C[:-1], C[1:]):
                    d = np.array([yb - ya, -(xb - xa)])
                    d = -d / max(np.hypot(*d), 1e-6) * e
                    s.poly([P(xa, ya, .035), P(xb, yb, .035), P(xb + d[0], yb + d[1], .035), P(xa + d[0], ya + d[1], .035)], "enduit", rgb(t["claveaux"]) * (1. if int(xa * 50) % 2 else .88))
                    s.poly([P(xa + d[0], ya + d[1], .035), P(xb + d[0], yb + d[1], .035), P(xb + d[0], yb + d[1], 0), P(xa + d[0], ya + d[1], 0)], "enduit", t["claveaux"])
                    s.poly([P(xa, ya, 0), P(xb, yb, 0), P(xb, yb, .035), P(xa, ya, .035)], "enduit", rgb(t["claveaux"]) * .6)
                for x in (x0 - e / 2, x1 + e / 2):
                    loc(x, (y0 + y1 - arc) / 2, .017, e, h - arc, .036, "taille" if e > .12 else "enduit", t["claveaux"])
        m = (x0 + x1) / 2
        if porte and porte != "ouverte":
            for y in (.22, .74):
                if t.get("fer", True) and s.L == 0:
                    loc(m, y0 + h * y, z + .012, l * .86, .055, .022, "metal", "2a2624", .5)
            if s.L == 0:
                s.boule(P(m + l * .34, y0 + h * .47, z + .035), .030, "metal", t.get("poignee", "a88a4a"), .7, n=8)
                if t.get("battants"):
                    loc(m, y0 + h / 2, z + .008, .03, h, .02, "enduit", "1d1511")
        if porte:
            if t.get("seuil", True):
                loc(m, y0 - .02 if y0 > .05 else .03, .14, l + .30, .10, .34, "taille", t.get("pierre", "a89f8e"))
        elif s.L == 0 or l > .7:
            e = .045
            if not t.get("nu"):
                loc(x0 + e / 2, (y0 + y1) / 2, z + .02, e, h, .05, "enduit", cadre)
                loc(x1 - e / 2, (y0 + y1) / 2, z + .02, e, h, .05, "enduit", cadre)
                loc(m, y0 + e / 2, z + .02, l, e, .05, "enduit", cadre)
                if not arc:
                    loc(m, y1 - e / 2, z + .02, l, e, .05, "enduit", cadre)
            if t.get("appui"):
                loc(m, y0 - .04, .05, l + .18, .08, .16, "enduit", t["appui"])
        if t.get("linteau") and not arc:
            loc(m, y1 + .07, .015, l + .26, .15, .06, t.get("mat_linteau", "enduit"), t["linteau"])
        if t.get("volets") and s.L < 2:
            for sg, x in ((-1, x0 - l * .27), (1, x1 + l * .27)):
                loc(x, (y0 + y1) / 2, .03, l * .5, h, .04, "planche", t["volets"], sans=(4,))

    def boite(s, l, p, h, mat, c, av=(), ar=(), g_=(), d=(), x=0., z=0., y0=0., pignon=0., axe="x", **k):
        """Quatre murs : façade av (de gauche à droite), arrière ar, côté gauche g_, côté droit d. axe : la faîtière."""
        x0, x1, z0 = x - l / 2, x + l / 2, z - p
        pz, px = (pignon, 0) if axe == "z" else (0, pignon)
        s.mur((x0, z), (x1, z), h, mat, c, av, y0, pz, **k)
        s.mur((x1, z), (x1, z0), h, mat, c, d, y0, px, **k)
        s.mur((x1, z0), (x0, z0), h, mat, c, ar, y0, pz, **k)
        s.mur((x0, z0), (x0, z), h, mat, c, g_, y0, px, **k)

    # ---------------------------------------------------------------- les toits
    PAS = {"tuile": .19, "vernis": .19, "ardoise": .155, "romaine": .36, "paille": .34, "planche": .5, "tole": 9., "metal": 9., "verre": 9., "vitre": 9.}

    def pan(s, a, b, c_, d, mat, c, ep=.07, g=.12, dessous="5a4029", u=None):
        """Un pan de toit : a, b le bas (gauche, droite vu du dehors), d, c le haut ; ses rangs se chevauchent."""
        a, b, c_, d = (np.asarray(x, float) for x in (a, b, c_, d))
        n = _u(np.cross(b - a, (c_ + d) / 2 - (a + b) / 2))
        u = _u(b - a)
        w = np.cross(n, u)
        H = max((d - a) @ w, (c_ - b) @ w)
        pas = s.PAS.get(mat, 9.)
        k = 1 if s.L == 2 or pas > H else int(np.ceil(H / pas)) if s.L == 0 else int(np.ceil(H / (pas * 4)))
        pas = H / k if pas > H or s.L == 2 else pas * (1 if s.L == 0 else 4)
        e = 0 if k == 1 else (.030 if mat != "paille" else .075)
        m = (a + b) / 2
        def au(t, k_):
            return (a + (d - a) * t, b + (c_ - b) * t)
        for i in range(k):
            t0, t1 = i * pas / H, min(1., (i + 1) * pas / H)
            (p0, q0), (p1, q1) = au(t0, 0), au(t1, 0)
            q = [p0 + n * (ep + e), q0 + n * (ep + e), q1 + n * ep, p1 + n * ep]
            if np.linalg.norm(q[2] - q[3]) < .02:
                q = q[:3]
            p = np.array(q)
            uv = np.stack([(p - m) @ u, (p - a) @ w], 1)
            uv[:2, 1] = i * pas + 1e-4
            uv[2:, 1] = t1 * H - 1e-4
            s.brut(p, np.tile(n, (len(p), 1)), [(0, 1, 2), (0, 2, 3)][:len(p) - 2], mat, c, uv, g)
            if e:
                r = [p0 + n * (ep - (.05 if i == 0 else 0)), q0 + n * (ep - (.05 if i == 0 else 0)), q0 + n * (ep + e), p0 + n * (ep + e)]
                s.brut(r, np.tile(-w, (4, 1)), [(0, 1, 2), (0, 2, 3)], "enduit" if mat != "paille" else "paille", (rgb(c) if isinstance(c, str) else c) * .5, [((x - m) @ u, 0) for x in r], .1)
        s.poly([b, a, d, c_] if np.linalg.norm(c_ - d) > .02 else [b, a, d], "planche", dessous, u=u if s.L else None)
        if ep:
            for p, q, sg in ((a, d, 1), (b, c_, -1)):
                r = [p, p + n * (ep + e), q + n * (ep + e), q] if sg > 0 else [p + n * (ep + e), p, q, q + n * (ep + e)]
                s.poly(r[::-1] if sg > 0 else r[::-1], "enduit" if mat != "paille" else "paille", (rgb(c) if isinstance(c, str) else c) * .62)
            r = [a, b, b + n * ep, a + n * ep]
            s.poly(r, "enduit" if mat != "paille" else "paille", (rgb(c) if isinstance(c, str) else c) * .6)

    def faite(s, a, b, c, r=.085, pas=.34):
        a, b = np.asarray(a, float), np.asarray(b, float)
        l = np.linalg.norm(b - a)
        d = (b - a) / l
        k = max(1, int(l / pas)) if s.L == 0 else 1
        for i in range(k):
            p = a + (b - a) * i / k
            s.rond(p, r * 1.12 if k > 1 else r, r, l / k, "enduit", rgb(c) * (.86 + .28 * ((i * 7) % 5) / 5), [8, 6, 4][s.L], .12, i == k - 1, i == 0, axe=d)

    def toit2(s, l, p, y, h, mat, c, x=0., z=0., axe="x", deb=.30, cote=.22, faite=None, rive=None, ep=.07, dessous="5a4029"):
        """Un toit à deux pans sur un rectangle (façade en z, profondeur p) ; deb : le bas déborde, cote : les pignons aussi."""
        L_, W = (l, p) if axe == "x" else (p, l)
        k = h / (W / 2)
        yb = y - deb * k
        def Q(a, y_, t):                                             # a : le long de la faîtière ; t : en travers
            return (x + a, y_, z - p / 2 + t) if axe == "x" else (x + t, y_, z - p / 2 - a)
        A = L_ / 2 + cote
        for sg in (1, -1):
            s.pan(Q(-A * sg, yb, sg * (W / 2 + deb)), Q(A * sg, yb, sg * (W / 2 + deb)), Q(A * sg, y + h, 0), Q(-A * sg, y + h, 0), mat, c, ep, dessous=dessous)
        if faite is not False:
            s.faite(Q(-A - .01, y + h + ep * 1.05, 0), Q(A + .01, y + h + ep * 1.05, 0), faite or c)
        if rive and s.L < 2:
            for a in (-A, A):
                for sg in (1, -1):
                    s.barre(Q(a, yb - .03, sg * (W / 2 + deb)), Q(a, y + h - .03, 0), .035, .17, "planche", rive, cote=np.cross(np.subtract(Q(a, y + h, 0), Q(a, yb, sg * (W / 2 + deb))), np.subtract(Q(1, 0, 0), Q(0, 0, 0))))

    def croupe(s, l, p, y, h, mat, c, x=0., z=0., deb=.30, faite=None, ep=.07, part=.5, dessous="5a4029"):
        """Un toit à quatre pans ; part : ce que chaque bout prend sur la faîtière (0.5 du petit côté : pente égale)."""
        long_x = l >= p
        W = min(l, p)
        k = h / (W / 2)
        yb = y - deb * k
        X, Z = l / 2 + deb, p / 2 + deb
        c0 = np.array([x, 0, z - p / 2])
        f = max(0., (max(l, p) / 2 + deb) - (W / 2 + deb) * part * 2)
        e = np.array([f, 0, 0]) if long_x else np.array([0, 0, f])
        co = [c0 + (-X, yb, Z), c0 + (X, yb, Z), c0 + (X, yb, -Z), c0 + (-X, yb, -Z)]
        t1, t2 = c0 - e + Y * (y + h), c0 + e + Y * (y + h)
        if long_x:
            P_ = [(co[0], co[1], t2, t1), (co[1], co[2], t2, t2), (co[2], co[3], t1, t2), (co[3], co[0], t1, t1)]
            ar = [(co[0], t1), (co[3], t1), (co[1], t2), (co[2], t2)]
        else:
            P_ = [(co[0], co[1], t2, t2), (co[1], co[2], t1, t2), (co[2], co[3], t1, t1), (co[3], co[0], t2, t1)]
            ar = [(co[0], t2), (co[1], t2), (co[2], t1), (co[3], t1)]
        for q in P_:
            s.pan(*q, mat, c, ep, dessous=dessous)
        if faite is not False and s.L < 2:
            for a, b in ar:
                s.faite(a + Y * ep, b + Y * ep, faite or c, .07)
        if f > .05 and faite is not False:
            s.faite(t1 + Y * ep, t2 + Y * ep, faite or c)

    def fleche(s, p, r, h, mat, c, n=None, deb=.12, bout=None):
        """Un toit pointu : rond (n None) ou à pans (n = 4, 8), posé sur p ; ses rangs montent jusqu'à la pointe."""
        p = np.asarray(p, float)
        k = n or [22, 12, 8][s.L]
        a = (np.arange(k + 1) + (.5 if n else 0)) / k * 2 * np.pi
        R = (r + deb) / (np.cos(np.pi / k) if n else 1)
        e = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
        lo = np.hypot(R, h)
        pas = s.PAS.get(mat, 9.)
        m = 1 if s.L == 2 else int(np.ceil(lo / pas / (1 if s.L == 0 else 4)))
        for i in range(m):
            t0, t1 = i / m, (i + 1) / m
            for j in range(k):
                q = [p + e[j] * R * (1 - t0) * 1.0 + Y * h * t0, p + e[j + 1] * R * (1 - t0) + Y * h * t0, p + e[j + 1] * R * (1 - t1) + Y * h * t1, p + e[j] * R * (1 - t1) + Y * h * t1]
                nn = _u(np.cross(q[1] - q[0], p + Y * h - q[0]))
                o = nn * (.028 if m > 1 else 0)
                q[0], q[1] = q[0] + o, q[1] + o
                lg = 2 * np.pi * R / k
                N = np.tile(nn, (4, 1)) if n else _u(np.stack([e[j], e[j + 1], e[j + 1], e[j]]) * h + Y * R)
                U = np.array([(lg * j - lg * k / 2, t0 * lo), (lg * (j + 1) - lg * k / 2, t0 * lo), (lg * (j + 1 - t1 / 2) - lg * k / 2, t1 * lo - 1e-4), (lg * (j + t1 / 2) - lg * k / 2, t1 * lo - 1e-4)])
                s.brut(q, N, [(0, 1, 2), (0, 2, 3)] if i < m - 1 else [(0, 1, 2)], mat, c, U, .12)
                if m > 1:
                    s.brut([q[0] - o * 1.6, q[1] - o * 1.6, q[1], q[0]], np.tile(-Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "enduit", rgb(c) * .45, np.zeros((4, 2)) - .1)
        w = np.array([p + x * R for x in e[:-1]])
        s.poly(w[::-1], "planche", "4a3624")
        if bout and s.L < 2:
            s.rond(p + Y * (h - .06), .035, .02, .28, "metal", bout, 6, .7)
            s.boule(p + Y * (h + .24), .055, "metal", bout, .7, n=8)

    # ---------------------------------------------------------------- les détails
    def cheminee(s, p, h, t=(.5, .4), mat="brique", c="8a4a34", pots=1, couronne="8f877a"):
        p = np.asarray(p, float)
        s.bloc(p + Y * h / 2, (t[0], h, t[1]), mat, c, sans=(2,))
        s.bloc(p + Y * (h + .04), (t[0] + .10, .09, t[1] + .10), "enduit", couronne)
        if s.L < 2:
            for i in range(pots):
                q = p + (((i + .5) / pots - .5) * t[0] * .9, h + .08, 0)
                s.rond(q, .085, .070, .24, "enduit", "a8583a", 8, haut=True, c_haut="16100e")

    def usine(s, p, h, r=.42, c="8a4632", bande="d9cfba", mat="brique", socle=True):
        """Une haute cheminée ronde, un peu plus fine en haut, avec sa couronne."""
        p = np.asarray(p, float)
        if socle:
            s.bloc(p + Y * .55, (r * 2.7, 1.1, r * 2.7), mat, c, sans=(2,))
            s.bloc(p + Y * 1.14, (r * 2.9, .10, r * 2.9), "taille", "b0a694")
        s.rond(p + Y * (1. if socle else 0), r, r * .66, h - (1. if socle else 0), mat, c, [18, 12, 8][s.L], haut=False)
        s.rond(p + Y * (h - .5), r * .74, r * .80, .32, mat, rgb(c) * .85, [18, 12, 8][s.L], haut=False)
        s.rond(p + Y * (h - .18), r * .86, r * .80, .20, "enduit", rgb(c) * .6, [18, 12, 8][s.L], haut=True, bas=True, c_haut="0d0a09")
        for y in ((.80, .72) if bande else ()):
            q = r + (r * .66 - r) * y
            s.rond(p + Y * h * y, q + .012, q + .008, .22, "enduit", bande, [18, 12, 8][s.L], haut=False)

    def colonne(s, p, h, r=.16, c="d9cfb8", canne=True, socle=.18):
        p = np.asarray(p, float)
        if socle:
            s.bloc(p + Y * socle * .3, (r * 2.9, socle * .6, r * 2.9), "enduit", c)
            s.rond(p + Y * socle * .6, r * 1.30, r * 1.12, socle * .5, "enduit", c, [16, 10, 6][s.L])
        k = [16, 10, 6][s.L]
        s.rond(p + Y * socle, r, r * .84, h - socle - r * 1.1, "enduit", c, k, haut=False, galbe=[(0, r), (.4, r * .985), (1, r * .84)])
        if canne and s.L == 0:
            for i in range(14):
                a = i / 14 * 2 * np.pi
                e = np.array([np.sin(a), 0, np.cos(a)])
                s.barre(p + Y * (socle + .05) + e * r * .985, p + Y * (h - r * 1.25) + e * r * .835, r * .16, .012, "enduit", rgb(c) * .72, cote=e)
        s.rond(p + Y * (h - r * 1.2), r * .86, r * 1.30, r * .7, "enduit", c, k)
        s.bloc(p + Y * (h - r * .25), (r * 2.8, r * .5, r * 2.8), "enduit", c)

    def marches(s, x, z, l, n, h=.16, p=.28, mat="taille", c="aaa292"):
        """n marches qui montent vers z depuis l'avant."""
        for i in range(n):
            y = (i + 1) * h
            zz = z + (n - i - 1) * p + p / 2
            s.bloc((x, y / 2, zz - p * .2), (l, y, p * 1.4), mat, c, sans=(2, 4))

    def creneaux(s, a, b, y, c, mat="taille", l=.34, h=.34, e=.20):
        a, b = np.array([a[0], y, a[1]], float), np.array([b[0], y, b[1]], float)
        W = np.linalg.norm(b - a)
        k = max(2, int(round(W / (l * 1.8))))
        d = (b - a) / W
        R = np.stack([d, Y, np.cross(d, Y)])
        for i in range(k):
            t = (i + .5) / k if k > 1 else .5
            s.bloc(a + (b - a) * t + Y * h / 2, (W / k * .56, h, e), mat, c, repere=R, sans=(2,))

    def pans_de_bois(s, P, W, y0, y1, traits, c="4a3324", l=.13, e=.05):
        """Les bois d'un colombage sur le mur P (rendu par mur) : traits [(x0, y0, x1, y1)] en parts du pan."""
        if s.L == 2:
            l *= 1.25
        for x0, a, x1, b in traits:
            p, q = P(x0 * W, y0 + (y1 - y0) * a, 0), P(x1 * W, y0 + (y1 - y0) * b, 0)
            s.barre(p, q, l, e * 2, "planche", c, cote=P(0, 0, 1) - P(0, 0, 0))

    def drapeau(s, p, h, c, c2=None, l=.75):
        p = np.asarray(p, float)
        s.rond(p, .025, .018, h, "metal", "8a7f6a", 6, .5)
        s.boule(p + Y * h, .04, "metal", "c9a24a", .8, n=6)
        k = 6 if s.L == 0 else 2
        X = np.linspace(0, l, k + 1)
        z = .07 * np.sin(X * 7) * X / l
        for i in range(k):
            q = [p + (X[i], h - .52, z[i]), p + (X[i + 1], h - .52 - .02, z[i + 1]), p + (X[i + 1], h - .06, z[i + 1]), p + (X[i], h - .06, z[i])]
            s.poly(q, "enduit", c, deux=True)
            if c2:
                q = [x + ((0, .16, .004) if j < 2 else (0, -.16, .004)) for j, x in enumerate(q)]
                s.poly(q, "enduit", c2)
                s.poly([x - (0, 0, .008) for x in q[::-1]], "enduit", c2)

    def horloge(s, p, r, vers=(0, 0, 1), c="efe6cf", bord="3b3029"):
        p, d = np.asarray(p, float), _u(np.asarray(vers, float))
        s.rond(p, r * 1.13, r * 1.10, .06, "metal", bord, [24, 14, 8][s.L], .5, axe=d)
        s.rond(p + d * .055, r, r, .015, "enduit", c, [24, 14, 8][s.L], .3, axe=d)
        x = np.cross(Y, d)
        if s.L < 2:
            for a, l, w in ((-55, .55, .045), (40, .78, .03)):
                a = np.radians(a)
                s.barre(p + d * .085, p + d * .085 + (x * np.sin(a) + Y * np.cos(a)) * r * l, w * r / .3, .012, "metal", "1b1614", cote=d)
        if s.L == 0:
            for i in range(12):
                a = i / 12 * 2 * np.pi
                q = p + d * .08 + (x * np.sin(a) + Y * np.cos(a)) * r * .84
                s.barre(q, q + (x * np.sin(a) + Y * np.cos(a)) * r * .11, .03 * r / .3, .01, "metal", "1b1614", cote=d)

    def reverbere(s, p, h=2.5):
        p = np.asarray(p, float)
        s.rond(p, .09, .05, .5, "metal", "23282a", 8, .5)
        s.rond(p + Y * .45, .035, .030, h - .5, "metal", "23282a", 6, .5)
        s.rond(p + Y * h, .07, .12, .28, "lumiere", "ffd9a0", 6, .5, haut=False)
        s.fleche(p + Y * (h + .28), .12, .16, "metal", "23282a", deb=.03, n=6)

    def tonneau(s, p, r=.24, h=.62, c="7d5532", plein=None):
        p = np.asarray(p, float)
        s.rond(p, r * .84, r * .84, h, "planche", c, [16, 10, 6][s.L], galbe=[(0, r * .84), (.25, r * .97), (.5, r), (.75, r * .97), (1, r * .84)], matiere_haut="eau" if plein else None, c_haut=plein)
        if s.L < 2:
            for y in (.12, .34, .66, .88):
                q = np.interp(y, [0, .5, 1], [.86, 1.02, .86]) * r
                s.rond(p + Y * (h * y - .02), q + .008, q + .008, .035, "metal", "3a3532", [16, 10, 6][s.L], .5, haut=False)

    def caisse(s, p, t=.45, c="a37a48", rot=0.):
        p = np.asarray(p, float)
        s.bloc(p + Y * t * .42, (t, t * .84, t * .84), "clin", c, (0, rot, 0), sans=(2,))

    def tas(s, p, r, h, c1, c2, n=40, lustre=.3, taille=.10, graine=1):
        """Un tas de charbon, de minerai, de pierres : une butte et ses morceaux."""
        r_ = np.random.default_rng(graine)
        p = np.asarray(p, float)
        s.rond(p, r * .9, .02, h * .86, "terre", rgb(c1) * .8, [14, 9, 6][s.L], haut=False, galbe=[(0, r * .92), (.5, r * .58), (.85, r * .26), (1, .02)])
        k = int(n * [1, .4, .12][s.L])
        for i in range(k):
            q = np.sqrt((i + .5) / k)
            a = i * 2.4
            t = taille * r_.uniform(.7, 1.3) * [1, 1.3, 2.2][s.L]
            m = pierre(p + (np.cos(a) * q * r, h * .84 * (1 - q) ** .8 + t * .25, np.sin(a) * q * r), (t, t * .8, t), 2, i + graine, (c1, c2))
            m["g"][:] = lustre
            s.a.append(m)

    def verdure(s, p, t, c=("2f4a22", "5f8038", "8aa552"), n=60, taille=.16, graine=1, sorte="f_chene", sol=.0):
        """Un massif de feuilles : p le milieu, t ses demi-tailles."""
        r = np.random.default_rng(graine)
        n = int(n * [1, .45, .16][s.L])
        d = _u(r.normal(0, 1, (n, 3)))
        d[:, 1] = np.abs(d[:, 1]) if sol else d[:, 1]
        q = np.asarray(p, float) + d * np.asarray(t, float) * r.uniform(.55, 1, (n, 1))
        s.a.append(feuilles(q, _u(d + r.normal(0, .5, (n, 3))), _u(d + Y * .7), taille * [1, 1.5, 2.5][s.L] * r.uniform(.7, 1.2, n), melange(c, np.clip(.45 + .4 * d[:, 1] + r.normal(0, .15, n), 0, 1)), .55 + .45 * np.clip(d[:, 1] * .5 + .5, 0, 1), 0, r, .6, .7, sorte=sorte))

    def arbuste(s, p, r=.3, h=None, c=("22401f", "3f6a30", "6f9348")):
        h = h or r
        s.boule(np.asarray(p, float) + Y * h, r * .72, "terre", rgb(c[0]) * .8, aplati=h / r, n=10)
        s.verdure(np.asarray(p, float) + Y * h, (r, h, r), c, 70, r * .5, int(abs(p[0] * 10 + p[2] * 7)) + 1)

    def treillis(s, bas, haut, y0, y1, n, c, e=.06, mat="metal", x=0., z=0., croix=True):
        """Une tour en treillis à quatre pieds, de demi-largeur bas à haut."""
        k = [n, n, max(2, n // 3)][s.L]
        co = [(-1, 1), (1, 1), (1, -1), (-1, -1)]
        q = lambda i, t: np.array([x + co[i % 4][0] * (bas + (haut - bas) * t), y0 + (y1 - y0) * t, z + co[i % 4][1] * (bas + (haut - bas) * t)])
        T = np.linspace(0, 1, k + 1) if abs(bas - haut) < .1 else (1 - (haut / bas) ** np.linspace(0, 1, k + 1)) / (1 - haut / bas)
        for i in range(4):
            s.barre(q(i, 0), q(i, 1), e * 1.6, e * 1.6, mat, c, g=.4)
            for a, b in zip(T[:-1], T[1:]):
                s.barre(q(i, b), q(i + 1, b), e, e, mat, c, g=.4)
                if croix:
                    s.barre(q(i, a), q(i + 1, b), e * .7, e * .7, mat, c, g=.4)
                    if s.L == 0:
                        s.barre(q(i + 1, a), q(i, b), e * .7, e * .7, mat, c, g=.4)

    def roue(s, p, r, axe=(1, 0, 0), l=.10, c="33302f", rais=6, mat="metal", moyeu=.2):
        """Une roue à rayons."""
        p, d = np.asarray(p, float), _u(np.asarray(axe, float))
        k = [22, 12, 8][s.L]
        x = _u(np.cross(d, Y if abs(d[1]) < .9 else (0, 0, 1.)))
        y = np.cross(d, x)
        a = np.arange(k + 1) / k * 2 * np.pi
        P_ = lambda t, q: p + (x * np.cos(t) + y * np.sin(t)) * q
        for i in range(k):
            m = (a[i] + a[i + 1]) / 2
            s.barre(P_(a[i], r * .95), P_(a[i + 1], r * .95), r * .10, l, mat, c, cote=d, g=.4)
        for i in range(rais if s.L < 2 else max(3, rais // 2)):
            t = i / rais * 2 * np.pi if s.L < 2 else i / max(3, rais // 2) * 2 * np.pi
            s.barre(P_(t, r * .1), P_(t, r * .93), r * .08, l * .7, mat, c, cote=d, g=.4)
        s.rond(p - d * l * .75, r * moyeu, r * moyeu, l * 1.5, mat, c, [12, 8, 6][s.L], .4, True, True, axe=d)

    def dalle(s, l, p, x=0., z=0., h=.12, mat="pave", c="9a9385", bord="8b8376"):
        s.bloc((x, h / 2 - .1, z - p / 2), (l, h + .2, p), "taille", bord, sans=(2, 3))
        s.poly([(x - l / 2, h, z), (x + l / 2, h, z), (x + l / 2, h, z - p), (x - l / 2, h, z - p)], mat, c)

    def rendre(s, z=0., tour=0., e=1.):
        """Les deux surfaces du modèle, posées : la façade à z."""
        o = {}
        if s.b:
            m = assemble(*s.b)
            o["bati"] = m
        if s.a:
            o["argile"] = tout(*s.a)
        t = tourner(0, tour, 0).T
        for m in o.values():
            m["v"] = m["v"] @ t * e + (0, 0, z)
            m["n"] = m["n"] @ t
        return o


def fen(x, y, l=.8, h=1., **k):
    return {"x": x, "y": y, "l": l, "h": h, **k}


def por(x, l=1., h=2., y=0., **k):
    return {"x": x, "y": y, "l": l, "h": h, "porte": True, **k}


def rang(n, l, y, W, **k):
    """n fenêtres régulières sur un mur large de W."""
    return [fen((i + .5) / n * W, y, l, **k) for i in range(n)]


def un(a, modeles):
    from glb import ecrire
    nom, d = a
    f, k = modeles[nom]
    dit = []
    for L in range(3):
        b = Bat(L)
        o = f(b, **k)
        o = o if isinstance(o, dict) else b.rendre(0. if nom.startswith(("bras_", "pont_")) or nom.endswith(("_roue", "_ailes", "_balancier", "_tige")) else -.2)
        if "argile" in o:
            m = o["argile"]
            m["ao"] = np.clip(m["ao"], 0, 1)
        ecrire(f"{d}/{nom}{['', '_moyen', '_loin'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
    return nom, dit
