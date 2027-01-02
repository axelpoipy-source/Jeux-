"""Le tapis des pays (Axel, 2 janvier 2027 : « le monde fait très vide ») : hautes herbes à épis, fleurs des prés, fougères
basses, laîches, coussins de toundra. Peu de triangles : on en pose des milliers par scripts/vue3d/tapis_3d.gd, avec la
matière « herbe » (couleur prise au sol, vent, pas qui foulent). UV2.x dit ce qui garde sa propre couleur : un épi, un pétale.
python tapis.py dossier [noms]"""
import sys
import numpy as np
from glb import ecrire


def rgb(h):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def _u(v):
    return v / max(np.linalg.norm(v), 1e-9)


UP = np.array([0., 1, 0])


class Tas:
    def __init__(s):
        s.v, s.n, s.f, s.c, s.g, s.s, s.u = [], [], [], [], [], [], []

    def point(s, p, n, c, g, souple, propre):
        s.v.append(p); s.n.append(n); s.c.append(c); s.g.append(g); s.s.append(souple); s.u.append([propre, 0])
        return len(s.v) - 1

    def brin(s, r, pied, d, h, large, courbe, etages, haut, clair=None, propre=0., coul=None, forme=None):
        """Un brin courbé ; haut : la taille de toute la touffe, qui règle ce que le vent en fait."""
        t = np.array([-d[2], 0, d[0]])
        k = clair if clair is not None else r.uniform(0, 1)
        bas = None
        axe = []
        for e in range(etages + 1):
            u = e / etages
            m = pied + UP * h * (u - .18 * courbe * u * u) + d * h * courbe * u ** 2
            w = large * (forme[e] if forme is not None else (1 - u) ** .8 * (1 if e else .8))
            nor = _u(UP + d * .25)
            c = coul if coul is not None else [.5, k, 0]
            so = min(1., m[1] / haut) ** 1.5
            ici = [s.point(m - t * w, nor, c, 0., so, propre), s.point(m + t * w, nor, c, 1., so, propre)] if e < etages or forme is not None else [s.point(m, nor, c, .5, so, propre)]
            if bas:
                s.f += [[bas[0], bas[1], ici[-1]]] if len(ici) == 1 else [[bas[0], bas[1], ici[1]], [bas[0], ici[1], ici[0]]]
            bas = ici
            axe.append(m)
        return np.array(axe)

    def epi(s, r, a, d, long, large, coul, haut):
        """Un épi : deux losanges croisés au bout de la tige."""
        for tour in (0, np.pi / 2):
            t = np.array([np.cos(tour), 0, np.sin(tour)])
            b = a + d * long
            m = a + d * long * .45
            so = min(1., m[1] / haut) ** 1.5
            k = [s.point(q, _u(UP * .6 + t), np.clip(rgb(coul) * r.uniform(.85, 1.2), 0, 1), .5, so, .8) for q in (a, m + t * large, b, m - t * large)]
            s.f += [[k[0], k[1], k[2]], [k[0], k[2], k[3]]]

    def graminee(s, r, a, d, long, gros, coul, haut):
        """Un épi vu de près : un axe mince qui penche, ses épillets serrés tout autour, de plus en plus courts."""
        x = _u(np.cross(d, (.3, .1, .9)))
        y = np.cross(d, x)
        tombe = _u(d * [1, 0, 1] + cote(r.uniform(0, 6.28)) * .2) * long * .22
        axe = lambda u: a + d * long * u + tombe * u * u - UP * long * .10 * u * u
        so = lambda m: min(1., m[1] / haut) ** 1.5
        c = np.clip(rgb(coul) * r.uniform(.85, 1.15), 0, 1)
        for v in (x, y):
            k = [s.point(q, _u(UP * .6 + v), c * .72, .5, so(q), .85) for q in (axe(0), axe(.45) + v * gros * .32, axe(1), axe(.45) - v * gros * .32)]
            s.f += [[k[0], k[1], k[2]], [k[0], k[2], k[3]]]
        tour = r.uniform(0, 6.28)
        for i in range(9):
            u = i / 11
            w = tour + i * 2.4
            v = x * np.cos(w) + y * np.sin(w)
            e = gros * (1.15 - .7 * u)
            k = [s.point(q, _u(UP * .6 + v), c * t, .5, so(q), .85) for q, t in ((axe(u), .7), (axe(u + .10) + v * e, 1.), (axe(min(1.05, u + .34)) + v * e * .75, 1.2))]
            s.f += [k]

    def fleur(s, r, a, rayon, petales, coul, coeur, haut, creux=.25):
        """Une corolle ouverte vers le ciel, son coeur un peu plus haut."""
        so = min(1., a[1] / haut) ** 1.5
        pen = _u(UP + r.normal(0, .28, 3) * [1, 0, 1])
        x = _u(np.cross(pen, (.3, .1, .9)))
        y = np.cross(pen, x)
        tour = r.uniform(0, 6.28)
        c = np.clip(rgb(coul) * r.uniform(.85, 1.15), 0, 1)
        o = s.point(a, pen, c * .55, .5, so, 1.)
        for k in range(petales):
            q = [a + (x * np.cos(w) + y * np.sin(w)) * rayon * l + pen * rayon * creux * l for w, l in ((tour + (k - .42) * 6.283 / petales, .85), (tour + k * 6.283 / petales, 1.05), (tour + (k + .42) * 6.283 / petales, .85))]
            i = [s.point(p, pen, c, .5, so, 1.) for p in q]
            s.f += [[o, i[0], i[1]], [o, i[1], i[2]]]
        if coeur:
            i = [s.point(a + (x * np.cos(w) + y * np.sin(w)) * rayon * .32 + pen * rayon * .16, pen, rgb(coeur), .5, so, 1.) for w in (0, 2.1, 4.2)]
            s.f += [i]

    def fini(s):
        return {"tapis": {"v": np.array(s.v), "n": np.array(s.n), "f": np.array(s.f), "c": np.array(s.c, float), "g": np.array(s.g, float),
                          "ao": np.ones(len(s.v)), "s": np.array(s.s), "uv2": np.array(s.u, float)}}


