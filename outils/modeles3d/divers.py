"""Ce qui manquait à la préhistoire : lin sauvage, source chaude, cascade, hibou, traces d'ours, natte et meubles.
python divers.py dossier [noms]"""
from village import *
from village import _u, _teinte, _r, un_, V
from argile import Forme, boule, oeuf, fuseau
from roches import GRANIT


def lin(L):
    r = _r(4)
    o = []
    for i in range([26, 14, 7][L]):
        a, q = i * 2.4, .16 * np.sqrt((i + .5) / 26)
        b = A(np.cos(a) * q, 0, np.sin(a) * q)
        h = r.uniform(.42, .66)
        d = A(np.cos(a), 0, np.sin(a)) * r.uniform(.05, .14)
        p = arc_(b, _u(d + (0, 1.6, 0)), h, .8, .10, [5, 4, 3][L])
        cote = np.cross(_u(d), (0, 1, 0))
        o.append(dict(lame(p, np.linspace(.006, .003, len(p)) * [1, 1.5, 2.4][L], ("3c5a24", "7d9c48"), cote, np.linspace(0, .5, len(p)))))
        for k in range([9, 4, 0][L]):                           # petites feuilles fines le long de la tige
            t = (k + 1.) / 10
            j = min(len(p) - 2, int(t * (len(p) - 1)))
            c = p[j] + (p[j + 1] - p[j]) * (t * (len(p) - 1) - j)
            e = k * 2.1 + i
            f = c + A(np.cos(e), 1.3, np.sin(e)) * .035
            o.append(lame(np.stack([c, (c + f) / 2 + (0, .004, 0), f]), np.array([.003, .0045, .0008]), ("4f7030", "86a552"), (np.sin(e), 0, -np.cos(e)), t * .5))
        # la fleur bleue, cinq pétales ouverts
        haut = p[-1]
        k = [5, 4, 3][L]
        for j in range(k):
            e = j / k * 6.283 + i
            u = A(np.cos(e), .45, np.sin(e))
            g = [.030, .033, .042][L]
            o.append(lame(np.stack([haut, haut + u * g * .6, haut + u * g + (0, .004, 0)]), np.array([.004, g * .42, g * .20]), ("dfe8f6", "7fa0dc", "4f74c4"), (np.sin(e), 0, -np.cos(e)), .5, .1, .35))
        if L < 2:
            for j in range(3):
                e = j * 2.09 + i
                u = A(np.cos(e), 1.1, np.sin(e))
                o.append(lame(np.stack([haut, haut + u * .005, haut + u * .009]), np.array([.003, .004, .001]), ("d8b44a", "f0d878"), (np.sin(e), 0, -np.cos(e)), .5, .1, .35))
    return {"aiguilles": tout(*o)}


def source_chaude(L):
    """Des vasques de tuf en gradins, crème et ocre, autour d'une eau turquoise ; la vapeur vient du jeu."""
    o = []
    niveaux = [(1.75, .02, .10), (1.42, .12, .12), (1.10, .24, .13)]
    for k, (R, y, h) in enumerate(niveaux):
        def f(u, v, R=R, y=y, h=h, k=k):
            a = -u * 2 * np.pi
            e = 1 + .07 * np.sin(a * 3 + k) + .045 * np.sin(a * 7 + 2 * k) + .02 * np.sin(a * 17 + k)
            r = np.interp(v, [0, .30, .52, .66, .80, 1], [1.10, 1.03, 1.0, .965, .93, .60]) * R * e
            z = y + np.interp(v, [0, .30, .52, .66, .80, 1], [-.12, h * .55, h, h * 1.02, h * .74, h * .70])
            z = z + .012 * np.sin(a * 23 + np.sin(a * 5) * 3) * np.clip(1 - v * 1.5, 0, 1)
            return np.stack([np.cos(a) * r, z, np.sin(a) * r * .82], 1)
        c = lambda p, u, v, k=k: melange(("a5692f", "d3a160", "efdcb0", "fbf3dc"), np.clip(np.interp(v, [0, .4, .6, .75, 1], [.18, .45, .98, .9, .45]) + .25 * nuage(p, 5, k) + .10 * np.sin(p[:, 1] * 130 + 3 * nuage(p, 2, 1)), 0, 1))
        o.append(nappe(f, [64, 32, 14][L], [16, 9, 5][L], c, .02, True, .5))
        if k < 2:                                               # un filet d'eau dans chaque gradin
            o.append(disque(R * .94, y + h * .84, "6fb7b4", L, 1., R * .94 * .82, "7cc6bf"))
    o.append(disque(1.03, .335, "9fdccb", L, 1., .84, "1d8a96"))
    r = _r(5)
    for i in range([11, 7, 3][L]):
        a = i * 2.4
        s = r.uniform(.10, .24)
        o.append(pierre((np.cos(a) * r.uniform(1.75, 2.0), s * .2, np.sin(a) * 1.5), (s * 1.3, s * .8, s), min(L + 1, 2) if s < .16 else L, i, ("8d8377", "cfc3ac")))
    return tout(*o)


