#!/usr/bin/env python3
"""Une tenue par époque (critique du 24/12, remarque 1 : « habits préhistoriques à toutes les époques »).

Rhabille image par image les personnages déjà dessinés (héros, homme, femme, enfant) : le corps, le
visage et les gestes restent ceux des feuilles d'origine, seuls les habits changent. Deux coupes par
époque : la légère part de la tunique de lin (« vetement_leger »), la chaude du manteau cousu
(« vetement_chaud »). Feuilles écrites dans assets/sprites/epoques/, de même découpage que celles
d'origine : le jeu les prend d'après data/tenues_epoque.json (scripts/donnees.gd, habit_d_epoque).

Repérage, dans chaque case : les cheveux ont leurs teintes réservées (cles_apparence.py), l'étoffe est
l'amas de teintes claires ; la peau restante est tête, bras ou jambe selon l'amorce la plus proche en
suivant le corps (cou, emmanchure, bas de la tunique).

L'étoffe principale et la seconde (bordure, braies, drapé, chaperon) sont peintes dans des teintes
réservées, que le matériau d'apparence remplace en jeu par la teinture de chacun.

Usage : python3 outils/assets_tenues_epoque.py   (puis tests/test_tenues_epoque.gd)
"""
import json
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage as nd

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SPRITES = os.path.join(RACINE, "assets", "sprites")
SORTIE = os.path.join(SPRITES, "epoques")
PALETTE = os.path.join(RACINE, "data", "palettes", "tenues_epoque.json")
C = 80                       # côté d'une case, en pixels fins
GENS = ["heros_pl", "tribu_pl_homme", "tribu_pl_femme", "tribu_pl_enfant"]
VUES = ["", "_face", "_dos"]
EPOQUES = ["bronze", "fer", "classique", "moyen_age", "industriel", "moderne", "futur"]
COUPES = {"leger": "vetement_leger", "chaud": "vetement_chaud"}

# Teintes réservées, de la plus sombre à la plus claire : repris par data/tenues_epoque.json
ETOFFE = ["4b4232", "7d7261", "a89c81", "cbbfa0", "e6dcc1", "f3ecd9"]
SECONDE = ["1b2338", "26304e", "3f4f7b", "6475a4", "8d9cc0"]
# Teintes fixes
CUIR = ["1f1917", "33231b", "553423", "7a4b2f", "9c6740"]
METAL = ["6b4a22", "9a7034", "c49a4c", "e3c77e"]
LIN = ["7d7260", "a89c80", "cbbf9f", "e6dcc0", "f2ead6"]
ROUGE = ["6e2420", "9c3a2e"]
FOURRURE = ["56534f", "928a80", "b8afa2", "dbd5c8", "f2ead6"]
COQUE = ["3d4450", "667080", "95a0b0", "c3ccd8", "eef2f8"]       # le blanc froid des combinaisons
LUEUR = ["2f6f8f", "5fb8d0", "a8ecf4"]                          # liserés lumineux du futur


def teintes(s):
    return {int(x, 16) for x in s.split()}


PEAU = teintes("eaa977 de9467 93483c 853f39 783434 682a2c")
CLAIR = teintes("e2dabf d4c19d ccb28e d6cb95 e2c993 bda06a c8a468 dbdcd2 e8d8c0")
PLI = teintes("b89770 b59c80 9c7a4e 8f6e4c 7c5e46 8d6b44 bd8c5e 6b4f36 6e5636 8f7a6c 888554 624746 7e6860 80542d 5a442a")
BORD = teintes("e2dabf d4c19d ccb28e e2c993 bda06a c8a468 dbdcd2 e8d8c0 b89770 b59c80 bd8c5e 8f7a6c 9c7a4e 8d6b44")
CHEVEUX_ENFANT = teintes("060406 3d1b1f 562f21 4c2b27 7a4b2f 9c6740 210c10 5e3a2c 633b22")
with open(os.path.join(RACINE, "data", "palettes", "apparence.json"), encoding="utf-8") as f_:
    CHEVEUX = {int(v, 16) for v in json.load(f_)["couleurs"].values()}
HUIT = np.ones((3, 3))


def rampe(l):
    return np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in l], np.uint8)


def parmi(c, s):
    return np.isin(c, list(s))


def amas(m, garder=1, proche=0, mini=6):
    """Le plus gros morceau de m, et ceux d'au moins mini pixels à « proche » pixels de lui."""
    l, k = nd.label(m, HUIT)
    if k == 0:
        return m
    t = nd.sum(m, l, range(1, k + 1))
    g = l == 1 + int(np.argmax(t))
    if proche:
        pres = nd.binary_dilation(g, HUIT, proche)
        for i in range(1, k + 1):
            if t[i - 1] >= mini and (pres & (l == i)).any():
                g = g | (l == i)
    return g


def distances(amorce, permis, cout):
    """Longueur du plus court chemin depuis l'amorce sans sortir de « permis »."""
    d = np.where(amorce, 0.0, 1e4)
    cout = np.where(permis, cout, 1e4)
    for _ in range(140):
        p = np.pad(d, 1, constant_values=1e4)
        v = np.minimum.reduce([p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]]) + cout
        n = np.minimum(d, v)
        if (n == d).all():
            break
        d = n
    return d


