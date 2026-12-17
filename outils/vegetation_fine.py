"""Végétation détaillée, dessinée directement en résolution d'art (2 pixels fins par unité).

Méthode commune à tous les arbres :
1. une charpente ramifiée tirée du seed (tronc évasé au pied, branches qui se divisent et
   s'amincissent) ;
2. un feuillage arrière, plus sombre, posé derrière la charpente (profondeur) ;
3. le bois : tronc et branches modelés (côté gauche plus clair, côté droit plus sombre), écorce
   en stries qui suivent la branche, nœuds ;
4. un feuillage avant fait de multiples touffes, chacune centrée sur un bout de branche
   (jamais de feuillage dans le vide) et composée de petites boules de feuilles qui ont
   chacune leur clair, leur ombre et leur liseré sombre de séparation ; petites marques de
   feuilles, pointes de feuilles sur les bords ;
5. un contour sélectif : le ton le plus sombre de la rampe de la matière voisine (pas un trait
   noir uniforme).

Couleurs : uniquement la palette de l'âge (P), par rampes nommées. Aucun aléatoire hors graine.
Échelle (convention du 17/12) : 1 m = 16 unités, humain ≈ 26-28 unités ; grands arbres 3 à 6
fois la hauteur d'un humain.
"""
import math
import random

import numpy as np
from PIL import Image

from affinage import ECHELLE, RAMPES


# ------------------------------------------------------------------ toile indexée
class Toile:
    """Toile de pixels fins où chaque pixel est un nom de couleur de la palette (0 = vide)."""

    def __init__(self, P, w, h):
        self.P = P
        self.noms = [None] + list(P.keys())
        self.idx = {n: i for i, n in enumerate(self.noms) if n}
        self.a = np.zeros((h, w), dtype=np.int16)
        self.w, self.h = w, h

    def i(self, nom):
        return self.idx[nom]

    def boite(self, x0, y0, x1, y1):
        x0, y0 = max(0, int(math.floor(x0))), max(0, int(math.floor(y0)))
        x1, y1 = min(self.w, int(math.ceil(x1)) + 1), min(self.h, int(math.ceil(y1)) + 1)
        if x1 <= x0 or y1 <= y0:
            return None
        Y, X = np.mgrid[y0:y1, x0:x1]
        return x0, y0, X.astype(np.float64), Y.astype(np.float64)

    def poser(self, x0, y0, masque, valeurs):
        h, w = masque.shape
        zone = self.a[y0:y0 + h, x0:x0 + w]
        zone[masque] = valeurs[masque] if isinstance(valeurs, np.ndarray) else valeurs

    def px(self, x, y, nom):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = self.idx[nom]

    def plein(self, x, y):
        x, y = int(round(x)), int(round(y))
        return 0 <= x < self.w and 0 <= y < self.h and self.a[y, x] != 0

    def nom_en(self, x, y):
        return self.noms[self.a[int(y), int(x)]]

    def contour(self):
        """Contour sélectif : chaque pixel vide qui touche la silhouette prend le ton le plus
        sombre de la rampe de son voisin (vert très sombre pour les feuilles, brun pour le bois)."""
        sombre = np.zeros(len(self.noms), dtype=np.int16)
        for k, n in enumerate(self.noms):
            if not n:
                continue
            r = next((r for r in RAMPES if n in r), None)
            d = r[0] if r else "nuit_1"
            if d in ("ciel_1", "sable_1", "pierre_1", "eau_1", "fruit_1"):
                d = "nuit_2" if d != "fruit_1" else "fruit_1"
            if d == "vegetation_0" or d == "terre_1":
                d = d
            sombre[k] = self.idx.get(d, self.idx["nuit_1"])
        a = self.a
        p = np.pad(a, 1)
        vide = a == 0
        out = a.copy()
        for v in (p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]):
            m = vide & (out == 0) & (v != 0)
            out[m] = sombre[v[m]]
        self.a = out

    def image(self):
        lut = np.zeros((len(self.noms), 4), dtype=np.uint8)
        for k, n in enumerate(self.noms):
            if n:
                lut[k] = self.P[n]
        img = Image.fromarray(lut[self.a], "RGBA")
        img.info["fine"] = True
        return img


def hachage(X, Y, graine):
    """Bruit déterministe 0..1 par pixel (pas d'aléatoire hors graine)."""
    x = X.astype(np.int64) & 0xFFFF
    y = Y.astype(np.int64) & 0xFFFF
    v = (x * 73856093) ^ (y * 19349663) ^ ((graine * 83492791) & 0xFFFFFFF)
    v = (v ^ (v >> 13)) * 0x5BD1E995
    v = v ^ (v >> 15)
    return (v & 0xFFFF) / 65535.0


def ton(nom, d):
    for r in RAMPES:
        if nom in r:
            return r[max(0, min(len(r) - 1, r.index(nom) + d))]
    return nom


# ------------------------------------------------------------------ bois
def segment_bois(t, x0, y0, x1, y1, r0, r1, rampe, graine, ecorce="stries"):
    """Branche ou tronc : capsule effilée, modelée et texturée. rampe = (ombre, base, clair, reflet)."""
    m = max(r0, r1) + 1
    b = t.boite(min(x0, x1) - m, min(y0, y1) - m, max(x0, x1) + m, max(y0, y1) + m)
    if b is None:
        return
    bx, by, X, Y = b
    dx, dy = x1 - x0, y1 - y0
    l2 = max(1e-6, dx * dx + dy * dy)
    lg = math.sqrt(l2)
    tt = np.clip(((X - x0) * dx + (Y - y0) * dy) / l2, 0, 1)
    cx, cy = x0 + tt * dx, y0 + tt * dy
    r = r0 + (r1 - r0) * tt
    nx, ny = (X - cx), (Y - cy)
    d = np.sqrt(nx * nx + ny * ny)
    dedans = d <= r + 0.35
    # modelé : lumière venant du haut à gauche
    rr = np.maximum(r, 0.5)
    s = -(0.8 * nx + 0.6 * ny) / rr
    ombre, base, clair, reflet = rampe
    # position transversale signée (gauche -1, droite +1 par rapport à l'axe)
    ux, uy = -dy / lg, dx / lg
    if uy > 0 or (uy == 0 and ux > 0):
        ux, uy = -ux, -uy
    u = (nx * ux + ny * uy)  # en pixels
    le_long = tt * lg
    n = hachage(np.floor(le_long / 4), np.floor(u / 2), graine)
    val = np.full(X.shape, t.i(base), dtype=np.int16)
    val[s > 0.35] = t.i(clair)
    val[s > 0.8] = t.i(reflet)
    val[s < -0.45] = t.i(ombre)
    if ecorce == "stries":
        # stries d'écorce ondulées le long de la branche, interrompues
        onde = u + 1.2 * np.sin(le_long * 0.23 + graine % 7)
        strie = (np.mod(onde, 3.2) < 0.9) & (n > 0.3) & (r > 2.2)
        val[strie & (s <= 0.8)] = t.i(ombre)
        val[strie & (s > 0.8)] = t.i(clair)
    elif ecorce == "bouleau":
        # écorce blanche à marques sombres horizontales (lenticelles)
        bande = hachage(np.floor(le_long / 2.5), np.floor(u / 3), graine)
        marque = (bande > 0.82) & (r > 1.5)
        val[marque] = t.i("nuit_2")
        val[marque & (s > 0.6)] = t.i("pierre_1")
    elif ecorce == "cotes":
        # côtes verticales des cactus
        cote = np.mod(u + 20, 3.0) < 0.9
        val[cote & (s < 0.6)] = t.i(ombre)
        val[cote & (s >= 0.6)] = t.i(base)
    elif ecorce == "anneaux":
        anneau = np.mod(le_long, 5) < 1.1
        val[anneau] = t.i(ombre)
    t.poser(bx, by, dedans, val)


