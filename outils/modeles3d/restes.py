"""Le campement d'une armée, et ce qui reste après la bataille, l'incendie ou la crue : tentes, vivres, râtelier d'armes, pieux ;
pans de murs, poutres tombées, gravats, porte abattue.
python restes.py dossier [noms]"""
from engins import *
from antiquite import amphore, ballot, corbeille, V
from nature import _u


def nappe(b, P, c, bande=None, mat="enduit", creuse=0.):
    """Une toile tendue, en grille (m, n, 3) ; bande : (première rangée, dernière, teinte)."""
    m, n = P.shape[0] - 1, P.shape[1] - 1
    N = _u(np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)))
    i, j = np.meshgrid(np.arange(m), np.arange(n), indexing="ij")
    q = (i * (n + 1) + j).ravel()
    F = np.r_[np.c_[q, q + n + 1, q + n + 2], np.c_[q, q + n + 2, q + 1]]
    U = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, 0], axis=0), axis=1))]
    V = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[0], axis=0), axis=1))]
    uv = np.stack(np.meshgrid(U, V, indexing="ij"), -1).reshape(-1, 2)
    rang = np.r_[j.ravel(), j.ravel()]
    parts = [(np.ones(len(F), bool), c)] if not bande else [((rang < bande[0]) | (rang >= bande[1]), c), ((rang >= bande[0]) & (rang < bande[1]), bande[2])]
    for k, cc in parts:
        b.brut(P.reshape(-1, 3), N.reshape(-1, 3), F[k], mat, cc, uv)
        b.brut(P.reshape(-1, 3), -N.reshape(-1, 3), F[k][:, ::-1], mat, rgb(cc) * .55, uv)


