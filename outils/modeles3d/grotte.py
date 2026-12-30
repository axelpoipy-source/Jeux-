"""Ce qu'on trouve sous terre, en 3D : concrétions, parois peintes, puits de jour. python grotte.py dossier [noms]"""
from prehistoire import *
from prehistoire import _r, un as un_
from argile import _v
from nature import _u, _teinte, _sol, _mousse
from flore import allege, fougere
from roches import pan, finir

CALCITE = ("73624b", "bfae92")


def cierge(F, x, z, h, r, graine, haut=0.):
    """Une stalagmite : un cône qui coule, bague après bague ; haut : la stalactite qui lui répond."""
    g = _r(graine)
    c = "d8c8ae"
    n = max(3, int(h / .16))
    dx, dz = g.uniform(-.05, .05, 2)
    q = []
    for i in range(n + 1):
        t = i / n
        q.append((x + dx * t + .012 * np.sin(i * 2.1), -.05 + h * t, z + dz * t + .012 * np.cos(i * 1.7), r * (1 - t) ** .72 * (1 + .10 * np.sin(i * 2.6 + graine)) + .018))
    for a, b in zip(q, q[1:]):
        F.ajoute(fuseau(a[:3], b[:3], a[3], b[3]), c, .035)
    if haut:
        F.ajoute(fuseau((x + dx, haut, z + dz), (x + dx, haut - (haut - h) * .75, z + dz), r * .8, .022), c, .04)


