"""Les outils et les armes tenus en main : l'origine est dans le poing, y va vers la tête de l'outil, z vers son tranchant.
python outils_tenus.py dossier [noms]"""
from village import *
from village import _u, _r, _teinte, un_, V
from argile import Forme, oeuf, boule, fuseau, meche

SILEX, PIERRE_, OS_C = ("2f2c2b", "6f675f", "a39b8f"), ("4c5450", "7f8a82", "aab3a8"), ("b3a080", "e6d9ba")
METAL = {"cuivre": ("7a3b22", "c06a3c", "eaa477"), "bronze": ("6b4a1e", "b98a3c", "ecca7c"), "fer": ("33363b", "6b7178", "b4bcc4")}
LIEN = "8d6b43"


def plaque(contour, ep, teintes, graine=1, lustre=.5, facettes=True, coeur=.5, axe=None):
    """Une lame pleine : son contour dans le plan (z, y), renflée au milieu, tranchante au bord."""
    c = np.asarray(contour, float)
    r = _r(graine)
    m = np.asarray(axe, float) if axe is not None else c.mean(0)
    n = len(c)
    dedans = m + (c - m) * (coeur + (r.uniform(-.09, .09, (n, 1)) if facettes else 0))
    V_, F = [], []
    for s in (1, -1):
        e = ep * (1 + (r.uniform(-.22, .22, n) if facettes else 0 * np.ones(n)))
        a = np.stack([0 * c[:, 0], c[:, 1], c[:, 0]], 1)
        b = np.stack([s * e * .5, dedans[:, 1], dedans[:, 0]], 1)
        o = A(s * ep * .56, m[1], m[0])
        for i in range(n):
            j = (i + 1) % n
            for t in ((a[i], a[j], b[j]), (a[i], b[j], b[i]), (b[i], b[j], o)):
                t = np.array(t)
                w = np.cross(t[1] - t[0], t[2] - t[0])
                if np.linalg.norm(w) < 1e-12:
                    continue
                if w[0] * s < 0:
                    t = t[::-1]
                F.append([len(V_), len(V_) + 1, len(V_) + 2])
                V_.extend(t)
    V_, F = np.array(V_), np.array(F)
    w = np.cross(V_[F[:, 1]] - V_[F[:, 0]], V_[F[:, 2]] - V_[F[:, 0]])
    fn = w / np.maximum(np.linalg.norm(w, axis=1), 1e-12)[:, None]
    N = np.repeat(fn, 3, 0)
    if not facettes:                          # le métal est lisse : on adoucit, face par face
        cle = np.round(np.c_[V_ * 2e4, np.sign(N[:, :1]) * 9]).astype(int)
        _, k = np.unique(cle, axis=0, return_inverse=True)
        k = k.ravel()
        S = np.zeros((k.max() + 1, 3))
        np.add.at(S, k, np.repeat(w, 3, 0))
        N = S[k] / np.maximum(np.linalg.norm(S[k], axis=1), 1e-12)[:, None]
        t = np.clip(.45 + .30 * nuage(V_, 22, graine) + .30 * (np.abs(V_[:, 0]) < ep * .1), 0, 1)
    else:
        t = np.clip(np.repeat(.45 + r.uniform(-.28, .28, len(F)), 3) + .15 * nuage(V_, 40, graine) + .20 * (np.abs(V_[:, 0]) < 1e-6), 0, 1)
    # F suit déjà le sens des normales du projet
    return nu(V_, N, F[:, ::-1] if SENS else F, melange(teintes, t), lustre, 1.)


SENS = False


