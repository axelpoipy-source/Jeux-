"""Les mines en 3D (data/gisements.json) : morceaux de minerai remontés au jour, minerai au fond des fosses, bouches de
galerie dans la montagne, cadres de bois, déblais. python mines.py dossier [noms]"""
from roches import *
from roches import _r, _v, _sol, un_

ROND, ECORCE = ("5b4028", "9a734a"), ("3f2d1e", "7a5a3c")

# minerai : (roche mère, veines [couleur, fréquence, largeur, lustre], les deux teintes d'un morceau, son lustre)
SORTES = {
    "malachite": (("4c4f55", "858a8a"), [("3f8a74", .55, .18, .5), ("9a5f42", 1.1, .09, .8)], ("1f6350", "62b394"), .55),
    "hematite": (("5a4238", "93705a"), [("7c3a28", .5, .26, .3), ("3a2a2c", 1.0, .10, .8)], ("3b2625", "8f4630"), .6),
    "galene": (("7a6a4e", "b39d74"), [("4a4a55", 1.1, .09, .9), ("e4e6ea", .7, .08, 1.)], ("3f4049", "a9aeb9"), 1.),
    "or": (("6f6b66", "a39d94"), [("f2efe6", .5, .16, .6), ("e8b02e", 1.7, .03, 1.)], ("cfc9bc", "f4f0e6"), .6),
    "houille": (("5c5a57", "938f88"), [("141316", .45, .2, .9)], ("0f0e11", "3a383e"), .9),
}


def eclat(L, graine, sorte):
    """Un morceau gros comme le poing et ses miettes, à demi pris dans la terre."""
    r = _r(graine * 13)
    roche, veine, (bas, haut), lustre = SORTES[sorte]
    o = []
    for i, (s, d) in enumerate([(.115, .0), (.07, .17), (.055, .20), (.04, .26)][:[4, 3, 2][L]]):
        a = r.uniform(0, 6.28)
        s *= r.uniform(.88, 1.15)
        m = pierre((np.cos(a) * d, s * .55, np.sin(a) * d), (s * r.uniform(1., 1.35), s * .85, s), min(2, L), graine * 7 + i, (bas, haut) if i % 3 < 2 or sorte != "or" else roche)
        m["g"][:] = lustre
        p = m["v"]
        k = np.clip((.10 - np.abs(nuage(p * 6, 1.2, graine + i, 2))) / .05, 0, 1)
        if sorte == "or":                        # du quartz blanc, des paillettes
            m["c"] += (rgb("e8b02e") - m["c"]) * k[:, None]
            m["g"] = np.maximum(m["g"], k)
        else:                                    # un peu de la roche d'où il vient
            m["c"] += (rgb(roche[1]) - m["c"]) * (k * .55)[:, None]
        o.append(m)
    return tout(*o)


def affleure(L, graine, sorte):
    """Le minerai mis au jour au fond de la fosse : une tête de filon que le pic a cassée."""
    if sorte == "silex":
        m = bloc_(L, graine, (.95, .42, .7), CRAIE, "", mousse=None, strates=.3, tri=1800)
        r = _r(graine)
        v = np.flatnonzero((m["n"][:, 1] > -.1) & (m["v"][:, 1] > .12))
        o = [m]
        for i in range([13, 8, 3][L]):
            p, s = m["v"][v[r.integers(len(v))]], r.uniform(.06, .12)
            o.append(pierre(p, (s * 1.4, s * .8, s), min(2, L + 1), i, ("26221f", "5d564f")))
        return tout(*o)
    if sorte == "ocre":
        return bloc_(L, graine, (1.0, .36, .75), ("7a2a1c", "c4582f"), "", mousse=None, strates=.22, veine=[("d08a3a", 1.1, .05, .15)], tri=1800)
    roche, veine, (bas, haut), lustre = SORTES[sorte]
    veine = [(c, f, l * 1.4, g) for c, f, l, g in veine] if sorte != "or" else [("f2efe6", .8, .16, .6), ("e8b02e", 1.9, .045, 1.)]
    o = [bloc_(L, graine, (.95, .5, .7), roche, "", mousse=None, veine=veine, tri=1800, **({"strates": .28} if sorte == "houille" else {}))]
    r = _r(graine)
    for i in range([8, 5, 2][L]):
        a, s = r.uniform(0, 6.28), r.uniform(.05, .11)
        q = pierre((np.cos(a) * 1.15, s * .5, np.sin(a) * .95), (s * 1.2, s * .9, s), min(2, L + 1), 60 + i, (bas, haut))
        q["g"][:] = lustre
        o.append(q)
    return tout(*o)


