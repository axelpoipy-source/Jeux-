"""La force qu'on gère : la machine à vapeur et ses pièces qui bougent, l'arbre de transmission, le pylône.
La machine est posée devant sa chaufferie, dehors, pour qu'on la voie travailler. Ce qui tourne est un modèle à part,
mené par « mobiles » (data/vue3d.json) ou par scripts/vue3d/lignes_3d.gd. python energie.py dossier [noms]"""
from cites import *

VERTM, LAITON, ACIER_, NOIRF = "2f4a40", "c29a4a", "8d979e", "2a2d30"
AXE, BIELLE, MANIVELLE = (1.05, 1.02), 1.45, .34            # le volant, la bielle et sa manivelle : mêmes nombres dans data/vue3d.json
ZB, ZV = -.52, -.92                                         # plan de la bielle, plan du volant


def salle_machine(b, l=3.5, p=2.5, h=2.7):
    z0 = -1.55
    brique(b, l, p, h, [fen(.6, .9, .7, 1.2, **FEN), fen(l / 2, .9, .7, 1.2, **FEN), fen(l - .6, .9, .7, 1.2, **FEN)], [fen(l / 2, .9, .8, 1.2, **FEN)],
           [por(p / 2, 1.0, 2.05, c="46584c", linteau="b9ae98")], [fen(p / 2, .95, .75, 1.15, **FEN)], bandes=(2.58,), pignon=1.25, z=z0)
    b.toit2(l, p, h, 1.25, "ardoise", ARD2, z=z0, deb=.22, cote=.14)
    b.usine((.35, 0, z0 - p - .45), 8.2, .40, ROUGE)
    b.bloc((.35, .7, z0 - p - .1), (.7, 1.4, .6), "brique", ROUGE)                                     # le carneau, de la chaudière à la cheminée
    # la dalle de la machine, sa fosse de volant et sa barrière
    b.dalle(3.7, 1.52, x=0, z=0, h=.16, mat="taille", c="9d9686")
    b.poly([(AXE[0] - 1.02, .165, ZV + .16), (AXE[0] + 1.02, .165, ZV + .16), (AXE[0] + 1.02, .165, ZV - .16), (AXE[0] - 1.02, .165, ZV - .16)], "enduit", "0e0c0b")
    for z in (-.06,):
        k = [7, 5, 3][b.L]
        for i in range(k):
            b.rond((-1.78 + i * 3.56 / (k - 1), .16, z), .018, .018, .62, "metal", NOIRF, 6, .5)
            if b.L == 0:
                b.boule((-1.78 + i * 3.56 / (k - 1), .79, z), .032, "metal", LAITON, .7, n=8)
        for y in (.46, .76):
            b.barre((-1.78, y, z), (1.78, y, z), .024, .024, "metal", LAITON if y > .6 else NOIRF, g=.6)
    # le bâti de fonte
    b.bloc((-.35, .30, ZB), (2.7, .28, .46), "metal", VERTM, g=.5)
    b.bloc((-.35, .46, ZB), (2.6, .05, .36), "metal", "3d5f52", g=.5)
    # le cylindre, ses cercles de laiton, son tiroir et la vapeur qui lui vient du mur
    y = AXE[1]
    b.rond((-1.68, y, ZB), .30, .30, .92, "metal", VERTM, axe=(1, 0, 0), bas=True, g=.55)
    for x in (-1.70, -1.38, -1.06, -.80):
        e = x in (-1.70, -.80)
        b.rond((x - .035, y, ZB), .345 if e else .315, .345 if e else .315, .07, "metal", NOIRF if e else LAITON, axe=(1, 0, 0), bas=True, g=.7)
    for x in (-1.5, -.98):
        b.bloc((x, .62, ZB), (.14, .36, .40), "metal", VERTM, g=.5)
    b.bloc((-1.24, y + .36, ZB), (.52, .20, .26), "metal", "3d5f52", g=.55)
    b.rond((-.98, y + .36, ZB), .022, .022, .62, "metal", ACIER_, 8, .8, axe=(1, 0, 0), bas=True)
    b.rond((-1.24, y + .44, ZB), .055, .055, .46, "metal", LAITON, 12, .75)
    b.rond((-1.24, y + .87, ZB + .04), .055, .055, 1.12, "metal", LAITON, 12, .75, axe=(0, 0, -1), bas=True)
    b.roue((-1.24, y + .62, ZB + .10), .11, (0, 0, 1), .025, "8f2f28", 4)                              # la vanne
    # les glissières de la crosse
    for d in (-.13, .13):
        b.barre((-.76, y + d, ZB), (.16, y + d, ZB), .035, .10, "metal", ACIER_, cote=(0, 0, 1), g=.75)
    b.bloc((.16, .74, ZB), (.08, .72, .14), "metal", VERTM, g=.5)
    # les deux paliers du volant
    for z in (ZV + .22, ZV - .30):
        b.bloc((AXE[0], .56, z), (.34, .80, .13), "metal", VERTM, g=.5)
        b.bloc((AXE[0], y, z), (.24, .22, .15), "metal", LAITON, g=.7)
    b.bloc((AXE[0], .56, -.13), (.14, .80, .05), "metal", VERTM, g=.5)                                 # le troisième palier, devant la poulie
    # le régulateur à boules
    b.rond((.42, .44, ZV - .18), .03, .025, 1.05, "metal", NOIRF, 8, .6)
    for s in (-1, 1):
        b.barre((.42, 1.46, ZV - .18), (.42 + s * .20, 1.20, ZV - .18), .02, .02, "metal", ACIER_, g=.7)
        b.boule((.42 + s * .20, 1.17, ZV - .18), .062, "metal", LAITON, .8, n=[14, 8, 6][b.L])
    # la soute et son tas de houille, la pelle du chauffeur
    b.bloc((2.25, .28, -2.1), (.10, .56, 1.5), "brique", ROUGE)
    b.bloc((2.72, .28, -2.85), (1.0, .56, .10), "brique", ROUGE)
    b.bloc((2.25, .59, -2.1), (.16, .07, 1.56), "taille", "9a9385")
    b.bloc((2.72, .59, -2.85), (1.06, .07, .16), "taille", "9a9385")
    b.tas((2.78, 0, -2.18), .66, .60, "131214", "38363c", [64, 34, 14][b.L], .55, .13)
    b.barre((2.36, .02, -1.30), (2.25, 1.12, -1.38), .035, .035, c="8a6442")
    b.bloc((2.38, .12, -1.27), (.24, .30, .02), "metal", "5a5f63", (8, 0, 0), g=.6)


