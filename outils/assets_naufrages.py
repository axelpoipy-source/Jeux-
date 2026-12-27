#!/usr/bin/env python3
"""Naufrages (demande d'Axel du 24/12 : « quand un bateau coule j'aimerais une animation par bateau, voir plusieurs,
avec du détail et bien intégré à l'environnement ») : chaque navire de outils/assets_marine.py a trois façons de couler.

Le modèle en volume est vraiment basculé, renversé ou brisé, image par image, puis peint comme à flot. Ce qui passe
sous la surface va sur une planche à part (« dessous »), que le jeu montre à travers l'eau ; l'écume borde ce qui
perce encore, l'eau jaillit où une pièce frappe. scripts/naufrage.gd ajoute les remous, les épaves et les nageurs.

Usage : python3 outils/assets_naufrages.py [navire...]     (plusieurs minutes pour tout ; relancer aussi quand
        assets_marine.py change) ; … gens : les gens et les débris seuls ; ou   … apercu sortie.png navire facon
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import assets_marine as M  # noqa: E402

IMAGES = 40
FOND = 46.0                       # à cette profondeur, l'eau a tout caché
FIN = 0.94
SAUT = 0.13                       # part du naufrage où l'équipage saute à l'eau
# navire -> ses trois façons de couler, et sous quel cap on les voit (numéros de assets_marine.angle)
FACONS = {
    "barque": {"chavire": 4, "poupe": 5, "proue": 3},
    "marchand": {"poupe": 5, "chavire": 4, "proue": 3},
    "triere": {"brise": 4, "proue": 5, "chavire": 3},
    "cogue": {"proue": 5, "chavire": 4, "poupe": 3},
    "nef": {"chavire": 5, "brise": 4, "proue": 3},
    "caraque": {"brise": 5, "poupe": 4, "chavire": 3},
    "galion": {"brise": 4, "proue": 5, "chavire": 3},
    "vapeur": {"poupe": 5, "brise": 4, "chavire": 3},
}


def doux(t, a, b):
    """0 avant a, 1 après b, sans à-coup entre les deux."""
    u = min(1.0, max(0.0, (t - a) / (b - a)))
    return u * u * (3 - 2 * u)


def lourd(t, a, b):
    """Comme une chute : lent, puis de plus en plus vite."""
    u = min(1.0, max(0.0, (t - a) / (b - a)))
    return u ** 2.2


def tourner(p, n, axe, a, pivot):
    """Tourne points et faces de a autour d'un axe (0 : roulis, 1 : tangage) qui passe par ce pivot."""
    c, s = math.cos(a), math.sin(a)
    i, j = ((1, 2), (2, 0))[axe]
    q = p - pivot
    for t in (q, n):
        t[:, i], t[:, j] = t[:, i] * c - t[:, j] * s, t[:, i] * s + t[:, j] * c
    return q + pivot, n


