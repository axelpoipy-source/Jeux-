#!/usr/bin/env python3
"""Pose les dessins PixelLab de la cinématique (cinematique_pl.py, figurants_pl.py) dans assets/cinematique/.

Couleurs : famille « cinematique_pixellab » (240 teintes tirées des dessins bruts, sans l'orange vif du feu),
permise aux seules images listées. Usage : python3 outils/pixellab/integrer_cinematique.py [palette]
"""
import colorsys, glob, json, os, sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import figurants_pl as fp
import palette_pl as pp

BRUTS = os.path.join(pp.ICI, "bruts", "cinematique")
SORTIE = os.path.join(pp.RACINE, "assets", "cinematique")
FICHIER = os.path.join(pp.RACINE, "data", "palettes", "cinematique_pixellab.json")
DECORS = ("grotte bouche monde vision mains toundra cite champs bataille usines ville envol colonie clairiere_aube "
          "camp_soir camp_nuit village cite_jour").split()
NB = 240
FAITS = []


def vif(c):
    """L'orange vif, réservé au feu."""
    h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in c])
    return 0.02 <= h <= 0.115 and s > 0.72 and v > 0.8


def bruts():
    fs = [os.path.join(BRUTS, n + ".png") for n in DECORS + ["canon", "train", "attelage", "troupe_rouge", "troupe_bleue", "fusee"]]
    return fs + glob.glob(os.path.join(fp.BRUT, "*", "Idle", "rotations", "*.png"))


