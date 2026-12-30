"""Ce qu'on porte sur la tête (et la cuirasse des soldats) après la préhistoire. python coiffes.py dossier [coiffe…]
-> habit_<id>_<qui>.glb, comme habits.py. Les noms sont ceux de data/coiffes.json."""
import sys
from habits import *
import habits
from humain import _u, _lisse, _membres, _nuances, _mel, _garde
from habits_epoques import Tailleur, etoffe, UNI, LAINE

H = lambda x, y, z: TETE + np.array((x, y, z), float)


def revolution(prof, ep, ex=.97, ez=1.05, penche=0., bosse=None):
    """Un profil (rayon, hauteur) tourné autour de la tête ; ep : demi-épaisseur ; bosse(a, h) : ce qui déforme le rayon."""
    q = np.array(prof, float)
    a, b = q[:-1], q[1:]
    d = b - a
    l = np.maximum((d ** 2).sum(1), 1e-12)

    def f(p):
        x, y, z = p[:, 0] / ex, p[:, 1] - TETE[1], (p[:, 2] - TETE[2] + .024) / ez
        y = y - z * np.tan(np.radians(penche))
        r = np.hypot(x, z)
        if bosse is not None:
            r = r - bosse(np.arctan2(x, z), y)
        s = np.stack([r, y], 1)[:, None]
        t = np.clip(((s - a) * d).sum(2) / l, 0, 1)[..., None]
        return np.sqrt(((s - a - d * t) ** 2).sum(2)).min(1) - ep
    R, Y0, Y1 = q[:, 0].max() * 1.12 + ep, q[:, 1].min() - ep - .05, q[:, 1].max() + ep + .05
    return f, H(-R, Y0, -.024 - R * 1.06), H(R, Y1, -.024 + R * 1.06)


def anneau(r, y, e, n=49, ez=1.05, onde=0.):
    return meche([H(np.sin(a) * r * .97, y + onde * np.sin(a * 6), np.cos(a) * r * ez - .024) for a in np.linspace(0, 2 * np.pi, n)], e, e)


def dome(r, y0, y1, n=12, plat=2.):
    """Le profil d'une calotte : du bord jusqu'au sommet."""
    return [(r * np.cos(u) ** (2 / plat), y0 + (y1 - y0) * np.sin(u) ** (2 / plat)) for u in np.linspace(0, np.pi / 2, n)]


def pose(F, rang, pos, tri=7000, pas=.0036, nu=.06):
    return [fini(F, rang, pos, pas, tri, 61, mode="tete", tag=0., nu=nu)]


def bonnet_laine(t, rang, pos):
    F, r = Forme(), np.random.default_rng(3)
    cotes = lambda a, y: .0030 * np.sin(a * 26)
    F.ajoute(revolution(dome(.122, .050, .182, plat=2.1), .008, bosse=cotes), "7d6a52", 0, lustre=.05)
    F.ajoute(revolution([(.129, .030), (.131, .050), (.128, .070)], .0115, bosse=lambda a, y: .0036 * np.sin(a * 34)), "d6cab0", .002, lustre=.05)
    for k in range(60):
        d = _u(r.normal(0, 1, 3) + (0, .5, 0))
        F.ajoute(meche([H(0, .192, -.024), H(0, .192, -.024) + d * .022], .0052, .0030), _mel("7d6a52", "d6cab0", r.uniform(0, 1)), .003, lustre=.05)
    return pose(F, rang, pos)


def petase(t, rang, pos):
    F = Forme()
    F.ajoute(revolution(dome(.120, .040, .155, plat=2.4) , .0075), "a2977c", 0, lustre=.06)
    F.ajoute(revolution([(.118, .040), (.150, .036), (.190, .030), (.215, .022)], .0068, bosse=lambda a, y: -.008 * np.cos(2 * a)), "a2977c", .012, lustre=.06)
    F.ajoute(anneau(.1255, .050, .0068), "9a3a2c", .002)
    for s in (-1, 1):
        F.ajoute(meche([H(s * .115, .036, -.02), H(s * .098, -.05, .015), H(s * .045, -.118, .055), H(0, -.128, .062)], .0032, .0032), "6b4327", .002)
    return pose(F, rang, pos)