def volant(b, R=.93):
    """Le grand volant, son arbre, sa poulie et sa manivelle ; l'axe est z, le bouton de manivelle vers +x."""
    k = [44, 24, 12][b.L]
    a = np.arange(k + 1) / k * 2 * np.pi
    P = lambda t, r, z=0.: np.array([np.cos(t) * r, np.sin(t) * r, z])
    for i in range(k):
        b.barre(P(a[i], R - .06), P(a[i + 1], R - .06), .12, .17, "metal", "3a4650", cote=(0, 0, 1), g=.6)
    for i in range(6):
        t = i / 6 * 2 * np.pi + .3
        b.barre(P(t, .10), P(t, R - .10), .085, .06, "metal", "45535e", cote=(0, 0, 1), g=.55)
    b.rond((0, 0, -.13), .15, .15, .26, "metal", "3a4650", bas=True, axe=(0, 0, 1), g=.6)
    b.rond((0, 0, -.42), .055, .055, .80, "metal", ACIER_, 12, .8, axe=(0, 0, 1), bas=True)
    z = ZB - ZV
    b.bloc((MANIVELLE / 2, 0, z - .07), (MANIVELLE + .18, .13, .07), "metal", ACIER_, g=.75)           # la manivelle et son contrepoids
    b.bloc((-.16, 0, z - .07), (.22, .26, .07), "metal", "5f696f", g=.6)
    b.rond((MANIVELLE, 0, z - .05), .042, .042, .16, "metal", LAITON, 10, .8, axe=(0, 0, 1))
    b.bloc((MANIVELLE / 2, 0, z + .07), (MANIVELLE + .18, .13, .06), "metal", ACIER_, g=.75)
    b.rond((0, 0, z + .04), .055, .055, .38, "metal", ACIER_, 12, .8, axe=(0, 0, 1), bas=True)
    b.rond((0, 0, .58), .25, .25, .17, "metal", "465057", [26, 14, 8][b.L], .55, axe=(0, 0, 1), bas=True)     # la poulie, devant, qui entraîne l'arbre
    for i in range(5 if b.L == 0 else 0):
        t = i / 5 * 2 * np.pi
        b.rond(P(t, .15, .752), .042, .042, .006, "metal", NOIRF, 10, .3, axe=(0, 0, 1))