class Case:
    """Ce qu'il y a dans une image : cheveux, étoffe, bras, jambes, et les repères du corps."""

    def __init__(self, a, enfant, chaud, vue):
        self.a = a
        self.enfant = enfant
        c = a[..., 0].astype(int) << 16 | a[..., 1].astype(int) << 8 | a[..., 2]
        self.c = c
        self.lum = a[..., :3] @ np.array([0.299, 0.587, 0.114])
        B = a[..., 3] > 0
        self.corps = B
        self.y, self.x = np.mgrid[0:C, 0:C]
        if enfant:
            haut = np.where(B.any(1))[0][0]
            ch = B & parmi(c, CHEVEUX_ENFANT) & (self.y < haut + 22)
            ch = amas(nd.binary_opening(ch, np.ones((2, 2))))
            if chaud:       # les reflets de la chevelure ont les teintes du manteau
                ch = B & ~parmi(c, PEAU) & (self.y < haut + 17)
        else:
            ch = B & parmi(c, CHEVEUX)
            ch = amas(nd.binary_dilation(ch, HUIT), 1, 2) & ch
        if chaud and not enfant:
            # le capuchon rabattu a des bruns de cheveux : sous son col clair, c'est de l'étoffe
            haut, pied = np.where(B.any(1))[0][[0, -1]]
            col = np.cumsum(B & parmi(c, BORD) & (self.y > haut + 8), 0) > 0
            ch = ch & ~(col & (self.lum > 40)) & ~((self.y > haut + (25 if vue == "_face" or pied - haut > 54 else 15)) & (self.lum > 40))
        self.cheveux = ch
        peau = B & parmi(c, PEAU) & ~ch
        contour = self.lum < 24
        if chaud:
            t = amas(B & ~ch & ~peau & ~contour, 1, 12)
            ys = np.where(t.any(1))[0]
            pied = np.where(B.any(1))[0][-1]
            haut = np.where(B.any(1))[0][0]
            # le bas du manteau : aux trois quarts du corps accroupi, un peu plus haut debout
            r = 0.735 + 0.10 * (1.0 - min(1.0, (pied - haut) / (46.0 if enfant else 60.0)))
            self.ourlet = haut + r * (pied - haut)
            # les pantalons à l'ombre sont peints presque aussi sombres que le contour
            ombre = B & ~ch & ~peau & (self.lum >= 17) & nd.binary_erosion(B, HUIT)
            t = t | ombre & (self.y > self.ourlet)
            self.jambes = t & (self.y > self.ourlet)
            self.etoffe = t & ~self.jambes
            self.bras = np.zeros_like(t)
            self.peau = peau
            b = self.etoffe & parmi(c, BORD)
            l, n = nd.label(b, HUIT)
            t = nd.sum(b, l, range(n + 1))
            self.bord = b & (t[l] >= 5)
        else:
            t = B & parmi(c, CLAIR) & ~ch
            t = amas(t, 1, 12, 8)
            t2 = nd.binary_closing(t, HUIT, 2) & B & ~ch & ~peau & ~contour
            t = t | t2 | (nd.binary_dilation(t, HUIT, 2) & parmi(c, PLI) & B & ~ch)
            self.etoffe = t
            ys = np.where(t.any(1))[0]
            self.bord = np.zeros_like(t)
        self.ys = ys
        if len(ys) == 0:
            self.vide = True
            return
        self.vide = False
        # l'encolure ; une longue chevelure la cache de dos
        self.col = ys[0] if enfant else min(ys[0], np.where(B.any(1))[0][0] + 21)
        ys = np.arange(self.col, ys[-1] + 1)
        xs = np.where(self.etoffe.any(0))[0]
        self.cx = int(round((xs[0] + xs[-1]) / 2.0))
        bas = np.where(self.etoffe.any(0), C - 1 - np.argmax(self.etoffe[::-1], 0), -1)
        self.bas = bas
        h = ys[-1] - ys[0] + 1
        if not chaud:
            self.ourlet = ys[-1]
            libre = B & ~ch & ~t
            cout = np.where(contour, 14.0, np.where(self.lum < 50, 3.0, 1.0))
            xt = np.where(ch.any(0))[0]
            xt = (xt[0] + xt[-1]) / 2.0
            debout = np.where(B.any(1))[0]
            debout = debout[-1] - debout[0] > (38 if enfant else 54)
            ht = np.where(ch.any(1))[0][0]
            ecart = np.abs(self.x - xt)
            visage = (self.y < ys[0] + 2) & (ecart < 10) | (self.y < ht + (18 if enfant else 20)) & (ecart < 8)
            pres = nd.binary_dilation(t, HUIT, 2)
            sous = np.zeros_like(t)
            for k in range(1, 4):
                sous[k:] |= t[:-k]
            sous &= self.y > bas[None, :]
            if vue == "":           # de profil, le visage est devant, l'épaule derrière
                visage &= self.x > xt - 3
            elif vue == "_dos" and not enfant:
                visage &= self.y < ht + 16
            loin = (self.y > (ys[0] + 6 if vue == "_face" else min(ys[0], ht + 16))) & ~(visage & (vue == "")) | (self.y > ys[0] + 1) & (ecart > 7) & ~visage
            tete = np.where(loin, 1e4, distances(ch, libre | ch, cout))
            pres |= nd.binary_dilation(ch, HUIT, 2) & (self.y > ys[0] + 1) & (np.abs(self.x - xt) > 6)
            bras = distances(peau & pres & ~visage & (self.y < ys[0] + 0.5 * h), libre, cout + 9.0 * visage)
            if debout:      # debout, la main ne descend guère sous la tunique
                bras = bras + 3.0 * np.maximum(0, self.y - ys[-1] - 3)
            jambe = distances(peau & sous & (self.y > ys[0] + 0.7 * h), libre, cout)
            membre = libre & (np.minimum(np.minimum(tete, bras), jambe) < 1e3) & ~contour
            # ce qui est à côté de l'étoffe ou devant elle est une main, pas une cuisse
            jambe = np.where(self.y > np.where(bas >= 0, bas, ys[-1] - (0 if debout else 6))[None, :], jambe, 1e4)
            if not debout:
                jambe = np.where((self.x < xs[0] - 6) | (self.x > xs[-1] + 6), 1e4, jambe)
            membre = libre & (np.minimum(np.minimum(tete, bras), jambe) < 1e3) & ~contour
            self.jambes = membre & (jambe < bras) & (jambe < tete)
            self.bras = membre & (bras <= jambe) & (bras < tete)
            # reflets égarés au bout des pieds
            self.jambes |= libre & ~peau & (self.lum > 150) & nd.binary_dilation(self.jambes, HUIT, 3)
            self.cou = membre & ~self.bras & ~self.jambes
            self.d_bras = bras
            self.peau = peau
        # chaussures : le bas de chaque colonne de jambe
        j = self.jambes
        plein = nd.binary_closing(j, np.ones((3, 1)))
        dessous = np.zeros((C, C), int)
        for y in range(C - 2, -1, -1):
            dessous[y] = np.where(plein[y + 1], dessous[y + 1] + 1, 0)
        fond = np.where(j.any(0), C - 1 - np.argmax(j[::-1], 0), 0)
        self.semelle = np.where(j, fond[None, :] - self.y, 99)
        # une colonne de cuisse n'a pas de chaussure
        self.semelle[:, fond < self.ourlet + 5] = 99

    def ton(self, m, seuils):
        return np.digitize(self.lum[m], seuils)