def chapeau_feutre(t, rang, pos):
    F = Forme()

    def creux(a, y):                                                      # pincé devant, fendu dessus
        k = np.clip((y - .08) / .06, 0, 1)
        return -.016 * k * np.exp(-((np.abs(a) - .55) / .35) ** 2)
    c0 = revolution([(.120, .040), (.121, .075), (.117, .120), (.107, .160), (.085, .172), (.045, .160), (0., .150)], .0065, bosse=creux)
    F.ajoute(c0, "54423a", 0, lustre=.10)
    F.ajoute(revolution([(.120, .040), (.140, .036), (.163, .034), (.180, .038)], .0058, bosse=lambda a, y: -.006 * np.cos(2 * a), penche=-5), "54423a", .008, lustre=.10)
    F.ajoute(revolution([(.1255, .046), (.1255, .068)], .0040), "221b19", .001, lustre=.30)
    F.ajoute(oeuf(H(.122, .058, -.018), (.008, .014, .018)), "221b19", .002, lustre=.30)
    return pose(F, rang, pos)


def haut_de_forme(t, rang, pos):
    F = Forme()
    F.ajoute(revolution([(.119, .038), (.116, .110), (.120, .180), (.126, .215), (.120, .220), (.0, .222)], .0062), "1e2026", 0, lustre=.55)
    F.ajoute(revolution([(.119, .038), (.140, .035), (.162, .037), (.172, .046)], .0055, bosse=lambda a, y: -.010 * np.cos(2 * a)), "1e2026", .006, lustre=.55)
    F.ajoute(revolution([(.1235, .046), (.1225, .078)], .0042), "6e2424", .001, lustre=.35)
    return pose(F, rang, pos)


def _capuche(t, rang, pos, drap, bord, queue):
    """Le capuchon et sa pèlerine ; pour le chaperon, sa cornette pend derrière."""
    P, F = Tailleur(t, rang, pos), Forme()
    ev = P.P.ev
    f0 = oeuf(H(0, .030, -.030), (.132, .150, .150))[0]
    cou = fuseau(H(0, -.05, -.02), H(0, -.19, -.022), .108, .125)[0]

    def f(p):
        q = p - TETE
        a = np.arctan2(q[:, 0], q[:, 2] + .02)
        h = np.minimum(f0(p), cou(p))
        h = np.where(q[:, 1] > .10, np.minimum(h, np.linalg.norm((p - H(0, .165, -.060)) / (1, 1.1, 1.3), axis=1) - .040), h)
        pl = .004 * np.sin(q[:, 1] * 70 + nuage(p, 8, 2) * 5)
        h = np.abs(h - pl) - .0085
        # la pèlerine épouse les épaules
        k = np.clip((1.47 - p[:, 1]) / .15, 0, 1)
        g = np.abs(ev(p) - .050 - .006 * np.sin(a * 9) * k) - .0085
        l, _ = long_bras(p)
        g = np.maximum(g, np.where(habits.est_bras(p), l - .105, 1.315 + .012 * np.sin(a * 9) - p[:, 1]))
        g = np.maximum(g, p[:, 1] - 1.49)
        s = np.clip(.5 + .5 * (h - g) / .03, 0, 1)
        h = h + (g - h) * s - .03 * s * (1 - s)
        h = np.maximum(h, np.where(p[:, 1] < 1.44, .0 - (g - .004), -9) * 0 - 9)
        # l'ouverture du visage
        ouv = np.sqrt((q[:, 0] / .094) ** 2 + ((q[:, 1] - .004) / .112) ** 2) - 1
        return np.maximum(h, np.where(q[:, 2] > .015, -ouv * .09, -9))
    F.ajoute((f, np.array((-.33, 1.25, -.24)), np.array((.33, 1.86, .24))), "a9a294", 0, lustre=.05)
    if queue:
        F.ajoute(meche([H(0, .150, -.150), H(.010, .090, -.215), H(.022, -.050, -.222), H(.030, -.190, -.205)], .024, .011), "a9a294", .02, lustre=.05)
    m = fini(F, rang, pos, .0056, 10500, 62, mode="corps", tag=0., nu=.06)
    v = m["v"]                                                            # la capuche suit la tête, la pèlerine les épaules
    w = np.zeros((len(v), len(rang)))
    for k in range(m["j"].shape[1]):
        np.add.at(w, (np.arange(len(v)), m["j"][:, k]), m["w"][:, k])
    b = _lisse((v[:, 1] - 1.455) / .10)
    t_ = np.zeros_like(w)
    t_[:, rang["tete"]] = 1
    _garde(m, w * (1 - b)[:, None] + t_ * b[:, None])
    m["c"] = np.clip(m["c"] / rgb("a9a294") * rgb(drap), 0, 1)
    G = Forme()
    G.ajoute(meche([H(np.sin(a) * .097, .004 + np.cos(a) * .115, .070 + .030 * np.cos(a * 2) - .012 * np.sin(a) ** 2) for a in np.linspace(0, 2 * np.pi, 41)], .0090, .0090), bord, .002, lustre=.05)
    return [m, fini(G, rang, pos, .0040, 1800, 63, mode="tete", tag=0., nu=.05)]