def noeud(t, x, y, r, rampe):
    b = t.boite(x - r - 1, y - r - 1, x + r + 1, y + r + 1)
    if b is None:
        return
    bx, by, X, Y = b
    d = np.sqrt((X - x) ** 2 + ((Y - y) * 1.4) ** 2)
    t.poser(bx, by, (d <= r) & (d > r - 1.2), t.i(rampe[0]))
    t.poser(bx, by, d < r - 1.2, t.i(rampe[1]))


# ------------------------------------------------------------------ charpente
def charpente(rng, x, y, hauteur, ep, prof_max, ecart, ratio, montee, n_div=(2, 3), courbe=0.18, tronc_segments=4,
              branches_tronc=0, depart=0.6):
    """Renvoie (segments, bouts) : segments = (x0, y0, x1, y1, r0, r1, prof)."""
    segs, bouts = [], []
    # tronc en plusieurs morceaux légèrement courbés
    a = rng.uniform(-0.06, 0.06)
    lg = hauteur / tronc_segments
    r = ep
    pts = [(x, y)]
    for k in range(tronc_segments):
        a += rng.uniform(-courbe, courbe) * 0.5
        a *= 0.7
        x1, y1 = x + math.sin(a) * lg, y - math.cos(a) * lg
        r1 = ep * (1 - 0.35 * (k + 1) / tronc_segments)
        segs.append((x, y, x1, y1, r, r1, 0))
        pts.append((x1, y1))
        x, y, r = x1, y1, r1
    # branches latérales le long du haut du tronc
    for k in range(branches_tronc):
        f = depart + (1 - depart) * (k + 0.5) / branches_tronc
        i = min(len(pts) - 2, int(f * tronc_segments))
        (ax, ay), (bx2, by2) = pts[i], pts[i + 1]
        fx = f * tronc_segments - i
        px0, py0 = ax + (bx2 - ax) * fx, ay + (by2 - ay) * fx
        cote = 1 if k % 2 == 0 else -1
        ang = cote * rng.uniform(0.7, 1.15) * ecart
        _ramure(rng, segs, bouts, px0, py0, ang, hauteur * ratio * 0.75, ep * 0.45, 1, prof_max, ecart, ratio, montee, n_div, courbe)
    # couronne au sommet du tronc
    n = rng.randint(*n_div)
    for k in range(n):
        ang = a + ecart * ((k - (n - 1) / 2) / max(1, (n - 1) / 2)) * 0.8 + rng.uniform(-0.15, 0.15)
        _ramure(rng, segs, bouts, x, y, ang, hauteur * ratio, r * 0.75, 1, prof_max, ecart, ratio, montee, n_div, courbe)
    return segs, bouts


def _ramure(rng, segs, bouts, x, y, ang, lg, ep, prof, prof_max, ecart, ratio, montee, n_div, courbe):
    ang = ang * montee
    lg = lg * rng.uniform(0.85, 1.12)
    # branche en deux morceaux légèrement coudés
    a1 = ang + rng.uniform(-courbe, courbe)
    xm, ym = x + math.sin(a1) * lg * 0.5, y - math.cos(a1) * lg * 0.5
    a2 = ang * 0.8 + rng.uniform(-courbe, courbe)
    x1, y1 = xm + math.sin(a2) * lg * 0.5, ym - math.cos(a2) * lg * 0.5
    em = ep * 0.85
    e1 = ep * 0.7
    segs.append((x, y, xm, ym, ep, em, prof))
    segs.append((xm, ym, x1, y1, em, e1, prof))
    if prof >= prof_max:
        bouts.append((x1, y1, prof))
        if prof >= 2:
            bouts.append((xm, ym, prof))
        return
    n = rng.randint(*n_div)
    for k in range(n):
        da = ecart * 0.7 * ((k - (n - 1) / 2) / max(1, (n - 1) / 2)) + rng.uniform(-0.2, 0.2)
        _ramure(rng, segs, bouts, x1, y1, a2 + da, lg * ratio, e1 * 0.85, prof + 1, prof_max, ecart, ratio, montee, n_div, courbe)
    if prof >= 2:
        bouts.append((xm, ym, prof))


def ajuster(segs, bouts, w, sol, R):
    """Met la charpente à l'échelle du cadre : le houppier (bouts + rayon des touffes) le remplit
    sans en sortir. Seules les positions changent, pas les épaisseurs."""
    cx = w / 2
    dx = max(abs(x - cx) for (x, y, p) in bouts) + R * 1.05
    haut = sol - min(y for (x, y, p) in bouts) + R * 0.95
    sx = max(0.5, min(1.6, (w / 2 - 2) / dx))
    sy = max(0.5, min(1.6, (sol - 2) / haut))
    f = lambda x, y: (cx + (x - cx) * sx, sol + (y - sol) * sy)
    segs2 = [f(a, b) + f(c, d) + (r0, r1, p) for (a, b, c, d, r0, r1, p) in segs]
    return segs2, [f(x, y) + (p,) for (x, y, p) in bouts]


def dessiner_charpente(t, segs, rampe, graine, ecorce="stries", evasement=0.0, sol=None):
    # les branches fines d'abord, le tronc en dernier : jonctions propres
    for (x0, y0, x1, y1, r0, r1, prof) in sorted(segs, key=lambda s: -s[6]):
        segment_bois(t, x0, y0, x1, y1, max(0.6, r0), max(0.5, r1), rampe, graine + prof, ecorce)
    if evasement > 0 and segs:
        x0, y0, _, _, r0, _, _ = segs[0]
        r0 = min(r0, 9)
        # pied évasé et racines qui plongent dans le sol
        for k, (dx, lg) in enumerate(((-1, 1.0), (1, 0.85), (-0.3, 0.4), (0.35, 0.5))):
            segment_bois(t, x0 + dx * r0 * 0.3, y0 - r0 * 1.6, x0 + dx * r0 * (1.0 + 0.8 * evasement * lg), y0 - 0.5,
                         r0 * 0.7, 1.5, rampe, graine + 11 + k, ecorce)