def peindre(o, m, r, ton):
    o[m, :3] = rampe(r)[np.clip(ton, 0, len(r) - 1)]
    o[m, 3] = 255


def ourler(k, o, r, n=2):
    """Bordure tissée au bas de l'étoffe."""
    m = k.etoffe & (k.y > k.bas[None, :] - n) & (k.bas[None, :] > k.ourlet - 7)
    peindre(o, m, r, np.where((k.x[m] + k.y[m]) % 3 == 0, 3, 2))


def encoler(k, o, r):
    haut = np.where(k.etoffe.any(0), np.argmax(k.etoffe, 0), 99)
    m = k.etoffe & (k.y < haut[None, :] + 1) & (haut[None, :] < k.col + 12)
    peindre(o, m, r, np.full(m.sum(), 3))


def jupe(k, o, long, r, seuil_plis=4):
    """Allonge l'étoffe jusqu'à « long » pixels au-dessus du sol, par-dessus les jambes."""
    j = k.jambes | (k.corps & (k.y > k.ourlet) & ~k.bras & ~k.cheveux & nd.binary_dilation(k.jambes, HUIT))
    if not j.any():
        return None
    sol = np.where(j.any(1))[0][-1]
    fin = sol - long
    bas = k.etoffe & (k.y > k.ourlet - 4)
    l, n = nd.label(bas.any(0))
    if n:
        bas = bas & (l == 1 + np.argmax([(l == i + 1).sum() for i in range(n)]))[None, :]
    xs = np.where(bas.any(0))[0]
    if len(xs) == 0 or fin <= k.ourlet:
        return None
    g, d = float(xs[0]), float(xs[-1])
    gm, dm = g - 7, d + 7
    deb = int(k.ourlet) - 1
    m = np.zeros((C, C), bool)
    for y in range(deb, int(fin) + 1):
        l = np.where(j[y])[0]
        if len(l):
            g = min(g, l[0] - 0.0) if l[0] < g else g - 0.12
            d = max(d, l[-1]) if l[-1] > d else d + 0.12
        g, d = max(g, gm), min(d, dm)
        m[y, max(0, int(round(g))):min(C, int(round(d)) + 1)] = True
    m |= k.jambes & (k.y > k.ourlet - 10) & (k.y <= min(int(fin), k.ourlet + 7))
    m &= ~(k.peau & ~k.jambes) & ~k.bras & ~(k.etoffe & (k.y < k.ourlet - 1)) & ~(nd.binary_dilation(k.bras, HUIT) & k.corps & (k.lum < 24))
    larg = max(1.0, d - g)
    u = (k.x - g) / larg
    plis = np.sin((k.x - k.cx) * 1.25 + (k.y - deb) * 0.06)
    ton = 3.6 - 2.2 * np.abs(u - 0.42) + 0.9 * plis
    t = np.clip(np.round(ton), 0, 5).astype(int)
    peindre(o, m, r, np.minimum(t[m], len(r) - 1))
    # contour
    cote = nd.binary_dilation(m, np.ones((1, 3))) & ~m & ~k.bras & ~k.etoffe & (k.y >= deb)
    o[cote] = [0, 0, 0, 255]
    pied = np.zeros_like(m)
    pied[1:] = m[:-1]
    pied &= ~m & (k.y == int(fin) + 1)
    o[pied] = [0, 0, 0, 255]
    return m, int(fin)