def bielle(b):
    """De la crosse (à l'origine) à la manivelle (x = BIELLE)."""
    b.barre((0, 0, 0), (BIELLE, 0, 0), .065, .045, "metal", ACIER_, cote=(0, 0, 1), g=.8)
    for x, r in ((0, .07), (BIELLE, .085)):
        b.rond((x, 0, -.035), r, r, .07, "metal", LAITON, 12, .8, axe=(0, 0, 1), bas=True)


def piston(b):
    """La crosse, à l'origine, et la tige qui entre dans le cylindre."""
    b.bloc((0, 0, 0), (.20, .22, .09), "metal", "6d767c", g=.7)
    b.rond((-.95, 0, 0), .032, .032, .90, "metal", "c3ccd1", 10, .9, axe=(1, 0, 0))


def palier(b, h=2.55):
    """Une colonne de fonte et sa chaise : l'arbre (z) passe en haut, à h."""
    b.bloc((0, .05, 0), (.44, .10, .44), "taille", "9a9385", sans=(2,))
    b.rond((0, .10, 0), .16, .13, .08, "metal", NOIRF, None, .5)
    b.rond((0, .18, 0), .075, .055, h - .52, "metal", "34413c", None, .5, galbe=[(0, .095), (.05, .07), (.5, .062), (.94, .052), (.96, .085), (1, .085)])
    for s in (-1, 1):
        q = [(s * .05, h - .62, 0), (s * .20, h - .42, 0), (s * .24, h - .18, 0)]
        for u, w in zip(q[:-1], q[1:]):
            b.barre(u, w, .05, .06, "metal", "34413c", cote=(0, 0, 1), g=.5)
        if b.L == 0:
            b.rond((s * .18, h + .10, 0), .018, .018, .05, "metal", ACIER_, 6, .8)
    b.bloc((0, h - .24, 0), (.52, .09, .15), "metal", "34413c", g=.5)
    b.bloc((0, h - .07, 0), (.24, .26, .17), "metal", "3d4b45", g=.5)
    b.rond((0, h, -.095), .095, .095, .19, "metal", LAITON, 14, .75, axe=(0, 0, 1), bas=True)
    b.rond((0, h + .05, 0), .04, .03, .10, "metal", LAITON, 8, .75)                                    # le graisseur


def accouplement(b):
    """Deux plateaux boulonnés : ce qu'on voit tourner sur l'arbre (z)."""
    b.rond((0, 0, -.05), .115, .115, .10, "metal", "4a5359", [18, 10, 7][b.L], .6, axe=(0, 0, 1), bas=True)
    for i in range(6 if b.L < 2 else 3):
        t = i / (6 if b.L < 2 else 3) * 2 * np.pi
        b.rond((np.cos(t) * .082, np.sin(t) * .082, -.072), .018, .018, .144, "metal", "b9c2c7", 6, .8, axe=(0, 0, 1), bas=True)


def poulie(b, R=.30, l=.17):
    """Une poulie de fonte à cinq bras, l'axe en z ; la courroie court sur sa jante."""
    k = [28, 16, 9][b.L]
    a = np.arange(k + 1) / k * 2 * np.pi
    P = lambda t, r: np.array([np.cos(t) * r, np.sin(t) * r, 0.])
    for i in range(k):
        b.barre(P(a[i], R - .02), P(a[i + 1], R - .02), .04, l, "metal", "5a646b", cote=(0, 0, 1), g=.6)
    for i in range(5):
        t = i / 5 * 2 * np.pi
        b.barre(P(t, .04), P(t, R - .03), .05, .05, "metal", "465057", cote=(0, 0, 1), g=.55)
    b.rond((0, 0, -l / 2 - .02), .075, .075, l + .04, "metal", "39434a", 12, .6, axe=(0, 0, 1), bas=True)


