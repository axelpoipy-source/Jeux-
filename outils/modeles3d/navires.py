"""Les navires, de la barque de pêche au vapeur à roues. La proue regarde +z, l'eau est à y = 0. Chaque navire vient en
pièces : la coque, ses mâts (« _mats »), ses voiles au vent (« _voiles ») ou serrées (« _serrees »), ses canons, ses rames,
ses roues. python navires.py dossier [noms]"""
from antiquite import *
from nature import _u

COULE = "2b211b"
CORDE = "8a744f"
TOILE = "e9dcc0"


class Coque:
    """Une coque modelée par sections. L : longueur, B : largeur, D : tirant d'eau, sh : la hauteur du bord le long
    (t de -1 à 1, de la poupe à la proue), larg : la part de la largeur, quille : la hauteur du fond."""

    def __init__(s, b, L, B, D, bord, av=2.6, ar=2.2, tableau=0., pont=.0, ep=.07, fond=1.6, evase=.72):
        s.b, s.L, s.B, s.D, s.bord, s.av, s.ar, s.tab, s.pont, s.ep, s.fond, s.ev = b, L, B, D, bord, av, ar, tableau, pont, ep, fond, evase

    def w(s, t):
        t = np.asarray(t, float)
        a = (1 - np.abs(np.clip(t, 0, 1)) ** s.av) ** .75
        r = (1 - np.abs(np.clip(t, -1, 0)) ** s.ar) ** .75
        return s.B / 2 * np.where(t >= 0, a, s.tab + (1 - s.tab) * r)

    def y1(s, t):
        return np.interp(t, [x[0] for x in s.bord], [x[1] for x in s.bord]) if len(s.bord) < 4 else s._lisse(t)

    def _lisse(s, t):
        X = np.array([x[0] for x in s.bord], float)
        W = np.array([x[1] for x in s.bord], float)
        t = np.atleast_1d(np.asarray(t, float))
        c = np.polyfit(X, W, min(len(X) - 1, 4))
        return np.polyval(c, t)

    def y0(s, t):
        t = np.asarray(t, float)
        q = np.clip((np.abs(t) - .55) / .45, 0, 1)
        q = np.where((t < 0) & (s.tab > 0), q * .35, q)
        return -s.D + (s.y1(t) + s.D) * q ** s.fond * .93

    def z(s, t):
        return np.asarray(t, float) * s.L / 2

    def pt(s, t, a, o=0.):
        """Le point de la coque : t le long, a de 0 (quille) à 1 (bord) ; o : en dehors."""
        th = np.asarray(a, float) * np.pi / 2
        x = np.sin(th) ** s.ev * (s.w(t) + o)
        y = s.y0(t) - o * .5 + (s.y1(t) - s.y0(t) + o * .5) * (1 - np.cos(th)) ** .9
        return np.stack(np.broadcast_arrays(x, y, s.z(t) * (1 + 0 * x)), -1)

    def nappe(s, t0, t1, a0, a1, mat, c, o=0., dedans=False, nt=None, na=None, g=.12, cotes=(-1, 1)):
        nt = nt or [30, 16, 8][s.b.L]
        na = na or [9, 5, 3][s.b.L]
        t, a = np.meshgrid(np.linspace(t0, t1, nt + 1), np.linspace(a0, a1, na + 1), indexing="ij")
        p = s.pt(t, a, o)
        dt, da = np.gradient(p, axis=0), np.gradient(p, axis=1)
        n = _u(np.cross(da, dt) + 1e-9)
        n[..., 0] = np.where(p[..., 0] < 1e-3, 0, n[..., 0])
        i, j = np.meshgrid(np.arange(nt), np.arange(na), indexing="ij")
        q = (i * (na + 1) + j).ravel()
        F = np.r_[np.c_[q, q + 1, q + na + 2], np.c_[q, q + na + 2, q + na + 1]]
        f_ = p[F[:, 0]] if False else p.reshape(-1, 3)
        gn = np.cross(f_[F[:, 1]] - f_[F[:, 0]], f_[F[:, 2]] - f_[F[:, 0]])
        if (gn[:, 0] > 0).mean() < .5:
            F = F[:, ::-1]
        N = n.reshape(-1, 3)
        N = np.where(N[:, :1] < 0, -N, N)
        long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[nt // 2], axis=0), axis=1))]
        uv = np.stack([p[..., 2], np.broadcast_to(long, p.shape[:2])], -1).reshape(-1, 2)
        for sg in cotes:
            m = np.array([sg, 1, 1.])
            FF = F if (sg > 0) != dedans else F[:, ::-1]
            s.b.brut(f_ * m, N * m * (-1 if dedans else 1), FF, mat, c, uv, g)

    def pont_(s, t0, t1, y, mat="planche", c="a8835a", marge=.03, n=None):
        """Un plancher entre t0 et t1 ; y : hauteur (nombre, ou fonction de t)."""
        n = n or [22, 12, 6][s.b.L]
        T = np.linspace(t0, t1, n + 1)
        f = y if callable(y) else (lambda t: y)
        for a, b_ in zip(T[:-1], T[1:]):
            wa, wb = max(.01, float(s.a_hauteur(a, f(a))) - marge), max(.01, float(s.a_hauteur(b_, f(b_))) - marge)
            za, zb = float(s.z(a)), float(s.z(b_))
            s.b.brut([(-wa, f(a), za), (wa, f(a), za), (wb, f(b_), zb), (-wb, f(b_), zb)], np.tile(Y, (4, 1)), [(0, 2, 1), (0, 3, 2)], mat, c, [(-wa, za), (wa, za), (wb, zb), (-wb, zb)])

    def a_hauteur(s, t, y):
        a = np.linspace(0, 1, 40)
        p = s.pt(np.full(40, float(t)), a)
        return np.interp(y, p[:, 1], p[:, 0]) if y < p[-1, 1] else p[-1, 0]

    def lisse(s, t0, t1, a, l, e, mat, c, o=0., g=.2, n=None):
        """Une préceinte : une bande de bois en saillie, d'épaisseur e, le long du bord."""
        n = n or [24, 12, 6][s.b.L]
        T = np.linspace(t0, t1, n + 1)
        P = s.pt(T, np.full(n + 1, float(a)), o)
        for i in range(n):
            for sg in (-1, 1):
                m = np.array([sg, 1, 1.])
                d = _u(P[i + 1] - P[i])
                s.b.barre(P[i] * m - d * m * .012, P[i + 1] * m + d * m * .012, l, e, mat, c, cote=(sg, 0, 0) if a < .98 else (0, 1, 0), g=g)

    def ferme_poupe(s, mat, c):
        a = np.linspace(0, 1, [10, 6, 4][s.b.L])
        p = s.pt(np.full(len(a), -1.), a)
        q = np.r_[p * [-1, 1, 1], p[::-1][:-1]]
        s.b.poly(q[::-1] if np.cross(q[1] - q[0], q[-1] - q[0])[2] > 0 else q, mat, c)

    def tout(s, mat, c, sous=COULE, plat=None, dedans="7a5a3c", creux=.5):
        """Le dehors en deux teintes (goudronné sous l'eau), le dedans, le plat-bord."""
        s.nappe(-1, 1, 0, .62, mat, sous)
        s.nappe(-1, 1, .62, 1, mat, c)
        if s.b.L < 2:
            s.nappe(-.985, .985, creux, 1, "planche", dedans, -s.ep, True, na=[4, 2, 1][s.b.L])
        s.lisse(-.99, .985, 1., .13, .07, "planche", plat or "8a6442")
        if s.tab:
            s.ferme_poupe(mat, c)

    def etrave(s, c="5a3f28", l=.12, haut=.25, recourbe=0.):
        """La pièce de proue, et celle de poupe quand elle est pointue."""
        for sg in (1, -1) if not s.tab else (1,):
            T = np.linspace(.55, 1, [9, 5, 3][s.b.L]) * sg
            P = [np.array([0, float(np.ravel(s.y0(t))[0]) - .02, float(s.z(t))]) for t in T]
            f = P[-1] + (0, haut, haut * .35 * sg)
            P.append(f)
            for i in range(int(recourbe * 6)):
                P.append(P[-1] + np.array([0, .16 * np.cos(i * .5), (.10 - .16 * np.sin(i * .55)) * sg]))
            for a, b_ in zip(P[:-1], P[1:]):
                d = _u(b_ - a)
                s.b.barre(a - d * .03, b_ + d * .03, l, l * 1.3, "planche", c, cote=(1, 0, 0))
        s.b.barre((0, -s.D, -s.L * .29), (0, -s.D, s.L * .29), l, l * 1.2, "planche", c, cote=(1, 0, 0))
        return P

    def murs(s, t0, t1, y0, y1, mat, c, o0=0., o1=.06, avant=True, arriere=True, trous=(), n=None, plancher="a8835a", yp=None):
        """Un château : ses murs suivent la coque de t0 à t1."""
        b = s.b
        n = n or [10, 6, 3][b.L]
        T = np.linspace(t0, t1, n + 1)
        W = np.maximum(s.w(np.clip(T, -1, .93)), .25)
        for sg in (-1, 1):
            for i in range(n):
                q = [(sg * (W[i] + o0), y0, s.z(T[i])), (sg * (W[i + 1] + o0), y0, s.z(T[i + 1])), (sg * (W[i + 1] + o1), y1, s.z(T[i + 1])), (sg * (W[i] + o1), y1, s.z(T[i]))]
                b.poly(q if sg < 0 else q[::-1], mat, c, deux=True, u=(0, 0, 1))
                b.barre((sg * (W[i] + o1), y1, s.z(T[i])), (sg * (W[i + 1] + o1), y1, s.z(T[i + 1])), .11, .07, "planche", "5f4330", cote=(0, 1, 0))
            if b.L < 2:
                for i in range(0, n + 1, 2):
                    b.barre((sg * (W[i] + o0 + .02), y0, s.z(T[i])), (sg * (W[i] + o1 + .02), y1, s.z(T[i])), .08, .05, "planche", "5f4330", cote=(sg, 0, 0))
        for oui, i, sg in ((arriere, 0, -1), (avant, n, 1)):
            if oui:
                x0, x1, z = W[i] + o0, W[i] + o1, float(s.z(T[i]))
                q = [(-x0, y0, z), (x0, y0, z), (x1, y1, z), (-x1, y1, z)]
                b.poly(q if sg > 0 else q[::-1], mat, c, deux=True)
                b.barre((-x1, y1, z), (x1, y1, z), .11, .07, "planche", "5f4330", cote=(0, 1, 0))
        yp = y0 + .02 if yp is None else yp
        for i in range(n):
            za, zb = float(s.z(T[i])), float(s.z(T[i + 1]))
            q = [(-W[i], yp, za), (W[i], yp, za), (W[i + 1], yp, zb), (-W[i + 1], yp, zb)]
            b.brut(q, np.tile(Y, (4, 1)), [(0, 2, 1), (0, 3, 2)], "planche", plancher, [(x[0], x[2]) for x in q])
            b.brut(np.array(q) - (0, .06, 0), np.tile(-Y, (4, 1)), [(0, 1, 2), (0, 2, 3)], "planche", "5a4029", [(x[0], x[2]) for x in q])
        return T, W


# ------------------------------------------------------------------------ le gréement
def mat_(b, z, y, h, r=.09, c="8a6544", x=0., hune=None, cone=None):
    b.rond((x, y, z), r, r * .55, h, "planche", c, [12, 8, 5][b.L])
    if hune:
        b.rond((x, y + h * hune, z), .16, .36, .30, "planche", "7a5638", [14, 9, 6][b.L], haut=False)
        b.rond((x, y + h * hune, z), .15, .35, .30, "planche", "5a4029", [14, 9, 6][b.L], haut=False, dedans=True)
        b.rond((x, y + h * hune + .28, z), .38, .38, .05, "planche", "5f4330", [14, 9, 6][b.L])
    b.boule((x, y + h, z), r * .9, "metal", "a88a4a", .7, n=6)


def cordage(b, p, q, e=.018, c=CORDE, mou=0.):
    k = [5, 2, 1][b.L] if mou else 1
    P = [np.asarray(p, float) + (np.asarray(q, float) - p) * t - Y * mou * 4 * t * (1 - t) for t in np.linspace(0, 1, k + 1)]
    for a, d in zip(P[:-1], P[1:]):
        b.barre(a, d, e, e, "enduit", c)


def haubans(b, k, z, y, n=3, ecart=.28, part=1.):
    """Les haubans d'un mât : du haut du mât aux deux bords, avec leurs enfléchures."""
    if b.L == 2:
        n = 1
    for sg in (-1, 1):
        pieds = []
        for i in range(n):
            zz = z + (i - (n - 1) / 2) * ecart - .1
            t = 2 * zz / k.L
            pieds.append(np.array([sg * float(np.ravel(k.w(t))[0]), float(np.ravel(k.y1(t))[0]), zz]))
            cordage(b, pieds[-1], (0, y, z), .022, "4a3b2a")
        if b.L == 0 and n > 1:
            for j in range(1, int((y - pieds[0][1]) / .30)):
                t = j * .30 / (y - pieds[0][1])
                if t < .86:
                    a, d = (q + (np.array([0, y, z]) - q) * t for q in (pieds[0], pieds[-1]))
                    b.barre(a, d, .012, .012, "enduit", "5a4a34")


def voile(b, z, y1, h, l, creux=.42, c=TOILE, bas=None, raies=None, vergue=True, x=0., tour=0., coutures=True, lat=0.):
    """Une voile carrée pendue à sa vergue, gonflée vers l'avant ; raies : une teinte de bandes verticales."""
    nu, nv = [(14, 9), (8, 5), (4, 3)][b.L]
    bas = bas or l
    u, v = np.meshgrid(np.linspace(-1, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing="ij")
    larg = (bas + (l - bas) * v) / 2
    P = np.stack([x + u * larg, y1 - h * (1 - v) + .10 * h * (1 - u ** 2) * (1 - v) ** 2 * .8, z + .10 + creux * (1 - u ** 2) ** .7 * np.sin(np.pi * np.clip(1 - v * .92, 0, 1)) ** .8 + lat * u], -1)
    du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1)
    n = _u(np.cross(du, dv))
    i, j = np.meshgrid(np.arange(nu), np.arange(nv), indexing="ij")
    q = (i * (nv + 1) + j).ravel()
    F = np.r_[np.c_[q, q + nv + 1, q + nv + 2], np.c_[q, q + nv + 2, q + 1]]
    uv = np.stack([u * larg, v * h], -1).reshape(-1, 2)
    C = np.tile(rgb(c), (P.shape[0] * P.shape[1], 1))
    if raies:
        # une raie sur deux : faces peintes à part, pour des bords nets
        cas = i.ravel() % 2 == 0
        f2 = np.r_[cas, cas]
        for k, cc in ((~f2, c), (f2, raies)):
            b.brut(P.reshape(-1, 3), n.reshape(-1, 3), F[k], "enduit", cc, uv)
            b.brut(P.reshape(-1, 3), -n.reshape(-1, 3), F[k][:, ::-1], "enduit", rgb(cc) * .9, uv)
    else:
        b.brut(P.reshape(-1, 3), n.reshape(-1, 3), F, "toile", c, uv)
        b.brut(P.reshape(-1, 3), -n.reshape(-1, 3), F[:, ::-1], "toile", rgb(c) * .9, uv)
    if b.L == 0 and coutures:
        for w in (.0, 1.):                                                         # la ralingue du bord
            k = int(w * nu)
            for a in range(nv):
                b.barre(P[k, a], P[k, a + 1], .025, .025, "enduit", CORDE)
        for a in range(nu):
            b.barre(P[a, 0], P[a + 1, 0], .025, .025, "enduit", CORDE)
        for r in (.62, .80) if not raies else ():
            jj = int(r * nv)
            for a in range(nu):
                p = (P[a, jj] + P[a + 1, jj]) / 2 + n[a, jj] * .012
                b.barre(p, p - Y * .16, .014, .012, "enduit", CORDE)
    if vergue:
        vergue_(b, z + .06, y1 + .03, l * 1.12, x, lat)
    return P


def vergue_(b, z, y, l, x=0., lat=0., c="7a5638", r=.055):
    a, d = np.array([x - l / 2, y, z - lat * 1.1]), np.array([x + l / 2, y, z + lat * 1.1])
    m = (a + d) / 2
    for p in (a, d):
        b.rond(m, r, r * .55, l / 2, "planche", c, [8, 6, 4][b.L], axe=p - m)


def serree(b, z, y, l, x=0., c=TOILE, r=.13):
    """Une voile roulée sur sa vergue et ses garcettes."""
    vergue_(b, z + .06, y + .03, l * 1.12, x)
    k = [14, 8, 4][b.L]
    X = np.linspace(-l / 2, l / 2, k + 1)
    R = r * (1 - np.abs(X / (l / 2)) ** 3 * .55) * (1 + .10 * np.sin(np.arange(k + 1) * 2.3))
    for i in range(k):
        b.rond((x + X[i], y - .10, z + .08), R[i], R[i + 1], X[i + 1] - X[i], "toile", c, [9, 6, 4][b.L], haut=i == k - 1, bas=i == 0, axe=(1, 0, 0))
    if b.L == 0:
        for q in X[1:-1:2]:
            b.rond((x + q - .02, y - .10, z + .08), r * 1.12, r * 1.12, .035, "enduit", CORDE, 9, haut=False, axe=(1, 0, 0))


def latine(b, z, y, l, h, c=TOILE, plein=True, x=.05, montant=.62):
    """La voile triangulaire du mât d'artimon, sur sa longue antenne penchée."""
    a, d = np.array([x, y - h * .42, z + l * .48]), np.array([x, y + h * .50, z - l * .42])
    b.barre(a, d, .07, .07, "planche", "7a5638", cote=(1, 0, 0))
    if not plein:
        k = [10, 6, 3][b.L]
        for i in range(k):
            p, q = a + (d - a) * (i / k * .9 + .05), a + (d - a) * ((i + 1) / k * .9 + .05)
            b.rond(p - Y * .07, .085, .085, np.linalg.norm(q - p), "toile", c, 7, axe=q - p)
        return
    e = np.array([x, a[1] - .15, z - l * .46])
    n = [8, 5, 3][b.L]
    G = []
    for i in range(n + 1):
        for j in range(n + 1):
            s_, t_ = i / n, j / n
            p = a + (d - a) * s_ + (e - (a + (d - a) * s_)) * t_ * (s_ if True else 1)
            p = p + np.array([.30 * np.sin(np.pi * s_) * np.sin(np.pi * t_ * .8), 0, 0])
            G.append(p)
    G = np.array(G).reshape(n + 1, n + 1, 3)
    du, dv = np.gradient(G, axis=0), np.gradient(G, axis=1)
    N = _u(np.cross(du, dv) + 1e-9)
    i, j = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    q = (i * (n + 1) + j).ravel()
    F = np.r_[np.c_[q, q + n + 1, q + n + 2], np.c_[q, q + n + 2, q + 1]]
    uv = G.reshape(-1, 3)[:, [2, 1]]
    b.brut(G.reshape(-1, 3), N.reshape(-1, 3), F, "toile", c, uv)
    b.brut(G.reshape(-1, 3), -N.reshape(-1, 3), F[:, ::-1], "toile", rgb(c) * .9, uv)


def flamme(b, p, l=.9, c="8f3a34"):
    p = np.asarray(p, float)
    k = [7, 4, 2][b.L]
    Z = np.linspace(0, l, k + 1)
    for i in range(k):
        f = lambda j: (p + (np.sin(Z[j] * 7) * .05 * Z[j], -Z[j] * .12, Z[j]), .20 * (1 - j / k * .85))
        (a, ha), (d, hd) = f(i), f(i + 1)
        b.poly([a, d, d + Y * hd, a + Y * ha], "toile", c, deux=True)


def canon(b, p, sg, l=.9, c="6d5a34", affut=True):
    """Une pièce de bord sur son affût, la bouche vers le large (x)."""
    p = np.asarray(p, float)
    d = np.array([sg, 0, 0.])
    b.rond(p - d * l * .45, .085, .055, l, "metal", c, [12, 8, 5][b.L], .55, bas=True, axe=d, galbe=[(0, .09), (.05, .10), (.45, .080), (.5, .088), (.9, .056), (.94, .072), (1, .068)], c_haut="100c0a")
    if affut and b.L < 2:
        b.bloc(p - d * .22 - Y * .10, (.46, .10, .20), "planche", "6e3a28")
        for z in (-.12, .12):
            for x in (-.38, -.06):
                b.rond(p + (d * x) + (0, -.17, z - .03), .06, .06, .06, "planche", "4a3324", 8, axe=(0, 0, 1), bas=True)


def sabord(b, p, sg, t=.26, ouvert=True, c="7a2f28"):
    p = np.asarray(p, float)
    b.bloc(p + (sg * .015, 0, 0), (.03, t, t), "enduit", "17100c")
    if ouvert:
        b.bloc(p + (sg * .12, t * .62, 0), (.22, .035, t * 1.05), "planche", c, (0, 0, sg * 25))
    if b.L == 0:
        for z in (-t / 2, t / 2):
            b.bloc(p + (sg * .025, 0, z), (.05, t * 1.1, .035), "planche", "c9a24a")


def ancre(b, p, sg):
    p = np.asarray(p, float)
    b.barre(p, p - Y * .7, .05, .05, "metal", "2f3236", g=.5)
    b.barre(p + (0, -.08, -.18), p + (0, -.08, .18), .05, .05, "planche", "5a4029")
    for z in (-1, 1):
        b.barre(p - Y * .7, p + (0, -.50, z * .24), .05, .04, "metal", "2f3236", g=.5)


def gouvernail(b, k, z=None, h=1.1, y=.5):
    z = -k.L / 2 - .02 if z is None else z
    b.poly([(.03, y, z), (.03, y - h, z), (.03, y - h, z - .42), (.03, y - .1, z - .22)], "planche", "5a4029", deux=True)
    b.poly([(-.03, y, z), (-.03, y - h, z), (-.03, y - h, z - .42), (-.03, y - .1, z - .22)], "planche", "5a4029", deux=True)


def rame_gouverne(b, k, t, sg, l=2.4):
    """L'aviron de gouverne des navires antiques, sur le côté de la poupe."""
    p = np.array([sg * (float(np.ravel(k.w(t))[0]) + .06), float(np.ravel(k.y1(t))[0]) + .3, float(k.z(t))])
    q = p + _u(np.array([sg * .12, -1., -.55])) * l
    b.barre(p, q, .07, .07, "planche", "8a6544", cote=(1, 0, 0))
    d = _u(q - p)
    b.barre(q - d * l * .34, q + d * .06, .30, .05, "planche", "7a5638", cote=(1, 0, 0))


def cargaison(b, k, places, y):
    """Amphores, ballots, tonneaux : ce que l'on voit sur le pont."""
    for i, (x, z, q) in enumerate(places):
        if q == "t":
            b.tonneau((x, y, z), .21, .52)
        elif q == "b":
            b.bloc((x, y + .20, z), (.50, .40, .42), "toile", ["b9a27a", "a88a5c", "8f7a58"][i % 3], (0, i * 17, 0))
            if b.L == 0:
                b.bloc((x, y + .20, z), (.06, .42, .44), "enduit", CORDE, (0, i * 17, 0))
        elif q == "a":
            b.rond((x, y, z), .1, .05, .52, "enduit", "b06a45", [12, 8, 5][b.L], galbe=[(0, .05), (.3, .15), (.62, .15), (.8, .06), (.95, .055), (1, .075)], c_haut="3a2018")
        elif q == "c":
            b.caisse((x, y, z), .46)


# ------------------------------------------------------------------------ les navires
def K_barque(b):
    return Coque(b, 3.9, 1.30, .22, [(-1, .62), (-.5, .40), (0, .34), (.5, .44), (1, .78)], 2.0, 1.9)


def barque(b):
    k = K_barque(b)
    k.tout("clin", "9a7048", dedans="8f6a45", creux=.12)
    k.etrave(haut=.14, l=.08)
    k.pont_(-.8, .8, .02, c="8f6e4a")
    for t in (-.55, -.05, .45):
        w = float(np.ravel(k.w(t))[0])
        b.bloc((0, .26, k.z(t)), (w * 1.95, .05, .24), "planche", "a8835a")
    if b.L < 2:
        for t in np.linspace(-.75, .75, 9 if b.L == 0 else 4):
            w = k.pt(np.full(5, t), np.linspace(.35, 1, 5), -.085)
            for sg in (-1, 1):
                for a, d in zip(w[:-1], w[1:]):
                    b.barre(a * [sg, 1, 1], d * [sg, 1, 1], .05, .04, "planche", "6e4f36", cote=(0, 0, 1))
        b.rond((.26, .06, -.62), .20, .22, .20, "paille", "b08d5a", 12, c_haut="7f9aa8")             # le panier de poissons
        for i in range(6 if b.L == 0 else 2):
            a = i * 1.1
            b.boule((.26 + np.cos(a) * .09, .27, -.62 + np.sin(a) * .09), .06, "metal", "a9bcc4", .7, aplati=.5, n=6)
        for i in range(12 if b.L == 0 else 5):                                                       # le filet en tas
            a = i * 2.4
            r = .20 * np.sqrt(i / 12)
            b.boule((-.12 + np.cos(a) * r, .08 + .06 * (1 - r / .2), .62 + np.sin(a) * r), .11, "toile", ["9a8a66", "8a7a58", "a89873"][i % 3], aplati=.55, n=7)
            if i % 3 == 0:
                b.boule((-.12 + np.cos(a) * r * 1.3, .17, .62 + np.sin(a) * r * 1.3), .045, "planche", "c08a52", n=6)


def barque_rames(b):
    """Une paire d'avirons sur leurs tolets ; l'animation les fait tourner autour de l'origine."""
    for sg in (-1, 1):
        p, q = np.array([sg * .30, .16, 0]), np.array([sg * 1.55, -.42, -.10])
        b.barre(p, q, .045, .045, "planche", "a8835a", cote=(0, 0, 1))
        d = _u(q - p)
        b.barre(q - d * .42, q + d * .02, .15, .03, "planche", "8f6a45", cote=(0, 0, 1))


def K_marchand(b):
    return Coque(b, 9.4, 3.0, .75, [(-1, 2.35), (-.55, 1.35), (0, 1.05), (.55, 1.25), (1, 2.05)], 2.3, 2.1)


def marchand(b):
    k = K_marchand(b)
    k.tout("clin", "a0703f", dedans="8a6442", plat="7a5638")
    k.etrave(haut=.35, l=.16)
    for a, o in ((.90, .02), (.74, .02)):
        k.lisse(-.93, .93, a, .14, .10, "planche", "7a4a2c")
    k.pont_(-.86, .86, lambda t: .62 + .30 * abs(t) ** 2)
    b.bloc((0, .66, .1), (1.3, .10, 1.7), "planche", "6e4f36")                                     # l'écoutille
    cargaison(b, k, [(-.85, 1.7, "a"), (-.60, 1.95, "a"), (-.95, 2.1, "a"), (-.35, 1.75, "a"), (.7, 1.8, "b"), (.8, -.9, "b"), (.45, -.9, "b"), (-.9, -.6, "c"), (-.85, -1.15, "t")], .70)
    # la cabine de poupe, son toit, le col de cygne
    b.boite(1.5, 1.3, 1.05, "planche", "a87c4c", [fen(.45, .15, .5, .8, porte=True, seuil=False, c="6b4428")], (), [fen(.65, .45, .35, .35, nu=True)], [fen(.65, .45, .35, .35, nu=True)], z=-2.25, y0=.85)
    b.toit2(1.5, 1.3, 1.9, .28, "planche", "7a5638", z=-2.25, axe="z", deb=.12, cote=.12, faite=False)
    p = np.array([0, 2.35, -4.72])
    P = [p + (0, .22 * i, -.10 * i + .0) for i in range(3)]
    for i in range([9, 5, 3][b.L]):
        u = i / [8, 4, 2][b.L] * np.pi * 1.05
        P.append(p + (0, .66 + np.sin(u) * .42 , -.20 + (1 - np.cos(u)) * .30))
    for i, (a, d) in enumerate(zip(P[:-1], P[1:])):
        r = .15 - .10 * i / len(P)
        b.rond(a, r, r * .95, np.linalg.norm(d - a) * 1.05, "enduit", "d9b35a", 8, .4, axe=d - a)
    b.boule(P[-1], .09, "enduit", "e2c06a", .4, n=8)
    for sg in (-1, 1):
        rame_gouverne(b, k, -.72, sg, 2.6)
        if b.L < 2:                                                                                   # l'œil peint de la proue
            q = k.pt(np.array([.80]), np.array([.86]), .035)[0] * [sg, 1, 1]
            b.boule(q, .13, "enduit", "efe6cf", n=10, aplati=.8)
            b.boule(q + (sg * .05, 0, .02), .085, "enduit", "2a4a6a", n=8)


def marchand_mats(b):
    k = K_marchand(b)
    mat_(b, .25, .6, 5.6, .12)
    haubans(b, k, .25, 5.3, 3)
    cordage(b, (0, 5.9, .25), (0, 2.2, 4.75), .024)
    cordage(b, (0, 5.9, .25), (0, 2.6, -4.6), .024)
    flamme(b, (0, 6.15, .25), .8)


def marchand_voiles(b):
    voile(b, .35, 5.25, 3.3, 4.2, .62, raies="a5533f")
    for sg in (-1, 1):
        cordage(b, (sg * 2.0, 1.95, .5), (sg * 1.1, 1.5, -2.2), .02, mou=.12)


def marchand_serrees(b):
    serree(b, .35, 5.1, 4.2)


def K_triere(b):
    return Coque(b, 13.1, 2.5, .55, [(-1, 2.0), (-.6, 1.25), (0, 1.15), (.6, 1.2), (1, 1.75)], 3.4, 3.0)


def triere(b):
    k = K_triere(b)
    k.tout("clin", "8f5f3a", dedans="8a6442", plat="b98a4a")
    k.etrave(haut=.25, l=.15)
    k.lisse(-.95, .97, .93, .12, .09, "planche", "b0463a")
    k.lisse(-.95, .97, .72, .12, .09, "planche", "3f5f7a")
    k.pont_(-.86, .86, lambda t: .95 + .25 * abs(t) ** 3)
    # l'éperon de bronze
    z = float(k.z(.70))
    for y, l in ((.10, 2.75), (-.06, 3.0), (-.22, 2.75)):
        b.rond((0, y, z), .16, .04, l, "metal", "b07c3a", [8, 6, 4][b.L], .85, axe=(0, 0, 1))
    b.bloc((0, -.06, z + 1.75), (.10, .52, .45), "metal", "9a6a30", g=.8)
    # la caisse de rame qui déborde, percée de ses trois rangs de sabords
    for sg in (-1, 1):
        n = [14, 7, 3][b.L]
        T = np.linspace(-.66, .66, n + 1)
        for a, d in zip(T[:-1], T[1:]):
            A, D_ = [(float(np.ravel(k.w(t))[0]), float(np.ravel(k.y1(t))[0]), float(k.z(t))) for t in (a, d)]
            q = [(sg * (A[0] + .30), A[1] - .16, A[2]), (sg * (D_[0] + .30), D_[1] - .16, D_[2]), (sg * (D_[0] + .30), D_[1] + .22, D_[2]), (sg * (A[0] + .30), A[1] + .22, A[2])]
            b.poly(q if sg < 0 else q[::-1], "clin", "a8703f", deux=True, u=(0, 0, 1))
            for h in (-.16, .22):
                b.poly([(sg * A[0] * .96, A[1] + h, A[2]), (sg * (A[0] + .30), A[1] + h, A[2]), (sg * (D_[0] + .30), D_[1] + h, D_[2]), (sg * D_[0] * .96, D_[1] + h, D_[2])], "planche", "8a6442", deux=True)
        if b.L == 0:
            for i in range(11):                                                                       # les boucliers accrochés au bord
                t = -.60 + i * .12
                w, y = float(np.ravel(k.w(t))[0]) + .33, float(np.ravel(k.y1(t))[0]) + .26
                b.rond((sg * w, y, k.z(t)), .20, .14, .06, "metal", ["8f3a34", "d9b35a", "3f5f7a"][i % 3], 14, .4, axe=(sg, 0, 0))
                b.boule((sg * (w + .05), y, float(k.z(t))), .055, "metal", "c9a24a", .8, n=6)
        rame_gouverne(b, k, -.80, sg, 2.4)
        if b.L < 2:
            q = k.pt(np.array([.84]), np.array([.84]), .03)[0] * [sg, 1, 1]
            b.boule(q, .15, "enduit", "efe6cf", n=10, aplati=.7)
            b.boule(q + (sg * .05, 0, .02), .09, "enduit", "20303a", n=8)
    # l'ornement de poupe, en éventail recourbé
    for j in range([5, 3, 1][b.L]):
        P = [np.array([(j - 2) * .10, 2.0, -6.45])]
        for i in range([8, 5, 3][b.L]):
            u = i / [7, 4, 2][b.L]
            P.append(P[0] + (((j - 2) * .10) * u, 1.05 * np.sin(u * 1.9), -.25 * np.sin(u * 3.) + u * u * 1.0))
        for a, d in zip(P[:-1], P[1:]):
            b.barre(a, d, .10, .06, "enduit", "d9b35a", cote=(1, 0, 0), g=.4)
    b.boite(1.15, 1.2, .9, "toile", "a5432f", (), (), (), (), z=-4.3, y0=1.15)
    b.toit2(1.15, 1.2, 2.0, .30, "toile", "b8503a", z=-4.3, axe="z", deb=.06, cote=.08, faite=False, ep=.02)


def triere_mats(b):
    k = K_triere(b)
    mat_(b, .6, 1.0, 4.9, .11)
    haubans(b, k, .6, 5.5, 2)
    cordage(b, (0, 5.7, .6), (0, 1.95, 6.6), .022)
    cordage(b, (0, 5.7, .6), (0, 2.4, -6.3), .022)
    flamme(b, (0, 6.0, .6), .9)


def triere_voiles(b):
    P = voile(b, .7, 5.3, 2.9, 4.0, .58, c="ece2ca")
    for i in range([26, 14, 0][b.L]):                                                                # un soleil peint
        a = i / [26, 14, 1][b.L] * 2 * np.pi
        p = lambda r: np.array([np.cos(a) * r, 3.75 + np.sin(a) * r, 0])
        for r0, r1 in ((.42, .74),):
            A, B_ = p(r0), p(r1)
            f = lambda q: .7 + .10 + .58 * max(0, 1 - (q[0] / 2.0) ** 2) ** .7 * np.sin(np.pi * np.clip(1 - (q[1] - 2.4) / 2.9 * .92, 0, 1)) ** .8 + .015
            A[2], B_[2] = f(A), f(B_)
            b.barre(A, B_, .07, .02, "enduit", "a5432f")


def triere_serrees(b):
    serree(b, .7, 5.1, 4.0, c="ece2ca")


def triere_rames(b):
    """Le banc de rames d'un bord entier, à droite de la proue ; son pivot est à l'origine, le long du bord."""
    k = K_triere(Bat(2))
    for r, (n, y, l, dx) in enumerate(((13, .02, 2.2, .28), (12, -.18, 1.9, .10), (11, -.42, 1.6, -.02))):
        for i in range([n, n, n // 2][b.L]):
            t = -.60 + 1.2 * (i + .5) / [n, n, n // 2][b.L]
            p = np.array([float(np.ravel(k.w(t))[0]) - 1.25 + dx, y, float(k.z(t))])
            q = p + _u(np.array([1., -.50 + r * .11, -.12])) * l
            b.barre(p, q, .042, .042, "planche", "b98f5c", cote=(0, 0, 1))
            d = _u(q - p)
            b.barre(q - d * .42, q, .14, .03, "planche", "a5533f", cote=(0, 0, 1))


def K_cogue(b):
    return Coque(b, 9.4, 3.7, .95, [(-1, 2.30), (-.5, 1.65), (0, 1.50), (.5, 1.65), (1, 2.45)], 2.3, 2.3, tableau=.22)


def cogue(b, guerre=False):
    k = K_cogue(b) if not guerre else K_nef(b)
    c = "8f6641" if not guerre else "7a5236"
    k.tout("clin", c, dedans="7a5a3c", plat="6a4a30")
    k.etrave(haut=.40, l=.18)
    for a in (.93, .80):
        k.lisse(-.97, .95, a, .15, .11, "planche", "5f4330")
    y = 1.02
    k.pont_(-.95, .84, lambda t: y + .22 * abs(t) ** 2)
    gouvernail(b, k, y=1.2, h=1.9)
    # le château de poupe à créneaux
    h = 1.0 if not guerre else 1.05
    f = 2.30 if not guerre else 2.45
    T, W = k.murs(-.99, -.46, f, f + .62, "planche", "9a7048" if not guerre else "8a6040", .06, .16, plancher="a8835a")
    if b.L < 2:
        for sg in (-1, 1):
            k_ = [12, 7][b.L]
            for i in range(k_):
                t = T[0] + (T[-1] - T[0]) * (i + .5) / k_
                b.bloc((sg * (float(np.ravel(k.w(max(t, -1)))[0]) + .16), f + .76, k.z(t)), (.07, .28, .20), "planche", "7a5638")
        for x in np.linspace(-1, 1, 5):
            b.bloc((x * (W[-1] + .05), f + .76, k.z(T[-1])), (.22, .28, .07), "planche", "7a5638")
        for x in (-W[-1] * .9, 0, W[-1] * .9):
            b.barre((x, y, k.z(T[-1])), (x, f, k.z(T[-1])), .12, .12, "planche", "5f4330")
        for i in range(7):                                                                            # l'échelle du château
            b.barre((.45, y + .05 + i * .20, k.z(T[-1]) + .30 - i * .045), (.95, y + .05 + i * .20, k.z(T[-1]) + .30 - i * .045), .05, .04, "planche", "8a6442")
        for x in (.45, .95):
            b.barre((x, y, k.z(T[-1]) + .32), (x, f + .3, k.z(T[-1]) - .02), .06, .05, "planche", "6e4f36")
    if guerre:
        T2, W2 = k.murs(.52, .97, 2.35, 2.95, "planche", "8a6040", .02, .14, plancher="a8835a")
        for i in range([8, 5, 0][b.L]):
            t = .54 + .42 * (i + .5) / [8, 5, 1][b.L]
            for sg in (-1, 1):
                b.bloc((sg * (max(.25, float(np.ravel(k.w(min(t, .93)))[0])) + .14), 3.09, k.z(t)), (.07, .28, .20), "planche", "7a5638")
        for sg in (-1, 1):
            for i in range([6, 3, 0][b.L]):                                                           # les écus le long du bord
                t = -.36 + i * .15
                x, yy = float(np.ravel(k.w(t))[0]) + .10, float(np.ravel(k.y1(t))[0]) - .06
                cc, c2 = [("8f3a34", "e2cf9a"), ("33506a", "d8d3c4"), ("d9b35a", "7a2f2a")][i % 3]
                q = [(sg * x, yy + .30, k.z(t) - .20), (sg * x, yy + .30, k.z(t) + .20), (sg * x, yy - .02, k.z(t) + .19), (sg * x, yy - .30, k.z(t)), (sg * x, yy - .02, k.z(t) - .19)]
                b.poly(q if sg < 0 else q[::-1], "metal", cc, .4, deux=True)
                b.bloc((sg * (x + .01), yy + .05, k.z(t)), (.02, .48, .08), "metal", c2)
                b.bloc((sg * (x + .012), yy + .12, k.z(t)), (.02, .08, .37), "metal", c2)
    else:
        cargaison(b, k, [(-.95, 1.6, "t"), (-.45, 1.75, "t"), (.95, 1.55, "b"), (.6, 1.95, "b"), (-1.1, -.5, "c"), (1.1, -.55, "t"), (1.15, .0, "t")], y + .03)
    b.bloc((0, y + .06, .55 if not guerre else .2), (1.5, .14, 1.4), "planche", "6e4f36")
    if b.L == 0:
        for i in range(4):
            b.bloc((-.55 + i * .37, y + .14, .55 if not guerre else .2), (.05, .03, 1.35), "planche", "4a3324")
    for sg in (-1, 1):
        if b.L < 2:
            q = k.pt(np.array([.80]), np.array([.97]), .12)[0] * [sg, 1, 1]
            ancre(b, q, sg)


def cogue_mats(b, guerre=False):
    k = K_cogue(b) if not guerre else K_nef(b)
    h = 6.6 if not guerre else 7.2
    mat_(b, .1, 1.0, h, .15, hune=.86)
    haubans(b, k, .1, 1.0 + h * .84, 4)
    cordage(b, (0, 1 + h * .9, .1), (0, 3.4, k.L * .60), .026)
    cordage(b, (0, 1 + h * .9, .1), (0, 3.2, -k.L * .46), .026)
    b.rond((0, 2.2, k.L * .40), .10, .06, 2.1, "planche", "7a5638", 8, axe=(0, .55, 1))
    flamme(b, (0, h + .85, .1), 1.2, "8f3a34" if not guerre else "33506a")


def cogue_voiles(b, guerre=False):
    h = 6.6 if not guerre else 7.2
    voile(b, .22, h * .86, h * .56, 4.7, .75, c="e6d8bb" if not guerre else "e9e0cc", raies=None if not guerre else "33506a")
    if not guerre:
        for a, d in (((0, 2.7), (0, 4.6)), ((-.75, 3.75), (.75, 3.75))):
            f = lambda q: np.array([q[0], q[1], .22 + .12 + .75 * max(0, 1 - (q[0] / 2.35) ** 2) ** .7 * np.sin(np.pi * np.clip(1 - (q[1] - (h * .30)) / (h * .56) * .92, 0, 1)) ** .8])
            n = [8, 4, 2][b.L]
            for i in range(n):
                p, q = (np.array(a) + (np.array(d) - a) * (i + e) / n for e in (0, 1))
                b.barre(f(p), f(q), .26, .02, "enduit", "8f3a34")
    for sg in (-1, 1):
        cordage(b, (sg * 2.2, h * .32, .4), (sg * 1.5, 2.9, -2.3), .02, mou=.12)


def cogue_serrees(b, guerre=False):
    h = 6.6 if not guerre else 7.2
    serree(b, .22, h * .84, 4.7, c="e6d8bb", r=.17)


def K_nef(b):
    return Coque(b, 10.3, 3.7, .95, [(-1, 2.45), (-.5, 1.75), (0, 1.55), (.5, 1.75), (1, 2.75)], 2.6, 2.4, tableau=.25)


def K_caraque(b):
    return Coque(b, 12.5, 4.0, 1.15, [(-1, 3.0), (-.5, 1.95), (0, 1.60), (.5, 1.95), (1, 3.1)], 2.4, 2.8, tableau=.42, evase=.62)


def K_galion(b):
    return Coque(b, 14.4, 4.2, 1.30, [(-1, 3.4), (-.5, 2.35), (0, 1.95), (.5, 2.2), (1, 2.9)], 2.9, 3.0, tableau=.46, evase=.60)


def haut_bord(b, galion=False):
    k = K_galion(b) if galion else K_caraque(b)
    c, c2 = ("6e4a30", "8f3a34") if galion else ("7a5236", "8a6040")
    k.tout("clin", c, dedans="7a5a3c", plat="5f4330")
    k.etrave(haut=.35, l=.20)
    for a in (.95, .84, .73):
        k.lisse(-.97, .94, a, .16, .11, "planche", "4a3324")
    y = 1.35 if not galion else 1.62
    k.pont_(-.95, .82, lambda t: y + .25 * abs(t) ** 2)
    gouvernail(b, k, y=1.4, h=2.4)
    pl = "a8835a"
    if galion:
        k.nappe(-.98, .92, .88, .945, "enduit", "c99a45", .035, na=1)                                    # la bande dorée entre les deux ponts
        T, W = k.murs(-1.0, -.38, 2.75, 3.45, "planche", c2, .05, .10, plancher=pl)
        T2, W2 = k.murs(-1.0, -.66, 3.62, 4.25, "planche", "c99a45", .08, .06, plancher=pl)
        T3, W3 = k.murs(-.38, -.36, y, 2.75, "planche", c2, 0, 0, n=1, avant=True, arriere=False)
        F = k.murs(.50, .90, 2.35, 2.85, "planche", c2, .02, .06, plancher=pl)
        zt, et = float(k.z(-1)), [(1.75, 2.45), (2.75, 3.42)]
        # la poulaine et le lion doré
        P = [np.array([0, 2.35, 6.75]), np.array([0, 2.15, 7.6]), np.array([0, 2.30, 8.3]), np.array([0, 2.75, 8.6])]
        for sg in (-1, 1):
            b.barre(np.array([sg * .55, 2.45, 6.2]), P[2] + (sg * .05, .12, 0), .09, .06, "planche", "c99a45")
            b.barre(np.array([sg * .45, 1.75, 6.3]), P[2], .09, .06, "planche", "5f4330")
        for a, d in zip(P[:-1], P[1:]):
            b.barre(a, d, .16, .14, "planche", "5f4330", cote=(1, 0, 0))
        b.boule(P[-1], .20, "enduit", "d9b35a", .5, n=12)
        b.boule(P[-1] + (0, .10, .16), .13, "enduit", "e2c06a", .5, n=10)
    else:
        T, W = k.murs(-1.0, -.42, 2.85, 3.55, "planche", c2, .04, .10, plancher=pl)
        T2, W2 = k.murs(-1.0, -.70, 3.65, 4.25, "planche", "9a7048", .06, .08, plancher=pl)
        k.murs(-.42, -.40, y, 2.85, "planche", c2, 0, 0, n=1, arriere=False)
        F = k.murs(.46, .97, 2.75, 3.45, "planche", c2, .04, .16, plancher=pl)
        k.murs(.46, .48, y, 2.75, "planche", c2, 0, 0, n=1, avant=False)
        zt, et = float(k.z(-1)), [(1.95, 2.65), (2.9, 3.5)]
    # le tableau arrière : ses rangs de fenêtres, ses dorures, son fanal
    for i, (a, d) in enumerate(et):
        w = float(W[0]) * (1.0 if i else .92)
        n = 5 if galion else 3
        for j in range(n):
            x = (j - (n - 1) / 2) / n * 2 * w * .92
            t = w / n * 1.35
            b.bloc((x, (a + d) / 2, zt - .06), (t, (d - a) * .74, .08), "vitre", "d9b35a" if galion else "8a6a44", g=.6)
        for yy in (a - .02, d + .02):
            b.bloc((0, yy, zt - .08), (w * 2.05, .09, .14), "planche", "c99a45" if galion else "5f4330")
    b.rond((0, 4.3 if galion else 4.28, zt + .05), .03, .03, .35, "metal", "a88a4a", 6, .7)
    b.rond((0, 4.62, zt + .05), .10, .15, .30, "lumiere", "ffd9a0", 6, .5, haut=False)
    b.fleche((0, 4.92, zt + .05), .15, .18, "metal", "c99a45", n=6, deb=.03)
    # portes des châteaux, échelles, écoutilles
    zz = float(k.z(T[-1])) + (.10 if galion else .12)
    b.bloc((-.65, y + .62, zz + .04), (.62, 1.18, .05), "planche", "4a3324")
    if b.L < 2:
        for x0 in (.45,):
            for i in range(7):
                q = (y + .1 + i * .20, zz + .55 - i * .075)
                b.barre((x0, *q), (x0 + .55, *q), .10, .04, "planche", pl, cote=(0, 1, 0))
            for x in (x0, x0 + .55):
                b.barre((x, y, zz + .60), (x, 2.95, zz - .02), .08, .05, "planche", "5f4330")
        for zc in (.2, 1.6):
            b.bloc((0, y + .08, zc), (1.4, .12, 1.0), "planche", "5f4330")
            for i in range(5 if b.L == 0 else 0):
                b.bloc((-.52 + i * .26, y + .15, zc), (.05, .03, .95), "planche", "3a281c")
        b.rond((0, y, 2.55), .16, .11, .62, "planche", "7a5638", 12)                                 # le cabestan
        b.rond((0, y + .62, 2.55), .20, .20, .12, "planche", "5f4330", 12)
        for sg in (-1, 1):
            ancre(b, k.pt(np.array([.78]), np.array([.99]), .14)[0] * [sg, 1, 1], sg)
    # les sabords
    n = [5, 7][galion]
    for r in range(2 if galion else 1):
        for i in range(n):
            t = -.42 + .80 * i / (n - 1)
            a = (.90, .76)[r] if galion else .88
            if b.L == 2 and i % 2:
                continue
            for sg in (-1, 1):
                p = k.pt(np.array([t]), np.array([a]), .02)[0]
                sabord(b, p * [sg, 1, 1], sg, .30, True, "7a2f28")


def haut_canons(b, galion=False):
    k = K_galion(b) if galion else K_caraque(b)
    n = [5, 7][galion]
    for r in range(2 if galion else 1):
        for i in range(n):
            t = -.42 + .80 * i / (n - 1)
            a = (.90, .76)[r] if galion else .88
            for sg in (-1, 1):
                p = k.pt(np.array([t]), np.array([a]), .02)[0] * [sg, 1, 1]
                canon(b, p + (sg * .12, 0, 0), sg, .8, "8a6a34" if galion else "3a3a3c", False)


def haut_mats(b, galion=False):
    k = K_galion(b) if galion else K_caraque(b)
    G = GREEMENT[galion]
    for z, y, h, r in G["mats"]:
        mat_(b, z, y, h, r, hune=.62)
        haubans(b, k, z, y + h * .60, 4 if h > 6 else 3)
        cordage(b, (0, y + h * .62, z), (0, y + h * .97, z), .02)
        flamme(b, (0, y + h - .1, z), 1.1, "8f3a34" if galion else "d9b35a")
    p, q = np.array(G["beaupre"][0], float), np.array(G["beaupre"][1], float)
    b.rond(p, .13, .07, np.linalg.norm(q - p), "planche", "7a5638", [10, 7, 5][b.L], axe=q - p)
    (za, ya, ha, _), (zb, yb, hb, _), (zc, yc, hc, _) = G["mats"]
    cordage(b, (0, ya + ha * .95, za), q, .026)
    cordage(b, (0, yb + hb * .95, zb), (0, ya + ha * .6, za), .026)
    cordage(b, (0, yc + hc * .95, zc), (0, yb + hb * .6, zb), .026)


GREEMENT = {
    False: {"mats": [(3.6, 1.7, 6.6, .13), (-.2, 1.3, 8.6, .17), (-4.1, 2.9, 4.9, .10)], "beaupre": [(0, 3.2, 5.2), (0, 5.0, 8.0)],
            "voiles": [(3.72, 5.6, 2.5, 3.3, None), (3.72, 7.6, 1.6, 2.2, None), (-.06, 6.5, 3.6, 4.8, "croix"), (-.06, 9.2, 2.2, 3.0, None)], "latine": (-4.1, 5.8, 3.6, 3.4)},
    True: {"mats": [(4.3, 1.9, 7.4, .14), (.1, 1.6, 9.4, .18), (-4.9, 3.2, 5.6, .11)], "beaupre": [(0, 2.9, 6.3), (0, 4.9, 9.9)],
           "voiles": [(4.43, 6.3, 2.9, 3.7, None), (4.43, 8.6, 1.9, 2.6, None), (.25, 7.2, 3.7, 5.2, None), (.25, 10.2, 2.5, 3.5, None)], "latine": (-4.9, 6.7, 3.9, 3.9)},
}


def haut_voiles(b, galion=False, plein=True):
    G = GREEMENT[galion]
    c = "efe5cd" if galion else "e6d8bb"
    for i, (z, y, h, l, m) in enumerate(G["voiles"]):
        if not plein:
            serree(b, z, y - .05, l, c=c, r=.16)
            continue
        voile(b, z, y, h, l * .88, .66 if h > 2.4 else .42, c, bas=l)
        if m:
            f = lambda x, yy: np.array([x, yy, z + .125 + .66 * max(0, 1 - (x / (l / 2)) ** 2) ** .7 * np.sin(np.pi * np.clip(1 - (yy - y + h) / h * .92, 0, 1)) ** .8])
            n = [9, 5, 2][b.L]
            for i_ in range(n):
                s0, s1 = i_ / n * 2 - 1, (i_ + 1) / n * 2 - 1
                b.barre(f(0, y - h * .5 + s0 * 1.25), f(0, y - h * .5 + s1 * 1.25), .34, .02, "enduit", "8f3a34")
                b.barre(f(s0 * 1.35, y - h * .45), f(s1 * 1.35, y - h * .45), .34, .02, "enduit", "8f3a34")
    latine(b, *G["latine"][:4], c=c, plein=plein)
    if galion:
        p = np.array([0, 4.25, 8.7])
        (voile(b, p[2], p[1] + .1, 1.5, 2.2, .32, c) if plein else serree(b, p[2], p[1], 2.2, c=c, r=.12))


def K_vapeur(b):
    return Coque(b, 13.2, 3.2, .95, [(-1, 2.05), (-.5, 1.45), (0, 1.35), (.5, 1.50), (1, 2.25)], 2.9, 2.8, tableau=.34, evase=.60)


def vapeur(b):
    k = K_vapeur(b)
    k.nappe(-1, 1, 0, .60, "tole", "7a3528")
    k.nappe(-1, 1, .60, .93, "tole", "23282c")
    k.nappe(-1, 1, .93, 1, "enduit", "e6ddc8")
    k.nappe(-.985, .985, .6, 1, "enduit", "d9cfb8", -.07, True)
    k.ferme_poupe("tole", "23282c")
    k.lisse(-.99, .985, 1., .12, .08, "planche", "8a5a38")
    k.lisse(-.97, .96, .93, .05, .05, "enduit", "c99a45")
    k.etrave("23282c", .12, .12)
    k.pont_(-.96, .84, lambda t: .98 + .16 * abs(t) ** 2, c="b08d5f")
    gouvernail(b, k, y=.9, h=1.7)
    b.rond((0, 2.05, 6.4), .10, .06, 1.6, "planche", "8a5a38", 8, axe=(0, .35, 1))
    w = {"nu": False, "cadre": "8a5a38"}
    # le rouf, son salon vitré, la passerelle
    b.boite(1.9, 4.2, 1.5, "clin", "ece4d0", [por(.95, .7, 1.25, .05, c="6b4428", seuil=False)], [por(.95, .7, 1.25, .05, c="6b4428", seuil=False)], rang(5, .5, .55, 4.2, h=.6, **w), rang(5, .5, .55, 4.2, h=.6, **w), z=-1.4, y0=1.0)
    b.bloc((0, 2.55, -3.5), (2.2, .09, 4.5), "planche", "8a5a38")
    b.boite(1.9, 1.7, 1.3, "clin", "ece4d0", rang(2, .55, .5, 1.9, h=.6, **w), (), [por(.85, .6, 1.2, .0, c="6b4428", seuil=False)], (), z=3.1, y0=1.0)
    b.bloc((0, 2.36, 2.25), (2.2, .08, 2.0), "planche", "8a5a38")
    b.bloc((0, 2.46, -.42), (4.4, .09, .95), "planche", "a8835a")                                    # la passerelle d'un tambour à l'autre
    if b.L < 2:
        for sg in (-1, 1):
            z = -.42 + sg * .46
            b.barre((-2.1, 3.15, z), (2.1, 3.15, z), .05, .04, "planche", "8a5a38", cote=(0, 1, 0))
            for x in np.linspace(-2.1, 2.1, 9):
                b.barre((x, 2.5, z), (x, 3.15, z), .03, .03, "metal", "e6ddc8")
            for z0, z1 in ((-5.7, -1.4),):
                for zc in np.linspace(z0, z1, 12):
                    b.barre((sg * 1.06, 2.55, zc), (sg * 1.06, 3.1, zc), .03, .03, "metal", "e6ddc8")
                b.barre((sg * 1.06, 3.1, z0), (sg * 1.06, 3.1, z1), .05, .04, "planche", "8a5a38", cote=(0, 1, 0))
        b.roue((0, 3.1, -.75), .36, (0, 0, 1), .06, "7a5638", 8, "planche")
        b.rond((0, 2.5, -.78), .05, .05, .6, "planche", "6e4f36", 6)
        for i in range(3):
            b.bloc((0, 2.78, -2.4 - i * 1.0), (1.2, .06, .34), "planche", "a8835a")                     # les bancs
        for x, z in ((-1.18, 2.6), (1.18, 2.6)):                                                       # les manches à air
            b.rond((x * .8, 1.0, z + 1.5), .09, .09, .9, "enduit", "e6ddc8", 10)
            b.boule((x * .8, 1.98, z + 1.55), .16, "enduit", "e6ddc8", n=10)
            b.boule((x * .8, 1.99, z + 1.62), .125, "enduit", "8f3a34", n=10)
    # la haute cheminée
    b.rond((0, 2.4, .85), .34, .30, 3.4, "tole", "23282c", [18, 12, 8][b.L], .3)
    b.rond((0, 5.0, .85), .325, .322, .42, "enduit", "b0382c" if False else "a5432f", [18, 12, 8][b.L], .3, haut=False)
    b.rond((0, 5.72, .85), .30, .40, .16, "tole", "1b1e20", [18, 12, 8][b.L], .3, c_haut="0c0a0a")
    for sg in (-1, 1):
        cordage(b, (sg * .3, 5.0, .85), (sg * 1.5, 1.4, 1.7), .018, "3a3f44")
        cordage(b, (sg * .3, 5.0, .85), (sg * 1.5, 1.4, .3), .018, "3a3f44")
        # le tambour de la roue, en éventail
        x0, x1 = 1.55, 2.32
        n = [16, 10, 6][b.L]
        A = np.linspace(0, np.pi, n + 1)
        c = lambda a, x, r=1.62: np.array([sg * x, .92 + np.sin(a) * r, -.42 + np.cos(a) * r])
        for a, d in zip(A[:-1], A[1:]):
            q = [c(a, x0), c(a, x1), c(d, x1), c(d, x0)]
            b.poly(q if sg < 0 else q[::-1], "clin", "ece4d0", u=(1, 0, 0), deux=True)
            for x in (x1,):
                q = [c(a, x), c(a, x, .50), c(d, x, .50), c(d, x)]
                b.poly(q if sg > 0 else q[::-1], "planche", "ece4d0", deux=True)
            if b.L < 2:
                b.barre(c(a, x1 + .02, .5), c(a, x1 + .02, 1.6), .06, .03, "planche", "c99a45", cote=(sg, 0, 0))
            b.barre(c(a, x1 + .02, 1.60), c(d, x1 + .02, 1.60), .09, .05, "planche", "8a5a38", cote=(sg, 0, 0))
            b.barre(c(a, x1 + .02, .52), c(d, x1 + .02, .52), .07, .05, "planche", "8a5a38", cote=(sg, 0, 0))
        b.poly([(sg * (x1 + .0), .92 + .5 * np.sin(a), -.42 + .5 * np.cos(a)) for a in np.linspace(0, np.pi, 9)][::sg], "enduit", "a5432f", deux=True)
        b.bloc((sg * 1.94, .90, 1.75), (.8, .07, 1.0), "planche", "8a5a38")
        b.bloc((sg * 1.94, .90, -2.6), (.8, .07, 1.0), "planche", "8a5a38")


def vapeur_roue(b):
    """La roue à aubes, sur son axe (x)."""
    r, n = 1.42, 12
    for x in (-.30, .30):
        k = [24, 12, 8][b.L]
        for i in range(k):
            a, d = i / k * 2 * np.pi, (i + 1) / k * 2 * np.pi
            for q in (.92, .55):
                b.barre((x, np.sin(a) * r * q, np.cos(a) * r * q), (x, np.sin(d) * r * q, np.cos(d) * r * q), .05, .05, "metal", "8f3a2c", cote=(1, 0, 0), g=.4)
        for i in range(n):
            a = i / n * 2 * np.pi
            b.barre((x, 0, 0), (x, np.sin(a) * r, np.cos(a) * r), .05, .04, "metal", "8f3a2c", cote=(1, 0, 0), g=.4)
    for i in range(n):
        a = i / n * 2 * np.pi
        e = np.array([0, np.sin(a), np.cos(a)])
        b.barre(e * r * .72 , e * r * 1.02, .66, .05, "planche", "9a6a48", cote=np.cross(e, (1, 0, 0)))
    b.rond((-.42, 0, 0), .12, .12, .84, "metal", "3a3f44", 10, .5, bas=True, axe=(1, 0, 0))


def vapeur_mats(b):
    k = K_vapeur(b)
    for z, h in ((3.9, 5.6), (-4.4, 4.9)):
        mat_(b, z, 1.0, h, .10)
        haubans(b, k, z, 1.0 + h * .85, 2)
        flamme(b, (0, h + .9, z), .9, "33506a")
    cordage(b, (0, 6.4, 3.9), (0, 2.6, 7.7), .02)
    cordage(b, (0, 6.4, 3.9), (0, 5.7, -4.4), .02)


def vapeur_voiles(b, plein=True):
    for z, y, h in ((3.9, 5.0, 2.4), (-4.4, 4.4, 2.0)):
        if plein:
            voile(b, z + .05, y, h, 2.9, .42)
        else:
            serree(b, z + .05, y, 2.9, r=.11)


NAVIRES = {
    "navire_barque": (barque, {}), "navire_barque_rames": (barque_rames, {}),
    "navire_marchand": (marchand, {}), "navire_marchand_mats": (marchand_mats, {}), "navire_marchand_voiles": (marchand_voiles, {}), "navire_marchand_serrees": (marchand_serrees, {}),
    "navire_triere": (triere, {}), "navire_triere_mats": (triere_mats, {}), "navire_triere_voiles": (triere_voiles, {}), "navire_triere_serrees": (triere_serrees, {}), "navire_triere_rames": (triere_rames, {}),
    "navire_vapeur": (vapeur, {}), "navire_vapeur_roue": (vapeur_roue, {}), "navire_vapeur_mats": (vapeur_mats, {}), "navire_vapeur_voiles": (vapeur_voiles, {}), "navire_vapeur_serrees": (vapeur_voiles, {"plein": False}),
}
for _n, _g in (("cogue", False), ("nef", True)):
    NAVIRES |= {f"navire_{_n}": (cogue, {"guerre": _g}), f"navire_{_n}_mats": (cogue_mats, {"guerre": _g}), f"navire_{_n}_voiles": (cogue_voiles, {"guerre": _g}), f"navire_{_n}_serrees": (cogue_serrees, {"guerre": _g})}
for _n, _g in (("caraque", False), ("galion", True)):
    NAVIRES |= {f"navire_{_n}": (haut_bord, {"galion": _g}), f"navire_{_n}_mats": (haut_mats, {"galion": _g}), f"navire_{_n}_voiles": (haut_voiles, {"galion": _g}), f"navire_{_n}_serrees": (haut_voiles, {"galion": _g, "plein": False}), f"navire_{_n}_canons": (haut_canons, {"galion": _g})}
# pour juger d'un coup d'œil : le navire entier (non produit par défaut)
ENTIERS = {}


def _entier(b, noms):
    for n in noms:
        f, k = NAVIRES[n]
        f(b, **k)


for _n in "barque marchand triere cogue nef caraque galion vapeur".split():
    ENTIERS["entier_" + _n] = (_entier, {"noms": [x for x in NAVIRES if (x == f"navire_{_n}" or x.startswith(f"navire_{_n}_")) and not x.endswith(("_serrees", "_roue", "_rames"))]})


def un_(a):
    nom, d = a
    from glb import ecrire
    f, k = {**NAVIRES, **ENTIERS}[nom]
    dit = []
    for L in range(3):
        b = Bat(L)
        f(b, **k)
        o = b.rendre(0.)
        ecrire(f"{d}/{nom}{['', '_moyen', '_loin'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
    return nom, dit


if __name__ == "__main__":
    import sys
    from prehistoire import main
    main({**NAVIRES, **ENTIERS} if any(a.startswith("entier_") for a in sys.argv) else NAVIRES, un_)