def chaperon(t, rang, pos):
    return _capuche(t, rang, pos, "8c3128", "d9ccb2", True)


def capuchon(t, rang, pos):
    return _capuche(t, rang, pos, "3a4356", "8d96a6", False)


def chapka(t, rang, pos):
    F, r = Forme(), np.random.default_rng(3)
    F.ajoute(revolution(dome(.122, .045, .178, plat=2.3), .010), "8a5630", 0, lustre=.15)
    P = Patron.__new__(Patron)
    P.r = r
    c1, c2 = "8a6644", "553a24"
    for y, n in ((.050, 260), (.080, 240)):
        P.bordure(F, None, [H(np.sin(a) * .132, y, np.cos(a) * .143 - .024) for a in np.linspace(0, 2 * np.pi, 29)], c1, c2, n, (.020, .036), .019, lambda q: (q - TETE) * (6, 0, 6))
    for s in (-1, 1):
        F.ajoute(oeuf(H(s * .124, -.040, -.018), (.018, .085, .048), (0, 0, s * 5)), c2, .012, lustre=.05)
        P.bordure(F, None, [H(s * .134, y, -.018 + .022 * np.sin(y * 50)) for y in np.linspace(.03, -.12, 8)], c1, c2, 130, (.018, .034), .015, lambda q: (q - TETE) * (6, -3, 1))
    return [poil_peint(fini(F, rang, pos, .0044, 10000, 64, mode="tete"))]


def lunettes(t, rang, pos):
    F = Forme()
    for s in (-1, 1):
        o = H(s * .0360, .0060, .1130)
        F.ajoute(meche([o + (np.sin(a) * .0225, np.cos(a) * .0205, -.004 * abs(np.sin(a)) * (np.sin(a) * s > 0)) for a in np.linspace(0, 2 * np.pi, 25)], .0026, .0026), "4a2f1d", .001, lustre=.6)
        F.ajoute(meche([o + (s * .0225, .002, -.004), H(s * .086, .012, .070), H(s * .1010, .012, .010), H(s * .1020, .004, -.022), H(s * .0990, -.014, -.030)], .0024, .0022), "4a2f1d", .001, lustre=.6)
    F.ajoute(meche([H(-.0140, .010, .1145), H(0, .0145, .1200), H(.0140, .010, .1145)], .0024, .0024), "4a2f1d", .001, lustre=.6)
    return pose(F, rang, pos, 2600, .0018, 0.)


def couronne(t, rang, pos):
    F = Forme()
    F.ajoute(revolution([(.127, .058), (.128, .088)], .0042), "c89a3c", 0, lustre=.85)
    for y in (.056, .090):
        F.ajoute(anneau(.1285, y, .0050), "dcb455", .001, lustre=.9)
    for k in range(8):
        a = k * np.pi / 4
        o = lambda dy, dr=0: H(np.sin(a) * (.128 + dr) * .97, dy, np.cos(a) * (.128 + dr) * 1.05 - .024)
        T = _u((np.cos(a), 0, -np.sin(a)))
        F.ajoute(fuseau(o(.090), o(.125, .004), .0085, .0055), "c89a3c", .004, lustre=.85)
        for s in (-1, 1):
            F.ajoute(meche([o(.116, .003), o(.126, .004) + T * s * .012, o(.119, .005) + T * s * .019], .0056, .0040), "c89a3c", .003, lustre=.85)
        F.ajoute(boule(o(.136, .005), .0078), "dcb455", .001, lustre=.9)
        F.ajoute(oeuf(o(.073, .005), (.0080, .0085, .0080)), ("a01f2c", "1f4f9c")[k % 2], .0005, lustre=1.)
        b = a + np.pi / 8
        F.ajoute(boule(H(np.sin(b) * .131 * .97, .073, np.cos(b) * .131 * 1.05 - .024), .0046), "efe9da", .0005, lustre=.9)
    return pose(F, rang, pos, 9000, .0024, .02)