def cote(a):
    return np.array([np.cos(a), 0, np.sin(a)])


def pied(r, rayon):
    a = r.uniform(0, 6.283)
    return cote(a) * rayon * np.sqrt(r.uniform(0, 1)), _u(cote(r.uniform(0, 6.283)) * .6 + cote(a) * .6)


def haute(L, graine, n=15, h=.78, large=.019, rayon=.24, courbe=.42, tiges=6, epi="c9ab6a", long=.13, gros=.014):
    """Les hautes herbes d'une prairie, leurs épis au-dessus des brins."""
    r, s = np.random.default_rng(graine), Tas()
    for i in range(n if L == 0 else n // 2):
        p, d = pied(r, rayon)
        s.brin(r, p, d, h * r.uniform(.5, 1.0), large * (1 if L == 0 else 2.0), r.uniform(.3, 1) * courbe, 3 if L == 0 else 1, h)
    for i in range(tiges if L == 0 else tiges // 2):
        p, d = pied(r, rayon * .8)
        if L:
            a = s.brin(r, p, d, h * r.uniform(.95, 1.3), .008, r.uniform(.1, .3) * courbe, 1, h, .9)
            s.epi(r, a[-1] - UP * .01, _u(a[-1] - a[-2] + d * .05), long * r.uniform(.8, 1.3), gros * 1.2, epi, h)
            continue
        # de près (on joue par les yeux du personnage) : une tige qu'on voit monter jusqu'à l'épi
        a = s.brin(r, p, d, h * r.uniform(.95, 1.3), .0042, r.uniform(.1, .3) * courbe, 2, h, .9, .55, rgb("8f9a52"), (1, .8, .55))
        s.graminee(r, a[-1], _u(a[-1] - a[-2] + d * .05), long * r.uniform(.8, 1.3), gros * .62, epi, h)
    return s.fini()


def fleurs(L, graine, coul, coeur="d9a93a", n=7, h=.42, rayon=.26, r_fleur=.032, petales=6, feuilles=6, creux=.25):
    """Une touffe de fleurs des prés : des tiges, quelques feuilles au pied."""
    r, s = np.random.default_rng(graine), Tas()
    for i in range(feuilles if L == 0 else feuilles // 2):
        p, d = pied(r, rayon)
        s.brin(r, p, d, h * r.uniform(.35, .7), .016 if L == 0 else .03, r.uniform(.5, 1.1), 2 if L == 0 else 1, h)
    for i in range(n if L == 0 else (n + 1) // 2):
        p, d = pied(r, rayon)
        a = s.brin(r, p, d, h * r.uniform(.7, 1.15), .004, r.uniform(.05, .3), 2 if L == 0 else 1, h, .5) if L == 0 else [p + UP * h * r.uniform(.7, 1.15)]
        s.fleur(r, a[-1], r_fleur * r.uniform(.85, 1.2) * (1 if L == 0 else 1.5), petales if L == 0 else 4, coul, coeur if L == 0 else None, h, creux)
    return s.fini()


def epis_fleuris(L, graine, coul, n=5, h=.5, rayon=.2):
    """Sauges, vipérines, épilobes : des fleurs étagées le long de la tige."""
    r, s = np.random.default_rng(graine), Tas()
    for i in range(6 if L == 0 else 3):
        p, d = pied(r, rayon)
        s.brin(r, p, d, h * r.uniform(.3, .55), .018 if L == 0 else .034, r.uniform(.5, 1.0), 2 if L == 0 else 1, h)
    for i in range(n if L == 0 else (n + 1) // 2):
        p, d = pied(r, rayon)
        l = h * r.uniform(.75, 1.2)
        a = s.brin(r, p, d, l, .005 if L == 0 else .01, r.uniform(.03, .2), 2 if L == 0 else 1, h, .4)
        ax = _u(a[-1] - a[-2])
        for e in range(4 if L == 0 else 1):
            s.epi(r, a[-1] - ax * l * (.42 - .1 * e if L == 0 else .42), ax, l * (.16 if L == 0 else .44), (.024 - .004 * e) * (1 if L == 0 else 1.1), coul, h)
    return s.fini()


def fougeres(L, graine, n=7, long=.58, h=.36):
    """Un pied de fougère basse : des frondes en couronne, leurs pennes découpées."""
    r, s = np.random.default_rng(graine), Tas()
    for i in range(n if L == 0 else n - 2):
        a = i * 6.283 / n + r.uniform(-.3, .3)
        d, l = cote(a), long * r.uniform(.75, 1.15)
        t = np.array([-d[2], 0, d[0]])
        ou = lambda u: d * (l * u) + UP * h * np.sin(min(1., u * 1.25) * 1.9) * r.uniform(.97, 1.03)
        clair = r.uniform(.1, .8)
        if L:
            p = [ou(u) for u in (0., .45, 1.)]
            k = [s.point(p[0], UP, [.5, clair, 0], .5, 0., 0.), s.point(p[1] - t * .1 * l, UP, [.5, clair, 0], 0., .5, 0.), s.point(p[1] + t * .1 * l, UP, [.5, clair, 0], 1., .5, 0.), s.point(p[2], UP, [.5, clair, 0], .5, .7, 0.)]
            s.f += [[k[0], k[1], k[2]], [k[1], k[3], k[2]]]
            continue
        for e in range(7):                          # les pennes, deux à deux, longues au milieu de la fronde
            u = .18 + .8 * e / 7
            q, q2 = ou(u), ou(min(1., u + .1))
            w = l * .24 * np.sin(np.pi * (.12 + .84 * u)) ** .8
            for c in (-1, 1):
                b = (q + q2) / 2 + t * c * w + d * w * .35 - UP * w * .25
                k = [s.point(x, _u(UP + t * c * .2), [.5, clair + .12 * (e % 2), 0], g, min(1., .15 + .6 * u), 0.) for x, g in ((q, 0.), (q2, 1.), (b, .5))]
                s.f += [k]
    return s.fini()


MODELES = {
    "tapis_haute1": lambda L: haute(L, 1),
    "tapis_haute2": lambda L: haute(L, 5, 18, .62, .016, .26, .6, 8, "a98f62", .09, .018),
    "tapis_savane": lambda L: haute(L, 9, 17, .95, .018, .26, .5, 6, "d3b478", .20, .016),
    "tapis_laiche": lambda L: haute(L, 12, 20, .58, .015, .18, .75, 3, "6b5334", .07, .013),
    "tapis_sec": lambda L: haute(L, 15, 13, .34, .010, .14, .6, 3, "cdb37c", .07, .010),
    "tapis_marguerites": lambda L: fleurs(L, 21, "f1eee2", "e0b02f", 7, .40, .28, .036, 8),
    "tapis_boutons_or": lambda L: fleurs(L, 22, "e9c21f", "c79a1c", 9, .34, .28, .026, 5, 7, .5),
    "tapis_coquelicots": lambda L: fleurs(L, 23, "c3271f", "241a1c", 5, .46, .28, .044, 5, 6, .45),
    "tapis_bleuets": lambda L: fleurs(L, 24, "4a68c8", "31407e", 7, .44, .26, .030, 7),
    "tapis_sauges": lambda L: epis_fleuris(L, 25, "6a4fa6"),
    "tapis_epilobes": lambda L: epis_fleuris(L, 26, "c05a92", 4, .72, .18),
    "tapis_fougere": lambda L: fougeres(L, 31),
    "tapis_anemones": lambda L: fleurs(L, 32, "ece8ee", "d8c24a", 7, .18, .26, .028, 6, 9, .2),
    "tapis_toundra": lambda L: fleurs(L, 33, "b8557e", "e0c050", 9, .13, .24, .020, 5, 12, .3),
    "tapis_linaigrette": lambda L: fleurs(L, 34, "f2f0e8", None, 7, .36, .22, .028, 6, 9, .9),
}

if __name__ == "__main__":
    for nom in sys.argv[2:] or MODELES:
        t = []
        for L, suf in ((0, ""), (1, "_loin")):
            m = MODELES[nom](L)
            ecrire(f"{sys.argv[1]}/{nom}{suf}.glb", m)
            t.append(len(m["tapis"]["f"]))
        print(nom, *t)