def manche(a, b, ra, rb, L, graine=1, teintes=("5a4028", "8a6840", "b08a58"), courbe=0.):
    """Un manche de bois écorcé et poli par la main, un rien courbe."""
    y = np.linspace(a, b, [12, 7, 4][L])
    t = (y - a) / (b - a)
    r = _r(graine)
    p = np.stack([.006 * np.sin(t * 5 + r.uniform(0, 6)), y, courbe * np.sin(np.pi * t) + .004 * np.sin(t * 7)], 1)
    m = tige(p, ra, rb, teintes[1], [10, 7, 4][L], None, .3)
    m["c"] = melange(teintes, np.clip(.5 + .35 * nuage(m["v"] * (1, .15, 1), 60, graine) + .15 * nuage(m["v"], 9, graine), 0, 1))
    q = [10, 7, 4][L]
    an = np.arange(q) / q * 2 * np.pi
    b_ = []
    for c, r_, s in ((p[0], ra, -1), (p[-1], rb, 1)):      # les bouts, coupés net
        v = np.vstack([c + (0, s * .004, 0), c + np.stack([np.cos(an) * r_, 0 * an, np.sin(an) * r_], 1)])
        f = [[0, 1 + (k + 1) % q, 1 + k] if s > 0 else [0, 1 + k, 1 + (k + 1) % q] for k in range(q)]
        b_.append(nu(v, np.tile((0, s, 0), (q + 1, 1)), f, rgb("c9a673"), .2))
    return tout(m, *b_)


def lie(y, h, r, L, couleur=LIEN, z=0.):
    return ligature((0, y, z), (0, 1, 0), r, L, max(3, int(h / .010)), .0062, couleur)


def feuille(l, w, n=9, base=.35, y0=0.):
    """Le contour d'une pointe en feuille."""
    t = np.linspace(0, 1, n)
    g = w * np.sin(np.pi * np.clip(t, 0, 1) ** .62) ** .8 * (1 - .12 * t) + base * w * (1 - t) ** 2
    d = np.stack([g / 2, y0 + t * l], 1)
    return np.r_[d, (d * (-1, 1))[::-1][1:]]


def percuteur(L):
    return tout(pierre((0, 0, .012), (.045, .052, .043), L, 3, ("6f6a62", "b0a89a")))


def biface(L):
    c = [(.0, -.055), (.028, -.045), (.042, -.018), (.043, .012), (.036, .045), (.020, .080), (.004, .100), (-.014, .082), (-.032, .046), (-.040, .012), (-.040, -.02), (-.026, -.046)]
    return tout(poser(plaque(c, .038, SILEX, 4), (0, .005, .018), (18, 0, 0)))


def racloir(L):
    c = [(-.02, -.045), (.012, -.05), (.034, -.03), (.042, 0), (.036, .03), (.012, .05), (-.018, .042), (-.024, 0)]
    return tout(poser(plaque(c, .018, SILEX, 7), (0, 0, .018)))


def hache_polie(L):
    c = [(.150, .425), (.158, .462), (.150, .500), (.06, .492), (-.045, .480), (-.055, .462), (-.045, .446), (.06, .432)]
    return tout(manche(-.27, .53, .0155, .021, L, 2), plaque(c, .048, PIERRE_, 3, .75, False, .62), lie(.418, .03, .024, L), lie(.506, .02, .023, L),
                corde([(.022, .42, -.02), (.026, .462, .034), (.022, .505, -.02)], .005, L, LIEN), corde([(-.022, .42, -.02), (-.026, .462, .034), (-.022, .505, -.02)], .005, L, LIEN))


def hache_metal(L, m="bronze"):
    if m == "cuivre":
        c = [(.135, .420), (.150, .462), (.135, .504), (.05, .484), (-.03, .480), (-.036, .462), (-.03, .446), (.05, .440)]
        e = .022
    else:
        c = [(.140, .392), (.158, .425), (.163, .462), (.156, .500), (.136, .530), (.105, .498), (.05, .488), (-.03, .488), (-.034, .462), (-.03, .438), (.05, .438), (.100, .428)]
        e = .034
    o = [manche(-.28, .52, .0155, .0205, L, 2, courbe=.02 if m == "fer" else 0), plaque(c, e, METAL[m], 3, .85, False, .6)]
    if m == "cuivre":
        o += [lie(.425, .03, .0235, L), lie(.500, .02, .023, L)]
    return tout(*o)