# ------------------------------------------------------------------ feuillage
def touffe(t, rng, cx, cy, R, rampe, graine, aplat=0.85, n_boules=None, marques="feuilles", eclat=True, densite=1.0):
    """Masse de feuilles faite de petites boules ; chaque boule a son clair, son ombre et un
    liseré sombre à sa base qui la sépare des voisines. rampe = (liseré, ombre, base, clair, éclat)."""
    if n_boules is None:
        n_boules = int(4 + R / 2.5 * densite)
    boules = [(cx, cy, R * 0.55)]
    for _ in range(n_boules - 1):
        a = rng.uniform(0, math.tau)
        dd = R * math.sqrt(rng.uniform(0.15, 1.0)) * 0.62
        boules.append((cx + math.cos(a) * dd, cy + math.sin(a) * dd * aplat, R * rng.uniform(0.28, 0.46)))
    boules.sort(key=lambda b: b[1])  # le haut d'abord : les boules du bas passent devant
    liser, ombre, base, clair, ecl = rampe
    for k, (bx, by, rb) in enumerate(boules):
        ph1, ph2 = rng.uniform(0, 6.3), rng.uniform(0, 6.3)
        b = t.boite(bx - rb * 1.3, by - rb * 1.3, bx + rb * 1.3, by + rb * 1.3)
        if b is None:
            continue
        x0, y0, X, Y = b
        nx, ny = (X - bx) / rb, (Y - by) / (rb * aplat)
        d = np.sqrt(nx * nx + ny * ny)
        th = np.arctan2(ny, nx)
        h = hachage(X, Y, graine + k * 7)
        bord = 1 + 0.13 * np.sin(5 * th + ph1) + 0.08 * np.sin(9 * th + ph2) + (h < 0.22) * 0.12
        dedans = d < bord
        # ombrage propre à la boule + ombrage de la touffe entière
        s = -(0.55 * nx + 0.85 * ny) * 0.62 - ((X - cx) * 0.4 + (Y - cy) * 0.8) / R * 0.4 + (h - 0.5) * 0.1
        val = np.full(X.shape, t.i(base), dtype=np.int16)
        val[s > 0.18] = t.i(clair)
        if eclat:
            val[(s > 0.55) & (h > 0.35)] = t.i(ecl)
        val[s < -0.3] = t.i(ombre)
        # liseré sombre au bas de la boule : sépare les touffes
        val[(d > bord * 0.8) & (ny > -0.1)] = t.i(liser)
        val[(d > bord * 0.86) & (ny > 0.35)] = t.i(liser)
        if marques == "feuilles":
            # petites marques de feuilles : un ton plus sombre, en paires obliques
            # une marque = un pixel et son voisin en bas à droite (petite feuille en biais)
            hm = hachage(np.floor(X / 2), np.floor(Y / 2), graine + 31 * k)
            m = (hm > 0.86) & (np.mod(X, 2) == np.mod(Y, 2)) & (d < bord * 0.72) & (s > -0.25)
            val[m] = np.where(val[m] == t.i(ecl), t.i(clair), np.where(val[m] == t.i(clair), t.i(base), t.i(ombre)))
        elif marques == "aiguilles":
            hv = hachage(np.floor(X), np.floor(Y / 3), graine + k)
            m = (hv > 0.82) & (d < bord * 0.8)
            val[m] = t.i(ombre)
        t.poser(x0, y0, dedans, val)


def fruits_sur(t, rng, zones, n, couleurs, graine, taille=4):
    """Fruits posés seulement sur le feuillage (zones = touffes avant)."""
    pos = []
    feuilles = {t.i(n_) for n_ in ("vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4") if n_ in t.idx}
    essais = 0
    while len(pos) < n and essais < 2000:
        essais += 1
        cx, cy, R = zones[rng.randrange(len(zones))]
        a = rng.uniform(0, math.tau)
        d = R * 0.75 * math.sqrt(rng.random())
        x, y = int(cx + math.cos(a) * d), int(cy + math.sin(a) * d * 0.85)
        if not all(0 <= x + i < t.w and 0 <= y + j < t.h and t.a[y + j, x + i] in feuilles
                   for i in range(-1, taille + 1) for j in range(-1, taille + 1)):
            continue
        if any(abs(x - a_) < taille + 2 and abs(y - b_) < taille + 2 for a_, b_ in pos):
            continue
        pos.append((x, y))
    c1 = couleurs[0]
    c2 = couleurs[1] if len(couleurs) > 1 else couleurs[0]
    for (x, y) in pos:
        for j in range(taille):
            for i in range(taille):
                coin = (i in (0, taille - 1)) and (j in (0, taille - 1))
                if taille >= 3 and coin:
                    continue
                t.px(x + i, y + j, c1)
        t.px(x + (1 if taille >= 3 else 0), y, c2)  # reflet
        if taille >= 4:
            t.px(x + 1, y + 1, c2)
            t.px(x, y + 1, c2)
        if taille >= 3:
            t.px(x + 1, y + taille, "vegetation_0")  # ombre portée sur les feuilles
            t.px(x + 1, y - 1, "terre_1")  # pédoncule
    return pos


# ------------------------------------------------------------------ arbres feuillus
FEUILLES = ("vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4")
ECORCE = ("terre_1", "terre_2", "terre_3", "terre_4")