def cadre_bois(L, l, h, z, graine=1, r=.10, penche=.10):
    """Un cadre de mineur : deux montants un peu rentrés, un chapeau entaillé, ses coins."""
    o = []
    for s in (-1, 1):
        o.append(rondin((s * (l + penche), -.05, z), (s * l, h, z), r, r * .9, L, graine + s, ROND))
    o.append(rondin((-l - .22, h + r * .8, z), (l + .22, h + r * .8, z), r * 1.1, r, L, graine + 5, ROND))
    if L < 2:
        for s in (-1, 1):
            o.append(ligature((s * l, h - .07, z), (0, 1, 0), r, L, 4))
            o.append(rondin((s * (l - .02), h - .48, z + .05), (s * (l - .46), h + .02, z + .05), r * .55, r * .5, L, graine + 9 + s, ROND))
    return o


def deblais_(L, graine, sorte=None, x=.8, h=.42, n=26):
    """Un tas de roche cassée."""
    r = _r(graine * 3)
    t = (SORTES[sorte][0] if sorte else GRANIT)
    o = [pierre((0, 0, 0), (x * .95, h, x * .8), L, graine, ("4d3a29", "82684c"), (0, graine * 40, 0))]
    for i in range(int(n * 1.5 * [1, .5, .22][L])):
        a, d = r.uniform(0, 6.28), r.uniform(0, 1) ** .7 * x
        s = r.uniform(.06, .15) * [1, 1.15, 1.5][L]
        y = h * .92 * np.sqrt(max(0, 1 - (d / x) ** 2)) + s * .25
        o.append(pierre((np.cos(a) * d, y, np.sin(a) * d * .8), (s * 1.2, s * .85, s), min(2, L + 1), graine * 50 + i, t if i % 4 else ("6d5a44", "a08a68")))
    return tout(*o)


def boisage(L, graine=1):
    """Des bois coupés, prêts pour étayer."""
    o = []
    for i, (x, y) in enumerate([(-.24, .1), (0, .1), (.24, .1), (-.12, .30), (.12, .30)]):
        o.append(rondin((x, y, -.85 + .07 * (i % 3)), (x * 1.02, y, .85 - .05 * (i % 2)), .105, .09, L, graine + i, ECORCE))
    return tout(*o)


