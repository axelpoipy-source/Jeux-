#!/usr/bin/env python3
"""Feux et flammes (demande d'Axel du 20/12) : flammes animées en boucle, dessinées en résolution
d'art (2x), pour tout ce qui brûle : foyer de voyage, grand feu de la tribu, foyer de cuisine du camp,
bouches et cheminées des fours, petit feu de la hutte. (L'arbre frappé par la foudre brûle selon
sa propre forme : scripts/incendie.gd.)

Chaque type de flamme est une feuille de N images (une ligne) ; le jeu les pose par-dessus l'objet
(bloc « flammes » des données, data/flammes.json). Les foyers ont une base dessinée à part (cendres,
bûches, pierres), plus une couche « devant » (pierres et bouts de bûches du premier rang) qui passe
par-dessus les flammes.

Les flammes sont tirées d'un champ de chaleur : langues de feu qui ondulent (harmoniques entières de
la phase : la boucle se referme sans saut) rongées par un bruit qui monte (bruit périodique sur la
hauteur de l'image, décalé d'une période entière sur la boucle). Seuil en cinq tons : cœur pâle,
jaune, orange, rouge, rouge sombre (data/palettes/feu.json, réservé au feu comme feu_1..3).

Quand PixelLab redonne du crédit, une feuille faite là-bas remplace une feuille d'ici sans code :
même nom, même cadre, même nombre d'images (ou changer « frames » dans data/flammes.json).

Usage : python3 outils/assets_feu.py   (depuis la racine du projet)
"""
import json
import math
import os
import random

from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(ICI)
ASSETS = os.path.join(RACINE, "assets")

_pal = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json")))["couleurs"]
_pal.update(json.load(open(os.path.join(RACINE, "data/palettes/feu.json")))["couleurs"])
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}
TONS = ["feu_5", "feu_3", "feu_1", "feu_2", "feu_4"]       # du bord vers le cœur
SEUILS = [0.10, 0.20, 0.36, 0.58, 0.84]
SORTIES = []


def sauver(img, rel):
    chemin = os.path.join(ASSETS, rel)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    img.save(chemin)
    SORTIES.append(rel)


# ------------------------------------------------------------------ bruit périodique
class Bruit:
    """Bruit de valeur lissé, périodique en y (période py) : en le faisant défiler d'une période
    entière sur la boucle, la dernière image raccorde la première."""

    def __init__(self, graine, cx, py, pas):
        r = random.Random(graine)
        self.pas = pas
        self.nx = int(cx / pas) + 3
        self.ny = max(1, round(py / pas))
        self.py = self.ny * pas
        self.v = [[r.random() for _ in range(self.ny)] for _ in range(self.nx)]

    def __call__(self, x, y):
        fx = x / self.pas
        fy = (y % self.py) / self.pas
        ix, iy = int(math.floor(fx)), int(math.floor(fy))
        tx, ty = fx - ix, fy - iy
        tx = tx * tx * (3 - 2 * tx)
        ty = ty * ty * (3 - 2 * ty)
        ix = max(0, min(self.nx - 2, ix))
        a = self.v[ix][iy % self.ny]
        b = self.v[ix + 1][iy % self.ny]
        c = self.v[ix][(iy + 1) % self.ny]
        d = self.v[ix + 1][(iy + 1) % self.ny]
        return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