def feuillu(P, W, H, graine, hauteur_tronc=0.38, ep=7.0, prof=3, ecart=0.75, ratio=0.62, montee=1.0, n_div=(2, 3),
            rayon=15, feuilles=FEUILLES, ecorce=ECORCE, texture="stries", branches_tronc=0, pleureur=False,
            fruits=None, n_fruits=0, sans_fruits=False, vent=0, aplat=0.85, couronne=1.0, densite=1.0):
    """Arbre feuillu en pixels fins. W, H : cadre en unités du monde (image 2x)."""
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 2
    segs, bouts = charpente(rng, w / 2, sol, h * hauteur_tronc, ep, prof, ecart, ratio, montee, n_div,
                            branches_tronc=branches_tronc)
    segs, bouts = ajuster(segs, bouts, w, sol, rayon * couronne)
    # touffes intermédiaires le long des branches maîtresses : houppier plein, sans trous
    for (x0, y0, x1, y1, r0, r1, p) in segs:
        if p == 1 and x0 != x1:
            bouts.append(((x0 + x1) / 2, (y0 + y1) / 2, 1))
    sombre = (feuilles[0], feuilles[0], feuilles[1], feuilles[2], feuilles[2])
    avant = (feuilles[0], feuilles[1], feuilles[2], feuilles[3], feuilles[4])
    rf = random.Random(graine + 3)
    # 1. feuillage arrière : grandes touffes sombres, légèrement remontées
    for (x, y, p) in bouts:
        R = rayon * couronne * rf.uniform(1.0, 1.25)
        touffe(t, rf, x + vent * 0.5 + rf.uniform(-3, 3), y - R * 0.25, R, sombre, graine + 101, aplat, eclat=False,
               densite=densite)
    # 2. bois
    dessiner_charpente(t, segs, ecorce, graine, texture, evasement=1.0)
    # 3. feuillage avant : une touffe par bout de branche, les plus hautes d'abord
    zones = []
    for (x, y, p) in sorted(bouts, key=lambda b: b[1]):
        R = rayon * couronne * rf.uniform(0.75, 1.0) * (0.85 if p >= 3 else 1.0)
        dv = vent if y < h * 0.55 else 0
        touffe(t, rf, x + dv, y, R, avant, graine + 202, aplat, densite=densite)
        zones.append((x + dv, y, R))
    if pleureur:
        rideau(t, random.Random(graine + 9), zones, h, avant, graine, vent, pleureur if pleureur is not True else 1.0)
    if fruits and not sans_fruits:
        fruits_sur(t, random.Random(graine + 5), zones, n_fruits, fruits, graine)
    t.contour()
    return t.image()


def rideau(t, rng, zones, h, rampe, graine, vent, longueur=1.0):
    """Rameaux retombants du saule : mèches de fils feuillés accrochées sous chaque touffe.
    Chaque mèche est modelée (bord gauche clair, bord droit sombre) et s'assombrit vers le bas."""
    liser, ombre, base, clair, ecl = rampe
    meches = []
    for (cx, cy, R) in zones:
        for k in range(max(2, int(R / 4))):
            x = cx + rng.uniform(-R * 0.95, R * 0.9)
            y0 = cy + rng.uniform(-R * 0.1, R * 0.5)
            lg = min(rng.uniform(R * 1.8, R * 3.6) * longueur, h * 0.9 - y0)
            meches.append((y0, x, lg, rng.randint(4, 7), rng.uniform(-0.06, 0.06)))
    for (y0, x, lg, larg, pente) in sorted(meches):
        for c in range(larg):
            fil_lg = lg * (1 - 0.35 * abs(c - larg / 2) / larg) * rng.uniform(0.85, 1.0)
            for j in range(int(fil_lg)):
                f = j / max(1, lg)
                xx = x + c + pente * j + vent * f * 1.5 + math.sin(j * 0.18 + x) * 0.7
                rel = c / max(1, larg - 1)
                if rel < 0.3:
                    col = clair if f < 0.55 else base
                elif rel < 0.75:
                    col = base if f < 0.6 else ombre
                else:
                    col = ombre if f < 0.7 else liser
                if (j * 3 + c * 5 + int(x)) % 11 == 0 and f < 0.5:
                    col = ecl
                if (j + c * 2) % 5 == 0 and col != liser:
                    col = ton(col, -1)  # petite feuille à l'ombre
                t.px(xx, y0 + j, col)
            # pointe effilée
            t.px(x + c + pente * fil_lg + vent * 1.5, y0 + fil_lg, liser)


# ------------------------------------------------------------------ conifères
def conifere(P, W, H, graine, etages=9, feuilles=FEUILLES, ecorce=("terre_1", "terre_2", "terre_3", "terre_4"),
             base_larg=0.48, retombee=0.35, vent=0):
    """Sapin : tronc droit, étages de branches qui retombent, chacune chargée de rameaux
    d'aiguilles ; l'étage du dessus recouvre la base de celui du dessous."""
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    cx, sol = w / 2, h - 2
    haut = 6
    segment_bois(t, cx, sol, cx, haut + 10, 4.5, 1.5, ecorce, graine, "stries")
    dessiner_charpente(t, [(cx, sol, cx, sol - 12, 4.5, 4.0, 0)], ecorce, graine, "stries", evasement=0.8)
    rampe_av = (feuilles[0], feuilles[1], feuilles[2], feuilles[3], feuilles[4])
    rampe_ar = (feuilles[0], feuilles[0], feuilles[1], feuilles[2], feuilles[2])
    bas_feuillage = sol - h * 0.14
    rf = random.Random(graine + 1)
    # masse sombre de fond : pas de ciel entre les étages
    for k in range(etages + 2):
        f = (k + 1) / (etages + 2)
        y = haut + 8 + (bas_feuillage - haut - 8) * f
        touffe(t, rf, cx, y, (w * base_larg) * (0.15 + 0.4 * f), rampe_ar, graine + 40, aplat=0.55,
               marques="aiguilles", eclat=False)
    niveaux = []
    for k in range(etages):
        f = (k + 1) / etages
        y = haut + (bas_feuillage - haut) * (k / (etages - 1)) ** 0.92
        larg = (w * base_larg) * (0.18 + 0.82 * f) * rng.uniform(0.9, 1.05)
        niveaux.append((y, larg, f))
    # du bas vers le haut : l'étage supérieur passe devant
    for (y, larg, f) in reversed(niveaux):
        dv = vent if f < 0.55 else 0
        for cote in (-1, 1):
            n = max(3, int(larg / 5))
            x_b = cx + cote * larg
            y_b = y + larg * retombee
            # branche visible sous les aiguilles
            segment_bois(t, cx, y + 2, x_b * 0.92 + cx * 0.08, y_b, 2.0 * (0.5 + f), 0.8, ecorce, graine + 3, "aucune")
            for j in range(n, -1, -1):
                g = j / n
                xx = cx + cote * larg * g + dv * g
                yy = y + larg * retombee * (g ** 1.6) + 2
                R = 7 + 9 * (1 - g * 0.6) * (0.6 + 0.4 * f)
                touffe(t, rf, xx, yy - 2, R, rampe_av, graine + 60, aplat=0.48, marques="aiguilles", n_boules=5)
        # pointes d'aiguilles qui pendent sous l'étage
        for xx in range(int(cx - larg), int(cx + larg) + 1):
            g = abs(xx - cx) / max(1, larg)
            yy = int(y + larg * retombee * (g ** 1.6) + 2 + 5 * (1 - g * 0.6))
            for yb in range(yy, yy + 12):
                if t.plein(xx, yb) and not t.plein(xx, yb + 1) and rf.random() < 0.45:
                    for j in range(1, rf.randint(2, 4)):
                        t.px(xx, yb + j, feuilles[1] if j < 2 else feuilles[0])
                    break
    # flèche au sommet
    touffe(t, rf, cx + vent, haut + 6, 6, rampe_av, graine + 70, aplat=1.3, marques="aiguilles", n_boules=3)
    t.contour()
    return t.image()


