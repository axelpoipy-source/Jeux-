"""Les coiffures de chaque époque : elles remplacent les cheveux longs et la barbe en broussaille de la préhistoire.
python coiffures.py dossier [coiffure…] -> habit_coiffure_<id>_<qui>.glb, en deux morceaux comme le corps : « cheveux »,
et « dessus », qu'un chapeau cache. Qui porte quoi : data/vue3d.json « habits » « coiffures »."""
import os
import sys
import numpy as np
from multiprocessing import Pool
from argile import *
from humain import *
from humain import _u, _lisse, _mel, _nuances
from glb import ecrire

O, R = np.array((0, .046, -.026)), np.array((.101, .103, .114))          # le crâne
c = lambda x, y, z: TETE + np.array((x, y, z), float)


def au_crane(p, plus):
    """Le point du crâne sous p, un peu au-dessus."""
    q = (p - TETE - O) / R
    q = q / max(np.linalg.norm(q), 1e-6)
    return TETE + O + q * R * (1 + plus), _u(q / R)


def pousse(q, oreille=-.030, nuque=-.085):
    """Là où poussent les cheveux (q dans la tête)."""
    if q @ _u((0, -.52, .86)) > .060:
        return False
    return q[1] > (oreille if q[2] > -.045 else nuque)


def meches(F, r, n, sens, long, cs, rayon=.0100, gonfle=.05, arret=None, lustre=.32, graine=0, **k):
    """n mèches couchées sur le crâne ; sens(p) : où va le peigne."""
    i = 0
    for j in range(n * 12):
        if i >= n:
            break
        u = (j + .5) / (n * 1.0) % 1.0                                    # semées régulièrement sur la tête
        y = 1 - 1.35 * u
        a = j * 2.39996 + r.uniform(-.1, .1)
        q = np.array((np.sin(a) * np.sqrt(max(1 - y * y, 0)), y, np.cos(a) * np.sqrt(max(1 - y * y, 0))))
        p, nor = au_crane(TETE + O + q * R, .0)
        if not pousse(p - TETE, **k):
            continue
        i += 1
        pts, L, N = [p], long(p - TETE) * r.uniform(.8, 1.15), 5
        N = max(5, int(np.ceil(L / .020)))
        for s in range(N):
            d = np.asarray(sens(p - TETE), float) + r.normal(0, .10 if N == 5 else .03, 3)
            nor = au_crane(p, 0)[1]
            d = _u(d - nor * (d @ nor) * (1 if p[1] - TETE[1] > -.03 else .3))
            p = p + d * L / N
            pp, _ = au_crane(p, gonfle * (np.sin(np.pi * (s + 1) / N * .62) if N == 5 else min(1, (s + 1) / 3)) + .004)
            if p[1] - TETE[1] > -.03 or np.linalg.norm((p - TETE - O) / R) < 1:
                p = pp
            pts.append(p)
            if arret is not None and np.linalg.norm(p - arret) < .022:
                break
        F.ajoute(meche(pts, r.uniform(.9, 1.15) * rayon, .0024, .003), _mel(*cs, r.uniform(0, .85)), .003, lustre=lustre)


def bezier(pts, n=9):
    pts = np.array(pts, float)
    out = []
    for u in np.linspace(0, 1, n):
        q = pts
        while len(q) > 1:
            q = q[:-1] * (1 - u) + q[1:] * u
        out.append(q[0])
    return out


def calotte(F, c1, oreille=-.030, nuque=-.085, plus=.012):
    f0, a, b = oeuf(TETE + O, R * (1 + plus))
    g = lambda p: np.maximum((p - TETE) @ _u((0, -.52, .86)) - .058, np.where(p[:, 2] - TETE[2] > -.045, oreille, nuque) - (p[:, 1] - TETE[1]))
    F.ajoute((lambda p: np.maximum(f0(p), g(p)), a, b), c1, 0, lustre=.2)


def sourcils(F, fem, c1):
    for s in (-1, 1):
        y = .037 if fem else .034
        F.ajoute(meche([c(s * .012, y - .003, .1065), c(s * .034, y + .0045, .104), c(s * .058, y - .003, .083)], .0048 - .0015 * fem, .0026), c1, .003)


