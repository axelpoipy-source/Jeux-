#!/usr/bin/env python3
"""Plantes de l'Ancien Monde à la place de celles d'Amérique (liste d'Axel, 27/12) : euphorbes au lieu des cactus
cierges, aloès arborescents au lieu des cactus raquettes, aloès en fleur au lieu des agaves, aulnes blancs au lieu
des cyprès chauves. Les identifiants des objets restent (mondes sauvegardés), le dessin et le nom changent.
Peint par code ou tiré des dessins PixelLab voisins, avec leurs couleurs.
À relancer après outils/bibliotheque.py, qui réécrit data/objets/bibliotheque.json.
Usage : python3 outils/assets_plantes_ancien_monde.py, puis outils/emprises.py et outils/carte_symboles.py
"""
import json
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIBLIO = os.path.join(RACINE, "assets", "bibliotheque")
OBJETS = os.path.join(RACINE, "data", "objets", "bibliotheque.json")
PALETTE = os.path.join(RACINE, "data", "palettes", "prehistoire_pixellab.json")
TRAIT = (16, 24, 18)
VERTS = ((40, 56, 40), (58, 80, 52), (84, 106, 66), (112, 132, 82), (142, 156, 102))
BOIS = ((44, 34, 28), (68, 52, 40), (92, 72, 54), (120, 98, 74), (146, 122, 94))


def lire(rel):
    return np.array(Image.open(os.path.join(BIBLIO, rel)).convert("RGBA"))


class Toile:
    def __init__(self, w, h):
        self.a = np.zeros((h, w, 4), np.uint8)
        self.y, self.x = np.mgrid[0:h, 0:w] + 0.5

    def tige(self, pts, r0, r1, teintes, cotes=3, graine=0):
        """Une tige côtelée au bout rond : lumière à gauche, arêtes et sillons le long de la tige."""
        pts = np.array(pts, float)
        n = 40
        t = np.linspace(0, 1, n)
        k = len(pts) - 1                                  # courbe de Bézier passant par les points donnés
        c = sum(np.outer(_bin(k, i) * t ** i * (1 - t) ** (k - i), pts[i]) for i in range(k + 1))
        meilleur = np.full(self.x.shape, 1e9)
        u = np.zeros(self.x.shape)
        long = np.zeros(self.x.shape)
        for i in range(n - 1):
            (ax, ay), (bx, by) = c[i], c[i + 1]
            dx, dy = bx - ax, by - ay
            l2 = dx * dx + dy * dy + 1e-6
            s = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / l2, 0, 1)
            r = r0 + (r1 - r0) * (i + s) / n
            ex, ey = self.x - ax - s * dx, self.y - ay - s * dy
            d = np.hypot(ex, ey) / r
            m = d < meilleur
            meilleur = np.where(m, d, meilleur)
            u = np.where(m, np.clip((ex * -dy + ey * dx) / np.sqrt(l2) / r, -1, 1), u)
            long = np.where(m, i + s, long)
        dedans = meilleur <= 1
        bord = (meilleur <= 1 + 1.15 / min(r0, r1)) & ~dedans
        self.a[bord] = TRAIT + (255,)
        phase = u * cotes * 0.5 + 0.25
        arete = np.abs(phase - np.round(phase)) * 2        # 0 sur l'arête, 1 au fond du sillon
        f = 2.5 - 1.5 * u - 1.25 * (arete > 0.62) + 0.9 * (arete < 0.2)
        if teintes is VERTS:                               # les aiguillons, par paires régulières sur les arêtes
            f += 1.2 * ((arete < 0.3) & (np.floor(long * 1.3 + graine) % 3 == 0))
        niv = np.clip(np.round(f), 0, 4).astype(int)
        self.a[dedans] = np.concatenate([np.array(teintes)[niv], np.full(niv.shape + (1,), 255)], -1)[dedans]

    def coller(self, img, x, y):
        """L'image, son milieu bas en (x, y)."""
        h, w = img.shape[:2]
        x0, y0 = int(round(x - w / 2)), int(round(y - h))
        for j in range(h):
            for i in range(w):
                if img[j, i, 3] > 128 and 0 <= y0 + j < self.a.shape[0] and 0 <= x0 + i < self.a.shape[1]:
                    self.a[y0 + j, x0 + i] = img[j, i]


