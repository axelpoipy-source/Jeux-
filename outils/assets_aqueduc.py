#!/usr/bin/env python3
"""Aqueduc qui se raccorde (demande d'Axel du 24/12 : « il commence avec rien, il finit avec rien »).

Tout est taillé dans la pierre de l'ancien dessin PixelLab (mêmes teintes), à une même maille : une
travée fait MAILLE unités, sa pile est au milieu, ses demi-arches vont jusqu'aux bords. Deux travées
voisines se joignent donc au pixel près, quel que soit le tracé (scripts/aqueduc.gd les pose).

- sprites/antiquite/aqueduc/travee_<côtés>.png : une travée ouverte sur ces côtés (n, e, s, o) ;
- sprites/antiquite/aqueduc/bras_<côté>.png : ce qui relie la première travée à la fontaine ;
- sprites/antiquite/aqueduc/ombre_<côtés>.png : son ombre au sol ;
- sprites/antiquite/aqueduc/noria.png : la grande roue qui monte l'eau de la rivière (4 images) ;
- sprites/antiquite/aqueduc_fontaine.png : l'arrivée en ville, tour, bec et bassin (3 images).

Tailles en unités : data/carte/aqueduc.json. Usage : python3 outils/assets_aqueduc.py
(puis outils/assets_chantiers.py et outils/emprises.py si la fontaine change).
"""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "sprites", "antiquite", "aqueduc")
CONF = json.load(open(os.path.join(RACINE, "data", "carte", "aqueduc.json"), encoding="utf-8"))
M = int(CONF["maille_u"]) * 2          # une travée, en pixels d'art
H = int(CONF["hauteur_u"]) * 2         # hauteur du canal
D = 13                                 # demi-largeur du canal vu d'en haut
TREMPE = 14                            # ce que la roue trempe dans la rivière
PILE, TOUR = 12, 21                    # demi-largeurs d'une pile, de la tour d'angle