def console(b):
    """La chaise de fonte d'un atelier : du mur (z = 0), deux bras tiennent l'axe (x) de la poulie, à z = .37."""
    b.bloc((0, -.06, .02), (.42, .52, .04), "metal", "34413c", g=.5)
    for s in (-1, 1):
        b.barre((s * .145, 0, .03), (s * .145, 0, .43), .07, .045, "metal", "34413c", cote=(1, 0, 0), g=.5)
        b.barre((s * .145, -.28, .03), (s * .145, -.03, .36), .05, .04, "metal", "34413c", cote=(1, 0, 0), g=.5)
    b.rond((-.19, 0, .37), .035, .035, .38, "metal", ACIER_, 10, .8, axe=(1, 0, 0), bas=True)


def pylone(b, h=7.4):
    """Un pylône d'acier ; les fils passent le long de z, pendus aux isolateurs (data/vue3d.json « lignes »)."""
    c = "7d8b93"
    for x in (-.52, .52):
        for z in (-.52, .52):
            b.bloc((x, .09, z), (.30, .18, .30), "beton", "a9a69c", sans=(2,))
    b.treillis(.50, .15, .12, h - .2, [8, 5, 3][b.L], c, .07)
    for y, w in ((h - .45, 1.32), (h - 1.45, 1.0)):
        r = .15 + .35 * (1 - y / h)
        for s in (-1, 1):
            for z in (-r * .8, r * .8):
                b.barre((s * r * .7, y, z), (s * w, y + .05, 0), .055, .055, "metal", c, g=.5)
                b.barre((s * r * .8, y - .38, z), (s * w, y + .03, 0), .045, .045, "metal", c, g=.5)
            if b.L < 2:
                b.barre((s * (w * .55), y + .02, -r * .4), (s * (w * .55), y - .16, r * .4), .035, .035, "metal", c, g=.5)
            n = 4 if b.L < 2 else 1
            for i in range(n):                                                                            # la chaîne de verre, et la pince
                b.rond((s * w, y - .06 - .34 * (i + 1) / n, 0), .075, .035, .30 / n, "verre", "9fd0c4", [10, 7, 5][b.L], .9)
            b.bloc((s * w, y - .42, 0), (.05, .05, .16), "metal", "5f6a70", g=.5)
    b.rond((0, h - .2, 0), .03, .012, .5, "metal", c, 6, .5)
    b.bloc((0, 1.7, .46), (.34, .26, .02), "enduit", "d8b23a")                                          # la plaque du danger
    b.bloc((0, 1.7, .475), (.06, .16, .01), "enduit", "1d1b19", (0, 0, 20))