def hibou(L):
    """Un grand-duc posé, qui vous regarde."""
    F = Forme()
    br, cl, no = "6b4a2e", "c9a273", "241a14"
    F.ajoute(oeuf((0, .215, 0), (.092, .15, .085), (8, 0, 0)), br, .03)
    F.ajoute(oeuf((0, .20, .035), (.070, .125, .062), (8, 0, 0)), cl, .03)
    F.ajoute(oeuf((0, .395, .012), (.078, .068, .068)), br, .025)
    for s in (-1, 1):
        F.ajoute(oeuf((s * .032, .40, .058), (.038, .040, .020)), cl, .012)             # disques de la face
        F.ajoute(fuseau((s * .040, .445, .02), (s * .072, .515, .0), .019, .004), br, .012)  # aigrettes
        F.ajoute(oeuf((s * .080, .215, -.012), (.032, .125, .068), (10, 0, s * 6)), "55391f", .012)  # ailes
        F.ajoute(oeuf((s * .035, .055, .030), (.022, .045, .024)), cl, .012)
        for k in (-1, 0, 1):
            F.ajoute(fuseau((s * .035 + k * .013, .018, .045), (s * .035 + k * .018, .010, .085), .009, .004), no, .004)
    F.ajoute(fuseau((0, .10, -.055), (0, .015, -.135), .045, .028), "55391f", .02)
    F.ajoute(fuseau((0, .392, .078), (0, .362, .092), .012, .003), no, .003)
    m = F.maille([.0062, .010, .018][L], [5200, 1700, 420][L])
    p = m["v"]
    # le plumage : barres sombres sur le dos, flammèches sur le ventre
    bar = np.sin(p[:, 1] * 210 + 3 * np.sin(p[:, 0] * 70)) * .5 + .5
    flam = np.clip(np.sin(p[:, 0] * 260 + 2 * np.sin(p[:, 1] * 50)) * np.sin(p[:, 1] * 120), 0, 1)
    corps_ = (p[:, 1] < .34)
    avant = (p[:, 2] > .035) & corps_
    m["c"] *= np.where(avant, 1 - .55 * flam, 1 - .42 * bar * (p[:, 1] > .07))[:, None]
    m["g"] = np.full(len(p), .12)
    o = [m]
    for s in (-1, 1):
        for t, c, g, z in ((.0205, "f08a1c", .95, .062), (.0115, "0a0706", 1., .073)):
            e = pierre((s * .032, .402, z + .006), (t, t, t * .62), 0 if L == 0 else 2, 1, (c, c), tri=200 if L == 0 else 40)
            e["c"][:] = rgb(c)
            e["g"][:] = g
            o.append(e)
    return tout(*o)