class Epave:
    """Un navire et une façon de couler : ses points à chaque instant."""

    def __init__(self, nom, facon):
        self.vol = M.NAVIRES[nom](True)
        self.vol.piece = 0
        self.vol.coque.carene(self.vol)
        self.facon, self.c = facon, self.vol.coque
        self.L, self.h, self.B = self.c.L, self.c.h, self.c.B
        self.xb = self.L * 0.04 + 3.0
        if facon == "brise":
            self._cloisons()
        self.p, self.n, self.g, self.d, self.o, self.k = self.vol.tableaux()
        # la cassure : une ligne déchiquetée, d'une planche à l'autre
        self.avant = self.p[:, 0] > self.xb + 3.2 * np.sin(np.floor(self.p[:, 2] / 3.0) * 2.4 + 1) + 2.2 * np.sin(np.floor(self.p[:, 1] / 2.6) * 4.1)
        for x, num in self.vol.mats.items():       # un mât suit tout entier le morceau qui le porte
            self.avant[(self.k == num) | (self.k == 10 + num)] = x > self.xb
        self.gens = [(np.array(q[:3], float),) + tuple(q[3:]) for q in self.vol.gens]

    def _cloisons(self):
        """Ce que montre la cassure : la cale noire, les membrures et des bordés arrachés."""
        u = 0.5 + self.xb / self.L
        w, haut = float(self.c.large(np.array(u))), float(self.c.haut(np.array(u)))
        for s in (-1, 1):
            x = self.xb + s * 7.5
            self.vol.surface(lambda a, b: (x + 0 * a, (a * 2 - 1) * w * 0.8, -self.h * 0.3 + b * (haut * 0.62 + self.h * 0.3)), 90, 90, M.NUIT, None, 1)
            for i in range(9):
                y = (i / 4.0 - 1) * w * 0.9
                z = haut * (0.75 if i % 2 else 0.35)
                long = 6 + (i * 5) % 7
                self.vol.barre((x, y, z), (x - s * long, y * 1.03, z + (i % 3 - 1) * 1.6), 0.8, M.BOIS, 0.6, 1, 0.4)

    def _poses(self, t):
        """Où en est chaque morceau : [(lesquels, tangage, roulis, pivot, enfoncement, glissade)]."""
        L, h, B = self.L, self.h, self.B
        tout = np.ones(len(self.p), bool)
        ballote = math.sin(t * 34) * (1 - t) * 0.03
        if self.facon in ("proue", "poupe"):
            s = 1 if self.facon == "proue" else -1
            a = 0.16 * doux(t, 0, 0.26) + (0.9 if L < 120 else 0.72) * lourd(t, 0.2, 0.74)
            b = 0.2 * doux(t, 0.05, 0.4) * s + ballote
            z = h * 0.42 * doux(t, 0, 0.35) + L * 0.12 * doux(t, 0.25, 0.7) + (L * 0.46 * math.sin(a) + h * 1.6 + FOND * 0.8) * lourd(t, 0.6, 1.0)
            return [(tout, s * a, b, np.array([s * L * 0.12, 0, h * 0.3]), z, s * L * 0.2 * lourd(t, 0.6, 1.0) * math.cos(a))]
        if self.facon == "chavire":
            r = 0.3 * doux(t, 0, 0.2) - 0.1 * doux(t, 0.18, 0.28) + 1.5 * lourd(t, 0.24, 0.52) + 1.05 * doux(t, 0.56, 0.86)
            r += 0.07 * math.sin((t - 0.52) * 40) * (1 - doux(t, 0.52, 0.7)) * (t > 0.52)
            z = h * 0.25 * doux(t, 0, 0.3) + B * 0.16 * doux(t, 0.3, 0.55) + (h * 1.5 + B * 0.5 + FOND * 0.75) * lourd(t, 0.6, 1.0)
            return [(tout, 0.24 * doux(t, 0.5, 1.0), r + ballote, np.array([0, 0, h * 0.35]), z, 0.0)]
        # brisé par le milieu : la cassure plonge, les deux bouts se dressent, l'arrière sombre le premier
        av, ar = self.avant, ~self.avant
        x = self.xb
        a1 = 0.1 * doux(t, 0.04, 0.2) + 0.62 * lourd(t, 0.14, 0.52) + 0.3 * doux(t, 0.5, 0.8)
        a2 = 0.1 * doux(t, 0.04, 0.2) + 0.5 * lourd(t, 0.16, 0.6) + 0.5 * doux(t, 0.6, 0.9)
        z = h * 0.4 * doux(t, 0, 0.3) + h * 0.7 * doux(t, 0.15, 0.5)
        z1 = z + (L * 0.4 * math.sin(a1) + h + FOND * 0.8) * lourd(t, 0.42, 0.84)
        z2 = z + (L * 0.4 * math.sin(a2) + h + FOND * 0.8) * lourd(t, 0.62, 1.0)
        ecart = 9 * doux(t, 0.12, 0.4) + 14 * doux(t, 0.4, 0.9)
        return [(ar, a1, 0.16 * doux(t, 0.1, 0.6) + ballote, np.array([x, 0, h * 0.2]), z1, -ecart * 0.7),
                (av, -a2, -0.3 * doux(t, 0.15, 0.7) - ballote, np.array([x, 0, h * 0.2]), z2, ecart)]

    def _abattre(self, t, p, n):
        """Le grand mât d'un navire brisé tombe par-dessus bord ; ses cordages ont cédé."""
        garde = np.ones(len(p), bool) if t < SAUT else self.k != M.ARMES
        if self.facon != "brise" or not self.vol.mats:
            return garde
        x, num = next(iter(self.vol.mats.items()))
        a = 1.45 * lourd(t, 0.06, 0.36)
        m = self.k == num
        pied = np.array([x, 0, self.h * 0.7 + 7.0])
        haut = m & (self.p[:, 2] > pied[2])
        p[haut], n[haut] = tourner(p[haut], n[haut], 0, a, pied)
        if t > 0.08:
            garde &= self.k != 10 + num
        return garde

    def instant(self, t):
        p, n = self.p.copy(), self.n.copy()
        garde = self._abattre(t, p, n)
        gens = []
        for qui, tangage, roulis, pivot, z, dx in self._poses(t):
            q, m = p[qui], n[qui]
            q, m = tourner(q, m, 0, roulis, pivot)
            q, m = tourner(q, m, 1, tangage, pivot)
            q[:, 0] += dx
            q[:, 2] -= z
            p[qui], n[qui] = q, m
            for g in self.gens:
                if len(self._poses(t)) > 1 and (g[0][0] > self.xb) != (qui is self.avant):
                    continue
                a, _ = tourner(g[0][None].copy(), np.zeros((1, 3)), 0, roulis, pivot)
                a, _ = tourner(a, np.zeros((1, 3)), 1, tangage, pivot)
                gens.append((a[0] + [dx, 0, -z],) + g[1:])
        return p, n, garde, gens


