"""Les gens en 3D : un corps d'argile, une tête travaillée, des cheveux en mèches, un vêtement, un squelette."""
import numpy as np
from argile import *

# squelette (repos : bras écartés à 40°), mètres
J = {"bassin": (0, .93, 0), "ventre": (0, 1.06, .005), "torse": (0, 1.22, -.005), "cou": (0, 1.455, -.02), "tete": (0, 1.535, .0),
     "bras.g": (.185, 1.395, -.015), "avant.g": (.365, 1.185, -.03), "main.g": (.52, .985, .0),
     "cuisse.g": (.095, .90, .0), "tibia.g": (.115, .50, .012), "pied.g": (.125, .095, -.02), "orteils.g": (.135, .03, .11)}
PARENT = {"bassin": "", "ventre": "bassin", "torse": "ventre", "cou": "torse", "tete": "cou", "bras.g": "torse", "avant.g": "bras.g",
          "main.g": "avant.g", "cuisse.g": "bassin", "tibia.g": "cuisse.g", "pied.g": "tibia.g", "orteils.g": "pied.g"}
BOUT = {"tete": (0, 1.75, .0), "main.g": (.60, .885, .012), "orteils.g": (.14, .03, .17)}


def miroir(p):
    return (-p[0], p[1], p[2])


def squelette():
    """-> [(nom, parent)], positions, segments [(nom, a, b)] ; droite = miroir de gauche."""
    pos, par = {}, {}
    for n, p in J.items():
        pos[n], par[n] = np.array(p, float), PARENT[n]
    for n, p in J.items():
        if n.endswith(".g"):
            d = n[:-2] + ".d"
            q = PARENT[n]
            pos[d], par[d] = np.array(miroir(p), float), q[:-2] + ".d" if q.endswith(".g") else q
    noms = list(pos)
    fin = {"bassin": pos["ventre"], "ventre": pos["torse"], "torse": pos["cou"], "cou": pos["tete"], "tete": np.array(BOUT["tete"])}
    for c in "gd":
        f = (lambda x: x) if c == "g" else (lambda x: miroir(x))
        for a, b in (("bras", "avant"), ("avant", "main"), ("cuisse", "tibia"), ("tibia", "pied"), ("pied", "orteils")):
            fin[f"{a}.{c}"] = pos[f"{b}.{c}"]
        fin[f"main.{c}"], fin[f"orteils.{c}"] = np.array(f(BOUT["main.g"]), float), np.array(f(BOUT["orteils.g"]), float)
    for c in "gd":                                       # l'aine : la jupe s'y plie en deux temps, à mi-chemin de la cuisse
        noms.append(f"pli.{c}")
        pos[f"pli.{c}"], par[f"pli.{c}"], fin[f"pli.{c}"] = pos[f"cuisse.{c}"], "bassin", None
    loin = np.array([0, -9., 0])                         # ce pli ne tient que ce qu'on lui confie
    return noms, par, pos, [(n, loin, loin - (0, .1, 0)) if fin[n] is None else (n, pos[n], fin[n]) for n in noms]


HOMME = dict(peau="b5794f", peau2="96573a", levre="9c5346", poil="4a2c1b", poil2="7d5030", iris="5a3a1e", fourrure="6f4c31",
             fourrure2="35231a", cuir="6e4529", barbe=1, muscle=1., femme=0)