def natte(L):
    def f(u, v):
        x, z = (u - .5) * 2.0, (.5 - v) * 1.15
        y = .022 + .006 * np.sin(u * 60 * np.pi) * np.sin(v * 34 * np.pi) + .010 * nuage(np.stack([x, 0 * x, z], 1), 1.6, 3)
        return np.stack([x, y, z], 1)
    def c(p, u, v):
        t = np.clip(.5 + .3 * np.sign(np.sin(u * 60 * np.pi) * np.sin(v * 34 * np.pi)) + .3 * bruit(p, 14, 2), 0, 1)
        k = melange(("9a7440", "c9a565", "e2c78d"), t)
        for a, b, q in ((.06, .025, "8c3b2a"), (.94, .025, "8c3b2a"), (.13, .010, "4a2c1e"), (.87, .010, "4a2c1e")):
            k = np.where((np.abs(v - a) < b)[:, None], rgb(q) * (.7 + .5 * t[:, None]), k)
        d = (np.abs(v - .5) < .14) & (np.abs(((u * 9) % 1) - .5) * .28 + np.abs(v - .5) < .11)     # losanges
        return np.where(d[:, None], rgb("8c3b2a") * (.7 + .5 * t[:, None]), k)
    o = [nappe(f, [90, 40, 14][L], [52, 24, 8][L], c, .02, False, .15)]
    r = _r(8)
    for i in range([44, 0, 0][L]):                               # les franges
        for s in (-1, 1):
            z = (i + .5) / 44 * 1.13 - .565
            o.append(corde([(s * 1.0, .02, z), (s * 1.04, .018, z + r.uniform(-.01, .01)), (s * (1.08 + r.uniform(0, .03)), .006, z + r.uniform(-.02, .02))], .0045, 1, "b8955a"))
    return tout(*o)


def siege(L):
    """Un billot écorcé, une fourrure jetée dessus qui retombe en pointes."""
    def f(u, v):
        a = -u * 2 * np.pi
        bord = .30 + .035 * np.sin(a * 5 + 1) + .02 * np.sin(a * 11)
        r = v * bord
        k = np.clip((r - .185) / .11, 0, 1.2)
        q = np.minimum(r, .185) + .032 * np.sin(np.clip(k * 2.2, 0, np.pi / 2)) + .006 * k
        return np.stack([np.cos(a) * q, .435 + .010 * (1 - v) - .105 * k ** 1.4, np.sin(a) * q], 1)
    o = [rondin((0, 0, 0), (0, .42, 0), .21, .195, L, 3, ("4b3728", "80623f"), noeuds=.05, cotes=[22, 14, 7][L])]
    o.append(nappe(f, [44, 22, 9][L], [12, 7, 3][L], pelage(3), .014, True))
    return tout(*o)


def table(L):
    o = []
    for s in (-1, 1):
        o.append(rondin((s * .52, 0, -.16), (s * .50, .36, -.15), .062, .056, L, 3 + s, BOIS))
        o.append(rondin((s * .52, 0, .16), (s * .50, .36, .15), .062, .056, L, 6 + s, BOIS))
    for i, z in enumerate((-.17, .0, .17)):
        o.append(poutre((-.78 + .02 * i, .40, z), (.78 - .015 * i, .40, z), .165, .075, L, i + 1, (0, 0, 1)))
    o.append(poser(tour_([(.02, 0), (.10, .02), (.125, .08), (.115, .10)], L, terre_cuite(4), lustre=.35), (.38, .44, .04)))
    o.append(poser(tour_([(.02, 0), (.07, .012), (.085, .05)], L, lambda p, u, v: melange(("5a3b22", "9a6d3f"), .5 + .5 * bruit(p, 9, 2))), (-.12, .44, .08)))
    if L < 2:
        for i in range(5):
            o.append(pierre((-.12 + .03 * np.cos(i * 2.4), .465, .08 + .03 * np.sin(i * 2.4)), (.018, .016, .018), 2, i, ("5c1f22", "a83a35")))
        o.append(os_((-.52, .45, .10), (-.34, .45, -.02), .014, L, 2))
    return tout(*o)


