#!/usr/bin/env python3
"""Port et navires (demande d'Axel du 24/12, docs/marine.md) : barque de pêche, navire marchand et trière de
l'Antiquité, cogue et nef du Moyen Âge, caraque et galion aux canons sur le côté, vapeur à roues de
l'époque industrielle ; entrepôt du port ; icônes.

PixelLab étant épuisé, chaque navire est un petit modèle en volume (coque galbée, ponts, mâts, voiles, rames,
canons) peint point par point dans la palette de l'Antiquité, vu du même angle que le jeu, sous seize caps.
Neuf caps sont dessinés ; les sept autres sont leur miroir (scripts/navire.gd). À refaire avec PixelLab quand
le crédit revient.

Usage : python3 outils/assets_marine.py [apercu]   puis assets_chantiers.py et emprises.py.
"""
import functools
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icones_fines as F  # noqa: E402

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")
E = 2                    # Donnees.ECHELLE_ART
KY, KZ = 0.78, 0.80      # ce que la vue garde de la profondeur et de la hauteur
ARMES = 20               # ce que les gens tiennent : part avec eux
CAPS = 9                 # du nord au sud par l'est
LUM = np.array([-0.45, -0.30, 0.84])


def _palette():
    c = {}
    for f in ("prehistoire", "antiquite"):
        with open(os.path.join(RACINE, "data/palettes/%s.json" % f), encoding="utf-8") as g:
            c.update(json.load(g)["couleurs"])
    return {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in c.items()}


PAL = _palette()


def gamme(*noms):
    return np.array([PAL[n] for n in noms], np.uint8)


BOIS = gamme("roux_1", "roux_2", "roux_3", "roux_4", "roux_5", "terre_4")
BOIS_SOMBRE = gamme("brun_1", "roux_1", "roux_2", "roux_3", "roux_4", "roux_4")
PONT = gamme("terre_2", "terre_3", "sable_1", "terre_4", "sable_2", "sable_3")
POIX = gamme("brun_1", "brun_1", "brun_2", "peau_1", "roux_2", "roux_2")
LIN = gamme("lin_1", "lin_2", "lin_3", "lin_4", "lin_4", "lin_4")
GARANCE = gamme("ocre_rouge_1", "garance_1", "garance_1", "garance_2", "garance_2", "garance_2")
GUEDE = gamme("guede_1", "guede_1", "guede_2", "guede_2", "guede_3", "guede_3")
OCRE = gamme("bronze_2", "bronze_3", "bronze_3", "bronze_4", "bronze_5", "bronze_5")
BRONZE = gamme("bronze_1", "bronze_2", "bronze_3", "bronze_4", "bronze_5", "bronze_5")
CORDE = gamme("terre_1", "terre_2", "terre_3", "terre_3", "terre_4", "terre_4")
CANON = gamme("brun_1", "gris_1", "gris_1", "gris_2", "gris_3", "gris_5")
CARENE = gamme("brun_1", "brun_2", "peau_1", "roux_2", "peau_2", "roux_4")
NUIT = gamme("nuit_1", "nuit_1", "nuit_1", "nuit_1", "nuit_1", "nuit_1")
TERRE_CUITE = gamme("peau_1", "peau_2", "peau_3", "peau_4", "peau_4", "peau_5")
FILET = gamme("terre_1", "terre_2", "lin_1", "lin_1", "lin_2", "lin_2")
ARGENT = gamme("lointain_1", "ciel_2", "gris_5", "neige_ombre", "neige_ombre", "neige_ombre")
VERT = gamme("vegetation_1", "vegetation_1", "vegetation_2", "vegetation_2", "vegetation_3", "vegetation_3")


class Volume:
    """Des points colorés dans l'espace : x vers la proue, y vers bâbord, z vers le haut (unités du monde)."""

    def __init__(self):
        self.p, self.n, self.g, self.d, self.o, self.k = [], [], [], [], [], []
        self.gammes = []
        self.gens = []                 # ceux qui sont à bord : (x, y, z, qui, vers où, geste)
        self.piece = 0                 # 0 : la coque ; 1, 2, 3 : un mât et ses voiles ; 11, 12, 13 : ses cordages
        self.mats = {}                 # place d'un mât -> son numéro (outils/assets_naufrages.py les fait tomber)

    def ajouter(self, x, y, z, nx, ny, nz, g, decal=0.0, objet=0):
        x, y, z, nx, ny, nz, decal = np.broadcast_arrays(x, y, z, nx, ny, nz, decal)
        self.p.append(np.stack([x.ravel(), y.ravel(), z.ravel()], 1).astype(np.float32))
        self.n.append(np.stack([nx.ravel(), ny.ravel(), nz.ravel()], 1).astype(np.float32))
        for i, h in enumerate(self.gammes):
            if h is g:
                break
        else:
            i = len(self.gammes)
            self.gammes.append(g)
        n = x.size
        self.g.append(np.full(n, i, np.uint8))
        self.d.append(np.array(decal, np.float32).ravel())
        self.o.append(np.full(n, objet, np.uint8))
        self.k.append(np.full(n, self.piece, np.uint8))

    def surface(self, f, nu, nv, g, decal=None, objet=0, garde=None):
        """f(u, v) -> x, y, z sur [0, 1]² ; decal(u, v) assombrit ou éclaircit ; garde(x, y, z) coupe."""
        u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
        x, y, z = (np.broadcast_to(np.asarray(q, float), u.shape) for q in f(u, v))
        d = np.stack([x, y, z], -1)
        a, b = np.gradient(d, axis=0), np.gradient(d, axis=1)
        n = np.cross(a, b)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        dec = np.zeros_like(u) if decal is None else np.broadcast_to(decal(u, v), u.shape)
        m = np.ones_like(u, bool) if garde is None else garde(x, y, z)
        self.ajouter(x[m], y[m], z[m], n[..., 0][m], n[..., 1][m], n[..., 2][m], g, dec[m], objet)

    def boite(self, x0, x1, y0, y1, z0, z1, g, decal=0.0, objet=0, dessus=None):
        l, w, h = x1 - x0, y1 - y0, z1 - z0
        nx, ny, nz = (max(2, int(abs(k) / 0.34) + 1) for k in (l, w, h))
        pl = lambda v, k: (np.floor(v * k / 2.4) % 2) * -0.5
        for y in (y0, y1):
            self.surface(lambda u, v, y=y: (x0 + l * u, y + 0 * u, z0 + h * v), nx, nz, g, lambda u, v: decal + pl(v, h), objet)
        for x in (x0, x1):
            self.surface(lambda u, v, x=x: (x + 0 * u, y0 + w * u, z0 + h * v), ny, nz, g, lambda u, v: decal + pl(v, h), objet)
        self.surface(lambda u, v: (x0 + l * u, y0 + w * v, z1 + 0 * u), nx, ny, g if dessus is None else dessus,
                     lambda u, v: decal + pl(v, w), objet)

    def barre(self, a, b, r, g, decal=0.0, objet=0, r2=None):
        """Une pièce ronde de a vers b (mât, vergue, rame, cordage, canon)."""
        if g is CORDE and a[0] in self.mats:
            avant, self.piece = self.piece, 10 + self.mats[a[0]]
            self._ronde(a, b, r, g, decal, objet, r2)
            self.piece = avant
        else:
            self._ronde(a, b, r, g, decal, objet, r2)

    def _ronde(self, a, b, r, g, decal, objet, r2):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        long = np.linalg.norm(d)
        d = d / long
        t = np.cross(d, [0, 0, 1.0])
        t = np.array([1.0, 0, 0]) if np.linalg.norm(t) < 1e-3 else t / np.linalg.norm(t)
        w = np.cross(d, t)
        s, k = np.meshgrid(np.linspace(0, 1, int(long / 0.3) + 2), np.linspace(0, 2 * math.pi, max(5, int(r * 22)), endpoint=False), indexing="ij")
        rr = r + ((r if r2 is None else r2) - r) * s
        n = t[None, None] * np.cos(k)[..., None] + w[None, None] * np.sin(k)[..., None]
        p = a + (b - a) * s[..., None] + n * rr[..., None]
        self.ajouter(p[..., 0], p[..., 1], p[..., 2], n[..., 0], n[..., 1], n[..., 2], g, decal, objet)

    def boule(self, x, y, z, r, g, decal=0.0, objet=0, h=1.0):
        a, b = np.meshgrid(np.linspace(0, math.pi, int(r * 10) + 4), np.linspace(0, 2 * math.pi, int(r * 20) + 6), indexing="ij")
        n = (np.sin(a) * np.cos(b), np.sin(a) * np.sin(b), np.cos(a))
        self.ajouter(x + r * n[0], y + r * n[1], z + r * h * n[2], *n, g, decal, objet)

    def tableaux(self):
        """Tous les points d'un coup : place, face, gamme, décalage de ton, objet, pièce."""
        return [np.concatenate(t) for t in (self.p, self.n, self.g, self.d, self.o, self.k)]

    def peindre(self, cap, epoques=()):
        """cap : angle de la proue à l'écran (0 : vers la droite, π/2 : vers le bas). -> image, écart du centre ;
        avec des époques, la liste de l'image vide puis de l'équipage seul, habillé selon chacune.
        Au ras de l'eau, l'écume borde la coque : le navire est dans l'eau, jamais posé dessus."""
        p, n, g, d, o, _ = self.tableaux()
        sec = p[:, 2] >= -0.2
        t = Toile(self, cap)
        t.points(p[sec], n[sec], g[sec], d[sec], o[sec])
        a_bord = [t.gens([(np.array(q[:3], float),) + tuple(q[3:]) for q in self.gens], e) for e in epoques]
        t.cerner()
        ras = sec & (p[:, 2] < 0.7) & (o == 1)
        t.ecume(p[ras])
        return [t.image()] + a_bord if epoques else t.image()