def _casque(F, c1, c2, pointe=True):
    F.ajoute(revolution(dome(.131, .036, .182, plat=2.0), .0055), c1, 0, lustre=.8)
    F.ajoute(revolution([(.133, .030), (.134, .052)], .0055), c2, .001, lustre=.85)
    for s in (-1, 1):                                                     # les joues
        f = oeuf(H(s * .104, -.048, .036), (.0085, .062, .034), (0, s * -16, s * 9))
        F.ajoute(f, c1, .003, lustre=.75)
        F.ajoute(boule(H(s * .128, .018, .020), .0070), c2, .001, lustre=.85)
    F.ajoute(revolution([(.128, .030), (.140, -.004), (.156, -.030)], .0050, bosse=lambda a, y: np.where(np.abs(a) < 2.0, -.9, 0.) * 1.), c1, .003, lustre=.75)
    for k in range(10):
        a = (k + .5) * np.pi / 5
        F.ajoute(boule(H(np.sin(a) * .138 * .97, .041, np.cos(a) * .138 * 1.05 - .024), .0040), c2, .0005, lustre=.9)
    if pointe:
        F.ajoute(fuseau(H(0, .180, -.024), H(0, .208, -.024), .014, .007), c2, .006, lustre=.85).ajoute(boule(H(0, .216, -.024), .0115), c2, .001, lustre=.9)


def casque_bronze(t, rang, pos):
    F = Forme()
    _casque(F, "b98a3c", "d9ae56")
    return pose(F, rang, pos, 8500, .0032, .04)


def casque_fer(t, rang, pos):
    F, r = Forme(), np.random.default_rng(6)
    _casque(F, "8d929a", "c19a4a", False)
    o = lambda a, R: H(0, .036 + np.sin(a) * R * 1.06, np.cos(a) * R * 1.05 - .024)
    F.ajoute(meche([o(a, .146) for a in np.linspace(.35, 2.9, 21)], .0085, .0085), "c19a4a", .002, lustre=.8)
    for i in range(260):                                                  # le cimier de crin
        a = r.uniform(.33, 2.95)
        x = r.uniform(-.010, .010)
        p = o(a, .150) + (x, 0, 0)
        q = o(a + .10, .205 + r.uniform(-.010, .008)) + (x * 2.4, 0, 0)
        F.ajoute(meche([p, (p + q) / 2, q], .0056, .0022), _mel("8e1f22", "c23a30", r.uniform(0, 1)), .003, lustre=.15)
    return pose(F, rang, pos, 12000, .0036, .05)


def _panache(n, rang, pos):
    """Les plumes des vétérans : une, un cimier court, un grand cimier."""
    F, r = Forme(), np.random.default_rng(n)
    _casque(F, "8d929a", "c19a4a", n == 1)
    c1, c2 = "c8d0e4", "8fa0cc"

    def plume(p, d, L, l=.013):
        d = _u(d)
        cote = _u(np.cross(d, (0, .2, 1)))
        dos = _u(np.cross(cote, d))
        axe = [p + d * L * u - dos * L * .35 * u * u for u in np.linspace(0, 1, 9)]
        F.ajoute(meche(axe, .0024, .0012), "efeade", .001)
        for k in range(1, 9):
            for s in (-1, 1):
                for e in (.0, .5):
                    b = axe[k - 1] + (axe[k] - axe[k - 1]) * e
                    w = l * np.sin(np.pi * min(1, (k + e) / 9 + .12)) ** .6
                    F.ajoute(meche([b, b + cote * s * w * .7 + d * L * .05, b + cote * s * w + d * L * .11], .0044, .0018), _mel(c1, c2, r.uniform(0, 1)), .002, lustre=.12)
    if n == 1:
        for s in (-1, 1):
            plume(H(s * .126, .06, -.02), (s * .28, 1, -.25), .17)
    else:
        m = 9 if n == 2 else 15
        for i in range(m):
            a = np.linspace(.75 if n == 2 else .45, 2.5 if n == 2 else 3.0, m)[i]
            p = H(0, .036 + np.sin(a) * .150, np.cos(a) * .150 - .024)
            plume(p, (r.uniform(-.12, .12), np.sin(a) * 1.0 + .1, np.cos(a) - .25), .105 if n == 2 else .155, .014)
        F.ajoute(meche([H(0, .036 + np.sin(a) * .150, np.cos(a) * .152 - .024) for a in np.linspace(.4, 3.0, 21)], .0095, .0095), "c19a4a", .002, lustre=.8)
    return pose(F, rang, pos, 13000, .0034, .05)


def panache_1(t, rang, pos):
    return _panache(1, rang, pos)