def coule(F, L, graine, pas, tri):
    """La calcite : des bagues fines, claires en haut des bourrelets, un éclat mouillé."""
    def relief(p):
        y = p[:, 1] * 11 + 1.6 * nuage(p, 1.8, graine)
        a = np.arctan2(p[:, 2], p[:, 0])
        return .016 * np.abs(np.sin(y)) ** .6 + .010 * np.sin(a * 13 + 3 * nuage(p, 2.5, graine + 3)) + .02 * nuage(p, 3, graine + 1)
    m = F.maille(pas, tri, relief)
    _teinte(m, *CALCITE, 1.6, graine, .55)
    p = m["v"]
    y = p[:, 1] * 11 + 1.6 * nuage(p, 1.8, graine)
    m["c"] *= (.74 + .34 * np.abs(np.sin(y)) ** .5)[:, None]
    m["c"] += (rgb("b27a48") - m["c"]) * (.55 * np.clip(nuage(p * (1, .25, 1), 2.4, graine + 7) * 2.2 - .5, 0, 1))[:, None]
    m["g"][:] = .55 + .25 * np.clip(nuage(p, 3, graine + 4), 0, 1)
    return allege(_sol(m), [tri, tri // 4, 260][L])


def petites(L, graine=1):
    g = _r(graine)
    F = Forme()
    F.ajoute(oeuf((0, -.03, 0), (.50, .10, .38)), "c9b89c", .05)
    for i in range(6):
        a = i * 2.4 + graine
        d = .10 + .30 * np.sqrt(i / 6)
        cierge(F, np.cos(a) * d, np.sin(a) * d * .8, g.uniform(.18, .58) * (1.25 if i == 0 else .8), g.uniform(.05, .10), graine * 7 + i)
    return coule(F, L, graine, .022, 5200)


def grande(L, graine=1, h=2.0):
    g = _r(graine)
    F = Forme()
    F.ajoute(oeuf((0, -.05, 0), (.62, .22, .50)), "c9b89c", .10)
    cierge(F, 0, 0, h, .27, graine)
    for i in range(2 + graine % 3):
        a = i * 2.3 + graine
        cierge(F, np.cos(a) * .36, np.sin(a) * .28, h * g.uniform(.28, .62), g.uniform(.10, .17), graine * 5 + i)
    return coule(F, L, graine, .03, 6400)


def colonne(L, graine=1, haut=3.5):
    """Une stalagmite et sa stalactite se sont rejointes."""
    g = _r(graine)
    F = Forme()
    c = "d8c8ae"
    F.ajoute(oeuf((0, -.05, 0), (.85, .30, .70)), c, .14)
    for i in range(7):
        a = i * 2.4 + graine
        d = 0 if i == 0 else g.uniform(.12, .30)
        x, z, r = np.cos(a) * d, np.sin(a) * d * .85, g.uniform(.10, .17) + (.14 if i == 0 else 0)
        q = [(x * (1 + .5 * abs(t - .5)), haut * t, z * (1 + .5 * abs(t - .5)), r * (.72 + 1.6 * (t - .5) ** 2 * 1.3)) for t in np.linspace(0, 1, 7)]
        for a_, b_ in zip(q, q[1:]):
            F.ajoute(fuseau(a_[:3], b_[:3], a_[3], b_[3]), c, .06)
    for i in range(3):
        a = i * 2.1 + graine * 2
        cierge(F, np.cos(a) * .62, np.sin(a) * .5, g.uniform(.35, .95), .13, graine * 9 + i)
    m = coule(F, L, graine, .038, 8200)
    m["c"] *= (1 - .97 * np.clip((m["v"][:, 1] - 1.7) / 1.6, 0, 1))[:, None]          # sa tête se perd dans le noir
    m["g"] *= 1 - np.clip((m["v"][:, 1] - 1.5) / 1.4, 0, 1)
    return m


# ------------------------------------------------------------------ parois
def _seg(q, a, b, ra, rb):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(q - a - t[:, None] * (b - a), axis=1) - (ra + (rb - ra) * t)


# corps, encolure, tête, pattes, queue : (de, à, épaisseur au départ, à l'arrivée), longueur de bête 1
BETES = {
    "aurochs": [((-.34, .02), (.02, .05), .150, .150), ((.02, .05), (.26, .08), .155, .185), ((.24, .12), (.46, .10), .13, .085), ((.46, .10), (.60, -.06), .072, .042),
                ((-.38, -.04), (-.40, -.24), .075, .034), ((-.40, -.24), (-.42, -.44), .030, .020), ((-.26, -.06), (-.22, -.26), .065, .030), ((-.22, -.26), (-.24, -.44), .028, .020),
                ((.18, -.06), (.16, -.28), .070, .030), ((.16, -.28), (.14, -.46), .026, .018), ((.28, -.06), (.36, -.26), .065, .028), ((.36, -.26), (.30, -.42), .024, .018),
                ((-.46, .08), (-.56, -.10), .022, .014), ((-.56, -.10), (-.55, -.26), .012, .020),
                ((.46, .18), (.56, .30), .020, .014), ((.56, .30), (.70, .30), .014, .006), ((.42, .18), (.44, .32), .018, .012), ((.44, .32), (.56, .40), .012, .005)],
    "cheval": [((-.32, .04), (.04, .00), .135, .135), ((.04, .00), (.22, .05), .135, .130), ((.22, .10), (.40, .30), .10, .058), ((.40, .30), (.55, .20), .056, .032),
               ((.20, .20), (.38, .37), .035, .022), ((-.36, .00), (-.38, -.22), .070, .028), ((-.38, -.22), (-.44, -.42), .024, .018), ((-.24, -.04), (-.18, -.24), .055, .026), ((-.18, -.24), (-.22, -.42), .022, .017),
               ((.18, -.04), (.20, -.26), .055, .024), ((.20, -.26), (.14, -.42), .020, .017), ((.26, -.02), (.42, -.18), .050, .024), ((.42, -.18), (.40, -.36), .020, .016),
               ((-.44, .08), (-.60, -.06), .026, .034), ((-.60, -.06), (-.62, -.22), .032, .010)],
    "cerf": [((-.30, .00), (.04, .00), .115, .115), ((.04, .00), (.20, .03), .115, .115), ((.20, .06), (.34, .28), .080, .048), ((.34, .28), (.48, .24), .046, .024),
             ((-.34, -.04), (-.34, -.24), .055, .022), ((-.34, -.24), (-.40, -.44), .018, .013), ((-.24, -.04), (-.20, -.26), .045, .020), ((-.20, -.26), (-.24, -.44), .017, .013),
             ((.14, -.04), (.14, -.26), .045, .019), ((.14, -.26), (.10, -.44), .016, .012), ((.22, -.02), (.32, -.22), .042, .018), ((.32, -.22), (.28, -.40), .015, .012), ((-.40, .05), (-.45, -.04), .022, .012),
             ((.33, .32), (.26, .48), .013, .010), ((.26, .48), (.30, .66), .010, .006), ((.29, .42), (.42, .52), .010, .005), ((.26, .50), (.14, .58), .009, .005), ((.28, .57), (.40, .66), .008, .004),
             ((.36, .32), (.44, .46), .012, .009), ((.44, .46), (.52, .64), .009, .005), ((.41, .41), (.55, .47), .008, .004)],
}
OCRE, ROUGE, NOIR, JAUNE = "9c4a22", "7a2517", "241c18", "b07a34"


def paroi(L, graine=1, betes=(), mains=(), points=()):
    """Un pan lisse contre la roche ; dessus, ce que d'autres y ont laissé."""
    pas = [.016, .05, .16][L]
    W, H = 1.28, 2.05
    xs, ys = np.arange(-W, W + pas, pas), np.arange(-.10, H + pas, pas)
    X, Y = np.meshgrid(xs, ys)
    p = np.stack([X.ravel(), Y.ravel(), np.zeros(X.size)], 1)
    bord = np.maximum(np.abs(p[:, 0]) / (W * (.90 + .13 * nuage(p * (0, 1, 0) + (graine, 0, np.sign(1) * 0), 1.7, graine))), (p[:, 1] - .1) / (H * (.92 + .10 * nuage(p * (1, 0, 0) + (0, graine, 0), 1.9, graine))))
    k = np.clip((bord - .72) / .30, 0, 1)
    z = .22 + .10 * nuage(p, .9, graine) + .022 * nuage(p, 4.5, graine + 2) - .75 * k ** 2.2
    v = p + np.stack([np.zeros(len(p)), np.zeros(len(p)), z], 1)
    n_ = len(xs)
    i = np.arange((len(ys) - 1) * n_).reshape(-1, n_)[:, :-1].ravel()
    f = np.concatenate([np.stack([i, i + 1, i + n_], 1), np.stack([i + 1, i + n_ + 1, i + n_], 1)])
    garde = np.max(bord[f], axis=1) < 1.06
    f = f[garde]
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros_like(v)
    for t in range(3):
        np.add.at(n, f[:, t], fn)
    n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    c = melange(["8f7856", "bda883", "d2c19d"], .5 + .5 * nuage(p, 1.3, graine + 4))
    c = c * (.80 + .30 * bruit(p, 9, graine + 5) * .5 + .12 * nuage(p, 22, graine))[:, None] * (1 - .45 * k ** 1.5)[:, None]
    q = p[:, :2]
    grain_ = np.clip(.80 + .55 * nuage(p, 13, graine + 6), .25, 1)              # le pigment a coulé dans les creux de la pierre

    def peindre(d, coul, net=.012, force=1.):
        a = np.clip(-d / net + .5, 0, 1) * grain_ * force
        c[:] = c + (rgb(coul) - c) * a[:, None]
    if L < 2:
        for quoi, x, y, e, sens, coul, trait in betes:
            s = (q - (x, y)) / e * (sens, 1)
            d = np.min([_seg(s, *a) for a in BETES[quoi]], axis=0) * e
            fond = np.clip((s[:, 1] + .22) * 3, .35, 1)                          # le ventre reste clair
            a = np.clip(-d / .012 + .5, 0, 1) * grain_ * .88 * fond
            c[:] = c + (rgb(coul) - c) * a[:, None]
            peindre(np.abs(d) - .007, trait, .010, .95)
        for x, y, e, tour_, coul in mains:                                       # la main posée, l'ocre soufflé autour
            t = np.radians(tour_)
            s = (q - (x, y)) @ np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]]) / e
            doigts = [_seg(s, (0, -.02), (0, .02), .045, .045), _seg(s, (0, -.05), (0, -.16), .030, .034)] + [_seg(s, (.052 * (j - 1.5) * .72, .03), (.052 * (j - 1.5) * 1.35, [.125, .155, .150, .115][j]), .014, .011) for j in range(4)] + [_seg(s, (-.035, -.01), (-.105, .055), .017, .012)]
            d = np.min(doigts, axis=0) * e
            halo = np.exp(-np.maximum(d, 0) / (.045 * e)) * np.clip(d / .008 + .5, 0, 1)
            a = np.clip(halo * (.75 + .7 * nuage(p, 30, graine + 8)), 0, .92)
            c[:] = c + (rgb(coul) - c) * a[:, None]
        for x, y, m_, coul in points:
            for j in range(m_):
                peindre(np.hypot(q[:, 0] - x - j * .062, q[:, 1] - y - .012 * np.sin(j * 1.9)) - .015, coul)
    m = {"v": v, "n": n, "f": f, "c": c, "g": np.full(len(v), .12), "ao": np.ones(len(v))}
    r = _r(graine)
    cailloux = [pierre((r.uniform(-1.1, 1.1), .05, .35 + r.uniform(0, .25)), (t_, t_ * .7, t_ * .9), min(2, L + 1), graine * 3 + j, ("8a7a62", "c8b796")) for j, t_ in enumerate(r.uniform(.05, .12, [6, 4, 0][L]))]
    return tout(m, *cailloux) if cailloux else m