def salle_accumulateurs(b, l=4.6, p=3.2, h=3.0):
    """La salle d'accumulateurs : deux grandes baies, de part et d'autre de la porte, où l'on voit les bacs de verre et leurs plaques de plomb ; le gaz sort par le toit."""
    brique(b, l, p, h, [por(l / 2, .95, 2.1, c="35604c", linteau="b9ae98")], [fen(l * v, .9, .7, 1.3, **FEN) for v in (.2, .5, .8)], [fen(p / 2, .9, .9, 1.3, **FEN)], [fen(p / 2, .9, .9, 1.3, **FEN)], c="9a4e3a")
    acrotere(b, l, p, h, "c9bea6")
    y0, y1, w = .48, 2.42, l / 2 - 1.14
    b.bloc((0, 2.76, .06), (l + .04, .30, .14), "brique", "8a4634")
    for s in (-1, 1):
        m = s * (l / 2 - .24 - w / 2)
        b.bloc((m, .42, .15), (w + .54, .12, .34), "taille", "b9ae98")                                 # l'appui, le linteau, les deux piliers
        b.bloc((m, 2.52, .15), (w + .54, .18, .34), "taille", "b9ae98")
        for d in (-1, 1):
            b.bloc((m + d * (w / 2 + .12), 1.46, .15), (.24, 1.94, .30), "brique", "8a4634", sans=(2, 3))
        b.poly([(m - w / 2, y0, .012), (m + w / 2, y0, .012), (m + w / 2, y1, .012), (m - w / 2, y1, .012)], "lumiere", "8a744a")   # le mur du fond, qui luit la nuit
        for y in (y0 + .02, y0 + .64, y0 + 1.28):
            b.bloc((m, y + .02, .12), (w, .05, .20), "planche", "7a5a3a")
            n = [5, 5, 3][b.L]
            e = w / n
            for j in range(n):                                                                         # un bac : ses plaques grises, son bain clair, sa borne
                x = m - w / 2 + (j + .5) * e
                for k in (-1, 1):
                    b.bloc((x + k * e * .42, y + .23, .12), (.014, .36, .17), "enduit", "cfe6e8", g=.9)
                b.bloc((x, y + .06, .12), (e * .84, .03, .17), "enduit", "b9dadd", g=.9)
                for k in range([4, 3, 2][b.L]):
                    b.bloc((x + (k - [1.5, 1, .5][b.L]) * e * [.20, .27, .4][b.L], y + .24, .12), (e * .085, .29, .15), "metal", ("4c5358", "6a5347")[k % 2], g=.3)
                if b.L < 2:
                    b.bloc((x, y + .43, .12), (e * 1.02, .03, .035), "metal", "8a9094", g=.5)
                    b.rond((x + e * .28, y + .42, .12), .018, .018, .07, "metal", LAITON, 6, .7)
        for d in ((-w / 2 + .03, .05), (0, .045), (w / 2 - .03, .05)):                                 # les montants de fer de la baie
            b.bloc((m + d[0], (y0 + y1) / 2, .265), (d[1], y1 - y0, .04), "metal", "2f4a50", g=.5)
        b.bloc((m, (y0 + y1) / 2 + .02, .265), (w, .04, .04), "metal", "2f4a50", g=.5)
    for x in (-l / 3, 0, l / 3):                                                                       # les aérateurs
        z = -p / 2
        b.rond((x, h, z), .20, .20, .48, "metal", "9aa5aa", None, .6)
        b.rond((x, h + .50, z), .34, .05, .22, "metal", "b4bec2", None, .6, bas=True)
        for k in range(4 if b.L == 0 else 0):
            b.rond((x + .17 * np.cos(k * np.pi / 2 + .7), h + .44, z + .17 * np.sin(k * np.pi / 2 + .7)), .015, .015, .1, "metal", NOIRF, 5, .5)
    x = -l / 2 - .32                                                                                   # le départ vers la ligne : cuve verte, trois isolateurs, barres de cuivre
    b.bloc((x, .08, -p * .28), (.56, .16, .96), "taille", "9a9385", sans=(2,))
    b.bloc((x, .52, -p * .28), (.44, .74, .80), "metal", "3f6a52", g=.4, sans=(2,))
    for k in range(5 if b.L == 0 else 0):
        b.bloc((x - .24, .50, -p * .28 - .28 + k * .14), (.05, .58, .03), "metal", "35583f")
    for k in (-1, 0, 1):
        z = -p * .28 + k * .24
        b.rond((x, .89, z), .05, .05, .34, "enduit", "e6e0d0", 8, .6, galbe=[(0, .035), (.15, .07), (.3, .035), (.5, .07), (.65, .035), (.85, .06), (1, .03)])
        b.barre((x, 1.22, z), (x, 2.56, z), .03, .03, "metal", "b06a42", g=.8)
        b.barre((x - .01, 2.56, z), (-l / 2, 2.56, z), .03, .03, "metal", "b06a42", g=.8)


ENERGIE = {"salle_accumulateurs": (salle_accumulateurs, {}), "salle_machine": (salle_machine, {}), "salle_machine_volant": (volant, {}), "salle_machine_bielle": (bielle, {}), "salle_machine_piston": (piston, {}),
           "palier": (palier, {}), "arbre_accouplement": (accouplement, {}), "poulie": (poulie, {}), "poulie_console": (console, {}), "pylone": (pylone, {})}


def un_(a):
    return un(a, ENERGIE)


if __name__ == "__main__":
    from prehistoire import main
    main(ENERGIE, un_)
