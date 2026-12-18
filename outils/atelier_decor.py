#!/usr/bin/env python3
"""Décor de l'atelier : une vraie peau de bête tendue (pattes, cou, queue, piquets et lanières),
posée sur un sol de litière de feuilles et de petits cailloux, et les petites bêtes qui s'y
promènent (fourmi, scarabée, cloporte), dessinées vues de dessus dans 8 directions, 2 images de
marche chacune.

Tout est peint dans la palette de l'âge (data/palettes/prehistoire.json), en pixels fins (2 par
unité d'interface). Les tirages sont fixés par une graine : l'image produite est toujours la même.

Usage : python3 outils/atelier_decor.py   (depuis la racine du projet)
Écrit assets/ui/atelier_terre.png (litière répétable), assets/ui/atelier_peau_bete.png,
assets/ui/atelier/bestiole_*.png, et le bloc « atelier » de data/ambiance/prehistoire.json.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_art as A  # noqa: E402

RACINE = A.RACINE
rgb = A.rgb

SOL = 256                     # motif de litière répétable (pixels fins)
PEAU_W, PEAU_H = 720, 432     # peau de bête en pixels fins (360 x 216 unités d'interface : la place libre en 960x540)
# rectangle (pixels fins) du dos de la peau où l'on pose les pièces : le cœur, loin des pattes
ZONE = (120, 84, 480, 264)      # x, y, largeur, hauteur : centres possibles des pièces
COTE_BETE = 24                # case d'une image de bestiole (pixels fins)


# ------------------------------------------------------------------ sol de litière
def feuille(t, rng, cx, cy, g):
    rampes = [
        ["terre_1", "terre_2", "terre_3", "roux_2"],           # feuille morte brune
        ["terre_2", "roux_2", "roux_3", "sable_1"],           # rousse
        ["terre_3", "sable_1", "sable_2", "sable_3"],         # jaunie
        ["aiguille_1", "vegetation_1", "vegetation_2", "vegetation_3"],   # encore verte
        ["brun_2", "terre_1", "terre_2", "terre_3"],          # pourrissante
    ]
    poids = [.3, .22, .16, .14, .18]
    rampe = rampes[rng.choice(len(rampes), p=poids)]
    a = rng.uniform(0, math.pi)
    l, e = rng.uniform(9, 15), rng.uniform(4, 6.5)
    c, s = math.cos(a), math.sin(a)
    pts = []
    for i in range(12):                                     # limbe en amande, un peu dentelé
        u = -1 + 2 * i / 11
        w = e * math.sqrt(max(0, 1 - u * u)) * (1 + .12 * rng.uniform(-1, 1))
        pts.append((cx + c * l * u - s * w, cy + s * l * u + c * w))
    for i in range(11, -1, -1):
        u = -1 + 2 * i / 11
        w = e * math.sqrt(max(0, 1 - u * u)) * (1 + .12 * rng.uniform(-1, 1))
        pts.append((cx + c * l * u + s * w, cy + s * l * u - c * w))
    m = A.poly(t, pts)
    if rng.rand() < .35:                                    # feuille grignotée : un trou
        m &= ~A.ellipse(t, cx + c * l * .3, cy + s * l * .3, 1.6, 1.4)
    t.a[A.decale(m, 1, 1) & ~m] = rgb("brun_1")             # ombre portée sur ce qui est dessous
    A.modele(t, m, rampe, g, .05, taches=.3)
    t.peindre(A.trait(t, [(cx - c * l * .9, cy - s * l * .9), (cx + c * l * 1.1, cy + s * l * 1.1)], 1) & (m | ~m), rampe[0])
    for k in (-.4, 0, .4):                                  # nervures
        bx, by = cx + c * l * k, cy + s * l * k
        for sg in (-1, 1):
            t.peindre(A.trait(t, [(bx, by), (bx + c * 2 + sg * -s * e * .7, by + s * 2 + sg * c * e * .7)], 1) & m, rampe[1])


def sol():
    """Litière de sous-bois répétable : terre sombre, feuilles mortes en couches, cailloux, brindilles, mousse."""
    n = SOL
    t = A.Toile(n, n, 1)
    tout = np.ones((n, n), bool)
    mot = A.doux_periodique(n, n, 7, 16) * .4 + A.doux_periodique(n, n, 8, 64) * .6
    fin = A.hache(n, n, 9)
    niv = np.where(mot > .62, 2, np.where(mot < .36, 0, 1))
    niv = np.where(fin > .95, niv + 1, niv)
    niv = np.where(fin < .04, 0, niv)
    for i, nom in enumerate(["brun_2", "terre_1", "terre_2", "terre_3"]):
        t.peindre(tout & (np.clip(niv, 0, 3) == i), nom)
    rng = np.random.RandomState(5)
    # mousse en coussins
    for i in range(6):
        def mousse(x, y, g=i):
            m = A.galet(t, np.random.RandomState(g + 50), x, y, 9, 6, .35, 9)
            A.modele(t, m, ["aiguille_1", "vegetation_0", "vegetation_1", "vegetation_2"], g + 50, .3, taches=.6)
            t.peindre(m & (A.hache(n, n, g + 51) > .9), "vegetation_3")
        A.tamponner(t, mousse, rng.uniform(0, n), rng.uniform(0, n))
    # brindilles
    for _ in range(9):
        x0, y0, dx, dy = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(-16, 16), rng.uniform(-6, 6)

        def brindille(x, y, dx=dx, dy=dy):
            b = A.trait(t, [(x, y), (x + dx * .5, y + dy * .5 + 1), (x + dx, y + dy)], 1)
            t.a[A.decale(b, 1, 1) & ~b] = rgb("brun_1")
            t.peindre(b, "terre_3")
            t.peindre(b & ~A.decale(b, 0, 1), "sable_1")
        A.tamponner(t, brindille, x0, y0)
    # feuilles mortes, en trois couches
    for i in range(170):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        sous = np.random.RandomState(1000 + i)

        def f(x, y, i=i, sous=sous):
            feuille(t, np.random.RandomState(1000 + i), x, y, 1000 + i)
        A.tamponner(t, f, x, y)
    # petits cailloux par-dessus
    for i in range(22):
        r = rng.uniform(2.4, 5.2)

        def caillou(x, y, r=r, g=i):
            c = A.galet(t, np.random.RandomState(g), x, y, r, r * .72, .3, 7)
            t.a[(A.decale(c, 1, 1) | A.decale(c, 1, 2)) & ~c] = rgb("brun_1")
            A.modele(t, c, ["roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2"], g, .1, taches=.2)
        A.tamponner(t, caillou, rng.uniform(0, n), rng.uniform(0, n))
    return t


# ------------------------------------------------------------------ peau de bête tendue
def peau_bete():
    """Peau d'animal tendue côté chair, vue de dessus : un dos ovale, quatre pattes étirées vers les
    coins, le cou à gauche, la queue à droite ; un liseré de fourrure dépasse tout autour ; chaque
    extrémité est percée et lacée à un piquet planté dans la litière."""
    W, H = PEAU_W, PEAU_H
    S = W / 1640.0                         # géométrie décrite pour 1640 de large, ramenée à W
    t = A.Toile(W, H, 1)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    cx, cy = W / 2, H / 2 + 2
    ang = np.arctan2(y - cy, x - cx)
    # dos : super-ellipse au bord ondulé (bruit angulaire doux)
    a, b = 600.0 * S, 345.0 * S
    ond = np.zeros_like(ang)
    rng = np.random.RandomState(11)
    for k in (3, 5, 7, 11, 17):
        ond += rng.uniform(.006, .016) * np.sin(k * ang + rng.uniform(0, 6.28))
    r = (np.abs((x - cx) / a) ** 2.6 + np.abs((y - cy) / b) ** 2.6) ** (1 / 2.6)
    m = r < 1 + ond
    # pattes, cou et queue : des lobes effilés qui partent du dos vers les piquets
    bouts = []

    def lobe(p0, p1, l0, l1, courbe):
        nonlocal m
        p0 = (cx + p0[0] * S, cy + p0[1] * S)
        p1 = (cx + p1[0] * S, cy + p1[1] * S)
        l0, l1, courbe = l0 * S, l1 * S, courbe * S
        pts_g, pts_d = [], []
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        L = math.hypot(dx, dy)
        nx, ny = -dy / L, dx / L
        for i in range(17):
            u = i / 16
            w = l0 + (l1 - l0) * u ** .8
            bx = p0[0] + dx * u + nx * courbe * math.sin(u * math.pi)
            by = p0[1] + dy * u + ny * courbe * math.sin(u * math.pi)
            pts_g.append((bx + nx * w, by + ny * w))
            pts_d.append((bx - nx * w, by - ny * w))
        im = Image.new("L", (W, H), 0)
        ImageDraw.Draw(im).polygon(pts_g + pts_d[::-1], fill=255)
        ImageDraw.Draw(im).ellipse([p1[0] - l1 * 1.3, p1[1] - l1 * 1.3, p1[0] + l1 * 1.3, p1[1] + l1 * 1.3], fill=255)
        m |= np.array(im) > 0
        bouts.append(p1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            lobe((sx * 400, sy * 210), (sx * 700, sy * 410), 110, 34, sx * sy * 30)
    lobe((-500, -10), (-765, -16), 150, 52, 10)       # cou
    lobe((540, 6), (775, 34), 40, 12, -22)            # queue
    # ombre portée sur la litière
    t.a[(A.decale(m, 3, 4) | A.decale(m, 2, 2)) & ~m] = rgb("brun_1")
    # face chair : ton de fond, ligne du dos, tension vers les piquets, taches, raclures
    d = A.erosions(m, 20).astype(float)
    taches = A._bruit_doux(H, W, 21, 40) * .7 + A._bruit_doux(H, W, 22, 11) * .3
    niv = 2.2 + (taches - .5) * 1.3
    niv -= np.exp(-((y - cy) / 12.0) ** 2) * np.clip(1 - np.abs(x - cx) / (560 * S), 0, 1) * .8
    niv -= np.clip((7 - d) / 7, 0, 1) * 1.3                          # bord qui s'enroule, plus sombre
    for (bx, by) in bouts:                                           # plis de tension en éventail
        vx, vy = bx - cx, by - cy
        L = math.hypot(vx, vy)
        u = ((x - cx) * vx + (y - cy) * vy) / L
        v = (-(x - cx) * vy + (y - cy) * vx) / L
        pres = np.clip(u / L, 0, 1) ** 2
        niv += pres * 1.1 * np.cos(v / 5.0) * np.exp(-np.abs(v) / 32.0)
    hs = A.hache(H, W, 23)
    niv += np.where(hs < .03, -1, 0) + np.where(hs > .985, 1, 0)
    niv += np.tile(A.BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W] * .6
    niv = np.clip(np.round(niv), 0, 4).astype(int)
    for i, nom in enumerate(["peau_1", "peau_2", "peau_3", "peau_4", "peau_5"]):
        t.peindre(m & (niv == i), nom)
    # raclures du grattoir : petits traits clairs parallèles
    for _ in range(60):
        px, py = rng.uniform(cx - a * .8, cx + a * .8), rng.uniform(cy - b * .75, cy + b * .75)
        if not m[int(py), int(px)]:
            continue
        aa = rng.uniform(-.4, .4)
        for k in range(rng.randint(2, 4)):
            q = A.trait(t, [(px + k * 2 * math.sin(aa), py - k * 2 * math.cos(aa)),
                            (px + k * 2 * math.sin(aa) + 7 * math.cos(aa), py - k * 2 * math.cos(aa) + 7 * math.sin(aa))], 1) & m
            t.peindre(q & (A.hache(H, W, k + int(px)) < .75), "peau_5")
    # liseré de fourrure : poils qui dépassent du bord
    autour = m.copy()
    for k in range(1, 4):
        autour |= A.decale(m, k, 0) | A.decale(m, -k, 0) | A.decale(m, 0, k) | A.decale(m, 0, -k)
    poil = (autour & ~m & (A._bruit_doux(H, W, 31, 2) > .4)) | (m & (d <= 2))
    hp = A.hache(H, W, 32)
    t.peindre(poil & (hp < .35), "roux_2")
    t.peindre(poil & (hp >= .35), "roux_3")
    t.peindre(poil & (hp > .7), "roux_4")
    t.peindre(poil & (hp > .93), "roux_5")
    t.peindre(poil & (hp < .08), "roux_1")
    # trous de laçage, lanières et piquets
    for (bx, by) in bouts:
        vx, vy = bx - cx, by - cy
        L = math.hypot(vx, vy)
        ux, uy = vx / L, vy / L
        tx, ty = bx + ux * 20, by + uy * 14
        tx, ty = min(max(tx, 7), W - 7), min(max(ty, 12), H - 6)
        t.peindre(A.ellipse(t, bx, by, 2.5, 2), "nuit_1")
        lan = A.trait(t, [(bx, by), ((bx + tx) / 2, (by + ty) / 2 + 1), (tx, ty - 3)], 2)
        t.a[A.decale(lan, 1, 2) & ~lan & ~t.plein] = rgb("brun_1")
        A.modele(t, lan, ["roux_2", "sable_1", "sable_2", "sable_3"], int(bx), .05, taches=.2)
        piq = A.trait(t, [(tx, ty - 8), (tx + 1, ty + 3)], 5)
        t.a[(A.decale(piq, 2, 3) | A.decale(piq, 1, 1)) & ~piq & ~t.plein] = rgb("brun_1")
        A.modele(t, piq, A.BOIS, int(tx), .1)
        A.modele(t, A.ellipse(t, tx, ty - 8, 2.5, 1.7), A.AUBIER, int(ty), .05)
    t.plein |= m | autour
    return t


# ------------------------------------------------------------------ petites bêtes
def _forme(d, cote, angle, formes):
    """Dessine des formes décrites dans le repère de la bête (avant = -y) tournées de angle."""
    c, s = math.cos(angle), math.sin(angle)
    o = cote / 2

    def tr(px, py):
        return (o + px * c - py * s, o + px * s + py * c)
    for kind, pts, coul, ep in formes:
        p = [tr(*q) for q in pts]
        if kind == "poly":
            d.polygon(p, fill=coul)
        elif kind == "ligne":
            d.line(p, fill=coul, width=ep)
        elif kind == "point":
            d.point(p, fill=coul)


def _ovale(cx, cy, rx, ry, n=14):
    return [(cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _pattes(paires, y0, pas, long_, coul, image, avance=1.6):
    f = []
    for i in range(paires):
        yy = y0 + i * pas
        for sg in (-1, 1):
            groupe = (i + (0 if sg < 0 else 1)) % 2               # marche en trépied alterné
            dy = (-avance if groupe == image else avance)
            f.append(("ligne", [(0, yy), (sg * long_ * .6, yy + dy * .3), (sg * long_, yy + dy)], coul, 1))
    return f


def bete(espece, image, angle):
    cote = COTE_BETE
    im = Image.new("RGBA", (cote, cote), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    N1, N2, C1, C2 = rgb("nuit_1"), rgb("nuit_2"), rgb("ciel_1"), rgb("ciel_2")
    if espece == "fourmi":
        f = _pattes(3, -0.5, 1.4, 4.2, N1, image)
        f += [("ligne", [(-.6, -4.5), (-2.4, -7.2)], N1, 1), ("ligne", [(.6, -4.5), (2.4, -7.2)], N1, 1),
              ("poly", _ovale(0, -4, 1.4, 1.4, 8), N2, 0), ("poly", _ovale(0, 0, 1.1, 1.8, 8), N2, 0),
              ("poly", _ovale(0, 4.2, 2.2, 2.8, 10), N2, 0),
              ("point", [(-.6, 3.2)], C1, 0), ("point", [(-.4, -4.5)], C1, 0)]
    elif espece == "scarabee":
        V0, V1, V2 = rgb("aiguille_1"), rgb("vegetation_1"), rgb("vegetation_3")
        f = _pattes(3, -1.5, 2.4, 6.0, N1, image, 2.0)
        f += [("ligne", [(-1, -6.5), (-3, -8.5)], N1, 1), ("ligne", [(1, -6.5), (3, -8.5)], N1, 1),
              ("poly", _ovale(0, -5.6, 2.0, 1.4, 8), N2, 0),
              ("poly", _ovale(0, 1.2, 4.4, 6.0, 16), V0, 0),
              ("poly", _ovale(-1.1, -.3, 2.4, 3.6, 12), V1, 0),
              ("ligne", [(0, -4.4), (0, 7)], N1, 1),
              ("ligne", [(-2.2, -2.5), (-2.4, 1.5)], V2, 1)]
    else:   # cloporte
        G1, G2, G3 = rgb("gris_2"), rgb("gris_3"), rgb("gris_4")
        f = _pattes(7, -3.5, 1.15, 4.6, G1, image, 1.0)
        f += [("ligne", [(-1.2, -6.2), (-3.5, -8.4)], G1, 1), ("ligne", [(1.2, -6.2), (3.5, -8.4)], G1, 1),
              ("poly", _ovale(0, 0, 3.8, 6.4, 16), G2, 0)]
        for k in range(-5, 6, 2):
            f.append(("ligne", [(-3.4 * math.sqrt(max(0, 1 - (k / 6.4) ** 2)), k), (3.4 * math.sqrt(max(0, 1 - (k / 6.4) ** 2)), k)], G1, 1))
        f.append(("ligne", [(-1.2, -4), (-1.6, 3)], G3, 1))
    _forme(d, cote, angle, f)
    return im


def planche_bete(espece):
    """8 directions (lignes : 0 = vers le haut, puis sens horaire par 45°) x 2 images de marche."""
    pl = Image.new("RGBA", (COTE_BETE * 2, COTE_BETE * 8), (0, 0, 0, 0))
    for di in range(8):
        for im in range(2):
            pl.alpha_composite(bete(espece, im, di * math.pi / 4), (im * COTE_BETE, di * COTE_BETE))
    return pl


BESTIOLES = [
    {"id": "fourmi", "nombre": 5, "vitesse": [16, 26]},
    {"id": "scarabee", "nombre": 1, "vitesse": [7, 11]},
    {"id": "cloporte", "nombre": 2, "vitesse": [6, 10]},
]


def main():
    sol().image().save(os.path.join(RACINE, "assets/ui/atelier_terre.png"))
    peau_bete().image().save(os.path.join(RACINE, "assets/ui/atelier_peau_bete.png"))
    os.makedirs(os.path.join(RACINE, "assets/ui/atelier"), exist_ok=True)
    bestioles = []
    for b in BESTIOLES:
        chemin = "ui/atelier/bestiole_%s.png" % b["id"]
        planche_bete(b["id"]).save(os.path.join(RACINE, "assets", chemin))
        bestioles.append(dict(b, planche=chemin))
    # icône (20x20 pixels fins) pour la note de mise à jour : une fourmi de biais
    icone = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    icone.alpha_composite(bete("fourmi", 0, math.pi / 4).crop((2, 2, 22, 22)))
    icone.save(os.path.join(RACINE, "assets/ui/atelier/icone_fourmi.png"))
    fic = os.path.join(RACINE, "data/ambiance/prehistoire.json")
    d = json.load(open(fic))
    d["atelier"] = {
        "note": "Décor de l'atelier pour cet âge (outils/atelier_decor.py). sol : motif répété sur tout l'écran ; peau : image posée au centre de la place libre ; zone : rectangle de la peau (pixels fins de l'image) où l'on pose les pièces. bestioles : planches de 8 directions x 2 images (case en pixels fins), vitesse en unités d'interface par seconde ; elles errent sur la litière, traversent parfois la peau et se cachent un moment sous une pièce posée.",
        "sol": "ui/atelier_terre.png",
        "peau": "ui/atelier_peau_bete.png",
        "zone": list(ZONE),
        "case_bestiole": COTE_BETE,
        "cachette_s": [2.5, 7.0],
        "traversee": 0.35,
        "bestioles": bestioles,
    }
    open(fic, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print("décor de l'atelier écrit")


if __name__ == "__main__":
    main()