def ratelier(L):
    o = []
    for s in (-1, 1):
        o.append(rondin((s * 1.02, 0, 0), (s * 1.0, 1.95, 0), .060, .050, L, 4 + s, BOIS, .01))
        o.append(rondin((s * 1.0, 1.86, 0), (s * 1.12, 2.10, .03), .032, .022, L, 8, BOIS))
        o.append(rondin((s * 1.30, 0, -.42), (s * 1.01, 1.3, -.02), .036, .034, L, 9 + s, BOIS))
    for y in (.82, 1.80):
        o.append(rondin((-1.18, y, .05), (1.18, y, .05), .040, .036, L, int(y * 9), BOIS, .01))
        for s in (-1, 1):
            o.append(ligature((s * 1.01, y, .03), (0, 1, 0), .075, L, 5, .012))
        for i in range([5, 5, 0][L]):                           # les chevilles où pendent les outils
            x = -.8 + i * .4
            o.append(rondin((x, y - .01, .08), (x, y + .05, .20), .014, .011, L, i + 3, BOIS))
    return tout(*o)


def panier_provisions(L):
    return poser(panier(L, .30, .40, 3, ("6a3a20", "b0703a")), e=1.25)


def jarre_provisions(L):
    o = [poser(pot(L, 1.25, 6, ((.33, .02, "5a2c1c"), (.38, .008, "e2b48c"))))]
    if L < 2:
        for s in (-1, 1):
            o.append(corde([(s * .20, .68, 0), (s * .31, .66, 0), (s * .33, .56, 0), (s * .29, .47, 0)], .022, L, POT[1]))
    return tout(*o)


def lampe(L):
    """Une pierre creusée, un peu de graisse, une mèche de mousse ; la flamme vient du jeu."""
    o = [tour_([(.03, 0), (.12, .015), (.155, .06), (.145, .085), (.11, .06), (.02, .045)], L, lambda p, u, v: melange(("4c4844", "8f897e"), np.clip(.5 + .6 * nuage(p, 9, 2), 0, 1)), bosses=.006)]
    o.append(disque(.105, .062, "b58f55", L, .9, None, "caa768"))
    o.append(rondin((.03, .06, 0), (.10, .10, .01), .010, .006, L, 2, ("1a1412", "3c2f24")))
    return tout(*o)


def piste(L, graine=0):
    """Trois pas d'ours dans la terre : la paume large, cinq doigts et leurs griffes."""
    r = _r(graine)
    o = []
    for k, (x, z) in enumerate(((-.62, -.16), (.0, .22), (.64, -.10))):
        lac = np.radians(90 + r.uniform(-16, 16))
        R = lambda px, pz: (x + np.cos(lac) * px + np.sin(lac) * pz, z - np.sin(lac) * px + np.cos(lac) * pz)
        o.append(poser(terre(.30, .27, max(L, 1), graine + k, .014, ("5b4530", "7d6243")), (x, .004, z)))
        def creux(cx, cz, a, b):
            q = R(cx, cz)
            m = disque(1., 0, "2a1d14", min(L + 1, 2), .35, None, "1a120c")
            m["v"] = m["v"] * (a, 1, b)
            return poser(m, (q[0], .024, q[1]), (0, np.degrees(lac), 0))
        o.append(creux(0, -.03, .105, .070))
        if L < 2:
            o.append(creux(0, -.085, .070, .045))
            for i in range(5):
                e = (i - 2) * .046
                o.append(creux(e, .070 - abs(i - 2) * .012, .019, .026))
                o.append(creux(e * 1.12, .118 - abs(i - 2) * .013, .005, .014))
    return tout(*o)


def abords(L):
    """Devant la tanière : la terre grattée, des os, des touffes de poil, un tronc griffé."""
    o = [terre(2.3, 1.35, L, 5, .03, ("4a3525", "7c5f42"), pierres_=16)]
    r = _r(9)
    for i in range([9, 6, 2][L]):
        a = i * 2.4
        x, z = np.cos(a) * r.uniform(.6, 1.8), np.sin(a) * r.uniform(.3, 1.0)
        d = r.uniform(0, 3.1)
        l = r.uniform(.12, .24)
        o.append(os_((x - np.cos(d) * l, .045, z - np.sin(d) * l), (x + np.cos(d) * l, .05, z + np.sin(d) * l), .020, L, i))
    o.append(crane((1.15, .07, .45), .9, (0, 40, 8), L, "cerf" if L == 0 else None))
    for i in range([5, 2, 0][L]):
        a = i * 1.9 + .6
        c = A(np.cos(a) * 1.3, .03, np.sin(a) * .8)
        for k in range(7):
            e = k * .9
            f = c + A(np.cos(e) * .06, .05, np.sin(e) * .06)
            o.append(lame(np.stack([c, (c + f) / 2 + (0, .012, 0), f]), np.array([.006, .005, .001]), ("2e1d13", "6d4a30"), (np.sin(e), 0, -np.cos(e)), 0))
    return tout(*o)


