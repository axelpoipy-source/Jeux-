#!/usr/bin/env python3
"""Intérieur des habitations (demande d'Axel du 23/12 : « rentrer à l'intérieur et construire comme si
c'était ma maison »).

Pièces (assets/sprites/interieurs/<bâtiment>.png) : la pièce vue de dessus, en 3/4, comme si l'on avait
ôté le devant : au fond le mur qui se dresse et se perd dans l'ombre du toit, au milieu le sol, devant un
bord de mur coupé, ouvert à la porte. La forme et les tailles viennent de data/carte/interieurs.json :
relancer ce script si on les change.

Meubles : tapis, rondin, table, râtelier, panier dessinés ici ; jarre et lampe tirées de la pièce de
l'atelier (un objet = un seul dessin).

Couleurs de la palette de la préhistoire uniquement. Usage : python3 outils/assets_interieurs.py
"""
import json
import math
import os

import numpy as np
import outils_en_main
from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SORTIE = os.path.join(RACINE, "assets", "sprites", "interieurs")
CONF = json.load(open(os.path.join(RACINE, "data", "carte", "interieurs.json")))
_pal = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json")))["couleurs"]
PAL = {k: np.array([int(v[i:i + 2], 16) for i in (0, 2, 4)] + [255], np.uint8) for k, v in _pal.items()}
E = 2                                   # résolution d'art : 2 pixels par unité

BOIS = ["nuit_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4"]
PAILLE = ["nuit_1", "brun_2", "terre_1", "terre_2", "sable_1", "sable_2", "sable_3"]
PEAU = ["nuit_1", "brun_1", "roux_1", "roux_2", "roux_3", "roux_4", "peau_4"]
FEUILLE = ["nuit_1", "vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3"]
OS = ["terre_1", "gris_4", "gris_5", "ciel_4"]
TORCHIS = ["nuit_1", "brun_2", "terre_1", "terre_2", "terre_3", "terre_4", "sable_2"]
BRIQUE = ["nuit_1", "peau_1", "peau_2", "peau_3", "roux_4", "peau_4", "peau_5"]
TERRE = ["brun_2", "terre_1", "terre_2", "terre_3", "terre_4"]