def a_la_palette(im):
    """Chaque teinte ramenée à la plus proche de la palette de l'âge."""
    pal = np.array([[int(v[i:i + 2], 16) for i in (0, 2, 4)] for v in json.load(open(PALETTE, encoding="utf-8"))["couleurs"].values()], float)
    a = np.array(im)
    vus, ou = np.unique(a[..., :3].reshape(-1, 3), axis=0, return_inverse=True)
    poids = np.array((0.9, 1.2, 0.7))
    pris = pal[[int((((pal - c) * poids) ** 2).sum(-1).argmin()) for c in vus]].astype(np.uint8)
    a[..., :3] = pris[ou.reshape(-1)].reshape(a.shape[0], a.shape[1], 3)
    a[a[..., 3] == 0] = 0
    return Image.fromarray(a)


def _bin(n, k):
    r = 1
    for i in range(k):
        r = r * (n - i) // (i + 1)
    return r


def coussin(graine):
    """L'euphorbe résinifère du Maroc : des dizaines de tiges courtes et serrées, en coussin rond."""
    t = Toile(108, 92)
    g = np.random.default_rng(graine)
    tiges = []
    for rang, (n, haut, y) in enumerate(((7, 56, 48), (8, 46, 56), (7, 34, 64), (5, 20, 72))):
        for i in range(n):
            f = (i + 0.5 * (rang % 2) + 0.25) / n * 2 - 1
            x = 54 + f * ((26, 36, 34, 26)[rang])
            h = haut * (1 - 0.45 * f * f) + g.uniform(-4, 4)
            tiges.append((x, y + 12 - (rang * 5 - 6) * f * f + g.uniform(-1, 1), h, f))
    for x, y, h, f in tiges:
        p = [(54 + (x - 54) * 0.84, y), (x, y - h * 0.4), (x + f * 4, y - h * 0.86)]
        t.tige(p, 4.6, 4.2, VERTS, 3, int(x))
    return t


def candelabre(graine):
    """L'euphorbe candélabre d'Afrique de l'Est, vieille : un tronc court et ligneux, une couronne dense et dressée."""
    t = Toile(112, 144)
    g = np.random.default_rng(graine)
    branches = []
    for rang in range(3):
        n = (9, 8, 5)[rang]
        for i in range(n):
            f = (i + 0.5) / n * 2 - 1 + g.uniform(-0.05, 0.05)
            ouvert = (46, 38, 22)[rang]
            haut = (14, 34, 52)[rang] + 26 * f * f + g.uniform(-5, 5)
            branches.append((f * ouvert, haut, f))
    for dx, haut, f in branches[:9]:
        t.tige([(56, 92), (56 + dx * 1.15, 90 - 6 * abs(f)), (56 + dx, haut + 26), (56 + dx, haut)], 4.4, 4.0, VERTS, 3, int(dx))
    t.tige([(48, 137), (55, 128), (56, 112)], 3.2, 5, BOIS, 2)
    t.tige([(65, 137), (58, 128), (56, 112)], 3.2, 5, BOIS, 2)
    t.tige([(55, 136), (57, 112), (56, 84)], 7.5, 6.5, BOIS, 5)
    for dx, haut, f in branches[9:]:
        t.tige([(56, 94), (56 + dx * 0.9, 80 + 8 * abs(f)), (56 + dx, haut + 24), (56 + dx, haut)], 4.6, 4.2, VERTS, 3, int(dx))
    return t


def reduire(a, k):
    im = Image.fromarray(a)
    im = im.crop(im.getbbox())
    return np.array(im.resize((round(im.width * k), round(im.height * k)), Image.NEAREST))