# ------------------------------------------------------------------ flammes
def flammes(W, H, langues, n=8, graine=1, base=None, rongee=0.55, etincelles=3, braises=0, pied_rond=False, lit=None):
    """N images W x H (pixels d'art) d'un feu fait de « langues » : (x du pied, hauteur, demi-largeur
    au pied, phase propre, amplitude d'ondulation). base : ligne du pied des flammes (défaut H - 2).
    pied_rond : flammes en goutte, sans pied plat (un feu qui prend dans un feuillage).
    lit : (demi-largeur, demi-hauteur) du lit de braises d'un foyer vu de trois quarts : les langues en
    sortent en goutte, chacune à sa profondeur, et les braises ferment le pied (Axel, 24/12 : la flamme
    était « coupée droit en bas »)."""
    base = H - 2 if base is None else base
    if lit:
        base = H - 1 - lit[1]           # le milieu du lit, qui touche le bas de l'image
        pied_rond = True
    rng = random.Random(graine)
    b1 = Bruit(graine * 7 + 1, W, H, 5)
    b2 = Bruit(graine * 7 + 2, W, H, 2.5)
    images = []
    sparks = [(rng.uniform(-0.35, 0.35), rng.random(), rng.uniform(0.6, 1.25), rng.random() * math.tau)
              for _ in range(etincelles)]
    centre = sum(l[0] for l in langues) / len(langues)
    plis = _braises(W, base, centre, lit, graine) if lit else []
    for f in range(n):
        ph = math.tau * f / n
        defile = H * f / n             # le bruit monte d'une période sur la boucle
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        champ = [[0.0] * W for _ in range(H)]
        for (lx, lh, lw, lp, la) in langues:
            hauteur = lh * (1 + 0.10 * math.sin(ph + lp) + 0.05 * math.sin(2 * ph + 2 * lp))
            pied = base
            if lit:         # au milieu devant, sur les côtés en retrait : le pied suit la courbe du lit
                pied += lit[1] * (0.75 * math.sqrt(max(0.0, 1 - ((lx - centre) / lit[0]) ** 2)) - 0.2)
            for y in range(H):
                v = (pied - y) / hauteur
                if v < -0.12 or v > 1.0:
                    continue
                vv = max(0.0, v)
                hw = lw * (1 - vv) ** 0.85 * (0.8 + 0.2 * min(1.0, vv * 6)) + 0.6
                if pied_rond:
                    if v < 0:
                        continue
                    hw = max(0.5, hw * math.sqrt(min(1.0, vv / 0.28)))
                cx = lx + la * vv ** 1.5 * math.sin(ph + lp + vv * 2.6) + 0.4 * la * vv * math.sin(2 * ph + lp)
                for x in range(W):
                    d = abs(x + 0.5 - cx) / hw
                    if d >= 1:
                        continue
                    h = (1 - d ** 1.6) * (1 - 0.55 * vv ** 1.4)
                    if v < 0:
                        h *= 1 + v / 0.12        # pied des flammes adouci
                    if h > champ[y][x]:
                        champ[y][x] = h
        for y in range(H):
            v = max(0.0, (base - y) / max(1.0, H * 0.85))
            for x in range(W):
                h = champ[y][x]
                if h <= 0:
                    continue
                nz = 0.65 * b1(x, y + defile) + 0.35 * b2(x, y + defile * 2)
                h = h - rongee * nz * (0.45 + v) + 0.14
                ton = None
                for k in range(len(SEUILS) - 1, -1, -1):
                    if h > SEUILS[k] + 0.12:
                        ton = TONS[k]
                        break
                if ton:
                    img.putpixel((x, y), P[ton])
        _nettoyer(img)
        # le lit : chaque braise rougeoie à son rythme, sous les flammes
        for (x, y, force, phase) in plis:
            if img.getpixel((x, y))[3] == 0:
                h = force + 0.13 * math.sin(ph + phase)
                ton = "feu_2" if h > 0.86 else "feu_1" if h > 0.6 else "feu_3" if h > 0.36 else "feu_5" if h > 0.16 else None
                if ton:
                    img.putpixel((x, y), P[ton])
        # étincelles qui montent en tournoyant, chacune sur sa propre boucle
        for (dx, off, vit, sp) in sparks:
            t = (f / n * vit + off) % 1.0
            y = round(base - 6 - t * (H - 4))
            x = round(centre + dx * W * 0.6 + 2 * math.sin(sp + t * 9))
            if 0 <= x < W and 0 <= y < H and img.getpixel((x, y))[3] == 0:
                img.putpixel((x, y), P["feu_2" if t < 0.5 else "feu_1"])
        # braises au pied, qui rougeoient
        br = random.Random(graine * 31)
        for k in range(braises):
            x = round(centre + br.uniform(-1, 1) * W * 0.32)
            y = base + br.choice((0, 1))
            if 0 <= x < W and 0 <= y < H:
                ton = ("feu_3", "feu_1", "feu_5", "feu_2")[(k + f * (1 + k % 3)) % 4]
                img.putpixel((x, y), P[ton])
        images.append(img)
    return images