def corps(t):
    f, p, p2, m, fem = Forme(), t["peau"], t["peau2"], t["muscle"], t["femme"]
    e = 1 - .13 * fem                       # épaules
    # tronc
    f.ajoute(oeuf((0, .95, -.005), (.135 + .015 * fem, .105, .105)), p, .02)
    f.ajoute(oeuf((0, 1.09, 0), (.118 - .012 * fem, .13, .092)), p, .06)
    f.ajoute(oeuf((0, 1.27, -.012), (.155 * e, .165, .108)), p, .07)
    f.ajoute(fuseau((-.13 * e, 1.40, -.03), (.13 * e, 1.40, -.03), .062, .062), p, .06)
    for s in (-1, 1):
        if fem:
            f.ajoute(oeuf((s * .068, 1.275, .085), (.062, .062, .056)), p, .025)
        else:
            f.ajoute(oeuf((s * .07, 1.315, .066), (.082 * m, .058, .042), (8, s * 12, s * -8)), p, .022)     # pectoraux
        f.ajoute(oeuf((s * .115 * e, 1.27, -.07), (.06, .13, .045), (0, 0, s * -10)), p, .04)          # dorsaux
        f.ajoute(oeuf((s * .072, 1.43, -.035), (.075, .035, .045), (0, 0, s * -22)), p, .035)              # trapèzes
        for k, y in enumerate((1.165, 1.105, 1.045)):
            f.ajoute(oeuf((s * .032, y, .083 - .004 * k), (.031, .028, .018)), p, .016 + .012 * fem)              # abdominaux
        f.ajoute(oeuf((s * .062, .915, -.075), (.078, .085, .068)), p, .03)                              # fesses
    f.creuse(boule((0, 1.085, .104), .009), p2, .01)
    f.ajoute(fuseau((0, 1.40, -.03), (0, 1.54, -.004), .063 - .012 * fem, .055 - .009 * fem), p, .03)
    for s in (-1, 1):
        x = lambda q: (s * q[0], q[1], q[2])
        b, a, w = J["bras.g"], J["avant.g"], J["main.g"]
        b = (b[0] * e, b[1], b[2])
        g = 1 - .2 * fem
        # bras
        f.ajoute(oeuf(x((b[0] + .012, b[1] - .008, b[2])), (.062 * g, .07 * g, .062 * g), (0, 0, s * 38)), p, .035)                  # deltoïde
        f.ajoute(fuseau(x(b), x(a), .048 * g, .040 * g), p, .02)
        f.ajoute(oeuf(x((.28, 1.29, .006)), (.034 * m * g, .068, .034 * m * g), (0, 0, s * 41)), p, .022)       # biceps
        f.ajoute(oeuf(x((.275, 1.285, -.045)), (.032 * g, .075, .03 * g), (0, 0, s * 41)), p, .025)
        f.ajoute(fuseau(x(a), x(w), .040 * g, .0265 * g), p, .02)
        f.ajoute(oeuf(x((.405, 1.135, -.018)), (.043 * g, .07, .04 * g), (0, 0, s * 38)), p, .025)
        # main
        d = _u((.09, -.105, .012))
        lat = _u(np.cross(d, (0.75, .66, 0)))
        lat = lat if lat[2] > 0 else -lat
        nor = _u(np.cross(d, lat))
        pc = np.array(w) + d * .045
        R = lambda k, l: x(pc + d * k + lat * l)
        f.ajoute(fuseau(x(np.array(w) - d * .01), R(0, 0), .027 * g, .032 * g), p, .015)
        for q in (-.022, 0, .02):
            f.ajoute(fuseau(R(-.008, q * .8), R(.034, q), .021, .0165), p, .012)
        for q, l in ((-.030, .058), (-.0105, .068), (.0095, .072), (.0295, .064)):
            i0, i1, i2 = R(.038, q), R(.038 + l * .55, q * 1.08), None
            i2 = x(pc + d * (.036 + l) + lat * q * 1.05 + nor * (-.012 if nor @ (1, 0, 0) > 0 else .012))
            f.ajoute(fuseau(i0, i1, .0118, .0105), p, .006)
            f.ajoute(fuseau(i1, i2, .0105, .0085), p2, .004)
        f.ajoute(fuseau(R(-.012, .026), R(.022, .053), .0155, .0125), p, .012)
        f.ajoute(fuseau(R(.022, .053), R(.052, .058), .0125, .0095), p2, .004)
        # jambe
        c, k, h, o = J["cuisse.g"], J["tibia.g"], J["pied.g"], J["orteils.g"]
        q = 1 + .06 * fem
        f.ajoute(fuseau(x(c), x(k), .083 * q, .052), p, .03)
        f.ajoute(oeuf(x((.115, .74, .028)), (.062 * q, .15, .058)), p, .04)
        f.ajoute(oeuf(x((.09, .72, -.035)), (.055 * q, .15, .05)), p, .04)
        f.ajoute(boule(x((.115, .505, .035)), .036), p, .03)                                              # genou
        f.ajoute(fuseau(x(k), x(h), .047, .030), p, .025)
        f.ajoute(oeuf(x((.122, .37, -.033)), (.045, .105, .045)), p, .035)                                    # mollet
        f.ajoute(oeuf(x((.127, .055, -.055)), (.034, .045, .04)), p, .025)
        f.ajoute(fuseau(x((.127, .072, -.02)), x((.135, .036, .085)), .040, .030), p, .03)
        f.ajoute(oeuf(x((.132, .028, .07)), (.046, .027, .062)), p, .02)
        for i, (dx, dz, r) in enumerate(((-.026, .135, .019), (-.002, .138, .0145), (.017, .131, .013), (.033, .121, .012), (.046, .107, .011))):
            f.ajoute(oeuf(x((.134 + dx, .02, dz)), (r * .95, r * .9, r * 1.6)), p2, .008)
    return f