# ------------------------------------------------------------------ feuilles animées
def feuille_anim(fab, W, H, recolte=False):
    """Assemble une feuille de sprite : 2 colonnes (repos, brise légère) ; avec recolte, une
    deuxième ligne sans fruits. fab(vent, sans_fruits) -> image fine."""
    w, h = W * ECHELLE, H * ECHELLE
    lignes = 2 if recolte else 1
    img = Image.new("RGBA", (w * 2, h * lignes), (0, 0, 0, 0))
    for li in range(lignes):
        for f in range(2):
            img.alpha_composite(fab(f * 2, li == 1), (f * w, li * h))
    img.info["fine"] = True
    return img


# ------------------------------------------------------------------ arbres nus (morts)
def arbre_nu(P, W, H, graine, hauteur_tronc=0.45, ep=5.0, prof=3, ecart=0.8, ratio=0.6, montee=1.0,
             ecorce=("nuit_2", "pierre_1", "pierre_2", "ciel_4"), vent=0):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 2
    segs, bouts = charpente(rng, w / 2, sol, h * hauteur_tronc, ep, prof, ecart, ratio, montee, (2, 2), courbe=0.3)
    segs, bouts = ajuster(segs, bouts, w, sol, 4)
    # brindilles au bout des branches
    for (x, y, p) in bouts:
        for k in range(2):
            a = rng.uniform(-1.2, 1.2)
            lg = rng.uniform(4, 9)
            segs.append((x, y, x + math.sin(a) * lg, y - math.cos(a) * lg, 0.7, 0.5, 9))
    dessiner_charpente(t, segs, ecorce, graine, "stries", evasement=1.0)
    # écorce arrachée par endroits : bois nu plus clair
    for (x0, y0, x1, y1, r0, r1, p) in segs:
        if p <= 1 and rng.random() < 0.7:
            f = rng.uniform(0.2, 0.7)
            noeud(t, x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, max(1.5, r0 * 0.5), (ecorce[0], ecorce[2]))
    t.contour()
    return t.image()


# ------------------------------------------------------------------ palmes et palmiers
def palme(t, x, y, ang, lg, retombee, rampe, larg=1.0, folioles=True, ep=1, eventail=False):
    """Palme : nervure courbe et folioles des deux côtés, face du dessus claire, dessous sombre.
    ang : direction de départ (0 = vers le haut, + vers la droite)."""
    liser, ombre, base, clair, ecl = rampe
    n = max(4, int(lg))
    pts = []
    for k in range(n + 1):
        s = k / n
        xx = x + math.sin(ang) * lg * s
        yy = y - math.cos(ang) * lg * s + retombee * (s * lg) ** 2 / max(1, lg)
        pts.append((xx, yy, s))
    for i, (xx, yy, s) in enumerate(pts):
        if not folioles or i == 0:
            continue
        px0, py0, _ = pts[i - 1]
        dx, dy = xx - px0, yy - py0
        d = math.hypot(dx, dy) or 1
        nx, ny = -dy / d, dx / d
        fl = larg * (6 if not eventail else 3) * math.sin(math.pi * min(1, s * 1.1 + 0.05)) + 1
        if i % 2 == 0:
            for cote in (-1, 1):
                for j in range(1, int(fl) + 1):
                    # foliole inclinée vers la pointe et retombante
                    fx = xx + cote * nx * j + dx / d * j * 0.45
                    fy = yy + cote * ny * j + dy / d * j * 0.45 + j * 0.35
                    dessus = (cote * ny) < 0
                    c = (clair if j < fl * 0.6 else base) if dessus else (ombre if j < fl * 0.6 else liser)
                    if j == 1 and dessus and i % 6 == 0:
                        c = ecl
                    t.px(fx, fy, c)
    for i, (xx, yy, s) in enumerate(pts):
        t.px(xx, yy, base if s < 0.7 else clair)
        if ep > 1 and s < 0.5:
            t.px(xx, yy + 1, ombre)


def palmier(P, W, H, graine, feuilles=FEUILLES, ecorce=("terre_1", "terre_2", "terre_3", "terre_4"), fruits=None,
            sans_fruits=False, vent=0, n_palmes=11, courbure=1.0, haut_couronne=0.2):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 2
    ty = h * haut_couronne
    A = rng.uniform(4, 9) * courbure * rng.choice([-1, 1])
    pts = []
    n = 14
    for k in range(n + 1):
        s = k / n
        pts.append((w / 2 + A * math.sin(s * 1.9), sol - (sol - ty) * s))
    for k in range(n):
        (x0, y0), (x1, y1) = pts[k], pts[k + 1]
        segment_bois(t, x0, y0, x1, y1, 5.0 - 1.5 * k / n, 5.0 - 1.5 * (k + 1) / n, ecorce, graine, "anneaux")
    dessiner_charpente(t, [(pts[0][0], sol, pts[1][0], pts[1][1], 5.5, 5.0, 0)], ecorce, graine, "anneaux", evasement=0.6)
    cx, cy = pts[-1]
    lg = min(w * 0.48, (h - ty) * 0.6)
    ar = (feuilles[0], feuilles[0], feuilles[1], feuilles[2], feuilles[2])
    av = tuple(feuilles[:5])
    # bases de palmes sèches sous la couronne
    for k in range(5):
        a = -1.4 + 2.8 * k / 4
        palme(t, cx, cy + 3, a * 1.2, 7, 0.6, (ecorce[0], ecorce[1], ecorce[2], ecorce[3], ecorce[3]), folioles=False, ep=2)
    angles = [(-2.4 + 4.8 * k / (n_palmes - 1)) for k in range(n_palmes)]
    rng.shuffle(angles)
    for k, a in enumerate(angles):
        arriere = k % 2 == 0
        vv = vent * 0.5
        palme(t, cx + vv, cy, a + rng.uniform(-0.1, 0.1), lg * rng.uniform(0.8, 1.0) * (0.9 if arriere else 1.0),
              0.22 + 0.3 * abs(a) / 2.4, ar if arriere else av, larg=1.0)
    noeud(t, cx, cy, 3, (ecorce[0], ecorce[2]))
    if fruits and not sans_fruits:
        rf = random.Random(graine + 4)
        for g in (-1, 1):
            gx, gy = cx + g * 5, cy + 6
            for k in range(14):
                fx, fy = gx + rf.uniform(-3.5, 3.5), gy + rf.uniform(0, 9)
                t.px(fx, fy, fruits[0])
                t.px(fx, fy - 1, fruits[1 % len(fruits)])
            t.px(gx, gy - 1, ecorce[2])
    t.contour()
    return t.image()