def tente_(b, l=1.18, h=2.1, z=1.25, c="d8c79f", bande="35607f", graine=1):
    """Deux perches, une faîtière, la toile qui plie sous son poids, ses pans relevés à l'entrée, ses cordes et ses piquets."""
    m, n = [(12, 10), (7, 6), (4, 3)][b.L]
    r = np.random.default_rng(graine)
    fait = lambda t: h - .10 * np.sin(np.pi * t)                                   # t : de l'arrière à l'entrée
    for s in (-1, 1):
        P = np.zeros((m + 1, n + 1, 3))
        for i in range(m + 1):
            t = i / m
            for j in range(n + 1):
                v = j / n                                                          # 0 au faîte, 1 au sol
                pli = .035 * np.sin(t * 19 + s) * v ** 1.5
                P[i, j] = [s * (.03 + l * (v - .16 * np.sin(np.pi * v)) + pli), max(.03, fait(t) * (1 - v)) + .02, -z + 2 * z * t]
        nappe(b, P if s > 0 else P[::-1], c, (int(n * .72), max(int(n * .72) + 1, int(n * .88)), bande) if bande else None)
    # le fond, puis les deux pans de l'entrée, écartés
    b.poly([(-l, .03, -z + .02), (0, h - .02, -z + .02), (l, .03, -z + .02)][::-1], "enduit", rgb(c) * .86, deux=True, u=(1, 0, 0))
    for s in (-1, 1):
        k = max(2, n // 2)
        P = np.zeros((k + 1, k + 1, 3))
        for i in range(k + 1):
            for j in range(k + 1):
                u, v = i / k, j / k
                bord = s * (.03 + l * (v - .16 * np.sin(np.pi * v)))
                P[i, j] = [bord * (1 - u * .52) + s * .0, max(.03, h * (1 - v)) + .02, z + .02 + u * v * .34 + .03 * np.sin(u * 7) * v]
        nappe(b, P if s < 0 else P[::-1], rgb(c) * .97)
    for q in (-z - .04, z + .06):
        b.rond((0, 0, q), .045, .035, h + .16, "planche", "7a5638", [8, 6, 4][b.L])
    b.barre((0, h + .03, -z - .2), (0, h + .03, z + .26), .06, .06, "planche", "7a5638", cote=(0, 1, 0))
    b.poly([(-l * .8, .025, -z + .1), (-l * .8, .025, z), (l * .8, .025, z), (l * .8, .025, -z + .1)], "enduit", "8a7550")
    b.rond((-l * .42, .03, .2), .17, .17, 1.3, "enduit", "9a5a40", 9, bas=True, axe=(0, 0, -1), galbe=[(0, .15), (.1, .18), (.9, .18), (1, .15)])      # la couche roulée
    if b.L < 2:
        for s in (-1, 1):
            for q in np.linspace(-z + .1, z - .1, 4):
                a, d = np.array([s * l * .86, .30, q]), np.array([s * (l + .62), .05, q + r.uniform(-.12, .12)])
                cordage(b, a, d, .014)
                b.barre(d + (s * .05, -.05, 0), d + (-s * .04, .17, 0), .035, .03, "planche", "6e4f36")
        for s in (-1, 1):
            cordage(b, (0, h, s * z), (0, .05, s * (z + 1.15)), .016)
            b.barre((0, 0, s * (z + 1.18)), (0, .2, s * (z + 1.10)), .035, .03, "planche", "6e4f36")
        for q in (.25, -.5):                                                      # des pièces cousues
            b.poly([(l * .55, h * .42, q), (l * .55, h * .42, q - .26), (l * .43, h * .56, q - .26), (l * .43, h * .56, q)], "enduit", "a98f63", o=(0, 0, 0), deux=True)


def camp_vivres(b):
    for i, (x, z, e) in enumerate([(-.45, .05, 1), (-.05, -.18, 1.1), (-.12, .28, .95), (.30, .10, 1.05), (-.75, -.22, .9)]):
        sac(b, (x, 0, z), .27 * e, ["cdb88c", "bfa678", "d6c49a"][i % 3])
    amphore(b, (.68, 0, .16), .62)
    amphore(b, (.86, 0, -.14), .55, graine=3)
    b.caisse((.42, 0, -.42), .46, rot=.3)
    b.rond((.42, .46, -.42), .15, .17, .10, "enduit", "a5803f", 10)
    for i in range(5 if b.L == 0 else 0):
        a = i * 1.26
        b.boule((.42 + np.sin(a) * .08, .56, -.42 + np.cos(a) * .08), .055, "vernis", ["a5432f", "c08a3a", "8f9a3f"][i % 3], .6, n=8)


def camp_ratelier(b):
    for s in (-1, 1):
        b.barre((s * .78, 0, .16), (s * .78, 1.22, 0), .08, .07, "planche", "7a5638")
        b.barre((s * .78, 0, -.24), (s * .78, 1.0, -.01), .07, .06, "planche", "6e4f36")
    b.barre((-.98, 1.14, 0), (.98, 1.14, 0), .07, .07, "planche", "8a6442", cote=(0, 0, 1))
    b.barre((-.85, .42, .10), (.85, .42, .10), .06, .05, "planche", "8a6442", cote=(0, 0, 1))
    for i in range(5):
        x = -.52 + i * .26
        a, d = np.array([x, .02, .42]), np.array([x + (.05 if i % 2 else -.03), 2.02 + .06 * (i % 3), -.16])
        b.barre(a, d, .032, .032, "planche", ["a8835a", "97714a"][i % 2])
        b.rond(d, .02, .02, .06, "metal", LAIT, 8, .6, axe=d - a)
        w = _u(d - a)
        b.rond(d + w * .05, .012, .002, .27, "metal", "b9c2c6", 4, .75, axe=d - a, galbe=[(0, .012), (.35, .052), (1, .002)])
    for s, n in ((-1, 0), (1, 1)):
        c = BLASONS[n]
        k = [22, 12, 8][b.L]
        p = np.array([s * .60, .36, .46])
        ax = _u(np.array([0, .34, 1.]))
        b.rond(p, .335, .30, .035, "metal", c, k, .35, axe=ax, galbe=[(0, .335), (.5, .31), (1, .20)])
        b.rond(p - ax * .03, .36, .36, .045, "metal", "8a8f94", k, .6, bas=True, axe=ax)
        b.rond(p + ax * .03, .08, .03, .05, "metal", LAIT, 12, .75, axe=ax)


def camp_pieux(b):
    r = np.random.default_rng(4)
    b.barre((-.98, .30, 0), (.98, .34, 0), .085, .085, "planche", "7a5638")
    for i, x in enumerate(np.linspace(-.82, .82, 5)):
        for s in (1, -1) if i % 2 == 0 else (1,):
            a, d = np.array([x, 0, -.34 * s]), np.array([x + r.uniform(-.05, .05), .92 + r.uniform(-.08, .1), .56 * s])
            w = d - a
            b.rond(a, .05, .045, np.linalg.norm(w) * .84, "planche", ["8a6442", "7a5638"][i % 2], [8, 6, 4][b.L], axe=w, haut=False)
            b.rond(a + w * .84, .045, .003, np.linalg.norm(w) * .16, "planche", "d2b07c", [8, 6, 4][b.L], axe=w, haut=False)
        if b.L == 0:
            b.rond((x - .03, .32, 0), .075, .075, .06, "enduit", CORDE, 9, haut=False, axe=(1, 0, 0))


# ---------------------------------------------------------------- ce qui reste
def eparpille(b, r, l, p, n, c1, c2, mat="brique", t=.13, z0=0.):
    """Des gravats : petits blocs tombés n'importe comment, plus drus au pied des murs."""
    for i in range([n, n // 2, n // 5][b.L]):
        x, z = r.normal(0, l / 2.4), r.normal(0, p / 2.4) + z0
        e = r.uniform(.6, 1.5) * t
        b.bloc((x, e * .28, z), (e * 1.9, e, e * .95), mat, rgb(c1) + (rgb(c2) - rgb(c1)) * r.uniform(), rot=tuple(r.uniform(-.5, .5, 3) + (0, r.uniform(0, 6), 0)))


def butte(b, r, p, l, h, c1, c2, mat="brique"):
    """Un tas de gravats : une bosse de terre, des morceaux dessus."""
    k = [12, 8, 5][b.L]
    p = np.asarray(p, float)
    b.rond(p - (0, .05, 0), l, .05, h, "terre", rgb(c1) * .8, k, galbe=[(0, l), (.35, l * .74), (.7, l * .42), (1, .04)])
    for i in range([int(26 * l), int(9 * l), 3][b.L]):
        a, q = r.uniform(0, 6.28), l * np.sqrt(r.uniform(.02, 1))
        y = h * max(0, 1 - q / l) ** .8
        e = r.uniform(.08, .19) * [1, 1.4, 2][b.L]
        b.bloc(p + (np.sin(a) * q, y + e * .1, np.cos(a) * q), (e * 1.8, e, e), mat, rgb(c1) + (rgb(c2) - rgb(c1)) * r.uniform(), rot=tuple(r.uniform(-.7, .7, 3) + (0, a, 0)))


def pan(b, r, a, d, h, mat, c, ep=.22, trous=(), suie=1., bas=.25, moyen=.6):
    """Un mur brisé de a à d : ses colonnes montent plus ou moins haut. trous : (de, à, appui, linteau) en mètres le long du mur."""
    a, d = np.asarray(a, float), np.asarray(d, float)
    L_ = np.linalg.norm(d - a)
    w = [.24, .5, 1.0][b.L]
    n = max(2, round(L_ / w))
    e = (d - a) / L_
    rot = np.arctan2(-e[2], e[0])
    k = np.linspace(0, 1, 7)
    prof = np.interp(np.arange(n) / max(1, n - 1), k, np.clip(r.normal(moyen, .28 if h < 4 else .13, 7), bas, 1.))
    ch = rgb(c) * suie
    rep = np.stack([e, Y, np.cross(e, Y)])
    Hs = [round(h * np.clip(prof[i] + r.normal(0, .045), .06, 1.) / .16) * .16 for i in range(n)]
    tient = {}                                                                     # un linteau ne tient que porté des deux côtés
    for t0, t1, q0, q1 in trous:
        i0, i1 = max(0, int((t0 + .02) / L_ * n) - 1), min(n - 1, int(np.ceil((t1 - .02) / L_ * n)))
        tient[(t0, q0)] = min(Hs[i0:i1 + 1]) > q1 + .25
    for i in range(n):
        x0, x1 = L_ * i / n, L_ * (i + 1) / n
        H = Hs[i]
        m = a + e * (x0 + x1) / 2
        morceaux = [(0, H)]
        for t0, t1, q0, q1 in trous:
            if x1 > t0 + .02 and x0 < t1 - .02:
                morceaux = [z for y0, y1 in morceaux for z in ((y0, min(y1, q0)), (max(y0, q1), y1))]
                if not tient[(t0, q0)]:
                    morceaux = morceaux[:1]
        for y0, y1 in morceaux:
            if y1 - y0 > .05:
                b.brut(*_colonne(m, rep, x1 - x0, y0, y1, ep), mat, ch * r.uniform(.93, 1.05), _uv_colonne(x0, x1, y0, y1, ep), ao=np.clip(suie * 1.25, 0, 1) ** 2 * r.uniform(.8, 1.))
    return rot


def _colonne(m, rep, l, y0, y1, ep):
    V, N, F = [], [], []
    e, _, z = rep
    for n, p in ((z, [(-l / 2, y0, ep / 2), (l / 2, y0, ep / 2), (l / 2, y1, ep / 2), (-l / 2, y1, ep / 2)]),
                 (-z, [(l / 2, y0, -ep / 2), (-l / 2, y0, -ep / 2), (-l / 2, y1, -ep / 2), (l / 2, y1, -ep / 2)]),
                 (Y, [(-l / 2, y1, ep / 2), (l / 2, y1, ep / 2), (l / 2, y1, -ep / 2), (-l / 2, y1, -ep / 2)]),
                 (e, [(l / 2, y0, ep / 2), (l / 2, y0, -ep / 2), (l / 2, y1, -ep / 2), (l / 2, y1, ep / 2)]),
                 (-e, [(-l / 2, y0, -ep / 2), (-l / 2, y0, ep / 2), (-l / 2, y1, ep / 2), (-l / 2, y1, -ep / 2)])):
        k = len(V)
        V += [m + e * a + Y * h + z * q for a, h, q in p]
        N += [n] * 4
        F += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    return np.array(V), np.array(N), np.array(F)


def _uv_colonne(x0, x1, y0, y1, ep):
    return np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1), (-x1, y0), (-x0, y0), (-x0, y1), (-x1, y1), (x0, 0), (x1, 0), (x1, ep), (x0, ep), (0, y0), (ep, y0), (ep, y1), (0, y1), (0, y0), (ep, y0), (ep, y1), (0, y1)], float)