def pic(L, genre="pierre"):
    o = [manche(-.29, .47, .0165, .021, L, 4)]
    if genre == "pierre":
        c = [(.235, .400), (.17, .438), (.06, .462), (-.05, .468), (-.10, .452), (-.10, .430), (-.05, .412), (.06, .408), (.16, .398)]
        o += [plaque(c, .062, ("4a4742", "7d776d", "a9a294"), 5, .35, True, .55), lie(.395, .03, .024, L), lie(.478, .02, .024, L)]
    elif genre == "andouiller":
        f = Forme()
        f.ajoute(meche([(0, .435, -.07), (0, .450, .03), (0, .425, .15), (0, .345, .245)], .027, .007), "c9b48c", .01, lustre=.45)
        f.ajoute(meche([(0, .452, .0), (0, .505, -.03), (0, .54, -.045)], .019, .012), "c9b48c", .012, lustre=.45)
        o += [_teinte(f.maille([.006, .010, .018][L], [900, 260, 60][L]), "7d6644", "e2d3ae", 12, 2), lie(.40, .03, .024, L), lie(.485, .02, .024, L)]
    else:
        c = [(.245, .372), (.17, .428), (.06, .462), (-.05, .466), (-.15, .436), (-.158, .424), (-.05, .428), (.06, .420), (.16, .398)]
        o.append(plaque(c, .046, METAL[genre], 5, .85, False, .55))
        o.append(tour_([(.0215, .405), (.031, .412), (.031, .472), (.0215, .480)], L, lambda p, u, v: melange(METAL[genre], .45 + .2 * nuage(p, 20, 1)), [14, 9, 5][L], .85) if False else rondin((0, .408, 0), (0, .476, 0), .030, .030, L, 1, METAL[genre][:2], noeuds=0, cotes=[12, 8, 5][L], bout=METAL[genre][1]))
    return tout(*o)


def houe(L):
    c = [(.205, .335), (.215, .372), (.198, .405), (.12, .448), (.02, .470), (-.03, .462), (-.03, .440), (.03, .425), (.10, .392), (.17, .345)]
    return tout(manche(-.45, .49, .0155, .021, L, 6), plaque(c, .036, ("5a5048", "8b8072", "b5aa98"), 6, .35, True, .6), lie(.418, .03, .024, L), lie(.478, .02, .024, L))


def baton_fouir(L):
    o = [manche(-.62, .46, .0195, .021, L, 8, courbe=.02), rondin((0, .45, 0), (0, .62, .006), .0215, .003, L, 2, ("2c211a", "5a4634"), noeuds=0, cotes=[10, 7, 4][L], coupe=False)]
    o.append(lie(-.58, .03, .023, L))
    return tout(*o)


def epieu(L):
    return tout(manche(-.72, 1.02, .0165, .0155, L, 9), rondin((0, 1.01, 0), (0, 1.22, 0), .0160, .002, L, 3, ("201813", "4a382a"), noeuds=0, cotes=[10, 7, 4][L], coupe=False), lie(.0, .10, .0185, L, "6e4f32"))


def lance(L, m=None):
    o = [manche(-.78, 1.10, .0155, .0145, L, 10), lie(-.02, .11, .0178, L, "6e4f32")]
    if m is None:
        o += [plaque(feuille(.20, .066, 9, .3, 1.08), .017, SILEX, 5), lie(1.055, .055, .0168, L, "c2a36c")]
        for k in (-1, 1):                     # deux plumes sous la pointe
            o.append(lame(np.array([(k * .012, 1.04, 0), (k * .035, .98, .01), (k * .045, .90, .015)]), np.array([.005, .014, .003]), ("d8ccb8", "8a4a34"), (0, 0, 1), 0))
    else:
        o += [plaque(feuille(.27, .062, 11, .1, 1.16), .017, METAL[m], 5, .9, False, .35), rondin((0, 1.06, 0), (0, 1.19, 0), .0215, .013, L, 1, METAL[m][:2], noeuds=0, cotes=[12, 8, 5][L], bout=METAL[m][1])]
    return tout(*o)


