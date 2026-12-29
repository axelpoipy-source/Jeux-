"""Le campement qui grandit : réserves, fours, puits, métier, tombes, menhir, chantier, clôtures, champs, pont.
python village.py dossier [noms]"""
from prehistoire import *
from prehistoire import _r, un as un_, viande, poisson_sec, chevalet, peau_tendue
from argile import _v
from nature import _u, _teinte, _sol, _mousse
from roches import pan, finir, pied, GRANIT
from flore import lame, arc_

GRIS = ("5f5c58", "9a958a")
POT = ("8a4a2a", "b8693d", "d48e5a")


def disque(r, y, couleur, L=0, lustre=.95, rz=None, clair=None):
    """Une eau ou une cendre à plat au fond d'un trou."""
    k = [22, 12, 7][L]
    a = -np.arange(k) / k * 2 * np.pi
    v = np.r_[[(0, y, 0)], np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * (rz or r)], 1)]
    c = np.tile(rgb(couleur), (k + 1, 1))
    c[0] = rgb(clair or couleur)
    return nu(v, np.tile(UP, (k + 1, 1)), np.array([(0, i + 1, (i + 1) % k + 1) for i in range(k)]), c, lustre)


def pot(L, e=1., graine=1, bande=(), couvercle=None, pleine=None):
    m = tour_([(.02, 0), (.15, .01), (.24, .16), (.27, .34), (.20, .52), (.125, .60), (.155, .68)], L, terre_cuite(graine, POT, bande), lustre=.3, bosses=.004, graine=graine)
    o = [m]
    if couvercle:
        o.append(tour_([(.17, .67), (.16, .70), (.08, .73), (.01, .735)], L, lambda p, u, v: np.tile(rgb(couvercle), (len(p), 1)) * (1 + .15 * bruit(p, 14, 2))[:, None]))
        if L < 2:
            o.append(ligature((0, .635, 0), (0, 1, 0), .138, L, 3, .010))
    if pleine:
        o.append(disque(.13, .60, pleine, L))
    return poser(tout(*o), e=e)


