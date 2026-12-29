#!/usr/bin/env python3
"""Ce que PixelLab ne dessine pas dans la cinématique d'ouverture : le logo, les oiseaux, les bouffées de fumée et
les villageois du premier village (gens de la tribu rhabillés). Décors et autres personnages :
outils/pixellab/integrer_cinematique.py. Couleurs ramenées aux palettes de data/palettes/.
Usage : python3 outils/assets_cinematique.py [nom…] ; le logo (« logos », cinq langues) demande la police Cinzel (licence libre OFL,
github.com/google/fonts, ofl/cinzel) : CINZEL=/chemin/Cinzel.ttf."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "cinematique")
L, H = 1280, 456
PAL = {}
for nom in ("prehistoire", "prehistoire_pixellab", "antiquite", "antiquite_pixellab", "cinematique"):
    with open(os.path.join(RACINE, "data", "palettes", nom + ".json"), encoding="utf-8") as f:
        PAL.update(json.load(f)["couleurs"])
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32
Y, X = np.mgrid[0:H, 0:L].astype(float)
HERBE = ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"]


def rvb(nom):
    c = PAL[nom]
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


TEINTES = np.array(sorted({rvb(n)[:3] for n in PAL if not n.startswith("volute")}), np.int32)
_proche = np.zeros((64, 64, 64), np.uint8)
_g = np.stack(np.meshgrid(*[np.arange(64) * 4 + 2] * 3, indexing="ij"), -1).reshape(-1, 3)
_proche[:] = np.concatenate([((b[:, None] - TEINTES[None]) ** 2 @ np.array([3, 4, 2])).argmin(1)
                             for b in np.array_split(_g, 64)]).reshape(64, 64, 64)


def ramener(a):
    """Chaque pixel prend la teinte la plus proche des palettes ; la transparence est franche."""
    exact = {t: i for i, t in enumerate(map(tuple, TEINTES))}
    plat = a[..., 0].astype(int) << 16 | a[..., 1].astype(int) << 8 | a[..., 2]
    connus = np.isin(plat, [t[0] << 16 | t[1] << 8 | t[2] for t in exact])
    r = TEINTES[_proche[a[..., 0] >> 2, a[..., 1] >> 2, a[..., 2] >> 2]].astype(np.uint8)
    out = a.copy()
    out[..., :3] = np.where(connus[..., None], a[..., :3], r)
    out[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    out[out[..., 3] == 0] = 0
    return out


def grille(graine, u, v):
    """Bruit doux de 0 à 1 lu en des points quelconques."""
    g = np.random.default_rng(graine).random((256, 256))
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int)
    tu, tv = u - iu, v - iv
    tu, tv = tu * tu * (3 - 2 * tu), tv * tv * (3 - 2 * tv)
    f = lambda a, b: g[(iv + b) & 255, (iu + a) & 255]
    return (f(0, 0) * (1 - tu) + f(1, 0) * tu) * (1 - tv) + (f(0, 1) * (1 - tu) + f(1, 1) * tu) * tv


def bruit(graine, maille, octaves=5, etire=1.0, x=None, y=None):
    x, y = X if x is None else x, Y if y is None else y
    t, p, r = 0.0, 0.0, 1.0
    for k in range(octaves):
        t = t + r * grille(graine + 31 * k, x / (maille * etire) + 9.7 * k, y / maille + 5.3 * k)
        p, r, maille = p + r, r * 0.52, maille / 2
    return t / p


class Toile:
    def __init__(self, l=L, h=H):
        self.p = np.zeros((h, l, 4), np.uint8)

    def rampe(self, v, noms, masque=None):
        h, l = self.p.shape[:2]
        v = np.clip(np.broadcast_to(v, (h, l)), 0, 0.9999) * (len(noms) - 1)
        s = np.tile(BAYER, (h // 4 + 1, l // 4 + 1))[:h, :l]
        t = np.array([rvb(n) for n in noms], np.uint8)[np.clip(np.floor(v) + (v % 1 > s), 0, len(noms) - 1).astype(int)]
        if masque is None:
            self.p[:] = t
        else:
            self.p[masque] = t[masque]

    def aplat(self, masque, nom):
        self.p[masque] = rvb(nom)

    def rect(self, x, y, l, h, nom):
        x0, y0 = max(0, int(x)), max(0, int(y))
        self.p[y0:max(y0, int(y + h)), x0:max(x0, int(x + l))] = rvb(nom)

    def ombrer(self, masque, force):
        """Assombrit vers le bleu de la nuit ce qui est déjà peint (force de 0 à 1, par pixel ou unique)."""
        f = np.broadcast_to(force, masque.shape)[masque][:, None]
        n = np.array(rvb("nuit_1")[:3])
        self.p[masque, :3] = (self.p[masque, :3] * (1 - f) + n * f).astype(np.uint8)

    def poser(self, im, x, y, ombre=0.45, teinte=None):
        """Pose une image par son pied (x, y), avec l'ombre de son contact au sol."""
        a = np.array(im.convert("RGBA"))
        if teinte:
            c, k = np.array(rvb(teinte[0])[:3]), teinte[1]
            a[..., :3] = (a[..., :3] * (1 - k) + c * k).astype(np.uint8)
        h, l = a.shape[:2]
        x0, y0 = int(x - l / 2), int(y - h)
        if ombre:
            base = np.nonzero(a[-max(4, h // 6):, :, 3].max(0) > 0)[0]
            if len(base):
                bx, bl = x0 + (base[0] + base[-1]) / 2, (base[-1] - base[0]) / 2 + 6
                hh, ll = self.p.shape[:2]
                yy, xx = np.mgrid[0:hh, 0:ll]
                d = np.hypot((xx - bx - bl * 0.18) / (bl * 1.15), (yy - y + 3) / max(4, bl * 0.3))
                m = (d < 1) & (self.p[..., 3] > 0)
                self.ombrer(m, ombre * np.clip(1.6 - 1.4 * d, 0, 1))
        self.coller(a, x0, y0)

    def coller(self, a, x0, y0):
        h, l = a.shape[:2]
        hh, ll = self.p.shape[:2]
        sy, sx = max(0, -y0), max(0, -x0)
        a = a[sy:max(sy, min(h, hh - y0)), sx:max(sx, min(l, ll - x0))]
        if a.size == 0:
            return
        z = self.p[y0 + sy:y0 + sy + a.shape[0], x0 + sx:x0 + sx + a.shape[1]]
        m = a[..., 3] > 127
        z[m] = a[m]

    def sauver(self, nom, palette=True):
        a = ramener(self.p) if palette else self.p
        Image.fromarray(a).save(os.path.join(SORTIE, nom + ".png"))
        print(nom, a.shape[1], a.shape[0])


# ------------------------------------------------------------------ la clairière de la tribu
SOL = 236               # l'horizon proche de la clairière
FEU = (640, 372)        # le foyer, au centre


# ------------------------------------------------------------------ bâtir
PIERRE = ("pierre_2", "pierre_1", "roche_ombre", "gris_2")
DORE = ("or_4", "or_3", "or_2", "or_1")
BRIQUE = ("brique_3", "brique_2", "brique_1", "suie_1")
TUILE = ("brique_3", "brique_2", "brique_1")
CHAUME = ("sable_3", "sable_2", "sable_1")
ARDOISE = ("lointain_1", "ciel_1", "nuit_2")


# ------------------------------------------------------------------ les champs


ROUGE = ("ocre_rouge_2", "ocre_rouge_1")
BLEU = ("neon_2", "neon_1")


def oiseaux():
    """Un oiseau au loin, quatre temps du battement d'ailes."""
    t = Toile(64, 12)
    for i, h in enumerate((-4, -1, 3, -1)):
        for d in range(-7, 8):
            y = 6 + h * (abs(d) / 7) ** 0.8 - (1.4 if 1 < abs(d) < 5 else 0)
            t.rect(i * 16 + 8 + d, y, 1, 2 if abs(d) < 4 else 1, "nuit_2")
    t.sauver("oiseau")


GRIS = [int(PAL["volute_%d" % k][:2], 16) for k in (4, 3, 2, 1)]


def bouffees():
    """Des volutes de fumée en gris, teintées par le jeu : 18 grosseurs (2 à 36 px) sur 4 formes, sans jamais agrandir un pixel."""
    im = np.zeros((4 * 84, 18 * 84, 4), np.uint8)
    y, x = np.mgrid[-42:42, -42:42] + 0.5
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    for v in range(4):
        rng = np.random.default_rng(60 + v)
        lobes = [(0.0, 0.0, 0.62)] + [(0.52 * np.cos(a), 0.46 * np.sin(a), rng.uniform(0.3, 0.5)) for a in np.arange(9) * 0.7 + rng.uniform(0, 0.5, 9)]
        for i in range(18):
            r = 2.0 * (i + 1)
            haut = np.full(x.shape, -1.0)       # la hauteur du nuage, pour l'éclairer d'en haut à gauche
            jour = np.zeros(x.shape)
            for lx, ly, lr in lobes:
                dx, dy = (x / r - lx) / lr, (y / r - ly) / lr
                z = np.sqrt(np.clip(1 - dx * dx - dy * dy, 0, 1)) * lr
                m = (dx * dx + dy * dy < 1) & (z > haut)
                haut = np.where(m, z, haut)
                jour = np.where(m, 0.5 - 0.3 * dx - 0.42 * dy, jour)
            n = jour * 3 + (np.tile(trame, (21, 21)) - 0.5) * 0.9
            gris = np.select([n > 2.1, n > 1.2, n > 0.45], GRIS[:3], GRIS[3])
            case = im[v * 84:v * 84 + 84, i * 84:i * 84 + 84]
            case[..., :3] = gris[..., None]
            case[..., 3] = (haut >= 0) * 255
    Image.fromarray(im).save(os.path.join(SORTIE, "bouffees.png"))


# ------------------------------------------------------------------ la même clairière, d'âge en âge


def vetir(sorte, sortie, tissu, jambes, robe=False, coiffe=None, ceinture="terre_1", bord=None, vues=("",)):
    """Un personnage au manteau long rhabillé pour son époque, dans les vues demandées : le manteau devient une tunique
    ou une robe, les jambes des chausses. Peau, visage et gestes restent ceux du jeu."""
    peau = [(222, 148, 103), (147, 72, 60), (120, 52, 52), (189, 98, 72)]
    ton_t, ton_j = (np.array([rvb(n) for n in noms], np.uint8) for noms in (tissu, jambes))
    for vue in vues:
        im = np.array(Image.open(os.path.join(RACINE, "assets", "sprites", "tribu_pl_%s_vetement_chaud%s.png" % (sorte, vue))).convert("RGBA"))[:400, :720]
        c = im.shape[1] // 9
        out = np.zeros((5 * (c + 8), 9 * c, 4), np.uint8)
        yy, xx = np.mgrid[0:c, 0:c]
        for j in range(5):
            for i in range(9):
                f = im[j * c:j * c + c, i * c:i * c + c].copy()
                plein = f[..., 3] > 0
                if plein.sum() < 60:
                    continue
                ys, xs = np.nonzero(plein)
                haut, bas = ys.min(), ys.max()
                taille = bas - haut
                cou, ourlet = haut + int(taille * 0.31), bas - int(taille * 0.24)
                l = f[..., :3].astype(int).sum(-1) / 3
                chair = np.zeros((c, c), bool)
                for t in peau:
                    chair |= np.abs(f[..., :3].astype(int) - t).sum(-1) < 14
                rang = lambda n: np.clip((l - 22) / 112 * n, 0, n - 1).astype(int)
                corps = plein & ~chair & (yy > cou) & (yy <= ourlet) & (l > 14)
                f[corps] = ton_t[rang(len(ton_t))][corps]
                bas_ = plein & ~chair & (yy > ourlet) & (yy < bas - 5) & (l > 14)
                f[bas_] = ton_j[rang(len(ton_j))][bas_]
                if robe and j != 2:          # le tissu tombe droit jusqu'aux chevilles
                    g = (yy > ourlet - 3) & plein
                    hx = np.nonzero(g[ourlet - 2:ourlet + 1].any(0))[0]
                    if len(hx):
                        for y in range(ourlet - 1, bas - 2):
                            q = (y - ourlet) / max(1, bas - ourlet)
                            px = np.nonzero(plein[y])[0]
                            a = min(hx[0] - q * 2, px[0] if len(px) else 99); b = max(hx[-1] + q * 2, px[-1] if len(px) else 0)
                            a, b = int(round(a)), int(round(b))
                            for x in range(max(0, a), min(c - 1, b) + 1):
                                k = (x - a) / max(1, b - a)
                                n = len(ton_t) - 1.4 - 2.6 * k + 0.9 * np.sin(x * 1.5 + q)
                                f[y, x] = rvb("brun_1") if x in (a, b) or y == bas - 3 else ton_t[int(np.clip(n, 0, len(ton_t) - 1))]
                            if bord and y in (bas - 5, bas - 6):
                                f[y, a + 1:b] = rvb(bord)
                elif bord:
                    f[(yy == ourlet - 1) & corps] = rvb(bord)
                if ceinture:
                    mil = (xs.min() + xs.max()) / 2
                    f[(yy == haut + int(taille * 0.56)) & corps & ((np.abs(xx - mil) < 8) | (vue == ""))] = rvb(ceinture)
                d = np.zeros((c + 8, c, 4), np.uint8); d[8:] = f
                tete = xs[ys < haut + 12]
                cx, o = int(round((tete.min() + tete.max()) / 2)), haut + 8
                def r_(x, y, w, h, n):
                    d[max(0, y):max(0, y + h), max(0, x):max(0, x + w)] = rvb(n)
                if coiffe == "paille":
                    r_(cx - 5, o - 3, 11, 6, "sable_2"); r_(cx - 4, o - 4, 9, 1, "sable_3"); r_(cx - 5, o + 1, 11, 2, "terre_2")
                    r_(cx - 11, o + 3, 23, 2, "sable_2"); r_(cx - 11, o + 3, 13, 1, "sable_3"); r_(cx - 9, o + 5, 19, 1, "terre_3")
                elif coiffe:                 # un linge ou un capuchon sur les cheveux
                    clair, moyen, ombre = coiffe
                    chev = (d[..., 3] > 0) & (np.mgrid[0:c + 8, 0:c][0] < o + int(taille * 0.27))
                    v = d[..., :3].astype(int).sum(-1) / 3
                    for t in peau:
                        chev &= np.abs(d[..., :3].astype(int) - t).sum(-1) >= 14
                    yy2, xx2 = np.mgrid[0:c + 8, 0:c]
                    if vue != "_dos":
                        visage = (yy2 > o + 8) & ((xx2 > cx + 1) if vue == "" else (np.abs(xx2 - cx) < 6))
                        chev &= ~visage
                    lum = (cx - xx2) * 0.05 + (o + 8 - yy2) * 0.06
                    for m, n in ((lum > 0.35, clair), ((lum <= 0.35) & (lum > -0.3), moyen), (lum <= -0.3, ombre)):
                        d[chev & m] = rvb(n)
                    creux = chev & ~np.roll(d[..., 3] > 0, 1, 0)
                    d[creux] = rvb("brun_1")
                out[j * (c + 8):(j + 1) * (c + 8), i * c:i * c + c] = d
        a = ramener(out)
        Image.fromarray(a).save(os.path.join(SORTIE, sortie + vue + ".png"))
    print(sortie, a.shape[1], a.shape[0])


LIN = ["terre_2", "terre_4", "sable_2", "sable_3", "blanc_chaud"]
BLANC = ["or_1", "or_3", "or_4", "blanc_chaud", "blanc_chaud"]
BLEU = ["neon_1", "ciel_1", "lointain_1", "ciel_2", "ciel_3"]
GARANCE = ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_3", "ocre_rouge_3"]
OCRE = ["terre_1", "terre_2", "or_1", "or_2", "or_3"]
OLIVE = ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
CHAUSSE = ["brun_1", "terre_1", "terre_2", "terre_3"]
LINGE = ("blanc_chaud", "blanc_chaud", "ciel_4")


def costumes():
    # le village des premiers cultivateurs : lin et laine tissés
    vetir("homme", "tisse_h", LIN, CHAUSSE, False, None, "terre_1", "ocre_rouge_2")
    vetir("homme", "tisse_h2", OCRE, CHAUSSE, False, None, "brun_1", "sable_3", vues=("", "_face", "_dos"))
    vetir("femme", "tisse_f", LIN, CHAUSSE, True, None, "ocre_rouge_2", "ocre_rouge_2", vues=("", "_face", "_dos"))
    vetir("femme", "tisse_f2", GARANCE, CHAUSSE, True, None, "sable_3", "sable_3")
    vetir("enfant", "tisse_e", LIN, CHAUSSE, False, None, "terre_1", vues=("", "_face", "_dos"))


# ------------------------------------------------------------------ des maisons en volume, plantées dans leur sol


CHAUX = ("sable_3", "terre_4", "terre_3", "terre_1")


# ------------------------------------------------------------------ le titre
# le titre dans chaque langue : texte, police (variable d'environnement), graisse, corps, place entre les signes
TITRES = {"": ("L'AUBE DES ÂGES", "CINZEL", 800, 86, 0), "en": ("THE DAWN OF AGES", "CINZEL", 800, 74, 0),
          "de": ("MORGENRÖTE DER ZEITALTER", "CINZEL", 800, 48, 0),
          "zh": ("纪元黎明", "SERIF_SC", 900, 90, 40), "ja": ("時代の夜明け", "SERIF_JP", 900, 88, 18)}


def logos():
    """Le logo dans les cinq langues ; SERIF_SC et SERIF_JP : Noto Serif SC et JP (licence libre OFL)."""
    for langue in TITRES:
        logo(langue)


def logo(langue=""):
    """Le titre du jeu : lettres d'or taillées, le soleil qui se lève derrière, et sous elles la frise des âges.
    Lettres : Cinzel (Natanael Gama, licence libre OFL), passée en paramètre de l'environnement CINZEL."""
    from PIL import ImageFont
    l, h = 880, 332
    t = Toile(l, h)
    yy, xx = np.mgrid[0:h, 0:l].astype(float)
    cx, cy = l / 2 - 0.5, 132.0
    # l'aube : un demi-soleil et ses rayons ciselés, alternés longs et courts
    r, an = np.hypot(xx - cx, yy - cy), np.arctan2(cy - yy, xx - cx)
    haut = yy < cy
    k = an / np.pi * 24
    ecart = np.abs(k - np.round(k)) * np.pi / 24 * r
    long = np.where(np.round(k) % 2 == 0, 126, 96)
    rayon = haut & (r > 62) & (r < long) & (ecart < 5.5 * (1 - (r - 62) / (long - 62)) + 0.4)
    cerne = haut & (r > 60) & (r < long + 4) & (ecart < 5.5 * (1 - (r - 62) / (long - 60)) + 2.6)
    t.aplat(cerne, "nuit_1")
    t.rampe(0.95 - (r - 62) / 90 + 0.25 * np.sign(np.round(k) - k), ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], rayon)
    t.aplat(haut & (r < 57), "nuit_1"); t.rampe(1.0 - r / 74 + 0.1 * (cy - yy) / 55, ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], haut & (r < 54))
    t.aplat(haut & (np.abs(r - 47) < 1), "or_1"); t.aplat(haut & (np.abs(r - 36) < 0.8), "or_2")
    # les lettres
    titre, fichier, graisse, corps, espace = TITRES[langue]
    police = ImageFont.truetype(os.environ[fichier], corps); police.set_variation_by_axes([graisse])
    im = Image.new("L", (l, h)); d = ImageDraw.Draw(im); d.fontmode = "1"
    if espace:                                         # chinois, japonais : signe par signe, bien écartés
        x = l / 2 - (sum(police.getlength(c) for c in titre) + espace * (len(titre) - 1)) / 2
        for c in titre:
            d.text((x, 190), c, 255, police, "lm")
            x += police.getlength(c) + espace
    else:
        d.text((l / 2, 190), titre, 255, police, "mm")
    m = np.array(im) > 127
    from scipy.ndimage import binary_dilation, distance_transform_edt
    fond = binary_dilation(m, iterations=5)
    ombre = np.roll(fond, (5, 0), (0, 1))
    t.aplat(ombre, "nuit_1"); t.aplat(fond, "nuit_1"); t.aplat(binary_dilation(m, iterations=3), "or_1"); t.aplat(binary_dilation(m, iterations=2), "brun_1")
    prof = np.minimum(distance_transform_edt(m), 6)
    gy, gx = np.gradient(prof)
    b = bruit(900, 12, 4, 1.0, xx, yy)
    lum = 0.56 - 0.42 * gx - 0.62 * gy * 0 + 0.55 * gy + 0.30 * (190 - yy) / 40 * 0.5 + 0.35 * (b - 0.5)
    t.rampe(lum, ["or_1", "or_2", "or_2", "or_3", "or_4", "blanc_chaud"], m)
    fente = m & (np.abs(bruit(901, 26, 3, 1.0, xx, yy) - 0.5) < 0.008) & (prof > 1)
    t.aplat(fente, "or_1")
    # le filet et la frise des âges, en médaillons de pierre et d'or
    y0 = 276
    t.rect(70, y0 - 3, l - 140, 7, "nuit_1"); t.rect(74, y0 - 1, l - 148, 3, "or_2"); t.rect(74, y0 - 1, l - 148, 1, "or_4")
    for s in (-1, 1):                                  # les bouts en volute
        for a in np.linspace(0, 4.4 * np.pi, 240):
            q = 17 - a * 1.1
            x, y = cx + s * (l / 2 - 74 + 1 + q * np.sin(a) * 1.0), y0 - 17 + 17 - q * np.cos(a) + (q - 17) * 0 + 0
            t.rect(x - 2, y - 2 + 17 - 17, 5, 5, "nuit_1")
        for a in np.linspace(0, 4.4 * np.pi, 240):
            q = 17 - a * 1.1
            x, y = cx + s * (l / 2 - 74 + 1 + q * np.sin(a)), y0 - q * np.cos(a)
            t.rect(x - 1, y - 1, 3, 3, "or_2"); t.rect(x - 1, y - 1, 2, 1, "or_4")
    n = 7
    for i in range(n):
        x = cx + (i - 3) * 92
        r = np.hypot(xx - x, yy - y0)
        t.aplat(r < 27, "nuit_1"); t.rampe(0.6 + (x - xx + y0 - yy) / 60, ["or_1", "or_2", "or_3", "or_4", "blanc_chaud"], r < 24.5); t.aplat(r < 20.5, "or_1"); t.rampe(0.35 + 0.4 * (b - 0.5) + (yy - y0) / 90, ["nuit_1", "nuit_2", "brun_1"], r < 19.5)
        _signe(t, i, x, y0)
        if i < n - 1:
            q = np.abs(xx - x - 46) + np.abs(yy - y0)
            t.aplat(q < 9, "nuit_1"); t.aplat(q < 7, "or_2"); t.aplat((q < 7) & (yy < y0) & (xx < x + 46), "blanc_chaud"); t.aplat((q < 7) & (yy < y0) & (xx >= x + 46), "or_4")
    a = ramener(t.p)
    Image.fromarray(a).save(os.path.join(SORTIE, "logo%s.png" % (langue and "_" + langue))); print("logo", langue, l, h)


def _signe(t, i, x, y):
    """Un signe par âge : la main, le feu, l'épi, la colonne, l'épée, la roue dentée, l'étoile."""
    h, l = t.p.shape[:2]
    im = Image.new("L", (l, h)); d = ImageDraw.Draw(im); d.fontmode = "1"
    x = int(x)
    if i == 0:
        d.ellipse((x - 6, y - 1, x + 6, y + 12), 255)
        for a, b in ((-6, -8), (-2, -12), (2, -12), (6, -8)):
            d.line([(x + a * 0.7, y + 4), (x + a, y + b)], 255, 3)
        d.line([(x - 4, y + 7), (x - 11, y)], 255, 3)
    elif i == 1:
        d.polygon([(x, y - 14), (x + 5, y - 5), (x + 8, y - 8), (x + 10, y + 4), (x + 5, y + 12), (x - 5, y + 12), (x - 10, y + 4), (x - 7, y - 5), (x - 3, y - 2)], 255)
    elif i == 2:
        d.line([(x, y + 14), (x, y - 12)], 255, 2)
        for k in range(5):
            for s in (-1, 1):
                d.ellipse((x + s * 5 - 3, y - 12 + k * 4, x + s * 5 + 3, y - 7 + k * 4), 255)
    elif i == 3:
        d.rectangle((x - 9, y - 13, x + 9, y - 10), 255); d.rectangle((x - 10, y + 10, x + 10, y + 13), 255)
        for k in (-6, 0, 6):
            d.rectangle((x + k - 1, y - 9, x + k + 1, y + 9), 255)
    elif i == 4:
        d.polygon([(x, y - 15), (x + 2, y - 12), (x + 2, y + 4), (x - 2, y + 4), (x - 2, y - 12)], 255); d.rectangle((x - 7, y + 4, x + 7, y + 6), 255); d.rectangle((x - 1, y + 6, x + 1, y + 13), 255); d.ellipse((x - 3, y + 11, x + 3, y + 16), 255)
    elif i == 5:
        for a in np.arange(8) * np.pi / 4:
            d.line([(x, y), (x + 14 * np.cos(a), y + 14 * np.sin(a))], 255, 5)
        d.ellipse((x - 10, y - 10, x + 10, y + 10), 255); d.ellipse((x - 4, y - 4, x + 4, y + 4), 0)
    else:
        d.polygon([(x, y - 15), (x + 3, y - 3), (x + 14, y), (x + 3, y + 3), (x, y + 15), (x - 3, y + 3), (x - 14, y), (x - 3, y - 3)], 255)
    m = np.array(im) > 127
    yy = np.mgrid[0:h, 0:l][0]
    t.aplat(np.roll(m, (1, 1), (0, 1)), "nuit_1"); t.rampe(0.85 - (yy - y + 12) / 36, ["or_2", "or_3", "or_4", "blanc_chaud"], m)


# ------------------------------------------------------------------ ciels et lointains


# ------------------------------------------------------------------ la grotte et sa montagne


# ------------------------------------------------------------------ le futur


# ------------------------------------------------------------------ la bataille : terre soulevée, souffle des canons


def _nuee(l, h, boules, graine, teintes, usure, jour=(0.45, -0.75), trouble=0.5):
    """Une nuée peinte : des boules (x, y, rayon) fondues en un seul volume, bords déchirés par le bruit, éclairées
    de côté, en aplats. « usure » de 0 à 1 : elle se troue et s'efface."""
    y, x = np.mgrid[0:h, 0:l] + 0.5
    b1, b2 = bruit(graine, 22, 4, x=x, y=y) - 0.5, bruit(graine + 7, 22, 4, x=x, y=y) - 0.5
    fin = bruit(graine + 13, 9, 3, x=x, y=y)
    u, v = x + b1 * 60 * trouble, y + b2 * 60 * trouble
    z = np.zeros((h, l))
    for bx, by, r in boules:
        d = 1 - ((u - bx) ** 2 + (v - by) ** 2) / max(1.0, r * r)
        z = np.maximum(z, np.sqrt(np.clip(d, 0, 1)) * r)
    rmax = max(1.0, max(b[2] for b in boules))
    plein = z / rmax > 0.10 + 0.25 * (fin - 0.4) + usure * (0.35 + 1.1 * fin)
    moyen = bruit(graine + 21, 17, 2, x=x, y=y)
    relief = z * 0.8 + (moyen + 0.05 * fin) * rmax * 0.9
    gy, gx = np.gradient(relief)
    n = np.sqrt(gx * gx + gy * gy + 1.6)
    clair = 0.42 + (-gx * jour[0] - gy * jour[1]) / n * 0.42 + 0.3 * (0.5 - y / h)
    trame = np.tile(BAYER, (h // 4 + 1, l // 4 + 1))[:h, :l]
    k = np.clip((clair + (trame - 0.5) * 0.06) * len(teintes), 0, len(teintes) - 1).astype(int)
    im = np.zeros((h, l, 4), np.uint8)
    im[plein] = np.array([rvb(t) for t in teintes], np.uint8)[k][plein]
    return im


def _gerbe(nom, g, N, fin):
    """Un boulet frappe le sol : la terre jaillit, retombe, la poussière reste. « g » : grandeur, « fin » : part jouée."""
    l, h = 192 * g, 200 * g
    rng = np.random.default_rng(1806)
    jets = [(a, rng.uniform(0.7, 1.0) * (1 - abs(a) * 0.45), rng.uniform(5, 11) * g) for a in np.linspace(-0.95, 0.95, 15 * g)]
    mottes = [(rng.uniform(-1.0, 1.0), rng.uniform(0.15, 1.2), int(rng.integers(1, 4 + g))) for _ in range(170 * g)]
    f = np.zeros((h, l * N, 4), np.uint8)
    terre = ["suie_1", "gris_1", "terre_1", "terre_1", "terre_2", "terre_3"]
    poudre = ["suie_2", "suie_3", "suie_3", "roche_ombre", "roche_ombre", "gris_3"]
    yy, xx = np.mgrid[0:h, 0:l]
    for i in range(N):
        t = i / (N - 1) * fin
        # la poussière, qui s'étale et reste
        q = [(l / 2 + k * (10 + 34 * t ** 0.6) * g, h - (14 + 26 * t + 10 * rng.random()) * g, (13 + 24 * t ** 0.6 - abs(k) * 3) * g) for k in range(-2, 3)]
        im = _nuee(l, h, q, 40, poudre, max(0.0, t - 0.45) * 1.25)
        # les jets de terre : ils montent vite, puis s'effondrent
        haut = np.sin(min(1.0, t * 1.75 + 0.22) * np.pi * 0.5) if t < 0.45 else 1.0 - ((t - 0.45) / 0.5) ** 1.6
        if haut > 0.05:
            q = [(l / 2 + a * (12 + 74 * (m * e) ** 1.2) * g, h - 8 - e * haut * (h - 34 * g) * m, max(1.5, r * (1.5 - 1.2 * m) * (0.9 + 0.4 * t)))
                 for a, e, r in jets for m in np.linspace(0, 1, 16 * g)]
            j = _nuee(l, h, q, 90, terre, max(0.0, t - 0.3) * 0.75, trouble=0.28)
            im = np.where(j[..., 3:] > 0, j, im)
        for a, e, c in mottes:
            s = t * 1.5 + 0.10
            x = l / 2 + a * (0.35 + 0.65 * e) * 92 * g * s ** 0.5
            y = h - 8 - (h - 20) * e * (3.4 * s - 3.0 * s * s) * (1 - 0.5 * abs(a))
            if 0 < x < l - c and 0 < y < h - 12:
                x, y = int(x), int(y)
                im[y:y + c, x:x + c] = rvb("suie_1" if c < 4 else "terre_1")
                if c > 2:
                    im[y, x:x + c - 1] = rvb("terre_2")
        if i < 2:       # l'éclair du choc
            d = np.hypot((xx - l / 2) / 1.3, yy - h + 16 * g) + (bruit(5, 8 * g, 3, x=xx, y=yy) - 0.5) * 26 * g
            for r, c in ((30, "feu_1"), (22, "feu_2"), (12, "blanc_chaud")):
                im[d < r * g * (1 - 0.35 * i)] = rvb(c)
        im[h - 4:] = 0
        f[:, i * l:i * l + l] = im
    Image.fromarray(f).save(os.path.join(SORTIE, nom + ".png"))


def explosions():
    """gerbe.png (au loin) et gerbe_pres.png (au premier plan) ; souffle.png : la langue de feu puis le banc de fumée
    d'un canon (bouche à gauche). Jouées une fois par « une_fois »."""
    _gerbe("gerbe", 1, 14, 1.0)
    _gerbe("gerbe_pres", 2, 10, 0.62)
    N = 14
    l, h = 288, 160
    f = np.zeros((h, l * N, 4), np.uint8)
    fumee = ["roche_ombre", "gris_3", "gris_4", "gris_4", "gris_5", "gris_5", "ciel_4"]
    rng = np.random.default_rng(14)
    dep = [(rng.uniform(0.1, 1.0), rng.uniform(-1, 1), rng.uniform(0.7, 1.25)) for _ in range(26)]
    yy, xx = np.mgrid[0:h, 0:l].astype(float)
    for i in range(N):
        t = i / (N - 1)
        av = 1 - (1 - min(1.0, t + 0.16)) ** 3
        q = [(16 + av * 205 * a, h * 0.60 - 34 * t * a + b * (7 + 34 * av * a), c * (6 + 27 * av * (0.35 + 0.65 * a))) for a, b, c in dep]
        im = _nuee(l, h, q, 300, fumee, max(0.0, t - 0.35) * 1.15)
        if i < 3:       # la langue de feu
            long = (150, 185, 105)[i]
            u = (xx - 2) / long
            large = (0.10 + 0.9 * np.clip(u, 0, 1) ** 0.6 * np.clip(1 - u, 0, 1) ** 0.7) * (30, 34, 18)[i]
            d = np.abs(yy - h * 0.60 + u * 6 + (bruit(80 + i, 14, 3, x=xx, y=yy) - 0.5) * 34 * np.clip(u, 0, 1)) / np.maximum(large, 1)
            for r, c in ((1.0, "feu_3"), (0.82, "feu_1"), (0.58, "feu_2"), (0.33, "blanc_chaud")):
                im[(d < r) & (u >= 0) & (u < 0.55 + 0.45 * r)] = rvb(c)
        f[:, i * l:i * l + l] = im
    Image.fromarray(f).save(os.path.join(SORTIE, "souffle.png"))


def panache():
    """panache.png : la fumée d'une fusée qui roule au ras du sol, vers la droite (14 images, joué par « une_fois »,
    plusieurs fois décalé et des deux côtés)."""
    N, l, h = 14, 288, 128
    f = np.zeros((h, l * N, 4), np.uint8)
    rng = np.random.default_rng(69)
    dep = [(rng.uniform(0.0, 1.0), rng.random(), rng.uniform(0.7, 1.25)) for _ in range(24)]
    for i in range(N):
        t = i / (N - 1)
        av = 1 - (1 - min(1.0, t + 0.10)) ** 2.2
        q = [(20 + av * 215 * a, h - 14 - b * (12 + 62 * av * a), c * (7 + 25 * av * (0.4 + 0.6 * a))) for a, b, c in dep]
        im = _nuee(l, h, q, 500, ["suie_3", "gris_3", "gris_4", "gris_5", "ciel_4", "blanc_chaud"], max(0.0, t - 0.4) * 1.3, trouble=0.4)
        f[:, i * l:i * l + l] = im
    Image.fromarray(f).save(os.path.join(SORTIE, "panache.png"))


TOUT = [costumes, logos, oiseaux, bouffees, explosions, panache]
if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    for f in TOUT:
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