def palette():
    px = []
    for f in bruts():
        a = np.asarray(Image.open(f).convert("RGBA")).reshape(-1, 4)
        a = a[a[:, 3] > 128, :3]
        px.append(a[:: max(1, len(a) // 25000)])
    u, nb = np.unique(np.concatenate(px) // 4 * 4 + 2, axis=0, return_counts=True)
    ok = np.array([not vif(c) for c in u])
    u, nb = u[ok], nb[ok] ** 0.6          # les teintes rares (vitraux, néons) comptent aussi
    L = pp.lab(u)
    rng = np.random.default_rng(7)
    c = L[rng.choice(len(L), NB, replace=False, p=nb / nb.sum())]
    for _ in range(25):
        k = np.concatenate([((b[:, None] - c[None]) ** 2).sum(-1).argmin(1) for b in np.array_split(L, 40)])
        for i in range(NB):
            m = k == i
            if m.any():
                c[i] = (L[m] * nb[m, None]).sum(0) / nb[m].sum()
    s = sorted({tuple(int(x) for x in u[((L - c[i]) ** 2).sum(1).argmin()]) for i in range(NB)})
    json.dump({"famille": "cinematique_pixellab", "note": __doc__.split("\n\n")[1].replace("\n", " "),
               "couleurs": {"cpl_%03d" % i: "%02x%02x%02x" % t for i, t in enumerate(s)}, "assets": []},
              open(FICHIER, "w"), indent=1, ensure_ascii=False)
    print(len(s), "couleurs")


TABLE = {}


def quantifier(im):
    if not TABLE:
        p = np.array([pp._rgb(h) for h in json.load(open(FICHIER))["couleurs"].values()])
        TABLE["rgb"], TABLE["lab"] = p, pp.lab(p)
    a = np.asarray(im.convert("RGBA")).copy()
    op = a[..., 3] > 128
    u, inv = np.unique(a[op][:, :3], axis=0, return_inverse=True)
    k = np.concatenate([((b[:, None] - TABLE["lab"][None]) ** 2).sum(-1).argmin(1) for b in np.array_split(pp.lab(u), 1 + len(u) // 3000)])
    a[op, :3] = TABLE["rgb"][k][inv.reshape(-1)]
    a[~op] = 0
    a[op, 3] = 255
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def ecrire(im, nom):
    assert im.width % 4 == 0 and im.height % 4 == 0, (nom, im.size)
    quantifier(im).save(os.path.join(SORTIE, nom + ".png"))
    FAITS.append("cinematique/%s.png" % nom)


def serre(nom, bord=0):
    """L'image rognée à son dessin, sur un fond au multiple de 4, pieds en bas."""
    im = Image.open(os.path.join(BRUTS, nom + ".png")).convert("RGBA")
    a = np.asarray(im).copy()
    a[a[..., 3] <= 128] = 0
    im = Image.fromarray(a)
    im = im.crop(im.getbbox())
    r = Image.new("RGBA", (-(-im.width // 4) * 4, -(-im.height // 4) * 4))
    r.alpha_composite(im, ((r.width - im.width) // 2, r.height - im.height))
    return r


def figurants():
    for n, (_, _, gestes) in fp.PERSOS.items():
        for suffixe, d in (("", fp.E), ("_face", fp.S), ("_dos", fp.N)):
            if not any(d in v for v in gestes.values()):
                continue
            pique = n == "piquier"
            H = 152 if pique else 88
            rep = Image.open(os.path.join(fp.BRUT, n, "Idle", "rotations", {"east": "east", "south": "south", "north": "north"}[d] + ".png")).convert("RGBA")
            f = Image.new("RGBA", (720, H * 5))
            for r, g in enumerate(fp.RANGEES):
                fs = sorted(glob.glob(os.path.join(fp.BRUT, n, "Idle", "animations", g + "*", d, "*.png")))[:9]
                ims = [Image.open(x).convert("RGBA") for x in fs] or [rep] * (0 if d not in gestes.get(g, []) else 1)
                if not ims:
                    continue
                bas = max(i.getbbox()[3] for i in ims)
                for i, im in enumerate(ims):
                    c = Image.new("RGBA", (80, H))
                    c.alpha_composite(im.crop((im.width // 2 - 40, max(0, bas - H + 4), im.width // 2 + 40, bas)),
                                      (0, max(0, H - 4 - bas)))
                    if pique:
                        c = avec_pique(c)
                    f.alpha_composite(c, (i * 80, r * H))
            ecrire(f, n + suffixe)


def avec_pique(c):
    """La pique tenue droite dans le poing avancé (le point le plus en avant, à hauteur de poitrine)."""
    a = np.asarray(c)
    h = np.nonzero(a[..., 3].any(1))[0]
    y0 = h[0] + (h[-1] - h[0]) * 45 // 100
    x = int(np.nonzero(a[h[0] + (h[-1] - h[0]) // 3:y0, :, 3].any(0))[0][-1]) - 2
    fond = Image.new("RGBA", c.size)
    d = ImageDraw.Draw(fond)
    d.rectangle((x - 1, 14, x + 1, h[-1] - 4), fill="#2c1c14")
    d.line((x, 14, x, h[-1] - 4), fill="#8a6040")
    d.polygon([(x, 0), (x - 3, 10), (x, 15), (x + 3, 10)], fill="#5a6274")
    d.line((x, 2, x, 13), fill="#c8d0dc")
    poing = c.crop((x - 4, y0 - 12, x + 6, y0 + 2))
    r = c.copy()
    r.alpha_composite(fond)
    r.alpha_composite(poing, (x - 4, y0 - 12))
    return r


def attelage():
    """Le cheval marche (8 images de PixelLab), les roues tournent, la charrette tressaute à peine."""
    base = Image.open(os.path.join(BRUTS, "attelage.png")).convert("RGBA")
    f = Image.new("RGBA", (332 * 8, 160))
    for i in range(8):
        im = base.copy()
        ch = Image.open(os.path.join(BRUTS, "cheval_%d.png" % (i + 1))).convert("RGBA").crop((22, 0, 160, 148))
        im.paste((0, 0, 0, 0), (172, 0, 336, 164))
        im.alpha_composite(ch, (172, 16))
        for cx, cy, r in ((76, 122, 27), (135, 131, 19)):
            boite = (cx - r, cy - r, cx + r + 1, cy + r + 1)
            m = Image.new("L", (2 * r + 1, 2 * r + 1))
            ImageDraw.Draw(m).ellipse((0, 0, 2 * r, 2 * r), fill=255)
            im.paste(base.crop(boite).rotate(-11.25 * i, Image.NEAREST), boite[:2], m)
        f.alpha_composite(im.crop((2, 0, 334, 153)), (i * 332, 7))
    ecrire(f, "attelage")


def train():
    im = Image.open(os.path.join(BRUTS, "train.png")).convert("RGBA")
    w = im.crop((340, 0, 484, 92))
    f = Image.new("RGBA", (28 * 4 + 340 + 144 * 3 - 112, 92))
    f.alpha_composite(im.crop((28, 0, 340, 92)), (0, 0))
    for k in range(3):
        f.alpha_composite(w, (312 + 144 * k, 0))
    ecrire(f.crop((0, 0, f.width // 4 * 4, 92)), "train")


def huttes():
    """Les huttes du soir découpées une à une (là où le camp diffère de la clairière vide) : elles se montent
    l'une après l'autre dans la scène du foyer."""
    from scipy import ndimage
    vide, camp = (np.asarray(Image.open(os.path.join(BRUTS, n + ".png")).convert("RGB")).astype(float) for n in ("clairiere_aube", "camp_soir"))
    e = ndimage.gaussian_filter(np.abs(vide - camp).sum(2), 3) > 60
    r, b = camp[..., 0], camp[..., 2]
    ciel = np.zeros_like(e)
    ciel[:205] = (r[:205] < b[:205] + 12) | (camp[:205].sum(2) > 420)
    ciel = ndimage.binary_opening(ciel, iterations=1)
    e &= ~ciel
    for nom, (x0, y0, x1, y1) in {"camp_a": (0, 190, 335, 372), "camp_c": (335, 160, 480, 290), "camp_b": (640, 146, 1104, 345)}.items():
        m = np.zeros_like(e)
        m[y0:y1, x0:x1] = e[y0:y1, x0:x1]
        m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=4)) & ~ciel
        l, n = ndimage.label(m)
        t = ndimage.sum(m, l, range(1, n + 1))
        m = np.isin(l, [i + 1 for i in range(n) if t[i] > 1500])
        ecrire(Image.fromarray(np.dstack([camp, m * 255]).astype(np.uint8), "RGBA"), nom)


def generer():
    for n in DECORS:
        ecrire(Image.open(os.path.join(BRUTS, n + ".png")), "pl_" + n)
    huttes()
    figurants()
    attelage()
    train()
    for n in ("canon", "fusee"):
        ecrire(serre(n), n)
    t = serre("troupe_rouge")
    ecrire(t.crop((0, 0, 432, t.height)), "troupe_rouge")
    ecrire(serre("troupe_bleue").transpose(Image.FLIP_LEFT_RIGHT), "troupe_bleue")
    d = json.load(open(FICHIER))
    d["assets"] = sorted(FAITS)
    json.dump(d, open(FICHIER, "w"), indent=1, ensure_ascii=False)
    print(len(FAITS), "images")


if __name__ == "__main__":
    if sys.argv[1:] == ["palette"] or not os.path.exists(FICHIER):
        palette()
    if sys.argv[1:] != ["palette"]:
        generer()