def arborescent(rang):
    """L'aloès arborescent : des rosettes au bout de branches grises, une jupe de feuilles sèches dessous."""
    plan = (((22, 40, 0, 0.62), (60, 34, 1, 0.66), (42, 24, 2, 0.7), (40, 58, 0, 0.56)),
            ((20, 46, 1, 0.66), (66, 42, 0, 0.6), (45, 30, 1, 0.74)),
            ((18, 36, 2, 0.58), (44, 22, 0, 0.66), (70, 38, 2, 0.6), (30, 58, 1, 0.52), (58, 60, 0, 0.52)))[rang]
    t = Toile(90, 88)
    for x, y, _s, _k in plan:
        t.tige([(45, 84), (44 + (x - 45) * 0.2, 70), (x, y + 14), (x, y - 2)], 3.6, 2.6, BOIS, 3)
    for x, y, s, k in plan:
        for i in range(5):                                 # feuilles sèches rabattues
            f = i / 2 - 1
            t.tige([(x, y - 3), (x + f * 6, y + 1), (x + f * 8, y + 8 - 2 * abs(f))], 1.8, 0.9, BOIS, 1)
        r = reduire(lire("plante_desert/aloes_%d_pl_3q.png" % (s + 1)), k)
        t.coller(r if (rang + s) % 2 else r[:, ::-1], x, y + 5)
    return t


FLEURS = (((122, 70, 78), (168, 110, 108), (204, 160, 146)), ((132, 104, 58), (176, 146, 84), (206, 180, 116)), ((112, 58, 66), (156, 86, 92), (190, 126, 122)))


def en_fleur(rang):
    """L'aloès en fleur : la rosette, et une ou deux hampes à grappe serrée, plus claire vers le bas."""
    r = lire("plante_desert/agave_%d_pl_3q.png" % (rang + 1))
    h, w = r.shape[:2]
    t = Toile(w, h + 40)
    hampes = (((w * 0.5, 4, 0),), ((w * 0.42, 14, -5), (w * 0.6, 2, 5)), ((w * 0.52, 8, 3),))[rang]
    for x, haut, biais in hampes:
        t.tige([(w / 2, h + 14), (x, h - 4), (x + biais, haut + 10)], 1.5, 1.2, BOIS, 1)
        for i in range(26):                                # tubes pendants, en épi pointu
            y = haut + i
            large = np.interp(i, (0, 6, 18, 26), (0.8, 2.6, 4.6, 5.2))
            for dx in np.arange(-large, large + 0.1, 1.0):
                px, py = int(round(x + biais + dx)), int(round(y + abs(dx) * 0.7))
                f = (py + int(abs(px) * 1.7)) % 4
                t.a[py, px] = tuple(FLEURS[rang][0 if f == 0 or dx > large - 1 else 2 if f == 1 and dx < 1 else 1]) + (255,)
    # le trait autour des grappes
    plein = t.a[..., 3] > 0
    bord = np.zeros_like(plein)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        bord |= np.roll(plein, (dy, dx), (0, 1))
    t.a[bord & ~plein] = TRAIT + (255,)
    t.coller(r, w / 2, h + 40)
    return t


def aulne_blanc(rang):
    """L'aulne blanc : feuillage plus clair, gris vert, et tronc lisse gris pâle, d'après l'aulne glutineux retourné."""
    a = lire("arbre/aulne_glutineux_%d_pl_3q.png" % (2 - rang))[:, ::-1].copy()
    h = a.shape[0]
    c = a[..., :3].astype(float)
    vert = c[..., 1] > c[..., 0] + 3
    lum = c.mean(-1, keepdims=True)
    feuille = lum * np.array((0.98, 1.16, 0.80)) * 1.22 + np.array((4, 8, 4))
    ecorce = lum * np.array((1.05, 1.02, 0.96)) * 1.42 + 6
    n = np.where(vert[..., None], feuille, np.where(lum < 26, c, ecorce))
    a[..., :3] = np.clip(n, 0, 255)
    im = Image.fromarray(a)                                # port plus élancé, sur plusieurs rejets
    im = im.resize((round(im.width * (0.8 if rang == 0 else 0.86)), h), Image.NEAREST) if rang else im
    t = Toile(im.width, h)
    t.a = np.array(im)
    return t


