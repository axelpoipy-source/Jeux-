"""Toute la nature du jeu, espèce par espèce. Chaque modèle a trois finesses : de près (nom), à mi-distance (nom_1), au
loin (nom_2), à l'horizon pour les arbres (nom_fond) ; les fruits sont à part (nom_f), pour disparaître une fois cueillis.

    python flore.py dossier [noms…]        tout, ou seulement ces modèles
"""
import sys
import os
import numpy as np
from argile import *
from nature import (_u, _sol, _mousse, _teinte, _bille, melange, feuilles, rameaux, houppe, ecorce, CHENE, HETRE, SAPIN)
from glb import ecrire

UP = np.array([0, 1., 0])


def allege(m, tri):
    """Le même maillage, avec moins de triangles."""
    if len(m["f"]) <= tri:
        return m
    import fast_simplification
    from scipy.spatial import cKDTree
    v, f = fast_simplification.simplify(m["v"].astype(np.float32), m["f"].astype(np.int32), 1 - tri / len(m["f"]), agg=4)
    i = cKDTree(m["v"]).query(v)[1]
    o = {k: x[i] for k, x in m.items() if k not in "vf"}
    o["v"], o["f"] = v.astype(float), f.astype(np.int64)
    return o


def vide():
    return {"v": np.zeros((0, 3)), "n": np.zeros((0, 3)), "f": np.zeros((0, 3), int), "c": np.zeros((0, 3)), "g": np.zeros(0), "ao": np.zeros(0), "s": np.zeros(0)}


def coeur(c, r3, teintes, graine, souple=.02, gros=.9, m=90, clair=.42):
    """Au loin, une houppe n'est plus qu'une masse bosselée."""
    from scipy.spatial import ConvexHull
    k = np.arange(m) + .5
    ph, th = np.arccos(1 - 2 * k / m), np.pi * (1 + 5 ** .5) * k
    d = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
    f = ConvexHull(d).simplices
    g = np.einsum("ij,ij->i", np.cross(d[f[:, 1]] - d[f[:, 0]], d[f[:, 2]] - d[f[:, 0]]), d[f[:, 0]]) < 0
    f[g] = f[g][:, ::-1]
    b = nuage(d + graine, 1.7, graine, 2)
    h = .5 + .5 * d[:, 1]
    r3 = np.asarray(r3, float)
    return {"v": np.asarray(c, float) + d * r3 * (gros * (1 + .24 * b))[:, None], "n": _u(d / r3), "f": f, "c": melange(teintes, .10 + clair * h + .2 * b),
            "g": np.full(m, .1), "ao": np.clip(.42 + .55 * h, 0, 1), "s": np.full(m, souple)}


# ------------------------------------------------------------------ les arbres à feuilles
def couronne(genre, h, rr, large, haut):
    """Où sont les houppes : [(centre, rayons)] dans le repère de l'arbre. haut : départ des branches."""
    B = []
    if genre in ("rond", "leger", "pleureur"):
        nb = {"rond": 9, "leger": 12, "pleureur": 9}[genre]
        for i in range(nb):
            a, e = i * 2.399 + rr.uniform(-.35, .35), (i + .5) / nb
            q = e * 1.15 - .22
            ray = h * .27 * large * np.sqrt(max(1 - q * q, .1)) * rr.uniform(.8, 1.12)
            s = h * (.155 if genre != "leger" else .115) * rr.uniform(.88, 1.18) * large ** .5
            y = h * (haut + .14 + (.83 - haut) * e * (.9 if genre != "leger" else 1.0))
            B.append(((np.cos(a) * ray, y, np.sin(a) * ray), (s * 1.12, s * .86, s * 1.12)))
        k = .17 if genre != "leger" else .12
        B.append(((0, h * .84, 0), (h * k * large ** .5, h * k * .9, h * k * large ** .5)))
        B.append(((0, h * .64, 0), (h * k * 1.2 * large ** .5, h * k, h * k * 1.2 * large ** .5)))
    elif genre == "colonne":
        for i in range(16):
            e = (i + .5) / 16
            a, w = i * 2.399, h * large * .115 * (1.25 - .95 * abs(e - .42) ** 1.2 * 1.6)
            B.append(((np.cos(a) * w * .38, h * (haut + (.95 - haut) * e), np.sin(a) * w * .38), (w * .95, h * .10, w * .95)))
    elif genre == "parasol":
        for i in range(10):
            a = i * 2.399 + rr.uniform(-.2, .2)
            q = np.sqrt((i + .4) / 10) * h * .42 * large
            s = h * .155 * rr.uniform(.9, 1.15)
            B.append(((np.cos(a) * q, h * (.90 - .11 * (q / (h * .42 * large)) ** 2) + rr.uniform(-.02, .02) * h, np.sin(a) * q), (s * 1.15, s * .42, s * 1.15)))
    elif genre == "etages":
        for i in range(15):
            e = [0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 3, 3, 4][i]
            a = i * 2.399
            q = h * large * [.40, .32, .24, .14, 0][e]
            s = h * [.17, .15, .12, .10, .08][e]
            B.append(((np.cos(a) * q, h * (haut + .06 + (.90 - haut) * e / 4) + rr.uniform(-.02, .02) * h, np.sin(a) * q), (s * 1.25, s * .36, s * 1.25)))
    elif genre == "cepee":
        for i in range(10):
            a, e = i * 2.399 + rr.uniform(-.2, .2), (i + .5) / 10
            q = h * .34 * large * np.sqrt(max(1 - (e * 1.2 - .35) ** 2, .1))
            s = h * .20 * rr.uniform(.85, 1.1)
            B.append(((np.cos(a) * q, h * (.30 + .55 * e), np.sin(a) * q), (s, s * .85, s)))
    return [(np.array(c), np.array(s)) for c, s in B]


def fut(points, r0, r1, couleur, clair, graine, cotes=6):
    """Un tronc d'horizon : quelques pans, rien de plus."""
    p = np.array(points, float)
    k = len(p)
    a = np.arange(cotes) / cotes * 2 * np.pi
    d = np.stack([np.cos(a), np.zeros(cotes), np.sin(a)], 1)
    ray = np.linspace(r0, r1, k)
    v = (p[:, None] + d[None] * ray[:, None, None]).reshape(-1, 3)
    q = np.arange(cotes)
    f = np.concatenate([np.concatenate([np.stack([q, q + cotes, (q + 1) % cotes], 1), np.stack([(q + 1) % cotes, q + cotes, (q + 1) % cotes + cotes], 1)]) + i * cotes for i in range(k - 1)])
    t = np.random.default_rng(graine).uniform(.2, .75, len(v))[:, None]
    m = len(v)
    return {"v": v, "n": np.tile(d, (k, 1)), "f": f, "c": rgb(couleur) * (1 - t) + rgb(clair) * t, "g": np.full(m, .1), "ao": np.repeat(np.linspace(.65, 1, k), cotes), "s": np.zeros(m)}


def melange_hex(l):
    """La couleur à mi-chemin, deux fois : de loin, les pointes claires se fondent dans le reste."""
    a, b = [np.array([int(x[i:i + 2], 16) for i in (0, 2, 4)]) for x in l]
    return ["%02x%02x%02x" % tuple((a + (b - a) * t).round().astype(int)) for t in (.35, .7)]


def jupe(etages, teintes, graine, cotes=7, souple=.05):
    """Des volants de feuillage autour d'un axe : [(haut, rayon du haut, bas, rayon du bas)]. Pour l'horizon seulement."""
    r = np.random.default_rng(graine)
    P = []
    for k, (y0, r0, y1, r1) in enumerate(etages):
        m = cotes * 2
        a = np.arange(m) / m * 2 * np.pi + k * .7
        d = np.stack([np.cos(a), np.zeros(m), np.sin(a)], 1)
        dent = np.where(np.arange(m) % 2, .80, 1.06) * r.uniform(.92, 1.08, m)
        v = np.concatenate([d * r0 + UP * y0, d * (r1 * dent)[:, None] + UP * (y1 + (1.06 - dent) * abs(y0 - y1) * 1.1)[:, None]])
        q = np.arange(m)
        z = (q + 1) % m
        f = np.concatenate([np.stack([q, z, q + m], 1), np.stack([z, z + m, q + m], 1)])
        if r0 < 1e-3:
            f = f[m:]
        n = np.concatenate([_u(d + UP * .8)] * 2)
        t = np.concatenate([np.full(m, .14), np.full(m, .62)]) + r.normal(0, .06, 2 * m) + .12 * k / len(etages)
        P.append({"v": v, "n": n, "f": f, "c": melange(teintes, t), "g": np.full(2 * m, .1), "ao": np.concatenate([np.full(m, .45), np.full(m, .95)]), "s": np.full(2 * m, souple)})
    return assemble(*P)