def harpon(L):
    o = [manche(-.72, .98, .0150, .0140, L, 12), lie(.96, .05, .0165, L, "c2a36c")]
    f = Forme()
    f.ajoute(meche([(0, .95, 0), (0, 1.10, .004), (0, 1.26, 0)], .0125, .003), "e2d4b2", .004, lustre=.5)
    for i in range(4):
        y = 1.03 + i * .05
        s = 1 if i % 2 else -1
        f.ajoute(meche([(0, y + .022, s * .006), (0, y + .006, s * .022), (0, y - .012, s * .032)], .006, .002), "e2d4b2", .004, lustre=.5)
    o.append(_teinte(f.maille([.0035, .007, .014][L], [900, 240, 50][L]), *OS_C, 20, 1))
    o.append(corde([(0, .93, .015), (.02, .70, .03), (.012, .40, .028), (.02, .12, .02)], .004, L, "c2a36c"))
    return tout(*o)


def arc(L):
    """L'arc au repos ; sa corde est tendue par le jeu, d'une poupée à l'autre."""
    y = np.linspace(-.66, .66, [25, 13, 7][L])
    t = np.abs(y) / .66
    p = np.stack([0 * y, y, .02 - .20 * t ** 1.9 + .05 * np.clip(t - .85, 0, 1) / .15], 1)
    o = [tige(p, .0165, .0165, "8a5f38", [9, 6, 4][L], None, .4)]
    k = np.interp(np.abs(o[0]["v"][:, 1]), [0, .10, .62, .66], [1.05, 1.0, .55, .45])[:, None]
    c = np.stack([0 * o[0]["v"][:, 1], o[0]["v"][:, 1], np.interp(o[0]["v"][:, 1], y, p[:, 2])], 1)
    o[0]["v"] = c + (o[0]["v"] - c) * k
    o[0]["c"] = melange(("5a3a20", "94683c", "c09058"), np.clip(.5 + .4 * nuage(o[0]["v"] * (1, .2, 1), 50, 2), 0, 1))
    o += [lie(0, .11, .0185, L, "5a3b26", .02), lie(-.32, .02, .0140, L, "d8c49a", -.032), lie(.32, .02, .0140, L, "d8c49a", -.032)]
    return tout(*o)


def trait(L, genre="fleche"):
    """Flèche ou sagaie prête à partir : le talon à l'origine, la pointe vers z."""
    l, r = (.72, .0052) if genre == "fleche" else (1.35, .0085)
    o = [tige([(0, 0, 0), (0, 0, l * .5), (0, 0, l)], r, r * .9, "b08a58", [7, 5, 3][L], None, .3)]
    e = 1. if genre == "fleche" else 1.5
    p = plaque(feuille(.065 * e, .030 * e, 7, .3), .008 * e, SILEX, 5)
    o.append(poser(p, (0, 0, l - .01), (90, 0, 0)))
    o.append(poser(lie(0, .02, r * 1.25, L, "c2a36c"), (0, 0, l - .015), (90, 0, 0)))
    for i in range(3):
        a = i * 2.094 + .5
        d = A(np.cos(a), np.sin(a), 0)
        z = (.02, .05, .10, .14)
        o.append(lame(np.array([d * r + (0, 0, z[0]), d * (r + .016) + (0, 0, z[1]), d * (r + .013) + (0, 0, z[2]), d * r + (0, 0, z[3])]), np.array([.002, .013, .010, .002]) * e, ("e8dcc4", "8a7a64"), np.cross(d, (0, 0, 1)) * .2 + d, 0))
    return tout(*o)


def propulseur(L):
    f = Forme()
    f.ajoute(meche([(0, -.06, 0), (0, .18, .004), (0, .42, 0), (0, .50, -.004)], .013, .009), "c9b48c", .01, lustre=.45)
    f.ajoute(meche([(0, .49, -.004), (0, .52, .010), (0, .505, .026)], .009, .005), "c9b48c", .008, lustre=.45)
    return tout(_teinte(f.maille([.005, .009, .016][L], [900, 260, 60][L]), "7d6644", "e2d3ae", 14, 2), lie(-.01, .08, .0155, L, "6e4f32"))


