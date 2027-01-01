#!/usr/bin/env python3
"""L'ère moderne (docs/moderne.md) : immeubles de béton armé, centrale électrique, fonderie d'aluminium,
aérodrome, antenne, usine d'engrais, laboratoire, hangar à tracteurs, réverbère, et les objets posés sur la
peau de l'atelier (minerais, câble, béton, moteur, aluminium).

Même moteur que outils/assets_age_bronze.py (vue isométrique, lumière d'en haut à gauche), dessiné tout de
suite à la taille du jeu. Palette : data/palettes/moderne.json et celle de la préhistoire, rien d'autre.
Une fenêtre éclairée la nuit entre dans un second dessin, « <nom>_nuit.png », posé par-dessus quand le
courant arrive (scripts/courant.gd).

Usage : python3 outils/assets_moderne.py [--planche sortie.png]
puis dessins_objets.py, assets_chantiers.py et emprises.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import assets_age_bronze as B
from assets_age_bronze import AQ, ASSETS, RACINE, Iso, _bruit, briques, uni
from assets_maisons_medievales import pente_u, pente_v, pignon_d, pignon_g, plan_d, plan_g
from dessins_objets import OMBRE, piece

DOSSIER = "sprites/moderne"
FICHIER = os.path.join(RACINE, "data", "palettes", "moderne.json")
_p = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8"))
C = {n: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for n, h in
     list(_p["couleurs"].items()) + list(json.load(open(FICHIER, encoding="utf-8"))["couleurs"].items())}
_t = np.array([c for n, c in C.items() if n not in _p["reservees_feu"] and c != OMBRE])
PALETTE = (_t, AQ.lab(_t))
BETON, CLAIR, CALCAIRE = C["beton_4"], C["beton_6"], C["calcaire_3"]


# ------------------------------------------------------------------ matières
def beton(teinte=BETON, g=3, coffrage=15):
    """Béton coulé : bandes de coffrage à peine visibles, coulures sous les arêtes."""
    t = np.array(teinte, float)

    def f(u, z):
        c = t * (0.95 + 0.09 * _bruit(np.floor(u / 2), np.floor(z / 2), g))[..., None]
        c = np.where(((z % coffrage) < 1)[..., None], c * 0.93, c)
        coulure = _bruit(np.floor(u / 2), z * 0 + 5, g + 1) > 0.9
        return np.where((coulure & ((z % 34) > 14))[..., None], c * 0.91, c)
    return f


def tole(teinte, g=5, onde=4):
    t = np.array(teinte, float)

    def f(u, z):
        c = t * np.where((u % onde) < onde / 2, 1.06, 0.88)[..., None]
        rouille = nd.gaussian_filter(_bruit(u, z, g), 2.2)
        c = np.where((rouille > np.quantile(rouille, 0.96))[..., None], np.array(C["cuivre_2"], float), c)
        return c * (0.96 + 0.08 * _bruit(u, np.floor(z / 3), g + 1))[..., None]
    return f


def gravier(u, v):
    return np.array(C["beton_3"], float) * (0.82 + 0.34 * _bruit(u, v, 17))[..., None]


def vitre(larg, haut, montant=C["acier_2"], pas=(5, 7)):
    """Verre qui reflète le ciel en biais, petits bois."""
    def f(u, z):
        k = u + (haut - z) * 0.6
        c = np.where((k < larg * 0.55)[..., None], np.array(C["verre_4"], float), np.array(C["verre_2"], float))
        c = np.where((k > larg * 1.05)[..., None], np.array(C["verre_1"], float), c)
        return np.where((((u % pas[0]) < 1) | ((z % pas[1]) < 1))[..., None], np.array(montant, float), c)
    return f


USINE = briques(C["usine_4"], 61, 4, 7)


# ------------------------------------------------------------------ formes
class Toile(Iso):
    """La toile et ce qui s'y allume la nuit."""

    def __init__(self, w, h, U, V, bas=6):
        super().__init__(w, h, w // 2 + (V - U) // 2, h - bas - (U + V) // 2)
        self.nuit = np.zeros((h, w), bool)
        self.rng = np.random.default_rng(w * 31 + h)

    def _poser(self, m, couleur, trait=True):
        super()._poser(m, couleur, trait)
        self.nuit &= ~m                    # ce qui passe devant cache la lampe

    def baie(self, face, plan, a, z, larg, haut, cadre=C["beton_6"], allumee=0.5, pas=(5, 7), appui=True):
        p = (lambda *k: self.gauche(plan, *k)) if face == "g" else (lambda *k: self.droite(plan, *k))
        p(a - 1, a + larg + 1, z - 1, z + haut + 1, uni(cadre))
        p(a, a + larg, z, z + haut, vitre(larg, haut, pas=pas))
        m = self.piece == self.n
        if appui:
            p(a - 2, a + larg + 2, z - 3, z - 1, uni([min(255, c * 1.1) for c in cadre]))
        if self.rng.random() < allumee:
            self.nuit |= m
        return m

    def cylindre(self, u, v, r, z0, z1, peindre, haut=None):
        """Cuve ou cheminée ronde ; r en unités du plan."""
        x0, y0 = self.cx + u - v, self.cy + (u + v) / 2
        rx, ry = r * 1.414, r * 0.707
        k = (self.x - x0) / rx
        bord = ry * np.sqrt(np.clip(1 - k * k, 0, 1))
        m = (np.abs(k) < 1) & (self.y <= y0 - z0 + bord) & (self.y > y0 - z1 + bord)
        z = y0 + bord - self.y
        lum = 0.62 + 0.55 * np.sqrt(np.clip(1 - (k + 0.35) ** 2 / 1.9, 0, 1)) - 0.18 * (k > 0.55)
        self._poser(m, peindre(np.arcsin(np.clip(k, -1, 1)) * r * 1.4 + 90, z - z0) * lum[..., None])
        d = (np.abs(k) < 1) & (np.abs(self.y - (y0 - z1)) <= bord)
        if haut is not None:
            self._poser(d, np.array(haut, float) * (0.94 + 0.1 * _bruit(self.x, self.y, 4))[..., None])

    def dome(self, u, v, r, z, h, peindre):
        x0, y0 = self.cx + u - v, self.cy + (u + v) / 2 - z
        rx, ry = r * 1.414, r * 0.707
        k = (self.x - x0) / rx
        s = np.sqrt(np.clip(1 - k * k, 0, 1))
        m = (np.abs(k) < 1) & (self.y > y0 - h * s) & (self.y <= y0 + ry * s)
        lum = 1.08 - 0.42 * np.clip(k * 0.7 + (self.y - y0 + h) / (h + ry) * 0.6, 0, 1)
        self._poser(m, peindre(self.x, self.y) * lum[..., None])

    def trait(self, a, b, teinte, e=1.0):
        """Un fer, d'un point (u, v, z) à un autre."""
        (x0, y0), (x1, y1) = (((self.cx + u - v), self.cy + (u + v) / 2 - z) for u, v, z in (a, b))
        dx, dy = x1 - x0, y1 - y0
        k = np.clip(((self.x - x0) * dx + (self.y - y0) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
        self._poser(np.hypot(self.x - x0 - k * dx, self.y - y0 - k * dy) < e, np.array(teinte, float), trait=False)

    def porte(self, v, u, larg, haut, teinte, cadre=C["calcaire_4"]):
        self.gauche(v, u - 2, u + larg + 2, 0, haut + 3, uni(cadre))
        self.gauche(v, u, u + larg, 0, haut, B.planches(teinte, 9, max(4, larg // 2)))
        self.gauche(v, u + 2, u + larg - 2, haut * 0.5, haut - 3, vitre(larg - 4, haut * 0.5, pas=(6, 40)))
        self.nuit |= self.piece == self.n

    def image(self):
        avant, B.PALETTE = B.PALETTE, PALETTE
        try:
            return super().image()
        finally:
            B.PALETTE = avant

    def lampes(self):
        """Les fenêtres allumées seules : cœur clair, bords plus chauds."""
        a = np.zeros((self.h, self.w, 4), np.uint8)
        a[self.nuit] = C["lampe_1"] + (255,)
        a[nd.binary_erosion(self.nuit)] = C["lampe_2"] + (255,)
        a[self.nuit & ((self.x.astype(int) + self.y.astype(int) // 2) % 6 == 0)] = C["laiton_3"] + (255,)
        return Image.fromarray(a, "RGBA")


# ------------------------------------------------------------------ immeubles
def immeuble(U=76, V=62, etages=5, mur=CLAIR, style="deco", rdc="boutique", store=C["email_3"], g=1, fen=3, cote=2, reservoir=False, balcons=False):
    """Un immeuble de béton armé, sur le terrain d'une maison : même pied, des étages en plus."""
    t = Toile(200, 284, U, V)
    R, E = 49, 28                                       # hauteurs du rez-de-chaussée et d'un étage
    H = R + E * etages
    matiere = briques(mur, 40 + g, 4, 8) if style == "brique" else beton(mur, 30 + g)
    clair = C["calcaire_4"] if style != "moderne" else C["beton_6"]
    t.boite(-2, U + 2, -2, V + 2, 0, 3, uni(C["beton_3"]), uni(C["beton_4"]))
    t.boite(0, U, 0, V, 3, H, matiere, gravier)
    socle = uni(C["calcaire_3"], 9 + g)
    t.gauche(V, 0, U, 3, R - 4, socle)
    t.droite(U, 0, V, 3, R - 4, socle)
    # étages
    pas, pc = U / fen, V / cote
    for n in range(etages):
        z = R + n * E
        if style == "moderne":                         # fenêtres en bandeau
            m = t.baie("g", V, 5, z + 8, U - 10, 14, C["beton_5"], 0, (8, 30))
            m2 = t.baie("d", U, 5, z + 8, V - 10, 14, C["beton_5"], 0, (8, 30))
            u, _ = plan_g(t, V)
            v, _ = plan_d(t, U)
            for i in range(fen):
                if t.rng.random() < 0.6:
                    t.nuit |= m & (u >= 5 + i * (U - 10) / fen) & (u < 5 + (i + 1) * (U - 10) / fen) & (t.op)
            for i in range(cote):
                if t.rng.random() < 0.5:
                    t.nuit |= m2 & (v >= 5 + i * (V - 10) / cote) & (v < 5 + (i + 1) * (V - 10) / cote)
        else:
            for i in range(fen):
                t.baie("g", V, i * pas + pas / 2 - 5, z + 6, 10, 17, clair, 0.55)
            for i in range(cote):
                t.baie("d", U, i * pc + pc / 2 - 5, z + 6, 10, 17, clair, 0.45)
        if style == "deco" and n < etages - 1:
            t.gauche(V, 0, U, z + E - 2, z + E, uni([c * 0.86 for c in mur]))
        if balcons and n % 2 == 0:
            a = pas * (fen // 2) + 3
            t.boite(a, a + pas - 6, V, V + 7, z + 1, z + 3, uni(C["beton_4"]), uni(C["beton_5"]))
            t.gauche(V + 7, a, a + pas - 6, z + 3, z + 13, lambda u, zz: np.where((((u % 3) < 1) | (zz > 8.5))[..., None], np.array(C["acier_2"], float), np.array(mur, float) * 0.72))
    # travée centrale et couronnement
    if style == "deco":
        for a in (1, U / 2 - 1.5 if fen % 2 == 0 else pas + 0.5, U - 4):
            t.gauche(V, a, a + 3, R, H + 5, uni([min(255, c * 1.06) for c in mur]))
        t.boite(U * 0.24, U * 0.76, V * 0.2, V, H, H + 14, matiere, gravier)
        t.boite(U * 0.36, U * 0.64, V * 0.35, V, H + 14, H + 23, matiere, uni(clair))
        t.gauche(V, U / 2 - 5, U / 2 + 5, H + 1, H + 11, lambda u, z: np.where((np.abs(np.arctan2(u - 5, z + 1) * 6) % 2 < 1)[..., None], np.array(C["laiton_4"], float), np.array(C["laiton_2"], float)))
    else:
        # acrotère : on voit le toit derrière son rebord
        t.dessus(0, U, 0, V, H + 5, uni(clair))
        t.dessus(4, U - 4, 4, V - 4, H + 4, gravier)
        t.gauche(V, 0, U, H - 1, H + 5, uni(clair))
        t.droite(U, 0, V, H - 1, H + 5, uni(clair))
        t.boite(U * 0.12, U * 0.42, V * 0.12, V * 0.45, H + 4, H + 19, matiere, uni(C["beton_4"]))
    if reservoir:                                      # château d'eau en bois sur le toit
        u, v = U * 0.66, V * 0.5
        for du, dv in ((-6, -6), (6, -6), (-6, 6), (6, 6)):
            t.trait((u + du, v + dv, H + 4), (u + du, v + dv, H + 15), C["acier_2"], 1.2)
        t.cylindre(u, v, 9, H + 14, H + 30, B.planches(C["peau_4"], 4, 4))
        t.dome(u, v, 10, H + 30, 9, uni(C["acier_3"]))
    # rez-de-chaussée
    p0 = U - 21 if rdc == "boutique" else U / 2 - 8
    t.porte(V, p0, 16, 40, C["email_2"] if g % 2 else C["signal_1"])
    if rdc == "boutique":
        t.baie("g", V, 6, 9, U - 38, 25, C["laiton_2"], 1.0, (14, 40), False)
        raye = B.rayures(C["calcaire_4"], store, 5)
        pente_v(t, V, 11, 4, U - 28, 45, 8, raye, 1.0)
    else:
        for a in (7, U - 18):
            t.baie("g", V, a, 15, 11, 19, clair, 0.7)
        t.boite(p0 - 5, p0 + 21, V, V + 9, 43, 46, uni(C["beton_4"]), uni(C["beton_5"]))
    for i in range(cote):
        t.baie("d", U, i * pc + pc / 2 - 5, 15, 10, 19, clair, 0.5)
    t.gauche(V + 6, p0 - 3, p0 + 19, 0, 2, uni(C["beton_4"]))
    t.dessus(p0 - 3, p0 + 19, V + 2, V + 6, 2, uni(C["beton_5"]))
    return t


# ------------------------------------------------------------------ grands bâtiments
def cheminee(t, u, v, r, z0, z1, bandes=None):
    mat = briques(C["usine_4"], 71, 4, 6)

    def f(a, z):
        c = mat(a, z)
        if bandes:
            haut = z > (z1 - z0) - 34
            c = np.where((haut & (np.floor(z / 9) % 2 == 0))[..., None], np.array(bandes, float), c)
        return np.where((z > (z1 - z0) - 5)[..., None], np.array(C["calcaire_2"], float), c)
    t.cylindre(u, v, r, z0, z1, f, C["acier_1"])


def centrale():
    """Halle des turbines aux grandes verrières, chaufferie, deux cheminées, isolateurs et départ de lignes."""
    U, V, H = 138, 84, 74
    t = Toile(256, 316, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 4, uni(C["beton_3"]), uni(C["beton_4"]))
    cheminee(t, 24, 16, 9, 60, 212, C["calcaire_4"])
    cheminee(t, 66, 16, 9, 60, 196, C["calcaire_4"])
    t.boite(0, U, 0, V, 4, H, USINE, gravier)
    t.dessus(0, U, 0, V, H + 5, uni(C["calcaire_3"]))
    t.dessus(5, U - 5, 5, V - 5, H + 4, gravier)
    t.gauche(V, 0, U, H - 3, H + 5, uni(C["calcaire_3"]))
    t.droite(U, 0, V, H - 3, H + 5, uni(C["calcaire_3"]))
    # lanterneau de verre
    t.boite(20, U - 18, 34, 60, H + 4, H + 14, vitre(100, 10, pas=(7, 20)), uni(C["acier_4"]))
    t.nuit |= (t.piece == t.n) | (t.piece == t.n - 1)
    for i in range(4):                                 # verrières entre des piliers de brique
        a = 8 + i * 26
        t.baie("g", V, a, 20, 16, 42, C["calcaire_3"], 1.0, (5, 8))
        t.gauche(V, a + 19, a + 23, 4, H + 2, briques(C["usine_3"], 63, 4, 7))
    t.porte(V, 114, 17, 43, C["email_2"])
    for a in (10, 36, 60):
        t.baie("d", U, a, 22, 14, 40, C["calcaire_3"], 1.0, (5, 8))
    # transformateurs et isolateurs, à droite
    for v in (18, 44):
        t.boite(U + 4, U + 18, v, v + 16, 0, 18, tole(C["email_3"], 5, 3), uni(C["email_4"]))
        for k in (3, 9, 14):
            t.cylindre(U + 11, v + k, 1.6, 18, 29, lambda u, z: np.where(((z % 3) < 1.5)[..., None], np.array(C["calcaire_4"], float), np.array(C["cuivre_2"], float)), C["laiton_3"])
    for a, b in ((21, 14), (27, 14)):
        t.trait((U + 11, a, 29), (U - 4, a, H + 18), C["acier_1"], 0.8)
    t.trait((U - 4, 16, H + 4), (U - 4, 16, H + 24), C["acier_2"], 1.4)
    t.trait((U - 4, 34, H + 4), (U - 4, 34, H + 24), C["acier_2"], 1.4)
    t.trait((U - 4, 12, H + 20), (U - 4, 38, H + 20), C["acier_2"], 1.4)
    return t


def accumulateurs():
    """Salle des accumulateurs : par trois grandes baies, les étagères de bacs de verre, leurs plaques de plomb dans l'acide ;
    aérateurs sur le toit, barres de cuivre qui sortent vers la ligne."""
    U, V, H = 118, 56, 56
    t = Toile(212, 196, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 5, uni(C["beton_3"]), uni(C["beton_4"]))
    t.boite(0, U, 0, V, 5, H, USINE, gravier)
    t.dessus(0, U, 0, V, H + 5, uni(C["calcaire_3"]))
    t.dessus(5, U - 5, 5, V - 5, H + 4, gravier)
    t.gauche(V, 0, U, H - 3, H + 5, uni(C["calcaire_3"]))
    t.droite(U, 0, V, H - 3, H + 5, uni(C["calcaire_3"]))

    ombre = [None]

    def bacs(u, z):
        """Deux étagères : bois verni, bacs de verre, plaques, pont de plomb d'un bac à l'autre."""
        a, h = u % 9, z % 19
        c = np.where((h < 2)[..., None], np.array(C["calcaire_2"], float), np.array(C["verre_1"], float))
        bac = (h >= 2) & (h < 14) & (a >= 1)
        c = np.where(bac[..., None], np.array(C["verre_4"], float), c)
        dedans = (h >= 3) & (h < 12) & (a >= 2) & (a < 8)
        c = np.where(dedans[..., None], np.array(C["verre_3"], float), c)
        plaque = (h >= 3) & (h < 11) & (a >= 2) & (a < 8) & (a.astype(int) % 2 == 0)
        c = np.where(plaque[..., None], np.array(C["acier_2"], float), c)
        pont = (h >= 14) & (h < 15.5) & ((a < 3) | (a > 6))
        ombre[0] = plaque | pont | (h < 2)             # la nuit, les plaques se découpent sur la lampe
        return np.where(pont[..., None], np.array(C["laiton_3"], float), c)
    for i in range(3):                                 # les baies, entre des piliers de brique
        a = 6 + i * 37
        t.gauche(V, a - 1, a + 33, 8, 48, uni(C["calcaire_3"]))
        t.gauche(V, a + 1, a + 31, 10, 46, bacs)
        t.nuit |= (t.piece == t.n) & ~ombre[0]
        t.gauche(V, a - 2, a + 34, 6, 9, uni(C["calcaire_4"]))
        t.gauche(V, a + 15, a + 16.5, 10, 46, uni(C["acier_2"]))
        t.nuit &= ~(t.piece == t.n)
    t.droite(U, 6, 24, 5, 40, uni(C["calcaire_4"]))
    t.droite(U, 8, 22, 5, 37, B.planches(C["email_2"], 9, 7))
    t.baie("d", U, 32, 20, 16, 22, C["calcaire_3"], 1.0, (5, 8))
    for u in (22, 58, 94):                             # le gaz des bacs s'échappe par le toit
        t.cylindre(u, 26, 5, H + 4, H + 14, tole(C["acier_4"], 5, 3), C["acier_2"])
        t.dome(u, 26, 7.5, H + 15, 5, lambda u_, v_: np.broadcast_to(np.array(C["acier_5"], float), u_.shape + (3,)))
    t.boite(U + 4, U + 17, 30, 50, 0, 16, tole(C["email_3"], 5, 3), uni(C["email_4"]))
    for v in (34, 40, 46):
        t.cylindre(U + 10, v, 1.6, 16, 27, lambda u, z: np.where(((z % 3) < 1.5)[..., None], np.array(C["calcaire_4"], float), np.array(C["cuivre_2"], float)), C["laiton_3"])
        t.trait((U + 10, v, 27), (U - 1, v, 46), C["cuivre_3"], 0.9)
    return t


def fonderie():
    """Fonderie d'aluminium : toits en dents de scie, cuves, lingots empilés."""
    U, V, H = 132, 82, 48
    t = Toile(236, 240, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 4, uni(C["beton_3"]), uni(C["beton_4"]))
    cheminee(t, 14, 14, 7, 40, 124)
    t.boite(0, U, 0, V, 4, H, beton(C["calcaire_3"], 8), gravier)
    n = 4
    for i in range(n):                                 # le vitrage regarde vers la droite, la pente vers le fond
        u0, u1 = i * U / n, (i + 1) * U / n
        w, z = plan_g(t, V)
        m = (w >= u0) & (w < u1) & (z >= H - 1) & (z < H + 24 * (w - u0) / (u1 - u0))
        t._poser(m, beton(C["calcaire_3"], 8)(w, z))
        # versant : plan qui monte de u0 à u1
        X, Y = t.x - t.cx, t.y - t.cy
        k = 24 / (u1 - u0)
        uu = (Y + H - k * u0 + X / 2) / (1 - k)
        vv = uu - X
        m = (uu >= u0) & (uu < u1) & (vv >= 0) & (vv < V)
        t._poser(m, tole(C["alu_1"], 12 + i, 5)(vv, uu) * 1.05)
        t.droite(u1, 2, V - 2, H, H + 23, vitre(V, 23, pas=(8, 11)))
        t.nuit |= (t.piece == t.n) & t.op
    for i in range(4):
        t.baie("g", V, 9 + i * 24, 16, 14, 20, C["beton_5"], 0.9, (7, 10))
    t.gauche(V, 106, 127, 4, 38, uni(C["acier_1"]))
    t.gauche(V, 106, 127, 28, 38, tole(C["acier_4"], 3, 40))
    for a in (14, 40, 62):
        t.baie("d", U, a, 14, 12, 20, C["beton_5"], 0.8, (6, 10))
    for i, (a, k) in enumerate(((84, 0), (92, 0), (88, 1))):  # lingots
        t.boite(a, a + 7, V + 4, V + 14, k * 5, k * 5 + 5, uni(C["alu_2"], i), uni(C["alu_3"], i + 2))
    return t


def avion(t, u, v, teinte=C["calcaire_4"], accent=C["signal_2"]):
    """Biplan garé, nez vers la gauche en bas ; bois, toile et haubans."""
    acc = uni(accent)
    toile = uni(teinte, 6, 0.08)
    t.cylindre(u - 9, v + 5, 2.6, 0, 5, uni(C["acier_1"]), C["acier_3"])
    t.cylindre(u + 9, v + 5, 2.6, 0, 5, uni(C["acier_1"]), C["acier_3"])
    t.boite(u - 30, u + 30, v - 5, v + 7, 7, 9, toile, toile)
    t.boite(u - 4, u + 4, v - 44, v + 14, 8, 17, acc, acc)            # fuselage
    t.boite(u - 13, u + 13, v - 46, v - 38, 14, 16, toile, toile)     # empennage
    t.boite(u - 1, u + 1, v - 47, v - 38, 16, 27, acc, acc)
    t.gauche(v + 14, u - 4, u + 4, 8, 17, uni(C["alu_2"]))
    for a in (-27, -13, 12, 26):
        t.trait((u + a, v + 5, 9), (u + a, v + 5, 24), C["peau_3"], 0.9)
    t.boite(u - 32, u + 32, v - 5, v + 7, 24, 26, toile, toile)
    for a in (-27, 27):
        t.dessus(u + a - 3, u + a + 3, v - 3, v + 5, 26, acc)
    t.trait((u - 9, v + 16, 5), (u + 9, v + 16, 20), C["peau_3"], 1.3)
    t.trait((u, v + 16, 12.5), (u, v + 16, 13), C["laiton_3"], 2.0)


def hangar_rond(t, U, V, H, F, mur, toit, g=5):
    """Halle au toit arrondi, ouverte sur la rue ; F : flèche de la voûte."""
    w, z = plan_g(t, V)
    k = np.clip((w - U / 2) / (U / 2), -1, 1)
    arc = H + F * np.sqrt(1 - k * k)
    t.droite(U, 0, V, 3, H, mur)
    # voûte : bandes suivies d'avant en arrière
    pas = 40
    for i in range(pas):
        a0, a1 = -np.pi / 2 + np.pi * i / pas, -np.pi / 2 + np.pi * (i + 1) / pas
        u0, u1 = U / 2 * (1 + np.sin(a0)), U / 2 * (1 + np.sin(a1))
        z0, z1 = H + F * np.cos(a0), H + F * np.cos(a1)
        X, Y = t.x - t.cx, t.y - t.cy
        p = (z1 - z0) / (u1 - u0)
        if abs(1 - p) < 1e-3:
            continue
        uu = (Y + z0 - p * u0 + X / 2) / (1 - p)
        vv = uu - X
        m = (uu >= u0 - 0.6) & (uu < u1 + 0.6) & (vv >= -2) & (vv < V + 3) & (p < 1)
        lum = 0.62 + 0.55 * np.clip(np.cos(a0 + 0.7), 0, 1)
        t._poser(m, toit(vv, uu * 0 + i) * lum, trait=False)
    t._poser((w >= 0) & (w < U) & (z >= 3) & (z < arc), mur(w, z))


def aerodrome():
    """Un hangar de bois et de tôle, un biplan devant, la manche à air."""
    U, V, H = 104, 60, 36
    t = Toile(256, 208, U, V + 48)
    hangar_rond(t, U, V, H, 34, B.planches(C["calcaire_3"], 7, 5), tole(C["acier_5"], 9, 6))
    t.gauche(V, 12, U - 12, 3, 40, uni(C["acier_1"]))
    t.gauche(V, 12, 27, 3, 40, B.planches(C["email_3"], 8, 5))
    t.gauche(V, U - 27, U - 12, 3, 40, B.planches(C["email_3"], 9, 5))
    t.gauche(V, 30, U - 30, 32, 38, uni(C["lampe_1"]))
    t.nuit |= t.piece == t.n
    t.baie("g", V, U / 2 - 9, 48, 18, 12, C["calcaire_4"], 1.0, (6, 12), False)
    for a in (10, 36):
        t.baie("d", U, a, 14, 13, 14, C["calcaire_4"], 0.8)
    avion(t, U / 2, V + 30)
    t.trait((U + 6, 10, 0), (U + 6, 10, 84), C["calcaire_4"], 1.2)      # manche à air
    X, Y = t.cx + U - 4, t.cy + (U + 16) / 2 - 80
    for i in range(20):
        m = (np.abs(t.x - X - i) < 0.6) & (np.abs(t.y - Y - i * i * 0.02) < 5 - i * 0.14)
        t._poser(m, np.array(C["signal_2"] if (i // 5) % 2 == 0 else C["calcaire_4"], float), trait=False)
    return t


def antenne():
    """Maison de la radio et son pylône de fer haubané."""
    U, V, H = 66, 54, 52
    t = Toile(144, 320, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 3, uni(C["beton_3"]), uni(C["beton_4"]))
    t.boite(0, U, 0, V, 3, H, beton(C["calcaire_4"], 12), gravier)
    t.dessus(0, U, 0, V, H + 4, uni(C["calcaire_3"]))
    t.dessus(4, U - 4, 4, V - 4, H + 3, gravier)
    t.gauche(V, 0, U, H - 2, H + 4, uni(C["email_3"]))
    t.droite(U, 0, V, H - 2, H + 4, uni(C["email_3"]))
    for a in (7, 46):
        t.baie("g", V, a, 18, 13, 20, C["email_2"], 0.9)
    t.porte(V, 25, 16, 40, C["signal_1"])
    for a in (8, 32):
        t.baie("d", U, a, 18, 13, 20, C["email_2"], 0.9)
    u, v, z0, z1 = 30, 24, H + 3, 240
    e0 = 13
    n = 11
    coins = lambda k: [(u + s * e0 * (1 - k * 0.9), v + q * e0 * (1 - k * 0.9), z0 + (z1 - z0) * k) for s, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(n):
        a, b = coins(i / n), coins((i + 1) / n)
        teinte = C["signal_2"] if i % 2 == 0 else C["calcaire_4"]
        sombre = tuple(int(c * 0.62) for c in teinte)
        for j in (0, 1, 3, 2):
            t.trait(a[j], b[j], teinte if j == 2 else sombre, 1.0)
        for j, k in ((3, 2), (2, 1)):
            t.trait(a[j], b[k], teinte if j == 3 else sombre, 0.7)
            t.trait(b[j], b[k], teinte if j == 3 else sombre, 0.7)
    t.trait((u, v, z1), (u, v, z1 + 22), C["acier_4"], 1.0)
    X, Y = t.cx + u - v, t.cy + (u + v) / 2 - z1 - 22
    m = np.hypot(t.x - X, t.y - Y) < 2.6
    t._poser(m, np.array(C["signal_3"], float))
    t.nuit |= m
    return t


def engrais():
    """Usine d'ammoniac : colonnes de synthèse, sphère de gaz, tuyaux, sacs d'engrais."""
    U, V = 128, 78
    t = Toile(228, 268, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 4, uni(C["beton_3"]), uni(C["beton_4"]))
    acier = lambda c: lambda a, z: np.array(c, float) * np.where((z % 22) < 1.5, 0.72, 1.0)[..., None]
    for i, (u, v, r, h) in enumerate(((16, 16, 8, 146), (40, 14, 6, 122), (58, 15, 9, 100))):
        t.cylindre(u, v, r, 4, h, acier(C["alu_2"]), C["alu_1"])
        t.dome(u, v, r, h, 8, uni(C["alu_2"]))
        for z in range(30, h - 12, 34):                # passerelles
            t.cylindre(u, v, r + 3, z, z + 2, uni(C["laiton_3"]), C["acier_4"])
            t.cylindre(u, v, r, z + 2, min(h, z + 34), acier(C["alu_2"]))
        t.dome(u, v, r, h, 8, uni(C["alu_2"]))
    for a, b in (((16, 16, 118), (40, 14, 118)), ((40, 14, 84), (58, 15, 84))):
        t.trait(a, b, C["laiton_3"], 2.0)
    # halle
    t.boite(0, 82, 34, V, 4, 44, USINE, gravier)
    pente_u(t, 41, 45, 32, V + 4, 68, 26, tole(C["acier_4"], 6, 6), 0.8)
    m0 = B.briques(C["usine_4"], 61, 4, 7)
    pignon_g(t, V, 0, 82, 44, 24, m0)
    for a in (8, 30, 60):
        t.baie("g", V, a, 16, 13, 20, C["calcaire_3"], 0.9)
    t.baie("g", V, 34, 48, 14, 9, C["calcaire_3"], 1.0, appui=False)
    # sphère
    for a in range(5):
        k = a * np.pi * 2 / 5
        t.trait((106 + 13 * np.cos(k), 50 + 13 * np.sin(k), 4), (106 + 13 * np.cos(k), 50 + 13 * np.sin(k), 26), C["acier_3"], 1.3)
    X, Y = t.cx + 106 - 50, t.cy + 78 - 32
    d = np.hypot(t.x - X, t.y - Y)
    l = np.hypot(t.x - X + 8, t.y - Y + 9)
    t._poser(d < 23, np.array(C["calcaire_4"], float) * np.clip(1.12 - l / 62, 0.5, 1.1)[..., None])
    t.c[(d < 23) & (np.abs(t.y - Y - 4 + (t.x - X) ** 2 * -0.008) < 1.6)] = C["email_3"]
    t.trait((82, 60, 30), (94, 56, 30), C["laiton_3"], 2.0)
    for i, (a, b, z) in enumerate(((92, V, 0), (101, V, 0), (110, V, 0), (96, V, 6), (105, V, 6))):    # sacs
        t.boite(a, a + 8, b - 2, b + 6, z, z + 6, uni(C["calcaire_4"], i), uni(C["calcaire_4"], i + 3))
        t.gauche(b + 6, a + 2, a + 6, z + 2, z + 4, uni(C["email_3"]))
    return t


def laboratoire():
    """Institut de recherche : façade claire, grande serre de verre sur le toit, croix verte."""
    U, V, H = 106, 70, 86
    t = Toile(196, 228, U, V)
    t.boite(-2, U + 2, -2, V + 2, 0, 4, uni(C["beton_3"]), uni(C["beton_4"]))
    t.boite(0, U, 0, V, 4, H, beton(C["calcaire_4"], 22), gravier)
    t.dessus(0, U, 0, V, H + 4, uni(C["beton_6"]))
    t.dessus(4, U - 4, 4, V - 4, H + 3, gravier)
    t.gauche(V, 0, U, H - 2, H + 4, uni(C["beton_6"]))
    t.droite(U, 0, V, H - 2, H + 4, uni(C["beton_6"]))
    t.boite(16, 70, 12, 44, H + 3, H + 18, vitre(54, 15, pas=(9, 16)), vitre(54, 32, pas=(9, 9)))
    t.nuit |= (t.piece == t.n) | (t.piece == t.n - 1) | (t.piece == t.n - 2)
    for z in (18, 56):
        for i in range(4):
            if z > 20 or i not in (1, 2):
                t.baie("g", V, 6 + i * 25, z, 17, 18, C["beton_5"], 0.8, (6, 9))
        for i in range(2):
            t.baie("d", U, 9 + i * 30, z, 20, 18, C["beton_5"], 0.8, (7, 9))
    t.porte(V, 44, 17, 41, C["email_2"])
    t.boite(38, 67, V, V + 12, 45, 48, uni(C["beton_5"]), uni(C["beton_6"]))
    for a in (39, 64):
        t.trait((a, V + 11, 0), (a, V + 11, 45), C["alu_2"], 1.4)
    t.gauche(V + 12, 46, 59, 49, 62, lambda u, z: np.where(((np.abs(u - 6.5) < 2) & (np.abs(z - 6.5) < 5) | (np.abs(z - 6.5) < 2) & (np.abs(u - 6.5) < 5))[..., None], np.array(C["email_3"], float), np.array(C["alu_3"], float)))
    return t


def tracteurs():
    """Hangar de ferme et son tracteur."""
    U, V, H = 88, 58, 40
    t = Toile(204, 172, U, V + 30)
    bois = B.planches(C["usine_3"], 9, 5)
    t.boite(0, U, 0, V, 0, 3, uni(C["beton_3"]), uni(C["beton_4"]))
    t.gauche(V, 0, U, 3, H, bois)
    t.droite(U, 0, V, 3, H, bois)
    pignon_g(t, V, 0, U, H, 32, bois)
    pente_u(t, U / 2, U / 2 + 6, -4, V + 5, H + 32, 32 * (U / 2 + 6) / (U / 2), tole(C["acier_4"], 6, 6), 0.8)
    t.gauche(V, 14, U - 14, 3, 37, uni(C["acier_1"]))
    for a in (14, U - 29):
        t.gauche(V, a, a + 15, 3, 37, B.planches(C["calcaire_3"], 4, 5))
    t.baie("g", V, U / 2 - 6, 47, 12, 12, C["calcaire_4"], 1.0, appui=False)
    for a in (8, 34):
        t.baie("d", U, a, 14, 13, 14, C["calcaire_4"], 0.8)
    # tracteur, de trois quarts : grandes roues derrière, capot vert devant
    u, v = 40, V + 4

    def roue(uu, vv, r):
        x, y = t.cx + uu - vv, t.cy + (uu + vv) / 2 - r
        for f, c in ((1.0, C["acier_1"]), (0.62, C["signal_2"]), (0.2, C["laiton_3"])):
            t._poser(np.hypot((t.x - x) / 0.72, t.y - y - (t.x - x) * 0.25) < r * f, np.array(c, float))
    roue(u - 3, v + 4, 10)
    vert = uni(C["email_3"])
    t.boite(u, u + 13, v, v + 12, 9, 16, vert, uni(C["email_2"]))
    t.boite(u + 2, u + 11, v + 10, v + 30, 8, 18, vert, uni(C["email_4"]))
    t.gauche(v + 30, u + 3, u + 10, 9, 17, lambda a, z: np.where(((a % 2) < 1)[..., None], np.array(C["acier_1"], float), np.array(C["alu_1"], float)))
    t.trait((u + 5, v + 22, 18), (u + 5, v + 22, 30), C["acier_2"], 1.2)
    t.boite(u + 3, u + 10, v + 1, v + 5, 16, 23, uni(C["peau_3"]), uni(C["peau_4"]))
    t.trait((u + 6, v + 9, 18), (u + 6, v + 6, 25), C["acier_1"], 1.0)
    roue(u + 1, v + 27, 5)
    roue(u + 13, v + 27, 5)
    roue(u + 16, v + 4, 10)
    return t


def garage():
    """Garage de brique à toit plat, sa pompe à essence, et une automobile noire devant la porte."""
    U, V, H = 92, 56, 44
    t = Toile(212, 164, U + 2, V + 26)
    mur = B.briques(C["usine_4"], 9) if hasattr(B, "briques") else uni(C["usine_4"])
    clair = uni(C["calcaire_4"])
    t.boite(0, U, 0, V, 0, 3, uni(C["beton_3"]), uni(C["beton_4"]))
    t.gauche(V, 0, U, 3, H, mur)
    t.droite(U, 0, V, 3, H, mur)
    t.gauche(V, 0, U, H - 12, H - 1, clair)                          # le bandeau clair de l'enseigne
    t.droite(U, 0, V, H - 12, H - 1, clair)
    t.boite(-1, U + 1, -1, V + 1, H - 1, H + 3, uni(C["beton_5"]), beton(C["beton_4"], 5, 40))
    t.gauche(V + 1, 6, 46, 3, 31, uni(C["acier_1"]))                 # la grande porte ouverte
    t.gauche(V + 1, 6, 46, 27, 31, tole(C["acier_4"], 4, 4))         # son rideau de tôle roulé en haut
    for a in (62, 78):
        t.baie("g", V, a, 12, 12, 15, C["calcaire_4"], 1.0)
    for a in (8, 32):
        t.baie("d", U, a, 12, 15, 15, C["calcaire_4"], 0.8)
    t.gauche(V + 1, 14, 40, H - 10, H - 3, uni(C["signal_2"]))        # l'enseigne rouge et sa roue
    for a in (18, 23, 28, 33):
        t.gauche(V + 1, a, a + 3, H - 8, H - 5, clair, trait=False)
    t.boite(16, 44, 12, 40, H + 3, H + 9, uni(C["acier_4"]), lambda a, b: np.where((((a % 7) < 1) | ((b % 9) < 1))[..., None], np.array(C["acier_2"], float), np.array(C["verre_3"], float)))      # la verrière
    t.boite(62, 72, 14, 24, H + 3, H + 12, uni(C["beton_4"]), uni(C["acier_1"]))      # la souche d'aération
    # la pompe à essence, au coin
    t.boite(80, 87, V + 9, V + 15, 0, 3, uni(C["beton_4"]), uni(C["beton_5"]))
    t.boite(81, 86, V + 10, V + 14, 3, 22, uni(C["signal_2"]), uni(C["signal_2"]))
    t.gauche(V + 14, 82, 85, 14, 19, uni(C["calcaire_4"]))
    X, Y = t.cx + 83.5 - (V + 12), t.cy + (83.5 + V + 12) / 2 - 26
    t._poser(np.hypot(t.x - X, t.y - Y) < 4.2, np.array(C["verre_5"], float))
    # l'automobile, de trois quarts : capot long, pare-brise debout, capote
    u, v = 16, V + 6

    def roue(uu, vv, r):
        x, y = t.cx + uu - vv, t.cy + (uu + vv) / 2 - r
        for f, c in ((1.0, C["acier_1"]), (0.66, C["calcaire_3"]), (0.2, C["laiton_3"])):
            t._poser(np.hypot((t.x - x) / 0.72, t.y - y - (t.x - x) * 0.25) < r * f, np.array(c, float))
    noir, dessus = uni(C["email_1"]), uni(C["email_2"])
    roue(u - 1, v + 6, 6)
    roue(u - 1, v + 30, 6)
    t.boite(u, u + 16, v, v + 20, 5, 14, noir, dessus)                # la caisse
    t.boite(u + 2, u + 14, v + 20, v + 35, 5, 13, noir, dessus)       # le capot
    t.gauche(v + 35, u + 3, u + 13, 5, 13, lambda a, z: np.where(((a % 2) < 1)[..., None], np.array(C["acier_1"], float), np.array(C["laiton_3"], float)))
    t.boite(u + 2, u + 14, v + 2, v + 16, 14, 17, uni(C["peau_3"]), uni(C["peau_4"]))
    t.gauche(v + 19, u + 1, u + 15, 14, 24, uni(C["verre_4"]))        # le pare-brise
    t.boite(u, u + 16, v, v + 19, 24, 27, uni(C["peau_3"]), uni(C["peau_4"]))      # la capote
    for a, b in ((u, v + 19), (u + 16, v + 19), (u + 16, v)):
        t.trait((a, b, 14), (a, b, 24), C["laiton_3"], 0.9)
    for a in (u + 1, u + 15):                                         # les phares
        x, y = t.cx + a - (v + 35), t.cy + (a + v + 35) / 2 - 13
        t._poser(np.hypot(t.x - x, t.y - y) < 2.4, np.array(C["laiton_3"], float))
        t._poser(np.hypot(t.x - x, t.y - y) < 1.4, np.array(C["verre_5"], float))
    roue(u + 17, v + 6, 6)
    roue(u + 17, v + 30, 6)
    return t


def reverbere():
    """Réverbère de fonte à col de cygne ; son globe s'allume."""
    t = Toile(24, 84, 4, 4, 2)
    fonte = uni(C["email_1"])
    t.cylindre(2, 2, 3.4, 0, 4, uni(C["acier_2"]), C["acier_3"])
    t.cylindre(2, 2, 2.2, 4, 12, uni(C["email_2"]), C["email_2"])
    t.cylindre(2, 2, 1.1, 12, 62, uni(C["email_2"]))
    X, Y = t.cx, t.cy + 2 - 62
    t._poser((np.abs(t.x - X) < 6) & (np.abs(t.y - Y) < 1.2), np.array(C["email_2"], float))
    for x in (X,):
        g = np.hypot((t.x - x) / 4.6, (t.y - Y + 8) / 6.2) < 1
        t._poser(g, np.array(C["verre_5"], float) * (1.05 - 0.25 * (t.x > x + 1))[..., None])
        t.nuit |= g
        t._poser((np.abs(t.x - x) < 3.4) & (np.abs(t.y - Y + 15) < 1.4), np.array(C["email_2"], float))
        t._poser((np.abs(t.x - x) < 1.2) & (np.abs(t.y - Y + 17.5) < 1.6), np.array(C["laiton_3"], float))
    return t


BATIMENTS = {
    # sept immeubles : une rue ne répète pas la même façade
    "immeuble": lambda: immeuble(g=1),
    "immeuble_1": lambda: immeuble(U=74, V=60, etages=4, mur=C["usine_4"], style="brique", store=C["signal_2"], g=2, reservoir=True),
    "immeuble_2": lambda: immeuble(U=78, V=62, etages=5, mur=C["beton_6"], style="moderne", rdc="hall", g=3),
    "immeuble_3": lambda: immeuble(U=72, V=64, etages=5, mur=C["calcaire_3"], style="simple", rdc="hall", g=4, balcons=True),
    "immeuble_4": lambda: immeuble(U=76, V=60, etages=4, mur=C["verre_5"], style="moderne", store=C["verre_3"], g=5),
    "immeuble_5": lambda: immeuble(U=76, V=62, etages=4, mur=C["calcaire_4"], style="deco", rdc="hall", g=6, fen=4),
    "immeuble_6": lambda: immeuble(U=72, V=60, etages=5, mur=C["usine_5"], style="brique", store=C["email_3"], g=7, balcons=True),
    "centrale_electrique": centrale, "salle_accumulateurs": accumulateurs, "fonderie_aluminium": fonderie, "aerodrome": aerodrome, "antenne_radio": antenne,
    "usine_engrais": engrais, "laboratoire": laboratoire, "hangar_tracteurs": tracteurs, "garage": garage, "reverbere": reverbere,
}


# ------------------------------------------------------------------ objets posés sur la peau
def _toile(w=112, h=96):
    t = Toile(w, h, 40, 40, 4)
    return t


def _bloc(t, x, y, rx, ry, rampe, g, facettes=7):
    """Un morceau de roche à facettes."""
    rng = np.random.default_rng(g)
    a = np.sort(rng.uniform(0, 2 * np.pi, 9))
    r = rng.uniform(0.78, 1.05, 9)
    ang = np.arctan2((t.y - y) / ry, (t.x - x) / rx) % (2 * np.pi)
    d = np.hypot((t.x - x) / rx, (t.y - y) / ry)
    m = d < np.interp(ang, np.r_[a, a[0] + 2 * np.pi], np.r_[r, r[0]], period=2 * np.pi)
    pts = np.c_[rng.uniform(-0.9, 0.9, facettes) * rx + x, rng.uniform(-0.9, 0.9, facettes) * ry + y]
    qui = np.argmin([np.hypot(t.x - p[0], t.y - p[1]) for p in pts], 0)
    lum = 0.5 - ((pts[qui, 0] - x) / rx + (pts[qui, 1] - y) / ry * 1.3) * 0.32 + rng.uniform(-0.1, 0.1, facettes)[qui]
    k = np.clip(lum * len(rampe), 0, len(rampe) - 1).astype(int)
    t._poser(m, np.array(rampe, float)[k])
    return m


def minerai(roche, eclat, g):
    t = _toile()
    for i, (x, y, rx, ry) in enumerate(((40, 40, 26, 22), (74, 48, 24, 20), (54, 66, 28, 20))):
        m = _bloc(t, x, y, rx, ry, roche, g + i, 9)
        tache = nd.gaussian_filter(_bruit(t.x, t.y, g + 30 + i), 2.0)
        s = m & (tache > np.quantile(tache, 0.80))
        clair = _bruit(np.floor(t.x / 3), np.floor(t.y / 2), g + 40)
        t.c[s] = np.array(eclat, float)[(clair[s] * len(eclat)).astype(int).clip(0, len(eclat) - 1)]
    return t


def cable():
    """Une bobine de bois et son fil de cuivre."""
    t = _toile(112, 104)
    x, y = 56, 52

    def disque(dx, r, teinte):
        m = np.hypot((t.x - x - dx) / (r * 0.55), (t.y - y) / r) < 1
        t._poser(m, B.planches(teinte, 5, 7)(t.y, t.x))
        return m
    disque(24, 42, C["peau_3"])
    m = (np.abs(t.x - x) < 24) & (np.abs(t.y - y) < 32)
    k = (t.y - y) / 32
    fil = np.array([C["cuivre_1"], C["cuivre_2"], C["cuivre_3"], C["cuivre_4"]], float)
    n = np.clip((np.sqrt(np.clip(1 - (k + 0.35) ** 2, 0, 1)) * 3.4 - ((t.x + t.y * 0.12) % 4 < 1.2) * 1.3), 0, 3).astype(int)
    t._poser(m, fil[n])
    disque(-24, 42, C["peau_4"])
    t._poser(np.hypot((t.x - x + 24) / 6, (t.y - y) / 10) < 1, np.array(C["acier_1"], float))
    for i in range(120):                                 # le bout du fil
        a = i / 119
        t._poser(np.hypot(t.x - (74 + 26 * a), t.y - (82 + 12 * np.sin(a * 4.2))) < 1.9, np.array(C["cuivre_3"] if i % 5 else C["cuivre_4"], float), trait=False)
    return t


def beton_objet():
    """Un bloc de béton cassé au coin : gravier et fers à béton."""
    t = Toile(120, 100, 58, 40, 4)
    f = beton(C["beton_5"], 7, 60)

    def cassure(a, b):
        c = np.array(C["beton_4"], float) * (0.75 + 0.5 * _bruit(np.floor(a / 3), np.floor(b / 3), 8))[..., None]
        return np.where((_bruit(np.floor(a / 4), np.floor(b / 4), 9) > 0.74)[..., None], np.array(C["calcaire_3"], float), c)
    for v in (8, 20, 32):
        for z in (9, 26):
            t.trait((50, v, z), (70, v, z), C["cuivre_2"], 1.9)
    t.boite(0, 50, 0, 40, 0, 34, f, f)
    t.droite(50, 0, 40, 0, 34, cassure)
    for v in (8, 20, 32):
        for z in (9, 26):
            t.trait((50, v, z), (63 + (v + z) % 7, v, z), C["cuivre_3"], 1.8)
    return t


def lingot():
    t = Toile(120, 92, 56, 52, 4)
    for i, (u, v, z) in enumerate(((0, 0, 0), (0, 27, 0), (2, 13, 15))):
        b, h = uni(C["alu_1"], i, 0.06), uni(C["alu_3"], i + 4, 0.06)
        t.boite(u, u + 54, v, v + 23, z, z + 14, uni(C["alu_2"], i, 0.06), h)
        t.dessus(u + 8, u + 46, v + 6, v + 17, z + 14, uni(C["alu_2"], i + 2, 0.06))
    return t


def moteur():
    """Quatre cylindres, volant, pot d'échappement."""
    t = Toile(128, 112, 64, 36, 4)
    t.boite(4, 60, 6, 32, 0, 20, uni(C["acier_3"]), uni(C["acier_4"]))
    t.gauche(32, 6, 58, 15, 18, uni(C["laiton_3"]))
    for i in range(4):
        t.cylindre(12 + i * 13, 18, 5.4, 20, 42, lambda a, z: np.array(C["alu_2"], float) * np.where((z % 4) < 1.6, 0.58, 1.0)[..., None], C["alu_3"])
        t.cylindre(12 + i * 13, 18, 1.6, 42, 49, uni(C["calcaire_4"]), C["laiton_3"])
    t.trait((8, 32, 24), (62, 32, 24), C["cuivre_2"], 2.8)
    for i in range(4):
        t.trait((12 + i * 13, 24, 32), (12 + i * 13, 32, 24), C["cuivre_3"], 1.8)
    x, y = t.cx + 62 - 19, t.cy + 40 - 14
    for f, c in ((1, C["acier_1"]), (0.84, C["acier_4"]), (0.5, C["acier_2"]), (0.2, C["laiton_4"])):
        t._poser(np.hypot((t.x - x) / 0.62, t.y - y - (t.x - x) * -0.3) < 20 * f, np.array(c, float))
    return t


OBJETS = {
    "chalcopyrite": lambda: minerai([C["beton_2"], C["beton_3"], C["beton_4"], C["beton_5"]], [C["laiton_2"], C["laiton_3"], C["laiton_4"], C["email_3"]], 5),
    "bauxite": lambda: minerai([C["usine_1"], C["usine_2"], C["usine_3"], C["usine_4"]], [C["usine_5"], C["calcaire_3"], C["calcaire_4"]], 21),
    "cable": cable, "beton_arme": beton_objet, "aluminium": lingot, "moteur": moteur,
}


# ------------------------------------------------------------------ écriture
def _rogner(t, *images):
    """Coupe au ras du dessin, pied en bas au centre, côtés multiples de 4 ; pareil pour le dessin de nuit."""
    x0, y0, x1, y1 = images[0].getbbox()
    w, h = -(-(x1 - x0) // 4) * 4, -(-(y1 - y0) // 4) * 4
    x = x0 - (w - (x1 - x0)) // 2
    return [im.crop((x, y1 - h, x + w, y1)) for im in images]


# ------------------------------------------------------------------ icônes et tableau
def ampoule(barree=False):
    """L'ampoule de l'interface (20 x 20 unités fines) ; barrée : pas de courant."""
    from PIL import ImageDraw
    im = Image.new("RGBA", (24, 24))
    d = ImageDraw.Draw(im)
    c = lambda n: C[n] + (255,)
    d.ellipse((4, 0, 19, 15), fill=c("nuit_1"))
    d.polygon([(7, 13), (16, 13), (15, 18), (8, 18)], fill=c("nuit_1"))
    d.ellipse((5, 1, 18, 14), fill=c("verre_4" if barree else "lampe_2"))
    d.polygon([(8, 12), (15, 12), (14, 17), (9, 17)], fill=c("verre_4" if barree else "lampe_2"))
    d.ellipse((7, 3, 11, 7), fill=c("verre_5" if barree else "lampe_3"))
    d.line([(9, 11), (10, 7), (12, 10), (13, 7), (14, 11)], fill=c("acier_2" if barree else "laiton_2"))
    d.rectangle((8, 17, 15, 21), fill=c("nuit_1"))
    for y, n in ((17, "acier_5"), (19, "acier_4"), (21, "acier_3")):
        d.line([(9, y), (14, y)], fill=c(n))
    d.line([(10, 22), (13, 22)], fill=c("nuit_1"))
    if barree:
        d.line([(3, 20), (20, 3)], fill=c("nuit_1"), width=5)
        d.line([(3, 20), (20, 3)], fill=c("signal_2"), width=3)
    return im


def fumee():
    """Six bouffées de fumée, de la plus petite à la plus large (48 x 48), rondes, éclairées d'en haut à gauche."""
    rng = np.random.default_rng(5)
    c = 48
    im = np.zeros((c, c * 6, 4), np.uint8)
    y, x = np.mgrid[:c, :c] + 0.5
    for i in range(6):
        r = 11 + 2.3 * i
        haut = np.zeros((c, c))
        for k in range(9):                             # des boules fondues en une seule masse bosselée
            a, e = k * 2.4 + rng.random(), r * (0.0 if k == 0 else 0.5)
            cx, cy, rr = c / 2 + np.cos(a) * e, c / 2 + np.sin(a) * e * 0.8, r * (0.72 if k == 0 else 0.4 + 0.14 * rng.random())
            haut = np.maximum(haut, np.sqrt(np.clip(rr * rr - (x - cx) ** 2 - (y - cy) ** 2, 0, None)))
        gy, gx = np.gradient(haut)
        jour = haut / r + np.clip(gx + gy * 1.4, -1, 1) * 0.35
        for seuil, n in ((-9, "beton_4"), (0.3, "beton_5"), (0.68, "beton_6")):
            im[:, c * i:c * (i + 1)][(haut > 0.8) & (jour >= seuil)] = C[n] + (255,)
    return Image.fromarray(im, "RGBA")


def tableau():
    """La ville la nuit, pour l'annonce du nouvel âge : ciel profond, immeubles allumés, réverbères."""
    w, h = 520, 124
    rng = np.random.default_rng(12)
    bandes = [C["nuit_1"], C["nuit_bleue_1"], C["nuit_bleue_1"], C["nuit_bleue_2"], C["nuit_bleue_2"], C["nuit_bleue_3"]]
    y, x = np.mgrid[:h, :w]
    trame = np.array([[0, 2], [3, 1]])[y % 2, x % 2] / 4
    k = np.clip((y / 96 * (len(bandes) - 1) + trame - 0.4).astype(int), 0, len(bandes) - 1)
    im = Image.fromarray(np.dstack([np.array(bandes, np.uint8)[k], np.full((h, w), 255, np.uint8)]), "RGBA")
    for _ in range(90):
        im.putpixel((int(rng.integers(w)), int(rng.integers(62))), C["neige_2" if rng.random() < 0.4 else "lointain_2"] + (255,))
    nuit = np.array((0.42, 0.46, 0.66, 1))

    def poser(nom, cx, pied, sombre=1.0):
        b = Image.open(os.path.join(ASSETS, DOSSIER, nom + ".png")).convert("RGBA")
        a = np.asarray(b) * (nuit * (sombre, sombre, sombre, 1))
        for couche in (AQ.quantifier(Image.fromarray(a.astype(np.uint8), "RGBA"), PALETTE), Image.open(os.path.join(ASSETS, DOSSIER, nom + "_nuit.png"))):
            im.paste(couche, (cx - b.width // 2, pied - b.height), couche)
    petits = []
    for i in range(26):                                # la ville au loin
        l, hh = int(rng.integers(14, 30)), int(rng.integers(20, 58))
        petits.append((int(i * 21 - 6), l, hh))
    a = np.asarray(im).copy()
    for x0, l, hh in petits:
        x1 = min(w, x0 + l)
        x0 = max(0, x0)
        a[104 - hh:104, x0:x1, :3] = C["acier_1"]
        for yy in range(108 - hh, 102, 5):
            for xx in range(x0 + 2, x1 - 2, 4):
                if rng.random() < 0.45:
                    a[yy:yy + 2, xx:xx + 2, :3] = C["lampe_1"]
    a[104:, :, :3] = C["nuit_2"]
    a[104:, :, :3][(np.arange(w)[None, :] * 7 + np.arange(20)[:, None] * 13) % 31 < 4] = C["beton_1"]
    im = Image.fromarray(a, "RGBA")
    for nom, cx, pied in (("immeuble_2", 60, 150), ("immeuble_1", 184, 146), ("immeuble_4", 446, 148)):
        poser(nom, cx, pied)
    for cx in (122, 268, 362, 506):
        poser("reverbere", cx, 122, 1.4)
    return im


def _fini(im, rel, faits):
    im.save(os.path.join(ASSETS, rel))
    faits.append(rel)
    return im


def produire(batiments, objets, images, fichiers=(FICHIER,)):
    """Écrit bâtiments (jour et nuit), objets de l'atelier et images, et les inscrit dans leurs palettes."""
    os.makedirs(os.path.join(ASSETS, DOSSIER), exist_ok=True)
    faits, vues = [], []
    choix = [a for a in sys.argv[1:] if a in batiments or a in objets]
    for nom, f in batiments.items():
        if choix and nom not in choix:
            continue
        t = f()
        maison = nom.startswith(("immeuble", "tour_jardin"))      # même cadre pour toutes les allures d'une maison
        im, lampes = (t.image(), t.lampes()) if maison else _rogner(t, t.image(), t.lampes())
        vues.append(_fini(im, "%s/%s.png" % (DOSSIER, nom), faits))
        _fini(lampes, "%s/%s_nuit.png" % (DOSSIER, nom), faits)
        nuit = Image.fromarray((np.asarray(im) * np.array((0.32, 0.36, 0.55, 1))).astype(np.uint8), "RGBA")
        nuit.alpha_composite(lampes)
        vues.append(nuit)
    for rel, f in ({} if choix else images).items():
        os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
        vues.append(_fini(f(), rel, faits))
    for nom, f in objets.items():
        if choix and nom not in choix:
            continue
        im = f().image()
        im = im.crop(im.getbbox())
        for i, x in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
            rel = "props/atelier/%s_%d.png" % (nom, i)
            p = piece(x)
            p.save(os.path.join(ASSETS, rel))
            faits.append(rel)
        vues.append(p)
    for fichier in fichiers:
        d = json.load(open(fichier, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(faits))
        open(fichier, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    if "--planche" in sys.argv:
        planche(vues, sys.argv[sys.argv.index("--planche") + 1])


def main():
    produire(BATIMENTS, OBJETS, {"ui/courant/ampoule.png": ampoule, "ui/courant/coupe.png": lambda: ampoule(True),
                                 "ui/moderne/tableau_ville.png": tableau, DOSSIER + "/fumee.png": fumee})


def planche(vues, sortie, large=1800):
    x = y = h = 0
    places = []
    for v in vues:
        if x + v.width > large:
            x, y, h = 0, y + h + 8, 0
        places.append((x, y))
        x, h = x + v.width + 8, max(h, v.height)
    c = Image.new("RGB", (large, y + h), (112, 124, 84))
    for v, p in zip(vues, places):
        c.paste(v, p, v)
    c.save(sortie)


if __name__ == "__main__":
    main()