def ramilles(boules, bouts, L, graine, ec, yt, h, tronc):
    """Les petites branches qui portent les feuilles, de la branche à la peau de chaque masse : l'hiver, c'est ce qui reste."""
    r = np.random.default_rng(graine + 901)
    V, N, F, I = [], [], [], []
    somme = [0]
    rang = [0.]                               # le tirage de la branche : elle se retire entière, avec ses rameaux

    def brin(pts, ray):                       # trois côtés, la pointe fermée
        pts = np.array(pts)
        k = len(pts)
        d = _u(pts[-1] - pts[0])
        a = _u(np.cross(d, (.3, .2, .9)))
        b = np.cross(d, a)
        c = np.stack([a * np.cos(t) + b * np.sin(t) for t in (0, 2.094, 4.189)])
        v = np.concatenate([(pts[i] + c * ray * (1 - i / (k - 1)) ** .8) for i in range(k - 1)] + [pts[-1:]])
        q, z = np.arange(3), np.array([1, 2, 0])
        f = [np.concatenate([np.stack([q, z, q + 3], 1), np.stack([z, z + 3, q + 3], 1)]) + 3 * i for i in range(k - 2)]
        f.append(np.stack([q, z, np.full(3, 3)], 1) + [0, 0, 0] + 3 * (k - 2))
        V.append(v)
        N.append(np.concatenate([c] * (k - 1) + [d[None]]))
        F.append(np.concatenate(f) + somme[0])
        somme[0] += len(v)
        I.append(np.full(len(v), -rang[0]))

    gros = max(.010, .030 * min(1., tronc / .42))
    for (c, s), dep in zip(boules, bouts):
        c, s, dep = np.array(c, float), np.array(s, float), np.array(dep, float)
        n = max(2, min([6, 3, 2][L], [210, 110, 50][L] // len(boules)))                     # les rameaux portent déjà chaque bouquet
        for i in range(n):
            rang[0] = r.uniform(0, 1)
            y = 1 - 1.4 * (i + .5) / n       # davantage vers le haut que vers le bas
            a = i * 2.399 + r.uniform(-.3, .3)
            d = np.array([np.cos(a) * (1 - y * y) ** .5 if abs(y) < 1 else 0, y, np.sin(a) * (1 - y * y) ** .5 if abs(y) < 1 else 0])
            bout = c + d * s * r.uniform(.86, 1.06)
            l = dep - c
            u = np.clip((bout - c) @ l / max(l @ l, 1e-6) + .2 + r.uniform(0, .4), r.uniform(.02, .6), .85)        # elle part de la branche, un peu avant d'être en face
            p = c + l * u
            o = np.linalg.norm(bout - p)
            mi = p + (bout - p) * .52 - UP * .13 * o + r.normal(0, .06, 3) * o
            brin([[p, p + (mi - p) * .55 + r.normal(0, .05, 3) * o, mi + (bout - mi) * .35 + r.normal(0, .05, 3) * o - UP * .02 * o, bout], [p, mi, bout], [p, bout]][L], gros * [1, 1.3, 2.2][L] * r.uniform(.7, 1.1))
            for j in range([4, 1, 0][L]):
                u = r.uniform(.30, .92)
                q = p + (mi - p) * u * 2 if u < .5 else mi + (bout - mi) * (u * 2 - 1)
                e = _u(_u(bout - p) * .9 + r.normal(0, .55, 3) * (1, .6, 1) + UP * .45)
                brin([q, q + e * np.mean(s) * r.uniform(.22, .42) * (1.25 - .6 * u)], gros * [.45, .7][L] * r.uniform(.7, 1.1))
    v = np.concatenate(V)
    m = len(v)
    t = r.uniform(.1, .5, m)[:, None]
    return {"v": v, "n": np.concatenate(N), "f": np.concatenate(F), "c": (rgb(ec[0]) * (1 - t) + rgb(ec[1]) * t) * .55, "g": np.full(m, .1), "ao": np.full(m, .9),
            "s": np.clip((v[:, 1] - yt) / h, 0, 1) * .03, "uv2": np.stack([np.full(m, -1.), np.concatenate(I)], 1)}       # uv2 négatif : du bois, pour feuillage.gdshader


def _courbe(a, c, b, n):
    """Une branche : de a à b, tirée vers c."""
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 2 * _v(a) + 2 * t * (1 - t) * _v(c) + t ** 2 * _v(b)


def _v(p):
    return np.asarray(p, float)


# la silhouette de chaque port : maîtresses branches, rayon de la couronne (part de la hauteur), montée des branches (part
# de leur longueur prise en hauteur), taille des bouquets, leur aplatissement, rameaux par branche
PORTS = {"rond": (8, .38, .55, .098, .78, 4), "leger": (11, .31, .75, .088, .85, 3), "pleureur": (8, .34, .75, .105, .80, 4), "colonne": (14, .125, 1.9, .078, 1.3, 2),
         "parasol": (8, .42, .5, .125, .40, 4), "etages": (13, .36, .12, .105, .42, 4), "cepee": (8, .32, 1.2, .105, .85, 4), "cone": (13, .27, .45, .084, .78, 3)}


def charpente(genre, h, rr, large, haut, tronc, tors, part=1.):
    """Un arbre comme il pousse : un tronc, des maîtresses branches qui en partent, des rameaux sur ces branches, et un bouquet
    de feuilles au bout de chaque rameau (Axel, 2/1/2027 : « des branches, pas juste un tronc et des feuilles posées dans le
    vide »). -> (fûts [(points, r0, r1)], branches, rameaux, bouquets [(centre, rayons, d'où il part, rang de la branche)])"""
    P, R, monte, gros, plat, nr = PORTS[genre]
    P = max(4, int(P * part))
    R, gros = R * h * large, gros * h * large ** .5
    pli = rr.uniform(-.22, .22, 2) * tors * h / 7
    yt = max(h * haut, min(1.9, h * .46)) if genre not in ("cepee", "colonne") else h * haut      # on passe debout sous les premières branches
    fleche = {"rond": .74, "pleureur": .74, "parasol": .62 if haut < .6 else .80, "cepee": .1}.get(genre, .95)
    u = np.linspace(0, 1, 7)
    axe = np.stack([np.sin(u * 2.6 + .3) * pli[0], -.15 + u * (h * fleche + .15), np.sin(u * 2.1) * pli[1]], 1)
    en = lambda y: np.array([np.interp(y, axe[:, 1], axe[:, i]) for i in range(3)])
    rayon = lambda y: np.interp(y, [0, yt, h * fleche], [tronc, tronc * .74, tronc * .16])
    futs, B, Q, H = [(axe, tronc, tronc * .16)], [], [], []
    bas, haut_ = (yt * 1.02, h * .93) if genre != "parasol" else (h * .80, h * .93)
    for i in range(P):
        az = i * 2.399 + rr.uniform(-.3, .3)
        e = (i + .5) / P
        d = np.array([np.cos(az), 0, np.sin(az)])
        if genre in ("cone", "etages"):
            q = (1.05 - e) ** .8 if genre == "cone" else [1, .92, .96, .80, .84, .74, .70, .62, .58, .50, .42, .34, .2][i]
        elif genre == "colonne":
            q = 1.15 - .95 * abs(e - .35) ** 1.3 * 1.6
        elif genre == "parasol":
            q = np.sqrt((i + .9) / P)
        else:
            q = np.sqrt(max(1 - (e * 1.5 - .55) ** 2, .12))
        l = R * q * rr.uniform(.9, 1.1)
        yb = bas + (haut_ - bas) * e
        bout = d * l * .80 + UP * (yb if genre != "parasol" else h * (.90 - .07 * q * q))
        if genre == "cepee":
            dep = d * tronc * .5 - UP * .08
            bout[1] = h * (.45 + .42 * e)
            r0 = tronc * .30
        else:
            # plus la branche est longue, plus elle part bas
            y = np.clip(bout[1] - l * monte, yt * .92 if genre != "colonne" else 1.7, h * fleche * .96)
            if genre == "parasol":
                y = min(y, h * fleche * rr.uniform(.80, .98))
            dep = en(y)
            r0 = rayon(y) * {"rond": .62, "parasol": .60, "pleureur": .60}.get(genre, .46)
        bout += en(min(bout[1], h * fleche)) * (1, 0, 1)
        o = np.linalg.norm(bout - dep)
        # elle part en avant puis se redresse ; celle d'un cèdre reste à plat
        c = dep + (bout - dep) * .5 + d * o * (.14 if genre != "colonne" else .10) - UP * o * (.10 if genre not in ("etages", "parasol") else -.03) + rr.normal(0, .06 * tors, 3) * o
        p = _courbe(dep, c, bout, 6)
        p[2:5] += rr.normal(0, .020 * tors, (3, 3)) * o
        B.append((p, r0, max(.016, r0 * .30)))
        s = gros * rr.uniform(.88, 1.14) * (.72 if q < .4 and genre in ("cone", "colonne") else 1)
        tour = np.array([-d[2], 0, d[0]])
        H.append((bout + d * s * .25, s, p[4], i))
        for k in range(nr):
            t = [.92, .70, .50, .34][k] + rr.uniform(-.05, .05) if nr > 2 else [.80, .50][k]
            cote = (-1) ** (k + i)
            a = p[min(int(t * 5), 4)] + (p[min(int(t * 5), 4) + 1] - p[min(int(t * 5), 4)]) * (t * 5 % 1)
            lr = l * ([.46, .52, .52, .44][k]) * rr.uniform(.85, 1.15)
            v = _u(tour * cote * rr.uniform(.75, 1.1) + d * (.55 if k else .9) * rr.uniform(.6, 1.) + UP * {"etages": .10, "parasol": .18, "colonne": 2.2}.get(genre, .55 if k % 2 else .05) * rr.uniform(.6, 1.3))
            z = a + v * max(lr, s * 1.05)
            if genre == "parasol":
                z[1] = h * .90 + rr.uniform(-.03, .03) * h
            elif genre == "etages":
                z[1] = bout[1] + rr.uniform(-.01, .03) * h
            z[1] = max(z[1], yt * .94 if genre not in ("colonne", "cepee") else h * .14)
            oo = np.linalg.norm(z - a)
            pr = _courbe(a, (a + z) / 2 - UP * oo * .10 + rr.normal(0, .07, 3) * oo, z, 4)
            Q.append((pr, r0 * (1 - .7 * t) * .62, max(.008, r0 * .12)))
            H.append((z, s * rr.uniform(.74, .96), pr[1], i))
    if genre in ("rond", "pleureur", "leger", "colonne", "cone", "etages"):       # la flèche porte aussi les siens
        for k in range(3 if genre in ("rond", "pleureur") else 1):
            az = k * 2.1 + .6
            z = axe[-1] + (np.array([np.cos(az) * .11 * h * large, h * .12, np.sin(az) * .11 * h * large]) if genre in ("rond", "pleureur") else UP * h * .02)
            Q.append((_courbe(axe[-2], axe[-1], z, 4), rayon(axe[-2][1]) * .6, .012))
            H.append((z, gros * (.95 if genre in ("rond", "pleureur") else .62), axe[-1], P + k))
    return futs, B, Q, [(c, np.array([s * 1.12, s * plat, s * 1.12]), dep, i) for c, s, dep, i in H], yt


def bois(branches, cotes, segs, ec, yt, h, graine, mini=0.):
    """Les branches trop fines pour l'argile : des tuyaux qui s'affinent, sortis du bois qui les porte."""
    r = np.random.default_rng(graine + 77)
    P = []
    for p, r0, r1 in branches:
        p = p[np.linspace(0, len(p) - 1, segs + 1).round().astype(int)]
        m = tige(p, max(r0, mini), max(r1, mini * .6), ec[0], cotes, lustre=.1)
        t = r.uniform(.25, .7, len(m["v"]))[:, None]
        m["c"] = (rgb(ec[0]) * (1 - t) + rgb(ec[1]) * t) * .78
        m["ao"] = np.clip(.62 + .4 * np.repeat(np.linspace(0, 1, segs + 1), cotes), 0, 1)
        m["s"] = np.clip((m["v"][:, 1] - yt) / h, 0, 1) * .03
        P.append(m)
    return assemble(*P)


FOND_RAMEAUX = 190                      # ce que coûte un arbre à l'horizon : deux triangles par rameau


def sum_aire(boules):
    t = 0
    for i in {b[3] for b in boules}:
        g = [b for b in boules if b[3] == i]
        d = (np.max([c + s for c, s, _, _ in g], 0) - np.min([c - s for c, s, _, _ in g], 0)) / 2
        t += max(d[0], .15) * max(d[1], .15)
    return t


def chatons(boules, r, teinte, nombre, L):
    """Les petits cônes d'un aulne, en grappes sous les bouquets."""
    l = []
    for i in range(nombre):
        c, s = boules[r.integers(len(boules))][:2]
        d = _u(r.normal(0, 1, 3) * (1, .3, 1) - UP * .5)
        p = c + d * s * 1.02
        for k in range(3):
            q = p + r.normal(0, .025, 3)
            l.append(fuseau_(q, q - UP * .034 + r.normal(0, .006, 3), .012, teinte))
    return assemble(*l)


def feuillu(L=0, graine=1, h=7.6, genre="rond", teintes=CHENE, ec=("4a3a2b", "7d6750"), feuille=.235, n=5000, large=1., tronc=.42, haut=.36,
            tors=1., pointe=.5, forme=.55, taches=None, epines=False, fruits=None, tetard=False, mousse=.6, retombe=.35, sorte="ovale", tiges=1, cones=None):
    rr = np.random.default_rng(graine)
    futs, B, Q, boules, yt = charpente(genre, h, rr, large, haut, tronc, tors)
    if tiges > 1:                                # plusieurs troncs d'une même souche
        for k in range(1, tiges):
            az = graine + k * 2.5
            o = np.array([np.cos(az), 0, np.sin(az)]) * tronc * 1.7
            g = [x for x in charpente(genre, h * (.86 - .12 * k), rr, large * .78, haut, tronc * .78, tors, .62)[:4]]
            penche = lambda p: _v(p) + o + np.outer(np.atleast_2d(_v(p))[:, 1], o / tronc * .11).reshape(_v(p).shape)
            futs += [(penche(p), a, b) for p, a, b in g[0]]
            B += [(penche(p), a, b) for p, a, b in g[1]]
            Q += [(penche(p), a, b) for p, a, b in g[2]]
            boules += [(penche(c), s, penche(d), i + 50 * k) for c, s, d, i in g[3]]
    br = "6b5641"
    pas = max(.024, .045 * min(1., tronc / .36))
    if L < 3:
        f = Forme()
        if genre != "cepee":
            racines = rr.uniform(-.3, .3, 6), rr.uniform(.75, 1.25, 6)
            for p, a, b in futs:
                f.ajoute(meche(list(p), a, b), br, .1)
            for i in range(6):
                a = i / 6 * 2 * np.pi + racines[0][i]
                d = np.array([np.cos(a), 0, np.sin(a)])
                l = racines[1][i] * tronc * 2.3
                k = tronc / .42
                f.ajoute(meche([d * tronc * .5 + (0, .55 * k, 0), d * tronc * 1.15 + (0, .16 * k, 0), d * l + (0, -.03, 0), d * l * 1.35 + (0, -.16, 0)], tronc * .42, .05 * k), br, .16 * k)
        for p, a, b in B:                        # le départ de chaque maîtresse branche se fond dans le tronc
            f.ajoute(meche(list(p[:4]), max(a, pas), max(a + (b - a) * .6, pas)), br, .10 * min(1, tronc / .3))
        m = f.maille(pas, [3600, 1000, 190][L], ecorce(.035 * min(1, tronc / .4), 7 * (.42 / tronc) ** .5, graine) if L < 2 else None)
        _teinte(m, *ec, 3.0, graine)
        m["c"] *= .72 if not taches else .92
        if mousse:
            _mousse(m, "59702c", .25, mousse, graine, 1.6)
        m["s"] = np.clip((m["v"][:, 1] - yt) / h, 0, 1) * .03
        fines = [(p[2:], a + (b - a) * .4, b) for p, a, b in B]
        m = assemble(m, bois(fines, [6, 4, 3][L], [3, 2, 1][L], ec, yt, h, graine, [0, .012, .025][L]), bois(Q, [5, 3, 3][L], [3, 2, 1][L], ec, yt, h, graine + 1, [0, .010, .018][L]))
    else:
        m = assemble(*[fut(p[[0, 2, 4, 6]], a * 1.25, max(b, .03), ec[0], "cfc9bc" if taches else ec[1], graine) for p, a, b in futs if genre != "cepee"],
                     bois(B, 3, 2, ec, yt, h, graine, .05))
        m["c"] *= .85
    if taches and L == 3:
        k = nuage(m["v"] * (1.6, 9, 1.6), 1, graine + 3)
        m["c"] += (rgb(taches) - m["c"]) * (np.clip((k + .05) * 9, 0, 1) * .92)[:, None]
    r = np.random.default_rng(graine * 7 + L)
    aire = sum(b[1][0] ** 2 for b in boules)
    n = int(min(8200, 31 * aire / feuille ** 2 * (n / 5000) ** .25))
    parts, fs = [], []
    nn, t = (min(int(n * .62), 3600), feuille * 1.9) if L == 0 else ((n // 6, feuille * 3.3) if L == 1 else (n // 26, feuille * 6.2))       # des rameaux entiers, peints feuille à feuille
    for i, (c, s, _, _) in enumerate(boules if L < 3 else []):
        co, fe = houppe(c, s, max([14, 6, 3][L], int(nn * s[0] ** 2 / aire)), t, teintes, r, graine * 10 + i, retombe=retombe, sorte=sorte)
        # le coeur sombre d'un bouquet reste petit : on voit le ciel et les branches entre deux
        parts.append(coeur(c, s, tuple(teintes[:2]), graine * 10 + i, m=[22, 14, 8][L], gros=[.46, .58, .66][L], clair=.10))
        fs.append(fe)
    parts += fs
    if genre == "pleureur" and L < 3:          # les rameaux qui pendent
        C, D, N, K, S = [], [], [], [], []
        nb = [230, 90, 34][L]
        for k in range(nb):
            a = k * 2.399
            R = h * .36 * large * r.uniform(.62, 1.04)
            y0 = h * r.uniform(.50, .84)
            l = y0 - h * r.uniform(.10, .26)
            q = [9, 5, 3][L]
            u = np.linspace(0, 1, q)
            d = np.array([np.cos(a), 0, np.sin(a)])
            C.append(d * (R * (1 + .06 * np.sin(u * 3)))[:, None] + np.outer(y0 - u * l, UP) + r.normal(0, .03, (q, 3)))
            D.append(np.tile(-UP, (q, 1)) + r.normal(0, .35, (q, 3)))
            N.append(np.tile(d, (q, 1)) + UP * .3)
            K.append(.35 + .5 * u + r.normal(0, .08, q))
            S.append(.02 + .10 * u)
        C, D, N, K, S = map(np.concatenate, (C, D, N, K, S))
        parts.append(rameaux(C, D, N, feuille * [2.6, 4.2, 7.][L] * r.uniform(.8, 1.2, len(C)), melange(teintes, K), np.clip(.55 + .4 * K, 0, 1), S, r, sorte))
    if L == 3:                                 # à l'horizon, les mêmes rameaux peints, grands et rares, sur une petite masse par branche
        for i in sorted({b[3] for b in boules}):
            g = [b for b in boules if b[3] == i]
            lo, hi = np.min([c - s for c, s, _, _ in g], 0), np.max([c + s for c, s, _, _ in g], 0)
            c, s = (lo + hi) / 2, np.maximum((hi - lo) / 2, .15)
            parts.append(coeur(c, s, tuple(teintes[:2]), graine * 10 + i, m=8, gros=.66, clair=.26))
            fs.append(houppe(c, s * .92, max(3, int(FOND_RAMEAUX * s[0] * s[1] / sum_aire(boules))), feuille * 4.4, teintes, r, graine * 10 + i, retombe=retombe, sorte=sorte, plat=True)[1])
        if genre == "pleureur":
            a = np.arange(44) * 2.399
            d = np.stack([np.cos(a), np.zeros(44), np.sin(a)], 1)
            y = h * r.uniform(.26, .66, 44)
            fs.append(rameaux(d * (h * .36 * large * r.uniform(.8, 1.04, 44))[:, None] + np.outer(y, UP), np.tile(-UP, (44, 1)) + r.normal(0, .2, (44, 3)), d + UP * .3, feuille * 7., melange(teintes, .75 - .3 * y / h), np.full(44, .8), np.full(44, .05), r, sorte, plat=True))
        parts += fs
    fo = assemble(*parts)
    ce = np.mean([b[0] for b in boules], axis=0)
    ey = np.array([max(abs(b[0][i] - ce[i]) + b[1][i] for b in boules) for i in range(3)])
    o = fo["v"] - ce
    e = np.linalg.norm(o / ey, axis=1)
    fo["ao"] *= np.clip(.46 + .66 * e, .3, 1)
    fo["n"] = _u(fo["n"] + _u(o / ey) * .55)
    if L < 3:
        fo = assemble(fo, ramilles([b[:2] for b in boules], [b[2] for b in boules], L, graine, ec, yt, h, tronc))
    out = {"argile": _sol(m), "feuillage": fo}
    if cones and L < 2:
        co = chatons(boules, np.random.default_rng(graine + 5), cones, [70, 34][L], L)
        co["s"] = np.full(len(co["v"]), .03)
        bo = np.zeros(len(out["argile"]["v"]) + len(co["v"]), bool)
        bo[:len(out["argile"]["v"])] = True
        out["argile"] = {**assemble(out["argile"], co), "bois": bo}
    if fruits and L < 2:
        coul, taille, nombre, sorte = fruits
        rf = np.random.default_rng(graine + 77)
        l = []
        for i in range(nombre):
            c, s = boules[rf.integers(len(boules))][:2]
            d = _u(rf.normal(0, 1, 3) * (1, .7, 1) - UP * .25)
            p = c + d * s * .98 - UP * taille * .6
            l += fruit(p, d, taille, coul, sorte, rf, L)
        fr = assemble(*l)
        fr["s"] = np.full(len(fr["v"]), .03)
        out["_fruits"] = fr
    return out


def fruit(p, d, t, coul, sorte, r, L=0):
    """Un fruit ou une grappe, accroché en p. sorte : rond, poire, grappe, bogue, chaton, datte."""
    c = coul if isinstance(coul, str) else coul[r.integers(len(coul))]
    if sorte == "rond":
        b = _bille(p, t * .5, c)
        return [b]
    if sorte == "poire":
        a, b = _bille(p, t * .5, c), _bille(p + UP * t * .55, t * .30, c)
        return [a, b]
    if sorte == "bogue":
        b = _bille(p, t * .5, c)
        b["v"][::2] = p + (b["v"][::2] - p) * 1.4
        return [b]
    q = {"grappe": 9, "ombelle": 12, "chaton": 5}[sorte] if L == 0 else {"grappe": 4, "ombelle": 5, "chaton": 3}[sorte]
    g = 1 if L == 0 else 1.5
    out = []
    for k in range(q):
        if sorte == "grappe":
            o = np.array([r.uniform(-.5, .5) * (1 - k / q), -k / q * 2.2, r.uniform(-.5, .5) * (1 - k / q)]) * t * 1.5
        elif sorte == "ombelle":
            o = np.array([r.uniform(-1, 1), r.uniform(-.2, .15), r.uniform(-1, 1)]) * t * 1.6
        else:
            o = np.array([0, -k * .8, 0]) * t * .6
        out.append(_bille(p + o, t * .5 * g, c))
    return out


# ------------------------------------------------------------------ les conifères et les palmiers
def conifere(L=0, graine=1, h=9., teintes=SAPIN, etages=13, large=.23, n=3300, ec=("3d2c22", "77583f"), tronc=.24, base=.13, tombe=1., aig=.40, pins=0, clair=1., sorte="sapin"):
    rr = np.random.default_rng(graine)
    f = Forme().ajoute(meche([(0, -.15, 0), (rr.uniform(-.08, .08), h * .5, 0), (0, h * .93, 0)], tronc, .012), "5d4433", .05)
    for i in range(5):
        a = i * 1.257 + rr.uniform(-.3, .3)
        d = np.array([np.cos(a), 0, np.sin(a)]) * tronc / .24
        f.ajoute(meche([d * .1 + (0, .35, 0), d * .38 + (0, .02, 0), d * .6 + (0, -.12, 0)], .11 * tronc / .24, .03), "5d4433", .1)
    m = _teinte(f.maille(max(.026, .04 * tronc / .24), [1300, 420, 60, 24][L], ecorce(.022, 9, graine) if L < 2 else None), *ec, 4, graine)
    if L == 3:                                  # à l'horizon, des volants superposés que la matière découpe en rameaux
        e = np.linspace(base, .93, 7)
        m = fut([(0, -.2, 0), (0, .5, 0), (0, h * .8, 0)], tronc * 1.25, tronc * .3, *ec, graine)
        larg = lambda t: (h * large * (1 - t) ** .85 + .26 * h / 9) * 1.05
        return {"argile": _sol(m), "feuillage": jupe([(h * min(1.01, t + .20), h * large * .12 * (1 - t), h * (t - .035 * tombe), larg((t - base) / (.98 - base))) for t in e], (teintes[0], teintes[1], *melange_hex(teintes[1:3])), graine)}
    r = np.random.default_rng(graine * 5 + L)
    n = int(n * .95)
    if L == 1:
        n, aig = n // 4, aig * 1.7
    if L == 2:                                  # au loin, les mêmes rameaux peints : peu, mais grands et serrés
        n, aig, etages = n // 17, aig * 3.3, max(6, int(etages * .75))
    C, D, N, T, K, A = [], [], [], [], [], []
    for e in range(etages):
        t = e / (etages - 1)
        y = h * (base + (.98 - base) * t)
        R = h * large * (1 - t) ** .85 + .22 * h / 9
        nb = max([5, 5, 4][L], int([13, 9, 5][L] * (1 - t) + 4))
        for b in range(nb):
            a = b / nb * 2 * np.pi + e * 1.1 + r.uniform(-.15, .15)
            l = R * r.uniform(.8, 1.12)
            q = max([5, 3, 2][L], int(n * l / (etages * nb * h * large * .55)))
            u = np.sort(r.uniform(.12, 1, q))
            d = np.array([np.cos(a), 0, np.sin(a)])
            lat = np.array([-d[2], 0, d[0]])
            tb = (-.26 * u - .22 * u ** 2 + .16 * u ** 4) * tombe
            cote = r.uniform(-1, 1, q) * (1.08 - u) * .42 * l
            C.append(d * (u * l)[:, None] + lat * cote[:, None] + UP * y + np.outer(tb * l, UP) - np.outer(np.abs(cote) * .28, UP))
            D.append(d * .9 + lat * np.sign(cote)[:, None] * .75 + UP * -.42 * tombe + r.normal(0, .12, (q, 3)))
            N.append(_u(d * .75 + lat * (cote / l)[:, None] + UP * .75))
            K.append(.16 + .62 * u + .2 * r.uniform(-1, 1, q) + .1 * t)
            A.append(np.clip(.32 + .62 * u + .1 * t, 0, 1))
            T.append(np.full(q, aig * (1 - .4 * t)))
    q = [40, 12, 5][L]
    u, a = r.uniform(0, 1, q), r.uniform(0, 6.283, q)
    d = np.stack([np.cos(a), np.zeros(q), np.sin(a)], 1)
    C.append(np.stack([np.zeros(q), h * (.90 + .12 * u), np.zeros(q)], 1) + d * (.10 * (1.1 - u))[:, None])
    D.append(d * .6 + UP * .8)
    N.append(_u(d + UP * .5))
    K.append(.6 + .4 * u)
    A.append(np.full(q, .95))
    T.append(np.full(q, aig * .6))
    C, D, N, K, A, T = map(np.concatenate, (C, D, N, K, A, T))
    return {"argile": _sol(m), "feuillage": rameaux(C, D, N, 1.45 * T * r.uniform(.7, 1.25, len(T)), melange(teintes, K * clair), A, .02 + .03 * C[:, 1] / h, r, sorte)}


def palme(o, d, l, chute, nf, larg, teintes, r, L, eventail=False, souple=.06, epais=.03):
    """Une palme : sa côte courbée et ses folioles, ou un éventail."""
    lat = _u(np.cross(d, UP) + 1e-6)
    monte = d[1]
    u = np.linspace(.0, 1, nf)
    pl = _u(d * (1, 0, 1))
    P = lambda x: o + np.outer(x * l, pl) * np.sqrt(max(1 - monte ** 2 * .6, .2)) + np.outer(l * (monte * x - chute * x ** 2.2), UP)
    p = P(u)
    parts = []
    tan = _u(np.gradient(p, axis=0))
    if eventail:
        bout, axe = p[-1], tan[-1]
        k = 15 if L == 0 else 8
        an = np.linspace(-1.75, 1.75, k)
        dirs = np.cos(an)[:, None] * axe + np.sin(an)[:, None] * lat
        nn = _u(np.cross(lat, axe))
        nn *= np.sign(nn[1]) or 1
        c = bout + dirs * larg * .5
        parts.append(feuilles(c, dirs, np.tile(nn, (k, 1)), larg * (1.05 - .2 * np.abs(an) / 1.75), melange(teintes, .45 + .35 * np.cos(an)), np.full(k, .9), np.full(k, souple), r, .5, .24 * (15 / k), .55))
    else:
        for s in (-1, 1):
            q = slice(1, None)
            env = np.sin(np.clip(u[q] * 1.02 + .06, 0, 1) * np.pi) ** .6
            dd = _u(tan[q] * .75 + lat * s - UP * .28)
            nn = _u(np.cross(lat, tan[q]))
            nn *= np.sign(nn[:, 1:2] + 1e-6)
            c = p[q] + dd * (larg * .5 * env)[:, None]
            parts.append(feuilles(c, dd, nn, larg * env, melange(teintes, .30 + .5 * u[q] + r.normal(0, .06, nf - 1)), .55 + .4 * u[q], souple * u[q], r, .3, .30 if L == 0 else .55, .35))
    parts.append(tige(p, epais, epais * .3, teintes[1], 3, souple * u))
    return parts


def tige(p, r0, r1, couleur, cotes=4, s=None, lustre=.2, bout=None):
    """Un tuyau fin le long des points p."""
    p = np.asarray(p, float)
    n = len(p)
    t = _u(np.gradient(p, axis=0))
    a = _u(np.cross(t, np.array([.3, .1, 1.]) if abs(t[0][1]) > .5 else UP) + 1e-9)
    b = np.cross(t, a)
    k = np.arange(cotes) / cotes * 2 * np.pi
    nn = (a[:, None] * np.cos(k)[None, :, None] + b[:, None] * np.sin(k)[None, :, None])
    rr = np.linspace(r0, r1, n)[:, None, None]
    v = (p[:, None] + nn * rr).reshape(-1, 3)
    f = []
    for i in range(n - 1):
        for j in range(cotes):
            x, y = i * cotes + j, i * cotes + (j + 1) % cotes
            f += [[x, y, x + cotes], [y, y + cotes, x + cotes]]
    m = n * cotes
    c0 = rgb(couleur) if isinstance(couleur, str) else np.asarray(couleur)
    c = np.tile(c0, (m, 1))
    if bout is not None:
        w = np.repeat(np.linspace(0, 1, n), cotes)[:, None]
        c = c + (rgb(bout) - c) * w
    s = np.zeros(n) if s is None else np.broadcast_to(s, (n,))
    return {"v": v, "n": nn.reshape(-1, 3), "f": np.array(f), "c": c, "g": np.full(m, lustre), "ao": np.full(m, .9), "s": np.repeat(s, cotes)}


def lame(p, larg, couleurs, cote, s, pli=.25, lustre=.25, ao=(.5, 1.)):
    """Une feuille longue (roseau, aloès, blé) : ruban plié le long des points p. larg : largeur en chaque point."""
    p = np.asarray(p, float)
    n = len(p)
    t = _u(np.gradient(p, axis=0))
    c = _u(cote - t * np.sum(t * cote, 1, keepdims=True))
    h = _u(np.cross(c, t))
    h *= np.sign(h[:, 1:2] + 1e-6)
    w = np.broadcast_to(larg, (n,))[:, None]
    v = np.stack([p - c * w + h * w * pli, p, p + c * w + h * w * pli], 1).reshape(-1, 3)
    nn = np.stack([_u(h + c * .55 * (pli > 0)), h, _u(h - c * .55 * (pli > 0))], 1).reshape(-1, 3)
    f = []
    for i in range(n - 1):
        for j in (0, 1):
            x = i * 3 + j
            f += [[x, x + 1, x + 3], [x + 1, x + 4, x + 3]]
    u = np.linspace(0, 1, n)
    col = np.repeat(melange(couleurs, u), 3, 0)
    col[1::3] *= .86
    return {"v": v, "n": nn, "f": np.array(f), "c": col, "g": np.full(n * 3, lustre), "ao": np.repeat(ao[0] + (ao[1] - ao[0]) * u ** .7, 3), "s": np.repeat(np.broadcast_to(s, (n,)), 3)}


def arc_(o, d, l, monte, chute, n=5):
    """Une tige ou une lame qui part de o, monte puis retombe vers d."""
    u = np.linspace(0, 1, n)
    d = _u(np.asarray(d, float) * (1, 0, 1) + 1e-9)
    return o + np.outer(l * (1 - monte) * (u * .6 + .4 * u ** 2) + l * chute * .35 * u ** 2, d) + np.outer(l * (monte * u - chute * u ** 2.4), UP)


def palmier(L=0, graine=1, h=8., teintes=("22401f", "3f6a2c", "6d9440", "a9bd62"), tronc=.22, nb=24, l=2.5, eventail=False, larg=.5, ec=("5b452f", "94764f"), courbe=.5, bas=False, fruits=None):
    r = np.random.default_rng(graine)
    y = h * .74 if not bas else h * .42
    f = Forme().ajoute(meche([(0, -.15, 0), (courbe * .15, y * .4, 0), (courbe * .7, y * .8, 0), (courbe, y, 0)], tronc * 1.25, tronc * .85), "7d6240", .06)
    f.ajoute(boule((courbe, y, 0), tronc * 1.15), "6b5232", .08)
    an = lambda p: tronc * .16 * np.abs(np.sin(p[:, 1] * (9 if not bas else 16) + .8 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 3)))
    m = _teinte(f.maille(max(.025, tronc * .17), [2200, 600, 80][L], an if L < 2 else None), *ec, 5, graine)
    parts = []
    nn = nb if L < 2 else nb // 2
    for i in range(nn):
        e = i / nn
        a = i * 2.399
        d = np.array([np.cos(a), 1.15 - 1.75 * e, np.sin(a)])
        d = _u(d)
        parts += palme(np.array([courbe, y + tronc * .5, 0]), d, l * r.uniform(.85, 1.1), .55 - .1 * e, {0: 17, 1: 8, 2: 4}[L] if not eventail else 4, larg * (1 if L < 2 else 1.5), teintes, r, L, eventail)
    out = {"argile": _sol(m), "feuillage": assemble(*parts)}
    if fruits and L < 2:
        l_ = []
        for i in range(5):
            a = i * 1.257
            p = np.array([courbe + np.cos(a) * tronc * 1.9, y - .05, np.sin(a) * tronc * 1.9])
            for k in range(26 if L == 0 else 9):
                l_.append(_bille(p + r.normal(0, 1, 3) * (.09, .20, .09) - UP * .28, .045 if L == 0 else .075, fruits))
        out["_fruits"] = assemble(*l_)
    return out


def mort(L=0, graine=1, h=6., ec=("5b5248", "a1978a"), tronc=.26, nb=9, fin=3):
    """Un arbre mort ou un épineux sec : rien que du bois."""
    r = np.random.default_rng(graine)
    f = Forme()
    top = np.array([r.uniform(-.3, .3), h * .8, r.uniform(-.3, .3)])
    f.ajoute(meche([(0, -.15, 0), top * (.3, .45, .8), top], tronc, .03 if tronc > .15 else .01), "7a7064", .05)
    for i in range(5):
        a = i * 1.257 + r.uniform(-.3, .3)
        d = np.array([np.cos(a), 0, np.sin(a)]) * tronc / .26
        f.ajoute(meche([d * .1 + (0, .35, 0), d * .42 + (0, .03, 0), d * .75 + (0, -.12, 0)], .11 * tronc / .26, .03), "7a7064", .09)
    for i in range(nb):
        a, e = i * 2.399, .32 + .6 * i / nb
        o = np.array([top[0] * e * .7, h * .8 * e, top[2] * e * .7])
        d = np.array([np.cos(a), r.uniform(.4, 1.1), np.sin(a)])
        l = h * .34 * (1.15 - e * .6)
        m = o + d * l * .5 + r.normal(0, .06, 3) * l
        b = m + _u(d + r.normal(0, .35, 3)) * l * .55
        f.ajoute(meche([o, m, b], tronc * .30 * (1.2 - e * .6) * (1 if tronc > .15 else 1.6), .025 if tronc > .15 else .007), "7a7064", .04)
        for _ in range(fin if L == 0 else 1):
            q = m + (b - m) * r.uniform(0, .7)
            f.ajoute(meche([q, q + _u(d + r.normal(0, .8, 3)) * l * .38], tronc * .12 * (1 if tronc > .15 else 2.2), .022 if tronc > .15 else .007), "7a7064", .02)
    return {"argile": _sol(_teinte(f.maille(.032 if tronc > .15 else .0105, [3200, 900, 220][L], ecorce(.02, 9, graine) if L < 2 and tronc > .15 else None), *ec, 3, graine))}


# ------------------------------------------------------------------ les buissons
def buisson(L=0, graine=1, h=1.1, large=1., teintes=HETRE, feuille=.13, n=1500, baies=None, taille=.05, sorte="rond", nombre=60, tiges=0, fleurs=None, forme=.55, bosses=.3, plat=1., feuillage="ovale"):
    rr = np.random.default_rng(graine)
    boules = []
    for i in range(7):
        a = i * 2.4 + rr.uniform(-.3, .3)
        q = 0 if i == 0 else rr.uniform(.40, .60) * h * large
        s = rr.uniform(.36, .48) * h * (1.15 if i == 0 else 1)
        boules.append((np.array([np.cos(a) * q, s * .80 * plat + (.24 * h * plat if i == 0 else 0), np.sin(a) * q]), np.array([s * large ** .5, s * .9 * plat, s * large ** .5])))
    r = np.random.default_rng(graine * 3 + L)
    if L == 2:
        fo = assemble(*[coeur(c, s, teintes, graine * 10 + i, .01, 1., 26) for i, (c, s) in enumerate(boules)])
    else:
        n = int(min(2600, 38 * sum(s[0] * s[1] for _, s in boules) / feuille ** 2 * (n / 1500) ** .5))
        nn, t = (int(n * .52), feuille * 2.5) if L == 0 else (n // 5, feuille * 3.5)
        P, F = [], []
        for i, (c, s) in enumerate(boules):
            co, fe = houppe(c, s, nn // 7, t, teintes, r, graine * 10 + i, .015, .1, bosses, feuillage)
            P.append(coeur(c, s, teintes, graine * 10 + i, .01, .44, 60 if L == 0 else 30, .12))
            P[-1]["c"] *= .58
            P[-1]["ao"] *= .62                  # l'intérieur du buisson, dans l'ombre des feuilles
            F.append(fe)
        fo = assemble(*P, *F)
    bas_ = fo["v"][:, 1] < .0
    fo["f"] = fo["f"][~bas_[fo["f"]].any(1)]
    fo["ao"] *= np.clip(.4 + fo["v"][:, 1] / (.6 * h), .35, 1)
    out = {"feuillage": fo}
    extra = []
    if tiges and L < 2:
        l = []
        for i in range(tiges):
            a = i * 2.399
            d = np.array([np.cos(a), 0, np.sin(a)])
            b = d * h * large * r.uniform(.35, .62) + UP * h * r.uniform(.55, .90)
            l.append(tige([d * .08 * h, d * h * .3 * large + UP * h * .45, b], .018 * h, .006 * h, "5a4030", 4))
        out["argile"] = assemble(*l)
    def surface(k, rayon=1.03):
        p, d = [], []
        while len(p) < k:
            c, s = boules[r.integers(len(boules))]
            v = _u(r.normal(0, 1, 3) + UP * .35)
            q = c + v * s * rayon
            if q[1] > .16 * h and all(np.linalg.norm((q - c2) / s2) > 1.0 for c2, s2 in boules):
                p.append(q)
                d.append(v)
        return p, d
    if fleurs and L < 2:
        p, d = surface(fleurs[1] if L == 0 else fleurs[1] // 2)
        for q, v in zip(p, d):
            extra += corolle(q, v, fleurs[2], fleurs[0], fleurs[3] if len(fleurs) > 3 else "e2b84a", r, 5 if L == 0 else 4)
        out["feuillage"] = assemble(fo, *extra)
    if baies and L < 2:
        p, d = surface(nombre if L == 0 else nombre // 2)
        l = []
        for q, v in zip(p, d):
            l += fruit(q, v, taille * (1 if L == 0 else 1.25), baies, sorte, r, L)
        out["_fruits"] = assemble(*l)
        out["_fruits"]["s"] = np.full(len(out["_fruits"]["v"]), .015)
    return out


def corolle(p, d, t, couleur, coeur_, r, petales=5, ouvre=.75, forme=.62):
    """Une fleur ouverte vers d."""
    d = _u(np.asarray(d, float))
    a = _u(np.cross(d, (.31, .2, .93)))
    b = np.cross(d, a)
    k = np.arange(petales) / petales * 6.2832 + r.uniform(0, 6)
    dirs = _u((np.cos(k)[:, None] * a + np.sin(k)[:, None] * b) * ouvre + d * (1 - ouvre))
    nn = _u(np.tile(d, (petales, 1)) + dirs * .2)
    c = np.tile(rgb(couleur), (petales, 1)) * r.uniform(.85, 1.1, (petales, 1))
    f = feuilles(p + dirs * t * .5, dirs, nn, t, c, np.full(petales, 1.), np.full(petales, .03), r, .4, forme, .62)
    f["c"][0::4] = rgb(couleur) * .72
    return [f, _boulette(p + d * t * .08, t * .22, coeur_, .03)]


def _boulette(c, r, couleur, s=0., lustre=.15):
    """Une bille toute simple (8 faces), pour les cœurs de fleurs et les grains."""
    d = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    f = np.array([[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]])
    col = rgb(couleur) if isinstance(couleur, str) else np.asarray(couleur)
    return {"v": np.asarray(c, float) + d * r, "n": d.copy(), "f": f[:, ::-1].copy() if False else f, "c": np.tile(col, (6, 1)) * (.78 + .22 * d[:, 1:2]), "g": np.full(6, lustre), "ao": np.full(6, .95), "s": np.full(6, s)}


# ------------------------------------------------------------------ les herbes, les fleurs, les légumes, les grains
def touffe(L=0, graine=1, n=26, h=.5, larg=.012, rayon=.14, monte=.85, chute=.35, teintes=("33501f", "5c8232", "9ab254"), epi=None, nepi=6, segs=5):
    """Des lames qui jaillissent d'un pied ; epi : (sorte, couleur, longueur, épaisseur)."""
    r = np.random.default_rng(graine)
    if L:
        n, larg, segs = max(6, int(n * [1, .45, .25][L])), larg * [1, 1.7, 2.6][L], [5, 3, 3][L]
    P = []
    for i in range(n):
        a, q = i * 2.399, rayon * np.sqrt((i + .5) / n)
        o = np.array([np.cos(a) * q, 0, np.sin(a) * q])
        b = a + r.uniform(-.7, .7)
        d = np.array([np.cos(b), 0, np.sin(b)])
        l = h * r.uniform(.65, 1.1)
        p = arc_(o, d, l, min(.97, monte * r.uniform(.92, 1.08)), chute * r.uniform(.4, 1.3), segs)
        u = np.linspace(0, 1, segs)
        c = [_tire(t, r) for t in teintes]
        P.append(lame(p, larg * np.array([.7, 1, .92, .6, .05] if segs == 5 else [.8, 1, .05]) * r.uniform(.8, 1.2), c, np.cross(d, UP) + 1e-6, .10 * h * u ** 1.6, .3))
    if epi and L < 2:
        for i in range(nepi if L == 0 else max(2, nepi // 2)):
            a = i * 2.399 + .5
            o = np.array([np.cos(a), 0, np.sin(a)]) * rayon * .5
            d = np.array([np.cos(a), 0, np.sin(a)])
            hh = h * r.uniform(1.02, 1.35)
            p = arc_(o, d, hh, .97, .06 if epi[0] != "avoine" else .16, 5)
            P.append(tige(p, .0045 * h ** .3, .003 * h ** .3, epi[4] if len(epi) > 4 else teintes[1], 3, .10 * h * np.linspace(0, 1, 5) ** 1.6))
            P += tete(epi, p[-1], _u(p[-1] - p[-2]), r, .10 * h, L)
    return {"feuillage": assemble(*P)}


def _tire(t, r):
    c = rgb(t)
    c = np.clip(c * r.uniform(.86, 1.14), 0, 1)
    g = c ** (1 / 2.4)
    return "%02x%02x%02x" % tuple(int(round(np.clip(1.055 * x - .055 if x > .04 else x, 0, 1) * 255)) for x in g)


def tete(epi, p, d, r, s, L=0):
    """Ce qui couronne une tige : épi, panicule, massette, ombelle, plume, pompon, fleur."""
    sorte, coul, l, t = epi[:4]
    out = []
    k = 1 if L == 0 else .5
    lat = _u(np.cross(d, (.3, .1, .95)))
    av = np.cross(d, lat)
    if sorte == "epi":                          # blé, orge, seigle : des grains en chevrons et des barbes
        nb = max(4, int(l / t * 1.5 * k))
        for i in range(nb):
            u = i / nb
            for q in (-1, 1):
                a = (i % 2) * 1.57
                w = (np.cos(a) * lat + np.sin(a) * av) * q
                out.append(_boulette(p + d * l * u + w * t * .55, t * .72 * (1.1 - .5 * u) * (1 if L == 0 else 1.3), coul, s))
                if L == 0:
                    bb = p + d * l * u + w * t
                    out.append(tige([bb, bb + _u(d * 1.6 + w * .5) * l * .7], t * .10, .0006, coul, 3, s))
    elif sorte in ("avoine", "panicule"):
        nb = int((18 if sorte == "avoine" else 46) * k)
        for i in range(nb):
            u = (i + .5) / nb
            a = i * 2.399
            w = np.cos(a) * lat + np.sin(a) * av
            q = l * (.42 if sorte == "avoine" else .20) * np.sin(np.pi * min(.12 + u * .9, 1)) ** .8
            b = p + d * l * (u - .1) + w * q - UP * q * (.45 if sorte == "avoine" else .1)
            if sorte == "avoine" and L == 0:
                out.append(tige([p + d * l * (u - .1), b], t * .09, t * .06, coul, 3, s))
            out.append(_boulette(b, t * r.uniform(.7, 1.1), coul, s))
    elif sorte == "massette":
        n = 6
        q = [p + d * l * x for x in np.linspace(0, 1, n)]
        m = tige(q, t, t, coul, 7 if L == 0 else 5, s, .1)
        m["v"][:7 if L == 0 else 5] = p
        out.append(m)
        out.append(_boulette(p + d * l, t * .98, coul, s))
        out.append(tige([p + d * l, p + d * l * 1.5], t * .2, t * .05, "b79a5a", 3, s))
    elif sorte == "ombelle":
        nb = int(34 * k)
        for i in range(nb):
            a, q = i * 2.399, l * np.sqrt((i + .5) / nb)
            b = p + (np.cos(a) * lat + np.sin(a) * av) * q + d * (l * .55 - .25 * q * q / l)
            if i % 3 == 0:
                out.append(tige([p, b], t * .16, t * .12, "7f9a4c", 3, s))
            out.append(_boulette(b, t * r.uniform(.75, 1.1), coul, s))
    elif sorte == "pompon":                     # ail, oignon, linaigrette
        nb = int(30 * k)
        for i in range(nb):
            y = 1 - 2 * (i + .5) / nb
            a = i * 2.399
            q = np.sqrt(1 - y * y)
            v = np.cos(a) * q * lat + np.sin(a) * q * av + y * d
            out.append(_boulette(p + v * l, t * r.uniform(.8, 1.15), coul, s))
    elif sorte == "plume":                      # roseau à plumet
        nb = int(110 * k)
        u = np.linspace(0, 1, nb)
        a = np.arange(nb) * 2.399
        w = np.cos(a)[:, None] * lat + np.sin(a)[:, None] * av
        q = l * .16 * np.sin(np.pi * np.clip(u * .92 + .06, 0, 1)) ** .7
        c = p + np.outer(u * l, d) + w * (q * .5)[:, None]
        out.append(feuilles(c, _u(d * 1.5 + w - UP * .2), w, t * r.uniform(.8, 1.2, nb), np.tile(rgb(coul), (nb, 1)) * r.uniform(.8, 1.1, (nb, 1)), .7 + .3 * u, np.full(nb, s * 1.3), r, .2, .28))
    elif sorte == "papyrus":
        nb = int(46 * k)
        for i in range(nb):
            y = .15 + .85 * (i + .5) / nb
            a = i * 2.399
            q = np.sqrt(1 - y * y)
            v = np.cos(a) * q * lat + np.sin(a) * q * av + y * d
            out.append(tige([p, p + v * l * .6, p + v * l - UP * l * .22 * q], t * (1 if L == 0 else 1.8), t * .4, coul, 3, s))
    elif sorte == "epillet":                    # lavande, sauge : fleurs en étages
        nb = int(22 * k)
        for i in range(nb):
            u = i / nb
            a = i * 2.399
            out.append(_boulette(p + d * l * u + (np.cos(a) * lat + np.sin(a) * av) * t * (1.1 - .7 * u), t * (.95 - .45 * u), coul, s))
    return out


def rosette(L=0, graine=1, n=10, l=.34, larg=.06, monte=.7, chute=.5, teintes=("29481c", "4c7a2c", "86a648"), rayon=.03, pli=.35, lustre=.3, epi=None, ntiges=1, hepi=.5, profil=None, segs=6, fleurs=None, nerf=None):
    """Des feuilles larges en rosace (ail des ours, bette, aloès), et leur hampe. fleurs : (couleur, cœur, taille, pétales, ouverture)."""
    r = np.random.default_rng(graine)
    if L:
        n, larg, segs = max(4, int(n * [1, .7, .5][L])), larg * [1, 1.25, 1.6][L], [6, 4, 3][L]
    P = []
    pr = profil or (lambda u: np.sin(np.pi * np.clip(u * .92 + .06, 0, 1)) ** .75)
    for i in range(n):
        e = i / n
        a = i * 2.399
        d = np.array([np.cos(a), 0, np.sin(a)])
        mo = np.clip(monte * (1.25 - .65 * e), .05, .97)
        ll = l * r.uniform(.8, 1.1) * (.8 + .3 * e)
        p = arc_(d * rayon + UP * .0, d, ll, mo, chute * r.uniform(.7, 1.2), segs)
        p[:, 1] = np.maximum(p[:, 1], .008)
        u = np.linspace(0, 1, segs)
        P.append(lame(p, np.maximum(larg * pr(u), larg * .04), [_tire(t, r) for t in teintes], np.cross(d, UP), .05 * l * u ** 1.6, pli, lustre, (.45, 1)))
    if (epi or fleurs) and L < 2:
        for i in range(ntiges):
            a = i * 2.399 + 1
            d = np.array([np.cos(a), 0, np.sin(a)])
            hh = hepi * r.uniform(.8, 1.12)
            p = arc_(d * rayon * .4, d, hh, .96 if ntiges > 1 else .995, .03, 4)
            P.append(tige(p, .006 * hepi ** .4, .004 * hepi ** .4, teintes[1], 4 if L == 0 else 3, .08 * hepi * np.linspace(0, 1, 4) ** 1.6))
            v = _u(p[-1] - p[-2])
            if epi:
                P += tete(epi, p[-1], v, r, .08 * hepi, L)
            if fleurs:
                x = _u(v + d * .5 + r.normal(0, .25, 3))
                F = corolle(p[-1], x, fleurs[2], fleurs[0], fleurs[1], r, fleurs[3], fleurs[4] if len(fleurs) > 4 else .75, fleurs[5] if len(fleurs) > 5 else .62)
                if len(fleurs) > 6:             # une deuxième couronne
                    F += corolle(p[-1] + x * fleurs[2] * .1, x, fleurs[2] * .75, fleurs[0], fleurs[1], r, fleurs[3], .55, .5)
                for q in F:
                    q["s"] = np.full(len(q["v"]), .08 * hepi)
                P += F
    return {"feuillage": assemble(*P)}


def plante(L=0, graine=1, h=.5, tiges=6, feuille=.08, n=16, teintes=("29481c", "4c7a2c", "86a648"), large=.5, etale=.55, pointe=.5, gousses=None, fleurs=None, pli=.35, tombe=.2, vrille=False, epais=.006, tigec=None, sorte="f_ovale"):
    """Des tiges feuillues (ortie, pois, lentille, macre). gousses : (couleur, longueur, épaisseur, nombre)."""
    r = np.random.default_rng(graine)
    P, G = [], []
    for i in range(tiges):
        a = i * 2.399
        d = np.array([np.cos(a), 0, np.sin(a)])
        hh = h * r.uniform(.75, 1.1)
        p = arc_(d * .02, d, hh, 1 - etale * r.uniform(.5, 1.1), tombe, 6)
        p[:, 1] = np.maximum(p[:, 1], .01)
        if L < 2:
            P.append(tige(p, epais, epais * .5, tigec or teintes[1], 4 if L == 0 else 3, .07 * h * np.linspace(0, 1, 6) ** 1.5))
        q = max(3, int(n * [1, .5, .3][L]))
        u = np.linspace(.12, 1, q)
        c = np.stack([np.interp(u * 5, np.arange(6), p[:, k]) for k in range(3)], 1)
        t = _u(np.stack([np.interp(u * 5, np.arange(6), np.gradient(p[:, k])) for k in range(3)], 1))
        lat = _u(np.cross(t, UP) + 1e-6)
        s = np.where(np.arange(q) % 2 == 0, 1, -1)[:, None]
        an = np.arange(q) * 1.1 if not vrille else np.zeros(q)
        w = _u(lat * s * np.cos(an * .6)[:, None] + t * .5 + UP * .18 + r.normal(0, .15, (q, 3)))
        tl = feuille * [1, 1.6, 2.6][L] * r.uniform(.8, 1.2, q) * (1.1 - .45 * u)
        P.append(feuilles(c + w * tl[:, None] * .5, w, _u(UP + w * .2), tl, melange(teintes, .25 + .55 * u + r.normal(0, .1, q)), .55 + .45 * u, .07 * h * u, r, pli, large * 1.15, pointe, sorte))
        if gousses and L < 2:
            for k in range(gousses[3] if L == 0 else 1):
                j = r.uniform(1.5, 4.8)
                b = np.array([np.interp(j, np.arange(6), p[:, z]) for z in range(3)])
                x = _u(r.normal(0, 1, 3) * (1, .1, 1)) * gousses[1] * .25
                G.append(fuseau_(b + x * .3, b + x - UP * gousses[1], gousses[2], gousses[0]))
        if fleurs and L < 2:
            for k in range(fleurs[4] if L == 0 else 1):
                b = p[-1] + r.normal(0, 1, 3) * h * .06 - UP * k * h * .06
                P += corolle(b, d * .5 + UP + r.normal(0, .3, 3), fleurs[2], fleurs[0], fleurs[1], r, fleurs[3])
    out = {"feuillage": assemble(*P)}
    if G:
        out["_fruits"] = assemble(*G)
    return out


def fuseau_(a, b, e, couleur, s=.02):
    """Une gousse, une asperge : ventrue au milieu."""
    p = np.linspace(a, b, 5)
    m = tige(p, 1, 1, couleur, 5, s, .35)
    k = np.repeat(np.array([.15, .8, 1, .75, .1]) * e, 5)[:, None]
    m["v"] = np.repeat(p, 5, 0) + m["n"] * k
    return m


def coussin(L=0, graine=1, r0=.35, haut=.16, teintes=HETRE, feuille=.05, n=420, fleurs=None, nf=26, tf=.05):
    """Un tapis bas : mousse, camarine, saxifrage."""
    r = np.random.default_rng(graine)
    P = [coeur((0, haut * .1, 0), (r0, haut, r0), teintes, graine, 0, .9, [80, 40, 24][L], .35)]
    if L < 2:
        n, t = (n, feuille) if L == 0 else (n // 4, feuille * 2)
        k = np.arange(n) + .5
        y, a = 1 - k / n, k * 2.39996
        q = np.sqrt(1 - y * y)
        d = np.stack([np.cos(a) * q, y, np.sin(a) * q], 1)
        b = nuage(d + graine, 1.7, graine, 2)
        p = d * (r0, haut, r0) * (1 + .24 * b)[:, None] + UP * haut * .1
        nn = _u(d / (r0, haut, r0))
        P.append(feuilles(p, _u(np.cross(nn, r.normal(0, 1, (n, 3))) + nn * .7), nn, t * r.uniform(.7, 1.2, n), melange(teintes, .3 + .4 * y + .2 * b + r.normal(0, .1, n)), np.clip(.5 + .5 * y, 0, 1), np.full(n, .004), r, sorte="f_ronde"))
        if fleurs:
            for i in range(nf if L == 0 else nf // 2):
                j = r.integers(int(n * .85))
                P += corolle(p[j] + nn[j] * tf * .5, nn[j] + UP * .5, tf, fleurs if isinstance(fleurs, str) else fleurs[i % len(fleurs)], "e8c654", r, 5 if L == 0 else 4)
    m = assemble(*P)
    m["v"][:, 1] = np.maximum(m["v"][:, 1], 0)
    return {"feuillage": m}


def fougere(L=0, graine=1, n=11, l=.85, teintes=("23401a", "41702a", "7da042")):
    r = np.random.default_rng(graine)
    P = []
    for i in range(n if L == 0 else 8 if L == 1 else 6):
        a = i * 2.399
        P += palme(np.array([np.cos(a), 0, np.sin(a)]) * .04, _u(np.array([np.cos(a), 1.6, np.sin(a)])), l * r.uniform(.75, 1.1), .72, [18, 9, 5][L], l * .34, teintes, r, 0 if L == 0 else 2, False, .06, .008)
    return {"feuillage": assemble(*P)}


# ------------------------------------------------------------------ champignons, plage, bois mort, termitières
def champignons(L=0, graine=1, chapeau="7a4a2a", pied="e4d6bb", r=.07, h=.12, forme="bombe", points=None, n=3, dessous=None, epais=.4):
    rr = np.random.default_rng(graine)
    P = []
    for i in range(n):
        a = i * 2.4
        k = [1, .72, .5, .62, .45][i % 5]
        o = np.array([np.cos(a), 0, np.sin(a)]) * (0 if i == 0 else r * 1.9)
        R, H = r * k, h * k
        pen = np.array([rr.uniform(-.12, .12), 0, rr.uniform(-.12, .12)]) * H
        f = Forme()
        top = o + UP * H + pen
        if forme == "vesse":
            f.ajoute(oeuf(o + UP * R * .8, (R, R * .92, R)), chapeau, .005, lustre=.2)
        elif forme == "morille":
            f.ajoute(fuseau(o - UP * .01, top, R * .45, R * .40), pied, .01)
            f.ajoute(oeuf(top + UP * R * .9, (R * .78, R * 1.35, R * .78)), chapeau, .01)
        elif forme == "girolle":
            f.ajoute(fuseau(o - UP * .01, top, R * .22, R * .62), pied, .02)
            f.ajoute(oeuf(top, (R, R * .30, R)), chapeau, .02, lustre=.3)
            f.creuse(oeuf(top + UP * R * .38, (R * .72, R * .34, R * .72)), chapeau, .02)
        else:
            f.ajoute(fuseau(o - UP * .01, top, R * epais * 1.15, R * epais * .85), pied, .008)
            ch = oeuf(top, (R, R * (.62 if forme == "bombe" else .30), R))
            y0 = top[1] - R * .06
            f.ajoute(((lambda p, g=ch[0], y0=y0: np.maximum(g(p), y0 - p[:, 1])), ch[1], ch[2]), chapeau, .004, lustre=.5 if forme == "bombe" else .15)
            f.ajoute(oeuf(top - UP * R * .06, (R * .93, R * .10, R * .93)), dessous or pied, .004)
            if forme == "plat":
                f.ajoute(boule(top + UP * R * .28, R * .16), chapeau, .02)
        rel = (lambda p: .10 * R * np.minimum(0, -np.abs(bruit(p, 26 * .07 / r, graine)) * 2 + .4)) if forme == "morille" else None
        m = f.maille(max(R * .075, .0025), [1100, 260, 60][L] // (1 if i == 0 else 2), rel)
        if points and L < 2:                       # l'amanite et sa voilette blanche, la coulemelle et ses écailles
            v = m["v"] - top
            z = (v[:, 1] > .02 * R) & (nuage(m["v"], .55 / R, graine + 2, 1) > .34)
            m["c"][z] = rgb(points)
        P.append(m)
    m = assemble(*P)
    m["s"] = np.zeros(len(m["v"]))
    return {"argile": _sol2(m, h)}


def _sol2(m, h):
    m["ao"] = m["ao"] * np.clip(.5 + m["v"][:, 1] / h * 1.2, .5, 1)
    return m


def tronc_couche(L=0, graine=1, l=1.7, r=.17, ec=("4b3728", "806349"), mousse="5d7a2c", deux=True, champi=False):
    f = Forme()
    coeur_ = "b08a5c"
    def un(a, b, q):
        a, b = np.array(a, float), np.array(b, float)
        d = _u(b - a)
        g = fuseau(a, b, q, q * .85)
        f.ajoute(((lambda p: np.maximum(g[0](p), np.maximum((a - p) @ d - .0, (p - b) @ d))), g[1], g[2]), "6b5138", .015)
        for o, s, k in ((a, -1, 1.), (b, 1, .85)):
            f.ajoute(fuseau(o - d * s * .02, o + d * s * .004, q * k * .80, q * k * .80), coeur_, .003)
    un((-l / 2, r * .85, .0), (l / 2, r * .85, l * .08), r)
    f.ajoute(meche([(l * .1, r * 1.2, 0), (l * .2, r * 2.6, .1), (l * .24, r * 3.2, .12)], r * .28, r * .14), "6b5138", .03)
    if deux:
        un((-l * .28, r * 2.0, -l * .28), (l * .22, r * .75, l * .42), r * .78)
    m = f.maille(.02, [2600, 700, 140][L], ecorce(.018, 12, graine) if L < 2 else None)
    k = np.abs(m["c"] - rgb(coeur_)).sum(1) < .06
    c = m["c"].copy()
    _teinte(m, *ec, 5, graine)
    m["c"][k] = c[k] * (.75 + .3 * np.sin(np.linalg.norm(m["v"][k] - m["v"][k].mean(0), axis=1) * 260))[:, None]
    _mousse(m, mousse, .45, .9, graine, 9)
    out = [m]
    if champi:
        for i in range(4 if L < 2 else 2):
            q = Forme().ajoute(oeuf((-.3 + i * .16, r * 1.75 + .02 * (i % 2), .10 + .03 * (i % 2)), (.10 - .012 * i, .035, .10 - .012 * i), (18, 0, 0)), "d8c4a2", 0, lustre=.2)
            q.ajoute(meche([(-.3 + i * .16, r * 1.6, .02), (-.3 + i * .16, r * 1.72, .09)], .03, .035), "e8dcc2", .02)
            out.append(q.maille(.009, [360, 120, 40][L]))
    k = np.concatenate([~k] + [np.zeros(len(x["v"]), bool) for x in out[1:]])
    m = assemble(*out)
    m["bois"] = k
    return {"argile": _sol(m)}


def souche(L=0, graine=1, r=.27, h=.42):
    f = Forme()
    g = fuseau((0, -.1, 0), (0, h + .2, 0), r * 1.1, r * .92)
    coupe = lambda p: p[:, 1] - h - .05 * bruit(p, 5, graine)
    f.ajoute(((lambda p: np.maximum(g[0](p), coupe(p))), g[1], g[2]), "6b5138", .02)
    f.ajoute(oeuf((0, h - .015, 0), (r * .84, .022, r * .84)), "b98f5e", .006)
    rr = np.random.default_rng(graine)
    for i in range(6):
        a = i * 1.047 + rr.uniform(-.25, .25)
        d = np.array([np.cos(a), 0, np.sin(a)])
        f.ajoute(meche([d * r * .6 + UP * .24, d * r * 1.35 + UP * .07, d * r * 2.2 - UP * .08], r * .42, .03), "6b5138", .07)
    m = f.maille(.017, [2200, 600, 130][L], ecorce(.018, 11, graine) if L < 2 else None)
    k = np.abs(m["c"] - rgb("b98f5e")).sum(1) < .08
    _teinte(m, "4a3626", "7d6046", 5, graine)
    q = np.hypot(m["v"][k, 0], m["v"][k, 2])
    m["c"][k] = rgb("b98f5e") * (.74 + .26 * np.sin(q * 150))[:, None]
    z = ~k
    c = m["c"].copy()
    _mousse(m, "5d7a2c", .30, .9, graine, 9)
    m["c"][~z] = c[~z]
    m["bois"] = z
    return {"argile": _sol(m)}


def branches(L=0, graine=1, n=6, l=.8, couleurs=("4b3728", "8a6c4e"), lustre=0, epais=.018, grosse=False):
    r = np.random.default_rng(graine)
    f = Forme()
    for i in range(n):
        a = i * 2.399
        d = np.array([np.cos(a), r.uniform(.0, .10), np.sin(a)])
        o = np.array([r.uniform(-.12, .12) * l, epais * (1 + .8 * i), r.uniform(-.12, .12) * l]) - d * l * .45
        o[1] = epais * (1 + .6 * i)
        m = o + d * l * .5 + UP * .03 + r.normal(0, .03, 3) * l
        b = o + d * l * r.uniform(.8, 1.1) + UP * r.uniform(.0, .10) * l
        e = epais * (2.4 if grosse and i == 0 else 1) * r.uniform(.8, 1.2)
        f.ajoute(meche([o, m, b], e, e * .4), "6b5138", .01)
        for k in range(2 if L == 0 else 1):
            q = m + (b - m) * r.uniform(0, .6)
            f.ajoute(meche([q, q + _u(d + r.normal(0, .6, 3) * (1, .5, 1)) * l * .25], e * .5, e * .2), "6b5138", .006)
    m = f.maille(max(.007, epais * .5), [1500, 500, 150][L], None)
    m["v"][:, 1] = np.maximum(m["v"][:, 1], -.02)
    return {"argile": _teinte(m, *couleurs, 6, graine)}


def coquillages(L=0, graine=1):
    r = np.random.default_rng(graine)
    f = Forme()
    for i in range(5 if L < 2 else 3):
        a = i * 2.399
        o = np.array([np.cos(a), 0, np.sin(a)]) * (.16 if i else 0) + UP * .02
        c = ("e6d2b4", "d9b79a", "efe6d6", "c99a7c", "dcc7a4")[i]
        if i % 2 == 0:                          # une spirale
            for k in range(9):
                b, q = k * .85, .055 * .80 ** k
                f.ajoute(boule(o + np.array([np.cos(b) * q * .8, q * .5 + k * .004, np.sin(b) * q * .8]), q * .62), c, .006, lustre=.7)
        else:                                   # une coque à côtes
            g = oeuf(o, (.055, .026, .048))
            f.ajoute(((lambda p, g=g, o=o: np.maximum(g[0](p) - .003 * np.cos(np.arctan2(p[:, 0] - o[0], p[:, 2] - o[2] + .05) * 22), .0 - p[:, 1])), g[1] - .01, g[2] + .01), c, .002, lustre=.6)
    return {"argile": f.maille(.0045, [2200, 600, 120][L])}


def etoile(L=0, graine=1):
    f = Forme().ajoute(oeuf((0, .02, 0), (.06, .03, .06)), "c9814a", 0)
    for i in range(5):
        a = i * 1.2566
        d = np.array([np.cos(a), 0, np.sin(a)])
        f.ajoute(meche([UP * .02, d * .10 + UP * .018, d * .19 + UP * .008], .036, .010), "c98a50", .025, lustre=.25)
    m = f.maille(.007, [1200, 360, 90][L], (lambda p: .005 * np.maximum(0, bruit(p, 60, 3))) if L < 2 else None)
    k = np.clip(nuage(m["v"], 40, 2) * 2, 0, 1)
    m["c"] += (rgb("e8c08a") - m["c"]) * k[:, None]
    return {"argile": m}


def algues(L=0, graine=1):
    r = np.random.default_rng(graine)
    P = []
    for i in range([26, 14, 8][L]):
        a = i * 2.399
        d = np.array([np.cos(a), 0, np.sin(a)])
        l = r.uniform(.25, .6)
        u = np.linspace(0, 1, 6)
        p = d * .05 + np.outer(u * l, d) + np.outer(np.sin(u * 7 + i) * .05, np.cross(d, UP)) + np.outer(.03 + .025 * np.sin(u * 9 + i), UP)
        P.append(lame(p, .022 * [1, 1.5, 2][L] * (1.1 - .7 * u), ("2c2a14", "4d4a1e", "6f6a2c"), np.cross(d, UP), 0, .3, .9))
    return {"feuillage": assemble(*P)}


def termitiere(L=0, graine=1, h=2.3, c=("7e4a2c", "b5744a")):
    r = np.random.default_rng(graine)
    f = Forme().ajoute(meche([(0, -.1, 0), (.03, h * .5, 0), (.08, h, .02)], h * .19, h * .035), "9c603c", .1)
    for i in range(8):
        a = i * 2.399
        d = np.array([np.cos(a), 0, np.sin(a)])
        q, y = h * r.uniform(.14, .30), h * r.uniform(.25, .68)
        f.ajoute(meche([d * q * 1.1 - UP * .1, d * q * .95 + UP * y * .5, d * q * .7 + UP * y], h * .09, h * .025), "9c603c", .09)
    m = f.maille(.045, [2400, 700, 150][L], (lambda p: .035 * nuage(p, 3, graine) + .02 * bruit(p * (3, .7, 3), 4, graine)) if L < 2 else None)
    return {"argile": _sol(_teinte(m, *c, 2.4, graine, .6))}


def fourmiliere(L=0, graine=1):
    r = np.random.default_rng(graine)
    f = Forme().ajoute(oeuf((0, -.05, 0), (.55, .48, .55)), "6b4a2e", 0)
    f.ajoute(oeuf((.05, .30, .0), (.25, .22, .25)), "6b4a2e", .15)
    f.creuse(oeuf((.10, .34, .24), (.055, .05, .07)), "2a1a10", .03)
    m = _teinte(f.maille(.022, [1500, 420, 110][L], (lambda p: .02 * nuage(p, 9, graine)) if L < 2 else None), "4a3220", "8a6440", 9, graine)
    if L < 2:                                   # les aiguilles et brindilles du dôme
        n = 420 if L == 0 else 100
        i = r.choice(len(m["v"]), n)
        nn = m["n"][i]
        d = _u(np.cross(nn, r.normal(0, 1, (n, 3))) + nn * .25)
        fe = feuilles(m["v"][i] + nn * .008, d, nn, .10 * (1 if L == 0 else 1.7), melange(("5a3c24", "9a7446", "c49a62"), r.uniform(0, 1, n)), np.full(n, .85), np.zeros(n), r, .1, .13)
        m = assemble(dict(m, s=np.zeros(len(m["v"]))), fe)
    return {"argile": _sol(m)}


# ------------------------------------------------------------------ les rochers
def rocher(L=0, graine=1, t=(.95, .70, .8), teintes=("6f6d67", "a6a298"), mousse=None, force=.9, strates=0, colonnes=0, galet=False, neige=False, lichen=None, seuil=.62, **k):
    """Une roche cassée, aux pans francs et aux arêtes vives (cassure.py) ; seul le galet de rivière est rond."""
    import cassure
    t = np.array(t, float)
    if galet:
        r = np.random.default_rng(graine)

        def f(p):
            q = p / t
            return (np.linalg.norm(q * (1 + .10 * np.sin(q[:, [1, 2, 0]] * 2.1 + graine)), axis=1) - 1) * t.min()
        m = Forme().ajoute((f, -t * 1.2, t * 1.2), teintes[0], 0).maille(.05 * max(t), [420, 120, 36][L], lambda p: .02 * t.min() * nuage(p, 2.4 / t.min(), graine))
        _teinte(m, *teintes, 1.4 / t.min(), graine, .55)
        m["c"] *= r.uniform(.82, 1.12)
    elif colonnes:
        m = cassure.prismes(t * (1, 1.25, 1), graine, teintes, L)
    elif strates:
        m = cassure.bancs(t, graine, teintes, L, max(3, round(strates / 3)), **k)
    else:
        m = cassure.casse(t, graine, teintes, L, **k)
    m.pop("_p", None)
    if not colonnes:
        m["v"][:, 1] += t[1] * (.42 if not galet else .6)
    if lichen:
        k = np.clip((nuage(m["v"], 3.2 / t.min(), graine + 21) - .12) * 9, 0, 1) * np.clip(m["n"][:, 1] + .8, 0, 1)
        m["c"] += (melange(lichen, .5 + .5 * nuage(m["v"], 1.1 / t.min(), graine + 4) * 1.6) - m["c"]) * (k * .85)[:, None]
    if mousse:
        _mousse(m, mousse, seuil, force, graine)
    if neige:
        k = np.clip((m["n"][:, 1] - .35 + .3 * nuage(m["v"], 2, graine)) * 5, 0, 1)
        m["c"] += (rgb("eef4fb") - m["c"]) * k[:, None]
        m["ao"] = m["ao"] + (1 - m["ao"]) * k * .6
    m["g"] = np.full(len(m["v"]), .8) if neige else m["g"]
    m["s"] = np.zeros(len(m["v"]))
    return {"argile": _sol(m)}


def _hash(i, j, g):
    return (np.sin(i * 127.1 + j * 311.7 + g * 74.7) * 43758.5453) % 1


def amas(L=0, graine=1, n=8, etendue=.8, t=.34, **k):
    """Plusieurs pierres ensemble : galets, kopje."""
    r = np.random.default_rng(graine)
    P = []
    pile = k.pop("pile", False)
    for i in range(n):
        a = i * 2.399
        q = etendue * np.sqrt(i / n)
        s = t * r.uniform(.55, 1.1) * (1.25 - .6 * i / n)
        m = rocher(L, graine * 20 + i, (s * r.uniform(1, 1.35), s * r.uniform(.6, .95 if pile else .7), s), **k)["argile"]
        m.pop("_p", None)
        m["v"] = m["v"] + (np.cos(a) * q, (t * 1.1 * max(0, 1 - i / 4) if pile and i < 4 else 0), np.sin(a) * q)
        P.append(m)
    return {"argile": assemble(*P)}


def lierre(L=0, graine=1):
    o = rocher(L, graine, (.95, .85, .8), ("6a675e", "9a958a"), "5d7a2c")
    m = o["argile"]
    r = np.random.default_rng(graine)
    if L == 2:
        k = nuage(m["v"], 1.6, graine) > -.1
        m["c"][k] = rgb("35581f")
        return o
    n = 900 if L == 0 else 220
    tri = m["v"][m["f"]].mean(1)
    k = np.where((nuage(tri, 1.6, graine) > -.05) & (tri[:, 1] > .02))[0]
    i = r.choice(k, n)
    nn = _u(m["n"][m["f"][i]].mean(1))
    p = tri[i] + nn * .03 + np.cross(nn, r.normal(0, .04, (n, 3)))
    d = _u(np.cross(nn, r.normal(0, 1, (n, 3))) - UP * .6 + nn * .3)
    o["feuillage"] = feuilles(p, d, nn, .11 * (1 if L == 0 else 1.9) * r.uniform(.7, 1.2, n), melange(("1f3f1a", "3c6a26", "6f9440"), r.uniform(.1, .95, n)), .6 + .4 * np.clip(tri[i][:, 1], 0, 1), np.full(n, .004), r, .4, 1.1, .4, "f_lierre")
    return o


# ------------------------------------------------------------------ cactus et plantes grasses
def cactus(L=0, graine=1, genre="colonne", h=2.4):
    r = np.random.default_rng(graine)
    f, c = Forme(), "5f8a48"
    if genre == "colonne":
        for i in range(9):
            a = i * 2.399
            q = .16 * np.sqrt(i)
            hh = h * (1 - .055 * i) * r.uniform(.85, 1.05)
            o = np.array([np.cos(a) * q, 0, np.sin(a) * q])
            f.ajoute(meche([o * .6 - UP * .1, o * 1.1 + UP * hh * .3, o * 1.25 + UP * hh], .105, .095), c, .01, lustre=.3)
    elif genre == "euphorbe":
        f.ajoute(meche([(0, -.1, 0), (0, h * .35, 0)], .16, .15), "6d5a3c", .05)
        for i in range(15):
            a = i * 2.399
            q = h * .30 * np.sqrt((i + .5) / 15)
            d = np.array([np.cos(a), 0, np.sin(a)])
            y = h * (1 - .22 * (i / 15))
            f.ajoute(meche([UP * h * .30, d * q + UP * h * .46, d * q * 1.12 + UP * y], .075, .06), c, .03, lustre=.3)
    else:                                          # figuier de Barbarie : des raquettes les unes sur les autres
        pr = [(np.array([0, .0, 0]), 0., 1.)]
        for i in range(17):
            o, a, k = pr[min(i // 2, len(pr) - 1)] if i else pr[0]
            b = a + r.uniform(-1.3, 1.3) if i else 0
            pen = r.uniform(-.75, .75) if i else 0
            d = _u(np.array([np.sin(pen) * np.cos(b), np.cos(pen), np.sin(pen) * np.sin(b)]))
            s = .26 * (1 - .022 * i)
            m = o + d * s * .95
            f.ajoute(oeuf(m, (s * .72, s, s * .20), (np.degrees(np.arcsin(np.clip(d[2], -1, 1))), np.degrees(b), -np.degrees(np.arcsin(np.clip(d[0], -1, 1))))), c, .012, lustre=.35)
            pr.append((o + d * s * 1.8, b, k))
    m = f.maille(.024, [4200, 1100, 240][L])
    v = m["v"]
    if genre != "raquette":                        # les côtes : creux sombres, arêtes claires
        k = .5 + .5 * np.cos(np.arctan2(m["n"][:, 0], m["n"][:, 2]) * 9)
        m["c"] = melange(("2f5530", "4f7c45", "8fae6a"), .15 + .8 * k)
    else:
        m["c"] = melange(("3c6436", "5f8a48", "9ab56a"), .5 + .5 * nuage(v, 3, graine))
        k = (np.sin(v[:, 0] * 60) * np.sin(v[:, 1] * 60) * np.sin(v[:, 2] * 60)) > .35
        m["c"][k] *= .72
    out = {"argile": _sol(m)}
    if genre == "raquette" and L < 2:
        i = np.where((v[:, 1] > h * .45) & (m["n"][:, 1] > .45))[0]
        i = r.choice(i, min(16, len(i)), False)
        l = [fuseau_(v[j] - m["n"][j] * .01, v[j] + _u(m["n"][j] + UP * .4) * .10, .032, ("b4384a", "c9604a")[j % 2], 0) for j in i]
        out["_fruits"] = assemble(*l)
    if L == 0:                                     # les épines
        i = r.choice(len(v), 420)
        e = []
        nn = m["n"][i]
        out["feuillage"] = feuilles(v[i] + nn * .018, nn, _u(np.cross(nn, UP) + 1e-3), .04, np.tile(rgb("e6dcc0"), (420, 1)), np.ones(420), np.zeros(420), r, 0, .06)
    return out


def melon(L=0, graine=1):
    o = plante(L, graine, 1.0, 5, .20, 9, ("35551f", "5d8433", "93ac52"), .85, .97, .4, tombe=.02, epais=.008)
    r = np.random.default_rng(graine)
    P = []
    for i in range(3):
        a = i * 2.1 + .4
        c = np.array([np.cos(a) * .34, .13, np.sin(a) * .34])
        m = Forme().ajoute(oeuf(c, (.145, .13, .145)), "8fae5a", 0, lustre=.5).maille(.014, [700, 220, 60][L])
        q = np.arctan2(m["v"][:, 0] - c[0], m["v"][:, 2] - c[2])
        k = np.clip(np.sin(q * 9 + 1.2 * bruit(m["v"], 14, 3)) * 3, 0, 1)
        m["c"] += (rgb("3f6a2c") - m["c"]) * (k * .85)[:, None]
        P.append(m)
    o["_fruits"] = assemble(*P)
    o["_fruits"]["s"] = np.zeros(len(o["_fruits"]["v"]))
    return o


def chou(L=0, graine=1):
    o = rosette(L, graine, 13, .30, .115, .55, .35, ("4a7068", "6f9a90", "b5cfc2"), .03, .45, .4)
    P = [o["feuillage"], coeur((0, .12, 0), (.11, .11, .11), ("5c8a80", "86ada0", "c4dacd"), graine, 0, 1, 40)]
    return {"feuillage": assemble(*P)}


def au_pied(o, y):
    for m in o.values():
        m["v"][:, 1] += y
    return o


# ------------------------------------------------------------------ la liste
V = dict
JAUNE = ("8a6f34", "bfa050", "e6cf86")
SEC = ("7d6a3a", "b39a58", "dcc88c")
OLIVE = ("33402c", "566848", "84936c", "b4bd96")
GLAUQUE = ("2c4a44", "4d756a", "83a694", "bccdb4")
SOMBRE = ("16291a", "28452a", "456a38", "7a9450")
MER = ("33583a", "5a8250", "93ab6a")
f_, c_, b_ = feuillu, conifere, buisson
MODELES = {
    # arbres
    "chene": (f_, V(graine=1)), "chene2": (f_, V(graine=4, h=6.6)),
    "hetre": (f_, V(graine=7, h=8.0, teintes=HETRE, ec=("6d6a62", "9b968a"), feuille=.21, large=.8, tronc=.32)),
    "frene": (f_, V(graine=11, h=8.2, teintes=("2a4a22", "456f30", "6b923e", "97b356", "c0cd74"), ec=("5f584c", "8f8674"), genre="leger", large=1.05, tronc=.30, feuille=.22)),
    "bouleau": (f_, V(graine=12, h=8., genre="leger", teintes=("3f6224", "648c33", "8fb046", "bccb63"), ec=("cfc9bc", "f0ece2"), taches="2a2622", feuille=.17, n=4200, large=.62, tronc=.17, haut=.30, mousse=0)),
    "saule": (f_, V(graine=13, h=7., genre="pleureur", teintes=("46652c", "6d8f3c", "9ab255", "c6d07e"), ec=("4f4334", "80705a"), feuille=.20, n=2600, tronc=.36)),
    "peuplier": (f_, V(graine=14, h=9., genre="colonne", teintes=("2f5423", "4f7d2f", "7ba241", "aebf60"), ec=("5d5647", "908770"), feuille=.20, n=4000, tronc=.26, haut=.12)),
    "pin": (f_, V(graine=15, h=8., genre="etages", teintes=("1f3b24", "38602f", "5d843f", "8fa85c"), ec=("6b412a", "a8673f"), feuille=.26, n=3600, large=.8, tronc=.27, haut=.44, forme=.2, mousse=0)),
    "sapin": (c_, V(graine=1)), "sapin2": (c_, V(graine=5, h=7.2)),
    "acacia": (f_, V(graine=16, h=6.4, genre="parasol", teintes=("3c5524", "5f7c31", "8a9e47", "b6bd6b"), ec=("4c3a2a", "806a50"), feuille=.17, n=4200, large=1.15, tronc=.27, haut=.42, tors=2.2, mousse=0)),
    "palmier": (palmier, V(graine=17)),
    "arbre_mort": (mort, V(graine=18)),
    "baobab": (f_, V(graine=19, h=7., genre="parasol", teintes=("3f5a2a", "617f35", "8ca048", "b4bb68"), ec=("7a6857", "a8937c"), feuille=.20, n=2400, large=.95, tronc=1.0, haut=.62, mousse=0)),
    "dragonnier": (f_, V(graine=20, h=5., genre="parasol", teintes=("2f5238", "4c7a4c", "7ba068", "b0c48c"), ec=("7c7266", "a89d8c"), feuille=.34, n=2600, large=.95, tronc=.34, haut=.46, forme=.14, mousse=0)),
    "cedre": (f_, V(graine=21, h=7.4, genre="etages", teintes=("1f3a30", "385a44", "5a7c58", "8fa47c"), ec=("4b3a2e", "7d6350"), feuille=.24, n=4600, large=1.15, tronc=.42, haut=.22, mousse=0)),
    "meleze": (c_, V(graine=22, h=8., teintes=("3f5f28", "63893a", "93ad52", "c4cc7a"), n=2000, etages=11, large=.20, ec=("5a4334", "8a6a50"))),
    "if": (f_, V(graine=23, h=5.4, teintes=("13261a", "223f26", "3a5c32", "688047"), ec=("53342a", "8a5a45"), feuille=.17, n=4600, large=1.05, tronc=.44, haut=.22)),
    "acacia_epineux": (f_, V(graine=24, h=4.2, genre="parasol", teintes=("4b5a2a", "6f7e38", "98a052", "bfbd78"), ec=("463425", "7a604a"), feuille=.13, n=2600, large=1.1, tronc=.17, haut=.40, tors=2, mousse=0)),
    "kigelia": (f_, V(graine=25, h=7., teintes=("2c4a22", "4a7030", "709340", "a0b159"), ec=("6a5a48", "96836a"), feuille=.27, n=4200, large=1.15, tronc=.44, fruits=("8a7350", .22, 16, "poire"), mousse=0)),
    "saule_tetard": (f_, V(graine=26, h=4.6, genre="cepee", teintes=("4a6a30", "71933f", "9fb65a", "cbd486"), ec=("4f4334", "80705a"), feuille=.18, n=3200, large=.85, tronc=.36)),
    "cypres_chauve": (c_, V(graine=27, h=7.6, teintes=("33552c", "557d3b", "82a24e", "b3bf72"), n=2400, etages=12, large=.23, tronc=.38, base=.22, tombe=.5, ec=("6b4a38", "a07a5e"))),
    "aulne_glutineux": (f_, V(graine=28, h=7.8, genre="cone", cones="2f2620", teintes=("203a1e", "38602a", "578036", "86a04c"), ec=("413a32", "6f655a"), feuille=.22, large=.75, tronc=.24)),
    "aulne_blanc": (f_, V(graine=33, h=7.4, genre="cone", teintes=("3c5636", "5d7c4c", "879f6a", "b3bf92"), ec=("6f6f6a", "a9a8a0"), feuille=.17, large=.92, tronc=.15, haut=.26, tiges=3, mousse=0, cones="4a3526")),
    "aulne_blanc2": (f_, V(graine=36, h=6.2, genre="cone", teintes=("3c5636", "5d7c4c", "879f6a", "b3bf92"), ec=("6f6f6a", "a9a8a0"), feuille=.17, large=1.0, tronc=.14, haut=.22, tiges=2, mousse=0, cones="4a3526")),
    "epicea_nain": (c_, V(graine=29, h=3.4, n=1500, etages=9, large=.26, tronc=.11, aig=.26)),
    "meleze_dahurie": (c_, V(graine=30, h=5.6, teintes=("4b6630", "728c40", "a0ad58", "ccc97e"), n=1300, etages=9, large=.17, tronc=.14, aig=.32, ec=("5a4334", "8a6a50"))),
    "bouleau_nain": (b_, V(graine=31, h=1.25, large=1.1, teintes=("4a5a26", "70803a", "9ba24e", "c2b868"), feuille=.09, n=1500, tiges=8)),
    # arbres fruitiers
    "pommier": (f_, V(graine=41, h=4.2, teintes=("2c4a24", "497034", "71954a", "a3b86c"), ec=("4e4236", "82715e"), feuille=.19, n=3800, large=1.12, tronc=.19, haut=.34, tors=2.4, fruits=(("c23b30", "d06a3a", "b9c04c"), .115, 70, "rond"))),
    "poirier": (f_, V(graine=42, h=4.8, teintes=("26431f", "42692c", "678b3e", "98ac58"), ec=("5a5148", "8a7e70"), feuille=.18, n=3600, large=.75, tronc=.17, haut=.30, fruits=(("b8b04a", "c9a648"), .10, 56, "poire"))),
    "merisier": (f_, V(graine=43, h=4.5, teintes=("234a1f", "3f7429", "689a39", "9fbd55"), ec=("4a2f28", "7d564a"), feuille=.19, n=3800, large=1.05, tronc=.18, haut=.36, fruits=(("8a1626", "b3202c"), .055, 60, "grappe"))),
    "prunier": (f_, V(graine=44, h=4.4, teintes=("284638", "44694a", "6c8e5c", "a0b47c"), ec=("4d443c", "7c7064"), feuille=.18, n=3600, large=.95, tronc=.17, haut=.34, fruits=(("4c3f7a", "6a4f8e"), .085, 80, "rond"))),
    "noyer": (f_, V(graine=45, h=5., teintes=("3a5626", "5b7d35", "86a04a", "b2bd6c"), ec=("6b655a", "989082"), feuille=.25, n=3400, large=.98, tronc=.23, haut=.36, fruits=("7d9a48", .10, 60, "rond"))),
    "chataignier": (f_, V(graine=46, h=5.2, teintes=("28481f", "456f2b", "6c913a", "9db052"), ec=("51453a", "85776a"), feuille=.25, n=3400, large=1.05, tronc=.27, haut=.34, fruits=("b9b85a", .10, 80, "bogue"))),
    "noisetier": (f_, V(graine=47, h=3.6, genre="cepee", teintes=("31521f", "54802e", "82a53f", "b2c25f"), ec=("6a5240", "9a7c62"), feuille=.21, n=2600, tronc=.16, fruits=("b98a52", .06, 60, "grappe"))),
    "figuier": (f_, V(graine=48, h=4., teintes=("2c5228", "4a7c38", "76a04c", "a7bd6c"), ec=("8a857a", "b9b3a6"), feuille=.26, n=1700, large=1.25, tronc=.18, haut=.26, tors=2.5, fruits=(("5b3a5e", "7f8f4a"), .085, 50, "poire"), mousse=0)),
    "olivier": (f_, V(graine=49, h=4., teintes=OLIVE, ec=("6b6256", "9c9282"), feuille=.17, n=4200, large=1.1, tronc=.26, haut=.30, tors=3, fruits=(("3b3a2c", "6d7a3c"), .05, 90, "rond"), mousse=0)),
    "marula": (f_, V(graine=50, h=4.8, teintes=("3a5a2a", "5c8036", "88a24a", "b7bf6e"), ec=("8d8270", "b5a992"), feuille=.19, n=3600, large=1.2, tronc=.23, haut=.40, fruits=(("d9c65a", "c4cc62"), .08, 90, "rond"), mousse=0)),
    "jujubier": (f_, V(graine=51, h=4., teintes=("33501f", "557a2e", "819d40", "b0b85e"), ec=("4f3a2c", "866850"), feuille=.15, n=3600, large=1., tronc=.17, haut=.36, tors=2.6, fruits=("a4512c", .055, 100, "rond"), mousse=0)),
    "dattier": (palmier, V(graine=52, h=5.6, l=2.0, tronc=.19, courbe=.15, larg=.42, teintes=("2d4a34", "4b7050", "7a9868", "b0bb84"), fruits="8f4a22")),
    "pistachier": (f_, V(graine=53, h=4.6, teintes=("22401f", "3d632c", "62843c", "92a454"), ec=("54483c", "887866"), feuille=.17, n=4000, large=1.15, tronc=.26, haut=.30, tors=2, fruits=(("b06a5a", "c9a878"), .045, 60, "grappe"))),
    "sorbier": (f_, V(graine=54, h=4.6, genre="leger", teintes=("315424", "537e32", "80a046", "b0b962"), ec=("6d6458", "9a9082"), feuille=.17, n=2600, large=.8, tronc=.13, haut=.32, fruits=(("c4401f", "b03018"), .048, 46, "ombelle"))),
    # buissons à baies
    "ronce": (b_, V(graine=61, h=1.15, teintes=("1f3a1c", "386028", "5d8436", "8fa352"), feuille=.14, baies=("2a1830", "3a1a34", "7a2436"), taille=.055, sorte="grappe", nombre=24, tiges=9)),
    "framboisier": (b_, V(graine=62, h=1.15, large=.85, teintes=("35582a", "588236", "86a64a", "b6c672"), feuille=.15, baies=("b8263a", "cf4a48"), taille=.06, nombre=60, tiges=9)),
    "myrtillier": (b_, V(graine=63, h=.85, teintes=("2a4a34", "46704a", "6f955f", "a2b880"), feuille=.085, baies=("33406e", "46558c"), taille=.045, nombre=110)),
    "sureau": (b_, V(graine=64, h=1.75, teintes=("264620", "44702e", "6f973e", "a2b75c"), feuille=.18, baies="1f1524", taille=.032, sorte="ombelle", nombre=26, tiges=8)),
    "groseillier": (b_, V(graine=65, h=1.15, teintes=("2f5226", "4f7c34", "7da04a", "adc06a"), feuille=.13, baies=("c4222e", "d8483a"), taille=.038, sorte="grappe", nombre=34, tiges=7)),
    "eglantier": (b_, V(graine=66, h=1.4, teintes=("2a4a22", "47702e", "729440", "a3b45e"), feuille=.10, baies=("b8391e", "c9542a"), taille=.055, nombre=56, tiges=10)),
    "genevrier": (b_, V(graine=67, h=1.1, large=1.15, teintes=("24443f", "3f685a", "6a8f78", "a2b89c"), feuille=.13, bosses=.5, baies="3c4a70", taille=.04, nombre=80)),
    "arbousier": (b_, V(graine=68, h=1.7, teintes=("1f4322", "3a6b2f", "62913f", "98b25a"), feuille=.15, baies=("c4372a", "d8763a"), taille=.085, nombre=46, tiges=6)),
    "cassissier": (b_, V(graine=69, h=1.2, teintes=("2c4d24", "4a7631", "769b44", "a8bb62"), feuille=.14, baies="1c1626", taille=.045, sorte="grappe", nombre=30, tiges=7)),
    "airelle": (b_, V(graine=70, h=.55, large=1.3, teintes=("1f4022", "386530", "5f8c40", "94ae5c"), feuille=.065, baies=("b3202e", "cc3a38"), taille=.045, nombre=90)),
    "camarine": (coussin, V(graine=71, r0=.55, haut=.24, teintes=SOMBRE, feuille=.06, n=700)),
    "canneberge": (coussin, V(graine=72, r0=.6, haut=.16, teintes=("24461f", "42702a", "74973c", "a8b65a"), feuille=.055, n=600)),
    "plaquebiere": (rosette, V(graine=73, n=5, l=.20, larg=.075, monte=.5, chute=.5, ntiges=2, hepi=.20, epi=("pompon", "e0a23a", .032, .017))),
    "argousier": (b_, V(graine=74, h=1.6, teintes=("3d5848", "638069", "93a988", "c4cda8"), feuille=.11, bosses=.45, baies=("d88a24", "e0a03a"), taille=.032, sorte="grappe", nombre=48, tiges=9)),
    "fraisier": (rosette, V(graine=75, n=9, l=.20, larg=.055, monte=.62, chute=.55, ntiges=3, hepi=.17, epi=("epillet", "c0242c", .03, .022))),
    "prunellier": (b_, V(graine=76, h=1.5, teintes=("1c321c", "304f28", "527339", "82954f"), feuille=.09, n=1700, baies=("2b3158", "3f4676"), taille=.05, nombre=90, tiges=9)),
    "aubepine": (b_, V(graine=77, h=1.6, teintes=("264420", "42682c", "6c8f3f", "9fae5c"), feuille=.10, baies=("a3201f", "b8392a"), taille=.042, nombre=110, tiges=8)),
    "cornouiller": (b_, V(graine=78, h=1.6, teintes=("2c4d23", "4d7a30", "7da044", "b0bb60"), feuille=.15, baies=("a81f26", "c43c2c"), taille=.055, nombre=70, tiges=7)),
    "vigne_sauvage": (b_, V(graine=79, h=1.5, large=.9, teintes=("345a26", "558634", "86a94a", "b9c86e"), feuille=.22, n=800, baies=("2c2050", "3f2d66"), taille=.06, sorte="grappe", nombre=16, tiges=9)),
    "grewia": (b_, V(graine=80, h=1.5, teintes=("33481f", "566d30", "82903f", "b0ae62"), feuille=.11, baies=("9c4a26", "b9702e"), taille=.045, nombre=80, tiges=9)),
    "salvadora": (b_, V(graine=81, h=1.6, teintes=("30502c", "52773f", "819a58", "b2bb7e"), feuille=.10, bosses=.5, baies=("a53a4e", "c76a6a"), taille=.035, sorte="grappe", nombre=26, tiges=8)),
    # buissons
    "buisson_vert": (b_, V(graine=91, h=1.15)), "buisson_vert2": (b_, V(graine=92, h=1.35, large=.85, teintes=("2b4a22", "4a7230", "769740", "aab95c"), feuille=.11)),
    "genet": (b_, V(graine=93, h=1.3, large=.85, teintes=("2f5226", "4d7a34", "7c9c48", "adb765"), feuille=.10, bosses=.5, tiges=12, fleurs=("e8c22c", 130, .055, "d9a61e"))),
    "bruyere": (coussin, V(graine=94, r0=.55, haut=.36, teintes=("3a2f38", "5a4660", "84607e", "a98aa0"), feuille=.055, n=800, fleurs=("9a5f96", "b27aa8"), nf=60, tf=.03)),
    "epineux_sec": (mort, V(graine=95, h=1.3, tronc=.045, nb=13, fin=4, ec=("5c4a3a", "9a8068"))),
    "saule_arctique": (b_, V(graine=96, h=.6, large=1.5, teintes=("34502f", "567548", "84986a", "b6bc92"), feuille=.08, tiges=7)),
    "epineux_savane": (b_, V(graine=97, h=1.35, teintes=("5a5026", "82743a", "a89a54", "ccc080"), feuille=.08, n=700, bosses=.6, tiges=14)),
    "houx": (b_, V(graine=98, h=1.6, large=.85, teintes=("12301a", "214c25", "3c6e30", "74944a"), feuille=.12, baies="b81f22", taille=.045, nombre=50)),
    # herbes
    "graminees": (touffe, V(graine=101, n=34, h=.42)), "herbe_haute": (touffe, V(graine=102, n=44, h=.95, rayon=.2, larg=.014, epi=("panicule", "d8c07c", .22, .008), nepi=12, teintes=("41602a", "7a9440", "c4b768"))),
    "ble_sauvage": (touffe, V(graine=103, n=18, h=.55, epi=("epi", "a9b45c", .12, .012), nepi=7, teintes=("36581f", "668c34", "a6b858"))),
    "herbe_seche": (touffe, V(graine=104, n=34, h=.42, teintes=SEC)), "fougere": (fougere, V(graine=105)),
    "joncs": (touffe, V(graine=106, n=30, h=.85, larg=.008, monte=.96, chute=.08, rayon=.10, teintes=("27452c", "46704a", "7f9a60"), epi=("massette", "6b3f22", .09, .014), nepi=5)),
    "herbe_alpine": (touffe, V(graine=107, n=40, h=.20, larg=.009, rayon=.17, teintes=("3a6226", "689237", "a0b856"))),
    "herbe_savane": (touffe, V(graine=108, n=52, h=.9, larg=.013, rayon=.24, teintes=("7c6428", "b28f3e", "dcc074"))),
    "herbe_elephant": (touffe, V(graine=109, n=46, h=1.7, larg=.020, rayon=.22, teintes=("4c5f28", "8c8f44", "cdb876"), epi=("plume", "cda870", .30, .06), nepi=9)),
    "carex": (touffe, V(graine=110, n=26, h=.5, chute=.7, monte=.78, larg=.015, teintes=("274c1f", "4b7c2f", "86a648"))),
    "mousse_toundra": (coussin, V(graine=111, r0=.42, haut=.10, teintes=("6d7a5c", "94a07a", "c0b27c", "c98e4c"), feuille=.035, n=520)),
    "oyat": (touffe, V(graine=112, n=36, h=.75, larg=.010, teintes=("6b7f5c", "9caa80", "d2cda6"), epi=("panicule", "ddd0a4", .16, .008), nepi=7)),
    # fleurs
    "fleurs_blanches": (plante, V(graine=121, h=.34, tiges=11, feuille=.055, n=8, etale=.35, fleurs=("f2efe4", "e0b43c", .042, 6, 2))),
    "fleurs_roses": (plante, V(graine=122, h=.34, tiges=11, feuille=.055, n=8, etale=.35, fleurs=("d98aa6", "f0dc9a", .046, 5, 2))),
    "fleurs_bleues": (plante, V(graine=123, h=.34, tiges=11, feuille=.055, n=8, etale=.35, fleurs=("6b82c8", "efe3a8", .042, 5, 2))),
    "fleurs_melees": (plante, V(graine=124, h=.38, tiges=13, feuille=.055, n=8, etale=.4, fleurs=("c8506a", "e8c84c", .046, 5, 2))),
    "linaigrette": (touffe, V(graine=125, n=20, h=.32, larg=.006, epi=("pompon", "f6f4ee", .028, .016), nepi=8)),
    "pavot_arctique": (rosette, V(graine=126, n=12, l=.13, larg=.02, ntiges=5, hepi=.28, fleurs=("e8c638", "b9c04c", .05, 4, .6, 1.05))),
    "saxifrage": (coussin, V(graine=127, r0=.30, haut=.09, teintes=HETRE, feuille=.035, n=420, fleurs=("b03a62", "cf6a8a"), nf=30, tf=.026)),
    "panicaut": (plante, V(graine=128, h=.55, tiges=6, feuille=.12, n=9, teintes=("3d6272", "6a90a0", "a8c2cc"), etale=.4, pointe=.35, fleurs=("5a7aa8", "3f5c86", .06, 8, 2))),
    "coquelicots": (plante, V(graine=129, h=.48, tiges=8, feuille=.07, n=5, etale=.22, fleurs=("c4281f", "201a18", .062, 5, 1))),
    "pissenlits": (rosette, V(graine=130, n=13, l=.19, larg=.028, monte=.35, chute=.3, ntiges=4, hepi=.21, fleurs=("eec22a", "d99a18", .034, 12, .8, .5, 1))),
    "edelweiss": (rosette, V(graine=131, n=11, l=.12, larg=.016, teintes=("6f8068", "9caa8e", "d0d6c4"), ntiges=5, hepi=.17, fleurs=("eceee4", "d9c25a", .038, 8, .9, .42))),
    "lavande": (touffe, V(graine=132, n=26, h=.30, larg=.006, monte=.92, teintes=("4d6650", "7a9078", "aab89c"), epi=("epillet", "6d5aa8", .10, .012), nepi=18)),
    "orchidee": (rosette, V(graine=133, n=6, l=.17, larg=.028, ntiges=2, hepi=.36, epi=("epillet", "a05aa8", .14, .020))),
    # légumes, grains, plantes d'eau et de désert
    "lentille_sauvage": (plante, V(graine=141, h=.42, tiges=9, feuille=.045, n=18, gousses=("a3ad5a", .035, .009, 3))),
    "pois_sauvage": (plante, V(graine=142, h=.62, tiges=7, feuille=.085, n=12, large=.7, gousses=("8fb548", .10, .012, 3), teintes=("335a26", "578836", "8fb04c"))),
    "pois_chiche_sauvage": (plante, V(graine=143, h=.45, tiges=8, feuille=.05, n=18, gousses=("b0b468", .035, .015, 3), teintes=("3c5a2a", "648040", "98a860"))),
    "vesce": (plante, V(graine=144, h=.5, tiges=8, feuille=.05, n=18, fleurs=("7a62b0", "c0b0dc", .036, 4, 3))),
    "carotte_sauvage": (rosette, V(graine=145, n=12, l=.32, larg=.035, ntiges=4, hepi=.62, epi=("ombelle", "f2efe2", .07, .012))),
    "ail_des_ours": (rosette, V(graine=146, n=9, l=.32, larg=.045, monte=.75, ntiges=3, hepi=.30, epi=("pompon", "f4f3ea", .034, .012))),
    "oignon_sauvage": (touffe, V(graine=147, n=14, h=.38, larg=.009, rayon=.05, monte=.9, chute=.15, teintes=("35603c", "58885a", "8fae7a"), epi=("pompon", "8f7ac0", .040, .013), nepi=3)),
    "asperge_sauvage": (touffe, V(graine=148, n=16, h=.30, larg=.005, rayon=.10, epi=("epillet", "5f8a3a", .10, .013), nepi=8)),
    "ortie": (plante, V(graine=149, h=.75, tiges=7, feuille=.13, n=16, etale=.18, tombe=.05, teintes=("1f4220", "3a6b2e", "6b9442"), large=.55, pointe=.38)),
    "chou_sauvage": (chou, V(graine=150)),
    "bette_maritime": (rosette, V(graine=151, n=11, l=.40, larg=.075, monte=.6, teintes=("5a2f34", "2f6a2c", "7ba244"), lustre=.6)),
    "massette": (touffe, V(graine=152, n=26, h=1.55, larg=.014, monte=.95, chute=.12, rayon=.14, teintes=("33552c", "5c8540", "a0ae62"), epi=("massette", "5e3620", .20, .026), nepi=6)),
    "macre": (rosette, V(graine=153, n=22, l=.42, larg=.06, monte=.06, chute=.0, rayon=.02, lustre=.7, teintes=("355a26", "5a8836", "8fae4c"), profil=lambda u: np.clip(u * 1.6 - .5, .08, 1) * np.sqrt(np.clip(1.02 - u, 0, 1)) * 1.7)),
    "igname_sauvage": (plante, V(graine=154, h=1.25, tiges=6, feuille=.21, n=11, large=.8, pointe=.32, etale=.25, tombe=.12, gousses=("a5794a", .11, .035, 1))),
    "melon_tsamma": (melon, V(graine=155)),
    "oxyrie": (rosette, V(graine=156, n=12, l=.20, larg=.055, monte=.65, teintes=("4d3a28", "4a7a30", "86a848"), profil=lambda u: np.clip(u * 1.9 - .75, .06, 1) * np.sqrt(np.clip(1.03 - u, 0, 1)) * 1.8)),
    "engrain_sauvage": (touffe, V(graine=161, n=12, h=.62, larg=.010, rayon=.09, monte=.93, chute=.15, teintes=JAUNE, epi=("epi", "d9b45c", .11, .012, "c4a252"), nepi=12)),
    "orge_sauvage": (touffe, V(graine=162, n=12, h=.6, larg=.011, rayon=.09, monte=.92, chute=.2, teintes=("8a8440", "bcae5a", "e2d08a"), epi=("epi", "dcc274", .13, .013, "bfa95a"), nepi=12)),
    "avoine_sauvage": (touffe, V(graine=163, n=12, h=.66, larg=.010, rayon=.09, monte=.93, teintes=JAUNE, epi=("avoine", "e0c272", .20, .012, "c4a252"), nepi=8)),
    "seigle_sauvage": (touffe, V(graine=164, n=14, h=.75, larg=.010, rayon=.09, monte=.93, teintes=("6e8468", "a0ab7c", "d6cf9c"), epi=("epi", "cbbd80", .14, .010, "a8a874"), nepi=11)),
    "sorgho_sauvage": (touffe, V(graine=165, n=22, h=1.15, larg=.026, rayon=.12, chute=.5, teintes=("3f5f28", "718f3c", "b5ae5c"), epi=("panicule", "a8622e", .24, .017, "9a9a4c"), nepi=8)),
    "riz_sauvage": (touffe, V(graine=166, n=20, h=.8, larg=.011, rayon=.11, monte=.95, teintes=("5c7434", "98a04c", "d2bf74"), epi=("avoine", "cda65a", .22, .011, "b0a052"), nepi=9)),
    "cactus_colonne": (cactus, V(graine=171, genre="colonne", h=2.3)), "figuier_barbarie": (cactus, V(graine=172, genre="raquette", h=1.6)),
    "euphorbe": (cactus, V(graine=173, genre="euphorbe", h=3.6)),
    "aloes": (rosette, V(graine=174, n=24, l=.75, larg=.055, monte=.72, chute=.32, teintes=("3c6a5a", "6b9a80", "b4c6a0"), rayon=.06, pli=.75, lustre=.5, profil=lambda u: (1.02 - u) ** .8 * 1.1)),
    "agave": (rosette, V(graine=175, n=26, l=.70, larg=.07, monte=.72, chute=.12, teintes=("3f6a66", "6f9a92", "b9cbb8"), rayon=.07, pli=.6, lustre=.5, profil=lambda u: np.clip(np.sin(np.pi * np.clip(u * .7 + .28, 0, 1)), .02, 1), epi=("epillet", "c08a4e", .8, .06), ntiges=1, hepi=1.7)),
    "palmier_nain": (palmier, V(graine=176, h=1.6, tronc=.13, nb=20, l=.75, eventail=True, larg=.62, courbe=0, bas=True, ec=("6a4a2c", "a88050"))),
    "iris": (touffe, V(graine=181, n=18, h=.75, larg=.020, rayon=.10, monte=.95, chute=.08, teintes=("2f5a34", "548a48", "93b064"), epi=("pompon", "e2bd2e", .045, .024), nepi=5)),
    "papyrus": (touffe, V(graine=182, n=10, h=.55, larg=.018, rayon=.16, epi=("papyrus", "7fa04c", .30, .0035, "4f7c3c"), nepi=9)),
    "prele": (touffe, V(graine=183, n=6, h=.2, larg=.006, rayon=.12, epi=("epillet", "55803a", .30, .014), nepi=11)),
    "roseau_plumet": (touffe, V(graine=184, n=34, h=1.5, larg=.020, rayon=.18, teintes=("3f6030", "72924a", "b8b978"), epi=("plume", "eadcc0", .42, .085), nepi=9)),
    # champignons, plage, bois mort
    "cepe": (champignons, V(graine=191, chapeau="7b4524", pied="e2d0ae", epais=.55, dessous="cfc08a")),
    "girolle": (champignons, V(graine=192, chapeau="e2a52c", pied="e8bf5a", forme="girolle", n=5, r=.06, h=.10)),
    "coulemelle": (champignons, V(graine=193, chapeau="dcc8a6", pied="d9cbb2", forme="plat", points="8a6444", r=.11, h=.24, epais=.10, n=3)),
    "pleurote": (tronc_couche, V(graine=194, l=.9, r=.12, deux=False, champi=True)),
    "morille": (champignons, V(graine=195, chapeau="9a7440", pied="e6dabe", forme="morille", r=.055, h=.075)),
    "amanite": (champignons, V(graine=196, chapeau="b8231c", pied="f0ead8", points="f6f1e4", r=.075, h=.14, epais=.22)),
    "vesse_loup": (champignons, V(graine=197, chapeau="efe6d4", forme="vesse", n=5, r=.07, h=.10)),
    "bois_flotte": (branches, V(graine=201, n=4, l=1.1, couleurs=("a39a8c", "dcd6ca"), epais=.032, grosse=True)),
    "tronc_couche": (tronc_couche, V(graine=202)), "souche": (souche, V(graine=203)), "branches_tombees": (branches, V(graine=204)),
    "coquillages": (coquillages, {}), "etoile_de_mer": (etoile, {}), "algues": (algues, {}),
    "termitiere": (termitiere, V(graine=205)), "termitiere2": (termitiere, V(graine=206, h=1.9)), "fourmiliere": (fourmiliere, V(graine=207)),
    # rochers
    "granit": (rocher, V(graine=211, teintes=("6d6a68", "a9a49e"))), "granit2": (rocher, V(graine=212, t=(.75, .8, .7), teintes=("6d6a68", "a9a49e"))),
    "calcaire": (rocher, V(graine=213, teintes=("a59c86", "ddd5c0"), strates=9)), "calcaire2": (rocher, V(graine=214, t=(1.05, .6, .8), teintes=("a59c86", "ddd5c0"), strates=8)),
    "rocher_moussu": (rocher, V(graine=215, mousse="5f7f2a", seuil=.15, teintes=("5c5a50", "8f8b7c"))), "rocher_moussu2": (rocher, V(graine=216, t=(.8, .6, .75), mousse="5f7f2a", seuil=.15, teintes=("5c5a50", "8f8b7c"))),
    "roche_plate": (rocher, V(graine=217, t=(1.15, .34, .95), teintes=("75716a", "aaa59a"), mousse="66793a")),
    "gres": (rocher, V(graine=218, teintes=("9c6a44", "d6a874"), strates=13)), "gres2": (rocher, V(graine=219, t=(.8, .85, .7), teintes=("9c6a44", "d6a874"), strates=12)),
    "basalte": (rocher, V(graine=220, t=(.8, 1.05, .8), teintes=("38383c", "6b6a70"), colonnes=1)),
    "aiguille": (rocher, V(graine=221, t=(.5, 1.45, .45), teintes=("6a6660", "a39d92"))),
    "bloc_erratique": (rocher, V(graine=222, t=(1.05, .95, .95), teintes=("73706c", "a8a4a0"), use=.05, lichen=("9aa27c", "c2b878"))),
    "dalle_givree": (rocher, V(graine=223, t=(1.15, .36, .9), teintes=("7d8894", "b4c0cc"), neige=True)),
    "kopje": (amas, V(graine=224, n=6, etendue=.65, t=.62, pile=True, teintes=("9a6848", "cfa27a"), use=.04)),
    "cailloux": (amas, V(graine=231, n=8, etendue=.72, t=.27, teintes=("77756f", "bdb8ac"))), "cailloux2": (amas, V(graine=232, n=6, etendue=.55, t=.33, teintes=("6f6a62", "b0a998"))),
    "cailloux3": (amas, V(graine=233, n=11, etendue=.85, t=.22, teintes=("7c7568", "c2b9a6"))),
    "galets": (amas, V(graine=225, n=9, etendue=.75, t=.26, teintes=("77756f", "bdb8ac"), galet=True)),
    "lierre_rocher": (lierre, V(graine=226)),
    "lichen_rocher": (rocher, V(graine=227, lichen=("a8ad86", "cf9a3e", "8fa08a"), teintes=("68655f", "9c978c"))),
}


# celles dont les feuilles roussissent, puis tombent ; toutes les autres restent vertes (matière « aiguilles »)
CADUCS = set("""chene chene2 hetre frene bouleau saule peuplier meleze meleze_dahurie saule_tetard cypres_chauve aulne_glutineux aulne_blanc aulne_blanc2 bouleau_nain pommier
poirier merisier prunier noyer chataignier noisetier figuier jujubier sorbier ronce framboisier myrtillier sureau groseillier eglantier cassissier argousier
prunellier aubepine cornouiller vigne_sauvage buisson_vert buisson_vert2 saule_arctique fougere""".split())


# le feuillage de chaque espèce (feuilles_peintes.py) ; les autres ont des feuilles ovales et dentées
SORTES = {n: s for s, l in {
    "chene": "chene chene2", "penne": "frene noyer sorbier pistachier marula kigelia sureau eglantier salvadora", "bouleau": "bouleau peuplier bouleau_nain aulne_glutineux aulne_blanc aulne_blanc2",
    "saule": "saule saule_tetard olivier argousier saule_arctique genet", "acacia": "acacia acacia_epineux epineux_savane", "palme": "figuier vigne_sauvage groseillier cassissier",
    "sapin": "if sapin sapin2 epicea_nain cypres_chauve genevrier", "pin": "pin cedre dragonnier", "meleze": "meleze meleze_dahurie", "houx": "houx",
    "petites": "myrtillier airelle buisson_vert2 jujubier baobab", "trois": "ronce framboisier", "chataignier": "chataignier arbousier",
    "f_dentee": "ortie", "f_palme": "igname_sauvage panicaut"}.items() for n in l.split()}


FOND = "fond" in sys.argv               # « fond » : seulement les modèles d'horizon, sans refaire les autres


# l'écorce de chaque espèce (ecorces_peintes.py), et sa finesse : 1, une planche de 1,2 m
ECORCES = {n: (s, e) for s, e, l in (
    ("chene", 1., "chene chene2 noyer"), ("chene", 1.4, "chataignier frene"), ("hetre", 1., "hetre figuier"), ("hetre", 1.8, "noisetier sorbier aulne_blanc aulne_blanc2"),
    ("bouleau", 1.4, "bouleau"), ("pin", 1., "pin cedre"), ("sapin", 1.4, "sapin sapin2"), ("sapin", 2.2, "epicea_nain"), ("pin", 1.8, "meleze meleze_dahurie"),
    ("peuplier", 1.4, "peuplier"), ("chene", 1.4, "saule saule_tetard"), ("olivier", 1.8, "aulne_glutineux poirier"), ("platane", 1.4, "marula kigelia dragonnier"),
    ("palmier", 1., "palmier dattier"), ("palmier", 2.2, "palmier_nain"), ("merisier", 1.4, "merisier prunier"), ("if", 1., "if cypres_chauve"),
    ("olivier", 1.4, "olivier acacia pistachier pommier"), ("olivier", 2.2, "acacia_epineux jujubier"), ("baobab", 1., "baobab"), ("bois", 1.4, "arbre_mort"), ("bois", 3., "epineux_sec"),
    ("chene", 1.4, "souche"), ("chene", 1.8, "tronc_couche pleurote")) for n in l.split()}


def ecorcer(m, sorte, finesse=1., ou=None, couche=False):
    """Donne à un tronc l'écorce de son espèce : UV2.x dit laquelle et sa finesse, UV2.y où elle est (négatif : un tronc couché le long de x)."""
    from ecorces_peintes import SORTES as S
    k = np.ones(len(m["v"])) if ou is None else ou.astype(float)
    m["uv2"] = np.stack([np.full(len(k), -(S.index(sorte) + 1 + round((finesse - .6) / .4) / 10) / 1000), k * (-1 if couche else 1)], 1)
    return m


def un(a):
    nom, dossier = a
    f, k = MODELES[nom]
    if nom in SORTES:
        k = {**k, ("feuillage" if f is buisson else "sorte"): SORTES[nom]}
    dit = []
    for L in range(4 if f in (feuillu, conifere) else 3):       # un arbre a en plus son modèle d'horizon
        if FOND and L != 3:
            continue
        o = f(L, **k)
        fr = o.pop("_fruits", None)
        if nom in ECORCES and L < 3:
            ecorcer(o["argile"], *ECORCES[nom], o["argile"].pop("bois", None), f is tronc_couche)
        if nom not in CADUCS and "feuillage" in o:
            o["aiguilles"] = o.pop("feuillage")
        if L == 3 and f is not feuillu or L == 2 and f is buisson:          # au loin, un buisson n'est que des masses, que la matière découpe en feuilles
            for c in ("feuillage", "aiguilles"):
                if c in o:
                    o["houppes_aiguilles" if f is conifere and nom not in CADUCS or nom in ("pin", "cedre") else {"feuillage": "houppes", "aiguilles": "houppes_vertes"}[c]] = o.pop(c)
        for m in o.values():
            m["ao"] = np.clip(m["ao"], 0, 1)
        ecrire(f"{dossier}/{nom}{['', '_moyen', '_loin', '_fond'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
        if fr is not None and L < 2:
            if L == 0:
                ecrire(f"{dossier}/{nom}_f.glb", {"argile": fr})
                dit.append(f"fruits {len(fr['f'])}")
    return nom, dit


if __name__ == "__main__":
    from multiprocessing import Pool
    d, noms = sys.argv[1], [n for n in sys.argv[2:] if n != "fond"] or [n for n in MODELES if not FOND or MODELES[n][0] in (feuillu, conifere)]
    os.makedirs(d, exist_ok=True)
    with Pool(4) as p:
        for nom, dit in p.imap_unordered(un, [(n, d) for n in noms]):
            print(nom, *dit, flush=True)