# ------------------------------------------------------------------ buissons
def buisson(P, W, H, graine, feuilles=FEUILLES, fruits=None, n_fruits=0, forme="rond", sans_fruits=False, vent=0,
            bois=("terre_1", "terre_2", "terre_3", "terre_4"), contour=True):
    """Buisson : tiges partant du sol, une touffe de feuilles au bout de chaque tige et le long d'elle."""
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 1
    R = max(4.0, min(w / 5.5, h / 2.6))
    aplat = 0.6 if forme == "bas" else 0.85
    n = 5 + rng.randint(0, 3)
    tiges = []
    for k in range(n):
        x0 = w / 2 + rng.uniform(-w / 8, w / 8)
        f = (k + 0.5) / n
        x1 = R * 0.9 + (w - 2 * R * 0.9) * f + rng.uniform(-R * 0.3, R * 0.3)
        y1 = max(R * aplat + 1, sol - (h - R * aplat) * (0.55 + 0.45 * math.sin(math.pi * f)) * rng.uniform(0.85, 1.0))
        tiges.append((x0, sol, x1, y1))
    ar = (feuilles[0], feuilles[0], feuilles[1], feuilles[2], feuilles[2])
    av = tuple(feuilles[:5])
    rf = random.Random(graine + 2)
    for (x0, y0, x1, y1) in tiges:
        touffe(t, rf, x1, y1 - R * 0.15, R * 1.1, ar, graine + 5, aplat, eclat=False)
    for (x0, y0, x1, y1) in tiges:
        segment_bois(t, x0, y0, x1, y1 + R * 0.3, 1.6, 0.7, bois, graine, "aucune")
    zones = []
    for (x0, y0, x1, y1) in sorted(tiges, key=lambda s: s[3]):
        dv = vent if y1 < h * 0.5 else 0
        rr = R * rf.uniform(0.8, 1.0) * (0.8 if forme == "epineux" else 1.0)
        touffe(t, rf, x1 + dv, y1, rr, av, graine + 7, aplat)
        zones.append((x1 + dv, y1, rr))
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        if my < sol - R * 0.6:
            touffe(t, rf, mx, my, rr * 0.8, av, graine + 9, aplat)
            zones.append((mx, my, rr * 0.8))
    if forme == "epineux":
        # épines : petites pointes claires qui dépassent du feuillage
        for _ in range(int(w * h / 60)):
            x, y = rf.randrange(1, w - 1), rf.randrange(1, h - 1)
            if t.plein(x, y) and not t.plein(x, y - 1) and not t.plein(x, y - 2):
                t.px(x, y - 1, bois[2])
    if fruits and not sans_fruits:
        fruits_sur(t, random.Random(graine + 5), zones, n_fruits, fruits, graine, taille=3 if h > 30 else 2)
    if contour:
        t.contour()
    return t.image()


# ------------------------------------------------------------------ herbes, fougères, fleurs
def brin(t, x, y, hauteur, courbe, rampe, larg=2, vent=0):
    """Brin d'herbe effilé : deux pixels à la base (clair à gauche, sombre à droite), un à la pointe."""
    ombre, base, clair = rampe[0], rampe[1], rampe[2]
    n = max(2, int(hauteur))
    for k in range(n):
        s = k / n
        xx = x + courbe * s * s * hauteur * 0.45 + vent * s * s
        yy = y - k
        c = base if s < 0.25 else (clair if s < 0.85 else (rampe[3] if len(rampe) > 3 else clair))
        if s < 0.12:
            c = ombre
        t.px(xx, yy, c)
        if larg > 1 and s < 0.45:
            t.px(xx + (1 if courbe >= 0 else -1), yy, ombre)


def herbes(P, W, H, graine, couleurs, n, hmin, hmax, raide=False, epi=None, vent=0):
    """Touffe d'herbes : brins du fond plus sombres, brins de devant plus clairs. hmin, hmax en unités."""
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    couleurs = list(couleurs)
    rampe = [ton(couleurs[0], -1)] + couleurs
    while len(rampe) < 4:
        rampe.append(ton(rampe[-1], 1))
    brins = []
    for k in range(n * 2):
        x = w / 2 + rng.gauss(0, w / 5)
        x = min(w - 3, max(2, x))
        hh = rng.uniform(hmin, hmax) * ECHELLE * (1 - 0.35 * abs(x - w / 2) / (w / 2))
        c = 0 if raide else rng.uniform(-1, 1) * (1.4 if x < w / 2 else 1.4) + (x - w / 2) / (w / 2) * 0.8
        brins.append((k % 3 != 0, x, hh, c))
    for (devant, x, hh, c) in sorted(brins, key=lambda b: b[0]):
        r = rampe if devant else [rampe[0], rampe[0], rampe[1], rampe[2]]
        brin(t, x, h - 1, min(hh, h - 3), c, r, 2 if hh > 10 else 1, vent if hh > h * 0.5 else 0)
        if epi and devant:
            tx = x + c * 0.45 * min(hh, h - 3) + vent
            ty = h - 1 - min(hh, h - 3)
            for j in range(5):
                t.px(tx, ty + j, epi if j % 2 == 0 else ton(epi, -1))
                if j % 2 == 1:
                    t.px(tx - 1, ty + j, epi)
                    t.px(tx + 1, ty + j, ton(epi, -1))
    return t.image()


def fougere(P, W, H, graine, feuilles=FEUILLES, vent=0, contour=True):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    n = 7
    for k in range(n):
        a = -1.25 + 2.5 * (k + 0.5) / n + rng.uniform(-0.12, 0.12)
        arriere = k % 2 == 1
        rampe = (feuilles[0], feuilles[0], feuilles[1], feuilles[2], feuilles[2]) if arriere else tuple(feuilles[:5])
        palme(t, w / 2 + rng.uniform(-3, 3), h - 1, a * 0.9, h * rng.uniform(1.0, 1.2) * (1 - 0.15 * abs(a)),
              0.18 + 0.25 * abs(a), rampe, larg=0.7)
    if contour:
        t.contour()
    return t.image()