def puits(L, graine=1):
    """Sous le trou de la voûte : la terre et les pierres tombées là, la mousse et les fougères qui ont trouvé le jour."""
    r = _r(graine)
    F = Forme()
    F.ajoute(oeuf((0, -.10, 0), (1.35, .22, 1.05)), "5a4732", .1)
    m = finir(F, L, ("4a3a28", "7a6244"), graine, 1.8, pas=.06, tri=2600, rel=.9, mousse=None)
    k = np.clip((m["n"][:, 1] - .45) * 3 + 1.3 * nuage(m["v"], 2.4, graine), 0, 1)
    m["c"] += (melange(["35521f", "7d9a3c"], .5 + .5 * nuage(m["v"], 5, graine)) - m["c"]) * (k * .9)[:, None]
    o = [m]
    for i in range([7, 5, 3][L]):
        a, d, t = i * 2.4 + graine, r.uniform(.5, 1.15), r.uniform(.12, .30)
        p = pierre((np.cos(a) * d, .06, np.sin(a) * d * .8), (t, t * .7, t * .85), min(2, L + 1), graine * 5 + i, ("8d8677", "cfc7b0"))
        o.append(_mousse(p, "6f8a3a", .5, .8, i))
    F_ = [poser(fougere(L, graine + i, 9 if L == 0 else 7, .62)["feuillage"], (np.cos(i * 2.1 + graine) * .55, .08, np.sin(i * 2.1 + graine) * .42), (0, i * 70, 0), [1.0, .8, .65, .9][i]) for i in range(4)]
    return {"argile": tout(*o), "feuillage": assemble(*F_)}