def filet(L, ouvert=False):
    """Plié dans la main, ou étalé en rond, lesté de pierres."""
    o = []
    r = _r(3)
    if ouvert:
        R = 1.15
        n = [22, 14, 8][L]
        for s in (-1, 1):
            for i in range(-n, n + 1):
                x = i / n * R
                l = np.sqrt(max(R * R - x * x, 0))
                t = np.linspace(-l, l, 7)
                p = np.stack([x + 0 * t, .02 + .05 * np.sin(x * 5 + t * 4) * .5, t], 1) @ tourner(0, 45 * s, 0).T
                o.append(tige(p, .0035 * [1, 1.6, 3][L], .0035 * [1, 1.6, 3][L], "c9b27c", 3))
        a = np.linspace(0, 2 * np.pi, 41)
        o.append(corde(np.stack([np.cos(a) * R, 0 * a + .02, np.sin(a) * R], 1), .008, L, "a78a56"))
        for i in range(14):
            o.append(pierre((np.cos(i * .449) * R, .02, np.sin(i * .449) * R), (.03, .022, .026), 1, i, ("6f6a62", "a39b8f")))
        return tout(*o)
    for i in range([16, 9, 5][L]):
        a = i * 2.4
        q = r.uniform(.02, .06)
        l = r.uniform(.30, .48)
        p = [(np.cos(a) * .012, .05, np.sin(a) * .012), (np.cos(a) * q, .0, np.sin(a) * q), (np.cos(a) * q * 1.5, -l * .5, np.sin(a) * q * 1.4), (np.cos(a + .6) * q * 1.2, -l, np.sin(a + .6) * q * 1.2), (np.cos(a + 1.2) * q * .8, -l * .55, np.sin(a + 1.2) * q * .8)]
        o.append(corde(p, .0055, L, ["c9b27c", "a78a56"][i % 2]))
        if L < 2 and i % 2 == 0:
            o.append(pierre(p[3], (.018, .016, .018), 1, i, ("6f6a62", "a39b8f")))
    return _pend(tout(*o))


def hamecon(L):
    a = np.linspace(0, 6 * np.pi, [40, 24, 12][L])
    o = [rondin((0, -.07, 0), (0, .07, 0), .012, .012, L, 2, noeuds=0), tige(np.stack([np.cos(a) * .017, np.linspace(-.035, .035, len(a)), np.sin(a) * .017], 1), .0035, .0035, "d8c49a", 4)]
    return tout(*o)


def batee(L):
    c = lambda p, u, v: melange(("4b3420", "7d5a36", "a87e4e"), np.clip(.5 + .4 * nuage(p * (.3, 1, 1), 18, 2), 0, 1))
    o = [poser(tour_([(.02, 0), (.12, .012), (.20, .055), (.235, .095)], L, c, [30, 18, 9][L], .35), (0, -.09, .0))]
    o.append(poser(disque(.15, .0, "8a7048", L, .5, None, "c9ab74"), (0, -.062, 0)))
    # la main tient le bord, le plat reste d'aplomb
    return tout(*[poser(m, (.144, .16, 0), (-90, 0, 0)) for m in o])