def fleurs(P, W, H, graine, couleurs, n=7, vent=0, feuilles=FEUILLES, contour=True):
    """Fleurs : tiges feuillées et corolles de 5 pétales avec leur cœur."""
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    tiges = sorted([(rng.uniform(3, w - 4), rng.uniform(h * 0.35, h - 4), rng.choice(couleurs)) for _ in range(n)],
                   key=lambda f: -f[1])
    # feuilles au pied
    for k in range(n + 2):
        x = rng.uniform(2, w - 3)
        brin(t, x, h - 1, rng.uniform(3, 6), rng.uniform(-2, 2), (feuilles[1], feuilles[2], feuilles[3]), 2)
    for (x, hh, c) in tiges:
        cb = rng.uniform(-0.6, 0.6)
        for k in range(int(hh)):
            s = k / hh
            t.px(x + cb * s * s * 3 + vent * s * s, h - 1 - k, feuilles[2] if k % 5 else feuilles[1])
        tx, ty = x + cb * 3 + vent, h - 1 - hh
        cc = ton(c, -1)
        for (dx, dy, col) in ((0, -2, c), (-2, -1, c), (2, -1, c), (-1, 1, cc), (1, 1, cc), (-1, -1, c), (1, -1, c),
                              (-1, 0, c), (1, 0, cc), (0, 1, cc)):
            t.px(tx + dx, ty + dy, col)
        coeur = "sable_3" if c not in ("sable_3", "sable_2") else "terre_2"
        t.px(tx, ty, coeur)
        t.px(tx, ty - 1, c)
    if contour:
        t.contour()
    return t.image()


# ------------------------------------------------------------------ champignons
def champignons(P, W, H, graine, chapeau, pied="ciel_4", forme="rond", points=None, cueillis=False):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    n = rng.randint(2, 3)
    pieds = sorted([(rng.uniform(6, w - 7), rng.uniform(h * 0.45, h - 5)) for _ in range(n)], key=lambda p: p[1])
    rc = (ton(chapeau, -1), chapeau, ton(chapeau, 1), ton(chapeau, 2))
    rp = (ton(pied, -2), ton(pied, -1), pied, pied)
    for k, (x, hh) in enumerate(pieds):
        sol = h - 1
        if cueillis:
            segment_bois(t, x, sol, x, sol - 3, 2, 2, rp, graine, "aucune")
            t.px(x, sol - 3, rp[1])
            continue
        top = sol - hh
        lp = 1.6 if forme != "plat" else 1.2
        segment_bois(t, x, sol, x + rng.uniform(-1, 1), top + 2, lp + 0.5, lp, rp, graine, "aucune")
        b = t.boite(x - 10, top - 8, x + 10, top + 4)
        bx, by, X, Y = b
        if forme == "rond":
            rx, ry = 7.5, 5
            d = ((X - x) / rx) ** 2 + ((Y - top) / ry) ** 2
            m = (d <= 1) & (Y <= top + 1)
        elif forme == "plat":
            rx, ry = 8, 3
            d = ((X - x) / rx) ** 2 + ((Y - top) / ry) ** 2
            m = (d <= 1) & (Y <= top + 1)
        elif forme == "morille":
            rx, ry = 3.5, 7
            d = ((X - x) / rx) ** 2 + ((Y - top + 3) / ry) ** 2
            m = d <= 1
        else:  # entonnoir
            rx, ry = 5.5, 3
            larg = 2 + (top + 2 - Y) * 1.2
            m = (np.abs(X - x) <= larg) & (Y <= top + 2) & (Y >= top - 3)
            d = np.abs(X - x) / 6
        s = -((X - x) * 0.6 + (Y - top) * 0.9) / 6
        val = np.full(X.shape, t.i(rc[1]), dtype=np.int16)
        val[s > 0.35] = t.i(rc[2])
        val[s > 0.9] = t.i(rc[3])
        val[s < -0.3] = t.i(rc[0])
        if forme == "morille":
            alv = (np.mod(X + np.floor(Y / 3), 3) == 0) | (np.mod(Y, 3) == 0)
            val[alv] = t.i(rc[0])
        if forme == "plat":
            ecaille = hachage(X, Y, graine + k) > 0.8
            val[ecaille] = t.i(ton(chapeau, -1))
        t.poser(bx, by, m, val)
        if forme in ("rond", "plat"):
            # lames ou tubes sous le chapeau
            for xx in range(int(x - rx + 1), int(x + rx)):
                t.px(xx, top + 1, rp[0] if xx % 2 else rp[1])
        if points:
            for _ in range(5):
                a = rng.uniform(math.pi * 1.1, math.pi * 1.9)
                t.px(x + math.cos(a) * rx * 0.6, top + math.sin(a) * ry * 0.6, points)
    t.contour()
    return t.image()


# ------------------------------------------------------------------ plantes du désert
CACTUS = ("vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4")


def _epines(t, rng, n, couleur="ciel_4"):
    for _ in range(n):
        x, y = rng.randrange(1, t.w - 1), rng.randrange(1, t.h - 1)
        if t.plein(x, y) and not t.plein(x - 1, y) and rng.random() < 0.8:
            t.px(x - 1, y, couleur)
        elif t.plein(x, y) and not t.plein(x + 1, y) and rng.random() < 0.8:
            t.px(x + 1, y, couleur)


