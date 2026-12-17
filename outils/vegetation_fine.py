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
