#!/usr/bin/env python3
"""Lion des cavernes, modelé en volume puis peint au pixel fin (critique du 24/12, remarque 10, validée
par Axel). L'ancien lion avait une crinière et se montrait de face même en marchant de côté.

Lion des cavernes : haut sur pattes, pas de crinière, à peine une collerette, oreilles rondes, touffe
sombre au bout de la queue (grotte Chauvet). L'aurochs et la biche, eux, sont des dessins PixelLab
retouchés : outils/betes_retouche.py.

Feuilles sprites/<bête>_pl[_face|_dos].png (rangées repos, marche, fuite) et déclaration dans
data/objets/prehistoire.json. Usage : python3 outils/betes_relief.py [lion_cavernes] [--essai planche.png]
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import relief as R
from relief import V, boule, chaine, cone, genou, pelage

pp = R.pp
FPS = {"idle": 4, "marche": 10, "fuite": 14}
NB = {"idle": 8, "marche": 8, "fuite": 8}
VUES = {"": 15, "_face": 81, "_dos": -79}
sin = lambda t: float(np.sin(2 * np.pi * t))


def pied(anim, t, ph, pas, leve):
    """Décalage (avant, haut) du pied dans son cycle."""
    if anim == "idle":
        return 0.0, 0.0
    u = (t + ph) % 1.0
    appui = 0.62 if anim == "marche" else 0.36
    if u < appui:
        return pas * (0.5 - u / appui), 0.0
    k = (u - appui) / (1 - appui)
    k2 = k * k * (3 - 2 * k)
    return pas * (-0.5 + k2), leve * np.sin(np.pi * k)


def phases(anim):
    # marche à quatre temps ; galop : les deux arrière ensemble puis les deux avant
    return {"ag": 0.0, "vg": 0.25, "ad": 0.5, "vd": 0.75} if anim != "fuite" else {"ag": 0.0, "ad": 0.1, "vg": 0.46, "vd": 0.56}


def corps_en(anim, t, bond, tangage):
    """Levée du corps et inclinaison (degrés) au galop."""
    if anim == "idle":
        return 0.0, 0.0
    if anim == "marche":
        return 0.6 * sin(2 * t), 0.0
    return bond * (0.5 + 0.5 * sin(t + 0.42)), tangage * sin(t + 0.2)


class Corps:
    """Place les points du tronc : levée et tangage autour du ventre."""

    def __init__(self, dz, deg, z0):
        self.m, self.dz, self.z0 = R.rot("y", -deg), dz, z0

    def __call__(self, x, y, z):
        q = self.m @ V(x, y, z - self.z0)
        return (q[0], q[1], q[2] + self.z0 + self.dz)


def lion(anim, t):
    s = R.Scene()
    dz, deg = corps_en(anim, t, 5, 8)
    P = Corps(dz, deg, 28)
    souffle = 0.4 * sin(t) if anim == "idle" else 0
    fauve = pelage((154, 116, 80), clair=(180, 142, 102), sombre=(116, 84, 62), tache=(6, 4, 3), force=0.34, poil=0.12, ventre=(206, 184, 150))
    sable = pelage((178, 138, 96), clair=(200, 164, 120), tache=(4, 3, 3), force=0.2, poil=0.07, ventre=(212, 192, 160))
    clair = (212, 196, 170)
    brun = (78, 52, 44)
    m = R.rot("y", -deg)
    k = 5.0
    s.plus(boule(P(11, 0, 29), (12, 7.6, 10 + souffle), m), fauve, k)
    s.plus(boule(P(-4, 0, 29.5), (15, 7.0 + souffle, 7.8 + souffle), m), fauve, k)
    s.plus(boule(P(-17, 0, 29.5), (10.5, 7.2, 9.4), m), fauve, k)
    s.plus(cone(P(-20, 0, 35.4), P(13, 0, 36.4), 2.4, 3.2), fauve, k)
    for c in (-1, 1):
        s.plus(boule(P(11.5, 4.4 * c, 28.5), (5.6, 4.0, 9), R.rot("y", -deg + 10)), fauve, 1.8)
        s.plus(boule(P(-17, 4.2 * c, 27.5), (7.2, 4.0, 8.6), R.rot("y", -deg - 16)), fauve, 1.8)
    baisse = {"idle": 0.8 * sin(t + 0.15), "marche": -2 + 0.8 * sin(2 * t), "fuite": -5 + 1.5 * sin(t + 0.3)}[anim]
    tx, tz = 32, 40 + baisse
    s.plus(cone(P(14, 0, 32), P(tx - 5, 0, tz - 1.5), 9.2, 7.2), fauve, k)
    # courte collerette, plus sombre, sous la gorge seulement
    s.plus(cone(P(19, 0, 27.5), P(tx - 2, 0, tz - 6), 5.0, 4.0), pelage((146, 106, 74), sombre=(108, 76, 56), tache=(3, 2, 2), force=0.4, poil=0.18), 4)
    s.plus(boule(P(tx, 0, tz + 0.6), (7.6, 7.2, 7.0)), sable, 3)
    s.plus(cone(P(tx + 4, 0, tz + 0.6), P(tx + 10, 0, tz - 2.0), 4.4, 3.5), sable, 3)
    for c in (-1, 1):
        s.plus(boule(P(tx + 9.4, 1.9 * c, tz - 4.0), (3.4, 2.6, 2.6)), clair, 0)
    s.plus(boule(P(tx + 6.6, 0, tz - 6.8), (4.0, 3.1, 1.9)), clair, 0)
    s.plus(boule(P(tx + 13.0, 0, tz - 1.6), (1.6, 2.3, 1.5)), (74, 44, 48))
    for c in (-1, 1):
        s.plus(boule(P(tx + 5.6, 4.1 * c, tz + 2.0), (1.8, 1.6, 1.4)), (34, 24, 30))
        s.plus(boule(P(tx + 6.7, 4.9 * c, tz + 2.1), 0.62), (214, 170, 92))
        s.plus(cone(P(tx + 5.2, 3.2 * c, tz + 0.6), P(tx + 9, 2.9 * c, tz - 2.2), 0.9, 0.8), (112, 78, 58), 0)
        s.plus(boule(P(tx - 1.8, 5.6 * c, tz + 7.0), (1.7, 2.7, 2.7)), brun)
        s.plus(boule(P(tx - 0.9, 5.4 * c, tz + 6.6), (1.4, 1.7, 1.8)), clair)
    q = 2.5 * sin(t) if anim == "idle" else 3 * sin(t + 0.1)
    if anim == "fuite":
        pts = [P(-26, 0, 33), P(-34, q * 0.3, 34), P(-42, q, 32), P(-49, q, 34)]
    else:
        pts = [P(-26, 0, 32), P(-32, q * 0.3, 24), P(-37, q * 0.8, 16), P(-43, q * 1.2, 15)]
    s.plus(chaine(pts, [2.0, 1.6, 1.4, 1.3]), fauve)
    e = pts[-1]
    s.plus(cone(e, (e[0] - 4, e[1], e[2] + 2), 2.3, 1.4), brun)
    ph = phases(anim)
    pas, leve = {"idle": (0, 0), "marche": (16, 5), "fuite": (36, 11)}[anim]
    for n, f in ph.items():
        c = 1 if n[1] == "g" else -1
        dx, h = pied(anim, t, f, pas, leve)
        y = 4.8 * c
        if n[0] == "v":
            ep = P(13, y, 26)
            fx, fz = 14 + dx + (3 if c > 0 else -2), h
            po = (fx - 1.0 - 0.35 * h, y, fz + 6)
            co = genou(ep, po, 11.5, 11, -1)
            s.plus(cone(ep, co, 5.2, 3.9), fauve, 4)
            s.plus(cone(co, po, 3.7, 2.7), fauve, 2.5)
            s.plus(cone(po, (fx, y, fz + 2.6), 2.7, 2.6), sable, 2)
        else:
            ha = P(-17, y, 27)
            fx, fz = -18 + dx + (3.5 if c > 0 else -2.5), h
            ja = (fx - 4 - 0.4 * h, y, fz + 9.5)
            ro = genou(ha, ja, 12, 11.5, 1)
            s.plus(cone(ha, ro, 7.0, 4.6), fauve, 4)
            s.plus(cone(ro, ja, 4.2, 2.4), fauve, 2.5)
            s.plus(cone(ja, (fx - 0.5, y, fz + 2.6), 2.4, 2.4), sable, 2)
        s.plus(R.coupe(boule((fx + 1.6, y, fz + 1.9), (4.2, 3.0, 2.5)), ((0, 0, fz), (0, 0, -1))), sable, 1.5)
    return s


BETES = {
    # taille du cadre (pixels d'art), place des pieds, décalage en x selon la vue
    "lion_cavernes": {"modele": lion, "cadre": (112, 72), "contraste": 1.55, "paliers": 6, "pitch": 17, "recul": 34, "sauf": ((234, 169, 119), (222, 148, 103), (249, 217, 118), (212, 199, 107), (214, 203, 149)), "dx": {"": 3, "_face": 0, "_dos": 0}},
}


def image(a):
    b, vue, anim, i, n = a
    c = BETES[b]
    W, H = c["cadre"]
    t = i / n
    yaw = VUES[vue]
    return R.rendre(c["modele"](anim, t), (W, H), ((0, 0, 0), (W / 2 + c["dx"][vue], H - 14)), yaw=yaw, pitch=c["pitch"], recul=(c["recul"], 12, 0.4) if vue == "" else (c["recul"] * 2.2, 40, 0.3), sauf=c.get("sauf", ()), contraste=c.get("contraste", 1.0), paliers=c.get("paliers", 7))


def travaux(b):
    r = []
    for vue in VUES:
        for anim in ("idle", "marche", "fuite"):
            n = NB[anim] if (vue == "" or anim != "idle") else 1
            r += [(b, vue, anim, i, n) for i in range(n)]
    return r


def generer(seules):
    fo = os.path.join(pp.RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(fo))
    par = {o["id"]: o for o in obj["objets"]}
    faits = []
    with ProcessPoolExecutor() as ex:
        for b in seules or BETES:
            l = travaux(b)
            ims = dict(zip(l, ex.map(image, l)))
            W, H = BETES[b]["cadre"]
            sp = {"_doc": "Bête modelée en volume (outils/betes_relief.py), profil vers l'est."}
            for vue in VUES:
                pl = Image.new("RGBA", (W * 8, H * 3))
                an = {}
                for r, anim in enumerate(("idle", "marche", "fuite")):
                    rang = [ims[a] for a in l if a[1] == vue and a[2] == anim]
                    bas = max(i.getbbox()[3] for i in rang)          # pieds à 2 px du bas du cadre, comme les autres bêtes
                    for k, i in enumerate(rang):
                        pl.alpha_composite(i.crop(i.getbbox()), (k * W + i.getbbox()[0], r * H + H - 2 - bas + i.getbbox()[1]))
                    an[anim] = {"ligne": r, "frames": len(rang), "fps": FPS[anim]}
                f = "sprites/%s_pl%s.png" % (b, vue)
                pl.save(os.path.join(pp.RACINE, "assets", f))
                faits.append(f)
                d = {"feuille": f, "animations": an}
                if vue == "":
                    sp.update({"feuille": f, "cadre": [W // 2, H // 2], "animations": an, "directions": {}})
                else:
                    sp["directions"][vue[1:]] = d
            par[b]["sprite"] = sp
            print(b)
    pp.declarer(faits)
    with open(fo, "w") as f:
        f.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--essai" in args:
        i = args.index("--essai")
        sortie = args[i + 1]
        del args[i:i + 2]
        l = [(b, v, a, k, 8) for b in args or BETES for a, k in (("idle", 0), ("marche", 2), ("fuite", 3)) for v in VUES]
        with ProcessPoolExecutor() as ex:
            R.fond_vert(list(ex.map(image, l)), 4, 1540).save(sortie)
    else:
        generer(args)