def barbe(F, r, cs, long, joues=True):
    for i in range(210 if joues else 0):
        u = r.uniform(-1, 1)
        y = r.uniform(-.100, -.030) if abs(u) > .45 else r.uniform(-.108, -.078)
        z = .092 * np.sqrt(max(1 - (u * .93) ** 2, .02)) + .003 - max(0, -y - .085) * .5
        p = c(u * .078, y, z)
        d = _u((u * .40, -1, .30 * (1 - abs(u))))
        l = r.uniform(.7, 1.2) * long
        F.ajoute(meche([p, p + d * l * .5 + (0, 0, .003), p + d * l + (0, 0, -.004)], .0062, .0020, .001), _mel(*cs, r.uniform(0, .7)), .003, lustre=.2)
    for s in (-1, 1):
        for k in range(3):
            F.ajoute(meche([c(s * .003, -.046 - k * .002, .1115), c(s * .022, -.051 - k * .003, .106), c(s * .040, -.064 - k * .005, .090)], .0060, .0026), _mel(*cs, .2 + .2 * k), .003, lustre=.35)


def bol(F, r, cs, fem):
    """Coupe au bol, frange droite ; barbe taillée."""
    calotte(F, cs[0], -.035, -.075)
    meches(F, r, 170, lambda q: (q[0] * 6, -1, q[2] * 5), lambda q: .055 + max(q[1], 0) * .75, cs, gonfle=.075, oreille=-.030, nuque=-.070)
    if not fem:
        barbe(F, r, cs, .026)


def court(F, r, cs, fem):
    """Cheveux courts peignés en arrière et sur le côté, barbe courte."""
    calotte(F, cs[0], -.020, -.070)
    meches(F, r, 230, lambda q: (.55 + q[0] * 4, -.25 - (q[1] < .06) * .9, -.8), lambda q: .046 + max(q[1], 0) * .22, cs, .0088, .055, oreille=-.018, nuque=-.066)
    if not fem:
        barbe(F, r, cs, .020)


def favoris(F, r, cs, fem):
    """Raie sur le côté, favoris et moustache."""
    calotte(F, cs[0], -.024, -.072)
    raie = -.040
    meches(F, r, 230, lambda q: ((1 if q[0] > raie else -1) * (.9 if q[1] > .07 else .15), -.35 - (q[1] < .06), -.45), lambda q: .050 + max(q[1], 0) * .25, cs, .0088, .065, oreille=-.022, nuque=-.068)
    barbe(F, r, cs, .02, False)
    for s in (-1, 1):
        for k in range(26):
            y = r.uniform(-.075, .0)
            p = c(s * (.0905 - max(0, -y - .02) * .22), y, .020 + r.uniform(-.012, .012) + max(0, -y) * .22)
            F.ajoute(meche([p, p + (s * .004, -.010, .002), p + (s * .001, -.024, .004)], .0062, .0022), _mel(*cs, r.uniform(0, .7)), .003, lustre=.2)


def peigne(F, r, cs, fem):
    """Raie sur le côté, nuque dégagée, rasé de près."""
    calotte(F, cs[0], -.010, -.058, .008)
    raie = -.045
    meches(F, r, 230, lambda q: ((1 if q[0] > raie else -1) * (1. if q[1] > .075 else .1), .0 - (q[1] < .07) * .9, -.5), lambda q: .034 + max(q[1], 0) * .36, cs, .0082, .060, lustre=.5, oreille=-.008, nuque=-.054)


def ras(F, r, cs, fem):
    """Très court sur les côtés, un peu plus long dessus."""
    calotte(F, cs[0], -.010, -.058, .006)
    meches(F, r, 260, lambda q: (.1, .1 - (q[1] < .07) * .9, .75 if q[1] > .08 else -.2), lambda q: .014 + max(q[1] - .03, 0) * .38, cs, .0074, .07, oreille=-.008, nuque=-.054)


def tirer(n):
    """Tirés vers le point n de la nuque : du front, ils montent d'abord."""
    return lambda q: (n - TETE - q) + ((.05 if q[0] > 0 else -.05) * (q[1] > .10), .34 * np.clip((q[2] - .005) / .05, 0, 1), 0)