def cascade(L):
    """Une falaise et sa chute : la nappe d'eau (matière « chute ») coule dans le jeu, l'écume tourne au pied."""
    from roches import pan, finir
    from argile import Forme
    F = Forme()
    for c, t, g in (((-1.25, 2.1, -.55), (.95, 2.5, .85), 3), ((1.30, 1.85, -.55), (.95, 2.25, .85), 4), ((0, 2.35, -1.15), (1.5, 2.6, .55), 5),
                    ((-2.05, 1.0, -.35), (.75, 1.35, .75), 6), ((2.10, .85, -.35), (.75, 1.2, .75), 7), ((-.95, .30, .35), (.50, .42, .42), 8), ((1.0, .28, .38), (.46, .38, .42), 9), ((.25, 1.35, -.62), (.38, .34, .30), 11)):
        F.ajoute(pan(c, t, g), "808080", .05)
    m = finir(F, L, GRANIT, 6, 1.1, .55, pas=[.07, .09, .12][L], tri=[7000, 1500, 420][L])
    def f(u, v):
        x = (u - .5) * np.interp(v, [0, .5, 1], [.95, 1.05, 1.35])
        y = np.interp(v, [0, .06, .14, 1], [4.62, 4.60, 4.35, .05])
        z = np.interp(v, [0, .06, .14, .55, 1], [-1.0, -.62, -.42, -.26, -.10]) + .05 * np.sin(u * 19) * (1 - v)
        return np.stack([x, y, z], 1)
    e = nappe(f, [16, 10, 4][L], [26, 14, 6][L], lambda p, u, v: melange(("5d97a8", "a9d3d8", "f2fbfa"), np.clip(.25 + .75 * v + .2 * np.sin(u * 40), 0, 1)), 0, False, .9)
    e["s"] = np.zeros(len(e["v"]))
    b = disque(1.75, .06, "4f8d97", L, 1., 1.05, "e8f6f4")
    b["v"][:, 2] += .75
    o = [b]
    r = _r(12)
    for i in range([15, 9, 4][L]):
        a = np.pi * (-.08 + 1.16 * i / 14)
        s = r.uniform(.14, .32)
        o.append(pierre((np.cos(a) * 1.8, s * .25, .72 + np.sin(a) * 1.08), (s * 1.2, s * .8, s), max(1, L), i, ("5d5a55", "9b968b"), mousse="5d7a35"))
    return {"argile": tout(m, *o), "chute": e}


def _voile(L, h=2.3, l=1.5, z=.35, toile=False):
    """Un mât et sa vergue ; toile : la peau cousue que le vent gonfle, à part, pour que le jeu la remonte à la vergue."""
    f = lambda u, v: np.stack([(u - .5) * l * (1 - .10 * v), .55 + v * (h - .75), z + .10 + .34 * np.sin(np.pi * v) * np.clip(np.sin(np.pi * u), 0, 1) ** .7], 1)
    c = lambda p, u, v: melange(("8a6a48", "c9a87a", "e2cba0"), np.clip(.55 + .3 * nuage(p, 3, 4) - .35 * (np.abs((u * 3) % 1 - .5) > .47) - .3 * (np.abs(v - .5) < .012), 0, 1))
    if toile:
        o = [rondin((-l * .5, .55, z + .07), (l * .5, .55, z + .07), .020, .020, L, 6, noeuds=0), nappe(f, [18, 10, 4][L], [14, 8, 4][L], c, .008, False, .15)]
        o += [corde(pendre((s * l * .5, .55, z + .07), (s * .45, .12, -.85), .10), .007, L) for s in (-1, 1)]
        return poser(tout(*o), (0, .20 - h, -z - .07))
    o = [rondin((0, 0, z), (0, h + .12, z), .038, .026, L, 4, noeuds=.05), rondin((-l * .52, h - .20, z + .07), (l * .52, h - .20, z + .07), .022, .020, L, 5, noeuds=0),
         ligature((0, h - .20, z + .02), (0, 1, 0), .045, L, 4, .011)]
    for s in (-1, 1):
        o.append(corde([(0, h + .02, z), (s * .62, .12, z - .55)], .007, L))
    return o