PIECES = {
    "cactus_colonne_1": ("euphorbe_coussin_1", "euphorbe résinifère", lambda: coussin(4)),
    "cactus_colonne_2": ("euphorbe_vieille_1", "euphorbe candélabre", lambda: candelabre(7)),
    "cactus_colonne_3": (None, "euphorbe des Canaries", None),
    "figuier_barbarie_1": ("aloes_arborescent_1", "aloès arborescent", lambda: arborescent(0)),
    "figuier_barbarie_2": ("aloes_arborescent_2", "aloès arborescent", lambda: arborescent(1)),
    "figuier_barbarie_3": ("aloes_arborescent_3", "aloès arborescent", lambda: arborescent(2)),
    "agave_1": ("aloes_en_fleur_1", "aloès en fleur", lambda: en_fleur(0)),
    "agave_2": ("aloes_en_fleur_2", "aloès en fleur", lambda: en_fleur(1)),
    "agave_3": ("aloes_en_fleur_3", "aloès en fleur", lambda: en_fleur(2)),
    "cypres_chauve_1": ("aulne_blanc_1", "aulne blanc", lambda: aulne_blanc(0)),
    "cypres_chauve_2": ("aulne_blanc_2", "aulne blanc", lambda: aulne_blanc(1)),
}


# La place au sol des dessins remplacés, gardée telle quelle : le peuplement en dépend (outils/emprises.py).
EMPRISES = {
    "cactus_colonne_1": [-17.0, -69.5, 17.0, 0.0, -5.0, 4.5],
    "cactus_colonne_2": [-18.0, -69.0, 18.0, 0.0, -15.5, 15.5],
    "figuier_barbarie_1": [-16.0, -38.0, 15.5, 0.0, -7.0, 6.5],
    "figuier_barbarie_2": [-20.0, -34.5, 19.5, 0.0, -19.0, 12.5],
    "figuier_barbarie_3": [-18.5, -39.5, 18.5, 0.0, -7.0, 10.5],
    "agave_1": [-17.5, -30.0, 17.0, 0.0, -13.0, 14.0],
    "agave_2": [-19.5, -36.5, 19.5, 0.0, -11.5, 8.0],
    "agave_3": [-18.0, -33.5, 18.0, 0.0, -15.0, 15.0],
    "cypres_chauve_1": [-50.5, -117.5, 50.5, 0.0, -31.0, 31.5],
    "cypres_chauve_2": [-54.0, -121.5, 53.5, 0.0, -44.0, 42.0],
}
LARGEURS = {"cactus_colonne_1": 34, "cactus_colonne_2": 36, "figuier_barbarie_1": 32, "figuier_barbarie_2": 40, "figuier_barbarie_3": 38,
            "agave_1": 36, "agave_2": 40, "agave_3": 36, "cypres_chauve_1": 102, "cypres_chauve_2": 108}


def main():
    ecrits, cadres = [], {}
    for ident, (fichier, _nom, dessin) in PIECES.items():
        if dessin is None:
            continue
        im = Image.fromarray(dessin().a)
        x0, y0, x1, y1 = im.getbbox()
        l = (x1 - x0 + 3) // 4 * 4                         # cadre en unités entières, le pied au bas
        toile = Image.new("RGBA", (l, (y1 - y0 + 3) // 4 * 4))
        toile.paste(im.crop((x0, y0, x1, y1)), ((l - x1 + x0) // 2, toile.height - y1 + y0))
        rel = "bibliotheque/%s/%s.png" % ("arbre" if "aulne" in fichier else "plante_desert", fichier)
        toile = a_la_palette(toile)
        toile.save(os.path.join(RACINE, "assets", rel))
        ecrits.append(rel)
        cadres[ident] = (rel, [toile.width // 2, toile.height // 2])
        print(ident, rel, "cadre", [toile.width // 2, toile.height // 2])
    d = json.load(open(OBJETS, encoding="utf-8"))
    for o in d["objets"]:
        if o["id"] == "fleurs_bleues_1":                   # le lin sauvage, là où poussaient des fleurs bleues (assets_champs.py)
            o["cousin"] = {"id": "lin_sauvage", "part": 0.8}
        if o["id"] in PIECES:
            o["nom"] = PIECES[o["id"]][1]
            if "libelle_action" in o:
                o["libelle_action"] = "Abattre l'" + o["nom"]
            if o["id"] in cadres:
                o["sprite"]["feuille"], o["sprite"]["cadre"] = cadres[o["id"]]
                o["emprise"] = EMPRISES[o["id"]]
                o["largeur"] = LARGEURS[o["id"]]
    with open(OBJETS, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    d = json.load(open(PALETTE, encoding="utf-8"))
    d["assets"] += [x for x in ecrits if x not in d["assets"]]
    with open(PALETTE, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