def tresse(F, r, cs, fem):
    """Raie au milieu, cheveux tirés vers la nuque, longue tresse dans le dos."""
    calotte(F, cs[0], -.034, -.090)
    n = c(0, -.060, -.118)
    meches(F, r, 170, tirer(n), lambda q: np.linalg.norm(n - TETE - q) * 1.35, cs, .0092, .040, n)
    p = [n + (0, 0, .006)] + [c(.012 * np.sin(k * .9), -.085 - k * .0275, -.137 - .003 * k + (.0006 * k * k)) for k in range(12)]
    for k in range(3):                                                    # trois brins qui se croisent
        pts = []
        for u in np.linspace(0, 11, 45):
            i = min(int(u), 10)
            b = p[i] + (p[i + 1] - p[i]) * (u - i)
            w = u * 1.9 + k * 2 * np.pi / 3
            e = .0125 * (1 - .35 * u / 11)
            pts.append(b + (np.sin(w) * e, 0, np.sin(2 * w) * e * .55))
        F.ajoute(meche(pts, .0125, .0085), _mel(*cs, .15 + .25 * k), .002, lustre=.38)
    F.ajoute(oeuf(p[-1] + (0, -.002, 0), (.013, .010, .013)), "8a3b2c", .002)
    for k in range(9):
        q = p[-1] + r.uniform(-.006, .006, 3)
        F.ajoute(meche([q, q + (r.uniform(-.008, .008), -.03, 0), q + (r.uniform(-.012, .012), -.055, 0)], .0066, .002), _mel(*cs, r.uniform(0, .8)), .002, lustre=.3)


def chignon(F, r, cs, fem):
    """Cheveux relevés en chignon, quelques mèches qui s'échappent."""
    calotte(F, cs[0], -.034, -.088)
    n = c(0, .030, -.146)
    meches(F, r, 180, tirer(n), lambda q: np.linalg.norm(n - TETE - q) * 1.35, cs, .0092, .050, n)
    o = c(0, .036, -.160)
    F.ajoute(oeuf(o, (.040, .040, .032)), cs[0], .004, lustre=.3)
    for k in range(11):
        a = k * 2 * np.pi / 11
        F.ajoute(meche([o + (np.sin(a + b) * .043 * np.sin(e), np.cos(a + b) * .043 * np.sin(e), -.034 * np.cos(e)) for b, e in zip(np.linspace(0, 1.5, 9), np.linspace(.15, 2.1, 9))], .0095, .0085), _mel(*cs, .1 + .7 * (k % 3) / 2), .003, lustre=.4)
    for s in (-1, 1):
        for k in range(3):
            p = c(s * .098, .035 - k * .012, .012 - k * .012)
            F.ajoute(meche([p, p + (s * .010, -.030, .006), p + (s * .004, -.062, .002), p + (s * .010, -.092, .008)], .0050, .0016), _mel(*cs, .5), .002, lustre=.35)


def carre(F, r, cs, fem):
    """Un carré qui s'arrête à la mâchoire, raie sur le côté."""
    calotte(F, cs[0], -.034, -.090)
    raie = -.030
    for i in range(210):                                                  # de la raie, par-dessus l'oreille, jusqu'à la mâchoire
        a = np.radians(r.uniform(50, 310))
        h = r.uniform(0, 1) ** .8
        d = np.array((np.sin(a), 0, np.cos(a)))
        p0, _ = au_crane(c(raie * (1 - h) + d[0] * .09 * h, .16 - .09 * h, d[2] * .10 * h - .02 + .05 * (1 - h) * d[2]), .01)
        e = r.uniform(.0, .010)
        pts = [p0, au_crane(p0 * .55 + (TETE + O + d * R + (0, .06, 0)) * .45, .16)[0], c(d[0] * (.128 + e), .06, d[2] * (.136 + e) - .026),
               c(d[0] * (.128 + e), -.050, d[2] * (.134 + e) - .026), c(d[0] * (.120 + e), -.09, d[2] * (.125 + e) - .022), c(d[0] * (.100 + e), -.112 - .010 * r.uniform(), d[2] * (.106 + e) - .020)]
        F.ajoute(meche(bezier(pts), .0092, .0036, .002), _mel(*cs, r.uniform(0, .85)), .003, lustre=.45)
    for s in (-1, 1):                                                     # la frange, balayée de chaque côté de la raie
        for i in range(34 if s > 0 else 14):
            u = r.uniform()
            p0, _ = au_crane(c(raie + s * .004, .15 - u * .05, -.02 + u * .105), .012)
            az = np.radians(62 + 14 * r.uniform())
            pts = [p0, au_crane(c(raie + s * (.055 if s > 0 else .02), .13 - u * .035, .02 + u * .075), .13)[0], au_crane(c(s * .085, .075 - u * .02, .05 + u * .035), .16)[0],
                   c(s * np.sin(az) * .122, .0, np.cos(az) * .128 - .020), c(s * np.sin(az) * .116, -.055 - .03 * r.uniform(), np.cos(az) * .120 - .020)]
            F.ajoute(meche(bezier(pts), .0088, .0032, .002), _mel(*cs, r.uniform(.1, .85)), .003, lustre=.45)