def _braises(W, cy, cx, lit, graine):
    """Braises d'un lit ovale : (x, y, force, phase), vives au milieu, éparses et sombres au bord."""
    r = random.Random(graine * 53)
    res = []
    for y in range(math.ceil(cy - lit[1]), math.floor(cy + lit[1]) + 1):
        x = 0
        while x < W:
            large = r.choice((1, 2, 2, 3))            # des morceaux, pas des points
            force, phase = r.uniform(-0.38, 0.30), r.random() * math.tau
            for k in range(x, min(W, x + large)):
                d = ((k + 0.5 - cx) / lit[0]) ** 2 + ((y - cy) / lit[1]) ** 2
                if d < 1:
                    res.append((k, y, 0.92 - 0.75 * d + force, phase))
            x += large
    return res


def _nettoyer(img):
    """Retire les pixels isolés (aucun voisin) et bouche les trous d'un pixel : un dessin net."""
    W, H = img.size
    src = img.copy()
    for y in range(H):
        for x in range(W):
            a = src.getpixel((x, y))[3]
            voisins = [src.getpixel((x + dx, y + dy)) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                       if 0 <= x + dx < W and 0 <= y + dy < H]
            pleins = [c for c in voisins if c[3]]
            if a and not pleins:
                img.putpixel((x, y), (0, 0, 0, 0))
            elif not a and len(pleins) == 4:
                img.putpixel((x, y), pleins[1])


def feuille(images, rel):
    W, H = images[0].size
    out = Image.new("RGBA", (W * len(images), H), (0, 0, 0, 0))
    for i, im in enumerate(images):
        out.alpha_composite(im, (i * W, 0))
    sauver(out, rel)


