#!/usr/bin/env python3
"""Pont de rondins qui s'adapte à la largeur de l'eau (demande d'Axel, 24/12) : les pièces d'un mètre
de pont (16 unités), dans seize sens, que scripts/pont.gd met bout à bout. Chaque pièce est un petit
volume (rondins couchés, poutres, pieux, lisses, liens) vu de trois quarts et éclairé d'en haut à gauche :
le pont reste net dans tous les sens, sans jamais tourner une image.

Dessiné par code, PixelLab étant à zéro le 24/12, dans les bois de ses bâtiments. Pixels fins natifs
(2 par unité du monde). Usage : python3 outils/assets_pont.py, puis outils/emprises.py."""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLANCHE = "sprites/camp/pont_pieces.png"
VIGNETTE = "sprites/camp/pont_rondins.png"
PIECES = "data/carte/pont_pieces.json"

SENS = 16                # directions sur un demi-tour
METRE = 32               # px fins
DEMI = 23.0              # demi-largeur du tablier
VARIANTES = 4
W, H, OX, OY = 150, 150, 75, 50          # cadre de travail d'une pièce, origine : début du mètre, dans l'axe
K = 0.8                  # hauteur vue de trois quarts
EAU_Z = -13.0            # la surface de l'eau, sous le tablier

BOIS = ["321d0d", "513b25", "633b22", "7a5232", "966b42", "a9825a", "c4a075"]
BOUT = ["513b25", "966b42", "c4a075", "d8bc90"]
CORDE = ["7a6a42", "c4a86c", "e2c993"]
ECUME = ["7fa8ad", "aecde4"]
LUM = np.array([-0.45, -0.35, 0.82])
LUM = LUM / np.linalg.norm(LUM)


def _palette():
    cols = []
    for n in ("prehistoire", "prehistoire_pixellab"):
        d = json.load(open(os.path.join(RACINE, "data/palettes/%s.json" % n), encoding="utf-8"))["couleurs"]
        cols += [v for k, v in d.items() if not k.startswith("feu")]
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in cols])


PAL = _palette()


def teinte(h):
    """La couleur de la palette la plus proche de h."""
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)])
    return PAL[(((PAL - c) ** 2) @ np.array([3, 6, 2])).argmin()]


BOIS, BOUT, CORDE, ECUME = (np.array([teinte(h) for h in r]) for r in (BOIS, BOUT, CORDE, ECUME))


class Toile:
    """Un tampon de profondeur : on y pose des points de surface, le plus proche de l'œil gagne."""

    def __init__(self, angle):
        self.c, self.s = math.cos(angle), math.sin(angle)
        self.rvb = np.zeros((H, W, 3), np.uint8)
        self.a = np.zeros((H, W), bool)
        self.z = np.full((H, W), -1e9)

    def points(self, u, v, z, couleurs):
        x = u * self.c - v * self.s
        y = u * self.s + v * self.c
        px = np.floor(x + OX).astype(int)
        py = np.floor(y - z * K + OY).astype(int)
        prof = y * 0.6 + z * 0.8
        dedans = (px >= 0) & (px < W) & (py >= 0) & (py < H)
        px, py, prof, couleurs = px[dedans], py[dedans], prof[dedans], couleurs[dedans]
        ordre = np.argsort(prof, kind="stable")
        px, py, prof, couleurs = px[ordre], py[ordre], prof[ordre], couleurs[ordre]
        for i in range(len(px)):
            if prof[i] >= self.z[py[i], px[i]]:
                self.z[py[i], px[i]] = prof[i]
                self.rvb[py[i], px[i]] = couleurs[i]
                self.a[py[i], px[i]] = True

    def lumiere(self, nu, nv, nz):
        return (nu * self.c - nv * self.s) * LUM[0] + (nu * self.s + nv * self.c) * LUM[1] + nz * LUM[2]

    def image(self):
        return Image.fromarray(np.dstack([self.rvb, self.a * np.uint8(255)]).astype(np.uint8), "RGBA")


def _ton(gamme, l, decal=0.0):
    i = np.clip(np.round((l * 0.62 + 0.36) * (len(gamme) - 1) + decal), 0, len(gamme) - 1).astype(int)
    return gamme[i]