def poutre(b, r, l, p, h, c, long=2.4, e=.15):
    """Une poutre de la charpente, tombée en travers des murs."""
    a = np.array([r.uniform(-l / 2, l / 2) * .8, .08, r.uniform(-p / 2, p / 2) * .8])
    t = r.uniform(0, 6.28)
    d = a + np.array([np.sin(t) * long * .8, r.uniform(.15, .95) * h, np.cos(t) * long * .8])
    d = np.clip(d, [-l / 2, .1, -p / 2], [l / 2, h, p / 2])
    if np.linalg.norm(d - a) > .5:
        b.barre(a, d, e, e, "planche", c)


def ruine(b, l=4.9, p=4.1, h=2.6, mat="brique", c="a8744c", sorte="brulee", etages=1, fen=2, bois=8, graine=1, pierre_=None, tuiles="8a4a34"):
    """La façade vers +z en z = -0,2, le corps derrière. brulee : la suie ; boue : la vase jusqu'à mi-mur."""
    r = np.random.default_rng(graine + (40 if sorte == "boue" else 0))
    brulee = sorte == "brulee"
    suie = .30 if brulee else .84
    noir = "221f1e" if brulee else "6b4c30"
    H = h * etages
    zf, zb = -.2, -.2 - p
    por_ = l * .30
    m = .62 if etages > 1 else .66
    tr_ = [(por_, por_ + 1.0, 0, 2.05)]
    for e in range(etages):
        for i in range(fen):
            x = l * (i + 1) / (fen + 1) + (.45 if fen < 3 else 0)
            if e or abs(x - por_ - .5) > .9:
                tr_.append((x - .4, x + .4, e * h + .95, e * h + 1.95))
    cote = [(p * .5 - .4, p * .5 + .4, e * h + .95, e * h + 1.95) for e in range(etages)]
    pan(b, r, (-l / 2, 0, zf), (l / 2, 0, zf), H, mat, c, trous=tr_, suie=suie, moyen=m - .10, bas=.12)
    pan(b, r, (l / 2, 0, zb), (-l / 2, 0, zb), H, mat, c, suie=suie, moyen=m + .16)
    pan(b, r, (-l / 2, 0, zb), (-l / 2, 0, zf), H, mat, c, trous=cote, suie=suie, moyen=m + .06)
    pan(b, r, (l / 2, 0, zf), (l / 2, 0, zb), H, mat, c, trous=cote, suie=suie, moyen=m)
    mil = (zf + zb) / 2
    b.poly([(-l / 2, .03, zf), (l / 2, .03, zf), (l / 2, .03, zb), (-l / 2, .03, zb)], "terre", "2a2523" if brulee else "6e5338", u=(1, 0, 0))
    b.dalle(l + .3, p + .3, 0, mil, .10, "moellon", rgb("8f877a") * (.6 if brulee else .85), rgb("7d766a") * (.6 if brulee else .85))
    c1, c2 = rgb(c) * suie, rgb(c) * (suie + .25)
    z_ = b.a, b.b
    for i in range(3):
        butte(b, r, (r.uniform(-l, l) * .34, .06, mil + r.uniform(-p, p) * .3), r.uniform(.6, 1.05) * min(1.4, l / 4.5), r.uniform(.3, .62), c1, c2, mat)
    for i in range([26, 12, 4][b.L]):                                              # les tuiles tombées
        e = r.uniform(.8, 1.2)
        b.bloc((r.uniform(-l, l) * .5, .11 + r.uniform(0, .05), mil + r.uniform(-p, p) * .5), (.20 * e, .035, .30 * e), "enduit", rgb(tuiles) * (.45 if brulee else .8) * r.uniform(.8, 1.2), rot=(r.uniform(-.3, .3), r.uniform(0, 6), r.uniform(-.3, .3)))
    k = len(b.b)
    sauve = [x for x in b.b]
    for i in range([bois, bois // 2 + 1, 3][b.L]):
        n0 = len(b.b)
        poutre(b, r, l, p, min(H, h * 1.25), noir if i % 3 else ("3a2c25" if brulee else "7d5a3a"), r.uniform(1.6, min(4.2, l * .75)), r.uniform(.11, .17))
        for x in b.b[n0:]:
            x["v"][:, 2] += mil
    # devant le seuil et autour
    n0 = len(b.b)
    eparpille(b, r, l * 1.05, p * .55, 30, c1, c2, mat)
    for x in b.b[n0:]:
        x["v"][:, 2] += .35
    if sorte == "boue":                                                            # la vase en coulées, des branches
        for i in range([7, 4, 2][b.L]):
            b.rond((r.uniform(-l, l) * .55, .015, r.uniform(-.2, .9)), r.uniform(.4, .9), .1, .07, "terre", "6e5338", [14, 9, 6][b.L], .5, galbe=[(0, r.uniform(.5, .9)), (.6, .42), (1, .05)])
        for i in range(5 if b.L < 2 else 2):
            a = np.array([r.uniform(-l, l) * .5, .08, r.uniform(-.3, 1.0)])
            t = r.uniform(0, 6.28)
            b.barre(a, a + (np.sin(t) * .9, r.uniform(0, .25), np.cos(t) * .9), .05, .05, "planche", "6b4c30")
    else:                                                                          # la cendre, quelques braises éteintes
        b.rond((0, .04, mil), l * .36, .1, .06, "terre", "55504c", [16, 10, 6][b.L], .1, galbe=[(0, l * .36), (.7, l * .25), (1, .05)])


def petite_ruine(b, sorte="brulee"):
    """Ce qui reste d'une petite chose : un grenier, un étal, une remise."""
    r = np.random.default_rng(3)
    brulee = sorte == "brulee"
    c = "2a2523" if brulee else "7d5a3a"
    for i in range(4):
        x, z = [(-.6, -.2), (.6, -.2), (-.6, -1.2), (.6, -1.2)][i]
        b.barre((x, 0, z), (x + r.uniform(-.15, .15), r.uniform(.4, 1.1), z), .10, .10, "planche", c)
    butte(b, r, (0, 0, -.7), .75, .28, "3a3533" if brulee else "6e5338", "55504c" if brulee else "8a6c48", "moellon")
    for i in range([9, 6, 3][b.L]):
        a = np.array([r.uniform(-.7, .7), .1, -.7 + r.uniform(-.6, .6)])
        t = r.uniform(0, 6.28)
        b.barre(a, a + (np.sin(t) * .8, r.uniform(0, .4), np.cos(t) * .8), .10, .04, "planche", rgb(c) * r.uniform(.8, 1.3))


def debris_pieux(b):
    """Deux moignons, des pieux couchés, des éclats."""
    r = np.random.default_rng(8)
    k = [9, 6, 4][b.L]
    for i in range(5):
        x = -.5 + i * .25
        h = r.uniform(.16, .5)
        b.rond((x, -.05, 0), .105, .095, h, "planche", ["7a5638", "8a6442"][i % 2], k, haut=False)
        for j in range([5, 3, 0][b.L]):                                            # la cassure, en échardes
            a = j * 1.26 + i
            b.barre((x + np.sin(a) * .05, h - .08, np.cos(a) * .05), (x + np.sin(a) * .075, h + r.uniform(.03, .16), np.cos(a) * .075), .05, .03, "planche", "c9a673")
    for i in range(5):
        a = np.array([-.55 + i * .26 + r.uniform(-.1, .1), .10 + .05 * (i % 2), r.uniform(.05, .3)])
        t = r.uniform(-.5, .5)
        d = np.array([np.sin(t), r.uniform(-.04, .04), np.cos(t) * (1 if i % 3 else -1)])
        b.rond(a, .10, .095, 1.15, "planche", ["8a6442", "7a5638"][i % 2], k, axe=d, haut=False, bas=True)
        b.rond(a + _u(d) * 1.15, .095, .005, .30, "planche", "b98f5e", k, axe=d, haut=False)
    for i in range([14, 6, 0][b.L]):
        a = np.array([r.uniform(-.8, .8), .04, r.uniform(-.5, 1.3)])
        t = r.uniform(0, 6.28)
        b.barre(a, a + (np.sin(t) * .22, .02, np.cos(t) * .22), .05, .025, "planche", "c9a673")


def debris_porte(b):
    """Un montant rompu, le vantail à plat et ses planches éclatées."""
    r = np.random.default_rng(5)
    for s, h in ((-1, 2.2), (1, .75)):
        b.rond((s * 1.25, -.05, 0), .15, .13, h, "planche", "6e4f36", [10, 7, 5][b.L])
    b.barre((-1.25, 2.02, .05), (.35, .12, .62), .16, .16, "planche", "6e4f36")
    for i in range(7):
        x = -.85 + i * .25
        t = r.uniform(-.09, .09)
        z1 = r.uniform(1.3, 2.05)
        b.barre((x, .07 + .02 * (i % 2), .18), (x + t * 2, .07 + r.uniform(0, .12), .2 + z1), .22, .06, "planche", ["8a6442", "7a5638", "97714a"][i % 3], cote=(0, 1, 0))
    for z in (.55, 1.35):
        b.barre((-.95, .14, z), (.80, .16, z + .1), .11, .05, "metal", "4a4a4c", cote=(0, 1, 0), g=.4)
    for i in range([16, 7, 2][b.L]):
        a = np.array([r.uniform(-1.3, 1.3), .04, r.uniform(-.7, 2.4)])
        t = r.uniform(0, 6.28)
        b.barre(a, a + (np.sin(t) * .3, .03, np.cos(t) * .3), .06, .025, "planche", "c9a673")


def digue_talus(b):
    """Un mètre de digue : la levée de terre, ses sacs et ses pierres côté eau (+z), des piquets."""
    r = np.random.default_rng(12)
    k = [6, 3, 2][b.L]
    prof = [(-.95, 0), (-.55, .42), (-.22, .72), (.12, .72), (.42, .45), (.85, 0)]
    X = np.linspace(-.62, .62, k + 1)
    for x0, x1 in zip(X[:-1], X[1:]):
        for (z0, h0), (z1, h1) in zip(prof[:-1], prof[1:]):
            q = lambda x, z, h: (x, h * (1 + .10 * np.cos(x * 5.07 + 1.57) * np.cos(x * 2.53)) - .06, z + .07 * np.cos(x * 2.53) * np.sin(h * 6))
            b.poly([q(x0, z1, h1), q(x1, z1, h1), q(x1, z0, h0), q(x0, z0, h0)], "terre", ["7a5a3a", "6b4c30"][int(z0 > -.3)], u=(1, 0, 0))
    for j, (z, h) in enumerate(((.70, .10), (.52, .30), (.32, .50))):
        for i in range(3 if b.L < 2 else 1):
            x = -.42 + i * .42 + (.2 if j % 2 else 0)
            b.rond((x - .2, h, z), .13, .13, .40, "enduit", ["b8a67c", "a8946a", "c4b48c"][(i + j) % 3], [9, 6, 4][b.L], axe=(1, r.uniform(-.06, .06), r.uniform(-.1, .1)), bas=True, galbe=[(0, .05), (.12, .125), (.5, .14), (.88, .125), (1, .05)])
    for i in range([5, 3, 0][b.L]):
        e = r.uniform(.12, .24)
        m = pierre((r.uniform(-.5, .5), .03, r.uniform(.72, 1.05)), (e, e * .7, e * .8), 1, i, ("6e6a62", "a8a296"))
        b.a.append(m)
    b.rond((-.3, 0, .92), .04, .035, .85, "planche", "7a5638", [7, 5, 4][b.L])


def etape(b, n):
    """Ce qu'un marchand de passage pose autour de lui : 1, jarres et coussins ; 2, son auvent ; 3, ses paniers de minerai."""
    if n == 1:
        for i, (x, z, e) in enumerate([(-1.25, .75, .85), (-.98, .98, .7), (-1.0, .58, .62), (-.70, .80, .5)]):
            amphore(b, (x, 0, z), e, graine=i)
        for i, (x, z, y, r) in enumerate([(.35, .85, 0, .2), (.80, .92, 0, -.25), (.56, .84, .22, .1)]):
            ballot(b, (x, y, z), (.52, .22, .40), ["d8c8a4", "7a5a3a", "a5784a"][i], r)
    elif n == 2:
        l, z0, z1 = 1.15, -.95, .75
        for x, z, h in ((-l, z0, 2.25), (l, z0, 2.25), (-l, z1, 1.9), (l, z1, 1.9)):
            b.rond((x, 0, z), .045, .035, h, "planche", "7a5638", [8, 6, 4][b.L])
            if b.L < 2:
                cordage(b, (x, h - .05, z), (x + np.sign(x) * .55, .03, z + (.35 if z > 0 else -.35)), .014)
        m, k = [(10, 8), (6, 5), (3, 2)][b.L]
        P = np.zeros((m + 1, k + 1, 3))
        for i in range(m + 1):
            for j in range(k + 1):
                u, v = i / m, j / k
                P[i, j] = [-l - .08 + (2 * l + .16) * u, 2.25 - .35 * v - .20 * np.sin(np.pi * u) * np.sin(np.pi * v), z0 - .06 + (z1 - z0 + .12) * v]
        nappe(b, P[::-1], "e0d3b0")
        P = np.zeros((m + 1, k + 1, 3))
        for i in range(m + 1):
            for j in range(k + 1):
                u, v = i / m, j / k
                P[i, j] = [-l + 2 * l * u, 2.2 - 2.1 * v, z0 + .05 * np.sin(u * 17) * v]
        nappe(b, P[::-1], "b98a5e", (int(k * .75), max(int(k * .75) + 1, int(k * .9)), "8f3a34"))
        b.bloc((0, .02, .1), (2.0, .04, 1.4), "paille", "c0a060", rot=(0, .04, 0))
        for i, (x, z, y, r) in enumerate([(-.55, .25, .04, .3), (.10, .45, .04, -.2), (-.25, -.15, .04, .1), (-.42, .08, .26, .2)]):
            ballot(b, (x, y, z), (.52, .22, .40), ["a5532f", "c98a34", "8a4a34", "d8c8a4"][i], r)
        amphore(b, (.92, 0, .62), 1.0, 1)
        amphore(b, (.78, 0, .20), .9, 2)
        amphore(b, (1.02, 0, -.15), .8, 5)
    else:
        for i, (x, z) in enumerate([(-.35, .95), (.10, 1.10), (-.02, .66)]):
            corbeille(b, (x, 0, z), .24, .30, i + 1)
            r = np.random.default_rng(i)
            for j in range([12, 6, 3][b.L]):
                a, q = r.uniform(0, 6.28), .17 * np.sqrt(r.uniform())
                b.a.append(pierre((x + np.sin(a) * q, .29, z + np.cos(a) * q), (.06, .05, .055), 1, j, ("33475f", "7d95ab")))
        b.barre((1.25, 0, .5), (1.20, 1.7, .45), .045, .045, "planche", "8a6442")
        for i, (x, z, r) in enumerate([(.62, .95, .4), (.95, .85, -.1)]):
            ballot(b, (x, 0, z), (.50, .26, .36), ["8a6442", "b39a6a"][i], r)


BRQ, ADO = "a5633f", "b48a5c"
R_ = {
    1: V(l=4.0, p=3.4, h=2.2, mat="enduit", c=ADO, bois=11, fen=1, tuiles="a8904f"), 2: V(l=4.9, p=4.1, h=2.65, mat="brique", c="b58a5e", bois=8, tuiles="a8623f"),
    4: V(l=5.0, p=4.0, h=2.3, etages=2, mat="taille", c="b0a68e", bois=14, tuiles="8a4a34"), 5: V(l=4.6, p=4.6, h=2.6, etages=2, mat="brique", c=BRQ, bois=10, tuiles="4f545c"),
    6: V(l=8.0, p=5.6, h=3.6, mat="brique", c=BRQ, fen=4, bois=14, tuiles="4f545c"), 7: V(l=9.6, p=6.4, h=2.7, etages=4, mat="brique", c=BRQ, fen=6, bois=18, tuiles="4f545c"),
    8: V(l=9.0, p=6.4, h=5.6, mat="brique", c="8a5238", fen=4, bois=16, tuiles="4f545c"),
}
RESTES = {"camp_tente_1": (tente_, {}), "camp_tente_2": (tente_, V(l=1.02, h=1.85, z=1.1, c="dcc07e", bande=None, graine=2)), "camp_vivres": (camp_vivres, {}), "camp_ratelier": (camp_ratelier, {}), "camp_pieux": (camp_pieux, {}),
          "debris_pieux": (debris_pieux, {}), "debris_porte": (debris_porte, {}), "digue_talus": (digue_talus, {})} | {f"etape_{i}": (etape, V(n=i)) for i in (1, 2, 3)}
for s_ in ("brulee", "boue"):
    RESTES |= {f"ruine_{s_}_{i}": (ruine, V(sorte=s_, graine=i, **k)) for i, k in R_.items()} | {f"ruine_{s_}_3": (petite_ruine, V(sorte=s_))}


if __name__ == "__main__":
    import engins
    engins.ENGINS.clear()
    engins.ENGINS.update(RESTES)
    from prehistoire import main
    main(engins.ENGINS, engins.un_)