def radeau(L, voile=False):
    """Des troncs liés côte à côte ; l'origine est à la ligne d'eau, vers z l'avant."""
    r = _r(8)
    o = []
    for i in range(7):
        x = (i - 3) * .235
        a, b = -1.25 - r.uniform(0, .14), 1.30 + r.uniform(0, .16) - .05 * abs(i - 3)
        o.append(rondin((x, .0, a), (x + r.uniform(-.01, .01), .01, b), .118 + r.uniform(-.008, .008), .108, L, i + 1, ("4f3c2b", "876846"), noeuds=.07))
    for z in (-.92, .02, .95):
        o.append(rondin((-.86, .125, z), (.86, .125, z), .040, .036, L, int(z * 9) + 12, noeuds=.05))
        if L < 2:
            for i in range(7):
                x = (i - 3) * .235
                o.append(corde([(x - .07, .09, z - .055), (x - .03, .170, z - .02), (x + .03, .170, z + .02), (x + .07, .09, z + .055)], .010, L))
                o.append(corde([(x - .07, .09, z + .055), (x - .03, .172, z + .02), (x + .03, .172, z - .02), (x + .07, .09, z - .055)], .010, L))
    if L < 2:                                 # une brassée de roseaux pour s'agenouiller
        o.append(poser(natte_roseau(L), (0, .165, -.12)))
    if voile:
        o += [poser(m, (0, .10, 0)) for m in _voile(L)]
    return tout(*o)


def natte_roseau(L):
    o = []
    n = [24, 12, 6][L]
    r = _r(3)
    for i in range(n):
        x = (i / (n - 1) - .5) * .74
        o.append(rondin((x, 0, -.38 + r.uniform(-.04, .04)), (x, .004, .38 + r.uniform(-.04, .04)), .37 / n, .34 / n, max(L, 1), i, ("8a7440", "d6bf80"), noeuds=0))
    for z in (-.24, .24):
        o.append(rondin((-.39, .018, z), (.39, .018, z), .010, .010, max(L, 1), 3, ("6e4f32", "8d6b43"), noeuds=0))
    return tout(*o)


def pirogue(L, voile=False):
    """Un tronc creusé à l'herminette : la coque, ses bords épais, le fond où l'on s'agenouille."""
    l = 2.15
    def bord(w):                              # demi-largeur et hauteurs le long de la coque
        k = np.clip(1 - np.abs(w) ** 2.6, 0, 1)
        return .39 * k ** .62 + .012, .26 + .20 * np.abs(w) ** 3, -.20 + .30 * np.abs(w) ** 4
    def dehors(u, v):
        w = v * 2 - 1
        b, h, f = bord(w)
        a = (u - .5) * np.pi
        return np.stack([-np.sin(a) * b * (1 + .10 * np.cos(a)), f + (h - f) * (1 - np.clip(np.cos(a), 0, 1) ** .8), w * l * (1 + .03 * (1 - np.cos(a)))], 1)
    def dedans(u, v):
        w = (v * 2 - 1) * .93
        b, h, f = bord(w)
        a = (u - .5) * np.pi
        q = np.clip(b - .045, .004, 9)
        return np.stack([np.sin(a) * q, f + .07 + (h - f - .07) * (1 - np.clip(np.cos(a), 0, 1) ** .55), w * l], 1)
    t = lambda g: (lambda p, u, v: melange(("4a3322", "7b5836", "a67e50"), np.clip(.5 + .35 * nuage(p * (3, 3, .5), 5, g) + .22 * np.sin(p[:, 2] * 34 + 4 * nuage(p, 3, g)) * (np.sin(p[:, 0] * 40) > -.2), 0, 1)))
    o = [nappe(dehors, [22, 12, 6][L], [34, 16, 8][L], t(1), .01, False, .3), nappe(dedans, [18, 10, 5][L], [30, 14, 7][L], t(2), .01, False, .2)]
    w = np.linspace(-1, 1, [34, 18, 10][L])
    b, h, f = bord(w)
    for s in (-1, 1):
        o.append(tige(np.stack([s * (b - .02), h + .004, w * l * 1.015], 1), .030, .030, "9a7348", [8, 5, 3][L], None, .3))
    for z in (-.95, .85):
        k = bord(np.array([z / l]))
        o.append(poutre((-k[0][0] + .02, k[1][0] - .05, z), (k[0][0] - .02, k[1][0] - .05, z), .16, .030, L, int(z * 10) + 20, (0, 0, 1)))
    if voile:
        o += [poser(m, (0, -.05, .45)) for m in _voile(L, 2.3, 1.3)]
    return poser(tout(*o), (0, .17, 0))       # le fond reste au-dessus de l'eau