def _u(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


TETE = np.array([0, 1.635, .012])


def tete(t):
    """Crâne, visage et oreilles. Têtes un peu grandes : 1/6,5 du corps."""
    f, p, p2, fem = Forme(), t["peau"], t["peau2"], t["femme"]
    c = lambda x, y, z: TETE + (x, y, z)
    f.ajoute(oeuf(c(0, .045, -.022), (.092, .098, .108)), p, .02)
    f.ajoute(oeuf(c(0, -.02, .022), (.077, .088, .082)), p, .05)
    f.ajoute(oeuf(c(0, -.082, .048), (.050 - .008 * fem, .034, .048)), p, .04)                    # menton
    if not fem:
        for s in (-1, 1):
            f.ajoute(oeuf(c(s * .056, -.055, .005), (.028, .042, .045), (0, 0, s * -14)), p, .03)      # mâchoire
    f.ajoute(fuseau(c(0, -.05, -.03), c(0, -.13, -.028), .056 - .01 * fem, .056 - .01 * fem), p, .035)
    # arcades, pommettes
    for s in (-1, 1):
        if not fem:
            f.ajoute(fuseau(c(s * .012, .033, .092), c(s * .062, .034, .062), .0165, .013), p, .018)
        f.ajoute(oeuf(c(s * .05, -.018, .066), (.026, .02, .022)), p, .025)
        f.creuse(oeuf(c(s * .0345, .008, .1), (.0235, .0165, .017)), p2, .016)                         # orbites
    # nez
    f.ajoute(fuseau(c(0, .018, .092), c(0, -.026, .118 - .008 * fem), .0105 - .002 * fem, .0165 - .006 * fem), p, .016)
    for s in (-1, 1):
        f.ajoute(oeuf(c(s * .0155, -.031, .101), (.0115, .0095, .013)), p, .01)
        f.creuse(oeuf(c(s * .008, -.041, .108), (.0045, .004, .006)), "5a2c20", .004)
    # bouche
    f.ajoute(oeuf(c(0, -.058, .083), (.034, .021, .021)), p, .02)
    lv = t["levre"]
    k, av = 1 - .12 * fem, .0035 * fem
    for q in (-1, 1):          # la bouche suit l'arrondi de la mâchoire
        f.ajoute(fuseau(c(0, -.0578, .1025 + av), c(q * .0235 * k, -.0610, .0925 + av), .0052 + .0014 * fem, .0030), lv, .004)
        f.ajoute(fuseau(c(0, -.0690, .1005 + av), c(q * .0195 * k, -.0660, .0920 + av), .0068 + .0012 * fem, .0032), lv, .005)
        f.creuse(fuseau(c(0, -.0632, .1090 + av), c(q * .0215 * k, -.0632, .0985 + av), .0014, .0012), "4a2019", .003)
    # oreilles
    for s in (-1, 1):
        f.ajoute(oeuf(c(s * .093, .0, -.018), (.0105, .031, .02), (0, s * 22, s * -8)), p, .008)
        f.creuse(oeuf(c(s * .101, .003, -.013), (.006, .017, .009), (0, s * 22, s * -8)), p2, .006)
    return f


def visage(t, m):
    """Peint les joues, les yeux cernés, la sueur mate du front."""
    v = m["v"] - TETE
    j = np.exp(-((np.abs(v[:, 0]) - .052) ** 2 + (v[:, 1] + .022) ** 2 + (v[:, 2] - .075) ** 2) / .0006)
    n = np.exp(-(v[:, 0] ** 2 + (v[:, 1] + .03) ** 2 + (v[:, 2] - .12) ** 2) / .0004)
    m["c"] += ((rgb("b85a3e") - m["c"]).T * np.clip(j * .32 + n * .28, 0, 1)).T
    return m


def yeux(t):
    out = []
    for s in (-1, 1):
        o = TETE + (s * .0345, .0065, .0695)
        f = Forme().ajoute(boule(o, .0222), "ece4d6", 0, lustre=1.)
        m = f.maille(.0017, 900)
        d = _u((s * .05, -.03, 1))
        a = np.degrees(np.arccos(np.clip((m["v"] - o) @ d / np.linalg.norm(m["v"] - o, axis=1), -1, 1)))
        c = m["c"]
        c[a < 31] = rgb(t["iris"])
        c[(a < 31) & (a > 26)] = rgb(t["iris"]) * .35
        c[a < 14.5] = rgb("0a0606")
        h = _u((s * .05 - .2, .28, 1))
        b = np.degrees(np.arccos(np.clip((m["v"] - o) @ h / np.linalg.norm(m["v"] - o, axis=1), -1, 1)))
        c[b < 5.5] = 1.
        # l'ombre de la paupière sur l'œil
        m["ao"] = np.clip(1 - np.clip((m["v"][:, 1] - o[1] - .002) / .012, 0, 1) * .55, .4, 1)
        out.append(m)
        pp = Forme()      # paupières
        up = .0025 if t["femme"] else -.0005
        pp.ajoute(oeuf(o + (0, .0005, -.0004), (.0242, .0242, .0242)), t["peau"], 0)
        g = lambda p, o=o, up=up: np.maximum(-(p[:, 1] - o[1] - .0065 - up + (p[:, 0] - o[0]) ** 2 * 9), p[:, 1] - o[1] - .05)
        f0 = pp.l[0][0]
        haut = (lambda p, f0=f0, g=g: np.maximum(f0(p), g(p)))
        bas = (lambda p, f0=f0, o=o: np.maximum(f0(p), (p[:, 1] - o[1] + .0088 - (p[:, 0] - o[0]) ** 2 * 6)))
        q = Forme()
        q.ajoute((haut, o - .024, o + .024), t["peau2"], 0).ajoute((bas, o - .024, o + .024), t["peau"], .001)
        if t["femme"]:
            q.ajoute(meche([o + (s * -.018, .006, .0125), o + (0, .0098, .0215), o + (s * .019, .0065, .012), o + (s * .025, .009, .006)], .0015, .0012), t["poil"], .001)
        out.append(q.maille(.0016, 1500))
    return out


def poils(t, graine=3):
    """Cheveux, sourcils et barbe : de grosses mèches souples, plus claires à la pointe."""
    r = np.random.default_rng(graine)
    f, c1, c2 = Forme(), t["poil"], t["poil2"]
    c = lambda x, y, z: TETE + np.array((x, y, z))
    fem = t["femme"]
    # la calotte
    f0, a, b = oeuf(c(0, .052, -.03), (.103, .105, .116))
    coupe = lambda p: (p - TETE) @ _u((0, -.52, .86)) - .062
    f.ajoute((lambda p: np.maximum(f0(p), coupe(p)), a, b), c1, .01)
    # mèches qui partent de la raie et retombent
    n = 135 if fem else 120
    for i in range(n):
        th = np.radians(r.uniform(62, 298) if i % 5 else r.uniform(48, 312))        # 0 : devant
        h = r.uniform(.25, 1)
        d = np.array([np.sin(th), 0, np.cos(th)])
        p0 = c(0, .048, -.028) + d * (.092 * np.sqrt(max(1 - (h * .85) ** 2, .05))) * (1, 1, 1.12) + (0, .098 * h * .85, 0)
        long = (r.uniform(.24, .36) if fem else r.uniform(.12, .235)) * (.75 + .35 * (d[2] < .2))
        ex = d * r.uniform(.012, .04)
        dv = r.uniform(-.02, .02, 3)
        p1 = p0 + ex * 1.1 + (0, -long * .22, 0) + dv * .3
        p1 = _dehors(p1, .108)
        p2 = _dehors(p0 * (1, 0, 1) + ex * 1.2 + (0, p0[1] - long * .62, 0) + dv, .108)
        p3 = _dehors(p2 + d * r.uniform(-.005, .035) + (0, -long * .40, 0) + dv, .085)
        f.ajoute(meche([p0, p1, p2, p3], r.uniform(.0095, .0135), .0025, .003), _mel(c1, c2, r.uniform(0, .85)), .003, lustre=.30)
    # mèches du front, rejetées sur les côtés, au ras du crâne
    def sur(az, el, plus):                       # point du crâne : azimut (0 devant), hauteur (90 au sommet)
        az, el = np.radians([az, el])
        return c(0, .046, -.026) + np.array([np.sin(az) * np.cos(el) * .101, np.sin(el) * .103, np.cos(az) * np.cos(el) * .114]) * (1 + plus)
    for i in range(30):
        s = 1 if i % 2 else -1
        q = (i // 2) * .52
        az = s * (6 + q * 9)
        p0, p1 = sur(az * 1.5, 82 - q * 3, .0), sur(az, 62 - q * 2, .07)
        p2, p3 = sur(az * 1.1 + s * 16, 38 - q * 2, .11), sur(s * (66 + q * 5 + r.uniform(-4, 4)), 10 - q * 3, .10)
        p4 = _dehors(p3 + (s * .004, -r.uniform(.03, .10), -.012), .10)
        f.ajoute(meche([p0, p1, p2, p3, p4], .0098, .0025, .004), _mel(c1, c2, r.uniform(.05, .85)), .0035, lustre=.3)
    # le dessus de la tête : des mèches qui rayonnent depuis l'épi, jamais une calotte lisse
    for i in range(64):
        az = i * 137.5 + r.uniform(-8, 8)
        e0 = r.uniform(64, 84)
        pts = [sur(az, e0 + 8, .012), sur(az + r.uniform(-9, 9), e0 - 14, .055), sur(az + r.uniform(-9, 9), e0 - 38, .075), sur(az + r.uniform(-7, 7), max(e0 - 60, 8), .06)]
        if np.cos(np.radians(az)) > .75:
            pts = pts[:3]
        f.ajoute(meche(pts, .0105, .003, .003), _mel(c1, c2, r.uniform(0, .8)), .003, lustre=.3)
    # sourcils
    for s in (-1, 1):
        y = .037 if fem else .034
        f.ajoute(meche([c(s * .012, y - .003, .1065), c(s * .034, y + .0045, .104), c(s * .058, y - .003, .083)], .0048 - .0015 * fem, .0026), c1, .003)
    if t["barbe"]:
        for i in range(130):
            u = r.uniform(-1, 1)
            y = r.uniform(-.105, -.032) if abs(u) > .45 else r.uniform(-.108, -.078)
            x = u * .078
            z = .092 * np.sqrt(max(1 - (u * .93) ** 2, .02)) + .004 - max(0, -y - .085) * .5
            p0 = c(x, y, z)
            d = _u((u * .45, -1, .42 * (1 - abs(u))))
            l = r.uniform(.05, .105) * (1.25 - abs(u) * .55)
            p1 = p0 + d * l * .5 + (0, 0, .006)
            p2 = p0 + d * l + r.uniform(-.012, .012, 3) + (0, 0, -.008)
            f.ajoute(meche([p0, p1, p2], r.uniform(.0072, .0100), .0018, .0015), _mel(c1, c2, r.uniform(0, .8)), .003, lustre=.22)
        for s in (-1, 1):                                                            # moustache
            for k in range(3):
                f.ajoute(meche([c(s * .003, -.046 - k * .002, .1115), c(s * .024, -.052 - k * .003, .106), c(s * .043, -.073 - k * .006, .088)],
                               .0068, .003), _mel(c1, c2, .2 + .25 * k), .003, lustre=.35)
    return f


def _dehors(p, r):
    """Une mèche ne rentre pas dans le crâne."""
    q = p - (TETE + (0, .03, -.02))
    if q[1] < -.09:
        r = r * .72
    n = np.linalg.norm(q * (1, 1 if q[1] > 0 else .6, .9))
    return p + q * (r / n - 1) if n < r else p


def _mel(a, b, t):
    a, b = rgb(a), rgb(b)
    return a + (b - a) * t


def peau_de_bete(t, graine=5):
    """Vêtement : une peau passée sur l'épaule gauche, serrée à la taille, au bas déchiré."""
    r = np.random.default_rng(graine)
    f1, f2, cu, fem = t["fourrure"], t["fourrure2"], t["cuir"], t["femme"]
    f = Forme()
    base = corps(dict(t, muscle=.8))
    base.l = base.l[:2 + 2 + 12 + 2]                   # le tronc seul
    ev = base.evalue
    bas = .60 if fem else .635

    def robe(p):
        a = np.arctan2(p[:, 0], p[:, 2])
        y = p[:, 1]
        jupe = np.clip((.95 - y) / .33, 0, 1)
        rx, rz = .150 + .062 * jupe, .118 + .075 * jupe
        pli = np.sin(a * 9 + np.sin(a * 3) * 1.4) * .008 * jupe
        d1 = np.sqrt((p[:, 0] / (rx + pli)) ** 2 + ((p[:, 2] + .004) / (rz + pli)) ** 2)
        d1 = (d1 - 1) * np.minimum(rx, rz)
        d1 = np.abs(d1 + .006) - .009
        d1 = np.maximum(d1, y - .99)
        ourlet = bas + .022 * np.sin(a * 5 + 1) + .016 * np.sin(a * 11) + .012 * np.sin(a * 23)
        d1 = np.maximum(d1, ourlet - y)
        d2 = ev(p) - .018
        # bretelle : de la hanche droite à l'épaule gauche
        n = _u((-.62, .78, 0))
        h = p @ n
        ech = 1.165 if fem else 1.105
        d2 = np.maximum(d2, np.where(p[:, 0] < .16, h - (ech - .62 * 0 - .165), h - 1.2))
        d2 = np.maximum(d2, .95 - y)
        d2 = np.maximum(d2, np.abs(p[:, 0]) - .2)
        if fem:
            d2 = np.minimum(d2, np.maximum(ev(p) - .017, np.maximum(y - 1.335, .95 - y)))
        k = .03
        g = np.clip(.5 + .5 * (d2 - d1) / k, 0, 1)
        return d2 + (d1 - d2) * g - k * g * (1 - g)
    f.ajoute((robe, np.array((-.25, bas - .06, -.22)), np.array((.25, 1.52, .22))), f1, 0, lustre=.05)
    # touffes au bord et à l'épaule
    for i in range(120):
        a = r.uniform(-np.pi, np.pi)
        y = bas + r.uniform(.0, .30) ** 1.0
        jupe = np.clip((.95 - y) / .33, 0, 1)
        q = np.array([np.sin(a) * (.150 + .062 * jupe), y, np.cos(a) * (.118 + .075 * jupe) - .004])
        d = np.array([np.sin(a), 0, np.cos(a)])
        l = r.uniform(.035, .065)
        f.ajoute(meche([q + (0, .012, 0), q + d * .010 + (0, -l * .5, 0), q + d * .013 + (r.uniform(-.008, .008), -l, 0)], .0135, .002),
                 _mel(f1, f2, r.uniform(0, .9)), .008, lustre=.08)
    for i in range(34):
        u = i / 34 * 2 * np.pi
        q = np.array([.135 + .03 * np.cos(u * 2 + 1), 1.445 + r.uniform(-.02, .02), -.02 + .085 * np.sin(u)])
        d = _u(q - (.10, 1.36, -.02))
        f.ajoute(meche([q, q + d * .022 + (0, .0, 0), q + d * .035 + (r.uniform(-.01, .01), -.028, 0)], .0145, .002), _mel(f1, f2, r.uniform(0, .8)), .008)
    # le poil : de petites touffes couchées sur toute la peau
    n = 0
    while n < 520:
        q = np.array([r.uniform(-.23, .23), r.uniform(bas + .03, 1.44), r.uniform(-.2, .2)])
        for _ in range(3):
            e = np.eye(3) * .004
            h = robe(np.vstack([q[None], q + e]))
            gr = (h[1:] - h[0]) / .004
            q = q - gr * h[0]
        nor = _u(gr)
        n += 1
        if abs(robe(q[None])[0]) > .003 or np.hypot(q[0] / .15, q[2] / .12) < .75:
            continue
        l = r.uniform(.022, .040)
        bz = _u(np.array([r.uniform(-.25, .25), -1, 0]) - nor * (np.array([0, -1, 0]) @ nor))
        f.ajoute(meche([q - nor * .004, q + nor * .005 + bz * l * .5, q + nor * .002 + bz * l], .0075, .0015), _mel(f1, f2, r.uniform(-.25, .9)), .004, lustre=.06)
    # ceinture de cuir tressé et sa bourse
    for k in range(2):
        pts = [np.array([np.sin(a) * .158, .972 + k * .017 + .004 * np.sin(a * 14 + k * 3.1), np.cos(a) * .128 - .004]) for a in np.linspace(0, 2 * np.pi, 41)]
        f.ajoute(meche(pts, .0092, .0092), cu, .003, lustre=.35)
    f.ajoute(oeuf((-.125, .905, .098), (.036, .05, .028), (0, -40, 0)), cu, .006, lustre=.3)
    f.ajoute(fuseau((-.150, .945, .085), (-.10, .945, .115), .010, .010), "8a6a45", .004)
    f.ajoute(meche([(.02, .975, .135), (.028, .93, .143), (.024, .885, .150)], .006, .0035), cu, .004)
    f.ajoute(meche([(.03, .975, .134), (.045, .94, .143), (.052, .90, .149)], .006, .0035), cu, .004)
    return f


def _nuances(m, graine, force=.10, haut=.0):
    b = nuage(m["v"], 14, graine)
    m["c"] = np.clip(m["c"] * (1 + force * b)[:, None], 0, 1)
    return m


def construire(t, detail=1.0):
    noms, par, pos, seg = squelette()
    if t["femme"]:
        pass
    rang = {n: i for i, n in enumerate(noms)}
    out = []
    tr = lambda n: int(n * detail)
    m = corps(t).maille(.0062, tr(15000))
    # chaque membre ne suit que ses os
    x = m["v"]
    d = m
    poids(d, seg, None, .05)
    for c, s in (("g", 1), ("d", -1)):
        bras = [rang[f"{n}.{c}"] for n in ("bras", "avant", "main")] + [rang["torse"]]
        zone = (s * x[:, 0] > .15) & (x[:, 1] > .84) & (x[:, 1] + (s * x[:, 0] - .17) * 1.12 > .98)
        sub = {k: d[k][zone] for k in ("v",)}
        poids(sub, seg, bras, .045)
        d["j"][zone], d["w"][zone] = sub["j"], sub["w"]
        jamb = [rang[f"{n}.{c}"] for n in ("cuisse", "tibia", "pied", "orteils")] + [rang["bassin"]]
        zone = (s * x[:, 0] > 0) & (x[:, 1] < .93) & (s * x[:, 0] < .24) & ~((s * x[:, 0] > .3))
        sub = {"v": x[zone]}
        poids(sub, seg, jamb, .05)
        d["j"][zone], d["w"][zone] = sub["j"], sub["w"]
    # le corps caché par le vêtement est retiré : il ne perce jamais
    bras_ = (np.abs(x[:, 0]) > .15) & (np.abs(x[:, 0]) * 1.12 + x[:, 1] > 1.17)
    hb = _u((-.62, .78, 0))
    couvert = (x[:, 1] > .71) & (x[:, 1] < .965)
    couvert |= (x[:, 1] >= .965) & (x[:, 1] < (1.30 if t["femme"] else 1.5)) & ((x @ hb < (1.165 if t["femme"] else 1.105) - .165 - .02) | (bool(t["femme"]) & (x[:, 1] < 1.31)))
    couvert &= ~bras_
    m["f"] = m["f"][~couvert[m["f"]].all(1)]
    out.append(_nuances(m, 1))
    h = visage(t, tete(t).maille(.0033, tr(11000)))
    attache(h, rang["tete"])
    y = h["v"][:, 1]
    k = np.clip((TETE[1] - .075 - y) / .05, 0, 1)
    h["j"][:, 1], h["w"][:, 1], h["w"][:, 0] = rang["cou"], k, 1 - k
    out.append(_nuances(h, 2, .06))
    for e in yeux(t):
        out.append(attache(e, rang["tete"]))
    c = poils(t).maille(.0036, tr(17000))
    out.append(attache(_nuances(c, 4, .22), rang["tete"]))
    r = peau_de_bete(t).maille(.0056, tr(17000))
    # la jupe suit les cuisses à moitié, pour ne jamais les laisser passer au travers
    poids(r, seg, [rang[n] for n in ("bassin", "ventre", "torse")], .05)
    lisse = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    b, e = lisse((.955 - r["v"][:, 1]) / .09), lisse((.90 - r["v"][:, 1]) / .13)
    g = lisse(.5 + r["v"][:, 0] / .13)
    w5 = np.stack([1 - b, b * (1 - e) * g, b * (1 - e) * (1 - g), b * e * g, b * e * (1 - g)], 1)
    k5 = np.argsort(-w5, axis=1)[:, :4]
    j2 = np.array([rang[n] for n in ("bassin", "pli.g", "pli.d", "cuisse.g", "cuisse.d")])[k5]
    w2 = np.take_along_axis(w5, k5, 1)
    w2 /= w2.sum(1, keepdims=True)
    zone = r["v"][:, 1] < .955
    r["j"][zone], r["w"][zone] = j2[zone], w2[zone]
    out.append(_nuances(r, 6, .28))
    m = assemble(*out)
    os = [(n, par[n], pos[n] - (pos[par[n]] if par[n] else 0)) for n in noms]
    return m, os


FEMME = dict(HOMME, barbe=0, femme=1, muscle=.8, peau="bd8258", peau2="9f6142", levre="ad5a4e", poil="3a2014", poil2="6e4426", fourrure="5e3f2c", fourrure2="2e1d15", iris="46602f")