def queue(F, r, cs, fem):
    """Tirés en arrière, attachés haut."""
    calotte(F, cs[0], -.034, -.085, .008)
    n = c(0, .065, -.135)
    meches(F, r, 190, tirer(n), lambda q: np.linalg.norm(n - TETE - q) * 1.35, cs, .0084, .030, n, lustre=.5)
    F.ajoute(oeuf(n + (0, 0, -.012), (.018, .018, .013)), "2a3038", .002)
    for i in range(34):
        e = r.normal(0, 1, 3) * (.010, .010, .008)
        F.ajoute(meche([n + (0, 0, -.012), n + e * .8 + (0, .004, -.050), n + e * 1.6 + (0, -.065, -.070), n + e * 2.2 + (0, -.150 - r.uniform(0, .04), -.052)], .0085, .0022, .003), _mel(*cs, r.uniform(0, .85)), .003, lustre=.5)


COIFFURES = {f.__name__: f for f in (bol, court, favoris, peigne, ras, tresse, chignon, carre, queue)}
POUR = {"bol": "homme,enfant", "court": "homme,enfant", "favoris": "homme", "peigne": "homme,enfant", "ras": "homme,enfant", "tresse": "femme", "chignon": "femme", "carre": "femme", "queue": "femme"}


def un(a):
    nom, qui, d = a
    from gens import QUI, rapetisse
    t = QUI[qui]
    noms, par, pos, _ = squelette()
    rang = {n: i for i, n in enumerate(noms)}
    F, r = Forme(), np.random.default_rng(5)
    COIFFURES[nom](F, r, (t["poil"], t["poil2"]), t["femme"])
    sourcils(F, t["femme"], t["poil"])
    m = attache(_nuances(F.maille(.0036, 13000), 4, .18), rang["tete"])
    y = m["v"][:, 1]                                                      # ce qui tombe plus bas que la nuque suit le dos
    k = _lisse((TETE[1] - .115 - y) / .10) * (m["v"][:, 2] < -.05)
    m["j"][:, 1], m["w"][:, 1], m["w"][:, 0] = rang["torse"], k, 1 - k
    m = marque(m, POIL)
    out = {}
    for w, suf in ((m, ""), (de_loin(m, .17), "~")):
        haut = w["v"][:, 1] - TETE[1] > .062 - .10 * np.clip(-(w["v"][:, 2] - TETE[2]) / .1, -1, 0)
        g = haut[w["f"]].all(1)
        for n, f in (("cheveux", w["f"][~g]), ("dessus", w["f"][g])):
            u, q = np.unique(f, return_inverse=True)
            out[n + suf] = {z: (q.reshape(-1, 3) if z == "f" else x[u]) for z, x in w.items()}
    os_ = [(n, par[n], pos[n] - (pos[par[n]] if par[n] else 0)) for n in noms]
    if qui == "enfant":
        out, os_, _ = rapetisse(out, os_, {})
    ecrire(f"{d}/habit_coiffure_{nom}_{qui}.glb", out, os_)
    return nom, qui, *[len(x["f"]) for x in out.values()]


if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(COIFFURES)
    with Pool(int(os.environ.get("N", 4))) as p:
        for r in p.imap_unordered(un, [(n, q, d) for n in noms for q in POUR[n].split(",")], 1):
            print(*r, flush=True)