def plante_desert(P, W, H, graine, forme, vent=0, contour=True):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 1
    cx = w / 2
    if forme == "colonne":
        haut = h * 0.08
        segment_bois(t, cx, sol, cx, haut + 5, 5.5, 5.0, CACTUS, graine, "cotes")
        t.px(cx, haut + 1, "fruit_2")
        for cote, f in ((-1, 0.5), (1, 0.35)):
            yb = sol - (sol - haut) * (f + rng.uniform(-0.08, 0.08))
            xa = cx + cote * rng.uniform(10, 13)
            ya = yb - rng.uniform(14, 22)
            segment_bois(t, cx, yb, xa, yb + 1, 3.5, 3.5, CACTUS, graine + 1, "cotes")
            segment_bois(t, xa, yb + 2, xa, ya, 3.6, 3.3, CACTUS, graine + 2, "cotes")
        _epines(t, rng, 220)
    elif forme == "raquette":
        pads = [(cx, sol - 10, 9, 11)]
        for k in range(5):
            bx, by, rx, ry = pads[rng.randrange(len(pads))]
            nx = bx + rng.choice([-1, 1]) * rx * rng.uniform(0.6, 0.9)
            ny = by - ry * rng.uniform(1.2, 1.5)
            if 8 < nx < w - 8 and ny > 9:
                pads.append((nx, ny, 7, 9))
        for k, (x, y, rx, ry) in enumerate(pads):
            b = t.boite(x - rx - 1, y - ry - 1, x + rx + 1, y + ry + 1)
            bx, by, X, Y = b
            d = ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2
            s = -((X - x) * 0.7 + (Y - y) * 0.6) / rx
            val = np.full(X.shape, t.i("vegetation_2"), dtype=np.int16)
            val[s > 0.3] = t.i("vegetation_3")
            val[s > 0.8] = t.i("vegetation_4")
            val[(s < -0.35) | (d > 0.8)] = t.i("vegetation_1")
            aréole = (np.mod(X + Y * 2, 5) == 0) & (np.mod(Y, 3) == 0) & (d < 0.75)
            val[aréole] = t.i("sable_3")
            t.poser(bx, by, d <= 1, val)
            if k > 0 and rng.random() < 0.6:
                t.px(x, y - ry - 1, "fruit_1")
                t.px(x + 1, y - ry - 1, "fruit_1")
                t.px(x, y - ry - 2, "fruit_2")
        _epines(t, rng, 80, "sable_3")
    elif forme in ("aloes", "agave"):
        rampe = CACTUS if forme == "aloes" else ("vegetation_1", "pierre_1", "vegetation_3", "pierre_2")
        n = 11 if forme == "aloes" else 13
        feuilles = []
        for k in range(n):
            a = -1.35 + 2.7 * k / (n - 1) + rng.uniform(-0.08, 0.08)
            lg = (h * 0.75 if forme == "aloes" else h * 0.9) * (1 - 0.35 * abs(a) / 1.35) * rng.uniform(0.85, 1.0)
            feuilles.append((abs(a), a, lg))
        if forme == "aloes":
            segment_bois(t, cx, sol - 6, cx + 1, 3, 1.2, 0.8, ("terre_1", "terre_2", "terre_3", "terre_4"), graine, "aucune")
            for y in range(3, int(h * 0.3), 2):
                t.px(cx + 1 + (y % 4 == 1), y, "fruit_2")
        for (_, a, lg) in sorted(feuilles, key=lambda f: -f[0]):
            ex = cx + math.sin(a) * lg
            ey = sol - math.cos(a) * lg * (0.9 if forme == "aloes" else 1.0)
            segment_bois(t, cx + math.sin(a) * 2, sol, ex, ey, 3.2 if forme == "aloes" else 3.8, 0.6, rampe, graine, "aucune")
        if forme == "agave":
            for (_, a, lg) in feuilles:
                t.px(cx + math.sin(a) * lg, sol - math.cos(a) * lg - 1, "terre_1")  # pointe noire
        _epines(t, rng, 60, "sable_3" if forme == "aloes" else "terre_3")
    elif forme == "euphorbe":
        branches = [(0, 0.95), (-9, 0.75), (9, 0.8), (-17, 0.55), (17, 0.6), (-24, 0.38), (24, 0.42)]
        for k, (dx, f) in enumerate(sorted(branches, key=lambda b: abs(b[0]))):
            x = cx + dx * w / 64
            top = sol - (sol - 3) * f * rng.uniform(0.92, 1.0)
            yb = sol - 8 - abs(dx) * 0.3
            if dx:
                segment_bois(t, cx, yb + 3, x, yb, 3, 3, CACTUS, graine + k, "cotes")
            segment_bois(t, x, yb if dx else sol, x, top, 3.6, 3.2, CACTUS, graine + k, "cotes")
            t.px(x, top - 4, "sable_3")
        _epines(t, rng, 160, "sable_3")
    elif forme == "palmier_nain":
        ar = ("vegetation_0", "vegetation_0", "vegetation_1", "vegetation_2", "vegetation_2")
        for k in range(9):
            a = -1.3 + 2.6 * k / 8
            palme(t, cx + rng.uniform(-2, 2), sol, a, h * 0.8 * (1 - 0.3 * abs(a)), 0.4 + 0.3 * abs(a),
                  ar if k % 2 else FEUILLES[:5], larg=0.7, eventail=True)
    if contour:
        t.contour()
    return t.image()


# ------------------------------------------------------------------ plantes d'eau
def plante_eau(P, W, H, graine, forme, vent=0, contour=True):
    w, h = W * ECHELLE, H * ECHELLE
    t = Toile(P, w, h)
    rng = random.Random(graine)
    sol = h - 1
    n = 9
    tiges = sorted([(rng.uniform(4, w - 5), rng.uniform(h * 0.5, h - 6), rng.random() < 0.6) for _ in range(n)],
                   key=lambda s: s[2])
    for (x, hh, devant) in tiges:
        r = (FEUILLES[1], FEUILLES[2], FEUILLES[3], FEUILLES[4]) if devant else (FEUILLES[0], FEUILLES[1], FEUILLES[2], FEUILLES[2])
        cb = rng.uniform(-0.6, 0.6)
        dv = vent if hh > h * 0.6 else 0
        if forme == "iris":
            brin(t, x, sol, hh, cb, r, 2, dv)
            brin(t, x + 2, sol, hh * 0.75, -cb, r, 2, 0)
            if devant and rng.random() < 0.6:
                tx, ty = x + cb * hh * 0.45 + dv, sol - hh
                for (dx, dy, c) in ((0, -1, "sable_3"), (-1, 0, "sable_3"), (1, 0, "sable_2"), (0, 1, "sable_2"),
                                    (-2, 1, "sable_3"), (2, 1, "sable_1"), (0, 0, "terre_3")):
                    t.px(tx + dx, ty + dy, c)
        elif forme == "papyrus":
            brin(t, x, sol, hh, cb * 0.3, r, 1, dv)
            tx, ty = x + cb * 0.3 * hh * 0.45 + dv, sol - hh
            for k in range(9):
                a = -1.5 + 3 * k / 8
                for j in range(1, 7):
                    t.px(tx + math.sin(a) * j, ty - math.cos(a) * j * 0.6 + j * j * 0.08, r[2] if j < 4 else r[3])
        elif forme == "prele":
            for k in range(int(hh)):
                yy = sol - k
                c = r[2] if k % 6 else "terre_1"
                t.px(x, yy, c)
                if k % 6 == 0 and k > 3:
                    for j in range(1, 4):
                        t.px(x - j, yy + j * 0.6, r[1])
                        t.px(x + j, yy + j * 0.6, r[2])
            for j in range(3):
                t.px(x, sol - hh - j, "terre_2")
        else:  # roseaux à plumet
            brin(t, x, sol, hh, cb * 0.2, r, 1, dv)
            brin(t, x - 1, sol, hh * 0.45, -1.5, r, 1, 0)
            tx, ty = x + cb * 0.2 * hh * 0.45 + dv, sol - hh
            for j in range(8):
                for i in range(-1 - (j > 2), 2 + (j > 3)):
                    if (i + j) % 3 != 2:
                        t.px(tx + i + j * 0.25, ty + j - 7, "ciel_3" if j < 5 else "sable_2")
    if contour:
        t.contour()
    return t.image()