def bruit(h, w, rng, pas):
    """Bruit doux de moyenne nulle, à peu près entre -1 et 1."""
    g = rng.random((h // pas + 3, w // pas + 3)) * 255
    im = Image.fromarray(g.astype(np.uint8)).resize(((w // pas + 3) * pas, (h // pas + 3) * pas), Image.BICUBIC)
    return np.asarray(im)[:h, :w].astype(np.float32) / 127.5 - 1.0


def teindre(img, masque, clarte, rampe):
    """Peint le masque avec la rampe, de sombre à clair, selon la clarté (0 à 1)."""
    k = np.clip((clarte * len(rampe)).astype(int), 0, len(rampe) - 1)
    table = np.stack([PAL[c] for c in rampe])
    img[masque] = table[k[masque]]


class Piece:
    def __init__(self, ident, c, graine):
        self.c = c
        self.rng = np.random.default_rng(graine)
        m = CONF["dessin"]
        self.lw, self.lh = c["largeur"] * E, c["hauteur"] * E
        self.mur = c["mur"] * E                              # hauteur du mur du fond
        self.w = (c["largeur"] + 2 * m["marge_x"]) * E
        self.h = (c["hauteur"] + c["mur"] + m["bas"]) * E
        self.y0 = self.h - m["bas"] * E                      # la porte : bord avant du sol
        self.img = np.zeros((self.h, self.w, 4), np.uint8)
        self.yy, self.xx = np.mgrid[0:self.h, 0:self.w]
        self.x = self.xx - self.w / 2 + 0.5                  # 0 au milieu de la porte
        n = float(c.get("exposant", 0))
        u = np.clip(np.abs(self.x) / (self.lw / 2), 0, 1)
        demi = (1 - u ** n) ** (1 / n) if n else (u < 1).astype(float)
        self.dedans_x = u < 1
        self.fond = self.y0 - self.lh / 2 - demi * self.lh / 2     # bord arrière du sol, par colonne
        self.devant = self.y0 - self.lh / 2 + demi * self.lh / 2   # bord avant
        self.sol = self.dedans_x & (self.yy >= self.fond) & (self.yy < self.devant)
        # abscisse le long du mur : serrée sur les côtés, là où il tourne
        self.s = np.arcsin(np.clip(self.x / (self.lw / 2), -1, 1)) * self.lw / 2 if n else self.x
        self.v = (self.fond - self.yy) / self.mur            # hauteur sur le mur, 0 au pied, 1 en haut
        self.paroi = self.dedans_x & (self.v > 0) & (self.v <= 1)
        # la lumière vient de la porte, devant : le milieu du fond est clair, le haut et les côtés sombres
        self.jour = np.clip(1.05 - 0.62 * np.abs(self.x) / (self.lw / 2) ** 1.0, 0, 1) * np.clip(1.0 - self.v, 0, 1) ** 0.75

    # -------------------------------------------------------------- sol
    def peindre_sol(self):
        c = self.c
        r = self.rng
        d = 0.50 + 0.09 * bruit(self.h, self.w, r, 26) + 0.10 * bruit(self.h, self.w, r, 9) + 0.08 * (r.random((self.h, self.w)) - 0.5)
        # plus clair vers la porte, une ombre au pied des murs
        prof = (self.yy - self.fond) / np.maximum(1, self.devant - self.fond)
        d += 0.14 * (prof - 0.5)
        pied = np.minimum(self.yy - self.fond, 14) / 14
        d -= 0.34 * (1 - np.clip(pied, 0, 1)) ** 1.5
        cote = np.clip((1 - np.abs(self.x) / (self.lw / 2)) * self.lw / 2 / 12, 0, 1)
        d -= 0.16 * (1 - cote)
        teindre(self.img, self.sol, np.clip(d, 0, 0.99), TERRE)
        if c["sol"] == "dalles":
            self._dalles(d)
        elif c["sol"] == "planches":
            self._planches(d)
        self._cailloux(int(self.lw * self.lh / 420))
        if c["sol"] in ("feuilles", "paille"):
            self._litiere(c["sol"], int(self.lw * self.lh / 46))

    def _dalles(self, d):
        """Grands carreaux de terre cuite, usés, aux joints de terre."""
        rang = (self.yy - self.y0) // 15
        col = (self.x + 400) // 24
        joint = ((self.yy - self.y0) % 15 == 0) | (((self.x + 400) % 24) < 1)
        ton = np.sin(rang * 12.9898 + col * 78.233) * 43758.5453
        ton = (ton - np.floor(ton)) * 0.12 - 0.06
        teindre(self.img, self.sol, np.clip(d + ton, 0.05, 0.99), ["peau_1", "terre_1", "terre_2", "peau_3", "roux_4", "peau_4"])
        teindre(self.img, self.sol & joint, np.clip(d, 0.1, 0.99), ["brun_2", "terre_1", "terre_1"])

    def _planches(self, d):
        """Larges planches de chêne posées en long, cirées par les pas, clouées aux bouts."""
        rang = (self.yy - self.y0) // 13
        x = self.x + 600 + (rang % 3) * 37
        col = x // 112
        ton = np.sin(rang * 12.9898 + col * 78.233) * 43758.5453
        ton = (ton - np.floor(ton)) * 0.16 - 0.08
        fil = 0.05 * np.sin(self.yy * 1.9 + 2.0 * np.sin(x / 19 + rang * 3))
        rampe = ["brun_2", "terre_1", "terre_1", "terre_2", "terre_3", "terre_4"]
        teindre(self.img, self.sol, np.clip(d + ton + fil + 0.04, 0.05, 0.99), rampe)
        joint = ((self.yy - self.y0) % 13 == 0) | (x % 112 < 1)
        teindre(self.img, self.sol & joint, np.clip(d - 0.2, 0.05, 0.99), ["brun_2", "terre_1", "terre_1"])
        clou = ((self.yy - self.y0) % 13 == 6) & ((np.abs(x % 112 - 4) < 1) | (np.abs(x % 112 - 108) < 1))
        teindre(self.img, self.sol & clou, np.zeros((self.h, self.w)), ["nuit_1"])

    def _points_du_sol(self, n, marge=4):
        ys, xs = np.nonzero(self.sol & (self.yy > self.fond + marge) & (self.yy < self.devant - 3))
        k = self.rng.integers(0, len(ys), n)
        return zip(xs[k], ys[k])

    def _cailloux(self, n):
        for x, y in self._points_du_sol(n):
            self._pose(x, y, "terre_4")
            self._pose(x, y + 1, "terre_1")

    def _pose(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and self.sol[y, x]:
            self.img[y, x] = PAL[c]

    def _litiere(self, genre, n):
        teintes = {"feuilles": ["vegetation_2", "vegetation_3", "roux_3", "roux_4", "terre_4"],
                   "paille": ["sable_1", "sable_2", "terre_4", "sable_1"]}[genre]
        for x, y in self._points_du_sol(n, 2):
            # la litière s'amasse au pied des murs, le passage est usé
            bord = min(1.0, abs(x - self.w / 2) / (self.lw / 2) + (self.devant[y, x] - y) / self.lh * 0.7)
            if self.rng.random() > bord ** 1.6 + 0.08:
                continue
            c = teintes[self.rng.integers(len(teintes))]
            dx = self.rng.choice([-1, 1])
            if genre == "feuilles":
                self._pose(x, y + 1, "brun_2")
                for q in ((0, 0), (dx, 0), (0, -1), (dx * 2, -1)):
                    self._pose(x + q[0], y + q[1], c)
            else:
                pente = self.rng.choice([0, 0, 1, -1])
                for i in range(int(self.rng.integers(3, 7))):
                    self._pose(x + i * dx, y + (i // 2) * pente, c)

    # -------------------------------------------------------------- mur du fond
    def peindre_mur(self):
        getattr(self, "_mur_" + self.c["style"])()
        # la jointure du mur et du sol
        teindre(self.img, self.dedans_x & (np.abs(self.yy - self.fond) < 1.0), np.zeros((self.h, self.w)), ["brun_2"])

    def _poteaux(self, ecart, ep, rampe, haut=1.0, penche=0.0, noeuds=()):
        """Perches plantées le long du mur ; penche : elles se rejoignent vers le haut."""
        n = int(math.pi * self.lw / 2 / ecart) if self.c.get("exposant", 0) else int(self.lw / ecart)
        borne = self.s[0][self.dedans_x[0]]
        for i in range(n + 1):
            s0 = borne[0] + (borne[-1] - borne[0]) * i / n
            dec = self.rng.uniform(-1.5, 1.5)
            axe = s0 * (1 - penche * np.clip(self.v, 0, 1)) + dec * self.v * 2
            # sur les côtés le mur fuit : la perche garde sa largeur à l'écran
            pas = np.maximum(1e-3, np.abs(np.gradient(self.s, axis=1)))
            d = (self.s - axe) / pas
            m = self.paroi & (np.abs(d) < ep) & (self.v < haut)
            teindre(self.img, m, np.clip(self.jour * 0.95 + 0.18 - 0.16 * d / ep, 0.05, 0.99), rampe)
            teindre(self.img, self.paroi & (d >= ep) & (d < ep + 1.2) & (self.v < haut), np.zeros((self.h, self.w)), ["nuit_1"])
            for hn in noeuds:
                teindre(self.img, m & (np.abs(self.v - hn) * self.mur < 1.6), np.clip(self.jour + 0.2, 0, 0.99), ["terre_1", "sable_1", "sable_2"])

    def _bandeau(self, hauteur, ep, rampe):
        ondule = 1.2 * np.sin(self.s / 7.0)
        m = self.paroi & (np.abs((self.v - hauteur) * self.mur + ondule) < ep)
        teindre(self.img, m, np.clip(self.jour + 0.12, 0.05, 0.99), rampe)

    def _mur_branches(self):
        """Feuillage entassé sur des perches ; il laisse passer des points de jour."""
        r = self.rng
        teindre(self.img, self.paroi, np.clip(self.jour * 0.62, 0, 0.99), FEUILLE)
        ys, xs = np.nonzero(self.paroi)
        for k in r.integers(0, len(ys), len(ys) // 9):
            x, y = xs[k], ys[k]
            cl = float(self.jour[y, x]) * 0.98 + r.uniform(-0.12, 0.2)
            roux = r.random() < 0.22
            rampe = ["brun_2", "roux_2", "roux_3", "roux_4"] if roux else FEUILLE
            c = PAL[rampe[int(np.clip(cl * len(rampe), 0, len(rampe) - 1))]]
            dx = r.choice([-1, 1])
            for q in ((0, 0), (dx, 1), (0, 1), (dx, 2), (dx * 2, 2), (dx, 3)):
                yy, xx = y + q[1], x + q[0]
                if 0 <= yy < self.h and 0 <= xx < self.w and self.paroi[yy, xx]:
                    self.img[yy, xx] = c
        for k in r.integers(0, len(ys), 16):
            if 0.25 < self.v[ys[k], xs[k]] < 0.8:
                self.img[ys[k], xs[k]] = PAL["vegetation_5"]
        self._poteaux(29, 2.2, BOIS, 1.0, 0.45, (0.55,))
        self._bandeau(0.55, 1.3, BOIS)

    def _mur_peaux(self):
        """Grandes peaux cousues, tendues sur des perches."""
        r = self.rng
        pan = np.floor((self.s + 6 * np.sin(self.v * 5)) / 34)
        ton = np.sin(pan * 12.9898) * 43758.5453
        ton = (ton - np.floor(ton)) * 0.16 - 0.08
        d = self.jour * 0.78 + 0.05 + ton + 0.09 * bruit(self.h, self.w, r, 11) + 0.05 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), PEAU)
        reste = (self.s + 6 * np.sin(self.v * 5)) % 34
        teindre(self.img, self.paroi & (reste < 1.4), np.zeros((self.h, self.w)), ["roux_1"])
        point = self.paroi & (reste < 4) & ((self.yy % 6) < 1)
        teindre(self.img, point, np.clip(self.jour, 0, 0.99), ["roux_2", "terre_3", "terre_4"])
        self._poteaux(42, 2.4, BOIS, 1.0, 0.55, (0.72,))

    def _mur_chaume(self):
        """Bottes d'herbes sèches couchées en rangs, liées sur des cerceaux."""
        r = self.rng
        rang = np.floor(self.v * 4.2)
        dans = self.v * 4.2 - rang
        brin = bruit(self.h, self.w, r, 2)[self.yy * 0 + (self.yy // 9) % self.h, (self.xx + (self.yy // 5)) % self.w]
        d = self.jour * 0.80 + 0.02 + 0.13 * brin - 0.20 * np.clip(dans - 0.72, 0, 1) / 0.28 + 0.05 * (1 - dans)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), PAILLE)
        for h in (0.25, 0.5, 0.75):
            self._bandeau(h, 1.2, BOIS)
        self._poteaux(30, 1.9, BOIS, 1.0, 0.35, (0.25, 0.5, 0.75))

    def _mur_os(self):
        """Peaux tendues derrière une charpente d'os et de défenses de mammouth."""
        self._mur_peaux()
        self._poteaux(38, 3.0, OS, 0.96, 0.5, (0.7,))
        # des mâchoires calées au pied du mur
        r = self.rng
        n = int(self.lw / 15)
        for i in range(n):
            x = int(self.w / 2 + (i - (n - 1) / 2) * 15 + r.integers(-2, 3))
            if abs(x - self.w / 2) > self.lw / 2 - 8:
                continue
            y = int(self.fond[0, x])
            for dy in range(-4, 5):
                for dx in range(-7, 8):
                    e = (dx / 7.0) ** 2 + (dy / 4.5) ** 2
                    if e <= 1:
                        t = 0.62 - 0.09 * dy - 0.15 * abs(dx) / 7 - (0.5 if abs(dx) < 2 and dy > 0 else 0)
                        self.img[y + dy, x + dx] = PAL[OS[int(np.clip(t * 4, 0, 3))]] if e < 0.78 else PAL["brun_2"]

    def _mur_torchis(self):
        """Terre et paille lissées à la main entre des poteaux, un clayonnage au pied."""
        r = self.rng
        d = self.jour * 0.80 + 0.10 + 0.10 * bruit(self.h, self.w, r, 15) + 0.05 * bruit(self.h, self.w, r, 5) + 0.04 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), TORCHIS)
        ys, xs = np.nonzero(self.paroi)
        for k in r.integers(0, len(ys), len(ys) // 90):
            c = PAL["sable_2" if self.jour[ys[k], xs[k]] > 0.5 else "terre_2"]
            for i in range(int(r.integers(2, 4))):
                if xs[k] + i < self.w and self.paroi[ys[k], xs[k] + i]:
                    self.img[ys[k], xs[k] + i] = c
        bas = self.paroi & (self.v < 0.30)
        claie = 0.5 + 0.5 * np.sin(self.yy * 1.5 + np.where((self.s // 7) % 2 == 0, 0, math.pi))
        teindre(self.img, bas, np.clip(self.jour * 0.5 + 0.30 * claie, 0.05, 0.99), BOIS)
        teindre(self.img, self.paroi & (np.abs(self.v - 0.30) * self.mur < 1), np.zeros((self.h, self.w)), ["brun_2"])
        self._poteaux(46, 3.0, BOIS, 1.0, 0.0, (0.86,))
        self._bandeau(0.88, 1.8, BOIS)

    def _mur_briques(self):
        """Rangs de briques crues, un enduit clair en bas, deux niches."""
        r = self.rng
        rang = np.floor((self.fond - self.yy) / 7)
        x = self.x + (rang % 2) * 8 + 400
        col = np.floor(x / 16)
        ton = np.sin(rang * 12.9898 + col * 78.233) * 43758.5453
        ton = (ton - np.floor(ton)) * 0.20 - 0.10
        joint = ((self.fond - self.yy) % 7 < 1) | (x % 16 < 1)
        d = self.jour * 0.70 + 0.16 + ton + 0.05 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), BRIQUE)
        teindre(self.img, self.paroi & joint, np.clip(self.jour * 0.6, 0, 0.99), ["nuit_1", "peau_1", "peau_2"])
        limite = 0.42 + 0.05 * bruit(1, self.w, r, 24)[0]
        enduit = self.paroi & (self.v < limite)
        de = self.jour * 0.60 + 0.26 + 0.06 * bruit(self.h, self.w, r, 12) + 0.03 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, enduit, np.clip(de, 0.02, 0.99), ["nuit_1", "terre_1", "terre_2", "terre_3", "terre_4", "sable_2"])
        frise = self.paroi & (np.abs(self.v - 0.30) * self.mur < 1.2)
        teindre(self.img, frise, np.clip(self.jour, 0, 0.99), ["peau_1", "ocre_rouge_1", "peau_3"])
        for cx in (-0.27, 0.27):
            dx = np.abs(self.x - cx * self.lw)
            haut = 0.60 + 0.20 * np.sqrt(np.clip(1 - (dx / 9) ** 2, 0, 1))
            niche = self.paroi & (dx < 9) & (self.v > 0.5) & (self.v < haut)
            teindre(self.img, niche, np.clip(0.95 - 1.6 * (self.v - 0.5) / 0.3, 0, 0.99), ["nuit_1", "peau_1", "peau_2"])
            teindre(self.img, self.paroi & (dx < 11) & (np.abs(self.v - 0.49) * self.mur < 1.2), np.zeros((self.h, self.w)), ["peau_4"])
        for cote in (-1, 1):         # l'angle des murs
            m = self.paroi & (np.abs(self.x - cote * self.lw / 2) < 4)
            teindre(self.img, m, np.clip(self.jour * 0.4, 0, 0.99), ["nuit_1", "peau_1", "peau_2"])

    def _mur_colombages(self):
        """Torchis chaulé entre des poteaux de chêne, croix de Saint-André, deux petites croisées, poutres au plafond."""
        r = self.rng
        clair = ["nuit_1", "terre_1", "terre_3", "terre_4", "sable_2", "sable_3"]
        d = self.jour * 0.95 + 0.24 + 0.05 * bruit(self.h, self.w, r, 14) + 0.03 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), clair)
        z = self.v * self.mur
        pas = self.lw / 8
        k = np.floor((self.x + self.lw / 2) / pas)
        u = (self.x + self.lw / 2) % pas
        bas, haut = 0.10 * self.mur, 0.46 * self.mur

        def bois(m, clarte=0.16):
            grain = 0.10 * np.sin(self.x * 0.9 + self.yy * 0.35 + 3 * np.sin(self.yy / 11))
            ombre = np.roll(m, 1, 1) & self.paroi & ~m
            teindre(self.img, ombre, np.zeros((self.h, self.w)), ["terre_1"])
            teindre(self.img, m & self.paroi, np.clip(self.jour * 0.8 + clarte + grain, 0.05, 0.99), BOIS)
        croix = ((k == 1) | (k == 6) | (k == 3) | (k == 4)) & (z > bas) & (z < haut)
        t = (z - bas) / (haut - bas) * pas
        bois(croix & (np.abs(u - t) < 3.4))
        bois(croix & (np.abs(pas - u - t) < 3.4))
        bois((np.minimum(u, pas - u) < 3.2) & (z < 0.86 * self.mur))
        for h, e in ((0.05, 4.5), (0.46, 3.4), (0.84, 4.5)):
            bois(np.abs(z - h * self.mur) < e, 0.22)
        for cx in (-0.313, 0.313):                       # croisées à petits carreaux
            dx = self.x - cx * self.lw
            m = self.paroi & (np.abs(dx) < 12) & (z > 0.52 * self.mur) & (z < 0.78 * self.mur)
            verre = np.clip(0.55 + 0.012 * (z - 0.52 * self.mur) - 0.01 * dx, 0, 0.99)
            teindre(self.img, m, verre, ["nuit_2", "ciel_1", "ciel_2", "ciel_3", "ciel_4"])
            plomb = (np.abs(dx) % 6 < 1) | (np.floor(z) % 7 == 0) | (np.abs(dx) > 10.5)
            teindre(self.img, m & plomb, np.zeros((self.h, self.w)), ["brun_2"])
        solive = (np.abs((self.x + 400) % 34 - 17) < 4) & (self.v > 0.88)
        bois(solive, 0.30)
        for cote in (-1, 1):
            bois(np.abs(self.x - cote * self.lw / 2) < 6, 0.05)

    def _mur_moderne(self):
        """Plâtre lisse et papier rayé ton sur ton, soubassement de bois peint, deux hautes fenêtres, une ampoule nue."""
        r = self.rng
        z = self.v * self.mur
        zero = np.zeros((self.h, self.w))
        clair = ["nuit_1", "terre_1", "terre_3", "terre_4", "sable_2", "sable_3"]
        raie = 0.05 * (np.floor((self.x + 400) / 7) % 2)
        d = self.jour * 0.80 + 0.30 + raie + 0.02 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), clair)
        bas = self.paroi & (z < 0.26 * self.mur)
        teindre(self.img, bas, np.clip(self.jour * 0.75 + 0.18, 0.02, 0.99), ["nuit_1", "peau_1", "peau_2", "peau_3", "peau_4"])
        panneau = bas & ((np.abs((self.x + 400) % 34 - 17) < 13) & (z > 6) & (z < 0.26 * self.mur - 5))
        contour = panneau & ~(np.roll(panneau, 1, 0) & np.roll(panneau, -1, 0) & np.roll(panneau, 1, 1) & np.roll(panneau, -1, 1))
        teindre(self.img, contour, zero, ["peau_2"])
        teindre(self.img, self.paroi & (np.abs(z - 0.26 * self.mur) < 1.6), zero, ["peau_4"])
        teindre(self.img, self.paroi & (np.abs(z - 0.26 * self.mur + 2.4) < 0.8), zero, ["peau_1"])
        teindre(self.img, self.paroi & (z > 0.93 * self.mur), np.clip(self.jour, 0, 0.99), ["peau_2", "peau_3", "peau_4"])
        for cx in (-0.30, 0.30):
            dx, y = self.x - cx * self.lw, z - 0.58 * self.mur
            cadre = self.paroi & (np.abs(dx) < 23) & (np.abs(y) < 0.27 * self.mur)
            verre = self.paroi & (np.abs(dx) < 20) & (np.abs(y) < 0.27 * self.mur - 3)
            teindre(self.img, cadre, zero, ["peau_4"])
            teindre(self.img, cadre & (dx > 20), zero, ["peau_2"])
            teindre(self.img, verre, np.clip(0.95 - (y / self.mur + 0.27) * 1.1, 0, 0.99), ["ciel_2", "ciel_3", "ciel_4"])
            teindre(self.img, verre & (np.abs(dx + y * 0.6 - 4) < 3.5), zero, ["ciel_4"])
            teindre(self.img, verre & ((np.abs(dx) < 1.2) | (np.abs(y - 6) < 1.0)), zero, ["peau_4"])
            teindre(self.img, self.paroi & (np.abs(dx) < 26) & (np.abs(y + 0.27 * self.mur) < 1.6), zero, ["peau_4"])
        dx, y = self.x, z - 0.66 * self.mur                # l'ampoule au bout de son fil
        teindre(self.img, self.paroi & (np.abs(dx) < 0.6) & (y > 5), zero, ["nuit_1"])
        halo = np.sqrt(dx ** 2 + y ** 2)
        teindre(self.img, self.paroi & (halo < 22) & (r.random((self.h, self.w)) < (1 - halo / 22) * 0.8), zero, ["sable_3"])
        teindre(self.img, self.paroi & (np.abs(dx) < 2) & (np.abs(y - 5) < 2.5), zero, ["peau_1"])
        teindre(self.img, self.paroi & (halo < 4.2), np.clip(1 - halo / 5, 0, 0.99), ["sable_3", "neige_2"])
        for cote in (-1, 1):
            teindre(self.img, self.paroi & (np.abs(self.x - cote * self.lw / 2) < 3), np.clip(self.jour * 0.6, 0, 0.99), ["peau_1", "peau_2"])

    def _mur_jardin(self):
        """La pièce moderne d'une tour-jardin : des plantes au pied des fenêtres et le long du plafond."""
        self._mur_moderne()
        r = self.rng
        z = self.v * self.mur
        verts = ["nuit_1", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
        touffes = [(cx * self.lw + dx, 0.31 * self.mur + r.uniform(-2, 3), r.uniform(4, 7)) for cx in (-0.30, 0.30) for dx in range(-24, 25, 6)]
        touffes += [(x, self.mur * (0.96 - abs(np.sin(x * 0.09)) * 0.14), r.uniform(3, 5.5)) for x in np.arange(-self.lw * 0.46, self.lw * 0.46, 5)]
        for x, y, e in touffes:
            d = np.hypot(self.x - x, (z - y) * 1.15) + r.random((self.h, self.w)) * 2.4
            m = self.paroi & (d < e)
            teindre(self.img, m, np.clip(0.55 + ((z - y) - (self.x - x) * 0.4) / (e * 2.6) + (r.random((self.h, self.w)) - 0.5) * 0.3, 0.05, 0.99), verts)
    def _mur_ouvrier(self):
        """Papier peint à rayures et petits bouquets, soubassement de bois peint, deux fenêtres à guillotine et
        leurs rideaux, la cheminée de brique au milieu, son manteau et son foyer éteint."""
        r = self.rng
        z, x = self.v * self.mur, self.x
        noir = np.zeros((self.h, self.w))
        papier = ["nuit_1", "vegetation_1", "terre_3", "terre_4", "sable_2", "sable_3"]
        raie = np.where((x + 400) % 14 < 7, 0.06, -0.04)
        d = self.jour * 0.62 + 0.34 + raie + 0.04 * bruit(self.h, self.w, r, 16)
        teindre(self.img, self.paroi, np.clip(d, 0.02, 0.99), papier)
        rang = np.floor(z / 11)
        u = (x + 403 + 7 * (rang % 2)) % 14
        fleur = self.paroi & ((np.abs(u - 7) + np.abs(z % 11 - 5)) < 2.2)
        teindre(self.img, fleur, np.clip(self.jour * 0.8, 0, 0.99), ["peau_2", "ocre_rouge_2", "peau_4"])
        teindre(self.img, self.paroi & (np.abs(u - 7) < 1) & (z % 11 < 3), np.clip(self.jour, 0, 0.99), ["vegetation_1", "vegetation_2", "vegetation_3"])
        # soubassement peint, sa moulure et la plinthe
        bas = 0.34 * self.mur
        lames = self.paroi & (z < bas)
        d = self.jour * 0.55 + 0.20 - 0.22 * ((x + 400) % 11 < 1) + 0.04 * (r.random((self.h, self.w)) - 0.5)
        teindre(self.img, lames, np.clip(d, 0.02, 0.99), ["nuit_1", "nuit_2", "lointain_1", "lointain_1", "lointain_2"])
        for h, e in ((bas, 2.2), (0.94 * self.mur, 2.6), (2.5, 2.8)):
            m = self.paroi & (np.abs(z - h) < e)
            teindre(self.img, m, np.clip(self.jour * 0.7 + 0.12 * np.sign(z - h) + 0.1, 0.02, 0.99), BOIS)
        # deux fenêtres à guillotine, rideaux de lin tirés
        for cx in (-0.31, 0.31):
            dx = x - cx * self.lw
            cadre = self.paroi & (np.abs(dx) < 17) & (z > 0.40 * self.mur) & (z < 0.86 * self.mur)
            teindre(self.img, cadre, np.clip(self.jour * 0.6 + 0.45, 0, 0.99), ["terre_2", "terre_4", "sable_2", "sable_3"])
            m = cadre & (np.abs(dx) < 14) & (z > 0.44 * self.mur) & (z < 0.83 * self.mur)
            teindre(self.img, m, np.clip(0.55 + 0.010 * (z - 0.44 * self.mur) - 0.01 * dx, 0, 0.99), ["nuit_2", "ciel_1", "ciel_2", "ciel_3", "ciel_4"])
            teindre(self.img, m & ((np.abs(dx) < 1) | (np.abs(z - 0.63 * self.mur) < 1.2)), noir, ["terre_4"])
            tombe = 6 + 5 * np.clip((z - 0.5 * self.mur) / (0.3 * self.mur), 0, 1)
            rideau = cadre & (np.abs(dx) > 17 - tombe) & (z > 0.42 * self.mur)
            pli = 0.55 + 0.25 * np.sin(dx * 1.5) + 0.2 * self.jour
            teindre(self.img, rideau, np.clip(pli, 0, 0.99), ["terre_3", "sable_1", "sable_2", "sable_3"])
            teindre(self.img, self.paroi & (np.abs(dx) < 19) & (np.abs(z - 0.87 * self.mur) < 1.3), noir, ["roux_4"])
        # la cheminée de brique, au milieu
        corps = self.paroi & (np.abs(x) < 25)
        rang = np.floor(z / 5)
        j = (z % 5 < 1) | ((x + 400 + 5 * (rang % 2)) % 10 < 1)
        t = np.sin(rang * 12.9898 + np.floor((x + 400 + 5 * (rang % 2)) / 10) * 78.233) * 43758.5453
        teindre(self.img, corps, np.clip(self.jour * 0.6 + 0.26 + (t - np.floor(t)) * 0.2 - 0.1, 0.02, 0.99), BRIQUE)
        teindre(self.img, corps & j, np.clip(self.jour * 0.6, 0, 0.99), ["nuit_1", "peau_1", "peau_2"])
        for cote in (-1, 1):
            teindre(self.img, self.paroi & (np.abs(x - cote * 25.5) < 1), noir, ["peau_1"])
        foyer = corps & (np.abs(x) < 14) & (z < 0.36 * self.mur - 4 * (np.abs(x) / 14) ** 2)
        teindre(self.img, self.paroi & (np.abs(x) < 17) & (z < 0.41 * self.mur), np.clip(self.jour * 0.7, 0, 0.99), ["nuit_1", "brun_2", "gris_2"])
        teindre(self.img, foyer, np.clip(0.5 - z / self.mur, 0, 0.99), ["nuit_1", "brun_1"])
        teindre(self.img, foyer & (z > 3) & (z < 11) & ((x + 400) % 4 < 1), noir, ["gris_2"])
        teindre(self.img, foyer & (np.abs(z - 11) < 1), noir, ["gris_3"])
        manteau = self.paroi & (np.abs(x) < 30) & (np.abs(z - 0.46 * self.mur) < 2.6)
        teindre(self.img, manteau, np.clip(0.55 + 0.2 * np.sign(z - 0.46 * self.mur) + 0.2 * self.jour, 0, 0.99), BOIS)
        # sur le manteau : une petite pendule et deux bougeoirs de laiton
        pied = 0.46 * self.mur + 2.6
        teindre(self.img, self.paroi & (np.abs(x) < 7 - 0.25 * (z - pied)) & (z > pied) & (z < pied + 14), np.clip(self.jour + 0.1, 0, 0.99), BOIS)
        teindre(self.img, self.paroi & (x ** 2 + (z - pied - 8) ** 2 < 14), noir, ["sable_3"])
        teindre(self.img, self.paroi & (np.abs(x) < 1) & (z > pied + 7) & (z < pied + 11), noir, ["nuit_1"])
        for cx in (-18, 18):
            teindre(self.img, self.paroi & (np.abs(x - cx) < np.where(z < pied + 2, 3, 1)) & (z > pied) & (z < pied + 6), noir, ["terre_4"])
            teindre(self.img, self.paroi & (np.abs(x - cx) < 1) & (z >= pied + 6) & (z < pied + 12), noir, ["sable_3"])

    # -------------------------------------------------------------- devant et côtés
    def peindre_bord(self):
        """Le mur coupé : son épaisseur vue de dessus, sur les côtés et devant, ouverte à la porte."""
        rampe = {"branches": BOIS, "peaux": PEAU, "chaume": PAILLE, "os": PEAU, "torchis": TORCHIS, "briques": BRIQUE, "colombages": BOIS, "moderne": PEAU, "jardin": PEAU}[self.c["style"]]
        rampe = {"branches": BOIS, "peaux": PEAU, "chaume": PAILLE, "os": PEAU, "torchis": TORCHIS, "briques": BRIQUE, "colombages": BOIS, "ouvrier": BRIQUE}[self.c["style"]]
        ep = CONF["dessin"]["bord"] * E
        r = self.rng
        n = float(self.c.get("exposant", 0))
        a, b = self.lw / 2, self.lh / 2
        yc = self.y0 - b

        # le mur s'amincit en remontant sur les côtés, jusqu'à se confondre avec celui du fond
        fuite = np.clip((self.yy - yc) / b, 0, 1) ** 0.45 if n else 1.0

        def dehors(e):
            e = e * fuite
            if n:
                return (np.abs(self.x) / (a + e)) ** n + np.abs((self.yy - yc) / (b + e * 0.8)) ** n <= 1
            return (np.abs(self.x) <= a + e) & (np.abs(self.yy - yc) <= b + e * 0.8)
        libre = ~self.sol & ~self.paroi
        bas = self.yy > (yc if n else yc - b)
        anneau = dehors(ep) & libre & bas
        porte = np.abs(self.x) < CONF["porte"]["demi_largeur"] * E
        d = 0.60 + 0.10 * bruit(self.h, self.w, r, 5) - 0.25 * np.abs(self.x) / a
        haut = dehors(ep * 0.62) & anneau
        teindre(self.img, anneau & ~porte, np.clip(d - 0.38, 0.05, 0.9), rampe)       # la tranche, dans l'ombre
        teindre(self.img, haut & ~porte, np.clip(d + 0.06, 0.1, 0.95), rampe)
        if self.c["style"] in ("branches", "peaux", "chaume", "os", "torchis"):
            # la tête des pieux plantés dans le mur
            tetes = 26 if self.c["style"] != "os" else 34
            for i in range(tetes):
                t = math.pi * (i + 0.5) / tetes
                e = 2 / n
                x = self.w / 2 + math.copysign(abs(math.cos(t)) ** e, math.cos(t)) * (a + ep * 0.3)
                y = yc + abs(math.sin(t)) ** e * (b + ep * 0.24)
                if abs(x - self.w / 2) < (CONF["porte"]["demi_largeur"] + 1) * E:
                    continue
                if math.sin(t) < 0.3:
                    continue
                self._tete(x, y, 2.6 if self.c["style"] != "os" else 3.2, OS if self.c["style"] == "os" and i % 2 == 0 else BOIS)
        else:
            joint = haut & ~porte & (((self.x + 400) % 16 < 1) | ((np.abs(self.x) > a) & (self.yy % 12 < 1)))
            teindre(self.img, joint, np.zeros((self.h, self.w)), ["peau_2"])
        # le seuil : la terre du dehors, éclairée, entre deux montants
        seuil = dehors(ep) & ~self.sol & porte & (self.yy > yc)
        d = 0.72 + 0.12 * bruit(self.h, self.w, r, 6)
        teindre(self.img, seuil, np.clip(d, 0, 0.99), ["terre_2", "terre_3", "terre_4", "sable_2"])
        for cote in (-1, 1):
            self._tete(self.w / 2 + cote * (CONF["porte"]["demi_largeur"] + 1.6) * E, self.y0 + 1, 4.0, OS if self.c["style"] == "os" else BOIS)

    def _tete(self, x, y, ray, rampe):
        for dy in range(-6, 9):
            for dx in range(-6, 7):
                px, py = int(x) + dx, int(y) + dy
                if not (0 <= px < self.w and 0 <= py < self.h):
                    continue
                e = math.hypot(dx, dy * 1.25)
                if e <= ray:
                    self.img[py, px] = PAL[rampe[-1 if dx - dy < 0 and e < ray * 0.7 else -2]]
                elif e <= ray + 1.0 or (abs(dx) <= ray and 0 < dy <= ray + 3):
                    self.img[py, px] = PAL[rampe[1 if rampe is not OS else 0]]

    def image(self):
        self.peindre_sol()
        self.peindre_mur()
        self.peindre_bord()
        return Image.fromarray(self.img)


# ------------------------------------------------------------------ meubles
class Dessin:
    """Petit dessin au trait plein, en pixels fins, avec un contour brun."""

    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w * E, h * E), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def c(self, nom):
        return tuple(int(v) for v in PAL[nom])

    def ellipse(self, x0, y0, x1, y1, nom):
        self.d.ellipse((x0, y0, x1, y1), fill=self.c(nom))

    def rect(self, x0, y0, x1, y1, nom):
        self.d.rectangle((x0, y0, x1, y1), fill=self.c(nom))

    def trait(self, pts, nom, ep=1):
        self.d.line(pts, fill=self.c(nom), width=ep)

    def poly(self, pts, nom):
        self.d.polygon(pts, fill=self.c(nom))

    def fini(self, contour="brun_2"):
        a = np.asarray(self.im).copy()
        plein = a[..., 3] > 0
        g = np.pad(plein, 1)
        bord = (g[:-2, 1:-1] | g[2:, 1:-1] | g[1:-1, :-2] | g[1:-1, 2:]) & ~plein
        a[bord] = PAL[contour]
        return Image.fromarray(a)


def tapis():
    """Natte de roseaux tressés, galon ocre, franges aux deux bouts."""
    o = Dessin(34, 22)
    r = np.random.default_rng(5)
    for y in range(4, 40):
        for x in range(6, 62):
            t = ((x // 4 + y // 3) % 2) * 2 + (y % 3 == 0)
            nom = ["sable_2", "sable_1", "terre_4", "sable_1"][t]
            if x < 10 or x > 57:
                nom = "peau_4" if (y // 3) % 2 else "peau_3"
            elif y in (8, 9, 34, 35):
                nom = "ocre_rouge_1" if (x // 4) % 2 else "peau_3"
            elif r.random() < 0.04:
                nom = "sable_3"
            o.im.putpixel((x, y), o.c(nom))
    for y in range(5, 40, 3):
        for x0, x1 in ((2, 5), (62, 65)):
            o.trait((x0, y, x1, y), "sable_1")
    return o.fini("terre_1")


def rondin():
    """Un rondin debout, pour s'asseoir."""
    o = Dessin(14, 14)
    o.rect(4, 8, 23, 21, "terre_2")
    o.ellipse(4, 15, 23, 26, "terre_2")
    for x, n in ((4, "terre_3"), (7, "terre_3"), (8, "terre_1"), (12, "terre_3"), (15, "terre_1"), (19, "terre_1"), (22, "terre_1")):
        o.trait((x, 11, x, 23 - abs(x - 13) // 4), n)
    o.ellipse(4, 2, 23, 13, "terre_3")
    o.ellipse(6, 3, 21, 12, "terre_4")
    o.ellipse(9, 5, 18, 10, "sable_1")
    o.ellipse(11, 6, 16, 9, "terre_4")
    o.trait((13, 7, 20, 5), "terre_2")
    return o.fini()


def table():
    """Table basse : une planche fendue posée sur deux billots."""
    o = Dessin(28, 18)
    for x in (8, 38):
        o.rect(x, 18, x + 9, 31, "terre_2")
        o.trait((x, 18, x, 31), "terre_3")
        o.trait((x + 9, 18, x + 9, 31), "terre_1")
        o.trait((x + 5, 22, x + 5, 31), "terre_1")
    o.poly([(3, 8), (52, 6), (53, 18), (2, 20)], "terre_3")
    o.poly([(2, 20), (53, 18), (53, 22), (3, 24)], "terre_1")
    for y, n in ((9, "terre_4"), (12, "terre_4"), (14, "terre_2"), (17, "terre_4")):
        o.trait((4, y + 1, 26, y), n)
        o.trait((26, y, 51, y - 1), n)
    o.ellipse(18, 11, 23, 14, "terre_2")
    o.ellipse(19, 12, 22, 13, "terre_1")
    # un bol de bois et deux noisettes
    o.ellipse(32, 6, 43, 14, "roux_2")
    o.ellipse(33, 6, 42, 11, "roux_4")
    o.ellipse(35, 7, 40, 10, "roux_1")
    o.rect(46, 12, 48, 13, "roux_4")
    o.rect(14, 15, 16, 16, "roux_4")
    return o.fini()


def panier():
    """Un panier rond d'osier, plein de noix."""
    o = Dessin(16, 14)
    for y in range(9, 26):
        demi = 13 - max(0, y - 14) ** 2 // 26
        for x in range(16 - demi, 16 + demi):
            t = ((x // 3 + y // 2) % 2) + (x > 20)
            o.im.putpixel((x, y), o.c(["sable_2", "sable_1", "terre_2"][t] if y % 2 else ["sable_1", "terre_3", "terre_2"][t]))
    o.ellipse(2, 3, 29, 14, "sable_1")
    o.ellipse(4, 4, 27, 13, "terre_1")
    for x, y in ((8, 7), (13, 5), (18, 6), (22, 8), (11, 9), (16, 9), (20, 10)):
        o.ellipse(x - 2, y - 1, x + 2, y + 2, "roux_3")
        o.rect(x - 1, y - 1, x, y, "roux_5")
    return o.fini()


def outils_pendus():
    """Chaque outil de l'outillage, debout, tel qu'il pend au râtelier (« pendus/<id>.png »), tiré de
    l'outil en main (outils/outils_en_main.py) ou, s'il n'y est pas, de son dessin du sac."""
    en_main = json.load(open(os.path.join(RACINE, "data", "outils_en_main.json")))
    angles = en_main["reglages"]["angles"]
    os.makedirs(os.path.join(SORTIE, "pendus"), exist_ok=True)
    couleurs = []
    for ident, r in outils_en_main.ressources_outils().items():
        o = en_main["outils"].get(ident)
        if o:
            bande = Image.open(os.path.join(RACINE, "assets", o["feuille"])).convert("RGBA")
            c = o["case"]
            # l'arc se tient par le milieu : à l'angle 0 il est déjà debout
            k = 0 if ident == "arc" else angles * 3 // 4
            im = bande.crop((k * c, 0, (k + 1) * c, c))
        else:
            icone = Image.open(os.path.join(RACINE, "assets", r["dessin_sac"])).convert("RGBA")
            im = outils_en_main.tourner(icone, (icone.width / 2, icone.height / 2), -45, -90, 56)
        im = im.crop(im.getbbox())
        # grille de 4 px, l'outil au milieu et en haut
        cadre = Image.new("RGBA", (-(-im.width // 4) * 4, -(-im.height // 4) * 4), (0, 0, 0, 0))
        cadre.paste(im, ((cadre.width - im.width) // 4 * 2, 0))
        cadre.save(os.path.join(SORTIE, "pendus", ident + ".png"))
        couleurs.append((o["feuille"] if o else r["dessin_sac"], "sprites/interieurs/pendus/%s.png" % ident))
    outils_en_main.palettes(couleurs)


def ratelier():
    """Deux fourches et deux barres, vides : le jeu y pend les outils qu'on y range."""
    o = Dessin(40, 36)
    for x in (5, 74):
        o.trait((x, 14, x, 69), "terre_2", 3)
        o.trait((x - 1, 14, x - 1, 69), "terre_3")
        o.trait((x, 14, x - 4, 6), "terre_2", 2)
        o.trait((x, 14, x + 4, 6), "terre_2", 2)
    for y in (12, 42):
        o.trait((2, y, 77, y - 1), "terre_3", 3)
        o.trait((2, y - 1, 77, y - 2), "terre_4")
    for x in (14, 31, 49, 66):
        for y in (12, 42):
            o.rect(x - 1, y - 3, x + 1, y + 2, "sable_1")
    return o.fini()


def de_l_atelier(ident, w, h, cadre):
    """La pièce de l'atelier, sans l'ombre qu'elle porte sur la peau, réduite à la taille d'un meuble."""
    a = np.asarray(Image.open(os.path.join(RACINE, "assets", "props", "atelier", ident + "_0.png")).convert("RGBA")).copy()
    ombre = PAL["peau_3"][:3]
    # l'ombre : des pixels de cette teinte reliés au vide
    vide = a[..., 3] == 0
    teinte = (a[..., :3] == ombre).all(-1) & ~vide
    while True:
        g = np.pad(vide, 1, constant_values=True)
        neuf = (g[:-2, 1:-1] | g[2:, 1:-1] | g[1:-1, :-2] | g[1:-1, 2:]) & teinte & ~vide
        if not neuf.any():
            break
        vide |= neuf
    a[vide] = 0
    ys, xs = np.nonzero(~vide)
    p = Image.fromarray(a[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    # couleur la plus présente dans chaque petit carré : la palette reste exacte
    src = np.asarray(p)
    out = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        for x in range(w):
            bloc = src[y * src.shape[0] // h:max((y + 1) * src.shape[0] // h, y * src.shape[0] // h + 1),
                       x * src.shape[1] // w:max((x + 1) * src.shape[1] // w, x * src.shape[1] // w + 1)].reshape(-1, 4)
            c, n = np.unique(bloc, axis=0, return_counts=True)
            out[y, x] = c[n.argmax()]
    im = Image.new("RGBA", (cadre[0] * E, cadre[1] * E), (0, 0, 0, 0))
    im.paste(Image.fromarray(out), ((im.width - w) // 2, im.height - h))
    return im


def a_la_palette(im):
    """Ramène chaque couleur à la plus proche de la palette de l'âge, hors couleurs réservées au feu."""
    d = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json")))
    noms = [n for n in d["couleurs"] if n not in d["reservees_feu"]]
    pal = np.array([[int(d["couleurs"][n].lstrip("#")[k:k + 2], 16) for k in (0, 2, 4)] for n in noms])
    a = np.array(im.convert("RGBA"))
    ecart = ((a[:, :, None, :3].astype(int) - pal) ** 2 * np.array([2, 4, 3])).sum(-1)
    a[:, :, :3] = pal[ecart.argmin(-1)]
    a[a[:, :, 3] == 0] = 0
    return Image.fromarray(a, "RGBA")


def seuil():
    """La sortie : le jour qui tombe sur le pas de la porte."""
    o = Dessin(CONF["porte"]["demi_largeur"] * 2, 12)
    w, h = o.im.size
    r = np.random.default_rng(9)
    for y in range(h):
        for x in range(w):
            bord = 2 + (h - y) * 0.4
            if bord <= x < w - bord:
                o.im.putpixel((x, y), o.c("terre_4" if r.random() < 0.15 + 0.7 * (1 - y / h) else "sable_2"))
    return o.im


def main():
    os.makedirs(SORTIE, exist_ok=True)
    for i, (ident, c) in enumerate(CONF["batiments"].items()):
        Piece(ident, c, 100 + i).image().save(os.path.join(SORTIE, ident + ".png"))
    for nom, im in (("tapis", tapis()), ("rondin", rondin()), ("table", table()), ("ratelier", ratelier()), ("seuil", seuil()),
                    ("jarre", a_la_palette(de_l_atelier("pot", 28, 30, (16, 16)))), ("panier", panier()),
                    ("lampe", a_la_palette(de_l_atelier("lampe_graisse", 22, 18, (12, 12)))),
                    ("disque", a_la_palette(de_l_atelier("disque_ciel", 28, 28, (16, 16)))),
                    ("plan", a_la_palette(de_l_atelier("plan_geometre", 28, 22, (16, 12))))):
        im.save(os.path.join(SORTIE, nom + ".png"))
    outils_pendus()


if __name__ == "__main__":
    main()