# ce que l'eau fait d'une couleur, de plus en plus profond
EAU = [np.array(M.PAL[n], float) for n in ("eau_1", "guede_1")]


def image(ep, cap, t, avant=None, graine=1):
    """-> (dessus, dessous, où sont les gens, points) : ce qui perce encore la surface, et ce qu'on voit au travers."""
    p, n, garde, gens = ep.instant(t)
    hasard = np.random.default_rng(graine)
    vol = ep.vol
    dedans, dehors = garde & (p[:, 2] < 0) & (p[:, 2] > -FOND), garde & (p[:, 2] >= 0)
    res = []
    boite = (-int(ep.L * 1.6) - 40, -int(ep.L * 1.5) - 230, int(ep.L * 1.6) + 40, int(ep.L * 1.4) + 160)
    for ou in (dehors, dedans):
        T = M.Toile(vol, cap, boite, graine)
        T.points(p[ou], n[ou], ep.g[ou], ep.d[ou], ep.o[ou])
        res.append(T)
    T, S = res
    T.cerner()
    T.ecume(p[garde & (np.abs(p[:, 2]) < 0.8) & (np.abs(ep.n[:, 2]) < 2)], 0.8)
    if avant is not None:                         # l'eau jaillit là où une pièce vient de frapper
        frappe = garde & (avant > 1.5) & (p[:, 2] <= 1.0) & (avant - p[:, 2] > 2.4)
        f = p[frappe]
        if len(f):
            f = f[hasard.integers(0, len(f), min(240, len(f) // 40))].copy()
            f[:, 2] = hasard.random(len(f)) ** 2 * 15
            f[:, :2] += hasard.normal(0, 2.0, (len(f), 2))
            px, py, _ = T.ecran(f)
            for x, y, k in zip(px - T.x0, py - T.y0, hasard.random(len(f))):
                b = 2 if k < 0.4 else 1
                T.rvb[y:y + b, x:x + b] = M.PAL["neige_ombre" if k < 0.6 else "ciel_4"]
                T.a[y:y + b, x:x + b] = True
    # sous la surface : la profondeur se lit au fil d'une trame, jusqu'à disparaître
    y, x = np.nonzero(S.a)
    if len(y):
        px, py, prof = S.ecran(p[dedans])
        fond = np.full(S.a.shape, FOND)
        ordre = np.argsort(prof, kind="stable")
        fond[py[ordre] - S.y0, px[ordre] - S.x0] = -p[dedans][ordre, 2]
        u = np.clip(fond / FOND, 0, 1)
        S.rvb = (S.rvb * (0.6 - 0.34 * u[..., None]) + EAU[0] * (0.4 + 0.02 * u[..., None]) + EAU[1] * 0.32 * u[..., None]).clip(0, 255).astype(np.uint8)
        trame = np.tile(M.TRAME, (S.a.shape[0] // 4 + 1, S.a.shape[1] // 4 + 1))[:S.a.shape[0], :S.a.shape[1]]
        S.a &= (u < 0.45 + 0.55 * trame) & ~T.a
    ou_gens = []
    for g in gens:
        a, b, _ = T.ecran(g[0][None])
        ou_gens.append([int(a[0]) // M.E, int(b[0]) // M.E, g[1]])
    return T, S, ou_gens, p[:, 2]


def une_facon(args):
    nom, facon = args
    cap = M.angle(FACONS[nom][facon])
    ep = Epave(nom, facon)
    arme = Epave(nom + "_canons", facon) if nom + "_canons" in M.NAVIRES else None
    dessus, dessous, canons, avant, avant2, gens = [], [], [], None, None, []
    for i in range(IMAGES):
        t = i / (IMAGES - 1.0) * FIN
        T, S, qui, avant = image(ep, cap, t, avant, i + 1)
        if i == 0:
            gens = qui
        a, b = T.image(), S.image()
        if t > 0.7 and T.a.sum() + S.a.sum() < 60:             # plus rien à voir
            break
        dessus.append(a)
        dessous.append(b)
        if arme:                                  # l'armement : les pixels qui changent, posés par-dessus
            T2, _, _, avant2 = image(arme, cap, t, avant2, i + 1)
            r1, r2 = M._dans_la_palette(T.rvb), M._dans_la_palette(T2.rvb)
            m = T2.a & (~T.a | (r1 != r2).any(-1))
            T2.a = m
            canons.append(T2.image())
    d = {"cap": FACONS[nom][facon], "gens": gens}
    rel = "sprites/marine/naufrages/%s_%s" % (nom, facon)
    for cle, ims in (("dessus", dessus), ("dessous", dessous), ("canons", canons)):
        if ims:
            planche, cases = M.ranger(ims, 2000)
            M.ecrire(planche, "%s%s.png" % (rel, "" if cle == "dessus" else "_" + cle))
            d[cle] = cases
    print(nom, facon, len(dessus), planche.size, flush=True)
    return nom, facon, d


def les_gens():
    """Ceux qui sautent et qui nagent : les mêmes personnes, debout, en l'air, puis dans l'eau jusqu'aux épaules."""
    H, n = M.CADRE, len(M.EQUIPAGE)
    f = Image.new("RGBA", (H * 6, H * n * len(M.EPOQUES)))
    for j in range(n * len(M.EPOQUES)):
        a = M.feuille(j % n, M.EPOQUES[j // n], "")
        case = lambda l, i: a[l * H:(l + 1) * H, i * H:(i + 1) * H].copy()
        cases = [case(0, 0), case(2, 4)]                      # debout ; le saut : jambes et bras lancés
        for k, (l, i, haut) in enumerate(((2, 0, 25), (2, 2, 26), (2, 4, 25), (2, 6, 26))):             # la nage
            c = case(l, i)
            y0 = np.nonzero(c[..., 3].any(1))[0].min()
            nage = np.zeros_like(c)
            nage[H - 6 - haut:H - 6] = c[y0:y0 + haut]
            hasard = np.random.default_rng(j * 7 + k)
            for x in range(3, H - 5, 3):                       # l'écume autour des épaules, par petits traits
                if nage[H - 9:H - 6, x - 3:x + 6, 3].any():
                    for y, part, ton in ((H - 6, 0.85, "neige_ombre"), (H - 5, 0.45, "ciel_4"), (H - 4, 0.25, "eau_2")):
                        if hasard.random() < part:
                            nage[y, x:x + 2 + hasard.integers(0, 2)] = (*M.PAL[ton], 255)
            cases.append(nage)
        for i, c in enumerate(cases):
            f.paste(Image.fromarray(c, "RGBA"), (i * H, j * H))
    M.ecrire(f, "sprites/marine/naufrages/gens.png")


def les_debris():
    """Ce qui flotte après : planches, tonneau, ballot, rame, vergue et son pan de voile, à moitié dans l'eau."""
    def planches(v):
        v.boite(-13, 12, -2.2, 1.2, -0.6, 1.0, M.BOIS, -0.6, 1)

    def croix(v):
        v.boite(-11, 13, -3, 0.6, -0.6, 1.0, M.BOIS, -0.9, 1)
        v.barre((-7, -8, 0.8), (6, 9, 1.8), 1.1, M.BOIS_SOMBRE, 0.2, 1)

    def tonneau(v):
        v.barre((-6, 0, 1.4), (6, 0, 1.4), 4.0, M.BOIS, 0.3, 1)
        for x in (-4, 0, 4):
            v.barre((x - 0.5, 0, 1.4), (x + 0.5, 0, 1.4), 4.3, M.CANON, 0.4, 1)

    def ballot(v):
        v.boite(-6, 5, -4, 4, -1, 4.4, M.LIN, 0.0, 1)
        for x in (-3, 2):
            v.boite(x - 0.4, x + 0.4, -4.2, 4.2, -1, 4.8, M.CORDE, 0.0, 1)

    def rame(v):
        v.barre((-14, 0, 0.6), (9, 0, 0.6), 0.7, M.PONT, 0.4, 1)
        v.boite(8, 14, -1.8, 1.8, 0.0, 0.9, M.PONT, 0.6, 1)

    def voile(v):
        v.barre((-14, 3, 1.2), (13, 5, 1.6), 1.1, M.BOIS, 0.4, 1, 0.8)
        v.surface(lambda a, b: (-12 + 22 * a + 3 * b, 3 - 13 * b * (0.7 + 0.3 * np.sin(a * 9)), 1.0 + 0.9 * np.sin(a * 11 + b * 7) - 0.8 * b), 120, 80, M.LIN,
                  lambda a, b: 1.1 * np.cos(a * 11 + b * 7) - 0.4, 1)

    def flanc(v):
        for k in range(4):
            v.boite(-12 + k * 2.5, 11 - (k * 5) % 7, -6 + k * 3.2, -3.2 + k * 3.2, -0.4, 0.9, M.BOIS, 0.3 * (k % 2) - 1.0, 1)
        v.barre((-4, -7, 1.4), (-2, 7, 1.4), 0.9, M.BOIS_SOMBRE, 0.2, 1)

    def tonneau_debout(v):
        v.barre((0, 0, -1), (0, 0, 5), 4.0, M.BOIS, 0.3, 1, 3.7)
        v.barre((0, 0, 3), (0, 0, 4), 4.2, M.CANON, 0.4, 1)
        v.barre((0, 0, 5), (0, 0, 5.3), 3.4, M.PONT, 0.6, 1)
    f = Image.new("RGBA", (64 * 8, 48))
    for i, (d, cap) in enumerate(((planches, 18), (croix, -14), (tonneau, 24), (ballot, -20), (rame, -26), (voile, 8), (flanc, 14), (tonneau_debout, 0))):
        v = M.Volume()
        d(v)
        img, (x, y) = v.peindre(math.radians(cap))
        f.alpha_composite(img, (max(0, i * 64 + 32 + x), max(0, 32 + y)))
    M.ecrire(f, "sprites/marine/naufrages/debris.png")


def main(noms):
    from multiprocessing import Pool
    chemin = os.path.join(M.RACINE, "data/marine_naufrages.json")
    res = {}
    if os.path.exists(chemin):
        with open(chemin, encoding="utf-8") as f:
            res = json.load(f)["navires"]
    les_gens()
    les_debris()
    # les plus grands d'abord : les quatre cœurs finissent ensemble
    taches = sorted(((n, f) for n in noms for f in FACONS[n]), key=lambda q: -list(FACONS).index(q[0]))
    with Pool(4) as p:
        for nom, facon, d in p.imap_unordered(une_facon, taches, chunksize=1):
            res.setdefault(nom, {})[facon] = d
    with open(chemin, "w", encoding="utf-8") as f:
        f.write('{\n  "note": "Généré par outils/assets_naufrages.py : les façons de couler de chaque navire. cap : numéro du cap (marine_planches.json) sous lequel on le voit ; dessus, dessous, canons : [x, y, largeur, hauteur, écart x, écart y] de chaque image, en pixels fins ; gens : [x, y, qui] de ceux qui sautent, en unités. saut : part du naufrage où ils sautent. qui : sa rangée dans gens.png, plus « gens » par époque.",\n')
        f.write('  "gens": %d,\n  "images": %d,\n  "saut": %s,\n  "epoques": %s,\n  "navires": {\n' % (len(M.EQUIPAGE), IMAGES, round(SAUT / FIN, 3), json.dumps(M.EPOQUES)))
        f.write(",\n".join("    %s: {\n%s\n    }" % (json.dumps(n), ",\n".join("      %s: %s" % (json.dumps(k), json.dumps(res[n][k])) for k in FACONS[n] if k in res[n])) for n in FACONS if n in res))
        f.write("\n  }\n}\n")
    ecrits = ["sprites/marine/naufrages/gens.png", "sprites/marine/naufrages/debris.png"]
    for n in res:
        for k in res[n]:
            ecrits += ["sprites/marine/naufrages/%s_%s%s.png" % (n, k, s) for s, c in (("", "dessus"), ("_dessous", "dessous"), ("_canons", "canons")) if c in res[n][k]]
    M.declarer(ecrits)


def apercu(sortie, nom, facon):
    """Une image sur quatre, sur le bleu de la mer."""
    ep, cap = Epave(nom, facon), M.angle(FACONS[nom.replace("_canons", "")][facon])
    avant, ims = None, []
    for i in range(0, IMAGES, 3):
        T, S, _, avant = image(ep, cap, i / (IMAGES - 1.0) * FIN, avant, i + 1)
        ims.append((T.image(), S.image()))
    x0 = min(min(a[1][0], b[1][0]) for a, b in ims)
    y0 = min(min(a[1][1], b[1][1]) for a, b in ims)
    W = max(max(q[1][0] + q[0].width for q in im) for im in ims) - x0 + 6
    H = max(max(q[1][1] + q[0].height for q in im) for im in ims) - y0 + 6
    col = 4
    f = Image.new("RGBA", (W * col, H * -(-len(ims) // col)), (38, 72, 108, 255))
    for k, (a, b) in enumerate(ims):
        for (im, o), alpha in ((b, 0.55), (a, 1.0)):
            im = im.copy()
            im.putalpha(im.getchannel("A").point(lambda v: int(v * alpha)))
            f.alpha_composite(im, ((k % col) * W + o[0] - x0, (k // col) * H + o[1] - y0))
    f.save(sortie)
    print(f.size)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "apercu":
        apercu(*sys.argv[2:5])
    else:
        main([n for n in sys.argv[1:] if n != "gens"] if len(sys.argv) > 1 else list(FACONS))