class Toile:
    """Une image en train de se peindre, vue de ce cap : les points les plus proches cachent les autres."""

    def __init__(self, vol, cap, boite=None, graine=1):
        self.vol, self.cap, self.boite = vol, cap, boite
        self.c, self.s = math.cos(cap), math.sin(cap)
        self.hasard = np.random.default_rng(graine)
        self.rvb = None

    def ecran(self, p):
        X, Y = p[:, 0] * self.c + p[:, 1] * self.s, p[:, 0] * self.s - p[:, 1] * self.c
        return np.floor(X * E).astype(int), np.floor((Y * KY - p[:, 2] * KZ) * E).astype(int), Y * KZ + p[:, 2] * KY

    def points(self, p, n, g, d, o):
        c, s = self.c, self.s
        NX, NY, NZ = n[:, 0] * c + n[:, 1] * s, n[:, 0] * s - n[:, 1] * c, n[:, 2]
        k = np.where(NY * KZ + NZ * KY < 0, -1.0, 1.0)      # retourner les faces qui nous tournent le dos
        l = np.clip((NX * LUM[0] + NY * LUM[1] + NZ * LUM[2]) * k, -0.4, 1.0)
        i = np.clip(np.round(l * 2.6 + 1.7 + d), 0, 5).astype(int)
        px, py, prof = self.ecran(p)
        if self.boite is None:
            m = 3 if not self.vol.gens else 40
            self.boite = (px.min() - m, py.min() - m, px.max() + m, py.max() + m)
        self.x0, self.y0 = int(self.boite[0]), int(self.boite[1])
        W, H = int(self.boite[2]) - self.x0 + 1, int(self.boite[3]) - self.y0 + 1
        ordre = np.argsort(prof, kind="stable")
        rvb = np.zeros((H, W, 3), np.uint8)
        a, z = np.zeros((H, W), bool), np.full((H, W), -1e9)
        q = (py[ordre] - self.y0, px[ordre] - self.x0)
        rvb[q] = np.stack(self.vol.gammes)[g[ordre], i[ordre]]
        a[q], z[q] = True, prof[ordre]
        for _ in range(2):                                  # les petits trous entre deux points
            v = np.stack([np.roll(a, k, ax) for k, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1))])
            ok = ~a & (v.sum(0) >= 3) & np.roll(a, 1, 1)
            rvb[ok], z[ok], a[ok] = np.roll(rvb, 1, 1)[ok], np.roll(z, 1, 1)[ok], True
        self.rvb, self.a, self.z = rvb, a, z

    def gens(self, liste, epoque):
        """Les mêmes gens qu'à terre, à la même taille, debout à leur place : les mâts et les bords les cachent.
        -> eux seuls, à poser sur le navire."""
        rvb, z, vus = np.zeros_like(self.rvb), self.z.copy(), np.zeros_like(self.a)
        for p, qui, vers, geste in sorted(liste, key=lambda q: self.ecran(q[0][None])[2][0]):
            a = self.cap + vers
            img = personne(qui, epoque, a, geste)
            px, py, prof = (int(v[0]) if k < 2 else float(v[0]) for k, v in enumerate(self.ecran(p[None])))
            h, l = img.shape[:2]
            y, x = np.nonzero(img[..., 3])
            Y, X = y - h + 1 + py - self.y0, x - l // 2 + px - self.x0
            ok = (Y >= 0) & (X >= 0) & (Y < self.a.shape[0]) & (X < self.a.shape[1])
            y, x, Y, X = y[ok], x[ok], Y[ok], X[ok]
            pr = prof + (h - 1 - y) / E / KZ * KY + 2.5
            ok = pr > z[Y, X]
            y, x, Y, X = y[ok], x[ok], Y[ok], X[ok]
            rvb[Y, X], z[Y, X], vus[Y, X] = img[y, x, :3], pr[ok], True
        return self.rogner(rvb, vus)

    def cerner(self):
        """Un bord sombre où une pièce passe devant une autre, et tout autour."""
        rvb, a, z = self.rvb, self.a, self.z
        saut = np.zeros_like(a)
        for k, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            saut |= a & np.roll(a, k, ax) & (np.roll(z, k, ax) - z > 5.0)
        rvb[saut] = (rvb[saut] * 0.62).astype(np.uint8)
        bord = ~a & (np.roll(a, 1, 0) | np.roll(a, -1, 0) | np.roll(a, 1, 1) | np.roll(a, -1, 1))
        bord &= _epais(a)
        rvb[bord] = PAL["brun_1"]
        self.a = a | bord

    def ecume(self, p, part=0.62):
        """L'eau qui se brise contre ce qui la traverse : une frange claire, déchirée, à la ligne d'eau."""
        if not len(p):
            return
        px, py, _ = self.ecran(p)
        ligne = np.zeros_like(self.a)
        Y, X = py - self.y0, px - self.x0
        ok = (Y >= 0) & (X >= 0) & (Y < ligne.shape[0]) & (X < ligne.shape[1])
        ligne[Y[ok], X[ok]] = True
        for dy, noms, garde in ((1, ("neige_ombre", "ciel_4"), part), (2, ("ciel_4", "ciel_3"), part * 0.62), (3, ("ciel_3", "ciel_3"), part * 0.24)):
            f = np.roll(ligne, dy, 0) & ~self.a
            # par petits paquets, jamais un trait régulier
            t = self.hasard.random((ligne.shape[0] // 2 + 1, ligne.shape[1] // 3 + 1)).repeat(2, 0).repeat(3, 1)[:ligne.shape[0], :ligne.shape[1]]
            for nom, m in ((noms[0], t < garde * 0.6), (noms[1], (t >= garde * 0.6) & (t < garde))):
                q = f & m
                self.rvb[q] = PAL[nom]
                self.a |= q

    def image(self):
        rvb = np.zeros_like(self.rvb)
        rvb[self.a] = _dans_la_palette(self.rvb[self.a][None])[0]
        return self.rogner(rvb, self.a)

    def rogner(self, rvb, a):
        img = np.dstack([rvb, a * np.uint8(255)])
        img[~a] = 0
        ys, xs = np.nonzero(a)
        x0, y0, x1, y1 = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1) if len(xs) else (0, 0, 1, 1)
        return Image.fromarray(img[y0:y1, x0:x1], "RGBA"), (int(self.x0 + x0), int(self.y0 + y0))


# ------------------------------------------------------------------ l'équipage : les gens du jeu, tels qu'à terre
# qui : sa feuille (assets/sprites/epoques/) et sa teinture (data/tenues_epoque.json) ; l'habit suit l'époque du jeu
EQUIPAGE = [("tribu_pl_homme", "ocre_rouge"), ("heros_pl", "cuir"), ("tribu_pl_homme", "gris"), ("heros_pl", "blanchi"),
            ("tribu_pl_femme", "ocre_rouge"), ("tribu_pl_homme", "cuir")]
EPOQUES = ("bronze", "fer", "classique", "moyen_age", "industriel", "moderne", "futur")
CADRE = 80                                         # les feuilles de personnages : cases de 80 pixels
GESTES = {"debout": (0, 0), "tient": (3, 8), "penche": (3, 4), "marche": (1, 2), "saute": (2, 4)}      # rangée, image
_feuilles = {}


def feuille(qui, epoque, vue):
    """La feuille de quelqu'un (vue : "", "_face" ou "_dos"), teinte comme le jeu la teint."""
    if (qui, epoque, vue) not in _feuilles:
        f, teinture = EQUIPAGE[qui]
        a = np.array(Image.open(os.path.join(ASSETS, "sprites/epoques/%s_%s_leger%s.png" % (f, epoque, vue))).convert("RGBA"))
        with open(os.path.join(RACINE, "data/tenues_epoque.json"), encoding="utf-8") as g:
            conf = json.load(g)
        code = a[..., 0].astype(int) << 16 | a[..., 1].astype(int) << 8 | a[..., 2]
        for part, cles in conf["cles"].items():
            for de, vers in zip(cles, conf["teintures"][teinture][part]):
                a[code == int(de, 16), :3] = [int(vers[i:i + 2], 16) for i in (0, 2, 4)]
        _feuilles[qui, epoque, vue] = a
    return _feuilles[qui, epoque, vue]


def personne(qui, epoque, angle_ecran, geste="debout"):
    """Son image vers ce côté de l'écran, rognée au pied ; aux autres échelles que celle du jeu, repeinte plus petite."""
    c, s = math.cos(angle_ecran), math.sin(angle_ecran)
    vue = "" if abs(c) > 0.6 else "_face" if s > 0 else "_dos"
    l, i = GESTES[geste]
    a = feuille(qui, epoque, vue)[l * CADRE:(l + 1) * CADRE, i * CADRE:(i + 1) * CADRE]
    if vue == "" and c < 0:
        a = a[:, ::-1]
    pied = np.nonzero(a[..., 3].any(1))[0].max() + 1
    a = a[:pied]
    if abs(E - 2) > 0.01:
        img = Image.fromarray(a, "RGBA")
        a = np.array(img.resize((max(1, round(img.width * E / 2)), max(1, round(img.height * E / 2))), Image.NEAREST))
    return a


def _epais(a):
    """Autour des formes pleines seulement : un cordage d'un pixel n'a pas de contour."""
    n = sum(np.roll(np.roll(a, i, 0), j, 1).astype(int) for i in (-1, 0, 1) for j in (-1, 0, 1))
    plein = a & (n >= 6)
    r = np.zeros_like(a)
    for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        r |= np.roll(np.roll(plein, i, 0), j, 1)
    return r


_table = None
_noms = [v for k, v in PAL.items() if not k.startswith("feu_")]


def _dans_la_palette(rvb):
    code = rvb[..., 0].astype(np.uint32) << 16 | rvb[..., 1].astype(np.uint32) << 8 | rvb[..., 2]
    codes, inv = np.unique(code, return_inverse=True)
    uniques = np.stack([codes >> 16, codes >> 8 & 255, codes & 255], 1)
    pal = np.array(_noms, int)
    d = ((uniques[:, None].astype(int) - pal[None]) ** 2 * np.array([3, 4, 2])).sum(-1)
    return pal[d.argmin(1)].astype(np.uint8)[inv.ravel()].reshape(rvb.shape)


# ------------------------------------------------------------------ les pièces d'un navire
class Coque:
    """Coque galbée : L longueur, B largeur, creux h au milieu, relevé à la proue et à la poupe."""

    def __init__(self, L, B, h, proue, poupe, fin_av=2.2, fin_ar=2.6, tableau=0.12, elance=0.12, g=BOIS, bandes=(), rentree=0.0):
        self.L, self.B, self.h, self.pr, self.po = L, B, h, proue, poupe
        self.fa, self.fr, self.tab, self.el, self.g = fin_av, fin_ar, tableau, elance, g
        self.bandes, self.rentree = bandes, rentree

    def large(self, u):
        """Demi-largeur au plat-bord ; u : 0 à la poupe, 1 à la proue."""
        av = np.clip((u - 0.5) * 2, 0, 1) ** self.fa
        ar = np.clip((0.5 - u) * 2, 0, 1) ** self.fr
        return self.B / 2 * np.where(u > 0.5, 1 - av, 1 - ar * (1 - self.tab))

    def haut(self, u):
        return self.h + self.pr * np.clip((u - 0.5) * 2, 0, 1) ** 2.4 + self.po * np.clip((0.5 - u) * 2, 0, 1) ** 2.2

    def x(self, u, z=0.0):
        z = np.asarray(z, float)
        base = (u - 0.5) * self.L
        return base * (1 - self.el * (1 - np.clip(z / np.maximum(self.haut(u), 1), 0, 1)))

    def flanc(self, v, u, cote):
        w = self.large(u)
        k = 0.74 + 0.26 * np.sqrt(np.clip(v, 0, 1)) - self.rentree * np.clip(v - 0.5, 0, 1) ** 1.5
        return cote * w * k

    def poser(self, vol, pont=0.45, garde_corps=2.6):
        vol.coque = self
        nu, nv = int(self.L / 0.3), int((self.h + max(self.pr, self.po)) / 0.26)

        def decal(u, v):
            z = v * self.haut(u)
            d = np.where((z % 3.0) < 0.55, -1.0, 0.0)                    # joints des bordés
            d = d + np.where(((u * self.L + np.floor(z / 3.0) * 11) % 34) < 0.5, -0.7, 0)
            d = d - 1.3 * (z < 2.2)                                      # mouillé au ras de l'eau
            return d + np.where(v > 0.93, 1.2, 0)                        # la lisse
        for cote in (-1, 1):
            self._cote = cote
            vol.surface(lambda u, v: (self.x(u, v * self.haut(u)), self.flanc(v, u, cote), v * self.haut(u)), nu, nv, self.g, decal, 1)
            for z0, z1, gb in self.bandes:                               # bandes peintes le long de la coque
                vol.surface(lambda u, v: (self.x(u, (z0 + (z1 - z0) * v) * self.haut(u)), self.flanc(z0 + (z1 - z0) * v, u, cote) * 1.02 + cote * 0.25,
                                          (z0 + (z1 - z0) * v) * self.haut(u)), nu, max(4, int((z1 - z0) * self.h / 0.25)), gb, None, 1)
            # l'intérieur du bord, et le plat-bord
            vol.surface(lambda u, v: (self.x(u, 99) * 0.985, cote * self.large(u) * (1 - self.rentree * 0.35) * 0.93, self.pont_z(u, pont) + v * (self.haut(u) - self.pont_z(u, pont))),
                        nu, max(6, int(self.h / 0.3)), BOIS_SOMBRE, None, 1)
            vol.surface(lambda u, v: (self.x(u, 99), cote * self.large(u) * (1 - self.rentree * 0.35) * (0.9 + 0.13 * v), self.haut(u) + 0.3), nu, 7, self.g, lambda u, v: 0.8 + 0 * u, 1)
        # le pont
        vol.surface(lambda u, v: (self.x(u, 99) * 0.98, (v * 2 - 1) * self.large(u) * 0.93, self.pont_z(u, pont)), nu, int(self.B / 0.3) + 4, PONT,
                    lambda u, v: np.where(((v * 2 - 1) * self.large(u) % 3.2) < 0.5, -1.2, 0) + np.where((u * self.L % 27) < 0.5, -0.6, 0) - 0.4, 1)
        # le tableau arrière
        if self.tab > 0.05:
            vol.surface(lambda u, v: (self.x(0 * u, v * self.haut(0 * u)), (u * 2 - 1) * self.flanc(v, 0 * u, 1), v * self.haut(0 * u)), int(self.B / 0.3) + 4, nv, self.g,
                        lambda u, v: np.where((v * self.haut(0 * u) % 3.0) < 0.55, -1.0, 0.0), 1)

    def carene(self, vol):
        """Le dessous, qu'on ne voit que lorsque le navire se renverse ou se dresse : poix, algues, quille."""
        creux = max(6.0, self.h * 0.62)
        nu, nv = int(self.L / 0.3), int((self.B + 2 * creux) / 0.3)
        a = lambda v: v * math.pi

        def forme(u, v):
            w = np.abs(self.flanc(0 * u, u, 1))
            prof = creux * np.clip(np.sin(np.clip(u, 0.0, 1) * math.pi) * 2.6, 0.12, 1)
            return self.x(u, 0) * (1 - 0.06 * np.sin(a(v))), w * np.cos(a(v)), -prof * np.sin(a(v)) ** 0.75
        joints = lambda u, v: np.where((v * nv * 0.3 % 3.0) < 0.55, -0.9, 0.0) + np.where(((u * self.L + np.floor(v * nv * 0.1) * 11) % 34) < 0.5, -0.6, 0) + 0.6
        vol.surface(forme, nu, nv, CARENE, joints, 1)
        u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")      # des plaques d'algues
        t = np.sin(u * 47 + 3 * np.sin(v * 9)) * np.sin(v * 21 + 2 * np.sin(u * 31))
        m = (t > 0.55) & (np.minimum(v, 1 - v) < 0.3)
        x, y, z = forme(u, v)
        vol.ajouter(x[m], y[m] * 1.01, z[m] - 0.2, 0.0, np.sign(y[m]), -0.4, VERT, 0.4, 1)
        vol.barre((self.x(0.06, 0), 0, -creux * 0.6), (self.x(0.94, 0), 0, -creux * 0.6), 1.2, BOIS_SOMBRE, 0.4, 1)
        vol.surface(lambda u, v: (self.x(0.05 + 0.9 * u, 0), 0 * u, -creux * (0.6 + 0.55 * v)), nu, int(creux * 2), BOIS_SOMBRE, None, 1)

    def pont_z(self, u, part):
        return self.h * part + (self.haut(u) - self.h) * 0.55


def du_mat(f):
    """Ce que dresse f à la place x appartient au mât qui s'y trouve."""
    @functools.wraps(f)
    def g(vol, x, *a, **k):
        vol.piece = vol.mats.setdefault(x, len(vol.mats) + 1)
        f(vol, x, *a, **k)
        vol.piece = 0
    return g


@du_mat
def mat(vol, x, z0, haut, r=1.1):
    vol.barre((x, 0, z0), (x, 0, haut), r, BOIS, 0.2, 2, r * 0.65)


@du_mat
def hune(vol, x, z, r):
    vol.barre((x, 0, z), (x, 0, z + 6), r, BOIS, 0.2, 2, r * 1.33)


@du_mat
def voile_carree(vol, x, zh, zb, large, creux=6.0, toile=LIN, motif=None, vergue=True, serree=False, bas_large=1.0):
    """Voile carrée gonflée vers l'avant ; serree : ferlée sur sa vergue."""
    if vergue:
        vol.barre((x + 1.2, -large / 2 - 2, zh), (x + 1.2, large / 2 + 2, zh), 0.75, BOIS, -0.4, 2)
    if serree:
        u = np.linspace(0, 1, int(large / 1.2))
        for k in u:
            vol.boule(x + 1.6, (k - 0.5) * large * 0.95, zh - 1.6 - 0.5 * abs(math.sin(k * 21)), 1.55, toile, -0.6 if int(k * large) % 6 == 0 else 0.0, 3)
        return
    nu, nv = int(large / 0.3), int((zh - zb) / 0.26)

    def forme(u, v):
        y = (u - 0.5) * large * (1 + (bas_large - 1) * v)
        z = zh - 0.6 - (zh - zb) * v + 2.4 * np.sin(math.pi * u) * v ** 3
        return x + 1.8 + creux * np.sin(math.pi * np.clip(v * 0.92 + 0.05, 0, 1)) * (0.55 + 0.45 * np.sin(math.pi * u)), y, z
    ombre = lambda u, v: -0.9 * (np.abs((u * large) % 9 - 4.5) < 0.3) - 0.5 * (v > 0.86) + 0.4 * np.sin(math.pi * u) - 0.5 * (np.abs(v - 0.3) < 0.012) - 0.5 * (np.abs(v - 0.62) < 0.012)
    vol.surface(forme, nu, nv, toile, ombre, 3)
    if motif is not None:
        g, test = motif
        u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
        x_, y_, z_ = forme(u, v)
        m = test(u, v, large, zh - zb)
        for s in (0.25, -0.25):
            vol.ajouter(x_[m] + s, y_[m], z_[m], np.full(m.sum(), 0.9), 0.0, np.full(m.sum(), 0.35), g, ombre(u, v)[m], 3)


@du_mat
def voile_latine(vol, x, pied, long, haut, incl, toile=LIN, serree=False):
    """Voile triangulaire sur une longue vergue oblique."""
    a = np.array([x + long * 0.42, 0, pied])
    b = np.array([x - long * 0.5, 0, pied + haut])
    vol.barre(a, b, 0.7, BOIS, -0.3, 2, 0.45)
    if serree:
        for k in np.linspace(0.06, 0.94, int(long / 1.6)):
            q = a + (b - a) * k
            vol.boule(q[0], 0.4, q[2] - 1.3, 1.2, toile, 0.0, 3)
        return
    c = np.array([x - long * 0.55, 0, pied + 1.0])
    n1, n2 = int(long / 0.26), int(haut / 0.24)

    def forme(u, v):
        p = a[None, None] + (b - a)[None, None] * u[..., None]
        q = a[None, None] + (c - a)[None, None] * u[..., None]
        r = p + (q - p) * v[..., None]
        return r[..., 0], r[..., 1] + 3.2 * np.sin(math.pi * v) * u + 0.5, r[..., 2]
    vol.surface(forme, n1, n2, toile, lambda u, v: -0.9 * (np.abs((u * long) % 8 - 4) < 0.25) - 0.4 * (v > 0.92), 3)


def cordages(vol, x, z, c, places, dz=0.0):
    for u in places:
        for s in (-1, 1):
            vol.barre((x, 0, z), (c.x(u, 99), s * c.large(u), c.haut(u) + dz), 0.22, CORDE, -0.6, 2)


def haubans(vol, x, z, c, u0, u1, n=4):
    """Haubans et enfléchures, comme sur les grands voiliers."""
    for s in (-1, 1):
        bas = [np.array([c.x(u, 99), s * (c.large(u) * (1 - c.rentree * 0.35) + 0.8), c.haut(u)]) for u in np.linspace(u0, u1, n)]
        haut = np.array([x, 0, z])
        for b in bas:
            vol.barre(haut, b, 0.2, CORDE, -0.8, 2)
        for k in np.arange(0.22, 0.99, 0.09):
            vol.barre(haut + (bas[0] - haut) * k, haut + (bas[-1] - haut) * k, 0.14, CORDE, -0.4, 2)


def marin(vol, x, y, z, qui, geste="debout", vers=0.0):
    """Quelqu'un à bord ; vers : où il regarde, compté depuis la proue."""
    vol.gens.append((x, y, z, qui, vers, geste))


def gouvernail_double(vol, c, z=2.0):
    for s in (-1, 1):
        x = c.x(0.1, 99)
        w = c.large(0.1)
        vol.barre((x + 3, s * (w - 1), c.haut(0.1) + 6), (x - 6, s * (w + 3), -1), 0.7, BOIS, 0.4, 2)
        vol.surface(lambda u, v: (x - 6 + 2.6 * (u - 0.5) + 3 * v, s * (w + 3 - 1.2 * v), -1 + 9 * v), 14, 34, BOIS, lambda u, v: 0.3 + 0 * u, 2)


def oeil(vol, c, u=0.9, v=0.62, r=2.2):
    for s in (-1, 1):
        a, b = np.meshgrid(np.linspace(0, 1, 16), np.linspace(0, 2 * math.pi, 40), indexing="ij")
        uu = u + a * np.cos(b) * r * 1.5 / c.L
        vv = v + a * np.sin(b) * r / c.haut(u)
        y = c.flanc(vv, uu, s) + s * 0.5
        z = vv * c.haut(uu)
        for m, g in ((a > 0.5, LIN), (a <= 0.5, NUIT)):
            vol.ajouter(c.x(uu, z)[m] + 0.3, y[m], z[m], 0.4, s * 0.9, 0.3, g, 1.0, 1)


def creneaux(vol, x0, x1, y, z, g, pas=5.0):
    n = max(1, int(abs(x1 - x0) / pas))
    for i in range(n):
        a = x0 + (x1 - x0) * i / n
        vol.boite(a, a + pas * 0.6, y - 0.6, y + 0.6, z, z + 3.6, g, 0.3, 1)


def gaillard(vol, x0, x1, w0, w1, z0, z1, crenele=True, g=BOIS, dessus=PONT, lisse=None):
    """Château de proue ou de poupe : plancher sur flancs, garde-corps ou créneaux."""
    n = int(abs(x1 - x0) / 0.3) + 2
    nz = max(4, int((z1 - z0) / 0.28))
    w = lambda u: w0 + (w1 - w0) * u
    for s in (-1, 1):
        vol.surface(lambda u, v: (x0 + (x1 - x0) * u, s * w(u), z0 + (z1 - z0) * v), n, nz, g, lambda u, v: np.where(((v * (z1 - z0)) % 3) < 0.55, -1.0, 0.0) + (v > 0.92) * 1.0, 1)
        if lisse is not None:
            vol.surface(lambda u, v: (x0 + (x1 - x0) * u, s * (w(u) + 0.3), z0 + (z1 - z0) * (0.62 + 0.2 * v)), n, 8, lisse, None, 1)
    for x, ww in ((x0, w0), (x1, w1)):
        vol.surface(lambda u, v: (x + 0 * u, (u * 2 - 1) * ww, z0 + (z1 - z0) * v), int(ww * 6) + 4, nz, g, lambda u, v: np.where(((v * (z1 - z0)) % 3) < 0.55, -1.0, 0.0) + (v > 0.92) * 1.0, 1)
    vol.surface(lambda u, v: (x0 + (x1 - x0) * u, (v * 2 - 1) * w(u) * 0.95, z1 - 1.8), n, int(max(w0, w1) * 6) + 4, dessus,
                lambda u, v: np.where(((v * 2 - 1) * w(u) % 3.2) < 0.5, -1.2, 0) - 0.3, 1)
    if crenele:
        m = max(2, int(abs(x1 - x0) / 5))
        for s in (-1, 1):
            for i in range(m):
                a = (i + 0.2) / m
                b = (i + 0.75) / m
                vol.surface(lambda u, v: (x0 + (x1 - x0) * (a + (b - a) * u), s * w(a), z1 + 3.4 * v), 12, 14, g, lambda u, v: 0.5 + 0 * u, 1)
        for x, ww in ((x0, w0), (x1, w1)):
            m = max(2, int(ww * 2 / 5))
            for i in range(m):
                a = -ww + 2 * ww * (i + 0.2) / m
                vol.surface(lambda u, v: (x + 0 * u, a + 2 * ww * 0.55 / m * u, z1 + 3.4 * v), 12, 14, g, lambda u, v: 0.5 + 0 * u, 1)


def canons(vol, c, us, v, sortis=True, r=1.15, long=6.0):
    """Sabords ouverts et canons de bronze sortis, des deux côtés."""
    for u in us:
        for s in (-1, 1):
            x, z = float(c.x(u, v * c.haut(u))), float(v * c.haut(u))
            y = float(c.flanc(v, u, s))
            vol.surface(lambda a, b: (x - 2.3 + 4.6 * a, y + s * 0.45, z - 2.0 + 4.2 * b), 18, 18, NUIT, None, 1)
            vol.surface(lambda a, b: (x - 2.4 + 4.8 * a, y + s * (0.5 + 3.2 * b), z + 2.3 + 2.4 * b), 18, 14, GARANCE, lambda a, b: 1.2 + 0 * a, 5)
            if sortis:
                vol.barre((x, y - s * 1.0, z - 0.1), (x, y + s * long, z + 0.5), r * 1.15, BRONZE, 0.2, 5, r * 0.85)
                vol.barre((x, y + s * (long - 1.1), z + 0.45), (x, y + s * long, z + 0.5), r * 1.2, BRONZE, 0.8, 5)
                vol.boule(x, y + s * long, z + 0.5, r * 0.6, NUIT, 0, 5)


@du_mat
def pavillon(vol, x, z, g=GARANCE, long=11.0, h=4.0):
    vol.barre((x, 0, z - 3), (x, 0, z + 1.5), 0.4, BOIS, 0, 2)
    vol.surface(lambda u, v: (x - long * u, 1.4 * np.sin(u * 5.5), z + 1 - h * v * (1 - 0.65 * u) - 0.8 * u), int(long / 0.25), int(h / 0.22), g, lambda u, v: 1.0 + 0.7 * np.cos(u * 5.5), 3)


def tonneau(vol, x, y, z, r=2.6, h=6.5):
    vol.barre((x, y, z), (x, y, z + h / 2), r * 0.85, BOIS, 0.2, 4, r)
    vol.barre((x, y, z + h / 2), (x, y, z + h), r, BOIS, 0.2, 4, r * 0.85)
    for k in (0.2, 0.78):
        vol.barre((x, y, z + h * k), (x, y, z + h * k + 0.7), r * 1.05, CANON, 0.6, 4)
    vol.surface(lambda u, v: (x + r * 0.8 * v * np.cos(u * 6.29), y + r * 0.8 * v * np.sin(u * 6.29), z + h + 0 * u), 50, 10, PONT, None, 4)


def amphore(vol, x, y, z):
    vol.barre((x, y, z), (x, y, z + 6), 1.0, TERRE_CUITE, 0, 4, 2.2)
    vol.barre((x, y, z + 6), (x, y, z + 8), 2.2, TERRE_CUITE, 0.2, 4, 0.9)
    vol.barre((x, y, z + 8), (x, y, z + 10), 0.9, TERRE_CUITE, 0.6, 4)


def ballot(vol, x, y, z, l=7, w=6, h=5, g=LIN):
    vol.boite(x - l / 2, x + l / 2, y - w / 2, y + w / 2, z, z + h, g, -0.3, 4)
    vol.boite(x - 0.5, x + 0.5, y - w / 2 - 0.2, y + w / 2 + 0.2, z, z + h + 0.2, CORDE, 0, 4)


# ------------------------------------------------------------------ les navires
def bande(a, b):
    return lambda u, v, L, H: (v > a) & (v < b)


def raies(pas):
    return lambda u, v, L, H: (np.floor(u * L / pas + 0.5) % 2) > 0


def soleil(r):
    def f(u, v, L, H):
        x, y = (u - 0.5) * L, (v - 0.48) * H
        d, a = np.hypot(x, y), np.arctan2(y, x)
        return (d < r * 0.52) | ((d > r * 0.66) & (d < r) & (np.cos(a * 8) > 0.25))
    return f


def croix(e):
    return lambda u, v, L, H: ((np.abs((u - 0.5) * L) < e) | (np.abs((v - 0.45) * H) < e)) & (np.abs((u - 0.5) * L) < L * 0.33) & (np.abs((v - 0.45) * H) < H * 0.34)


def barque(serree):
    v = Volume()
    c = Coque(66, 21, 8.5, 6.5, 4.5, 2.0, 2.0, 0.05, 0.16, BOIS, ((0.78, 0.92, GUEDE),))
    c.poser(v, 0.3)
    for x in (-14, 10):
        v.boite(x - 2, x + 2, -8.6, 8.6, 6.2, 7.4, BOIS, 0.5, 4)
    mat(v, 6, 2, 50, 1.0)
    voile_carree(v, 6, 47, 17, 27, 4.5, LIN, (GUEDE, bande(0.12, 0.2)), serree=serree)
    cordages(v, 6, 48, c, (0.12, 0.97))
    gouv = c.large(0.1)
    v.barre((c.x(0.12, 99), gouv, 15), (c.x(0.02, 99), gouv + 4, 0), 0.7, BOIS, 0.5, 2)
    # le filet, le panier de poisson
    for k in range(34):
        a = k * 2.4
        v.boule(-2 + 4.6 * math.cos(a) * (k / 34) ** 0.5, -2 + 5 * math.sin(a) * (k / 34) ** 0.5, 4.8 + 2.2 * (1 - k / 34), 1.3, FILET, (k % 3) * 0.5 - 0.5, 4)
    v.barre((21, 1, 3), (21, 1, 8), 3.6, CORDE, 0.8, 4, 4.4)
    for k in range(9):
        v.boule(21 + 2.4 * math.cos(k * 2.1), 1 + 2.4 * math.sin(k * 2.1), 8.2, 1.1, ARGENT, (k % 2) * 1.0, 4)
    marin(v, -20, 1, 3.5, 0, "tient")
    marin(v, -4, 5, 3.5, 5, "penche", math.pi)
    return v


def marchand(serree):
    """Le navire rond des Cananéens et des Phéniciens : coque ventrue, voile carrée, amphores."""
    v = Volume()
    c = Coque(136, 46, 17, 17, 19, 1.9, 2.0, 0.05, 0.14, BOIS, ((0.8, 0.94, GARANCE),))
    c.poser(v, 0.5)
    # étrave et étambot relevés
    v.barre((c.x(1.0, 99) - 1, 0, 28), (c.x(1.0, 99) + 5, 0, 45), 2.0, BOIS, 0.4, 1, 1.5)
    v.barre((c.x(0.0, 99) + 1, 0, 30), (c.x(0.0, 99) - 6, 0, 48), 2.0, BOIS, 0.4, 1, 1.4)
    v.barre((c.x(0.0, 99) - 6, 0, 48), (c.x(0.0, 99) - 1, 0, 53), 1.4, OCRE, 0.6, 1, 0.9)
    v.boule(c.x(1.0, 99) + 5.4, 0, 46, 2.5, OCRE, 0.4, 1)
    oeil(v, c, 0.93, 0.6, 2.6)
    z = c.h * 0.5
    for i in range(4):
        for j in range(4):
            amphore(v, 22 + i * 5.2, -9 + j * 5.4, z)
    for x, y, g in ((-20, -8, LIN), (-20, 2, TERRE_CUITE), (-28, -5, OCRE), (-29, 6, LIN), (-21, 10, OCRE)):
        ballot(v, x, y, z, 8, 8, 6, g)
    mat(v, 2, 6, 92, 1.5)
    voile_carree(v, 2, 86, 38, 66, 9, LIN, (GARANCE, raies(11)), serree=serree)
    cordages(v, 2, 88, c, (0.08, 0.3, 0.72, 0.98))
    gouvernail_double(v, c)
    marin(v, -46, 5, z + 7, 2, "tient")
    marin(v, 44, -3, z + 3, 1)
    marin(v, -8, 12, z, 5, "debout", -1.2)
    pavillon(v, 2, 94, GARANCE)
    return v


def triere(serree):
    """Longue et basse : trois rangs de rames, éperon de bronze, soldats sur le pont."""
    v = Volume()
    c = Coque(214, 34, 15, 9, 13, 3.2, 2.8, 0.04, 0.05, BOIS, ((0.86, 0.97, GARANCE), (0.3, 0.38, GUEDE)))
    c.poser(v, 0.92)
    # l'éperon
    x = c.x(1.0, 4)
    v.surface(lambda u, w: (x - 9 + 25 * u, 3.4 * (1 - u * 0.72) * np.cos(w * 6.29), 3.6 + 3.0 * (1 - u * 0.5) * np.sin(w * 6.29)), 90, 60, BRONZE, lambda u, w: 0.5 - 1.0 * ((u * 25 % 6) < 0.5), 1)
    v.barre((c.x(1.0, 99) - 2, 0, 22), (c.x(1.0, 99) + 4, 0, 36), 1.7, BOIS, 0.3, 1, 1.2)
    v.barre((c.x(1.0, 99) + 4, 0, 36), (c.x(1.0, 99) - 2, 0, 41), 1.2, OCRE, 0.4, 1, 0.8)
    # la poupe en queue de poisson
    for k, dy in enumerate((-2.4, 0, 2.4)):
        v.barre((c.x(0, 99) + 2, dy * 0.4, 26), (c.x(0, 99) - 8, dy, 42 + 2 * (k == 1)), 1.2, BOIS, 0.4, 1, 1.0)
        v.barre((c.x(0, 99) - 8, dy, 42 + 2 * (k == 1)), (c.x(0, 99) + 5, dy * 1.7, 50), 1.0, OCRE, 0.5, 1, 0.6)
    oeil(v, c, 0.965, 0.6, 2.8)
    # la galerie des rameurs du haut
    for s in (-1, 1):
        v.boite(c.x(0.16, 9), c.x(0.86, 9), s * 17 - 1.2, s * 17 + 1.2, 11.2, 13.2, BOIS, 0.5, 1)
    n = 27
    for i in range(n):
        u = 0.17 + 0.67 * i / (n - 1)
        for s in (-1, 1):
            for rang, (y0, z0, long, dz) in enumerate(((18.2, 12.4, 23, 0), (16.6, 8.2, 18, 0), (15.6, 4.6, 13, 0))):
                if rang and i % 2 == rang % 2:
                    continue
                xx = c.x(u, 9) + rang * 1.2
                b = (xx - 6.5, s * (y0 + long), -0.1)
                v.barre((xx, s * y0, z0), b, 0.42, PONT, 0.6 - rang * 0.7, 6)
                q = 0.82
                v.barre((xx - 6.5 * q, s * (y0 + long * q), z0 * (1 - q)), b, 0.95, PONT, 0.9 - rang * 0.7, 6)
    zp = c.h * 0.92
    # les boucliers des soldats le long du bord
    for i in range(11):
        u = 0.26 + i * 0.046
        for s in (-1, 1):
            a, b = np.meshgrid(np.linspace(0, 1, 14), np.linspace(0, 6.29, 44), indexing="ij")
            xx, yy = c.x(u, 99) + 3.3 * a * np.cos(b), s * (c.large(u) + 0.9) + 0 * a
            zz = 17.2 + 3.3 * a * np.sin(b)
            g = (GARANCE, OCRE, GUEDE)[i % 3]
            m = (a < 0.35) | (a > 0.86)
            v.ajouter(xx[~m], yy[~m], zz[~m], 0.0, s * 0.9, 0.4, g, 0.8, 5)
            v.ajouter(xx[m], yy[m], zz[m], 0.0, s * 0.9, 0.4, BRONZE, 0.8, 5)
    for i, (x, y) in enumerate(((66, -4), (48, 5), (-30, -5), (-50, 4))):
        marin(v, x, y, zp, (0, 2, 0, 5)[i])
        v.piece = ARMES
        v.barre((x + 6, y - 2, zp), (x + 6, y - 2, zp + 40), 0.5, PONT, 0.4, 4)
        v.barre((x + 6, y - 2, zp + 40), (x + 6, y - 2, zp + 46), 1.0, BRONZE, 0.8, 4, 0.2)
        v.piece = 0
    marin(v, -84, 0, zp + 6, 3, "tient")
    mat(v, 8, zp, 86, 1.4)
    voile_carree(v, 8, 80, 40, 58, 8, LIN, (GUEDE, soleil(13)), serree=serree)
    cordages(v, 8, 82, c, (0.12, 0.34, 0.72, 0.96))
    gouvernail_double(v, c)
    return v


def _cogue(serree, guerre):
    v = Volume()
    c = Coque(140 if not guerre else 156, 52, 24, 13, 9, 2.5, 3.0, 0.42, 0.24, BOIS, ((0.86, 0.96, OCRE),) if not guerre else ((0.8, 0.95, GARANCE),))
    c.poser(v, 0.62)
    L = c.L / 2
    # virures à clin : la coque nordique se recouvre
    zp = c.h * 0.62
    # gouvernail d'étambot
    v.boite(-L - 4 + 4, -L + 6, -0.9, 0.9, -1, 24, BOIS_SOMBRE, 0.4, 1)
    v.barre((-L + 2, 0, 27), (-L + 17, 0, 33), 0.9, BOIS, 0.4, 2)
    if guerre:
        gaillard(v, -L + 2, -L + 42, 17, 23, 31, 47, True, BOIS, PONT, GARANCE)
        gaillard(v, L - 34, L - 2, 18, 9, 34, 49, True, BOIS, PONT, GARANCE)
        for i in range(8):
            for s in (-1, 1):
                u = 0.36 + i * 0.045
                xx, yy = c.x(u, 99), s * (c.large(u) + 1.0)
                a, b = np.meshgrid(np.linspace(0, 1, 18), np.linspace(-1, 1, 20), indexing="ij")
                m = np.abs(b) < 1 - np.clip(a - 0.45, 0, 1) ** 1.6 * 2.2
                g = (GARANCE, LIN)[i % 2]
                v.ajouter((xx + b * 2.7)[m], (yy + 0 * a)[m], (c.haut(u) + 4 - a * 8)[m], 0.0, s * 0.9, 0.4, g, 0.8, 5)
        for x, y in ((-L + 14, -7), (-L + 28, 8), (L - 18, 0)):
            marin(v, x, y, 45.5 if x < 0 else 47.5, 0 if y < 0 else 2 if y else 5)
    else:
        gaillard(v, -L + 2, -L + 34, 17, 22, 30, 41, True)
        marin(v, -L + 16, 3, 39.5, 0, "tient")
        z = zp
        for x, y in ((24, -10), (24, -3), (31, -7), (31, 0), (24, 5)):
            tonneau(v, x, y, z)
        for x, y, g in ((-14, -9, LIN), (-14, 1, OCRE), (-24, -4, LIN), (-15, 10, TERRE_CUITE)):
            ballot(v, x, y, z, 9, 8, 7, g)
        marin(v, 46, 3, z + 3, 3)
        marin(v, -2, 13, z, 5, "debout", -1.2)
    mat(v, 2, zp, 122, 2.0)
    # la hune
    hune(v, 2, 107, 4.2)
    motif = (GARANCE, croix(3.4)) if guerre else (OCRE, raies(13))
    voile_carree(v, 2, 101, 46, 74, 11, LIN, motif, serree=serree)
    haubans(v, 2, 106, c, 0.33, 0.47, 4)
    v.barre((2, 0, 108), (c.x(1.0, 99), 0, 38), 0.25, CORDE, -0.6, 2)
    v.barre((2, 0, 108), (-L + 4, 0, 42), 0.25, CORDE, -0.6, 2)
    v.barre((L - 6, 0, 36), (L + 17, 0, 50), 1.2, BOIS, 0.2, 2, 0.7)
    pavillon(v, 2, 126, GARANCE if guerre else GUEDE, 16, 5)
    return v


def cogue(serree):
    return _cogue(serree, False)


def nef(serree):
    return _cogue(serree, True)


def _trois_mats(serree, guerre, arme):
    v = Volume()
    if guerre:      # galion : long, bas de proue, haut de poupe
        c = Coque(206, 54, 29, 7, 25, 2.9, 3.2, 0.5, 0.2, BOIS, ((0.62, 0.68, OCRE), (0.88, 0.97, OCRE)), 0.22)
    else:
        c = Coque(172, 58, 28, 17, 21, 2.3, 2.8, 0.5, 0.22, BOIS, ((0.64, 0.7, OCRE), (0.88, 0.97, GUEDE)), 0.24)
    c.poser(v, 0.72)
    L = c.L / 2
    zp = c.h * 0.72
    v.boite(-L + 4, -L + 10, -1.0, 1.0, -1, 30, BOIS_SOMBRE, 0.4, 1)
    if guerre:
        gaillard(v, -L + 1, -L + 48, 14, 20, 43, 58, False, BOIS, PONT, GARANCE)
        gaillard(v, -L + 0, -L + 24, 13, 15.5, 56, 68, False, BOIS, PONT, OCRE)
        gaillard(v, L - 50, L - 20, 18, 11, 31, 42, False, BOIS, PONT, GARANCE)
        # l'éperon de proue, sous le beaupré
        v.surface(lambda u, w: (L - 14 + 30 * u, 5.0 * (1 - u * 0.75) * np.cos(w * 6.29), 28 + 5 * u + 3.4 * (1 - u * 0.6) * np.sin(w * 6.29)), 100, 60, BOIS, lambda u, w: -0.6 * ((u * 30 % 5) < 0.6), 1)
        v.boule(L + 16.5, 0, 34, 2.4, OCRE, 0.5, 1)
    else:
        gaillard(v, -L + 1, -L + 42, 16, 22, 42, 57, False, BOIS, PONT, GUEDE)
        gaillard(v, L - 40, L - 3, 20, 9, 42, 57, False, BOIS, PONT, GUEDE)
        z = zp
        for x, y in ((14, -9), (14, -2), (21, -6), (14, 6)):
            tonneau(v, x, y, z)
        ballot(v, -16, 0, z, 10, 12, 8, LIN)
        ballot(v, -4, -9, z, 9, 8, 7, OCRE)
    # les fenêtres de la dunette
    xs = -L + (0.0 if guerre else 1.0)
    for k in range(-2, 3):
        v.surface(lambda a, b: (xs - 0.7 + 0 * a, k * 5.2 - 1.6 + 3.2 * a, 47 + 5 * b), 14, 20, OCRE, lambda a, b: np.where((np.abs(a - 0.5) < 0.09) | (np.abs(b - 0.5) < 0.08), -4.0, 0.6), 1)
    v.boite(xs - 3.4, xs - 0.6, -1.3, 1.3, 70 if guerre else 59, 75 if guerre else 64, BRONZE, 0.6, 1)
    # les mâts
    if guerre:
        mats = [(-1, 134, 74, 78), (54, 112, 60, 64), (-60, 104, 0, 0)]
    else:
        mats = [(0, 128, 74, 76), (50, 100, 50, 48), (-52, 100, 0, 0)]
    for k, (x, h, l1, z1) in enumerate(mats):
        mat(v, x, zp, h, 1.9 if k == 0 else 1.5)
        if k < 2:
            hune(v, x, z1 + 14, 3.8)
            bas = 44 if k == 0 else 56
            voile_carree(v, x, z1 + 10, bas, l1, 10 if k == 0 else 7, LIN, (GARANCE, croix(3.6 if k == 0 else 2.6)) if guerre else None, serree=serree)
            voile_carree(v, x, h - 6, z1 + 21, l1 * 0.52, 5, LIN, None, serree=serree, bas_large=1.35)
        else:
            voile_latine(v, x, 58 if not guerre else 70, 52, 36, 0, LIN, serree)
        pavillon(v, x, h + 3, GARANCE if guerre else GUEDE, 15 if k == 0 else 10, 5)
    haubans(v, mats[0][0], mats[0][3] + 14, c, 0.38, 0.48, 4)
    haubans(v, mats[1][0], mats[1][3] + 12, c, 0.67, 0.75, 3)
    v.barre((L - 8, 0, 44 if not guerre else 38), (L + 36, 0, 64 if not guerre else 56), 1.5, BOIS, 0.2, 2, 0.8)
    for (x, h, _, z1) in mats[:2]:
        v.barre((x, 0, h - 8), (L + 32, 0, 62 if not guerre else 54), 0.24, CORDE, -0.6, 2)
    marin(v, -L + 30, 5, 56, 2, "tient")
    marin(v, 26, 9, zp, 0, "debout", -0.9)
    marin(v, -22, -10, zp, 5, "marche")
    if guerre:
        marin(v, -L + 10, -5, 66, 3)
        marin(v, L - 34, 2, 40, 0)
    if arme:
        n = 8 if guerre else 5
        canons(v, c, [0.24 + (0.52 if guerre else 0.42) * i / (n - 1) for i in range(n)], 0.47)
        if guerre:
            canons(v, c, [0.3 + 0.36 * i / 5 for i in range(6)], 0.8, r=0.95, long=4.6)
    return v


# ------------------------------------------------------------------ la vapeur (outils/assets_industrie.py, docs/industriel.md)
TOLE = gamme("brun_1", "brun_1", "gris_1", "gris_2", "gris_2", "gris_3")          # cheminée et capots de fer noirci
BLANC = gamme("lin_2", "lin_3", "lin_4", "lin_4", "lin_4", "neige_1")
ROUES_X, ROUES_R, ROUES_Z, CHEMINEE_X, CHEMINEE_H = -8.0, 21.0, 12.0, 14.0, 78.0


def _roue(vol, cote, y0, y1):
    """Une roue à aubes sous son tambour, à demi dans l'eau : le bas des aubes dépasse du capot peint."""
    x0, r, z0 = ROUES_X, ROUES_R, ROUES_Z
    for i in range(14):
        a = 2 * math.pi * i / 14
        x, z = x0 + r * 0.94 * math.cos(a), z0 + r * 0.94 * math.sin(a)
        if z < -0.5:
            continue
        vol.barre((x0, cote * y0, z0), (x, cote * y0, z), 0.45, GARANCE, 0.0, 4)
        vol.barre((x0, cote * (y1 - 1.0), z0), (x, cote * (y1 - 1.0), z), 0.45, GARANCE, 0.6, 4)
        k = 0.8
        vol.surface(lambda u, v: (x0 + (x - x0) * (k + (1.03 - k) * v), cote * (y0 + (y1 - y0) * u), z0 + (z - z0) * (k + (1.03 - k) * v)), 44, 20, GARANCE, lambda u, v: 0.4 + 0 * u, 4)
    # le tambour : un demi-disque peint, ses rayons ajourés et sa bordure dorée
    R = r + 2.4
    arc = lambda u: math.pi * u
    vol.surface(lambda u, v: (x0 + R * np.cos(arc(u)), cote * (y0 + (y1 + 0.8 - y0) * v), z0 + R * np.sin(arc(u))), 260, 60, BLANC,
                lambda u, v: -0.7 * ((u * 78) % 3.2 < 0.5), 4)

    def face(u, v):
        q = R * np.sqrt(v)
        return x0 + q * np.cos(arc(u)), cote * (y1 + 0.8) + 0 * u, z0 + q * np.sin(arc(u))
    vol.surface(face, 260, 170, BLANC, lambda u, v: -0.5 * (np.abs((u * 12) % 1 - 0.5) > 0.42), 4)
    for q0, q1, g in ((0.95, 1.0, OCRE), (0.40, 0.45, OCRE), (0.0, 0.14, OCRE)):
        vol.surface(lambda u, v: (x0 + R * (q0 + (q1 - q0) * v) * np.cos(arc(u)), cote * (y1 + 1.1) + 0 * u, z0 + R * (q0 + (q1 - q0) * v) * np.sin(arc(u))), 240, 14, g, lambda u, v: 0.6 + 0 * u, 4)
    for i in range(1, 12):                       # les fentes par où l'eau s'échappe
        a = math.pi * i / 12
        for w in (-0.045, 0.045):
            vol.barre((x0 + R * 0.55 * math.cos(a + w), cote * (y1 + 1.1), z0 + R * 0.55 * math.sin(a + w)), (x0 + R * 0.87 * math.cos(a + w * 0.7), cote * (y1 + 1.1), z0 + R * 0.87 * math.sin(a + w * 0.7)), 0.4, NUIT, 0, 4)
    # le pont volant devant et derrière le tambour
    for s in (-1, 1):
        a, b = x0 + s * R, x0 + s * (R + 15)
        vol.surface(lambda u, v: (a + (b - a) * u, cote * (y0 - 4 + (y1 - y0 + 4) * v * (1 - u)), z0 + 1.6 + 0 * u), 60, 60, PONT, lambda u, v: -0.9 * ((v * 16) % 3 < 0.5), 1)


def vapeur(serree):
    """Le vapeur à roues : coque noire à liseré, deux roues à aubes, une haute cheminée, des voiles d'appoint."""
    v = Volume()
    c = Coque(196, 44, 24, 8, 5, 2.6, 2.6, 0.35, 0.16, POIX, ((0.60, 0.66, OCRE), (0.80, 0.97, BLANC)), 0.08)
    c.poser(v, 0.74)
    L, zp = c.L / 2, c.h * 0.74
    for s in (-1, 1):
        _roue(v, s, 20.5, 33.0)
    # la machine : verrière au milieu du pont, bielles et balancier sous leur chevalet
    v.boite(-24, 6, -9, 9, zp - 1, zp + 7, BOIS, 0.2, 1, PONT)
    v.boite(-21, 3, -6.5, 6.5, zp + 7, zp + 9.5, GUEDE, 1.2, 1)
    for k in range(5):
        v.barre((-21 + 6 * k, -6.8, zp + 9.8), (-21 + 6 * k, 6.8, zp + 9.8), 0.4, BLANC, 0.4, 1)
    for s in (-1, 1):
        v.barre((-16, s * 4, zp + 9), (-9, 0, zp + 27), 0.8, TOLE, 0.6, 1)
        v.barre((-2, s * 4, zp + 9), (-9, 0, zp + 27), 0.8, TOLE, 0.6, 1)
    v.barre((-22, 0, zp + 24), (4, 0, zp + 31), 1.3, TOLE, 1.0, 1)
    v.barre((-22, 0, zp + 24), (-19, 0, zp + 8), 0.6, BRONZE, 0.6, 1)
    v.barre((4, 0, zp + 31), (1, 0, zp + 8), 0.6, BRONZE, 0.6, 1)
    # la passerelle d'un tambour à l'autre : le capitaine y commande
    v.boite(-34, -28, -31, 31, zp + 15, zp + 16.2, BOIS, 0.6, 1, PONT)
    for x in (-34.4, -27.6):
        v.barre((x, -31, zp + 21.5), (x, 31, zp + 21.5), 0.35, BLANC, 0.4, 1)
        for k in range(9):
            y = -31 + 62 * k / 8
            v.barre((x, y, zp + 16), (x, y, zp + 21.5), 0.3, BLANC, 0, 1)
    for y in (-12, 12):
        v.barre((-31, y, zp), (-31, y, zp + 15), 0.8, BOIS, 0.2, 1)
    # le salon arrière et ses fenêtres
    v.boite(-L + 16, -44, -12.5, 12.5, zp, zp + 13, BLANC, 0.0, 1, PONT)
    v.boite(-L + 14.5, -42.5, -14, 14, zp + 13, zp + 14.4, BOIS, 0.6, 1, PONT)
    for s in (-1, 1):
        for k in range(5):
            x = -L + 20 + 7.0 * k
            v.surface(lambda a, b: (x + 3.6 * a, s * 12.9 + 0 * a, zp + 4.5 + 5 * b), 16, 22, GUEDE, lambda a, b: np.where((a < 0.12) | (a > 0.88) | (np.abs(b - 0.5) < 0.07), -2.0, 1.0), 1)
    # la cheminée haubanée, sa couronne et son collier rouge
    x, h = CHEMINEE_X, CHEMINEE_H
    v.boite(x - 7, x + 7, -7, 7, zp - 1, zp + 6, TOLE, 0.4, 1)
    v.barre((x, 0, zp + 5), (x, 0, h), 4.4, TOLE, 0.5, 1, 4.0)
    v.barre((x, 0, h - 14), (x, 0, h - 8), 4.35, GARANCE, 0.4, 1, 4.3)
    v.barre((x, 0, h - 1.6), (x, 0, h + 0.6), 5.1, TOLE, 1.0, 1, 5.4)
    v.barre((x, 0, h + 0.6), (x, 0, h + 0.9), 3.9, NUIT, 0, 1)
    v.barre((x - 6, 0, zp + 5), (x - 6, 0, h - 16), 0.7, BRONZE, 0.6, 1)      # le tuyau du sifflet
    for s in (-1, 1):
        for dx in (-16, 16):
            v.barre((x, 0, h - 16), (x + dx, s * 19, c.h), 0.2, CORDE, -0.6, 1)
    # charbon et ballots devant, canot sur ses bossoirs
    for (a, b) in ((28, -8), (28, 1), (37, -4), (30, 9)):
        ballot(v, a, b, zp, 8, 8, 6, LIN if b != 1 else OCRE)
    tonneau(v, 40, 6, zp)
    tonneau(v, 44, 1, zp)
    for s in (-1, 1):
        x0 = -58.0
        v.surface(lambda u, w: (x0 + 22 * u, s * 23.5 + 3.4 * np.sin(math.pi * u) ** 0.6 * np.cos(math.pi * w), c.h + 12 - 4.2 * np.sin(math.pi * u) ** 0.5 * np.sin(math.pi * w)), 90, 50, BLANC, None, 1)
        v.surface(lambda u, w: (x0 + 22 * u, s * 23.5 + 2.8 * np.sin(math.pi * u) ** 0.6 * (w * 2 - 1), c.h + 11.2 + 0 * u), 80, 30, BOIS, None, 1)
        for q in (3, 19):
            v.barre((x0 + q, s * 18, c.h - 1), (x0 + q, s * 23.5, c.h + 18), 0.45, TOLE, 0.6, 1)
    # deux mâts, des voiles pour économiser le charbon
    for k, (x, h, l) in enumerate(((56, 96, 48), (-52, 88, 0))):
        mat(v, x, zp, h, 1.4)
        if l:
            voile_carree(v, x, h - 14, 46, l, 7, LIN, None, serree=serree)
        voile_latine(v, x - 4, zp + 18, 34, 40, 0, LIN, serree)
        pavillon(v, x, h + 3, GARANCE if k else GUEDE, 12, 5)
        haubans(v, x, h - 14, c, 0.5 + (x - 5) / c.L, 0.5 + (x + 7) / c.L, 3)
    v.barre((L - 10, 0, 32), (L + 22, 0, 43), 1.2, BOIS, 0.2, 2, 0.7)
    v.barre((56, 0, 88), (L + 19, 0, 42), 0.24, CORDE, -0.6, 2)
    marin(v, -31, 5, zp + 16.2, 2, "tient")
    marin(v, 48, -8, zp, 0, "debout", -0.9)
    marin(v, -L + 9, 2, zp, 5, "tient")
    marin(v, 22, 12, zp, 3, "marche")
    return v


NAVIRES = {
    "barque": lambda s: barque(s),
    "marchand": lambda s: marchand(s),
    "triere": lambda s: triere(s),
    "cogue": cogue,
    "nef": nef,
    "caraque": lambda s: _trois_mats(s, False, False),
    "caraque_canons": lambda s: _trois_mats(s, False, True),
    "galion": lambda s: _trois_mats(s, True, False),
    "galion_canons": lambda s: _trois_mats(s, True, True),
    "vapeur": vapeur,
}


def angle(i):
    """Le cap numéro i : 0 vers le haut de l'écran, 4 vers la droite, 8 vers le bas."""
    return -math.pi / 2 + math.pi * i / (CAPS - 1)


# ------------------------------------------------------------------ le port
TUILE = gamme("roux_1", "roux_2", "peau_2", "roux_4", "peau_3", "peau_4")
BRIQUE = gamme("roux_2", "roux_3", "terre_3", "terre_4", "sable_1", "sable_2")
CHAUX = gamme("lin_1", "sable_1", "sable_2", "sable_3", "lin_4", "lin_4")


def _mur(vol, a, b, z0, z1, g=CHAUX, objet=1):
    """Un mur droit : soubassement de briques, enduit clair au-dessus."""
    (xa, ya), (xb, yb) = a, b
    long = math.hypot(xb - xa, yb - ya)

    def pose(z0, z1, g, decal):
        vol.surface(lambda u, v: (xa + (xb - xa) * u, ya + (yb - ya) * u, z0 + (z1 - z0) * v), int(long / 0.3) + 2, int((z1 - z0) / 0.28) + 2, g, decal, objet)
    h = z1 - z0
    pose(z0, z0 + h * 0.32, BRIQUE, lambda u, v: np.where((v * h * 0.32 % 2.6) < 0.5, -1.2, 0) + np.where(((u * long + np.floor(v * h * 0.32 / 2.6) * 3.1) % 6.2) < 0.5, -1.0, 0))
    pose(z0 + h * 0.32, z1, g, lambda u, v: np.where(np.sin(u * long * 0.9 + 7 * v) * np.sin(u * long * 0.23 + v * 9 + 1) > 0.72, -0.8, 0.0) - 0.9 * (v > 0.94))


def _ouverture(vol, x, y, l, z0, h, selon="x", dehors=-1, g=NUIT, arc=True):
    """Une baie sombre dans un mur, sous un arc de briques."""
    def poser(l, h, r, g, e, decal=0.0):
        n = int(l / 0.28) + 3
        m = int((h + l / 2) / 0.28) + 3

        def f(u, v):
            s = (u - 0.5) * l
            haut = h + (np.sqrt(np.maximum(0, (l / 2) ** 2 - s ** 2)) if arc else 0)
            z = z0 + haut * v
            return (x + s, y + dehors * e, z) if selon == "x" else (x + dehors * e, y + s, z)
        vol.surface(f, n, m, g, lambda u, v: decal + 0 * u, 2)
    poser(l + 4, h, 0, BRIQUE, 0.4, 0.5)
    poser(l, h, 0, g, 0.8)


def port():
    """L'entrepôt du port : halle au toit de tuiles, grande porte, quai de déchargement et grue à bras."""
    v = Volume()
    L, W, H = 98.0, 46.0, 34.0
    x0, x1, y0, y1 = -L / 2, L / 2, -W / 2, W / 2
    # l'aire de pavés devant la halle
    vol = v.surface
    vol(lambda a, b: (x0 - 6 + (L + 12) * a, y0 - 27 + (W + 32) * b, 0.4 + 0 * a), 340, 260, BRIQUE,
        lambda a, b: np.where((b * (W + 32) % 4.4) < 0.6, -1.3, 0) + np.where(((a * (L + 12) + np.floor(b * (W + 32) / 4.4) * 3.7) % 7.4) < 0.6, -1.1, 0) - 0.9, 1)
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        _mur(v, a, b, 0, H)
    # pignons et toit à deux pentes
    F = 17.0
    for x in (x0, x1):
        vol(lambda a, b, x=x: (x + 0 * a, (a - 0.5) * W * (1 - b), H + F * b), 150, 60, CHAUX, lambda a, b: -0.3 + 0 * a, 1)
    for s in (-1, 1):
        vol(lambda a, b: (x0 - 3 + (L + 6) * a, s * (W / 2 + 3.5) * (1 - b), H - 2.4 + (F + 3.4) * b), 330, 130, TUILE,
            lambda a, b: np.where((a * (L + 6) % 3.4) < 1.0, -1.3, 0.3) + np.where((b * 26 % 4) < 0.6, -0.8, 0), 3)
    v.barre((x0 - 3, 0, H + F + 1.2), (x1 + 3, 0, H + F + 1.2), 1.2, TUILE, 0.8, 3)
    # la grande porte, deux fenêtres, une lucarne à palan au pignon
    _ouverture(v, -4, y0, 19, 0.5, 18)
    for s in (-1, 1):                                    # vantaux ouverts
        vol(lambda a, b: (-4 + s * (9.5 + 8 * a), y0 - 0.9 - 2.4 * a, 0.5 + 21 * b), 34, 80, BOIS, lambda a, b: np.where((a * 7 % 2.4) < 0.5, -1.2, 0), 4)
    for x in (-36, 28):
        _ouverture(v, x, y0, 7.5, 13, 7)
    _ouverture(v, x1, 0, 13, 0.5, 17, "y", 1)
    _ouverture(v, x1, 0, 7, 33, 5, "y", 1)
    v.barre((x1 - 4, 0, 45), (x1 + 9, 0, 46), 0.8, BOIS, 0, 4)
    v.barre((x1 + 8, 0, 46), (x1 + 8, 0, 31), 0.3, CORDE, 0, 4)
    ballot(v, x1 + 8, 0, 26, 6, 6, 5, OCRE)
    # marchandises sur le quai
    for i, (x, y) in enumerate(((-38, -29), (-33.5, -30), (-36, -33), (-40.5, -34), (-31.5, -34))):
        amphore(v, x, y, 0.5)
    for x, y in ((14, -29), (18.5, -28.5), (23, -29), (16, -33), (20.5, -33)):
        amphore(v, x, y, 0.5)
    ballot(v, 34, -30, 0.5, 8, 7, 6, LIN)
    ballot(v, 36, -35, 0.5, 7, 6, 5, OCRE)
    ballot(v, 34.5, -30, 6.5, 6, 6, 4.5, LIN)
    # la grue à bras et sa charge
    gx, gy = 55.0, -28.0
    for a in (0.4, 2.5, 4.6):
        v.barre((gx + 7 * math.cos(a), gy + 7 * math.sin(a), 0), (gx, gy, 26), 0.9, BOIS, 0, 5)
    v.barre((gx - 11, gy + 6, 21), (gx + 15, gy - 9, 40), 1.0, BOIS, 0.2, 5, 0.7)
    v.barre((gx + 15, gy - 9, 40), (gx + 15, gy - 9, 19), 0.3, CORDE, 0, 5)
    v.barre((gx - 11, gy + 6, 21), (gx - 5, gy + 3, 3), 0.3, CORDE, 0, 5)
    ballot(v, gx + 15, gy - 9, 13, 7, 7, 6, OCRE)
    v.barre((gx - 5, gy - 3, 5), (gx - 5, gy + 7, 5), 1.7, BOIS, 0.3, 5)
    # un pavillon au faîte
    v.barre((x0 + 4, 0, H + F), (x0 + 4, 0, H + F + 20), 0.6, BOIS, 0, 2)
    pavillon(v, x0 + 4, H + F + 19, GUEDE, 14, 6)
    return v


# ------------------------------------------------------------------ images et découpes
ECRITS = []


def ecrire(img, rel):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS.append(rel)


def ranger(images, large=1500):
    """Range les images rognées par étagères ; -> planche, [[x, y, l, h, écart x, écart y]]."""
    ordre = sorted(range(len(images)), key=lambda i: -images[i][0].height)
    res, x, y, haut = [None] * len(images), 0, 0, 0
    for i in ordre:
        img, (ox, oy) = images[i]
        if x + img.width > large:
            x, y, haut = 0, y + haut + 2, 0
        res[i] = [x, y, img.width, img.height, ox, oy]
        x += img.width + 2
        haut = max(haut, img.height)
    planche = Image.new("RGBA", (max(r[0] + r[2] for r in res) + 3 & ~3, y + haut + 3 & ~3))
    for r, (img, _) in zip(res, images):
        planche.paste(img, (r[0], r[1]))
    return planche, res


def un_navire(nom):
    """Planches d'un navire, voiles au vent puis serrées."""
    d = {}
    for serree, suite in ((False, ""), (True, "_serree")):
        v = NAVIRES[nom](serree)
        vues = [v.peindre(angle(i), EPOQUES) for i in range(CAPS)]
        a_bord = [] if nom.endswith("_canons") else enumerate(EPOQUES)       # armé ou non, c'est le même équipage
        planche, d["caps" + suite] = ranger([q[0] for q in vues])
        for k, e in a_bord:                      # l'équipage, posé par-dessus selon l'époque
            gens, cases = ranger([q[k + 1] for q in vues], 600)
            d.setdefault("gens" + suite, {})[e] = cases
            ecrire(gens, "sprites/marine/equipages/%s%s_%s.png" % (nom, suite, e))
        d["planche" + suite] = "sprites/marine/%s%s.png" % (nom, suite)
        ecrire(planche, d["planche" + suite])
    return nom, d


def vignette(nom, large, haut, marge=1):
    """Le navire entier dans un petit cadre, repeint à cette taille (jamais une image réduite)."""
    global E
    avant = E
    v = NAVIRES[nom](False)
    E = 0.25
    l, h = v.peindre(angle(5))[0].size
    E = min((large - 2 * marge) / l, (haut - 2 * marge) / h) * 0.25
    while True:
        img = v.peindre(angle(5))[0]
        img = img.crop(img.getbbox())
        if img.width <= large - 2 * marge and img.height <= haut - 2 * marge:
            break
        E *= 0.98
    E = avant
    cadre = Image.new("RGBA", (large, haut))
    cadre.paste(img, ((large - img.width) // 2, haut - marge - img.height))
    return cadre


# ------------------------------------------------------------------ les tableaux de la fenêtre du port
def _bruit(l, h, pas, graine):
    """Un bruit doux, de 0 à 1."""
    r = np.random.default_rng(graine).random((h // pas[1] + 3, l // pas[0] + 3))
    y, x = np.mgrid[0:h, 0:l]
    fy, fx = y / pas[1], x / pas[0]
    iy, ix = fy.astype(int), fx.astype(int)
    ty, tx = fy - iy, fx - ix
    ty, tx = ty * ty * (3 - 2 * ty), tx * tx * (3 - 2 * tx)
    return (r[iy, ix] * (1 - tx) + r[iy, ix + 1] * tx) * (1 - ty) + (r[iy + 1, ix] * (1 - tx) + r[iy + 1, ix + 1] * tx) * ty


TRAME = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def _degrade(v, noms):
    """v de 0 à 1 -> les couleurs de la suite, fondues par une trame fine."""
    h, l = v.shape
    t = np.tile(TRAME, (h // 4 + 1, l // 4 + 1))[:h, :l]
    i = np.clip(np.floor(np.clip(v, 0, 1) * (len(noms) - 1) + t), 0, len(noms) - 1).astype(int)
    return np.array([PAL[n] for n in noms], np.uint8)[i]


def mer(l, h, graine):
    """La mer du jeu, vue d'en haut : un bleu profond, à peine nuancé, et de courtes vagues couchées."""
    n = _bruit(l, h, (90, 46), graine) * 0.6 + _bruit(l, h, (34, 15), graine + 1) * 0.4
    a = _degrade(np.clip((n - 0.3) * 1.7, 0, 1), ["eau_4", "eau_4", "eau_4", "eau_4", "eau_3"])
    rng = np.random.default_rng(graine + 2)
    for _ in range(l * h // 190):
        y, x, long = int(rng.integers(0, h)), int(rng.integers(0, l)), int(rng.integers(3, 11))
        a[y, x:x + long] = PAL["ciel_1" if rng.random() < 0.62 else "eau_1"]
        if long > 7:
            a[y - 1 if y else 0, x + 2:x + long - 3] = PAL["ciel_1"]
    return a


def rive(a, d, graine):
    """d : ce qui sépare chaque pixel du bord, positif à terre. L'eau s'éclaircit, l'écume, le sable, puis l'herbe."""
    h, l = d.shape
    b = _bruit(l, h, (13, 8), graine) + 0.5 * _bruit(l, h, (5, 3), graine + 1)
    d = d + (b - 0.75) * 9
    peu = (d <= 0) & (d > -26)
    a[peu] = _degrade(np.clip(1 + d / 26.0, 0, 1), ["eau_4", "eau_3", "eau_1", "eau_1", "eau_2"])[peu]
    t = np.random.default_rng(graine).random((h, l // 3 + 1)).repeat(3, 1)[:, :l]
    a[(np.abs(d + 9.5) < 0.9) & (t < 0.6)] = PAL["neige_ombre"]
    a[(np.abs(d + 1.2) < 1.5) & (t < 0.9)] = PAL["ciel_4"]
    sable = d > 0
    a[sable] = _degrade(np.clip(1.02 - d / 34 + (b - 0.75) * 0.5, 0, 1), ["terre_4", "sable_1", "sable_2", "sable_3"])[sable]
    a[(d > 0) & (d < 2.4)] = PAL["terre_3"]                   # le sable mouillé
    herbe = d > 40 + (b - 0.75) * 26
    a[herbe] = _degrade(np.clip(b - 0.2, 0, 1), ["vegetation_2", "vegetation_3", "vegetation_4", "vegetation_3"])[herbe]
    return a


def _a_l_eau(fond, vol, cap, x, y, e, vitesse=1.0, graine=1):
    """Pose un navire dans l'eau, son milieu en (x, y) : ce qu'on devine sous la surface, l'écume le long de la
    coque, le sillage s'il avance. -> le tableau, et l'équipage de chaque époque sur un fond vide."""
    global E
    avant, E = E, e
    c, s = math.cos(cap), math.sin(cap)
    h, l = fond.shape[:2]
    a = fond
    rng = np.random.default_rng(graine)

    def point(px, py):                                         # un point de l'eau, compté depuis le navire
        return int(round(x + (px * c + py * s) * e)), int(round(y + (px * s - py * c) * KY * e))

    def poser(p, nom, long=1):
        if 0 <= p[1] < h and p[0] + long > 0 and p[0] < l:
            a[p[1], max(0, p[0]):p[0] + long] = PAL[nom]
    coque = getattr(vol, "coque", None)
    if coque is not None:
        L = coque.L
        u, v = np.meshgrid(np.linspace(0.0, 1.0, 500), np.linspace(-1, 1, 260), indexing="ij")
        w = coque.large(u) * 0.97
        for dy, noms in ((7.0, ("eau_4", "guede_1")), (3.6, ("guede_1", "guede_1"))):       # le fond de la coque, sous l'eau
            X, Y = (u - 0.5) * L * 0.9, v * w
            px = np.round(x + (X * c + Y * s) * e).astype(int)
            py = np.round(y + ((X * s - Y * c) * KY + dy) * e).astype(int)
            ok = (px >= 0) & (py >= 0) & (px < l) & (py < h)
            px, py = px[ok], py[ok]
            m = TRAME[py % 4, px % 4] < 0.55
            a[py[m], px[m]] = PAL[noms[1]]
            a[py[~m], px[~m]] = PAL[noms[0]]
        if vitesse > 0:                                        # la proue ouvre l'eau, la poupe la laisse blanche
            for i in range(int(L * 5 * vitesse)):
                k = rng.random() ** 1.3
                cote = 1 if i % 2 else -1
                q = L * 0.47 - k * L * 1.15
                bord = float(coque.large(np.array(min(1.0, max(0.0, 0.5 + q / L))))) if q > -L / 2 else 0.0
                r_ = max(bord + 1.5, 2 + k * coque.B * 1.02) + rng.normal(0, 0.9)
                poser(point(q, cote * r_), "neige_ombre" if rng.random() > k + 0.15 else "eau_2" if k < 0.75 else "eau_1", 2 + int(rng.random() * 3 * e))
            for i in range(int(L * 7 * vitesse)):
                k = rng.random() ** 1.5
                p = point(-L * 0.45 - k * L * 0.6, rng.normal(0, 0.45) * coque.B * (0.42 + k * 0.4))
                poser(p, "ciel_4" if rng.random() > k * 2.2 + 0.25 else "neige_ombre" if k < 0.4 else "eau_2" if k < 0.7 else "eau_1", 1 + int(rng.random() * 4 * e))
    f = Image.fromarray(np.dstack([a, np.full((h, l), 255, np.uint8)]), "RGBA")
    vues = vol.peindre(cap, EPOQUES)
    calques = []
    for img, (ox, oy) in vues:
        k = Image.new("RGBA", (l, h))
        k.paste(img, (x + ox, y + oy))
        calques.append(k)
    f.alpha_composite(calques[0])
    E = avant
    return np.array(f)[..., :3], calques


def tableau_navire(nom, l=192, h=120):
    """Le navire en mer, vu comme dans le jeu : l'image de sa carte dans la fenêtre du port."""
    global E
    v, cap = NAVIRES[nom](False), angle(5)
    avant, E = E, 1.0
    ref, (ox, oy) = v.peindre(cap)
    E = avant
    e = min((l - 14) / ref.width, (h - 10) / ref.height, 1.5)
    x, y = int(l / 2 - (ox + ref.width / 2) * e), int(h / 2 - (oy + ref.height / 2) * e)
    graine = sum(map(ord, nom.replace("_canons", "")))
    return _a_l_eau(mer(l, h, graine), v, cap, x, y, e, 1.0, graine)


def ponton(long=150):
    """Un ponton de planches sur ses pieux, en long."""
    v = Volume()
    v.boite(0, long, -8, 8, 4, 6, BOIS, 0.2, 1, PONT)
    for k in range(int(long / 3)):                             # les planches, en travers
        v.boite(k * 3.0, k * 3.0 + 0.5, -8, 8, 6, 6.2, BOIS_SOMBRE, 0.0, 1)
    for k in np.arange(4, long, 24):
        for s in (-1, 1):
            v.barre((k, s * 8.4, -1), (k, s * 8.4, 11), 1.3, BOIS, 0.3, 1)
    tonneau(v, long - 12, 3, 6)
    ballot(v, long - 40, -2, 6)
    return v


def tableau_port(l=612, h=140):
    """Le port vu d'en haut : la grève, l'entrepôt, le ponton et la flotte dans l'eau. Le titre s'écrit en haut au
    milieu, les marins et la pêche sur une bande au bas (les 36 derniers pixels)."""
    a = mer(l, h, 77)
    y, x = np.mgrid[0:h, 0:l]
    a = rive(a, 176 - x - (y - 30) * 0.32 + 16 * np.sin(y / 26.0), 5)
    calques = [Image.new("RGBA", (l, h)) for _ in EPOQUES]
    f = [a]

    def poser(vol, cap, px, py, e, vitesse, graine):
        f[0], c = _a_l_eau(f[0], vol, cap, px, py, e, vitesse, graine)
        for i, k in enumerate(calques):
            k.paste(Image.new("RGBA", (l, h)), (0, 0), c[0].getchannel("A"))          # ce navire cache ceux de derrière
            k.alpha_composite(c[i + 1])
    poser(NAVIRES["barque"](False), angle(3), 226, 56, 0.72, 0.8, 3)
    poser(NAVIRES["triere"](False), math.radians(14), 540, 58, 0.62, 0.8, 8)
    poser(NAVIRES["marchand"](True), math.radians(4), 424, 76, 0.7, 0.0, 4)
    poser(ponton(170), math.radians(4), 150, 80, 0.8, 0.0, 5)
    poser(NAVIRES["barque"](True), math.radians(8), 330, 98, 0.76, 0.0, 7)
    img = Image.fromarray(np.dstack([f[0], np.full((h, l), 255, np.uint8)]), "RGBA")
    maison = _a_l_echelle(port(), math.radians(-27), 0.82)
    img.alpha_composite(maison, (22, 103 - maison.height))
    return img, calques


def _a_l_echelle(vol, cap, e):
    global E
    avant, E = E, e
    img = vol.peindre(cap)[0]
    E = avant
    return img.crop(img.getbbox())


def tableaux():
    """Les images de la fenêtre du port, et leurs équipages à part, un par époque."""
    for nom in NAVIRES:
        a, calques = tableau_navire(nom)
        ecrire(Image.fromarray(a, "RGB").convert("RGBA"), "ui/marine/grand_%s.png" % nom)
        for e, k in zip(EPOQUES, calques[1:]):
            ecrire(k, "ui/marine/gens/grand_%s_%s.png" % (nom, e))
    img, calques = tableau_port()
    ecrire(img, "ui/marine/tableau_port.png")
    for e, k in zip(EPOQUES, calques):
        ecrire(k, "ui/marine/gens/tableau_port_%s.png" % e)


def ic_ancre(t):
    """Une ancre de fer, son jas de bois et un bout de cordage."""
    t.poser(t.tige((24, 13), (24, 41), r=2.5, r1=3.1), "gris", 2.4, matiere=F.martele)
    t.poser(t.tige((6.5, 29.5), (9.5, 36.5), (16, 41.6), (24, 43.4), (32, 41.6), (38.5, 36.5), (41.5, 29.5), r=2.5), "gris", 2.3, matiere=F.martele)
    for s in (-1, 1):
        q = lambda x, y: (24 + s * x, y)
        t.poser(t.poly([q(18.4, 23), q(22.6, 34.4), q(17, 32.6), q(11.4, 33.6)]), "gris", 2.4, 0.1, matiere=F.martele)
    t.poser(t.rect(9, 14, 39, 19), "bois_clair", 2.2, matiere=F.fibres(0))
    for x in (13, 33.4):
        t.poser(t.rect(x, 13.2, x + 2, 19.8), "gris", 1, 0.06, trait=0.5)
    t.poser(t.disque(24, 7.4, 5.4) & ~t.disque(24, 7.4, 2.6), "gris", 1.6, 0.12)
    t.poser(t.tige((27, 9), (32, 10.6), (34.6, 23), (31, 27.6), (27, 31), (21, 32.6), r=1.3), "lin", 1.2, 0.06, matiere=F.fibres(35, 1.6))


def ic_canon(t):
    """Un canon de bord sur son affût à quatre roues, et ses boulets."""
    t.poser(t.poly([(5, 30), (31, 27), (33, 39), (5, 39)]), "bois", 2.4, 0.12, matiere=F.fibres(0))
    t.poser(t.poly([(5, 24), (11, 24), (12, 31), (5, 32)]), "bois", 1.6, 0.18, matiere=F.fibres(0))
    for x in (10.4, 27.6):
        t.poser(t.disque(x, 40, 5), "bois_clair", 1.8, 0.04)
        t.poser(t.disque(x, 40, 1.7), "gris", 1.2, 0.1, trait=0.4)
    t.poser(t.poly([(8, 20), (40, 10), (43, 18), (11, 33)]), "bronze", 6, 0.02, matiere=F.martele)
    t.poser(t.disque(8.6, 26.6, 6.6, 6.8), "bronze", 5, 0.02, matiere=F.martele)
    t.poser(t.disque(2.9, 28.8, 2.3), "bronze", 2, 0.1)
    for x, y, h in ((17.4, 23.5, 6.8), (30, 18, 5.6)):
        t.poser(t.tige((x - 2, y - h), (x + 2.4, y + h * .9), r=1.2), "bronze", 1.1, 0.2, trait=0.4)
    t.poser(t.disque(41.8, 14, 3.1, 5.6, -20), "bronze", 1.4, 0.16)
    t.aplat(t.disque(42.4, 14, 1.7, 3.6, -20), "nuit_1")
    for x, y in ((37, 41.6), (43, 41.6), (40, 36.8)):
        t.poser(t.disque(x, y, 3.4), "gris", 3.2, -0.12)


def ic_poissons(t):
    """La pêche du jour : trois poissons dans une corbeille d'osier."""
    for cx, cy, a, ton in ((25, 10, 14, 0), (18, 16, 197, 0.05), (28, 21, -12, 0.12)):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        q = lambda u, v: (cx + u * c - v * s, cy + u * s + v * c)
        t.poser(t.poly([q(-9, 0), q(-16, -5), q(-14, 0), q(-16, 5)]), "eau", 1.4, ton)
        t.poser(t.disque(cx, cy, 13, 5, a), "eau", 4.2, ton + 0.04, matiere=lambda x, y: np.where(np.mod(x * 1.3 + y * .7, 2.4) < .7, -.07, .02))
        t.aplat(t.tige(q(6.4, -3.6), q(5.4, 0), q(6.4, 3.6), r=0.42), "guede_1")
        t.aplat(t.disque(*q(9, -1.4), 1.3), "lin_4")
        t.aplat(t.disque(*q(9.2, -1.4), 0.7), "nuit_1")
    t.poser(t.poly([(4, 25), (44, 25), (39, 45), (9, 45)]), "bois_clair", 5, 0.04, matiere=F.osier)
    t.poser(t.tige((4, 25.4), (24, 27), (44, 25.4), r=2.3), "bois_clair", 1.9, 0.14, matiere=F.fibres(35, 2.6))


ICONES = {"ancre": ic_ancre, "canon": ic_canon, "poissons": ic_poissons}


# les palettes dont ces images ont les couleurs : l'âge, et celles des gens qu'on y voit
PALETTES = ("antiquite", "antiquite_pixellab", "prehistoire_pixellab", "apparence", "tenues_epoque", "equipages")


def declarer(rels):
    """Déclare ces images aux palettes (tests/test_assets.gd). « equipages » : les teintures que portent les gens."""
    f = os.path.join(RACINE, "data/palettes/equipages.json")
    if not os.path.exists(f):
        with open(os.path.join(RACINE, "data/tenues_epoque.json"), encoding="utf-8") as g:
            teintures = json.load(g)["teintures"]
        d = {"age": "antiquite", "famille": "equipages",
             "note": "Teintures des habits (data/tenues_epoque.json) déjà posées sur les gens peints à bord des navires (outils/assets_marine.py).",
             "couleurs": {"%s_%s_%d" % (t, p, i): c for t in sorted({t for _, t in EQUIPAGE}) for p in ("etoffe", "seconde") for i, c in enumerate(teintures[t][p])},
             "assets": []}
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    for nom in PALETTES:
        f = os.path.join(RACINE, "data/palettes/%s.json" % nom)
        with open(f, encoding="utf-8") as g:
            texte = g.read()
        d = json.loads(texte)
        neufs = sorted(set(rels) - set(d["assets"]))
        if neufs:
            d["assets"] += neufs
            with open(f, "w", encoding="utf-8") as sortie:
                sortie.write(json.dumps(d, ensure_ascii=False, indent=len(texte.split("\n")[1]) - len(texte.split("\n")[1].lstrip())) + "\n")


def main():
    from multiprocessing import Pool
    for nom, f in ICONES.items():                # 48 pixels pour 24 unités, « _petit » pour 16
        for cote, suffixe in ((48, ""), (32, "_petit")):
            t = F.Icone(cote)
            f(t)
            ecrire(t.rendre(), "ui/marine/%s%s.png" % (nom, suffixe))
    tableaux()
    for nom in NAVIRES:
        if not nom.endswith("_canons"):
            ecrire(vignette(nom, 64, 64), "ui/marine/%s.png" % nom)
    with Pool() as p:
        planches = dict(p.map(un_navire, NAVIRES, chunksize=1))
    for d in planches.values():
        ECRITS.extend([d["planche"], d["planche_serree"]])
    ECRITS.extend("sprites/marine/equipages/%s%s_%s.png" % (n, s, e) for n in NAVIRES if not n.endswith("_canons") for s in ("", "_serree") for e in EPOQUES)
    img, _ = port().peindre(math.radians(-27))
    img = img.crop(img.getbbox())
    cadre = Image.new("RGBA", (img.width + 3 & ~3, img.height + 3 & ~3))      # le pied du dessin au bas du cadre
    cadre.paste(img, ((cadre.width - img.width) // 2, cadre.height - img.height))
    ecrire(cadre, "sprites/marine/port.png")
    print("port :", cadre.size)
    with open(os.path.join(RACINE, "data/marine_planches.json"), "w", encoding="utf-8") as f:
        f.write('{\n  "note": "Généré par outils/assets_marine.py : %d caps de chaque navire, du haut de l\'écran au bas par la droite, [x, y, largeur, hauteur, écart x, écart y] en pixels fins ; les autres caps sont leur miroir.",\n  "navires": {\n' % CAPS)
        f.write(",\n".join("    %s: %s" % (json.dumps(n), json.dumps(planches[n])) for n in NAVIRES))
        f.write("\n  }\n}\n")
    declarer(ECRITS)
    print(len(set(ECRITS)), "images")


def apercu(noms, sortie):
    lignes = []
    for nom in noms:
        for serree in (False, True):
            v = NAVIRES[nom](serree)
            ims = [v.peindre(angle(i))[0] for i in ((4, 6, 2, 8, 0) if not serree else (5,))]
            lignes.append(ims)
    W = max(sum(i.width + 10 for i in l) for l in lignes)
    H = sum(max(i.height for i in l) + 10 for l in lignes)
    f = Image.new("RGBA", (W, H), PAL["eau_1"] + (255,))
    y = 0
    for l in lignes:
        x = 0
        for i in l:
            f.alpha_composite(i, (x, y))
            x += i.width + 10
        y += max(i.height for i in l) + 10
    f.save(sortie)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "apercu":
        apercu(sys.argv[3:] or list(NAVIRES), sys.argv[2])
    else:
        main()