def torche(L):
    """Une torche tenue en main (l'origine dans le poing) : la flamme vient du jeu, au bout."""
    o = [rondin((0, -.20, 0), (0, .42, 0), .016, .021, L, 3, noeuds=.05)]
    o.append(tour_([(.018, .33), (.036, .37), (.042, .43), (.034, .50), (.012, .53)], L, lambda p, u, v: melange(("171210", "3a2a1e", "6e4a2c"), np.clip(.5 + .5 * np.sin(p[:, 1] * 260 + u * 6.28) + .2 * nuage(p, 30, 1), 0, 1)), [14, 9, 5][L], .2))
    o.append(ligature((0, .345, 0), (0, 1, 0), .026, L, 4, .007))
    return tout(*o)


def disque_ciel(L):
    """Le disque de bronze verdi, sa lune, son soleil et ses étoiles d'or, dressé sur un chevalet de bois."""
    R = .30
    def f(u, v):
        a, q = u * 2 * np.pi, (1 - v) * R
        return np.stack([np.cos(a) * q, np.sin(a) * q, .012 * (1 - (q / R) ** 2)], 1)
    vert = lambda p, u, v: melange(("1f4a4c", "2f6e6a", "55958a"), np.clip(.5 + .5 * nuage(p, 6, 2) + .2 * bruit(p, 30, 3), 0, 1))
    o = [nappe(f, [56, 28, 14][L], [8, 4, 2][L], vert, .018, True, .55)]
    def or_(pts):
        c = np.mean(pts, 0)
        v = np.array([[x, y, .024] for x, y in [c] + list(pts)])
        k = len(pts)
        return nu(v, np.tile([0, 0, 1.], (k + 1, 1)), [[0, 1 + i, 1 + (i + 1) % k] for i in range(k)], rgb("e8b94a"), .9)
    rond = lambda x, y, r, k=16: [(x + np.cos(a) * r, y + np.sin(a) * r) for a in np.arange(k) / k * 2 * np.pi]
    o.append(or_(rond(-.10, .03, .075, 24)))
    t = np.linspace(-1.9, 1.9, 14)
    P, Q = np.stack([.10 + .09 * np.cos(t), .02 + .09 * np.sin(t)], 1), np.stack([.075 + .062 * np.cos(t) * .55, .02 + .085 * np.sin(t)], 1)
    v = np.array([[x, y, .024] for x, y in np.r_[P, Q]])
    o.append(nu(v, np.tile([0, 0, 1.], (28, 1)), [g for i in range(13) for g in ([i, i + 1, i + 14], [i + 1, i + 15, i + 14])], rgb("e8b94a"), .9))
    r = _r(6)
    for i in range([22, 12, 5][L]):
        a, q = i * 2.4, .27 * np.sqrt((i + 1.5) / 24)
        x, y = np.cos(a) * q, np.sin(a) * q
        if np.hypot(x + .10, y - .03) > .10 and np.hypot(x - .12, y - .02) > .115:
            o.append(or_(rond(x, y, .012, 8)))
    d = poser(tout(*o), (0, .58, .02), (-12, 0, 0))
    b = [d]
    for s in (-1, 1):
        b.append(rondin((s * .27, 0, .12), (s * .10, .98, -.10), .024, .018, L, 3 + s, BOIS))
    b.append(rondin((0, 0, -.34), (0, .95, -.10), .022, .018, L, 7, BOIS))
    b.append(poutre((-.30, .27, .10), (.30, .27, .10), .05, .07, L, 5, (0, 1, 0)))
    b.append(ligature((0, .94, -.10), (0, 1, 0), .11, L, 4, .009))
    return tout(*b)