PAROIS = {
    "paroi_lisse": dict(graine=1), "paroi_lisse2": dict(graine=6),
    "paroi_ornee": dict(graine=2, betes=[("aurochs", -.18, 1.22, 1.35, 1, OCRE, NOIR), ("cheval", .48, .56, .72, -1, JAUNE, NOIR)], points=[(-.80, .60, 6, ROUGE)]),
    "paroi_ornee2": dict(graine=3, betes=[("cerf", -.32, 1.02, 1.05, 1, ROUGE, NOIR), ("cerf", .52, .90, .78, 1, OCRE, NOIR)], mains=[(.62, 1.58, 1.15, -12, ROUGE)]),
    "paroi_ornee3": dict(graine=4, mains=[(-.72, 1.32, 1.2, 10, ROUGE), (-.36, 1.50, 1.15, -6, OCRE), (.02, 1.30, 1.25, 4, ROUGE), (.42, 1.48, 1.1, -14, NOIR), (.74, 1.20, 1.2, 12, ROUGE), (-.52, .84, .95, -20, OCRE)], betes=[("cheval", .30, .66, .80, 1, NOIR, NOIR)]),
    "paroi_ornee4": dict(graine=5, betes=[("cheval", -.42, 1.36, .92, 1, OCRE, NOIR), ("cheval", .18, 1.02, .95, 1, JAUNE, NOIR), ("cheval", .62, .60, .70, 1, NOIR, NOIR), ("aurochs", -.52, .62, .78, -1, ROUGE, NOIR)]),
}
GROTTE = {
    "stalagmite_petite": (petites, dict(graine=1)), "stalagmite_petite2": (petites, dict(graine=4)),
    "stalagmite_grande": (grande, dict(graine=1)), "stalagmite_grande2": (grande, dict(graine=2, h=1.55)), "stalagmite_grande3": (grande, dict(graine=5, h=2.35)),
    "colonne_calcite": (colonne, dict(graine=1)), "colonne_calcite2": (colonne, dict(graine=3)),
    "puits_de_jour": (puits, dict(graine=2)),
    **{n: (paroi, k) for n, k in PAROIS.items()},
}


def un(a):
    return un_(a, GROTTE)


if __name__ == "__main__":
    main(GROTTE, un)