def panache_2(t, rang, pos):
    return _panache(2, rang, pos)


def panache_3(t, rang, pos):
    return _panache(3, rang, pos)


def _cuirasse(t, rang, pos, c, bord, metal):
    T = Tailleur(t, rang, pos)
    ev = T.P.nu if metal else T.P.ev

    def f(p):
        q = p[:, 1]
        h = ev(p) - .040
        r = np.sqrt((p[:, 0] / .185) ** 2 + ((p[:, 2] + .006) / .150) ** 2)
        h = np.maximum(np.minimum(h, (r - 1) * .13), -9)
        trou = .098 - np.hypot(p[:, 0], p[:, 2] + .012)
        bras_ = .115 - np.sqrt((p[:, 1] - 1.365) ** 2 + (p[:, 2] + .01) ** 2)
        h = np.maximum(h, np.where(np.abs(p[:, 0]) > .135, np.maximum(bras_, np.abs(p[:, 0]) - .205), -9))
        h = np.maximum(h, np.where(q > 1.36, trou, -9))
        return np.maximum(h, np.maximum(q - 1.475, .925 - q - .02 * np.cos(np.arctan2(p[:, 0], p[:, 2]) * 2)))
    g = (f, np.array((-.24, .88, -.22)), np.array((.24, 1.50, .24)))
    F = Forme().ajoute(g, c, 0, lustre=.75 if metal else .28)
    borne = lambda p: np.where(p[:, 1] < .985, np.maximum(.90 - p[:, 1], p[:, 1] - .958 - .02 * -np.cos(np.arctan2(p[:, 0], p[:, 2]) * 2)), 1.)
    F.ajoute(T.plaque(g, borne, .0050), bord, .001, lustre=.8 if metal else .3)
    if metal:
        for s in (-1, 1):
            F.ajoute(T.ligne(g, [(s * .02, 1.25, .2), (s * .075, 1.235, .2), (s * .125, 1.265, .15), (s * .13, 1.31, .15)], .0045, .001), bord, .004, lustre=.8)
        F.ajoute(T.ligne(g, [(0, y, .2) for y in np.linspace(1.36, 1.0, 9)], .0042, .001), bord, .004, lustre=.8)
    else:
        for y in (1.05, 1.13, 1.21, 1.29):                                    # des bandes de cuir rivetées
            F.ajoute(T.plaque(g, lambda p, y=y: np.where(np.abs(p[:, 0]) > .20, 1., np.abs(p[:, 1] - y) - .030), .0050, .001), _mel(c, bord, .5 * ((y * 100) % 2 > 1)), .001, lustre=.3)
            for s in (-1, 1):
                T.bouton(F, g, (s * .06, y, .2), "a8894c", .0070, .8)
                T.bouton(F, g, (s * .12, y, .16), "a8894c", .0070, .8)
    for s in (-1, 1):
        F.ajoute(oeuf((s * .098, 1.472, -.01), (.034, .012, .075), (0, 0, s * -18)), bord, .006, lustre=.7 if metal else .3)
    m = fini(F, rang, pos, .0058, 7500, 65, mode="corps", tag=0., nu=.06)
    v = m["v"]                                                            # rigide : elle suit le torse, jamais les bras
    w = np.zeros((len(v), len(rang)))
    q = _lisse((v[:, 1] - 1.00) / .14)
    w[:, rang["torse"]], w[:, rang["ventre"]] = q, 1 - q
    _garde(m, w)
    return [m]


def cuirasse_bronze(t, rang, pos):
    return _cuirasse(t, rang, pos, "b98a3c", "d9ae56", True)


def cuirasse_cuir(t, rang, pos):
    return _cuirasse(t, rang, pos, "6b4327", "4a2d1b", False)


habits.HABITS = {f.__name__: f for f in (bonnet_laine, petase, chapeau_feutre, haut_de_forme, chaperon, capuchon, chapka, lunettes, couronne, casque_bronze, casque_fer, panache_1, panache_2, panache_3, cuirasse_bronze, cuirasse_cuir)}
ENFANT = ("bonnet_laine", "petase", "chaperon", "capuchon", "chapka", "lunettes", "couronne")

if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(habits.HABITS)
    qui = os.environ.get("QUI", "homme,femme,enfant").split(",")
    with Pool(int(os.environ.get("N", 4))) as p:
        for r in p.imap_unordered(habits.un, [(n, q, d) for n in noms for q in qui if q != "enfant" or n in ENFANT], 1):
            print(*r, flush=True)