def plan_geometre(L):
    """Une feuille de papyrus déroulée sur une planche, ses tracés, son équerre et ses poids."""
    def f(u, v):
        x, z = (u - .5) * .86, (.5 - v) * .52
        b = np.clip((np.abs(u - .5) - .43) / .07, 0, 1)
        return np.stack([x * (1 - .05 * b), .305 + .035 * np.sin(b * 2.4) + .003 * np.sin(x * 14), z], 1)
    def c(p, u, v):
        k = melange(("c9a868", "e3c98e", "f0deae"), np.clip(.5 + .4 * nuage(p, 5, 2) + .15 * np.sin(v * 160), 0, 1))
        x, z = p[:, 0], p[:, 2]
        t = np.zeros(len(p), bool)
        for a, b, w, h in ((-.18, 0, .30, .30), (.14, .06, .26, .18), (.14, -.10, .26, .10)):
            m = np.maximum(np.abs(x - a) - w / 2, np.abs(z - b) - h / 2)
            t |= np.abs(m) < .006
        t |= np.abs((x + .18) * .30 - z * .30) < .0016
        t &= np.abs(x) < .34
        return np.where(t[:, None], rgb("6b2f22"), k)
    o = [nappe(f, [110, 50, 12][L], [68, 32, 6][L], c, .006, False, .15)]
    o.append(pave((0, .27, 0), (1.0, .05, .62), (0, 0, 0), L, 3, ("5a3d28", "98714a"), .012))
    for x in (-.42, .42):
        for z in (-.24, .24):
            o.append(rondin((x, 0, z), (x * .98, .25, z * .98), .032, .028, L, int(x * 9 + z * 30) + 40, BOIS))
    o.append(poutre((.10, .325, .20), (.36, .325, .20), .03, .014, L, 1, (0, 0, 1), teintes=("6b4527", "b08050")))
    o.append(poutre((.36, .325, .215), (.36, .325, -.02), .03, .014, L, 2, (1, 0, 0), teintes=("6b4527", "b08050")))
    for x, z in ((-.30, .19), (.02, -.21)):
        o.append(pierre((x, .335, z), (.032, .025, .032), min(2, L + 1), 4))
    return tout(*o)


DIVERS = {
          "disque_pose": (disque_ciel, {}), "plan_pose": (plan_geometre, {}),
    "radeau": (radeau, {}), "radeau_voile": (radeau, V(voile=True)), "pirogue": (pirogue, {}), "pirogue_voile": (pirogue, V(voile=True)), "toile_radeau": (_voile, V(toile=True)), "toile_pirogue": (_voile, V(l=1.3, toile=True)), "tenu_torche": (torche, {}), "lin_sauvage": (lin, {}), "source_chaude": (source_chaude, {}), "hibou": (hibou, {}), "natte": (natte, {}), "siege_rondin": (siege, {}), "table_basse": (table, {}),
          "ratelier_outils": (ratelier, {}), "panier_provisions": (panier_provisions, {}), "jarre_provisions": (jarre_provisions, {}), "lampe_posee": (lampe, {}),
          **{f"piste_ours_{i}": (piste, V(graine=i)) for i in range(4)}, "abords_taniere": (abords, {}), "cascade": (cascade, {})}


def un(a):
    return un_(a, DIVERS)


if __name__ == "__main__":
    main(DIVERS, un)