# ------------------------------------------------------------------ bases des foyers
class Toile:
    def __init__(self, w, h):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    def px(self, x, y, nom):
        x, y = round(x), round(y)
        if 0 <= x < self.img.width and 0 <= y < self.img.height:
            self.img.putpixel((x, y), P[nom])

    def ellipse(self, cx, cy, rx, ry, nom, tache=None):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1:
                    self.px(x, y, nom if tache is None else tache(x, y))

    def plein(self, x, y):
        return 0 <= x < self.img.width and 0 <= y < self.img.height and self.img.getpixel((x, y))[3] > 0

    def contour(self, nom="nuit_1"):
        src = self.img.copy()
        W, H = src.size
        for y in range(H):
            for x in range(W):
                if src.getpixel((x, y))[3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < W and 0 <= y + dy < H and src.getpixel((x + dx, y + dy))[3]:
                        self.img.putpixel((x, y), P[nom])
                        break


def pierre(t, cx, cy, rx, ry, graine):
    """Galet vu de trois quarts : dessus éclairé, flanc, pied dans l'ombre, joint sombre."""
    r = random.Random(graine)
    tons = r.choice((("gris_2", "gris_3", "gris_4", "gris_5"), ("roche_ombre", "pierre_1", "pierre_2", "gris_5"),
                     ("gris_2", "gris_3", "pierre_1", "pierre_2")))

    def tache(x, y):
        dy = (y + 0.5 - cy) / ry
        dx = (x + 0.5 - cx) / rx
        if dy > 0.45:
            return tons[0]
        if dy - dx * 0.3 < -0.35:
            return tons[3] if r.random() < 0.85 else tons[2]
        return tons[2] if dy < 0.05 else tons[1]
    t.ellipse(cx, cy, rx + 0.8, ry + 0.8, "nuit_2")
    t.ellipse(cx, cy, rx, ry, None, tache)


def buche(t, x0, y0, x1, y1, ep, graine, braise=True):
    """Bûche : écorce sombre, arête éclairée, bout coupé à cernes ; dessous rougeoyant."""
    r = random.Random(graine)
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
    for k in range(n + 1):
        u = k / n
        x = x0 + (x1 - x0) * u
        y = y0 + (y1 - y0) * u
        for e in range(-ep, ep + 1):
            ton = "roux_1" if e > ep * 0.4 else ("roux_3" if e < -ep * 0.4 else "roux_2")
            if r.random() < 0.12:
                ton = "brun_2"
            t.px(x, y + e, ton)
        if braise and r.random() < 0.18:
            t.px(x, y + ep, "feu_3")
        if braise and r.random() < 0.08:
            t.px(x, y + ep, "feu_1")
    # bout coupé, cernes clairs
    t.ellipse(x0, y0, ep * 0.6 + 0.5, ep + 0.3, "terre_2")
    t.px(x0, y0, "terre_3")


def cendres(t, cx, cy, rx, ry, graine):
    r = random.Random(graine)

    def tache(x, y):
        d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
        if d < 0.35:
            return r.choice(("gris_1", "brun_1", "gris_1", "gris_2"))
        return r.choice(("gris_2", "gris_3", "gris_2", "gris_4" if d > 0.7 else "gris_2"))
    t.ellipse(cx, cy, rx, ry, None, tache)
    for _ in range(int(rx * ry * 0.18)):
        a = r.random() * math.tau
        d = r.random() ** 1.5 * 0.55
        t.px(cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, r.choice(("feu_3", "feu_5", "feu_3", "feu_1")))


def foyer_voyage():
    """Foyer de voyage (feu_camp, cadre 32 x 32 unités) : quelques galets, cendres, trois bûches."""
    W, H = 64, 64
    fond, devant = Toile(W, H), Toile(W, H)
    cx, cy = 32, 54
    cendres(fond, cx, cy, 15, 6, 11)
    anneau = 9
    for k in range(anneau):
        a = math.pi + math.tau * k / anneau + 0.2
        px, py = cx + math.cos(a) * 19, cy + math.sin(a) * 7
        pierre(devant if math.sin(a) > 0.1 else fond, px, py, 3.0, 2.2, 100 + k)
    # trois bûches croisées : le bout coupé dépasse devant les flammes
    for k, (x0, y0, x1, y1) in enumerate(((17, 56, 35, 49), (47, 57, 29, 49), (31, 59, 34, 50))):
        buche(fond, x0, y0, x1, y1, 2, 3 + k)
        buche(devant, x0, y0, x0 + (x1 - x0) * 0.3, y0 + (y1 - y0) * 0.3, 2, 3 + k)
    fond.contour()
    devant.contour()
    sauver(fond.img, "sprites/feu/foyer_voyage.png")
    sauver(devant.img, "sprites/feu/foyer_voyage_devant.png")


def foyer_eteint():
    """Foyer de voyage éteint : le dessin PixelLab du foyer (feu_camp_pl_1), bûches tombées en charbon
    sur un lit de cendres froides. Les pierres ne bougent pas : c'est le même foyer, sans feu."""
    img = Image.open(os.path.join(RACINE, "assets/sprites/feu/feu_camp_pl_1.png")).convert("RGBA")
    src = img.load()
    charbon = [(27, 26, 36, 255), (38, 45, 50, 255), (65, 63, 64, 255), (83, 80, 78, 255)]
    cendre = [(107, 104, 102, 255), (122, 118, 112, 255), (146, 138, 128, 255), (157, 150, 141, 255)]
    # le tipi effondré découvre les pierres du fond : deux de leurs voisines, retournées
    pierre_g = img.crop((20, 35, 27, 43))
    pierre_d = pierre_g.transpose(Image.FLIP_LEFT_RIGHT)
    for y in range(28, 43):
        for x in range(26, 39):
            src[x, y] = charbon[1] if y > 39 else (0, 0, 0, 0)
    img.paste(pierre_d, (26, 34), pierre_d)
    img.paste(pierre_g, (32, 34), pierre_g)
    img.paste((0, 0, 0, 0), (24, 30, 41, 37))
    src = img.load()
    cx, cy = 32, 49
    for y in range(41, img.height):
        for x in range(img.width):
            p = src[x, y]
            dans = ((x - cx) / 11.5) ** 2 + ((y - cy) / 7.0) ** 2
            if dans >= 1.0 or (p[3] and p[0] > 140):
                continue
            tas = ((x - cx - 1) / 7.5) ** 2 + ((y - cy) / 3.6) ** 2      # cendres au milieu
            if p[3] and p[0] - p[2] > 12:
                src[x, y] = charbon[min(2, (p[0] + p[1]) // 70)]         # bûche : du charbon
            elif tas < 1.0:
                src[x, y] = cendre[(1 if y < cy else 0) + (1 if tas < 0.4 else 0) + (x * 7 + y * 5) % 11 // 10]
            elif not p[3]:
                src[x, y] = charbon[2]
    sauver(img, "sprites/feu/feu_camp_pl_eteint.png")


def pierres_de_devant(nom, cx, cy, rx, ry, bas):
    """Ce qui passe devant les flammes d'un foyer PixelLab : ses pierres du premier rang, hors de l'ovale
    du lit, et le pied des bûches sous la ligne « bas ». La cendre reste derrière : elle coupait les
    flammes d'une ligne droite."""
    img = Image.open(os.path.join(ASSETS, "sprites/feu/%s_pl_1.png" % nom)).convert("RGBA")
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for y in range(img.height):
        for x in range(img.width):
            c = img.getpixel((x, y))
            dehors = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 >= 1
            bois = c[0] - c[2] > 22 and c[0] > 60
            if c[3] and ((dehors and y >= cy) or (not dehors and bois and y >= bas)):
                out.putpixel((x, y), c)
    img = out
    _nettoyer(img)
    sauver(img, "sprites/feu/%s_pl_devant.png" % nom)


def foyer_tribu():
    """Feu de la tribu (cadre 48 x 32 unités) : large cercle de grosses pierres sur deux rangs, lit de
    braises, bûches dressées en tipi. Bien plus grand que le feu de voyage : il fixe le camp."""
    W, H = 96, 64
    fond, devant = Toile(W, H), Toile(W, H)
    cx, cy = 48, 50
    cendres(fond, cx, cy, 30, 9, 21)
    anneau = 14
    for k in range(anneau):
        a = math.pi + math.tau * k / anneau + 0.1
        px, py = cx + math.cos(a) * 33, cy + math.sin(a) * 10.5
        r = random.Random(k)
        rx, ry = 5.2 + r.random() * 1.4, 3.6 + r.random() * 0.8
        pierre(devant if math.sin(a) > 0.05 else fond, px, py, rx, ry, 300 + k)
    # tipi de bûches : pieds écartés, sommets réunis au centre (une partie passe devant les flammes)
    for k, (x0, y0) in enumerate(((26, 54), (70, 54), (35, 58), (61, 58), (48, 60), (38, 50), (58, 50))):
        x1, y1 = 48 + (x0 - 48) * 0.2, 36
        buche(fond, x0, y0, x1, y1, 2, 40 + k)
        if y0 >= 54:       # le pied des bûches de devant passe devant les flammes
            buche(devant, x0, y0, x0 + (x1 - x0) * 0.28, y0 + (y1 - y0) * 0.28, 2, 40 + k)
    fond.contour()
    devant.contour()
    sauver(fond.img, "sprites/feu/foyer_tribu.png")
    sauver(devant.img, "sprites/feu/foyer_tribu_devant.png")


def foyer_hutte():
    """Petit foyer de la hutte (cadre 16 x 16) : un cercle de cailloux et deux tisons."""
    W, H = 32, 32
    fond, devant = Toile(W, H), Toile(W, H)
    cendres(fond, 16, 26, 9, 3.5, 51)
    for k in range(6):
        a = math.pi + math.tau * k / 6 + 0.3
        pierre(devant if math.sin(a) > 0.1 else fond, 16 + math.cos(a) * 10, 26 + math.sin(a) * 3.8, 2.4, 1.8, 500 + k)
    buche(fond, 9, 26, 19, 23, 0, 52)
    buche(fond, 23, 27, 14, 23, 0, 53)
    fond.contour()
    devant.contour()
    sauver(fond.img, "sprites/feu/foyer_hutte.png")
    sauver(devant.img, "sprites/feu/foyer_hutte_devant.png")


def souche_calcinee():
    """Ce que laisse un arbre brûlé par la foudre : souche noircie, fendue, au milieu des cendres."""
    W, H = 48, 32
    t = Toile(W, H)
    r = random.Random(77)
    cendres_froides = lambda x, y: r.choice(("gris_2", "gris_3", "gris_3", "gris_4", "gris_2"))
    t.ellipse(24, 26, 21, 5, None, cendres_froides)
    # tronc brisé : flancs noirs, éclats déchiquetés en haut, braises éteintes
    for y in range(8, 27):
        for x in range(17, 31):
            dx = (x - 24) / 7.0
            haut = 8 + 5 * abs(math.sin(x * 1.7)) + (3 if x in (20, 27) else 0)
            if y < haut or abs(dx) > 1:
                continue
            ton = "brun_1" if dx > 0.3 else ("gris_1" if dx < -0.4 else "nuit_2")
            if r.random() < 0.15:
                ton = "gris_2"
            t.px(x, y, ton)
    for (x, y) in ((22, 14), (26, 18), (23, 21), (25, 11)):
        t.px(x, y, "gris_3")
    # racines
    for (x0, x1, y) in ((10, 18, 25), (30, 39, 26), (14, 20, 27)):
        for x in range(x0, x1):
            t.px(x, y, "brun_1")
            t.px(x, y - 1, "gris_1")
    t.contour()
    sauver(t.img, "props/carte/souche_calcinee.png")


def icone_rechauffe():
    """Pictogramme « on se réchauffe » à côté des jauges (20 x 20 pixels d'art) : une petite flamme
    entre deux mains ouvertes tendues vers elle."""
    t = Toile(20, 20)
    fl = flammes(8, 12, [(4, 10, 3.2, 0.0, 0.4)], n=1, graine=9, etincelles=0, braises=0, rongee=0.2)[0]
    t.img.alpha_composite(fl, (6, 5))
    for (x, y) in ((2, 13), (3, 12), (3, 13), (4, 13), (4, 14), (5, 14), (3, 11), (2, 12), (1, 13)):
        t.px(x, y, "peau_4")
        t.px(19 - x, y, "peau_4")
    for (x, y) in ((2, 14), (3, 14), (5, 15)):
        t.px(x, y, "peau_3")
        t.px(19 - x, y, "peau_3")
    for (x, y) in ((4, 15), (6, 15), (7, 16), (8, 16), (9, 16), (10, 16), (11, 16), (12, 16), (13, 15), (15, 15)):
        t.px(x, y, "gris_3")
    t.contour()
    sauver(t.img, "ui/ressenti_rechauffe.png")


def jet(W=16, H=64, n=8, large=6.4):
    """Jet d'une tuyère de fusée : aussi large que la tuyère à sa sortie (pied du dessin), jamais plus, puis effilé ;
    cœur blanc, anneaux de pression qui filent, longueur qui frémit. Posé tête en bas (« tourne » : 180)."""
    images = []
    for k in range(n):
        im = Image.new("RGBA", (W, H))
        ph = 2 * math.pi * k / n
        long = H - 6 + 4 * math.sin(ph) + 2 * math.sin(3 * ph + 1)
        for y in range(H):
            v = y / long
            if v >= 1:
                break
            demi = large * (1 - v ** 1.7) * (1 - 0.10 * v * (1 + math.sin(y * 0.55 - 2 * ph)))
            anneau = 0.5 + 0.5 * math.cos(y * 0.52 - ph)
            for x in range(W):
                d = abs(x + 0.5 - W / 2 - v * v * 1.2 * math.sin(y * 0.3 - ph))
                if d > demi:
                    continue
                c = (1 - d / (demi + 0.01)) * (1.25 - v) + 0.22 * anneau * (1 - v)
                ton = "feu_4" if c > 0.78 else "feu_2" if c > 0.46 else "feu_1" if c > 0.2 else "feu_3"
                im.putpixel((x, H - 1 - y), P[ton])
        images.append(im)
    return images


def tous():
    icone_rechauffe()
    foyer_voyage()
    foyer_eteint()
    foyer_tribu()
    foyer_hutte()
    souche_calcinee()
    # foyer de voyage : flammes vives, puis basses quand le feu s'épuise
    feuille(flammes(32, 48, [(16, 34, 6.5, 0.0, 2.2), (12, 22, 3.5, 2.1, 1.6), (21, 26, 3.5, 4.0, 1.8)],
                    graine=1, etincelles=3, lit=(11, 5)), "sprites/feu/flammes_foyer.png")
    feuille(flammes(32, 28, [(16, 15, 5.5, 0.4, 1.2), (12, 9, 3.0, 2.5, 0.8), (20, 11, 3.0, 4.4, 1.0)],
                    graine=2, etincelles=1, rongee=0.45, lit=(11, 5)), "sprites/feu/flammes_foyer_faible.png")
    # feu de la tribu : brasier large et haut, plusieurs langues, beaucoup d'étincelles
    feuille(flammes(64, 80, [(32, 66, 11, 0.0, 3.0), (22, 46, 7, 1.7, 2.6), (42, 50, 7, 3.6, 2.8),
                             (15, 28, 4.5, 5.0, 1.8), (49, 31, 4.5, 0.8, 2.0), (30, 40, 5, 2.9, 2.2)],
                    graine=3, etincelles=6, rongee=0.6, lit=(24, 8)), "sprites/feu/flammes_brasier.png")
    # foyer de cuisine : flammes basses et larges qui lèchent les bûches
    feuille(flammes(40, 28, [(20, 18, 8, 0.0, 1.0), (11, 12, 4, 2.0, 0.8), (29, 13, 4, 4.1, 0.9), (16, 10, 3, 1.0, 0.7)],
                    graine=4, etincelles=2, rongee=0.5, lit=(16, 5)), "sprites/feu/flammes_cuisson.png")
    # bouche d'un four : petites flammes qui dansent dans l'ouverture
    feuille(flammes(16, 16, [(8, 11, 4.5, 0.0, 0.8), (5, 7, 2.2, 2.3, 0.6), (11, 8, 2.2, 4.2, 0.6)],
                    graine=5, etincelles=0, braises=3, rongee=0.4), "sprites/feu/flammes_bouche.png")
    # cheminée d'un four de fondeur ou d'un fourneau : flamme droite et vive qui jaillit du haut
    feuille(flammes(20, 36, [(10, 30, 5.0, 0.0, 1.4), (7, 16, 2.5, 2.2, 1.0), (13, 18, 2.5, 4.0, 1.1)],
                    graine=6, etincelles=3, braises=0, rongee=0.5, base=34), "sprites/feu/flammes_cheminee.png")
    # petit feu de la hutte
    feuille(flammes(16, 24, [(8, 16, 4, 0.0, 1.0), (5, 9, 2, 2.2, 0.7), (11, 10, 2, 4.0, 0.8)],
                    graine=8, etincelles=1, rongee=0.45, lit=(6, 2.5)), "sprites/feu/flammes_veilleuse.png")
    pierres_de_devant("feu_camp", 32, 48.5, 12, 7.5, 50)
    pierres_de_devant("feu_tribu", 49, 39, 27, 13, 42)
    # jet d'une tuyère de la fusée (cinématique)
    feuille(jet(), "sprites/feu/flammes_jet.png")
    # ces images ont seules le droit aux tons du feu (data/palettes/feu.json « assets »)
    chemin = os.path.join(RACINE, "data/palettes/feu.json")
    pal = json.load(open(chemin))
    pal["assets"] = sorted(set(pal.get("assets", [])) | set(SORTIES))
    json.dump(pal, open(chemin, "w"), ensure_ascii=False, indent=2)
    open(chemin, "a").write("\n")
    print("\n".join(SORTIES))


if __name__ == "__main__":
    tous()