def faucille(L, m=None):
    a = np.linspace(-.2, 2.35, [22, 12, 6][L])
    if m is None:                             # des lames de silex collées dans un bois courbe
        p = np.stack([0 * a, .06 + .115 * (1 - np.cos(a)) + .02, .02 + .135 * np.sin(a)], 1)
        o = [tige(np.r_[[(0, -.08, .0)], [(0, .0, -.004)], p], .0145, .010, "9a7144", [9, 6, 4][L], None, .35)]
        for i in range(6):
            t = .55 + i * .30
            q = A(0, .08 + .115 * (1 - np.cos(t)), .02 + .135 * np.sin(t))
            d = _u(A(0, .115 * np.sin(t), .135 * np.cos(t)))
            i_ = A(0, d[2], -d[1]) * (1 if A(0, d[2], -d[1]) @ (A(0, .195, .02) - q) > 0 else -1)            # vers l'intérieur de la courbe
            k = np.array([q + i_ * .004 - d * .021, q + i_ * .004 + d * .021, q + i_ * .029 + d * .017, q + i_ * .026 - d * .016])
            o.append(plaque(k[:, [2, 1]], .006, SILEX, i))
    else:
        l = np.stack([.02 + .15 * np.sin(a), .06 + .125 * (1 - np.cos(a))], 1)
        w = np.interp(a, [a[0], .8, a[-1]], [.010, .034, .002])[:, None]
        d = np.gradient(l, axis=0)
        d /= np.linalg.norm(d, axis=1)[:, None]
        i_ = np.stack([-d[:, 1], d[:, 0]], 1)
        if (i_[len(l) // 2] @ (np.array([.02, .185]) - l[len(l) // 2])) < 0:
            i_ = -i_
        o = [manche(-.075, .075, .0155, .0150, L, 2)]
        for s in (1, -1):                     # deux joues : le dos épais, le fil mince
            v = np.concatenate([np.c_[s * e + 0 * l[:, 0], (l + i_ * w * q)[:, 1], (l + i_ * w * q)[:, 0]] for e, q in ((.0, -.12), (.0042, .10), (.0, 1.))])
            n, k = np.concatenate([np.tile(_u((s, y, 0)), (len(l), 1)) for y in (.0, .0, .0)]), len(l)
            f = []
            for a_ in range(2):
                for c_ in range(k - 1):
                    p, q_ = a_ * k + c_, (a_ + 1) * k + c_
                    for t in ((p, p + 1, q_ + 1), (p, q_ + 1, q_)):
                        f.append(t if np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]])[0] * s > 0 else t[::-1])
            n[:k, 1:] -= .6 * i_[:, ::-1]
            n[2 * k:, 1:] += .35 * i_[:, ::-1]
            o.append(nu(v, _u(n), f, melange(METAL[m], np.clip(np.r_[0 * a + .4, 0 * a + .55, 0 * a + .95] + .2 * nuage(v, 30, 1), 0, 1)), .85))
    return tout(*o)


def epee(L, m="bronze"):
    w, l = (.050, .56) if m == "bronze" else (.046, .68)
    y = np.array([0, .06, .30, .62, .86, 1.]) * l
    g = w / 2 * np.array([1.05, .80, .92, 1.05, .70, 0]) if m == "bronze" else w / 2 * np.array([1, .96, .90, .84, .66, 0])
    d = np.stack([g, .06 + y], 1)
    o = [plaque(np.r_[d, (d * (-1, 1))[::-1][1:]], .011, METAL[m], 2, .95, False, .28, None), rondin((0, -.055, 0), (0, .05, 0), .0145, .0135, L, 2, ("3c2a1c", "6e4f32"), noeuds=0, cotes=[10, 7, 4][L])]
    f = Forme()
    f.ajoute(fuseau((0, .058, -.045), (0, .058, .045), .0085, .0085), METAL[m][1], .004, lustre=.9)
    f.ajoute(oeuf((0, -.066, 0), (.017, .013, .024), (0, 0, 0)), METAL[m][1], .004, lustre=.9)
    o.append(_teinte(f.maille([.004, .008, .015][L], [420, 140, 40][L]), METAL[m][0], METAL[m][2], 14, 2))
    if L < 2:
        for i in range(3):
            o.append(ligature((0, -.035 + i * .032, 0), (0, 1, 0), .0150, L, 2, .0035, "b98a3c"))
    return tout(*o)


def _pend(m):
    """Ce qui se tient par une anse : le poing la serre dans sa longueur, le reste pend dessous."""
    R = np.array([[0, 0, -1.], [1, 0, 0], [0, -1, 0]])
    return dict(m, v=m["v"] @ R.T, n=m["n"] @ R.T)


def panier_main(L):
    """Tenu par l'anse : il pend sous le poing fermé, à plat."""
    return tout(_pend(poser(panier(L, .17, .20, 3, None, .20), (0, -.39, 0))))