def c(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


CLAIR, PIERRE, OMBRE, JOINT, NOIR = c("b59c80"), c("8f7a6c"), c("7e6860"), c("6b5453"), c("291c25")
BLANC, SOMBRE, CREUX = c("b9b3a4"), c("56534f"), c("413f40")
EAU, EAU_C, EAU_S = c("566a6e"), c("738581"), c("525c62")
MOUSSE, MOUSSE_S = c("5c674d"), c("4d5e35")
BOIS, BOIS_C, BOIS_S, BOIS_N = c("6e5636"), c("7c5e46"), c("4c3e2a"), c("3c282f")


def h(*a):
    """Hasard fixe entre 0 et 1, tiré de la place."""
    v = 2166136261
    for x in a:
        v = ((v ^ (int(x) & 0xffff)) * 16777619) & 0xffffffff
        v ^= v >> 13
    return ((v * 2654435761) & 0xffffffff) / 4294967296.0


class Toile:
    """Dessin dont le point (0, 0) est le pied de la travée ; y négatif : vers le haut."""

    def __init__(self, w, haut, bas):
        self.a = np.zeros((haut + bas, w, 4), np.uint8)
        self.ox, self.oy = w // 2, haut

    def p(self, x, y, coul):
        i, j = int(x) + self.ox, int(y) + self.oy
        if 0 <= j < self.a.shape[0] and 0 <= i < self.a.shape[1]:
            self.a[j, i] = coul

    def plein(self, x, y):
        i, j = int(x) + self.ox, int(y) + self.oy
        return 0 <= j < self.a.shape[0] and 0 <= i < self.a.shape[1] and self.a[j, i, 3] > 0

    def cerner(self, ouverts=""):
        """Contour sombre, sauf aux bords où une autre travée se raccorde."""
        plein = self.a[..., 3] > 0
        v = np.pad(plein, 1)
        vois = np.zeros_like(plein)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            vois |= v[1 + dy:v.shape[0] - 1 + dy, 1 + dx:v.shape[1] - 1 + dx]
        self.a[vois & ~plein] = NOIR

    def ecrire(self, nom):
        im = Image.fromarray(self.a)
        im.save(os.path.join(SORTIE, nom))
        return im


def pierre(x, y, graine, rang=8, large=14):
    """Couleur d'un mur de pierres de taille au point (x, y) : assises, joints décalés, blocs inégaux."""
    r = math.floor(y / rang)
    dec = int(h(r, graine) * large)
    b = math.floor((x + dec) / large)
    fx, fy = (x + dec) - b * large, y - r * rang
    if fy == rang - 1 or fx == 0:
        return JOINT
    t = h(b, r, graine)
    base = CLAIR if t > .74 else OMBRE if t < .22 else PIERRE
    if fy == 0 and h(x // 3, y, graine) > .3:
        return CLAIR if base != CLAIR else BLANC if t > .93 else CLAIR
    if fy == rang - 2 and base == CLAIR:
        return PIERRE
    if h(x, y, graine, 5) > .965:
        return JOINT
    return base


def demi_arche(dx, y, centre, rayon, naissance):
    """Vrai dans l'ouverture d'une arche ; dx : distance à l'axe de la pile, y : hauteur."""
    if y < naissance:
        return abs(dx - centre) < rayon
    return (dx - centre) ** 2 + ((y - naissance) * 1.0) ** 2 < rayon * rayon


BAS = 116                      # haut des grandes arches
R1, R2 = M // 2 - PILE, 14     # rayons des grandes et des petites arches
ETAGE = 134                    # la corniche entre les deux rangs
PETITES = ETAGE + 38           # haut des petites arches


def face(t, cotes, tour, graine=1):
    """La façade sud : pile (ou tour) au milieu, demi-arches vers l'est et l'ouest."""
    demi = TOUR if tour else PILE
    for x in range(-M // 2, M // 2):
        dx = abs(x + .5)
        cote = "e" if x >= 0 else "o"
        ouvert = cote in cotes
        if not ouvert and dx > demi + 3:
            continue
        for y in range(0, H):          # y : hauteur au-dessus du sol
            sy = D - y
            large = demi + (3 if y < 10 else 0)
            dans_pile = dx < large
            if not ouvert and not dans_pile:
                continue
            coul = None
            if ouvert and not dans_pile:
                if y < ETAGE and demi_arche(dx, y, M / 2, R1, BAS - R1):
                    # l'épaisseur du mur, à l'ombre, du côté du soleil
                    if x > 0 and dx < demi + 5 and y < BAS - R1 + 4 and demi == PILE:
                        coul = CREUX if dx < demi + 4 else SOMBRE
                    elif y > BAS - R1 and not demi_arche(dx, y + 4, M / 2, R1, BAS - R1):
                        coul = CREUX
                    else:
                        continue
                elif ETAGE + 4 <= y < H - 16 and demi_arche(dx, y, M / 4 + (demi - PILE) / 2, R2 - (demi - PILE) / 2, PETITES - R2):
                    if y > PETITES - R2 and not demi_arche(dx, y + 3, M / 4 + (demi - PILE) / 2, R2 - (demi - PILE) / 2, PETITES - R2):
                        coul = CREUX
                    else:
                        continue
            if coul is None:
                coul = pierre(x + 200, y, graine)
                # claveaux des grandes arches
                if ouvert and y < ETAGE and y > BAS - R1 and not dans_pile:
                    d = math.hypot(dx - M / 2, y - (BAS - R1))
                    if d < R1 + 8:
                        a = math.atan2(y - (BAS - R1), dx - M / 2)
                        coul = JOINT if d > R1 + 7 or (a * R1 / 9) % 1 < .14 else CLAIR if d > R1 + 5 else PIERRE
                # ombre du côté opposé au soleil
                if dans_pile and x > large - 7 and y < ETAGE:
                    coul = {CLAIR: OMBRE, PIERRE: JOINT, OMBRE: SOMBRE, JOINT: CREUX}.get(coul, coul)
                elif dans_pile and x < -large + 2:
                    coul = CLAIR if coul != JOINT else OMBRE
                # corniches
                for base in (8, ETAGE, H - 16):
                    if y in (base, base + 1, base + 2, base + 3) and (base != 8 or dans_pile):
                        coul = (JOINT, PIERRE, CLAIR, BLANC)[y - base] if (x + 200) % 16 else JOINT
                    elif base - 4 <= y < base and base != 8:
                        coul = {CLAIR: OMBRE, PIERRE: JOINT, OMBRE: SOMBRE}.get(coul, CREUX)
                # mousse au pied et dans les joints
                if y < 16 and h(x // 2, y // 2, 9) > .55 + y * .03:
                    coul = MOUSSE if h(x, y, 3) > .4 else MOUSSE_S
                elif coul == JOINT and h(x // 3, y // 6, 4) > .9:
                    coul = MOUSSE_S
            t.p(x, sy, coul)


def canal(t, cotes, tour):
    """Le dessus : deux murets et l'eau qui court entre eux, vus d'en haut."""
    cy = -H
    demi = TOUR - 2 if tour else D
    for y in range(-M // 2, M // 2):
        for x in range(-M // 2, M // 2):
            ax, ay = x + .5, y + .5
            dans = abs(ay) < D and (abs(ax) < D or ax > 0 and "e" in cotes or ax < 0 and "o" in cotes) \
                or abs(ax) < D and (ay < 0 and "n" in cotes or ay > 0 and "s" in cotes) \
                or tour and abs(ax) < demi and abs(ay) < D + 3
            if not dans:
                continue
            L = D - 6
            eau = abs(ax) < L and abs(ay) < L \
                or abs(ay) < L and (ax > 0 and "e" in cotes or ax < 0 and "o" in cotes) \
                or abs(ax) < L and (ay < 0 and "n" in cotes or ay > 0 and "s" in cotes)
            if eau:
                droit = abs(ax) >= L or ("e" in cotes and "o" in cotes)
                u, v = (x, y) if droit else (y, x)
                bord = abs(ay) >= L - 2 if abs(ax) >= L or "n" not in cotes and "s" not in cotes else abs(ax) >= L - 2
                coul = EAU_S if bord else EAU
                if not bord and h((u + 100) // 7, v, 6) > .72:
                    coul = EAU_C
            else:
                u = x if abs(ay) >= L and abs(ax) >= D or abs(ay) < D and abs(ax) >= L and ("e" in cotes or "o" in cotes) and not ("n" in cotes or "s" in cotes) else y
                if abs(ay) >= L and ("e" in cotes and "o" in cotes):
                    u = x
                bloc = math.floor((u + 96) / 16)
                coul = JOINT if (u + 96) % 16 == 0 else (CLAIR if h(bloc, 1 if x + y > 0 else 0, 7) > .3 else PIERRE)
                if coul == CLAIR and h(x, y, 8) > .93:
                    coul = BLANC
                if h(x // 3, y // 3, 12) > .965:
                    coul = MOUSSE
            t.p(x, cy + y, coul)
    # l'arête intérieure des murets, à l'ombre : l'eau est en contrebas
    a = t.a.copy()
    est_eau = (a[..., :3] == EAU[:3]).all(2) | (a[..., :3] == EAU_C[:3]).all(2) | (a[..., :3] == EAU_S[:3]).all(2)
    dessus = np.zeros_like(est_eau)
    dessus[1:] = est_eau[1:] & ~est_eau[:-1] & (a[:-1, :, 3] > 0)
    t.a[dessus] = CREUX
    cote = np.zeros_like(est_eau)
    cote[:, 1:] = est_eau[:, 1:] & ~est_eau[:, :-1] & (a[:, :-1, 3] > 0)
    t.a[cote] = CREUX


def cerner_sauf(t, cotes):
    """Cerne la travée puis rouvre les bords raccordés (le contour n'y passe pas : l'image s'arrête là)."""
    t.cerner()
    # vers le nord et le sud, l'image dépasse la travée : on enlève le trait posé au-delà du raccord
    for cote, y in (("n", -H - M // 2 - 1), ("s", -H + M // 2)):
        if cote in cotes:
            for x in range(-D, D):
                i, j = x + t.ox, y + t.oy
                if tuple(t.a[j, i]) == NOIR:
                    t.a[j, i] = 0


HAUT_IMG, BAS_IMG = H + M // 2 + 4, 20


def travee(cotes):
    t = Toile(M, HAUT_IMG, BAS_IMG)
    tour = not ("e" in cotes and "o" in cotes or "n" in cotes and "s" in cotes)
    if "s" not in cotes or "e" in cotes or "o" in cotes:
        face(t, cotes, tour)
    canal(t, cotes, tour)
    cerner_sauf(t, cotes)
    t.ecrire("travee_%s.png" % cotes)


def bras(cote):
    """De la tour de la fontaine au bord de sa travée : la même maçonnerie, sans la tour."""
    t = Toile(M, HAUT_IMG, BAS_IMG)
    if cote != "n":
        face(t, cote, True)
    canal(t, cote, True)
    cerner_sauf(t, cote)
    if cote == "n":
        t.a[t.oy - H + D:, :] = 0
    else:
        # le dessus va jusqu'au milieu de la tour : l'eau y entre ; dessous, la tour est celle de la fontaine
        i, j = t.ox, t.oy - H + D
        if cote == "e":
            t.a[j:, :i + TOUR - 3] = 0
        else:
            t.a[j:, i - TOUR + 3:] = 0
    t.ecrire("bras_%s.png" % cote)


def ombre(cotes):
    """Ombre portée vers l'est, à plat : sous un tronçon nord-sud, elle dessine les arches."""
    t = Toile(M * 2, M // 2, M // 2 + 8)
    n = c("1b1a24")      # pleine ici, pâlie en jeu (« opacite_ombre »)
    loin = M * 3 // 4
    for y in range(-M // 2, M // 2):
        for x in range(-M // 2, M):
            sombre = False
            if ("e" in cotes and x >= 0 or "o" in cotes and x < 0) and -M // 2 <= x < M // 2 and -D + 4 < y < D + 5:
                sombre = True
            if abs(x) < TOUR and abs(y) < D + 4:
                sombre = True
            if "n" in cotes and y < 0 or "s" in cotes and y >= 0:
                # le canal, au loin, et les arches qui y montent
                if loin - D < x < loin + D:
                    sombre = True
                elif 0 <= x <= loin - D:
                    f = x / (loin - D)
                    demi = PILE - 2 + max(0.0, f - .55) / .45 * (M / 2 - PILE + 2) * max(0.0, f - .55) / .45
                    sombre = sombre or abs(y) < demi
            if sombre:
                t.p(x, y, n)
    t.ecrire("ombre_%s.png" % cotes)


def noria():
    """La grande roue à godets, 4 images d'un seizième de tour."""
    r = H // 2 + 4
    cote = 2 * r + 20
    cote += -cote % 4
    haut = cote
    feuille = Image.new("RGBA", (cote * 4, haut))
    yy, xx = np.mgrid[0:haut, 0:cote]
    x, y = xx - cote / 2 + .5, yy - haut / 2 + .5
    d = np.hypot(x, y)
    for k in range(4):
        a = np.zeros((haut, cote, 4), np.uint8)
        tourne = k * math.pi / 32

        def trait(x1, y1, x2, y2, ep, coul, clair=None):
            lx, ly = x2 - x1, y2 - y1
            l2 = lx * lx + ly * ly
            u = np.clip(((x - x1) * lx + (y - y1) * ly) / l2, 0, 1)
            ex, ey = x - x1 - u * lx, y - y1 - u * ly
            m = np.hypot(ex, ey) < ep
            a[m] = coul
            if clair:
                a[m & (ey - ex * .4 < -ep * .35)] = clair

        # montants de la roue : deux jambes de charpente
        for s in (-1, 1):
            trait(0, 0, s * r * .5, r, 4.6, BOIS_N)
            trait(0, 0, s * r * .5, r, 3.4, BOIS_S, BOIS)
        for i in range(16):
            an = tourne + i * math.pi / 8
            co, si = math.cos(an), math.sin(an)
            trait(co * 8, si * 8, co * (r - 6), si * (r - 6), 2.6, BOIS_N)
            trait(co * 8, si * 8, co * (r - 6), si * (r - 6), 1.6, BOIS, BOIS_C)
            # entretoises en croix entre les rayons
            a2 = an + math.pi / 8
            trait(co * r * .62, si * r * .62, math.cos(a2) * (r - 14), math.sin(a2) * (r - 14), 1.2, BOIS_S)
        for rr, ep in ((r - 3, 3.2), (r * .62, 2.0)):
            an = np.abs(d - rr)
            a[an < ep + 1] = BOIS_N
            a[an < ep] = BOIS
            a[(an < ep) & (d - rr > 0) & (y < 0)] = BOIS_C
            a[(an < ep) & (d - rr < -ep * .3) & (y > 0)] = BOIS_S
        for i in range(32):
            an = tourne + i * math.pi / 16
            co, si = math.cos(an), math.sin(an)
            u, v = x * co + y * si - r, -x * si + y * co
            g = (np.abs(u) < 5) & (np.abs(v) < 4.5)
            a[g] = BOIS_N
            g = (np.abs(u) < 4) & (np.abs(v) < 3.5)
            a[g] = BOIS_C if si < .2 else BOIS
            if co < 0 or si < -.2:        # godets pleins : ceux qui montent, et en haut
                a[(np.abs(u - .5) < 2.4) & (np.abs(v) < 2)] = EAU_C if (i + k) % 2 else EAU
        a[d < 10] = BOIS_N
        a[d < 8.6] = BOIS_S
        a[(d < 6) & (y < 1)] = BOIS_C
        a[d < 2.5] = NOIR
        # le bas trempe dans l'eau : écume au ras du courant
        fil = int(haut / 2 + r - TREMPE)
        a[fil:] = 0
        for i in range(-46, 46):
            if h(i // 3, k, 21) > .25 + abs(i) / 80:
                j = fil - 1 + int(h(i // 4, k, 22) * 4)
                a[j:j + 2, int(cote / 2) + i] = BLANC if h(i // 2, k, 23) > .5 else EAU_C
        # gouttes qui retombent du côté qui monte
        for i in range(26):
            gx = -r + 4 + int(h(i, 1) * 26)
            gy = int((h(i, 2) + k / 4) % 1 * r * 1.5 - r * .6)
            if a[int(gy + haut / 2), int(gx + cote / 2), 3] == 0:
                a[int(gy + haut / 2):int(gy + haut / 2) + 3, int(gx + cote / 2)] = EAU_C
        feuille.alpha_composite(Image.fromarray(a), (k * cote, 0))
    feuille.save(os.path.join(SORTIE, "noria.png"))
    return cote


def fontaine():
    """L'arrivée : la tour où finit le canal, une niche, un bec de bronze et le grand bassin de la ville."""
    W, avant = M, 44
    haut = H + D + 12
    haut += -(haut + avant) % 4
    images = []
    for k in range(3):
        t = Toile(W, haut, avant)
        # tour, plus large que les piles, sans demi-arches ; le bassin est devant
        face(t, "", True, 2)
        canal(t, "", True)
        # niche en plein cintre au pied, d'où sort l'eau
        for x in range(-13, 13):
            for y in range(14, 74):
                if y < 60 or (x + .5) ** 2 + (y - 60) ** 2 < 169:
                    bord = abs(x + .5) > 11 or y >= 60 and (x + .5) ** 2 + (y - 60) ** 2 > 121
                    t.p(x, D - y, CLAIR if bord else CREUX if x < 4 else SOMBRE)
        # tête de bronze et filet d'eau
        for x in range(-4, 4):
            for y in range(46, 55):
                if (x + .5) ** 2 + (y - 50) ** 2 < 19:
                    t.p(x, D - y, BOIS_C if y > 50 else BOIS_S)
        for y in range(-10, 47):
            for x in range(-3, 3):
                t.p(x, D - y, EAU_C if (y + k * 3 + x) % 9 < 5 or abs(x + .5) < 1 else EAU)
        # bassin : margelle ovale, eau, paroi de pierres
        cy, rx, ry = 22, 44, 13
        for y in range(-ry - 2, ry + 20):
            for x in range(-W // 2, W // 2):
                d = ((x + .5) / rx) ** 2 + (y / ry) ** 2
                di = ((x + .5) / (rx - 6)) ** 2 + (y / (ry - 4)) ** 2
                if di < 1:
                    ride = math.hypot((x + .5) / 2.6, y + 6)
                    coul = EAU_C if (ride + 2 * k) % 6 < 1.4 and ride < 13 else EAU_S if y < -ry + 8 else EAU
                    if abs(x) < 7 and -9 < y < -4 and h(x, y, k) > .4:
                        coul = BLANC
                    t.p(x, cy + y, coul)
                elif d < 1:
                    t.p(x, cy + y, JOINT if int((math.atan2(y / ry, x / rx) + 4) * 6) != int((math.atan2(y / ry, (x + 1) / rx) + 4) * 6) else CLAIR if y < 6 else BLANC)
                elif y > 0 and abs(x + .5) < rx and y < ry * math.sqrt(1 - ((x + .5) / rx) ** 2) + 9:
                    coul = pierre(x + 300, 60 - y, 5, 6, 12)
                    if x > 22:
                        coul = {CLAIR: OMBRE, PIERRE: JOINT, OMBRE: SOMBRE}.get(coul, coul)
                    t.p(x, cy + y, coul)
        # filet d'eau devant la margelle du fond
        for y in range(cy - ry - 2, cy - 5):
            for x in range(-3, 3):
                t.p(x, y, EAU_C if (y + x - k * 3) % 9 < 5 else EAU)
        t.cerner()
        images.append(Image.fromarray(t.a))
    w, hh = images[0].size
    f = Image.new("RGBA", (w * 3, hh))
    for k, im in enumerate(images):
        f.paste(im, (k * w, 0))
    dossier = os.path.dirname(SORTIE)
    f.save(os.path.join(dossier, "aqueduc_fontaine.png"))
    return w, hh, avant


def main():
    os.makedirs(SORTIE, exist_ok=True)
    for cotes in ("eo", "ns", "ne", "no", "es", "so", "n", "e", "s", "o"):
        travee(cotes)
        ombre(cotes)
    for cote in "neo":
        bras(cote)
    print("travée", M, HAUT_IMG + BAS_IMG, "pied", HAUT_IMG, "noria", noria(), "fontaine", fontaine())


if __name__ == "__main__":
    main()