def rhabiller(a, gens, vue, epoque, coupe):
    if not (a[..., 3] > 0).any():
        return a
    enfant = gens.endswith("enfant")
    femme = gens.endswith("femme")
    chaud = coupe == "chaud"
    k = Case(a, enfant, chaud, vue)
    o = a.copy()
    if k.vide:
        return o
    et = k.etoffe
    # ---- étoffe principale
    s_t = [28, 45, 62, 84, 112] if chaud else [75, 108, 150, 184, 212]
    ton = np.zeros((C, C), int)
    ton[et] = k.ton(et, s_t)
    if chaud:
        ton[et] = np.clip(ton[et], 0, 4)
    peindre(o, et, ETOFFE, ton[et])
    tons = ton
    dx, dy = k.x - k.cx, k.y - k.col
    s_j = [30, 48, 66, 90] if chaud else [66, 88, 120, 175]
    tj = np.zeros((C, C), int)
    robe = None
    if chaud and femme and epoque != "futur":
        robe = jupe(k, o, {"bronze": 9, "fer": 5, "classique": 4, "moyen_age": 2, "industriel": 2, "moderne": 15}[epoque], LIN if epoque in ("bronze", "classique") else ETOFFE if epoque == "moderne" else SECONDE)
    tj[k.jambes] = k.ton(k.jambes, s_j)
    ceinture = et & (k.lum < 128) & (k.y > k.ys[0] + 6) if not chaud else np.zeros_like(et)
    if ceinture.any():
        lignes = ceinture.sum(1)
        yc = int(np.argmax(np.where(np.arange(C) > k.col + (6 if enfant else 9), lignes, 0)))
        ceinture = et & (np.abs(k.y - yc) <= (0 if enfant else 1)) & (nd.binary_dilation(ceinture, np.ones((3, 1))))
    else:
        yc = k.col + 16

    def manches(d, r=ETOFFE, poignet=None):
        d *= 1.0 if gens == "heros_pl" else 0.86
        m = k.bras & (k.d_bras < d)
        peindre(o, m, r, k.ton(m, s_j) + 1)
        if poignet:
            p = k.bras & (k.d_bras >= d - 2) & (k.d_bras < d)
            peindre(o, p, poignet, np.full(p.sum(), 3))

    def jambieres(r, raies=False):
        if robe:
            return
        m = k.jambes
        t = tj.copy()
        if raies:
            t = np.where((dx % 3) == 0, np.maximum(t - 1, 0), t)
        peindre(o, m, r, t[m])

    def souliers(h, r=CUIR):
        m = k.jambes & (k.semelle < h)
        if robe:
            m &= ~robe[0]
        peindre(o, m, r, np.clip(tj[m], 1, 4))

    def carreaux(m, pas):
        ton = np.where(et, tons, 4)
        f = m & ((dx % pas == 0) ^ (dy % pas == 0))
        peindre(o, f, SECONDE, np.clip(ton[f] - 1, 0, 3))
        f = m & (dx % pas == 0) & (dy % pas == 0)
        peindre(o, f, SECONDE, np.clip(ton[f] - 2, 0, 2))

    def boucle(r):
        if vue == "_face" and ceinture.any() and not enfant:
            xs = np.where(ceinture.any(0))[0]
            xm = (xs[0] + xs[-1]) // 2
            o[yc - 1:yc + 1, xm:xm + 2] = [*rampe(r)[3], 255]

    petit = 0.65 if enfant else 1.0
    if epoque == "bronze":
        # laine et lin tissés, bordure teinte, ceinture à disque de bronze, chaussons de cuir
        if chaud:
            peindre(o, k.bord, SECONDE, k.ton(k.bord, [90, 120, 150, 185]))
            jambieres(LIN)
            souliers(5)
        else:
            manches(8 * petit)
            if femme:
                robe = jupe(k, o, 11, ETOFFE)
            if robe is None:
                ourler(k, o, SECONDE)
            encoler(k, o, SECONDE)
            souliers(5 if not enfant else 3)
            peindre(o, ceinture, CUIR, np.full(ceinture.sum(), 3))
            boucle(METAL)
            if robe:
                m = robe[0] & (k.y >= robe[1] - 2) & (k.y < robe[1])
                peindre(o, m, SECONDE, np.where(k.x[m] % 3 == 0, 3, 2))
    elif epoque == "fer":
        # laine à carreaux, braies rayées, torque
        if chaud:
            carreaux(et & ~k.bord, 6)
            peindre(o, k.bord, LIN, k.ton(k.bord, [90, 120, 150, 185]))
            jambieres(SECONDE, True)
            souliers(5)
        else:
            manches((20 if not femme else 12) * petit, ETOFFE, SECONDE)
            if femme:
                robe = jupe(k, o, 5, ETOFFE)
                carreaux(robe[0] | et if robe else et, 5)
                souliers(4)
            else:
                carreaux(et, 6)
                jambieres(SECONDE, True)
                souliers(5 if not enfant else 3)
            peindre(o, ceinture, CUIR, np.full(ceinture.sum(), 2))
            boucle(METAL)
            if vue != "_dos":
                cou = k.cou & k.peau & nd.binary_dilation(et, HUIT, 2) & (k.y < k.col + 7)
                bas = np.where(cou.any(0), C - 1 - np.argmax(cou[::-1], 0), -1)
                t = cou & (k.y == bas[None, :])
                peindre(o, t, METAL, 2 + (k.x[t] % 2))
    elif epoque == "classique":
        # chiton clair et manteau drapé d'une épaule à la hanche, sandales
        if chaud:
            peindre(o, k.bord, ETOFFE, k.ton(k.bord, [70, 90, 120, 150, 185]))
            bas = et & (k.y > k.bas[None, :] - 2)
            peindre(o, bas, SECONDE, np.full(bas.sum(), 2))
            capuche = et & (k.y < k.col + (6 if enfant else 9)) & k.bord
            peindre(o, capuche, SECONDE, k.ton(capuche, [70, 100, 130, 170]))
            jambieres(LIN)
            souliers(4)
        else:
            manches(6 * petit)
            robe = jupe(k, o, 4 if femme else (14 if not enfant else 6), ETOFFE)
            tout = et | (robe[0] if robe else False)
            # l'himation : d'une épaule à la hanche opposée, puis tout le bas, l'ourlet du chiton visible
            if vue == "":
                sous = dy + 0.7 * dx > 6
            else:
                sous = dy + (1 if vue == "_face" else -1) * dx > 9
            m = tout & sous & ~k.cheveux
            m &= (k.y < robe[1] - 5) if robe else (k.y < k.bas[None, :] - 2)
            if enfant:
                m[:] = False
            pli = np.sin((dx * 0.8 + dy) * 0.95) if vue != "_dos" else np.sin((dy - dx * 0.8) * 0.95)
            t = np.clip(np.round(np.where(et, ton, 3.2) - 1.3 + 0.9 * pli), 0, 4).astype(int)
            peindre(o, m, SECONDE, t[m])
            c2 = ceinture & ~m
            peindre(o, c2, METAL if femme else CUIR, np.full(c2.sum(), 2))
            if robe:
                f = robe[0] & (k.y == robe[1] - 1)
                peindre(o, f, SECONDE, np.full(f.sum(), 2))
            else:
                ourler(k, o, SECONDE, 1)
            s = k.jambes & ((k.semelle == 0) | (k.semelle == 3)) & ~(robe[0] if robe else np.zeros_like(et))
            peindre(o, s, CUIR, np.full(s.sum(), 2))
    elif epoque == "moyen_age":
        # cotte de laine, chausses teintes, chaperon ; robe longue et voile de lin
        if chaud:
            peindre(o, k.bord, FOURRURE, k.ton(k.bord, [90, 120, 150, 185]))
            if not femme:
                cap = et & (k.y < k.col + (7 if enfant else 11)) & ~k.bord
                peindre(o, cap, SECONDE, np.clip(ton[cap], 0, 4))
            jambieres(SECONDE)
            souliers(5)
        else:
            manches(21 * petit, ETOFFE)
            if femme:
                robe = jupe(k, o, 2, ETOFFE)
                souliers(3)
                encoler(k, o, LIN)
            else:
                jambieres(SECONDE)
                souliers(4 if not enfant else 3)
                cap = et & (dy < (4 if enfant else 6)) | (k.bras & (k.d_bras < 4 * petit))
                peindre(o, cap, SECONDE, np.clip(ton[cap] - 1, 1, 4))
                ourler(k, o, ETOFFE, 1)
            peindre(o, ceinture, CUIR, np.full(ceinture.sum(), 1))
            boucle(METAL)
        coiffe = nd.binary_closing(np.pad(k.cheveux, 3), HUIT, 2)[3:-3, 3:-3] & k.corps
        if vue != "_dos":       # le visage reste découvert
            coiffe &= k.cheveux | (k.lum < 40) & ~k.peau
            tx = np.where(k.cheveux[:C // 2].any(0))[0]
            ty = np.where(k.cheveux.any(1))[0]
            if len(tx) and len(ty):
                mx = (tx[0] + tx[-1]) / 2.0 + (0 if vue == "_face" else 5)
                coiffe &= ((k.x - mx) / 5.6) ** 2 + ((k.y - ty[0] - 12) / 7.5) ** 2 > 1.0
        bord = nd.binary_erosion(k.corps, np.ones((3, 3)))
        ys, xs = np.where(k.cheveux.any(1))[0], np.where(k.cheveux[:C // 2].any(0))[0]
        if len(ys) and len(xs) and not enfant:
            xm, l = (xs[0] + xs[-1]) / 2.0, max(4.0, (xs[-1] - xs[0]) / 2.0)
            h = k.y - ys[0]
            rond = 3.6 - 1.5 * np.abs((k.x - xm) / l + 0.25) ** 1.5 - 0.02 * h
            if femme:       # voile de lin
                v = coiffe & bord
                t = np.round(rond + 0.9 * np.sin((k.x - xm) * 1.1) * (h > 9)).astype(int)
                peindre(o, v, LIN, np.clip(t[v], 1, 4))
            else:           # bonnet de laine à revers
                v = coiffe & bord & (h < 9)
                t = np.where(h >= 7, 1, np.round(rond - 0.12 * h)).astype(int)
                peindre(o, v, SECONDE, np.clip(t[v], 1, 4))
    elif epoque == "industriel":
        # chemise de lin, gilet boutonné, pantalon droit, foulard, casquette ; robe, tablier et bonnet de lin
        if chaud:
            # redingote ou caban : col rabattu, plastron clair et cravate de face ; châle sur la robe
            peindre(o, k.bord, ETOFFE, np.clip(k.ton(k.bord, [90, 120, 150, 185]) - 1, 0, 3))
            if femme:
                chale = et & (dy + 0.35 * np.abs(dx) < 17)
                peindre(o, chale, SECONDE, np.clip(ton[chale] + (dx[chale] + dy[chale]) % 2, 1, 4))
                frange = et & ~chale & nd.binary_dilation(chale, np.ones((3, 1)))
                peindre(o, frange, LIN, 1 + dx[frange] % 2)
            else:
                col = et & (dy < (5 if enfant else 7))
                peindre(o, col, ETOFFE, np.clip(ton[col] - 2, 0, 2))
                jambieres(SECONDE)
                if vue == "_face":
                    devant = et & (np.abs(dx) <= np.maximum(0, (7 if enfant else 10) - dy) * 0.42) & (dy >= 0)
                    peindre(o, devant, LIN, np.full(devant.sum(), 3))
                    noeud = devant & (np.abs(dx) <= 1) & (dy > 1)
                    peindre(o, noeud, ROUGE, np.full(noeud.sum(), 1))
                    boutons = et & ~devant & (np.abs(dx - 1) < 1) & (dy % 4 == 0) & (k.y < k.bas[None, :] - 4)
                    peindre(o, boutons, METAL, np.full(boutons.sum(), 2))
            souliers(5)
        else:
            manches(22 * petit, LIN)
            if femme:
                robe = jupe(k, o, 2, ETOFFE)
                manches(16 * petit)
                souliers(3)
                tout = et | (robe[0] if robe else False)
                if vue != "_dos":       # le tablier blanc
                    tab = tout & (k.y > yc) & (np.abs(dx - (0 if vue == "_face" else 5)) < 5 + 0.13 * (k.y - yc))
                    tab &= k.y < (robe[1] - 4 if robe else k.ourlet)
                    peindre(o, tab, LIN, np.clip(np.round(3.2 + 0.9 * np.sin(dx[tab] * 1.25)), 2, 4).astype(int))
                encoler(k, o, LIN)
            else:
                pantalon = et & (k.y > yc)      # taille haute : le bas de la tunique devient pantalon
                peindre(o, pantalon, SECONDE, np.clip(ton[pantalon] - 1, 0, 3))
                if vue:                 # l'entrejambe : le bas de la tunique ne doit plus faire jupe
                    fente = pantalon & (dx == 0) & (k.y > yc + 3)
                    peindre(o, fente, SECONDE, np.zeros(fente.sum(), int))
                jambieres(SECONDE)
                souliers(5 if not enfant else 3)
                gilet = et & (k.y <= yc)
                if enfant:              # en chemise, avec des bretelles
                    peindre(o, gilet, LIN, np.clip(ton[gilet], 1, 4))
                    br = gilet & (np.abs(np.abs(dx) - 3) < 1)
                    peindre(o, br, CUIR, np.full(br.sum(), 2))
                else:
                    peindre(o, gilet, ETOFFE, np.clip(ton[gilet] - 1, 0, 5))
                    if vue == "_face":
                        plastron = gilet & (np.abs(dx) <= (7 - dy) * 0.5) & (dy >= 0)
                        peindre(o, plastron, LIN, np.full(plastron.sum(), 3))
                        boutons = gilet & ~plastron & (dx == 0) & (dy % 3 == 0)
                        peindre(o, boutons, METAL, np.full(boutons.sum(), 3))
                    foulard = (et & (dy < 2) & (np.abs(dx) < 6) | k.cou & k.peau & (k.y > k.col - 2) & nd.binary_dilation(et, HUIT)) & ~k.cheveux
                    if vue == "_dos":
                        foulard &= dy < 1
                    peindre(o, foulard, ROUGE, np.where((dx[foulard] + k.y[foulard]) % 3 == 0, 0, 1))
            peindre(o, ceinture, CUIR, np.full(ceinture.sum(), 1))
            if not femme:
                boucle(METAL)
        ys, xs = np.where(k.cheveux.any(1))[0], np.where(k.cheveux[:C // 2].any(0))[0]
        if len(ys) and len(xs):
            xm, l = (xs[0] + xs[-1]) / 2.0, max(4.0, (xs[-1] - xs[0]) / 2.0)
            h = k.y - ys[0]
            dedans = nd.binary_erosion(k.corps, HUIT)
            rond = 3.4 - 1.5 * np.abs((k.x - xm) / l + 0.25) ** 1.5
            if femme:           # petit bonnet de lin sur le chignon
                v = (k.cheveux | k.corps & (k.lum < 40)) & dedans & (h < 8)
                peindre(o, v, LIN, np.clip(np.round(rond[v] - (h[v] == 7)), 1, 4).astype(int))
            else:               # casquette à visière
                haut = 6 if enfant else 8
                v = (k.cheveux | k.corps & (k.lum < 40)) & dedans & (h < haut)
                peindre(o, v, SECONDE, np.clip(np.round(rond[v] - 0.1 * h[v]), 0, 4).astype(int))
                if vue != "_dos":
                    ligne = np.where(v & (h == haut - 1))[1]
                    if len(ligne):
                        g, d = int(ligne.min()), int(ligne.max())
                        yv = ys[0] + haut
                        if vue == "":
                            g, d = d - 5, min(C - 2, d + 3)
                        o[yv, g:d + 1] = [*rampe(SECONDE)[0], 255]
                        o[yv - 1, g + 1:d] = [*rampe(SECONDE)[1], 255]
    elif epoque == "moderne":
        # costume et cravate ; robe à la ceinture, au genou ; short et chandail ; pardessus ceinturé
        if chaud:
            peindre(o, k.bord, ETOFFE, np.clip(k.ton(k.bord, [90, 120, 150, 185]), 1, 4))
            if femme:                       # manteau au genou, col de fourrure, bas et souliers
                col = et & (dy + 0.25 * np.abs(dx) < 7)
                peindre(o, col, FOURRURE, np.clip(ton[col] + (dx[col] * 2 + dy[col]) % 3 - 1, 0, 4))
                manchon = k.bord & (dy > 14) & (np.abs(dx) > 5)
                peindre(o, manchon, FOURRURE, 2 + dx[manchon] % 2)
                bas_ = k.jambes & (~robe[0] if robe else True)
                peindre(o, bas_, LIN, np.clip(tj[bas_] - 1, 0, 3))
            else:
                col = et & (dy < (5 if enfant else 7))
                peindre(o, col, ETOFFE, np.clip(ton[col] + 1, 1, 5))
                jambieres(SECONDE)
                if vue == "_face":          # revers, chemise, cravate, deux rangs de boutons
                    devant = et & (np.abs(dx) <= np.maximum(0, (8 if enfant else 12) - dy) * 0.36) & (dy >= 0)
                    peindre(o, devant, COQUE, np.full(devant.sum(), 4))
                    cravate = devant & (np.abs(dx) <= 1) & (dy > 1)
                    peindre(o, cravate, ROUGE, np.full(cravate.sum(), 1))
                    boutons = et & ~devant & (np.abs(np.abs(dx) - 4) < 1) & (dy % 5 == 0) & (dy > 9) & (k.y < k.bas[None, :] - 5)
                    peindre(o, boutons, CUIR, np.full(boutons.sum(), 1))
            taille = et & (np.abs(k.y - (k.col + (13 if enfant else 21))) < 1.5) & ~k.bord
            peindre(o, taille, ETOFFE, np.clip(ton[taille] - 2, 0, 2))
            souliers(3 if femme else 4)
        else:
            if femme:
                manches(8, ETOFFE)
                robe = jupe(k, o, 13, ETOFFE)
                encoler(k, o, COQUE)
                bas_ = k.jambes & (~robe[0] if robe else True)
                peindre(o, bas_, LIN, np.clip(tj[bas_], 1, 4))
                tout = et | (robe[0] if robe else False)
                pois = tout & ~ceinture & (((dx % 4 == 0) & (dy % 6 == 0)) | ((dx % 4 == 2) & (dy % 6 == 3)))
                peindre(o, pois, SECONDE, np.full(pois.sum(), 4))
                peindre(o, ceinture, SECONDE, np.full(ceinture.sum(), 1))
                souliers(3)
            elif enfant:                    # chandail à raies, culotte courte, chaussettes
                manches(14)
                short = et & (k.y > yc)
                peindre(o, short, SECONDE, np.clip(ton[short] - 1, 0, 3))
                haut_ = et & ~short
                raie = haut_ & (dy % 4 >= 2)
                peindre(o, raie, SECONDE, np.clip(ton[raie], 1, 4))
                chaussettes = k.jambes & (k.semelle < 5)
                peindre(o, chaussettes, COQUE, np.clip(tj[chaussettes] + 1, 2, 4))
                souliers(2)
            else:
                manches(19, ETOFFE)
                m = k.bras & (k.d_bras >= 17.5 * (1 if gens == "heros_pl" else 0.86)) & (k.d_bras < 19 * (1 if gens == "heros_pl" else 0.86))
                peindre(o, m, COQUE, np.full(m.sum(), 4))
                fin_v = yc + 6
                calme = np.where(ceinture, 3, np.maximum(ton, 2))       # ni ceinture ni gros plis : du drap
                peindre(o, et, ETOFFE, calme[et])
                bas_v = et & (k.y > fin_v)
                peindre(o, bas_v, ETOFFE, np.clip(ton[bas_v] - 2, 0, 2))
                ourlet_v = et & (k.y == fin_v)
                peindre(o, ourlet_v, ETOFFE, np.zeros(ourlet_v.sum(), int))
                m = k.jambes
                peindre(o, m, ETOFFE, np.clip(tj[m] - 1, 0, 2))
                if vue:
                    fente = et & (dx == 0) & (k.y > yc + 6)
                    peindre(o, fente, ETOFFE, np.zeros(fente.sum(), int))
                souliers(4)
                if vue == "_face":
                    plastron = et & (np.abs(dx) <= (15 - dy) * 0.42) & (dy >= 0)
                    peindre(o, plastron, COQUE, np.full(plastron.sum(), 4))
                    revers = et & ~plastron & (np.abs(dx) <= (15 - dy) * 0.42 + 2) & (dy >= 0) & (dy < 16)
                    peindre(o, revers, ETOFFE, np.clip(ton[revers] - 2, 0, 3))
                    cravate = plastron & (np.abs(dx) <= 0.5 + (dy > 5)) & (dy > 0)
                    peindre(o, cravate, SECONDE, np.where(dy[cravate] % 3 == 0, 2, 1))
                    boutons = et & (dx == 0) & ((dy == 17) | (dy == 21))
                    peindre(o, boutons, CUIR, np.full(boutons.sum(), 1))
                    pochette = et & (dy == 11) & (dx >= 6) & (dx <= 7)
                    peindre(o, pochette, SECONDE, np.full(pochette.sum(), 4))
                else:                       # le col de la chemise dépasse de la veste
                    col = et & (dy < 1)
                    peindre(o, col, COQUE, np.full(col.sum(), 4))
    else:
        # futur : combinaison ajustée, épaules et flancs de couleur, liseré lumineux, bottes blanches ; blouson gonflé
        def liseres(m, ombre=0):
            peindre(o, m, LUEUR, np.full(m.sum(), 1 + ombre))

        jambieres(ETOFFE)
        if chaud:
            peindre(o, k.bord, COQUE, np.clip(k.ton(k.bord, [90, 120, 150, 185]), 1, 4))
            # des boudins cousus en travers, un peu bombés
            pas = 4 if enfant else 5
            creux = et & ~k.bord & (dy % pas == 0)
            bosse = et & ~k.bord & (dy % pas == 2)
            peindre(o, et & ~k.bord, SECONDE, np.clip(ton[et & ~k.bord], 0, 4))
            peindre(o, creux, SECONDE, np.clip(ton[creux] - 2, 0, 2))
            peindre(o, bosse, SECONDE, np.clip(ton[bosse] + 1, 1, 4))
            if vue == "_face":
                f = et & (dx == 0) & (dy > 2)
                liseres(f, 0)
            bas_ = et & (k.y > k.bas[None, :] - 2) & ~k.bord
            peindre(o, bas_, COQUE, np.full(bas_.sum(), 2))
            souliers(6 if not enfant else 4, COQUE)
        else:
            manches(30 * petit, ETOFFE, COQUE)
            t2 = et & (k.y > yc)
            peindre(o, t2, ETOFFE, np.clip(ton[t2] - 1, 1, 4))
            epaules = et & (dy < (4 if enfant else 6)) | (k.bras & (k.d_bras < 5 * petit))
            peindre(o, epaules, SECONDE, np.clip(ton[epaules] - 1, 1, 4))
            bord_e = et & ~epaules & nd.binary_dilation(epaules, np.ones((3, 1)))
            liseres(bord_e)
            xs_g = np.where(et.any(1), np.argmax(et, 1), 99)[:, None]
            xs_d = np.where(et.any(1), C - 1 - np.argmax(et[:, ::-1], 1), -1)[:, None]
            flanc = et & ~epaules & ~bord_e & (k.y <= yc) & ((k.x < xs_g + 2) | (k.x > xs_d - 2))
            peindre(o, flanc, SECONDE, np.clip(ton[flanc] - 1, 0, 3))
            if vue:                         # l'entrejambe
                fente = et & (dx == 0) & (k.y > yc + 4)
                peindre(o, fente, ETOFFE, np.zeros(fente.sum(), int))
            couture = k.jambes & nd.binary_dilation(~k.corps | (k.lum < 24), np.ones((1, 3))) & (k.x < k.cx) & (k.semelle > 7) & (k.semelle < 90) & (vue != "")
            peindre(o, couture, SECONDE, np.full(couture.sum(), 2))
            peindre(o, ceinture, COQUE, np.full(ceinture.sum(), 3))
            if vue == "_face":              # l'écusson allumé, la fermeture
                f = et & (dx == 0) & (dy > 0) & (k.y < yc)
                peindre(o, f, COQUE, np.full(f.sum(), 2))
                e = et & (np.abs(dx - 4) < 1) & (np.abs(dy - 9) < 1)
                liseres(e, 1)
                if ceinture.any():
                    b = ceinture & (np.abs(dx) < 2)
                    liseres(b, 0)
            souliers(7 if not enfant else 4, COQUE)
    return o


def enregistrer(o, chemin):
    """PNG à palette exacte (moins de 100 teintes) : trois fois plus léger."""
    code = np.where(o[..., 3] > 0, (o[..., 0].astype(int) << 16 | o[..., 1].astype(int) << 8 | o[..., 2]) + 1, 0)
    t, i = np.unique(np.append(code.ravel(), 0), return_inverse=True)
    im = Image.fromarray(i[:-1].reshape(code.shape).astype(np.uint8), "P")
    im.putpalette([v for c in t for v in (((c - 1) >> 16 & 255, (c - 1) >> 8 & 255, (c - 1) & 255) if c else (0, 0, 0))])
    im.save(chemin, optimize=True, transparency=0)


def feuille(args):
    gens, vue, epoque, coupe = args
    src = np.array(Image.open(os.path.join(SPRITES, "%s_%s%s.png" % (gens, COUPES[coupe], vue))).convert("RGBA"))
    out = np.zeros_like(src)
    for y in range(0, src.shape[0], C):
        for x in range(0, src.shape[1], C):
            out[y:y + C, x:x + C] = rhabiller(src[y:y + C, x:x + C], gens, vue, epoque, coupe)
    nom = "%s_%s_%s%s.png" % (gens, epoque, coupe, vue)
    enregistrer(out, os.path.join(SORTIE, nom))
    return "sprites/epoques/" + nom


def dormeur(args):
    gens, epoque = args
    import assets_sommeil
    nom = "%s_%s" % (gens, epoque)
    assets_sommeil.personne(gens, nom, [("epoques/%s_%s" % (nom, c), "%s_%s" % (gens, COUPES[c])) for c in COUPES])
    return ["sprites/sommeil/%s.png" % nom, "sprites/sommeil/ombre_%s.png" % nom]


def declarer(noms):
    """Palette propre aux tenues, et teintes déjà réservées dont leurs feuilles se servent."""
    couleurs = {}
    for prefixe, r in (("etoffe", ETOFFE), ("seconde", SECONDE), ("cuir", CUIR), ("metal", METAL), ("lin", LIN), ("toison", FOURRURE), ("foulard", ROUGE), ("coque", COQUE), ("lueur", LUEUR)):
        for i, h in enumerate(r):
            couleurs["%s_%d" % (prefixe, i + 1)] = h
    noir = "000000"
    couleurs["contour"] = noir
    if os.path.exists(PALETTE):     # les équipages des navires s'y déclarent aussi (outils/assets_marine.py)
        with open(PALETTE, encoding="utf-8") as f:
            noms = noms + [n for n in json.load(f)["assets"] if n not in noms]
    with open(PALETTE, "w", encoding="utf-8") as f:
        json.dump({"age": "antiquite", "famille": "tenues", "note": "Teintes des tenues d'époque (outils/assets_tenues_epoque.py). « etoffe » et « seconde » sont réservées : le matériau d'apparence les remplace par la teinture de chacun (data/tenues_epoque.json). À n'employer nulle part ailleurs.", "couleurs": couleurs, "assets": noms}, f, ensure_ascii=False, indent=2)
        f.write("\n")
    for p in ("prehistoire_pixellab", "apparence"):
        chemin = os.path.join(RACINE, "data", "palettes", p + ".json")
        with open(chemin, encoding="utf-8") as f:
            texte = f.read()
        d = json.loads(texte)
        d["assets"] += [n for n in noms if n not in d["assets"]]
        with open(chemin, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
            f.write("\n" if texte.endswith("\n") else "")


def main():
    os.makedirs(SORTIE, exist_ok=True)
    taches = [(g, v, e, c) for g in GENS for v in VUES for e in EPOQUES for c in COUPES]
    with Pool() as p:
        noms = p.map(feuille, taches, 1)
        for d in p.map(dormeur, [(g, e) for g in GENS for e in EPOQUES], 1):
            noms += d
    declarer(noms)
    print(len(noms), "feuilles")


if __name__ == "__main__":
    main()