def hotte(L):
    """Portée au dos : l'origine est entre les épaules, z vers l'avant."""
    o = [poser(panier(L, .20, .46, 5), (0, -.40, -.27), (-4, 0, 0), 1.)]
    for s in (-1, 1):
        o.append(corde([(s * .12, .02, -.10), (s * .145, .185, -.02), (s * .15, .16, .10), (s * .16, .0, .135), (s * .19, -.14, .05), (s * .15, -.26, -.10)], .013, L, "6e4f32"))
    return tout(*o)


def lampe_main(L):
    return tout(poser(lampe_(L), (.05, 0, .0), (-90, 0, 0)))


def lampe_(L):
    from divers import lampe
    return poser(lampe(L), (0, -.03, 0), e=.62)


def pagaie(L):
    y = np.linspace(.42, .92, 9)
    g = np.array([.018, .035, .060, .078, .086, .086, .080, .062, .025])
    d = np.stack([g, y], 1)
    m = tout(manche(-.55, .60, .0155, .0165, L, 11), plaque(np.r_[d, (d * (-1, 1))[::-1]], .020, ("5a4028", "94703f", "b98f58"), 3, .35, False, .5),
             rondin((0, -.555, -.05), (0, -.555, .05), .015, .015, L, 2, noeuds=0))
    return poser(m, (0, 0, 0), (180, 0, 0))   # le pouce vers le haut, la pelle dessous


def seau(L, plein=True):
    c = lambda p, u, v: melange(("4b3420", "7d5a36", "a87e4e"), np.clip(.5 + .5 * np.sin(u * 2 * np.pi * 14) ** 9 * -1 + .3 * nuage(p * (1, .2, 1), 18, 2), 0, 1))
    o = [tour_([(.02, 0), (.10, .004), (.125, .13), (.14, .26)], L, c, [28, 16, 8][L], .25)]
    for y in (.06, .20):
        o.append(ligature((0, y, 0), (0, 1, 0), .118 + y * .1, L, 2, .008, "8a6538"))
    a = np.linspace(0, np.pi, 12)
    o.append(corde(np.stack([np.cos(a) * .138, .25 + np.sin(a) * .16, 0 * a], 1), .008, L, "a78a56"))
    if plein:
        o.append(disque(.130, .222, "5f9fb0", L, 1., None, "a9d6dc"))
    return tout(_pend(poser(tout(*o), (0, -.41, 0))))


OUTILS = {"tenu_" + k: v for k, v in {
    "percuteur": (percuteur, {}), "biface": (biface, {}), "racloir": (racloir, {}), "hache_polie": (hache_polie, {}),
    **{f"hache_{m}": (hache_metal, V(m=m)) for m in METAL}, "pic_pierre": (pic, {}), "pic_andouiller": (pic, V(genre="andouiller")),
    **{f"pic_{m}": (pic, V(genre=m)) for m in ("bronze", "fer")}, "houe": (houe, {}), "baton_fouir": (baton_fouir, {}), "epieu": (epieu, {}),
    "lance": (lance, {}), **{f"lance_{m}": (lance, V(m=m)) for m in ("bronze", "fer")}, "harpon": (harpon, {}), "arc": (arc, {}),
    "fleche": (trait, {}), "sagaie": (trait, V(genre="sagaie")), "propulseur": (propulseur, {}), "filet": (filet, {}), "filet_ouvert": (filet, V(ouvert=True)),
    "hamecon": (hamecon, {}), "batee": (batee, {}), "faucille": (faucille, {}), "faucille_bronze": (faucille, V(m="bronze")),
    **{f"epee_{m}": (epee, V(m=m)) for m in ("bronze", "fer")}, "panier": (panier_main, {}), "hotte": (hotte, {}), "lampe_graisse": (lampe_main, {}), "pagaie": (pagaie, {}),
    "seau_plein": (seau, V(plein=True)), "seau_vide": (seau, V(plein=False)),
}.items()}


def un(a):
    return un_(a, OUTILS)


if __name__ == "__main__":
    main(OUTILS, un)