def rondin(t, axe, p0, longueur, r, graine, gamme=BOIS, decal=0.0, bouts=True, bas=None):
    """Cylindre de rayon r depuis p0 = (u, v, z), le long de l'axe « u », « v » ou « z »."""
    rng = np.random.default_rng(graine)
    n_l, n_a = max(2, int(longueur / 0.4)), max(16, int(2 * math.pi * r / 0.4))
    L, A = np.meshgrid(np.linspace(0, longueur, n_l), np.linspace(0, 2 * math.pi, n_a, endpoint=False), indexing="ij")
    ca, sa = np.cos(A), np.sin(A)
    z0 = np.zeros_like(L)
    if axe == "u":
        P, N = (p0[0] + L, p0[1] + r * ca, p0[2] + r * sa), (z0, ca, sa)
    elif axe == "v":
        P, N = (p0[0] + r * ca, p0[1] + L, p0[2] + r * sa), (ca, z0, sa)
    else:
        P, N = (p0[0] + r * ca, p0[1] + r * sa, p0[2] + L), (ca, sa, z0)
    l = t.lumiere(*N)
    # veines du bois : de longs traits irréguliers le long du fût, un nœud par endroits
    fil = rng.integers(0, 4, (n_a // 3 + 1, n_l // 14 + 2))
    veine = fil[(np.arange(n_a) // 3)[None, :], ((np.arange(n_l)[:, None] + rng.integers(0, 14)) // 14)]
    d = decal + np.where(veine == 0, -1.0, 0.0) + np.where(veine == 3, 0.5, 0.0)
    if bas is not None:           # mouillé près de l'eau
        d = d - 1.6 * (P[2] < bas)
    t.points(*(q.ravel() for q in P), _ton(gamme, l, d).reshape(-1, 3))
    if not bouts:
        return
    R, B = np.meshgrid(np.arange(0, r + 0.01, 0.35), np.linspace(0, 2 * math.pi, 44, endpoint=False), indexing="ij")
    cernes = np.where(R > r - 0.9, 0, np.where(R < r * 0.28, 1, np.where((R > r * 0.45) & (R < r * 0.62), 1, 2)))
    for k, bout in enumerate((0.0, longueur)):
        o = np.full_like(R, bout + (-0.05 if k == 0 else 0.05))
        if axe == "u":
            q = (p0[0] + o, p0[1] + R * np.cos(B), p0[2] + R * np.sin(B))
        elif axe == "v":
            q = (p0[0] + R * np.cos(B), p0[1] + o, p0[2] + R * np.sin(B))
        else:
            q = (p0[0] + R * np.cos(B), p0[1] + R * np.sin(B), p0[2] + o)
            cl = cernes + (cernes > 1)
            if k == 1:
                t.points(*(x.ravel() for x in q), BOUT[cl].reshape(-1, 3))
            continue
        t.points(*(x.ravel() for x in q), BOUT[cernes].reshape(-1, 3))


def lien(t, u, v, r):
    """Tours de corde autour de la lisse et du rondin qu'elle serre."""
    for k in range(3):
        A = np.linspace(0, math.pi, 40)
        larg = np.linspace(0, 1.3, 4)
        U, AA = np.meshgrid(larg, A, indexing="ij")
        q = (u + k * 1.7 + U, v + r * np.cos(AA) * 1.15, 4.6 + r * np.sin(AA) * 1.2)
        ton = np.clip((np.sin(AA) * 2.4).astype(int) - (k == 1), 0, 2)
        t.points(*(x.ravel() for x in q), CORDE[ton].reshape(-1, 3))


def pieces_du_sens(angle):
    res = {}
    t = Toile(angle)
    for v in (-DEMI + 7, DEMI - 7):
        rondin(t, "u", (0, v, -7.5), METRE, 3.6, 11, decal=-1.4, bouts=False)
    res["poutre"] = t
    t = Toile(angle)
    for k, v in enumerate((-DEMI - 1.5, DEMI + 1.5)):
        # l'écume autour du pieu, puis le pieu lui-même
        B = np.linspace(0, 2 * math.pi, 60)
        for r, c in ((5.6, 0), (4.8, 1)):
            q = (4 + r * np.cos(B), v + r * np.sin(B), np.full_like(B, EAU_Z))
            t.points(*q, np.repeat(ECUME[c][None], 60, 0))
        rondin(t, "z", (4, v, EAU_Z), 13 + 8, 3.4, 21 + k, bas=EAU_Z + 5)
    res["pieu"] = t
    t = Toile(angle)
    for k, v in enumerate((-DEMI - 1.5, DEMI + 1.5)):
        rondin(t, "z", (4, v, 2), 6 + k, 3.4, 31 + k)
    res["tete"] = t
    for n in range(VARIANTES):
        rng = np.random.default_rng(100 + n)
        for moitie in (0, 1):
            t = Toile(angle)
            for i in range(2):
                a, b = rng.uniform(-1.8, 1.8, 2)
                r = rng.uniform(3.9, 4.5)
                rondin(t, "v", (4 + 8 * (i + 2 * moitie), -DEMI + a, -0.3), 2 * DEMI - a + b, r,
                       1000 * n + 10 * moitie + i, decal=rng.choice([-0.7, -0.2, 0.2, 0.6]))
            res["rondins_%d_%d" % (moitie, n)] = t
    t = Toile(angle)
    for k, v in enumerate((-DEMI + 4.5, DEMI - 4.5)):
        rondin(t, "u", (0, v, 5.0), METRE, 2.3, 41 + k, decal=0.6, bouts=False)
    res["lisse"] = t
    t = Toile(angle)
    for v in (-DEMI + 4.5, DEMI - 4.5):
        for u in (2.0, 18.0):
            lien(t, u, v, 2.8)
    res["lien"] = t
    return {k: v.image() for k, v in res.items()}


def assembler(sens, metres, pieces, taille, depart):
    """Un pont entier, comme scripts/pont.gd le dessine (pour la vignette et les vérifications)."""
    a = math.pi * sens / SENS
    img = Image.new("RGBA", taille)

    def pose(nom, i):
        p = (round(depart[0] + math.cos(a) * METRE * i) - OX, round(depart[1] + math.sin(a) * METRE * i) - OY)
        img.alpha_composite(pieces[nom].crop((max(0, -p[0]), max(0, -p[1]), W, H)), (max(0, p[0]), max(0, p[1])))
    for i in range(metres):
        pose("poutre", i)
    for i in range(1, metres, 2):
        pose("pieu", i)
    for i in range(metres):
        for m in (0, 1):
            pose("rondins_%d_%d" % (m, (i * 7 + 3 * (i // 3)) % VARIANTES), i)
    for i in range(metres):
        pose("lisse", i)
        pose("lien", i)
    for i in range(1, metres, 2):
        pose("tete", i)
    return img


def vignette(pieces):
    """L'image du menu et du livre : un pont court sur son ruisseau."""
    l, h = 144, 104
    img = Image.new("RGBA", (l, h))
    px = img.load()
    eau = [tuple(int(x) for x in teinte(c)) + (255,) for c in ("3e6a78", "4f7f8a", "7fa8ad")]
    terre = tuple(int(x) for x in teinte("4a3628")) + (255,)
    herbe = [tuple(int(x) for x in teinte(c)) + (255,) for c in ("4d5e35", "74824a")]
    rng = np.random.default_rng(5)
    for y in range(h):
        for x in range(l):
            ex, ey = (x - l / 2) / (l / 2 - 3), (y - h / 2 - 5) / (h / 2 - 8)
            r = ex * ex + ey * ey + 0.05 * math.sin(x * 0.35) + 0.05 * math.sin(y * 0.5 + 1)
            if r > 1.0:
                continue
            g, d = 40 + 4 * math.sin(y * 0.16), l - 40 + 4 * math.sin(y * 0.13 + 2)
            if g < x < d:
                px[x, y] = terre if x < g + 2 or x > d - 2 else eau[2] if (y * 7 + x // 9 * 13) % 23 == 0 and x % 9 < 6 else eau[1] if (y // 3 + x // 17) % 5 == 0 else eau[0]
            else:
                px[x, y] = herbe[1] if rng.random() < 0.22 else herbe[0]
    img.alpha_composite(assembler(14, 3, pieces, (l, h), (117, 34)))
    return img


def main():
    toutes = [pieces_du_sens(math.pi * s / SENS) for s in range(SENS)]
    # rangées serrées : chaque pièce est rognée, sa place d'origine est gardée à côté
    regions, x, y, haut, large = [], 0, 0, 0, 1400
    pose = []
    for s, pieces in enumerate(toutes):
        d = {}
        for nom, img in pieces.items():
            b = img.getbbox()
            w, h = b[2] - b[0], b[3] - b[1]
            if x + w > large:
                x, y, haut = 0, y + haut, 0
            pose.append((img.crop(b), (x, y)))
            d[nom] = [x, y, w, h, b[0] - OX, b[1] - OY]
            x += w
            haut = max(haut, h)
        regions.append(d)
    hauteur = (y + haut + 3) // 4 * 4
    planche = Image.new("RGBA", (large, hauteur))
    for img, p in pose:
        planche.paste(img, p)
    planche.save(os.path.join(RACINE, "assets", PLANCHE))
    vignette(toutes[14]).save(os.path.join(RACINE, "assets", VIGNETTE))
    with open(os.path.join(RACINE, PIECES), "w", encoding="utf-8") as f:
        f.write('{\n  "note": "Généré par outils/assets_pont.py : pièces d\'un mètre de pont, par sens (demi-tour en %d) : [x, y, largeur, hauteur, écart x, écart y] en pixels fins, depuis le début du mètre.",\n' % SENS)
        f.write('  "planche": "%s",\n  "variantes": %d,\n  "sens": [\n' % (PLANCHE, VARIANTES))
        f.write(",\n".join("    " + json.dumps(d) for d in regions))
        f.write("\n  ]\n}\n")
    pal = os.path.join(RACINE, "data/palettes/prehistoire_pixellab.json")
    d = json.load(open(pal, encoding="utf-8"))
    print("à lister dans la palette :", [a for a in (PLANCHE, VIGNETTE) if a not in d["assets"]])
    return toutes


if __name__ == "__main__":
    main()