def galerie(L, sorte, stade=0, graine=1):
    """La montagne où dort le minerai. stade 0 : un pan de roche veiné ; 1 : le pic l'a entamé ; 2 : la galerie, étayée, où l'on entre."""
    roche, veine, morceau, lustre = SORTES[sorte]
    F = Forme()
    c = roche[0]
    for i, (x, y, z, a, b, d) in enumerate([(-1.75, .85, -.05, 1.05, 1.35, 1.05), (1.75, .80, -.10, 1.05, 1.3, 1.1), (0, 2.75, -.25, 1.95, .95, 1.15), (0, 1.3, -1.0, 2.1, 2.1, 1.05),
                                            (-1.15, 2.2, -.45, 1.05, 1.0, 1.0), (1.2, 2.15, -.4, 1.05, 1.0, 1.0), (.3, 3.45, -.75, 1.15, .7, .9), (0, 1.1, -.35, 1.2, 1.35, 1.0)]):
        F.ajoute(pan((x, y, z), (a, b, d), graine * 20 + i), c, .07)
    if stade == 1:
        F.creuse(meche([(0, .55, 1.4), (0, .7, .25)], .62, .42), c, .08)
        F.creuse(meche([(0, 1.25, 1.4), (.05, 1.2, .35)], .55, .36), c, .08)
    elif stade == 2:
        F.creuse(caisse((0, .95, .9), (.80, 1.12, 1.5), 0, .18), "000000", .03)
    m = finir(F, L, roche, graine, veine=[(a, f, l * .55, g) for a, f, l, g in veine], pas=.065, tri=5200, **({"strates": .62} if sorte == "houille" else {}))
    o = [m]
    r = _r(graine)
    if stade == 2:
        k = np.clip((m["v"][:, 2] - .1) / .9, 0, 1) * (np.abs(m["v"][:, 0]) < .95) * (m["v"][:, 1] < 2.2)
        m["c"] = np.maximum(m["c"], rgb(c) * (.35 * k)[:, None] * (m["c"].sum(1) < .03)[:, None])
        o += cadre_bois(L, .80, 1.92, .98, 3) + cadre_bois(L, .72, 1.86, .15, 8, .09)
        for i in range([6, 4, 2][L]):                         # le garnissage : des rondins serrés au-dessus du passage
            x = (i + .5) / [6, 4, 2][L] * 1.7 - .85
            o.append(rondin((x, 2.16, 1.16), (x * .95, 2.12, .0), .065 * [1, 1.3, 2.][L], None, L, 30 + i, ROND))
        o.append(poser(terre(.95, .85, L, graine, .03), (0, 0, 1.25)))
        o.append(poser(deblais_(min(2, L + 1), 5, sorte, .62, .36, 20), (-1.95, 0, 1.25)))
    for i in range([8, 5, 2][L] * (1 + (stade > 0)) // (1 if stade < 2 else 2)):      # ce qui est tombé au pied dit ce qu'on trouve là
        a, s = r.uniform(.25, np.pi - .25), r.uniform(.06, .13)
        x = np.cos(a) * 2.3
        if stade == 2 and abs(x) < 1.0:
            x = np.sign(x + 1e-6) * 1.15
        q = pierre((x, s * .4, .95 + np.sin(a) * .35), (s * 1.1, s * .8, s), min(2, L + 1), 80 + i, morceau)
        q["g"][:] = lustre
        o.append(q)
    o += pied(L, graine + 3, 2.6, 1.1, 8, .22, roche) if stade < 2 else []
    return tout(*o)


def etai(L, graine=1):
    """Un cadre au travers de la galerie."""
    return tout(*cadre_bois(L, 1.42, 2.02, 0, graine, .115, .12))


MINES = {"etai_mine": (etai, V(graine=2)), "deblais_mine": (deblais_, V(graine=4)), "tas_mine": (deblais_, V(graine=6, x=1.25, h=.85, n=44)),
         "tas_mine2": (deblais_, V(graine=9, x=1.0, h=.6, n=34)), "bois_mine": (boisage, V(graine=2)),
         "affleure_silex": (affleure, V(graine=3, sorte="silex")), "affleure_ocre": (affleure, V(graine=4, sorte="ocre"))}
for _i, _s in enumerate(SORTES):
    for _n in range(2):
        MINES["eclat_%s%s" % (_s, "2" if _n else "")] = (eclat, V(graine=3 + _i * 5 + _n * 40, sorte=_s))
    MINES["affleure_" + _s] = (affleure, V(graine=5 + _i, sorte=_s))
    for _n in range(3):
        MINES["galerie_%s%s" % (_s, ["", "_e1", "_e2"][_n])] = (galerie, V(sorte=_s, stade=_n, graine=11 + _i))


def un(a):
    return un_(a, MINES)


if __name__ == "__main__":
    main(MINES, un)