def panier(L, r=.20, h=.24, graine=1, plein=None, anse=False):
    """Vannerie en boudins : la paille monte en spirale, cousue de brins plus sombres ; un bord épais."""
    nb = max(6, int(round(h / .022)))
    def f(u, v):
        a = -u * 2 * np.pi
        t = np.clip((v - .12) / .88, 0, 1)
        q = np.interp(v, [0, .12], [.02, r * .74]) * (v < .12) + (r * (.74 + .26 * np.sin(t * 1.45) ** .8 / np.sin(1.45) ** .8)) * (v >= .12)
        q = q + (.0048 * np.abs(np.sin(np.pi * nb * t)) if L == 0 else 0) * (v >= .12)
        return np.stack([np.cos(a) * q, .008 + (h - .008) * t, np.sin(a) * q], 1)
    def c(p, u, v):
        t = np.clip((v - .12) / .88, 0, 1)
        k = np.floor(t * nb)
        point = np.clip(np.sin(2 * np.pi * (u * 34 + k * .5)), 0, 1) ** 3
        bande = ((k == nb // 2) | (k == nb // 2 + 1)) * 1.
        base = np.clip(.62 + .22 * bruit(p, 14, graine) - .42 * point - .25 * (1 - np.abs(np.sin(np.pi * nb * t))), 0, 1)
        return melange(("6b4a28", "a8834e", "d9ba80"), base) * (1 - .45 * bande[:, None])
    o = [nappe(f, [48, 22, 9][L], [nb * 4 if nb < 14 else nb * 3, 8, 4][L], c, .012, True, .15)]
    if L < 2:
        an = np.linspace(0, 2 * np.pi, [49, 19][L])
        o.append(tige(np.stack([np.cos(an) * r, 0 * an + h + .002, np.sin(an) * r], 1), .0125, .0125, "b8935a", [7, 4][L], None, .15))
    if anse:
        an = np.linspace(0, np.pi, [22, 10, 6][L])
        o.append(tige(np.stack([np.cos(an) * r * .98, h - .01 + np.sin(an) * anse, 0 * an], 1), .011, .011, "8a6538", [7, 4, 3][L], None, .15))
    if plein:
        rr = _r(graine)
        for i in range([26, 10][L] if L < 2 else 3):
            a, q = i * 2.4, r * .8 * np.sqrt((i + .5) / 26)
            s = .032 * [1, 1.5, 2.6][L]
            o.append(pierre((np.cos(a) * q, h * .93 + .03 * (1 - q / r), np.sin(a) * q), (s, s * .9, s), 2, i + graine, plein))
    return tout(*o)


def remise(L, plein=0):
    """Un abri à étagères : ce qu'on y range se voit."""
    o = []
    for x in (-1.08, 1.08):
        o += [rondin((x, -.1, .42), (x * .99, 1.78, .42), .062, .052, L, int(x * 3 + 9), BOIS, .012), rondin((x, -.1, -.42), (x * .99, 2.12, -.42), .062, .052, L, int(x * 5 + 19), BOIS, .012)]
        o += [ligature((x * .99, 1.70, .42), (1, 0, 0), .07, L, 4), ligature((x, .55, .42), (1, 0, 0), .07, L, 3), ligature((x, 1.12, .42), (1, 0, 0), .07, L, 3)]
        o.append(rondin((x, 1.72, .70), (x, 2.18, -.62), .045, .04, L, 4, BOIS, .01))
    o += [rondin((-1.3, 1.76, .43), (1.3, 1.76, .43), .05, .045, L, 7, BOIS, .01), rondin((-1.3, 2.08, -.43), (1.3, 2.08, -.43), .05, .045, L, 8, BOIS, .01)]
    r = _r(4)
    for y in (.52, 1.09):
        for k in range(5 if L < 2 else 1):
            z = -.36 + k * .18 if L < 2 else 0
            o.append(poutre((-1.16, y, z), (1.16, y + r.uniform(-.008, .008), z), .165 if L < 2 else .84, .035, L, int(y * 9) + k, (0, 0, 1)))
    pan_ = pan_chaume((-1.42, 1.62, .92), (1.42, 1.62, .92), (1.42, 2.34, -.80), (-1.42, 2.34, -.80), L, 3, 6, long=.46)
    o.append(pan_)
    n = [0, 5, 10][plein]
    places = [(x, y) for y in (.54, 1.11) for x in (-.82, -.42, 0, .42, .82)]
    for i, (x, y) in enumerate(places[:n] if plein == 2 else places[::2][:n]):
        k = (i + int(y * 10)) % 5
        z = .10
        if k == 0:
            o.append(poser(panier(L, .17, .20, i, ("7a1f2a", "b8323a")), (x, y, z)))
        elif k == 1:
            o.append(poser(pot(L, .58, i, ((.34, .03, "e8d3a8"),), "8a6a44"), (x, y, z)))
        elif k == 2:
            for j in range(4):
                o.append(rondin((x - .16, y + .05 + .075 * (j // 2), z - .06 + .1 * (j % 2)), (x + .16, y + .05 + .075 * (j // 2), z - .06 + .1 * (j % 2)), .038, .036, L, j + i, BOIS))
        elif k == 3:
            o.append(poser(panier(L, .16, .17, i, ("a07a34", "d9b566")), (x, y, z)))
        else:
            for j in range(3):
                o.append(pierre((x - .09 + .09 * j, y + .06, z + .05 * (j % 2)), (.06, .05, .055), min(2, L + 1), i * 3 + j, GRIS))
    o.append(terre(1.45, .85, L, 5, .015))
    return tout(*o)


def paroi_peinte(L):
    """Une dalle dressée, peinte de bêtes à l'ocre et au charbon."""
    F = Forme()
    F.ajoute(pan((0, 1.0, 0), (1.35, 1.35, .42), 31, 9, .06), GRIS[0])
    F.ajoute(pan((-.75, .6, .02), (.55, .85, .38), 32, 9, .06), GRIS[0], .05)
    m = finir(F, 0 if L < 2 else L, ("a08a6c", "d8c6a4"), 31, 1.0, pas=.045, tri=[9000, 4200, 400][min(L, 2)], rel=.45, mousse="7a8a4c")
    p = m["v"]
    face = np.clip((m["n"][:, 2] - .35) * 5, 0, 1)

    def bete_(cx, cy, e, sens, coul, cornes):
        x, y = (p[:, 0] - cx) / e * sens, (p[:, 1] - cy) / e
        def seg(a, b, r):
            a, b = np.array(a), np.array(b)
            q = np.stack([x, y], 1) - a
            t = np.clip(q @ (b - a) / ((b - a) @ (b - a)), 0, 1)
            return np.linalg.norm(q - t[:, None] * (b - a), axis=1) - r
        d = np.min([seg((-.40, 0), (.30, .04), .17), seg((.30, .10), (.55, .20), .09), seg((.52, .20), (.70, .10), .055), seg((-.44, -.05), (-.50, -.42), .042), seg((-.30, -.1), (-.24, -.42), .042),
                    seg((.22, -.1), (.16, -.42), .042), seg((.32, -.05), (.44, -.40), .042), seg((-.55, .05), (-.66, -.18), .022)] + ([seg((.56, .26), (.66, .44), .025), seg((.66, .44), (.58, .52), .02)] if cornes else []), axis=0)
        k = np.clip(-d / .03 + .3, 0, 1) * face
        m["c"][:] = m["c"] + (rgb(coul) * (.85 + .3 * bruit(p, 12, 2))[:, None] - m["c"]) * (k * .9)[:, None]
    if L < 2:
        bete_(-.28, 1.28, .62, 1, "7a2a1a", True)
        bete_(.42, .86, .52, -1, "2a201c", True)
        bete_(-.45, .62, .46, 1, "9a4a22", False)
        bete_(.40, 1.48, .34, 1, "2a201c", False)
        for (x, y) in ((.02, .52), (.12, .60), (.02, .68)):                 # des mains
            k = np.clip((.055 - np.hypot(p[:, 0] - x, p[:, 1] - y)) / .02, 0, 1) * face
            m["c"] += (rgb("9a3420") - m["c"]) * k[:, None]
    return tout(m, *pied(L, 5, 1.25, .5, 6, .14, ("a08a6c", "d8c6a4")), poser(tour_([(.02, 0), (.10, .01), (.13, .07)], L, lambda p, u, v: np.tile(rgb("8e3a24"), (len(p), 1))), (.5, .01, .75)))


def tombe(L):
    r = _r(4)
    o = [cercle_de_pierres(1.02, 15, .14, L, 4, 0, GRIS, 0, .62), terre(.95, .58, L, 6, .07, ("5a2018", "a8432c"))]
    o += [os_((-.35, .10, -.12), (.10, .11, -.18), .026, L, 1), os_((-.30, .10, .10), (.15, .11, .16), .026, L, 2), os_((.12, .10, -.05), (.12, .11, .10), .02, L, 3)]
    o.append(poser(boule_crane(L), (.42, .10, 0), (0, -70, 0)))
    for i in range([14, 8, 3][L]):                                          # un collier de coquilles
        a = i / 14 * np.pi * 1.6
        o.append(pierre((.30 + np.cos(a) * .16, .10, np.sin(a) * .17), (.022, .014, .018), 2, i, ("d8c9a8", "f4ecd8")))
    for s in (-1, 1):
        t = [(-.62, .08, s * .22), (-.70, .24, s * .30), (-.60, .42, s * .38), (-.44, .52, s * .36)]
        o.append(tige(t, .024, .008, "c2ad85", 6 if L == 0 else 4))
    for i in range([26, 12, 5][L]):                                         # des fleurs déposées
        a, q = r.uniform(0, 6.28), r.uniform(.2, .7)
        o.append(pierre((np.cos(a) * q, .11, np.sin(a) * q * .55), (.024, .016, .024), 2, i, (["c9a52e", "f0d765"], ["6f5fae", "a99be0"], ["e6e0d0", "ffffff"])[i % 3]))
    return tout(*o)


def boule_crane(L):
    f = Forme()
    f.ajoute(oeuf((0, .10, -.02), (.085, .095, .11)), OS[1], .02, lustre=.35)
    f.ajoute(oeuf((0, .055, .06), (.055, .055, .05)), OS[1], .03, lustre=.35)
    for s in (-1, 1):
        f.creuse(oeuf((s * .034, .085, .095), (.020, .021, .03)), "2b2018", .006)
    f.creuse(oeuf((0, .055, .11), (.010, .016, .02)), "2b2018", .004)
    return f.maille([.009, .016, .03][L], [900, 300, 90][L])


def jarres(L):
    o = [poser(pot(L, 1.42, 1, ((.40, .018, "ead7ae"), (.45, .010, "5a2c1a"))), (0, 0, -.22)), poser(pot(L, 1.12, 2, ((.36, .020, "ead7ae"),), "5f7f8c"), (-.50, 0, .20), (0, 40, 0)), poser(pot(L, 1.0, 3, ((.30, .03, "5a2c1a"),), None, "3f6f86"), (.50, 0, .22))]
    o.append(terre(.95, .62, L, 2, .015))
    return tout(*o)


def tumulus(L):
    r = _r(8)
    F = Forme()
    F.ajoute(oeuf((0, .05, 0), (1.55, 1.05, 1.15)), "5a4130", .02)
    m = finir(F, L, ("4a3524", "7d5d40"), 8, 2., pas=.06, tri=1600, mousse="6b7d3a", creux=.4)
    o = [m]
    for ring, (n, k, y, t) in enumerate([(17, 1.0, .10, .24), (13, .86, .46, .21), (8, .60, .80, .18)]):
        for i in range(n if L < 2 else n // 2):
            a = i / (n if L < 2 else n // 2) * 2 * np.pi + ring * .3
            s = t * r.uniform(.8, 1.15) * (1 if L < 2 else 1.4)
            o.append(pierre((np.cos(a) * 1.58 * k, y, np.sin(a) * 1.18 * k), (s, s * .8, s), min(2, L + (ring > 0)), i + ring * 20, GRIS))
    o.append(_dalle(L, (0, 1.0, -.1), .24, 1.05, 3))
    o += [poser(bois_de_cerf(L), (-.75, .75, .25), (0, 30, 60), 1.3), poser(bois_de_cerf(L), (.8, .72, .2), (0, -20, 110), 1.2), poser(crane((0, 0, 0), .8, L=L, cornes="aurochs"), (.05, .70, .82), (30, 0, 0))]
    return tout(*o)


def _dalle(L, p, l, h, graine, teintes=GRIS):
    F = Forme()
    F.ajoute(pan((0, h * .5, 0), (l * 1.15, h * .60, l * .75), graine, 12, .05), teintes[0])
    return poser(finir(F, L, teintes, graine, 2.2, pas=.035 * max(1, h), tri=1200, rel=.5), p)


def menhir(L):
    F = Forme()
    F.ajoute(pan((0, 1.55, 0), (.72, 2.35, .55), 12, 12, .07), GRANIT[0])
    F.ajoute(pan((0, .6, 0), (.80, 1.1, .62), 13, 10, .07), GRANIT[0], .08)
    m = finir(F, L, GRANIT, 12, pas=.05, tri=3600)
    p = m["v"]
    if L < 2:                                                               # des spirales piquées dans la pierre
        for cx, cy, e in ((-.05, 2.3, .22), (.12, 1.65, .25), (-.10, 1.05, .20)):
            q = np.hypot(p[:, 0] - cx, p[:, 1] - cy) / e
            t = np.arctan2(p[:, 1] - cy, p[:, 0] - cx) / 2 / np.pi
            k = (np.cos((q * 3 - t) * 2 * np.pi) > .35) * (q < 1) * np.clip((m["n"][:, 2] - .3) * 4, 0, 1)
            m["c"] *= (1 - .55 * k)[:, None]
    return tout(m, *pied(L, 12, .95, .75, 9, .20, GRANIT), poser(crane((0, 0, 0), .7, L=L, cornes="cerf"), (.75, .02, .72), (0, 35, 0)))


def fumoir(L):
    o = []
    for z in (-.75, .75):
        o += [rondin((-1.05, -.1, z), (.14, 2.05, z), .05, .038, L, int(z * 4 + 5), BOIS, .015), rondin((1.05, -.1, z), (-.14, 2.05, z), .05, .038, L, int(z * 4 + 15), BOIS, .015), ligature((0, 1.86, z), (0, 0, 1), .085, L, 5)]
    o.append(rondin((0, 1.90, -1.0), (0, 1.90, 1.05), .045, .04, L, 9, BOIS, .01))
    for s in (-1, 1):
        f = lambda u, v, s=s: np.stack([s * (.98 - v * .96) + s * .03 * np.sin(u * 19) * (1 - v), .08 + v * 1.86 + .02 * np.sin(u * 13 + v * 5), -.85 + u * 1.6 * (1 - .04 * v)][::1], 1)
        g = f if s < 0 else (lambda u, v, f=f: f(1 - u, v))
        o.append(nappe(g, [22, 12, 5][L], [16, 8, 3][L], pelage(5 + s, ("4a3423", "7f5d3f", "a98560"), 2.4, (.33, .66)), .016, trous=lambda u, v: v < .05 + .05 * np.abs(np.sin(u * 23))))
    o.append(nappe(lambda u, v: np.stack([(u - .5) * 2.0 * (1 - v * .97), .08 + v * 1.84, -.84 + 0 * u], 1), [14, 8, 4][L], [12, 6, 3][L], pelage(11, ("4a3423", "7f5d3f", "a98560")), .016))
    for i, y in enumerate((1.12, 1.42)):
        w = 1.05 * (1 - y / 2.02)
        o.append(rondin((-w - .05, y, .52), (w + .05, y, .52), .022, .02, L, i, BOIS, .01))
        for x in np.linspace(-w * .72, w * .72, 4 - i):
            o.append(poser(poisson_sec(L, (0, 0, 0)), (x, y - .24, .52), (0, 90, 0), .8))
    o += [cercle_de_pierres(.36, 9, .09, L, 3, 0, GRIS, .7), braises(.30, L, 2, .02), terre(1.15, 1.0, L, 6, .015)]
    return tout(*o)


def grenier(L):
    """Un grenier sur pilotis, au plancher hors d'atteinte des rongeurs."""
    o = []
    for x in (-.78, .78):
        for z in (-.58, .58):
            o.append(rondin((x, -.1, z), (x, 2.08, z), .075, .062, L, int(x * 3 + z * 5 + 9), BOIS, .008))
            o.append(tour_([(.05, .70), (.17, .70), (.18, .745), (.05, .75)], L, lambda p, u, v: melange(GRIS, np.clip(.5 + nuage(p, 5, 2), 0, 1))))      # disques contre les rats
    for k in range([8, 5, 1][L]):
        n = [8, 5, 1][L]
        z = -.72 + 1.44 * (k + .5) / n
        o.append(poutre((-1.12, .82, z), (1.12, .82, z), 1.42 / n, .045, L, k, (0, 0, 1)))
    n = [9, 6, 1][L]
    for cote, (a, b) in enumerate([((-.78, -.58), (.78, -.58)), ((-.78, .58), (-.30, .58)), ((.30, .58), (.78, .58)), ((-.78, -.58), (-.78, .58)), ((.78, -.58), (.78, .58))]):
        a, b = np.array(a), np.array(b)
        for k in range(n):                                                  # des parois de rondins couchés
            y = .90 + 1.10 * (k + .5) / n
            o.append(rondin((a[0], y, a[1]), (b[0], y, b[1]), .62 / n if L < 2 else .5, None, L, cote * 11 + k, BOIS, .01) if L < 2 else poutre((a[0], y, a[1]), (b[0], y, b[1]), 1.1, .08, L, k, (0, 1, 0)))
    o += [rondin((-.33, .84, .60), (-.33, 1.98, .60), .045, .04, L, 3), rondin((.33, .84, .60), (.33, 1.98, .60), .045, .04, L, 4), rondin((-.40, 1.93, .61), (.40, 1.93, .61), .04, .04, L, 5)]
    o.append(poutre((0, .86, .50), (0, 1.95, .50), .62, .03, L, 8, (1, 0, 0), teintes=("2a1c12", "4a3422")))
    for s in (-1, 1):
        a = [(-1.18, 1.72, s * 1.02), (1.18, 1.72, s * 1.02), (1.10, 2.86, 0), (-1.10, 2.86, 0)]
        o.append(pan_chaume(*(a if s > 0 else [a[1], a[0], a[3], a[2]]), L, 5 + s, 7, long=.46))
        o.append(nappe(lambda u, v, s=s: np.stack([0 * u + s * .80, 1.95 + v * .88, ((u - .5) * 1.5 * (1 - v)) * (-s)], 1), [8, 4, 2][L], [5, 3, 1][L], lambda p, u, v: melange(("5a3f26", "8f6b42"), np.clip(.5 + .5 * np.sin(p[:, 2] * 40), 0, 1)), .04))
    o.append(rondin((-1.16, 2.90, 0), (1.16, 2.90, 0), .06, .055, L, 6, BOIS))
    for s in (-1, 1):                                                       # l'échelle
        o.append(rondin((s * .20, -.02, 1.52), (s * .18, 1.02, .70), .032, .028, L, 9 + s, BOIS, .01))
    for k in range(5 if L < 2 else 0):
        t = (k + .6) / 5.2
        o.append(rondin((-.25, 1.02 * t, 1.52 - .82 * t), (.25, 1.02 * t, 1.52 - .82 * t), .022, .022, min(2, L + 1), k, BOIS))
    o.append(terre(1.25, 1.1, L, 4, .015))
    return tout(*o)


def enclos(L, R=2.55, n=34):
    o = []
    r = _r(3)
    n = [n, n, 16][L]
    a = np.arange(n) / n * 2 * np.pi + .02
    P = np.stack([np.cos(a) * R, 0 * a, np.sin(a) * R * .92], 1)
    ouv = np.abs(np.arctan2(np.sin(a - np.pi / 2), np.cos(a - np.pi / 2))) < .24
    for i in range(n):
        if ouv[i]:
            continue
        o.append(rondin(P[i] + (0, -.1, 0), P[i] * (1.01, 1, 1.01) + (r.uniform(-.02, .02), 1.0 + r.uniform(-.06, .16), 0), .034, .026, min(2, L + 1), i, BOIS, .02))
    for k in range([9, 6, 3][L]):
        y = .12 + .82 * k / [8, 5, 2][L]
        b = np.linspace(np.pi / 2 + .27, np.pi / 2 + 2 * np.pi - .27, [90, 56, 20][L])
        d = .035 * np.sign(np.sin(np.arange(len(b)) * np.pi * n / len(b) * 1.0 + k * np.pi + .1))
        q = np.stack([np.cos(b) * (R + d), y + .015 * np.sin(b * 9 + k), np.sin(b) * (R + d) * .92], 1)
        o.append(tige(q, [.019, .026, .06][L], None or [.019, .026, .06][L], ["6b4a2c", "8f6a42", "7a5836"][k % 3], [4, 3, 3][L]))
    z = np.sin(np.pi / 2) * R * .92
    for s in (-1, 1):
        o.append(rondin((s * .66, -.1, z * .985), (s * .66, 1.35, z * .985), .06, .05, L, 40 + s, BOIS, .01))
    for y in (.30, .62, .94):
        o.append(rondin((-.62, y, z), (.62, y, z), .026, .024, L, int(y * 50), BOIS))
    o.append(rondin((-.6, .30, z + .03), (.6, .94, z + .03), .024, .022, L, 60, BOIS))
    return tout(*o)


def four_potier(L):
    F = Forme()
    F.ajoute(oeuf((0, .28, -.05), (.92, 1.02, .80)), POT[1], .02)
    F.ajoute(meche([(0, .18, .45), (0, .20, .80)], .42, .38), POT[1], .10)
    F.creuse(meche([(0, .12, 1.4), (0, .18, .30)], .27, .24), "000000", .03)
    F.creuse(meche([(0, .30, 1.4), (0, .30, .35)], .26, .20), "000000", .03)
    F.creuse(meche([(.10, 1.6, -.1), (.08, 1.05, -.08)], .11, .10), "000000", .02)
    m = finir(F, L, ("7e4a30", "c98a5e"), 4, 2.2, pas=.04, tri=3200, mousse=None, rel=.35)
    p = m["v"]
    suie = np.exp(-((np.hypot(p[:, 0], p[:, 1] - .45) / .45) ** 2)) * (p[:, 2] > .5) + np.exp(-(np.hypot(p[:, 0] - .09, p[:, 2] + .08) / .22) ** 2) * (p[:, 1] > .9)
    m["c"] *= (1 - .75 * np.clip(suie, 0, 1))[:, None]
    o = [m, poser(pot(L, .62, 1, ((.34, .02, "ead7ae"),)), (-.98, 0, .55)), poser(pot(L, .5, 2), (-.62, 0, .92)), poser(pot(L, .42, 5, ((.3, .03, "5a2c1a"),)), (-1.12, 0, .98))]
    for k in range(5 if L < 2 else 2):
        o.append(rondin((.70 + .02 * k, .05 + .085 * (k // 3), .62 + .11 * (k % 3)), (1.25, .05 + .085 * (k // 3), .52 + .11 * (k % 3)), .045, .042, L, k, BOIS))
    return tout(*o, cercle_de_pierres(.98, 17, .10, L, 4, 0, GRIS, 0, .86), poser(braises(.2, L, 3), (0, .03, .62)), terre(1.35, 1.15, L, 4, .015))


def four_fondeur(L):
    F = Forme()
    prof = [(0, .74), (.45, .72), (.95, .55), (1.45, .40), (1.62, .42)]
    F.ajoute(meche([(0, .10, 0), (0, .55, 0), (0, 1.05, 0), (0, 1.55, 0)], .74, .40), POT[1], .03)
    F.creuse(meche([(0, 2.2, 0), (0, .9, 0)], .27, .30), "000000", .02)
    F.creuse(meche([(0, .10, 1.4), (0, .26, .2)], .20, .18), "000000", .03)
    m = finir(F, L, ("7a4a32", "bd8058"), 6, 2.4, pas=.04, tri=2800, mousse=None, rel=.4)
    p = m["v"]
    m["c"] *= (1 - .7 * np.clip((p[:, 1] - 1.25) / .5, 0, 1) * (.6 + .4 * bruit(p, 6, 2)))[:, None]
    o = [m, cercle_de_pierres(.80, 14, .13, L, 6, 0, GRIS, 0, 1.), cercle_de_pierres(.74, 13, .11, L, 7, .19, GRIS)]
    o.append(tour_([(.02, 0), (.09, 0), (.08, .55), (.075, .56)], L, terre_cuite(3)))
    o[-1] = poser(o[-1], (.62, .30, .62), (62, 45, 0))                       # la tuyère
    o.append(poser(peau_tendue(L, .55, .7, 5, .05, .03), (1.05, .22, 1.02), (-75, 45, 0)))           # le soufflet de peau
    o.append(poser(disque(.16, .02, "e0843a", L, .8), (0, .03, 0)) if False else terre(1.2, 1.1, L, 3, .015, ("2c2320", "5b4a3d")))
    for i in range([9, 5, 2][L]):
        a = .3 + i * .33
        o.append(pierre((np.cos(a) * 1.05, .05, np.sin(a) * 1.0), (.08, .06, .07), min(2, L + 1), i, ("1d1b1c", "4a4448")))
    return tout(*o)


def trou_eau(L):
    r = _r(5)
    o = [cercle_de_pierres(.98, 15, .14, L, 9, 0, ("6a625c", "a3968a"), 0, .68), disque(.86, .035, "24505f", L, .95, .58, "4f8696")]
    o += [rondin((.98, .05, -.25), (1.18, 1.05, -.42), .028, .024, L, 3, BOIS, .02), poutre((.96, -.02, -.22), (1.0, .20, -.27), .17, .025, L, 3)]
    for i in range([7, 4, 2][L]):
        a = 2.4 + i * .28
        q = A(np.cos(a) * 1.12, 0, np.sin(a) * .85)
        o.append(tige([q, q + (.02, .3, 0), q + (.08, .55 + .05 * (i % 3), .02)], .012, .004, "6d8a3a", 3))
    return tout(terre(1.25, .95, L, 5, .015, ("3a2b1e", "5f4934")), *o)


def puits(L):
    o = [disque(.50, .28, "1b3f4d", L, .95, None, "356a7a")]
    for k in range(5):
        n = [13, 11, 8][L]
        for i in range(n):
            a = (i + .5 * (k % 2)) / n * 2 * np.pi
            t = .60 * np.pi / n
            if L == 2 and k % 2:
                continue
            o.append(pierre((np.cos(a) * .60, .08 + .135 * k, np.sin(a) * .60), (.12, .082 * (1 if L < 2 else 1.8), t * 1.05), min(2, L + 1), k * 20 + i, GRIS, (0, -np.degrees(a), 0)))
    o += [rondin((-.98, -.1, 0), (-.92, 2.02, 0), .065, .05, L, 1, BOIS, .015), rondin((.98, -.1, 0), (.92, 2.18, 0), .065, .05, L, 2, BOIS, .015), rondin((-1.15, 1.92, 0), (1.15, 2.05, 0), .055, .05, L, 3, BOIS, .01)]
    o += [ligature((-.92, 1.93, 0), (0, 0, 1), .08, L, 4), ligature((.92, 2.03, 0), (0, 0, 1), .08, L, 4), ligature((0, 1.985, 0), (1, 0, 0), .062, L, 7, .014)]
    o.append(corde([(0, 1.93, .05), (.01, 1.2, .04), (0, .30, .02)], .014, min(L, 1)))
    def seau(p):
        s = tour_([(.02, 0), (.13, 0), (.165, .28)], L, lambda p, u, v: melange(("5a3d24", "a07a4a"), np.clip(.5 + .5 * np.sin(u * 2 * np.pi * 11), 0, 1)))
        q = [s, ligature((0, .07, 0), (0, 1, 0), .142, L, 1, .010), ligature((0, .22, 0), (0, 1, 0), .16, L, 1, .010), disque(.15, .24, "3f7384", L)]
        t = np.linspace(0, np.pi, 9)
        q.append(tige(np.stack([np.cos(t) * .165, .28 + np.sin(t) * .17, 0 * t], 1), .010, .010, "c2a36c", 4))
        return poser(tout(*q), p, (0, 25, 0))
    o.append(seau((1.10, .01, .55)))
    return tout(terre(1.35, 1.05, L, 5, .015, ("3d2a1c", "6e4f34")), *o)


def metier(L):
    o = [rondin((-.80, -.1, .30), (-.70, 2.18, -.18), .055, .042, L, 1, BOIS, .012), rondin((.80, -.1, .30), (.70, 2.18, -.18), .055, .042, L, 2, BOIS, .012), rondin((-.95, 2.02, -.15), (.95, 2.02, -.15), .05, .045, L, 3, BOIS, .008),
         rondin((-.62, -.1, -.75), (-.70, 1.85, -.14), .038, .032, L, 5, SOMBRE, .02), rondin((.62, -.1, -.75), (.70, 1.85, -.14), .038, .032, L, 6, SOMBRE, .02), rondin((-.90, .78, .16), (.90, .78, .16), .03, .028, L, 7, BOIS, .008)]
    for s in (-1, 1):
        o += [ligature((s * .71, 2.02, -.15), (1, 0, 0), .065, L, 4), ligature((s * .765, .78, .14), (1, 0, 0), .06, L, 3)]
    def motif(p, u, v):
        c = np.tile(rgb("dccaa0"), (len(p), 1)) * (1 + .10 * np.sin(u * 160) + .08 * bruit(p, 30, 2))[:, None]
        for y, t in ((.18, "8e3a24"), (.24, "2f4f63"), (.55, "8e3a24"), (.62, "c08a34")):
            c = np.where((np.abs(v - y) < .025)[:, None], rgb(t), c)
        return c
    o.append(nappe(lambda u, v: np.stack([(u - .5) * 1.12, 1.98 - (1 - v) * .85, -.10 + (1 - v) * .06], 1), [28, 12, 4][L], [26, 12, 3][L], motif, .012))
    n = [22, 12, 6][L]
    for i in range(n):
        x = (i + .5) / n * 1.10 - .55
        o.append(tige([(x, 1.14, -.045), (x, .80, .08 if i % 2 else .20), (x * .98, .34, .12)], .006 * [1, 1.6, 3][L], None or .006 * [1, 1.6, 3][L], "e6d8b4", 3))
    for i in range(n // 2):
        x = (i + .5) / (n // 2) * 1.08 - .54
        o.append(tour_([(.02, 0), (.055, .01), (.055, .07), (.015, .085)], 2 if L else 1, terre_cuite(i)))
        o[-1] = poser(o[-1], (x, .24 + .02 * (i % 2), .12))
    o += [poser(panier(L, .19, .20, 3, ("d8c9a0", "f4ecd6")), (1.10, 0, .42)), terre(1.25, .85, L, 4, .015)]
    return tout(*o)


def chantier(L):
    """Un chantier : les matières prêtes, une corde, le tracé au sol."""
    o = []
    for k in range(7):
        i, j = (k, 0) if k < 4 else (k - 4 + .5, 1)
        o.append(rondin((-1.05, .10 + .16 * j, -.55 + .19 * i), (.25, .10 + .16 * j, -.60 + .19 * i), .09, .08, L, k, BOIS))
    for k in range(6):
        o.append(pierre((.72 + .26 * (k % 2), .12 + .20 * (k // 2), -.15 + .05 * (k % 3)), (.15, .10, .20), min(L + 1, 2) if L else 0, k + 3, GRIS, (0, 8 * k, 0)))
    t = np.linspace(0, 8 * np.pi, [80, 34, 12][L])
    o.append(corde(np.stack([.55 + np.cos(t) * (.24 + t * .002), .02 + t * .0035, .62 + np.sin(t) * (.22 + t * .002)], 1), .016, L))
    for x, z in ((-1.15, .85), (1.2, .85), (1.2, -.85), (-1.15, -.85)):
        o.append(rondin((x, -.1, z), (x, .55, z), .028, .024, L, int(x * 5 + z * 9 + 20), BOIS, pointe=False))
    if L < 2:
        o.append(corde([(-1.15, .42, .85), (0, .38, .85), (1.2, .42, .85), (1.2, .40, -.85), (0, .36, -.85), (-1.15, .42, -.85), (-1.15, .42, .85)], .008, 1))
    o += [rondin((-.55, .02, .62), (-.15, .62, .30), .022, .02, L, 9, BOIS), terre(1.35, 1.0, L, 6, .015)]
    return tout(*o)


def fosse_reserve(L):
    o = [cercle_de_pierres(1.02, 17, .13, L, 6, 0, GRIS, 0, .66), disque(.92, .03, "1c1410", L, .05, .58, "120c09")]
    r = _r(5)
    for i in range([9, 6, 3][L]):
        a, q = i * 2.4, .5 * np.sqrt((i + .5) / 9)
        o.append(pierre((np.cos(a) * q + .2, .06, np.sin(a) * q * .6 + .15), (.07, .05, .06), min(2, L + 1), i, (("8a5a2a", "c99a54"), ("7a2a22", "b8483a"))[i % 2]))
    o.append(nappe(lambda u, v: np.stack([-1.05 + u * 1.45 - .30 * v, .15 + .10 * np.sin(u * 3) + .02 * np.sin(v * 9 + u * 5), .62 - v * 1.35], 1), [16, 9, 4][L], [16, 9, 4][L], pelage(8, ("5f4229", "94704a", "bd9a6e")), .018, trous=lambda u, v: (np.hypot((u - .5) * 2, (v - .5) * 2) > 1.05)))
    for p in ((-.85, .20, .2), (-.6, .24, -.5), (.12, .24, -.55), (-.1, .24, .5)):
        o.append(pierre(p, (.11, .08, .10), min(2, L + 1), int(p[0] * 10 + 12), GRIS))
    o += [os_((-1.1, .17, -.1), (-.6, .22, -.72), .03, L, 4), os_((.35, .20, -.60), (.50, .18, .45), .03, L, 5)]
    return tout(terre(1.3, .95, L, 4, .015), *o)


def nasse(L):
    a = lambda t: .27 * np.sqrt(np.clip(1 - ((t - .72) / .75) ** 2, .0, 1)) + .015
    n = [15, 11, 6][L]
    o = []
    for i in range(n):
        w = i / n * 2 * np.pi
        t = np.linspace(0, 1, [9, 6, 4][L])
        o.append(tige(np.stack([np.cos(w) * a(t), np.sin(w) * a(t), t * 1.25 - .6], 1), .011, .011, ["7a5836", "9a7548"][i % 2], 3))
    for k in range([9, 6, 3][L]):
        t = .10 + .9 * k / [8, 5, 2][L]
        w = np.linspace(0, 2 * np.pi, [25, 15, 8][L])
        o.append(tige(np.stack([np.cos(w) * a(t) * 1.03, np.sin(w) * a(t) * 1.03, 0 * w + t * 1.25 - .6], 1), .013, .013, "5f432a", 3))
    m = tout(*o)
    return tout(poser(m, (0, .22, 0), (8, 0, 0)), corde([(0, .42, -.4), (.3, .25, -.6), (.62, .05, -.55)], .012, min(L, 1)), rondin((.62, -.3, -.55), (.62, .55, -.55), .03, .025, L, 2, BOIS))


# ------------------------------------------------------------------ clôtures : une section va du milieu d'une case à son bord
def bras(L, genre, long=.5):
    """Une demi-section le long de +x, de 0 à long (m) : la carte les tourne et les répète selon les voisines."""
    o = []
    if genre == "pieux":
        n = max(2, int(round(long / .165)))
        for i in range(n if L < 2 else max(1, n // 2)):
            k = n if L < 2 else max(1, n // 2)
            x = (i + .5) / k * long
            h = 2.62 + .20 * np.sin(i * 2.4 + 1) + .06 * np.sin(i * 5.1)
            o.append(rondin((x, -.25, .012 * np.sin(i * 3)), (x, h, 0), .55 * long / k, .50 * long / k, L, i + 1, BOIS, .006, pointe=True))
        for y in (.75, 1.95):
            o.append(rondin((0, y, -.13), (long, y, -.13), .05, .05, L, int(y * 7), BOIS, coupe=False))
            if L < 2:
                o.append(rondin((0, y, .10), (long, y, .10), .018, .018, 1, int(y * 9), (CORDE, "e0c48c"), coupe=False))
    elif genre == "barriere":
        o.append(rondin((long * .5, -.15, 0), (long * .5, 1.12, 0), .055, .048, L, 3, BOIS, .006))
        for i, y in enumerate((.28, .56, .84)):
            z = .06 * (1 if i % 2 else -1)
            o.append(rondin((0, y, z), (long, y, z), .038, .036, L, i + 5, BOIS, .004, coupe=False))
    elif genre == "pieux_croises":
        n = max(1, int(round(long / .32)))
        for i in range(n):
            x = (i + .5) / n * long
            s = 1 if i % 2 else -1
            o.append(rondin((x - .10 * s, -.18, .42), (x + .10 * s, 1.05, -.42), .045, .035, L, i, BOIS, .01, pointe=True))
            o.append(rondin((x + .12 * s, -.18, -.42), (x - .08 * s, 1.05, .42), .045, .035, L, i + 9, BOIS, .01, pointe=True))
        o.append(rondin((0, .43, 0), (long, .43, 0), .045, .045, L, 4, BOIS, coupe=False))
    elif genre == "grille_eau":
        n = max(2, int(round(long / .26)))
        for i in range(n):
            x = (i + .5) / n * long
            o.append(rondin((x, -1.4, 0), (x, 1.55 + .12 * np.sin(i * 2.4), 0), .062, .055, L, i + 1, ("3b2b1e", "7d6040"), .006, pointe=True))
        for y in (.15, 1.05):
            o.append(rondin((0, y, -.09), (long, y, -.09), .05, .05, L, int(y * 7), ("3b2b1e", "7d6040"), coupe=False))
    elif genre == "fosse":
        f = lambda u, v: np.stack([v * long, np.interp(u, [0, .14, .24, .42, .58, .76, .86, 1], [-.03, .20, .06, -.02, -.02, .06, .20, -.03]) + .02 * nuage(np.stack([u * 3, v * long * 2, u * 0], 1), 2, 3), (u - .5) * 1.75], 1)
        o.append(nappe(f, [20, 10, 6][L], [6, 3, 1][L], lambda p, u, v: melange(("120d0a", "2c2018", "5d4530", "84664a"), np.interp(u, [0, .14, .26, .40, .60, .74, .86, 1], [.8, 1, .5, 0, 0, .5, 1, .8]) * (.85 + .3 * bruit(p, 7, 4))), .02))
        if L < 2:
            for i in range(4):
                o.append(pierre(((i + .5) / 4 * long, .15, (.66 if i % 2 else -.66)), (.06, .05, .06), 2, i, GRIS))
    return tout(*o)


def porte(L, genre, large=2.5, part="cadre"):
    """Une porte de deux cases : « cadre » (les poteaux) et « vantail » (il tourne sur x = 0, long de large - .3)."""
    o = []
    h = 2.55 if genre == "pieux" else 1.25
    if part == "cadre":
        for s in (-1, 1):
            o.append(rondin((s * large / 2, -.3, 0), (s * large / 2, h + .55 if genre == "pieux" else 1.35, 0), .13 if genre == "pieux" else .08, .115 if genre == "pieux" else .07, L, 5 + s, BOIS, .006))
        if genre == "pieux":
            o.append(rondin((-large / 2 - .22, h + .28, 0), (large / 2 + .22, h + .28, 0), .10, .095, L, 9, BOIS, .006))
            for s in (-1, 1):
                o.append(ligature((s * large / 2, h + .28, 0), (1, 0, 0), .15, L, 5, .016))
            o.append(poser(crane((0, 0, 0), .8, L=L, cornes="aurochs"), (0, h + .20, .12), (10, 0, 0)))
    else:
        l = large - .26
        if genre == "pieux":
            n = [7, 5, 1][L]
            for i in range(n):
                x = (i + .5) / n * l
                o.append(poutre((x, .08, 0), (x, h - .02 - .05 * (i % 2), 0), l / n * .97, .06, L, i, (1, 0, 0)))
            for y in (.5, 1.9):
                o.append(poutre((.03, y, .055), (l - .03, y, .055), .15, .05, L, int(y * 5), (0, 1, 0), teintes=("4a3220", "8a6640")))
            o.append(poutre((.10, .52, .055), (l - .1, 1.88, .055), .13, .045, L, 7, (0, 1, 0), teintes=("4a3220", "8a6640")))
        else:
            for y in (.22, .52, .82, 1.10):
                o.append(rondin((0, y, 0), (l, y, 0), .036, .034, L, int(y * 9), BOIS, .004))
            o += [rondin((.05, .16, .04), (l - .05, 1.12, .04), .032, .03, L, 8, BOIS), rondin((.04, .12, 0), (.04, 1.20, 0), .042, .04, L, 3, BOIS), rondin((l - .04, .12, 0), (l - .04, 1.20, 0), .042, .04, L, 4, BOIS)]
    return tout(*o)


# ------------------------------------------------------------------ champs, pont, petites choses
def sillons(L, l=1.0, p=1.0, mouille=False):
    """La terre bêchée d'une case (1 m) : des billons qui se raccordent d'une case à l'autre."""
    f = lambda u, v: np.stack([(u - .5) * l, .055 + .055 * np.cos(v * 4 * 2 * np.pi) + .022 * nuage(np.stack([np.sin(u * 2 * np.pi) * 2, v * 8, np.cos(u * 2 * np.pi) * 2], 1), 1.4, 3), (.5 - v) * p], 1)
    m = nappe(f, [14, 7, 3][L], [32, 16, 9][L], lambda p, u, v: melange(("2f2016", "5b4029", "805d3e"), np.clip(.45 + .42 * np.cos(v * 4 * 2 * np.pi) + .35 * bruit(p, 11, 5), 0, 1)), .10)
    o = [m]
    r = _r(2)
    for i in range([14, 5, 0][L]):
        o.append(pierre((r.uniform(-.45, .45), .10, r.uniform(-.45, .45)), A(.035, .025, .032) * r.uniform(.6, 1.3), 2, i, ("3a281b", "7a593b")))
    return tout(*o)


def pont_travee(L, large=2.1):
    """Un mètre de pont, le long de +z : le jeu en pose autant qu'il faut."""
    o = []
    for x in (-.78, .78):
        o.append(rondin((x, .22, -.52), (x, .22, .52), .13, .13, L, int(x * 3 + 5), SOMBRE, 0, coupe=False))
    n = [6, 6, 1][L]
    for i in range(n):
        z = -.5 + (i + .5) / n
        o.append(rondin((-large / 2 - .03 * np.sin(i * 5), .41, z), (large / 2 + .04 * np.sin(i * 3), .41, z), .078, .074, L, i + 1, BOIS, .006) if L < 2 else poutre((-large / 2, .43, 0), (large / 2, .43, 0), 1., .1, L, 1, (0, 0, 1)))
    for x in (-.78, .78):
        if L < 2:
            for i in range(n):
                o.append(ligature((x, .40, -.5 + (i + .5) / n), (1, 0, 0), .084, 1, 1, .012))
    return tout(*o)


def pont_pied(L):
    o = []
    for x in (-.95, .95):
        o += [rondin((x, -2.2, 0), (x, 1.25, 0), .10, .085, L, int(x * 3 + 7), SOMBRE, .006), ligature((x, .36, 0), (0, 1, 0), .11, L, 5, .016), ligature((x, 1.05, 0), (0, 1, 0), .098, L, 3, .014)]
    o.append(rondin((-1.05, .10, 0), (1.05, .10, 0), .08, .075, L, 3, SOMBRE, .006))
    return tout(*o)


def flute(L):
    m = rondin((-.30, .16, 0), (.30, .19, 0), .032, .028, L, 1, OS, .01)
    o = [m]
    for i in range(5):
        o.append(poser(disque(.010, 0, "1c130d", 2, .1), (-.10 + .08 * i, .2065 + .004 * i, 0)))
    o += [ligature((-.24, .163, 0), (1, 0, 0), .034, L, 3, .006), pierre((0, .06, 0), (.36, .10, .22), L, 3, GRIS)]
    return tout(*o)


def statuette(L):
    f = Forme()
    c = "b8a282"
    for v in (oeuf((0, .58, 0), (.075, .085, .078)), oeuf((0, .43, .0), (.105, .10, .085)), oeuf((0, .27, .015), (.145, .12, .13)), meche([(-.05, .20, 0), (-.035, .05, .01)], .075, .035), meche([(.05, .20, 0), (.035, .05, .01)], .075, .035)):
        f.ajoute(v, c, .03, lustre=.4)
    for s in (-1, 1):
        f.ajoute(oeuf((s * .055, .40, .075), (.052, .058, .05)), c, .015, lustre=.4)
    m = f.maille([.012, .022, .05][L], [2000, 600, 160][L])
    m["c"] *= (.55 + .45 * m["ao"])[:, None] * (1 + .15 * nuage(m["v"], 12, 2))[:, None]
    k = m["v"][:, 1] > .57
    m["c"][k] *= (.75 + .25 * np.sign(np.sin(m["v"][k, 1] * 210)))[:, None]
    return tout(poser(m, (0, .12, 0)), pierre((0, .05, 0), (.20, .09, .17), L, 4, GRIS))


def scories(L):
    r = _r(3)
    o = [terre(.75, .55, L, 3, .05, ("151213", "3b3434"))]
    for i in range([34, 16, 6][L]):
        a, q = i * 2.4, .6 * np.sqrt((i + .5) / 34)
        s = r.uniform(.07, .13) * [1, 1.2, 1.7][L]
        o.append(pierre((np.cos(a) * q, .05 + .34 * (1 - (q / .6) ** 1.5), np.sin(a) * q * .75), (s, s * .8, s), min(2, L + 1), i, ("171518", "4b464f")))
        o[-1]["g"][:] = .7
    for i in range([3, 3, 1][L]):
        o.append(poser(tour_([(.02, 0), (.10, .02), (.13, .12)], L, terre_cuite(i)), (-.4 + .38 * i, .18 + .12 * (i % 2), .30 - .1 * i), (50 * (i - 1), 0, 40)))
    return tout(*o)


VILLAGE = {
    "remise": (remise, V(plein=0)), "remise_e1": (remise, V(plein=1)), "remise_e2": (remise, V(plein=2)),
    "paroi_peinte": (paroi_peinte, {}), "tombe_ocre": (tombe, {}), "jarres_eau": (jarres, {}), "tumulus": (tumulus, {}), "menhir": (menhir, {}), "fumoir": (fumoir, {}), "grenier": (grenier, {}),
    "enclos": (enclos, {}), "four_potier": (four_potier, {}), "four_fondeur": (four_fondeur, {}), "trou_eau": (trou_eau, {}), "puits": (puits, {}), "metier_tisser": (metier, {}),
    "chantier": (chantier, {}), "fosse_reserve": (fosse_reserve, {}), "nasse": (nasse, {}),
    # d'un milieu de case à son bord : 0,625 m tout droit, 0,884 m en biais
    **{f"bras_{n}{s}": (bras, V(genre=g, long=l)) for n, g in (("pieux", "pieux"), ("barriere", "barriere"), ("pieux_croises", "pieux_croises"), ("grille_eau", "grille_eau"), ("fosse_defense", "fosse")) for s, l in (("", .625), ("_d", .884))},
    "porte_pieux_cadre": (porte, V(genre="pieux")), "porte_pieux_vantail": (porte, V(genre="pieux", part="vantail")), "porte_barriere_cadre": (porte, V(genre="barriere")), "porte_barriere_vantail": (porte, V(genre="barriere", part="vantail")),
    "sillons": (sillons, {}), "pont_travee": (pont_travee, {}), "pont_pied": (pont_pied, {}), "flute_os": (flute, {}), "statuette": (statuette, {}), "scories_fondeur": (scories, {}),
}


def un(a):
    return un_(a, VILLAGE)


if __name__ == "__main__":
    main(VILLAGE, un)
