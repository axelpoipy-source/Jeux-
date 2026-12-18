"""Dessins natifs en résolution d'art (2 pixels par unité du monde).

Les personnages et les animaux sont dessinés ici directement en pixels fins, avec un squelette
articulé (hanches, genoux, épaules, coudes) : les animations ont plus d'images et les membres
bougent en arc au lieu de glisser d'un bloc. Couleurs : uniquement la palette de l'âge (P).
Les coordonnées sont en pixels fins ; un cadre logique de 32 unités fait 64 pixels.
"""
import math

from PIL import Image, ImageDraw

from affinage import ECHELLE, RAMPES

VIDE = (0, 0, 0, 0)


def ton(P, nom, d):
    """Ton voisin dans la rampe de la palette : d = +1 plus clair, -1 plus sombre."""
    for r in RAMPES:
        if nom in r:
            i = max(0, min(len(r) - 1, r.index(nom) + d))
            return r[i]
    return nom


class Toile:
    """Une image fine et ses outils de tracé, couleurs nommées dans la palette."""

    def __init__(self, P, w, h):
        self.P = P
        self.img = Image.new("RGBA", (w, h), VIDE)
        self.d = ImageDraw.Draw(self.img)

    def c(self, nom):
        return self.P[nom] if isinstance(nom, str) else nom

    def px(self, x, y, nom):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.img.width and 0 <= y < self.img.height:
            self.img.putpixel((x, y), self.c(nom))

    def rect(self, x0, y0, x1, y1, nom):
        self.d.rectangle([int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))], fill=self.c(nom))

    def ellipse(self, cx, cy, rx, ry, nom):
        self.d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx), round(cy + ry)], fill=self.c(nom))

    def poly(self, pts, nom):
        self.d.polygon([(round(x), round(y)) for x, y in pts], fill=self.c(nom))

    def membre(self, p0, p1, r0, r1, nom):
        """Segment de membre épais, plus large à la base (r0) qu'au bout (r1), bouts arrondis."""
        x0, y0 = p0
        x1, y1 = p1
        n = max(2, int(math.hypot(x1 - x0, y1 - y0) * 2))
        for k in range(n + 1):
            t = k / n
            r = r0 + (r1 - r0) * t
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            if r < 0.8:
                self.px(x, y, nom)
            else:
                self.d.ellipse([round(x - r), round(y - r), round(x + r) - 1, round(y + r) - 1], fill=self.c(nom))

    def ligne(self, p0, p1, nom):
        self.d.line([tuple(map(round, p0)), tuple(map(round, p1))], fill=self.c(nom), width=1)

    def contour(self, nom="nuit_1"):
        """Contour d'un pixel fin autour de la silhouette."""
        src = self.img.copy()
        w, h = src.size
        pix = src.load()
        dst = self.img.load()
        c = self.c(nom)
        for y in range(h):
            for x in range(w):
                if pix[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and pix[nx, ny][3]:
                        dst[x, y] = c
                        break

    def opaque(self, x, y):
        return 0 <= x < self.img.width and 0 <= y < self.img.height and self.img.getpixel((x, y))[3] > 0


def _pt(o, ang, long):
    """Point au bout d'un segment partant de o, angle mesuré depuis la verticale (vers l'avant > 0)."""
    return (o[0] + math.sin(ang) * long, o[1] + math.cos(ang) * long)


# ---------------------------------------------------------------- humain
def _poses_humain():
    """Poses de la feuille : (ligne, liste de poses). Une pose donne les angles des membres."""
    idle = []
    for i in range(4):
        idle.append(dict(cA=0.06, gA=0.04, cB=-0.08, gB=0.06, bA=0.08, eA=0.12, bB=-0.06, eB=0.15,
                         penche=0.0, souffle=1 if i in (1, 2) else 0, cligne=(i == 3)))
    marche = []
    for i in range(8):
        f = 2 * math.pi * i / 8
        marche.append(dict(cA=0.5 * math.sin(f), gA=0.12 + 0.75 * max(0.0, math.cos(f)),
                           cB=0.5 * math.sin(f + math.pi), gB=0.12 + 0.75 * max(0.0, math.cos(f + math.pi)),
                           bA=-0.45 * math.sin(f), eA=0.35 + 0.15 * math.cos(f),
                           bB=0.45 * math.sin(f), eB=0.35 - 0.15 * math.cos(f),
                           penche=0.06, souffle=0, cligne=False))
    action = []
    for (pen, bras, coude, genou) in [(0.12, 0.35, 0.35, 0.1), (0.3, 0.3, 0.25, 0.3), (0.5, 0.15, 0.1, 0.5), (0.3, 0.3, 0.3, 0.3)]:
        action.append(dict(cA=0.35 + pen * 0.3, gA=genou + 0.3, cB=-0.2, gB=genou, bA=bras, eA=coude,
                           bB=0.2 + pen, eB=0.3, penche=pen, souffle=0, cligne=False))
    return [idle, marche, action]


def humain(P, cheveux="nuit_2", tunique="terre_2", ombre="terre_1", bas_tunique="terre_3", enfant=False):
    """Feuille du personnage : 8 colonnes x 3 lignes de cadres 32x32 unités (64x64 pixels fins).
    Ligne 0 : repos (4 images, respiration, clignement). Ligne 1 : marche (8 images).
    Ligne 2 : action, se pencher pour cueillir ou frapper (4 images)."""
    W = 32 * ECHELLE
    poses = _poses_humain()
    feuille = Image.new("RGBA", (W * 8, W * 3), VIDE)
    # proportions en pixels fins
    cuisse, tibia = (8, 7) if enfant else (11, 10)
    buste = 11 if enfant else 15
    rt = 6.5 if enfant else 7.0              # rayon de la tête
    bras_h, avant_bras = (6, 6) if enfant else (9, 8)
    sol = 61
    peau, peau_o = "terre_4", "terre_3"
    cheveux_c = ton(P, cheveux, +1)
    for ligne, liste in enumerate(poses):
        for col, p in enumerate(liste):
            t = Toile(P, W, W)
            # hanche placée pour que le pied le plus bas touche le sol
            def pieds(hy):
                res = []
                for cote in "AB":
                    h = (32, hy)
                    g = _pt(h, p["c" + cote], cuisse)
                    res.append((h, g, _pt(g, p["c" + cote] - p["g" + cote], tibia)))
                return res
            hy = 40.0
            bas = max(j[2][1] for j in pieds(hy))
            hy += sol - bas
            hy = round(hy)
            jambes = pieds(hy)
            hanche = (32, hy)
            epaule = _pt(hanche, math.pi - p["penche"], buste)   # vers le haut, penché en avant
            epaule = (epaule[0], epaule[1] - p["souffle"] * 0.5)
            cou = _pt(epaule, math.pi - p["penche"] * 1.3, 2.5)
            tete = (cou[0] + 1 + p["penche"] * 4, cou[1] - rt + 0.5)

            def jambe(j, arriere):
                h, g, pied = j
                pc = peau_o if arriere else peau
                t.membre(h, g, 3.2, 2.6, pc)
                t.membre(g, pied, 2.6, 2.0, pc)
                # bandes de cuir autour du mollet
                for k in (0.35, 0.65):
                    x = g[0] + (pied[0] - g[0]) * k
                    y = g[1] + (pied[1] - g[1]) * k
                    t.rect(x - 1.5, y, x + 1.5, y, "terre_1" if arriere else "terre_2")
                # pied chaussé de peau, tourné vers l'avant
                t.poly([(pied[0] - 2, pied[1] - 2), (pied[0] + 4, pied[1] - 1), (pied[0] + 4, pied[1] + 1), (pied[0] - 2, pied[1] + 1)],
                       "terre_1" if arriere else "terre_2")

            def bras(cote, arriere):
                pc = peau_o if arriere else peau
                coude = _pt(epaule, p["b" + cote] + p["penche"], bras_h)
                main = _pt(coude, p["b" + cote] + p["penche"] + p["e" + cote], avant_bras)
                t.membre(epaule, coude, 2.6, 2.2, pc)
                t.membre(coude, main, 2.2, 1.8, pc)
                t.ellipse(main[0], main[1], 2, 2, pc)
                return main

            # bras et jambe du côté éloigné, plus sombres
            bras("B", True)
            jambe(jambes[1], True)
            jambe(jambes[0], False)
            # tunique de peau : du haut des épaules à mi-cuisse, ourlet effrangé
            lx = 7.0 if not enfant else 5.5
            ourlet = hy + (5 if enfant else 7)
            haut = epaule[1] - 1
            pts = [(epaule[0] - lx, haut + 1), (epaule[0] + lx - 1, haut), (hanche[0] + lx + 1, ourlet), (hanche[0] - lx - 1, ourlet)]
            t.poly(pts, tunique)
            # ombre du dos (côté gauche, la lumière vient de devant et d'en haut)
            for y in range(int(haut), int(ourlet) + 1):
                k = (y - haut) / max(1, ourlet - haut)
                xg = epaule[0] - lx + (hanche[0] - lx - 1 - (epaule[0] - lx)) * k
                t.rect(xg, y, xg + 1.5, y, ombre)
            # franges de l'ourlet
            x0 = int(hanche[0] - lx - 1)
            for k, x in enumerate(range(x0, int(hanche[0] + lx + 2))):
                if k % 2 == 0:
                    t.px(x, ourlet + 1, bas_tunique)
                t.px(x, ourlet, bas_tunique)
            # ceinture de cuir et poils de la fourrure
            yc = hy - 2
            t.rect(hanche[0] - lx, yc, hanche[0] + lx, yc, "terre_1")
            t.px(hanche[0] + 2, yc + 1, "terre_1")
            for k in range(9):
                x = epaule[0] - lx + 2 + (k * 5) % int(2 * lx - 2)
                y = haut + 3 + (k * 7) % max(3, int(ourlet - haut - 4))
                t.px(x, y, bas_tunique if k % 2 else ombre)
            # tête : crâne, profil du visage tourné vers la droite (front, arcade, nez, lèvres, menton)
            cx, cy = tete
            t.rect(cou[0] - 2, cou[1] - 3, cou[0] + 1.5, epaule[1], peau_o)  # cou
            t.ellipse(cx, cy, rt - 1, rt, peau)
            k = rt / 7.0
            profil = [(cx + 1, cy - rt + 1), (cx + 4 * k, cy - 4 * k), (cx + 6 * k, cy - 1), (cx + 6 * k, cy),
                      (cx + 8 * k, cy + 2.5 * k), (cx + 6 * k, cy + 3.5 * k), (cx + 6.5 * k, cy + 4.5 * k),
                      (cx + 5.5 * k, cy + 5.5 * k), (cx + 5 * k, cy + 7 * k), (cx, cy + rt), (cx - 1, cy)]
            t.poly(profil, peau)
            t.px(cx + 7 * k, cy + 3 * k, peau_o)                            # narine
            t.rect(cx + 4.5 * k, cy + 4.5 * k, cx + 5.5 * k, cy + 4.5 * k, peau_o)  # bouche
            t.rect(cx + 1, cy + 5 * k, cx + 4 * k, cy + 6 * k, peau_o)      # ombre sous la mâchoire
            # cheveux : calotte, mèches longues dans le dos, frange courte sur le front
            t.ellipse(cx - 1.5, cy - 2, rt - 0.5, rt - 2, cheveux)
            t.rect(cx - rt, cy - 2, cx - 2, cy + rt + (1 if enfant else 4), cheveux)
            t.rect(cx - rt - 1, cy + 1, cx - rt + 1, cy + rt + (2 if enfant else 5), cheveux)
            t.poly([(cx, cy - rt + 0.5), (cx + 5 * k, cy - 4.5 * k), (cx + 4 * k, cy - 2.5 * k), (cx + 2, cy - 3), (cx, cy - 1)], cheveux)
            for j in range(3):                                              # reflets des mèches
                t.ligne((cx - rt + 2 + j * 2, cy - rt + 3), (cx - rt + 1 + j * 2, cy + 3 + j), cheveux_c)
            t.rect(cx - 1, cy + 1, cx, cy + 3, peau_o)                      # oreille
            t.px(cx, cy + 2, peau)
            # oeil et arcade (clignement : trait fermé)
            ex = cx + 4 * k
            if p["cligne"]:
                t.rect(ex - 1, cy + 1, ex, cy + 1, peau_o)
            else:
                t.rect(ex - 1, cy, ex, cy + 1, "nuit_1")
                t.px(ex, cy, "ciel_4")
            t.rect(ex - 1, cy - 1, ex + 1.5, cy - 1, peau_o)
            # épaule couverte de fourrure, puis bras proche
            t.ellipse(epaule[0] + 1, epaule[1] + 1, 3, 2.5, tunique)
            bras("A", False)
            t.px(epaule[0] + 2, epaule[1], bas_tunique)
            t.contour()
            feuille.paste(t.img, (col * W, ligne * W))
    feuille.info["fine"] = True
    return feuille


# ---------------------------------------------------------------- quadrupèdes
def quadrupede(P, W, H, L, hc, hp, robe, ombre, ventre, tete=(5, 4), cou=3, queue=None,
               sombre_pattes=None, epaisseur_patte=1, calque_extra=None):
    """Quadrupède de profil tourné vers la droite, en pixels fins. Les mesures sont en unités
    logiques (comme l'ancienne version) : W, H cadre ; L, hc longueur et hauteur du corps ;
    hp longueur des pattes ; tete (largeur, hauteur) ; cou ; queue (longueur) ou None.
    Ligne 0 : repos, 4 images (la tête descend brouter puis remonte, la queue bat).
    Ligne 1 : marche, 8 images (pas diagonal : chaque patte plie le genou en avançant).
    calque_extra(ligne, f, hx, hy, x0, top) rend un calque logique (bois, cornes, crinière…)
    posé par-dessus après agrandissement Scale2x."""
    from affinage import affiner
    E = ECHELLE
    feuille = Image.new("RGBA", (W * E * 8, H * E * 2), VIDE)
    pattes_c = sombre_pattes or ombre
    clair = ton(P, robe, +1)
    sol = H * E - 1
    x0 = (W - L - tete[0]) // 2
    top = H - 1 - hp - hc
    bx0, bx1 = x0 * E, (x0 + L) * E + 1          # corps en pixels fins
    by0, by1 = top * E, (top + hc) * E + 1
    ep = max(1.4, epaisseur_patte * 1.1 + 0.4)   # demi-épaisseur des pattes
    for ligne, n in ((0, 4), (1, 8)):
        for f in range(n):
            t = Toile(P, W * E, H * E)
            phase = 2 * math.pi * f / n
            souffle = 0.5 * math.sin(phase) if ligne == 0 else 0
            rebond = 0.6 * abs(math.sin(2 * phase)) if ligne == 1 else 0
            oy = -rebond
            # pattes : arrière gauche/droite, avant gauche/droite ; les lointaines d'abord, plus sombres
            hanches = [(bx0 + 3 + ep, True, 0.5), (bx1 - 4 - ep, True, 0.0),
                       (bx0 + 2 + 2 * ep, False, 0.0), (bx1 - 3 - 2 * ep, False, 0.5)]
            for (hx_, loin, dec) in hanches:
                if ligne == 1:
                    a = 0.32 * math.sin(phase + dec * 2 * math.pi + (0.25 * 2 * math.pi if hx_ > (bx0 + bx1) / 2 else 0))
                    lever = max(0.0, math.cos(phase + dec * 2 * math.pi + (0.25 * 2 * math.pi if hx_ > (bx0 + bx1) / 2 else 0)))
                else:
                    a, lever = 0.0, 0.0
                haut = (hx_, by0 + (by1 - by0) * 0.55 + oy)
                long_tot = sol - haut[1]
                l1, l2 = long_tot * 0.5, long_tot * 0.5
                genou = _pt(haut, a, l1)
                plie = 0.8 * lever          # en avançant, le bas de la patte se replie vers l'arrière
                sabot = _pt(genou, a - plie, l2)
                # le sabot au sol ne descend pas sous la ligne de sol
                if sabot[1] > sol:
                    sabot = (sabot[0], sol)
                c = ombre if loin else pattes_c
                t.membre(haut, genou, ep + 0.8, ep, c if loin else robe)
                t.membre(genou, sabot, ep, ep - 0.3, c)
                t.rect(sabot[0] - ep, sabot[1] - 1, sabot[0] + ep - 0.5, sabot[1], "nuit_2" if not loin else "nuit_1")
            # corps : masse arrondie, ventre plus clair, dos éclairé
            cx, cy = (bx0 + bx1) / 2, (by0 + by1) / 2 + oy
            rx, ry = (bx1 - bx0) / 2 + 1, (by1 - by0) / 2 + 1 + souffle * 0.5
            t.ellipse(cx, cy, rx, ry, robe)
            t.ellipse(bx1 - ry * 0.8, cy - 0.5, ry * 0.9, ry, robe)                # poitrail
            t.ellipse(bx0 + ry * 0.7, cy - 0.5, ry * 0.85, ry * 0.95, robe)         # croupe
            for x in range(int(bx0 + 2), int(bx1 - 1)):
                k = (x - cx) / rx
                yb = cy + ry * math.sqrt(max(0.0, 1 - k * k)) - 1
                if abs(k) < 0.75:
                    t.rect(x, yb - 1.5, x, yb, ventre)
                yh = cy - ry * math.sqrt(max(0.0, 1 - k * k)) + 1
                if abs(k) < 0.8:
                    t.px(x, yh + 1, clair)
            # poils : quelques mèches plus sombres sur le flanc
            for k in range(6):
                x = bx0 + 4 + (k * 7) % max(4, int(bx1 - bx0 - 8))
                y = by0 + 3 + (k * 5) % max(2, int(by1 - by0 - 6)) + oy
                t.px(x, y, ombre)
                t.px(x + 1, y + 1, ombre)
            # queue
            if queue:
                bat = math.sin(phase * (2 if ligne == 0 else 1)) * 1.5
                t.membre((bx0 + 1, by0 + 2 + oy), (bx0 - 2 + bat, by0 + 2 + queue * E + oy), 1.4, 1.0, ombre)
            # cou et tête : au repos, la tête descend vers l'herbe puis remonte
            baisse = (0.5 - 0.5 * math.cos(phase)) if ligne == 0 else 0.0
            tw, th = tete[0] * E, tete[1] * E
            hx_up, hy_up = (x0 + L) * E, (top - cou) * E
            hx_bas, hy_bas = hx_up + 2, min(sol - th - 1, by1 + 2)
            hx = hx_up + (hx_bas - hx_up) * baisse
            hy = hy_up + (hy_bas - hy_up) * baisse + oy - (0.5 * math.sin(phase * 2) if ligne == 1 else 0)
            racine = (bx1 - ry * 0.9, by0 + 3 + oy)
            t.membre(racine, (hx + 2, hy + th * 0.5), max(2.5, ry * 0.6), max(2.0, th * 0.35), robe)
            t.ellipse(hx + tw * 0.4, hy + th * 0.45, tw * 0.45, th * 0.5, robe)       # crâne
            t.rect(hx + tw * 0.4, hy + th * 0.35, hx + tw - 1, hy + th - 1, robe)       # museau
            t.rect(hx + tw - 2, hy + th - 2, hx + tw - 1, hy + th - 1, ombre)          # naseau
            t.rect(hx + tw * 0.4, hy + th - 1, hx + tw - 2, hy + th - 1, ombre)        # mâchoire
            t.poly([(hx + 1, hy + 1), (hx - 1, hy - 3), (hx + 3, hy)], ombre)          # oreille
            ex, ey = hx + tw * 0.55, hy + th * 0.3
            t.rect(ex, ey, ex + 1, ey + 1, "nuit_1")
            t.px(ex + 1, ey, "ciel_4")
            if calque_extra:
                lx, ly = int(round(hx / E)), int(round(hy / E))
                cal = calque_extra(ligne, f % 2, lx, ly, x0, top)
                if cal is not None:
                    fin = affiner(cal, P, grain=False, modele=False)
                    t.img.alpha_composite(fin, (0, int(round(oy))))
            t.contour()
            feuille.paste(t.img, (f * W * E, ligne * H * E))
    feuille.info["fine"] = True
    return feuille


# ---------------------------------------------------------------- interface
def _goutte(t, ox, oy):
    t.poly([(ox + 10, oy + 2), (ox + 15, oy + 10), (ox + 5, oy + 10)], "eau_1")
    t.ellipse(ox + 10, oy + 12.5, 5.5, 5, "eau_1")
    t.ellipse(ox + 10, oy + 12.5, 4, 3.5, "eau_2")
    t.poly([(ox + 10, oy + 4), (ox + 13, oy + 10), (ox + 7, oy + 10)], "eau_2")
    t.rect(ox + 7, oy + 11, ox + 7, oy + 13, "ciel_4")
    t.px(ox + 8, oy + 9, "ciel_4")


def _cuissot(t, ox, oy):
    t.membre((ox + 5, oy + 15), (ox + 13, oy + 7), 1.2, 1.2, "ciel_4")       # os
    t.ellipse(ox + 4, oy + 16, 2, 2, "ciel_4")
    t.ellipse(ox + 6, oy + 17, 1.5, 1.5, "ciel_4")
    t.ellipse(ox + 12.5, oy + 7.5, 5.5, 5, "fruit_1")                         # chair
    t.ellipse(ox + 12, oy + 7, 4, 3.5, "fruit_2")
    t.rect(ox + 10, oy + 5, ox + 12, oy + 5, "ciel_3")


def _coeur(t, ox, oy):
    t.ellipse(ox + 6.5, oy + 7, 4.5, 4.5, "fruit_1")
    t.ellipse(ox + 13.5, oy + 7, 4.5, 4.5, "fruit_1")
    t.poly([(ox + 2, oy + 8), (ox + 18, oy + 8), (ox + 10, oy + 17)], "fruit_1")
    t.ellipse(ox + 6.5, oy + 7, 3, 3, "fruit_2")
    t.ellipse(ox + 13, oy + 7.5, 3, 3, "fruit_2")
    t.poly([(ox + 4, oy + 8), (ox + 16, oy + 8), (ox + 10, oy + 14)], "fruit_2")
    t.rect(ox + 5, oy + 5, ox + 6, oy + 5, "ciel_4")


def _soleil(t, ox, oy):
    for k in range(8):
        a = k * math.pi / 4
        t.membre((ox + 10 + math.cos(a) * 6, oy + 10 + math.sin(a) * 6), (ox + 10 + math.cos(a) * 9, oy + 10 + math.sin(a) * 9), 0.9, 0.6, "sable_2")
    t.ellipse(ox + 10, oy + 10, 5, 5, "sable_2")
    t.ellipse(ox + 10, oy + 10, 3.5, 3.5, "sable_3")


def _flocon(t, ox, oy):
    for k in range(3):
        a = k * math.pi / 3
        dx, dy = math.cos(a) * 8, math.sin(a) * 8
        t.ligne((ox + 10 - dx, oy + 10 - dy), (ox + 10 + dx, oy + 10 + dy), "ciel_4")
        for s in (-1, 1):
            x, y = ox + 10 + s * dx * 0.7, oy + 10 + s * dy * 0.7
            b = a + math.pi / 2
            t.ligne((x - math.cos(b) * 2, y - math.sin(b) * 2), (x + math.cos(b) * 2, y + math.sin(b) * 2), "ciel_3")


def _tribu(t, ox, oy):
    # trois silhouettes : deux en retrait, plus sombres, une devant
    for (x, y, corps, tete) in ((4.5, 6, "terre_2", "terre_3"), (15.5, 6, "terre_2", "terre_3"), (10, 4, "terre_3", "terre_4")):
        t.ellipse(ox + x, oy + y + 8, 3.5, 4.5, corps)
        t.ellipse(ox + x, oy + y + 1, 2.5, 2.5, tete)
        t.rect(ox + x - 2, oy + y - 1.5, ox + x + 1, oy + y - 0.5, "nuit_2")
        t.rect(ox + x - 3.5, oy + y + 4, ox + x + 3.5, oy + y + 4, "nuit_2")


def _vivres(t, ox, oy):
    # panier de vannerie plein de baies
    t.ellipse(ox + 10, oy + 9, 7, 3.5, "fruit_1")
    t.px(ox + 7, oy + 7, "fruit_2")
    t.px(ox + 12, oy + 6, "fruit_2")
    t.px(ox + 10, oy + 8, "fruit_2")
    t.poly([(ox + 2, oy + 10), (ox + 18, oy + 10), (ox + 15, oy + 17), (ox + 5, oy + 17)], "terre_3")
    for k in range(4):
        t.ligne((ox + 5 + k * 3.5, oy + 11), (ox + 6 + k * 3, oy + 16), "terre_2")
    t.rect(ox + 3, oy + 10, ox + 17, oy + 10, "terre_4")


def _lune(t, ox, oy):
    # sommeil : croissant de lune et deux petites étoiles
    t.ellipse(ox + 9, oy + 10, 7, 7, "sable_3")
    t.ellipse(ox + 9, oy + 10, 5.5, 5.5, "ciel_4")
    t.ellipse(ox + 13, oy + 7.5, 6, 6, VIDE)
    t.px(ox + 16, oy + 12, "ciel_4")
    t.px(ox + 17, oy + 3, "sable_3")
    t.px(ox + 13, oy + 2, "ciel_4")


ICONES_INTERFACE = {
    "besoin_eau": _goutte, "besoin_nourriture": _cuissot, "besoin_sante": _coeur, "besoin_sommeil": _lune,
    "ressenti_chaleur": _soleil, "ressenti_froid": _flocon, "tribu": _tribu, "vivres": _vivres,
}


def icone_interface(P, nom):
    """Pictogramme 10x10 unités (20x20 pixels fins), avec contour sombre pour rester lisible
    sur n'importe quel fond."""
    t = Toile(P, 20, 20)
    ICONES_INTERFACE[nom](t, 0, 0)
    t.contour()
    t.img.info["fine"] = True
    return t.img


def peau(P, presse=False, panneau=False):
    """Pièce de cuir pour les boutons et les panneaux (texture à 9 tranches, marges de 4 unités) :
    bords arrondis, couture de points clairs, grain du cuir. 16x16 unités (32x32 pixels fins)."""
    t = Toile(P, 32, 32)
    fond = "nuit_2" if panneau else ("terre_1" if presse else "terre_1")
    bord = "terre_1" if panneau else ("nuit_2" if presse else "terre_2")
    t.d.rounded_rectangle([0, 0, 31, 31], radius=5, fill=P["nuit_1"])
    t.d.rounded_rectangle([1, 1, 30, 30], radius=4, fill=P[bord])
    t.d.rounded_rectangle([3, 3, 28, 28], radius=3, fill=P[fond])
    if not presse:
        t.rect(5, 2, 26, 2, ton(P, bord, +1))                 # arête éclairée
    # couture : points clairs réguliers à 2 pixels du bord intérieur (tombent sur la grille 4)
    for k in range(6, 27, 4):
        for (x, y) in ((k, 5), (k, 26), (5, k), (26, k)):
            t.px(x, y, "terre_3" if panneau else "terre_3")
    # grain
    for k in range(10):
        x, y = 8 + (k * 7) % 16, 8 + (k * 11) % 16
        t.px(x, y, ton(P, fond, +1) if k % 2 else ton(P, fond, -1))
    t.img.info["fine"] = True
    return t.img


# ---------------------------------------------------------------- ciel
def _limite_ciel(limites, phases, i, x, W):
    """Limite ondulée entre deux bandes du ciel, périodique sur la largeur W (raccord sans couture)."""
    k = math.tau / W
    return limites[i] + 5 * math.sin(x * k * 2 + phases[i]) + 2 * math.sin(x * k * 9 + phases[i + 3])


def ciel(P, graine=3):
    """Ciel d'aube en pixels fins (960x540), fixe : bandes de couleur aux limites ondulées et
    soleil levant (à l'infini, il ne défile pas). Les traînées et les nuages sont sur une couche à
    part (nuages()) qui défile lentement."""
    import random
    rng = random.Random(graine)
    W, H = 480 * ECHELLE, 270 * ECHELLE
    t = Toile(P, W, H)
    pix = t.img.load()
    bandes = ["ciel_1", "ciel_2", "ciel_3", "ciel_4"]
    limites = [0, 140, 250, 330, H]
    phases = [rng.random() * 6 for _ in range(8)]
    for x in range(W):
        for y in range(H):
            bande = 0
            for i in range(1, 4):
                if y >= _limite_ciel(limites, phases, i, x, W):
                    bande = i
            pix[x, y] = P[bandes[bande]]
    cx, cy, r = 744, 336, 28
    t.ellipse(cx, cy, r + 2, r + 2, "ciel_3")
    t.ellipse(cx, cy, r, r, "ciel_4")
    t.img.info["fine"] = True
    return t.img


def nuages(P, graine=3):
    """Couche de nuages (960x540, transparente, raccord sans couture à gauche et à droite) :
    voiles d'altitude en longues traînées près des limites de couleur du ciel, et cumulus aplatis
    modelés en quatre tons (ombre, corps, reflets du soleil levant à droite, dessous éclairé)."""
    import random
    rng = random.Random(graine)
    W, H = 480 * ECHELLE, 270 * ECHELLE
    t = Toile(P, W, H)
    pix = t.img.load()
    bandes = ["ciel_1", "ciel_2", "ciel_3", "ciel_4"]
    limites = [0, 140, 250, 330, H]
    phases = [rng.random() * 6 for _ in range(8)]

    def mettre(x, y, nom):
        if 0 <= y < H:
            pix[x % W, y] = P[nom]

    # voiles : traînées de la couleur suivante juste au-dessus de chaque limite
    for i in range(1, 4):
        for reste in range(3, 34, 2):
            n = int(round(4 * (1 - reste / 34) ** 1.6))
            for _ in range(n):
                x0 = rng.randint(0, W)
                longueur = rng.randint(30, 120)
                for x in range(x0, x0 + longueur):
                    y = int(_limite_ciel(limites, phases, i, x % W, W)) - reste
                    mettre(x, y, bandes[i])
                    if x0 + 8 < x < x0 + longueur - 8 and reste > 5:
                        mettre(x, y + 1, bandes[i])

    def ellipse(cx, cy, rx, ry, nom):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1.0:
                    mettre(x, y, nom)

    # cumulus : bosses arrondies posées sur une base plate
    places = []
    for _ in range(7):
        for _essai in range(20):
            x0 = rng.randint(0, W)
            y0 = rng.randint(60, 240)
            if all(abs(y0 - py) > 26 or min(abs(x0 - px_), W - abs(x0 - px_)) > 260 for px_, py in places):
                break
        places.append((x0, y0))
        l = rng.randint(90, 220)
        bosses = []
        x = x0
        while x < x0 + l:
            u = (x - x0) / l
            rb = rng.uniform(12, 24) * (0.3 + 0.7 * math.sin(math.pi * u) ** 1.5)
            bosses.append((x, rb))
            x += rng.randint(10, 18)
        haut_ciel = y0 < 150
        corps = "ciel_2" if haut_ciel else "ciel_3"
        ombre = "ciel_1" if haut_ciel else "ciel_2"
        reflet = "ciel_3" if haut_ciel else "ciel_4"
        for bx, rb in bosses:              # ombre : silhouette un peu plus large, en bas à gauche
            ellipse(bx - 1, y0 - rb * 0.6 + 1, rb + 2, rb * 0.8 + 1, ombre)
        for bx, rb in bosses:              # corps
            ellipse(bx + 1, y0 - rb * 0.66, rb, rb * 0.76, corps)
        for bx, rb in bosses:              # reflets côté soleil (à droite, en haut)
            ellipse(bx + rb * 0.3 + 1, y0 - rb * 0.95, rb * 0.55, rb * 0.38, reflet)
        for x in range(x0 + 3, x0 + l - 3):  # dessous plat, éclairé par le soleil bas
            mettre(x, y0 + 1, ombre)
            if x0 + 10 < x < x0 + l - 12:
                mettre(x, y0 + 2, reflet if not haut_ciel else "ciel_3")
    t.img.info["fine"] = True
    return t.img


# ---------------------------------------------------------------- eau en perspective
def eau_en_perspective(img_logique, P, horizon, graine=0, berges=None):
    """Affine un fond (taille logique) puis repeint son eau en perspective, en pixels fins :
    - un liseré clair à l'horizon, l'eau plus claire au loin (elle reflète le ciel) ;
    - des rides dont les rangées se resserrent vers l'horizon (espacement quadratique) et dont
      les traits raccourcissent avec la distance : l'eau fuit vers un point de fuite ;
    - berges (facultatif) : [(x_bas, x_horizon), ...] en unités, lignes de rive qui convergent
      vers le point de fuite ; l'herbe est peinte au-delà de chaque rive.
    horizon : ligne (unités) où l'eau rejoint la rive lointaine ou l'horizon de la mer."""
    from affinage import affiner
    import random
    E = ECHELLE
    rng = random.Random(graine)
    eau = {P["eau_1"][:3], P["eau_2"][:3]}
    W, H = img_logique.size
    src = img_logique.load()
    masque = [[False] * W for _ in range(H)]
    for y in range(horizon, H):
        for x in range(W):
            c = src[x, y]
            if c[3] and c[:3] in eau:
                masque[y][x] = True
        # écume d'origine entourée d'eau : elle est redessinée aussi
        for x in range(1, W - 1):
            if not masque[y][x] and src[x, y][3] and masque[y][x - 1] and (masque[y][x + 1] or src[x + 1, y][:3] == src[x, y][:3]):
                if src[x, y][:3] in (P["ciel_4"][:3], P["ciel_3"][:3]):
                    masque[y][x] = True
    fine = affiner(img_logique, P, graine, grain=False).copy()
    pix = fine.load()
    yh, yb = horizon * E, H * E
    hauteur = yb - yh
    # rangées de rides : serrées au loin, espacées près de nous
    N = 26
    rangees = sorted({yh + 2 + int(hauteur * (k / N) ** 2) for k in range(1, N + 1)})
    rides = set()
    for k, y in enumerate(rangees):
        z = (y - yh) / hauteur
        long_ = 2 + int(26 * z)
        ecart = long_ + 3 + int(20 * z)
        x = rng.randint(0, ecart)
        while x < W * E:
            l = max(1, long_ + rng.randint(-long_ // 3, long_ // 3))
            for dx in range(l):
                rides.add((x + dx, y))
                if z > 0.55 and 1 < dx < l - 2:
                    rides.add((x + dx, y + 1))
            x += l + ecart + rng.randint(0, ecart)
    for y in range(yh, yb):
        z = (y - yh) / hauteur
        for x in range(W * E):
            if not masque[y // E][x // E]:
                continue
            if y - yh < 1:
                c = "ciel_4"
            elif z < 0.06:
                c = "eau_2"
            else:
                c = "eau_1"
            if (x, y) in rides:
                c = "ciel_3" if z < 0.18 and (x * 31 + y) % 5 == 0 else ("eau_1" if z < 0.06 else "eau_2")
            pix[x, y] = P[c]
    t = Toile(P, 1, 1)
    t.img, t.d = fine, ImageDraw.Draw(fine)
    if berges:
        cx_fuite = W * E / 2
        for (xb, xh) in berges:
            xb, xh = xb * E, xh * E
            gauche = xb < cx_fuite
            pts = [(xb, yb), (xh, yh)]
            bord = [(0, yh), (0, yb)] if gauche else [(W * E - 1, yh), (W * E - 1, yb)]
            t.poly(pts + (bord[::-1] if not gauche else bord[::-1]) if False else [(xb, yb), (xh, yh)] + ([(0, yh), (0, yb)] if gauche else [(W * E - 1, yh), (W * E - 1, yb)]), "vegetation_1")
            # prairie de la rive en perspective : touffes d'herbe plus petites et plus serrées au loin
            for k in range(1, 40):
                yk = yh + int(hauteur * (k / 40) ** 2)
                z = (yk - yh) / hauteur
                xr = xh + (xb - xh) * z            # x de la rive sur cette rangée
                x = 0.0 if gauche else xr + 3
                fin = xr - 3 if gauche else W * E
                while x < fin:
                    l = 1 + int(4 * z)
                    if rng.random() < 0.55:
                        t.rect(x, yk, x + l, yk, "vegetation_2" if rng.random() < 0.7 else "vegetation_0")
                        if z > 0.4 and rng.random() < 0.3:
                            t.px(x + l // 2, yk - 1, "vegetation_3")
                    x += l + 2 + int(10 * (1 - z)) + rng.randint(0, 6)
            # liseré de la rive, plus clair, et roseaux de plus en plus petits vers le loin
            for k in range(0, 101):
                s = k / 100
                x = xb + (xh - xb) * s
                y = yb + (yh - yb) * s
                t.px(x, y, "vegetation_3")
                t.px(x + (1 if gauche else -1), y, "vegetation_2")
                if k % 4 == 0 and k < 96:
                    h = int(2 + 12 * (1 - s))
                    for j in range(h):
                        t.px(x + (-1 if gauche else 1) * (2 + k % 3), y - j, "vegetation_2" if j < h - 2 else "vegetation_3")
    fine.info["fine"] = True
    return fine


# ---------------------------------------------------------------- chaînes de montagnes
# Couleurs d'un plan de montagnes selon sa distance : plus il est loin, plus il se fond dans
# l'air (perspective atmosphérique), sans jamais devenir une silhouette d'une seule couleur.
TEINTES_MONTAGNE = {
    "brume": {"ombre": "ciel_2", "lumiere": "lointain_2", "ravine": "lointain_1",
              "neige": "ciel_4", "neige_ombre": "neige_ombre", "prairie": "lointain_2",
              "prairie_ombre": "lointain_1", "foret": "lointain_1", "foret_lumiere": "lointain_3"},
    "loin": {"ombre": "lointain_1", "lumiere": "lointain_2", "ravine": "ciel_1",
             "neige": "ciel_4", "neige_ombre": "neige_ombre", "prairie": "lointain_4",
             "prairie_ombre": "lointain_3", "foret": "lointain_3", "foret_lumiere": "lointain_4"},
    "milieu": {"ombre": "roche_ombre", "lumiere": "pierre_1", "ravine": "nuit_2",
               "neige": "ciel_4", "neige_ombre": "neige_ombre", "prairie": "vegetation_3",
               "prairie_ombre": "vegetation_2", "foret": "vegetation_1", "foret_lumiere": "vegetation_2"},
    "proche": {"ombre": "pierre_1", "lumiere": "pierre_2", "ravine": "roche_ombre",
               "neige": "ciel_4", "neige_ombre": "neige_ombre", "prairie": "vegetation_3",
               "prairie_ombre": "vegetation_2", "foret": "vegetation_0", "foret_lumiere": "vegetation_1"},
}


def _hache(*v):
    h = 2166136261
    for a in v:
        h = ((h ^ (int(a) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
    return h


def plan_montagnes(t, rng, base, bord, hauteur, nb_pics, teinte, neige=0.35, prairie=0.7,
                   foret=0.78, bas=None, fondu_bord=90, pics=None):
    """Dessine sur la toile t (pixels fins) un plan de montagnes détaillé et renvoie son profil.

    base : pied des montagnes (y fin) ; bord : hauteur aux deux extrémités (raccord entre
    segments) ; hauteur : élévation des sommets ; neige, prairie, foret : limites de la neige,
    des alpages et de la forêt, en fraction de la hauteur depuis le sommet. Le soleil est à droite :
    chaque pic a une face éclairée et une face à l'ombre de part et d'autre de son arête, creusées
    de ravines qui rayonnent depuis le sommet."""
    W, H = t.img.size
    bas = H if bas is None else bas
    c = {k: t.P[v] for k, v in TEINTES_MONTAGNE[teinte].items()}
    if pics is None:
        pics = []
        pas = W / nb_pics
        for i in range(nb_pics):
            cx = pas * (i + 0.5) + rng.uniform(-pas * 0.35, pas * 0.35)
            pics.append(cx)
    sommets = []
    for cx in pics:
        sommets.append({
            "cx": cx, "haut": base - hauteur * rng.uniform(0.55, 1.0),
            "pg": rng.uniform(0.55, 1.05), "pd": rng.uniform(0.55, 1.05),
            "ph": rng.random() * 6.28, "rav": rng.uniform(2.2, 4.0)})
    ph = [rng.random() * 6.28 for _ in range(4)]
    prof, maitre = [], []
    for x in range(W):
        mieux, qui = 1e9, 0
        for i, s in enumerate(sommets):
            d = x - s["cx"]
            v = s["haut"] + (s["pg"] if d < 0 else s["pd"]) * abs(d)
            if v < mieux:
                mieux, qui = v, i
        # arête dentelée : petits ressauts et brèches
        mieux += 3 * math.sin(x * 0.13 + ph[0]) + 2 * math.sin(x * 0.41 + ph[1]) + 1.2 * math.sin(x * 1.3 + ph[2])
        mieux = min(mieux, base + 4 * math.sin(x * 0.02 + ph[3]))
        e = min(x, W - 1 - x)
        if e < fondu_bord:
            k = (1 - e / fondu_bord) ** 2
            mieux = mieux * (1 - k) + bord * k
        prof.append(int(mieux))
        maitre.append(qui)
    pix = t.img.load()
    for x in range(W):
        y0 = max(0, prof[x])
        s = sommets[maitre[x]]
        hauteur_pic = max(20.0, base - s["haut"])
        for y in range(y0, bas):
            prof_rel = (y - s["haut"]) / hauteur_pic      # 0 au sommet, 1 au pied
            # arête qui serpente en descendant : face éclairée à droite
            arete = s["cx"] + 7 * math.sin((y - s["haut"]) * 0.045 + s["ph"]) * min(1.0, prof_rel * 3)
            eclaire = x > arete
            angle = (x - s["cx"]) / max(6.0, y - s["haut"] + 6)
            onde = math.sin(angle * s["rav"] * 6.28 + s["ph"] + 1.4 * math.sin(y * 0.035 + angle * 3))
            # ravines interrompues par endroits (éboulis, ressauts) au lieu de traits continus
            coupe = _hache(int(angle * s["rav"] * 2 + 50), int(y // 9), 5) % 5 == 0
            ravine = onde > 0.9 and not coupe
            crete_rav = onde < -0.95 and not coupe
            bruit = 0.06 * math.sin(x * 0.07 + ph[1]) + 0.04 * math.sin(x * 0.23 + ph[2])
            lim_neige = neige + bruit + (0.12 if ravine else 0.0)
            lim_prairie = prairie + bruit * 1.5
            lim_foret = foret + bruit * 2
            if prof_rel < lim_neige:
                col = c["neige"] if eclaire and not ravine else c["neige_ombre"]
                if y == y0 and not eclaire:
                    col = c["neige"]
            elif prof_rel < lim_prairie:
                if ravine:
                    col = c["ravine"]
                elif crete_rav:
                    col = c["lumiere"] if not eclaire else c["neige_ombre"] if prof_rel < lim_neige + 0.05 else c["lumiere"]
                else:
                    col = c["lumiere"] if eclaire else c["ombre"]
                # strates de la roche et névés épars
                if (_hache(x // 3, (y + x // 7) // 4, 7) % 41) == 0:
                    col = c["neige_ombre"] if prof_rel < lim_neige + 0.12 else c["lumiere"]
            elif prof_rel < lim_foret:
                col = c["prairie"] if eclaire else c["prairie_ombre"]
                if ravine:
                    col = c["ombre"]
                elif (_hache(x // 2, y // 2, 3) % 23) == 0:
                    col = c["foret"]
            else:
                # forêt de conifères : petites pointes serrées, éclairées côté soleil
                cel = 5
                cx_ = x // cel
                dec = _hache(cx_, 11) % 5
                ty = (y + dec) // 6
                pointe = (y + dec) % 6
                dx = x - cx_ * cel - 2
                if abs(dx) * 2 > pointe + 1 and pointe < 4:
                    col = c["foret"]
                else:
                    col = c["foret_lumiere"] if dx > 0 and pointe < 5 else c["foret"]
                if prof_rel < lim_foret + 0.04 and abs(dx) * 2 > pointe and _hache(cx_, ty) % 3:
                    col = c["prairie"] if eclaire else c["prairie_ombre"]
            pix[x, y] = col
        # liseré lumineux de l'arête côté soleil
        if 0 <= y0 < bas and x > s["cx"]:
            pix[x, y0] = c["neige"] if (y0 - s["haut"]) / hauteur_pic < neige + 0.1 else c["lumiere"]
    return prof


# ---------------------------------------------------------------- montagne de la grotte
FORMES_GROTTE = ("arche", "fente", "basse", "ogive", "fissure", "arche_large")


def montagne_grotte(P, graine=400, W=960, H=400, pied=96):
    """Massif de la grotte en pixels fins (W x H), dans le style du fond de montagne PixelLab
    (/mnt/project-files/pixellab/apercu_fond.png) pour s'y fondre : grandes faces planes, éclairées
    en sarcelle (eau_2) à droite, à l'ombre en bleu-violet (ciel_2) à gauche, coulées de neige crème,
    collines boisées au pied, lisière de sapins sombres sur un sous-bois sombre, aucun contour.

    La graine change tout : place et hauteur des pics, forme de l'entrée (FORMES_GROTTE), sa taille,
    son inclinaison, les buissons devant. L'entrée est petite et discrète (pas de liseré clair),
    à peine plus haute qu'un humain (52 px fins).

    Rien ne touche les bords gauche et droit : le massif et la forêt redescendent avant, aucune
    coupure nette. Le bas de l'image (pied) est sous le sol ; l'ouverture, le sous-bois et les
    buissons y descendent jusqu'en bas pour que le sol, dessiné devant, les coupe à sa hauteur."""
    import random
    rng = random.Random(graine)
    t = Toile(P, W, H)
    pix = t.img.load()
    base = H - pied
    cx = W // 2
    marge = 150      # largeur où le massif redescend vers chaque bord

    def enveloppe(x):
        """0 aux bords, 1 à « marge » px des bords (courbe douce)."""
        u = min(1.0, min(x, W - 1 - x) / marge)
        return u * u * (3 - 2 * u)

    def plafond(x):
        """Plus haut point autorisé dans la colonne x (le massif redescend vers les bords)."""
        return base - 6 - (base - 6) * enveloppe(x)

    def sommet(ax, ay, gauche, droite, arete_dx, neige):
        for x in range(W):
            if x <= ax:
                top = ay + (ax - x) * gauche + 3 * math.sin(x * 0.09)
            else:
                top = ay + (x - ax) * droite + 2 * math.sin(x * 0.13)
            top = int(max(top, plafond(x)))
            for y in range(max(0, top), H):
                ar = ax + (y - ay) * arete_dx + 6 * math.sin((y - ay) * 0.035)
                pix[x, y] = P["ciel_2" if x < ar else "eau_2"]
            if x > ax and 0 <= top < H and top - ay < neige * 2.2:
                pix[x, top] = P["ciel_4"]
        for x in range(max(0, ax - 80), min(W, ax + 90)):
            for y in range(max(0, ay), min(H, ay + int(neige * 0.55))):
                lim = ay + neige * 0.45 + 8 * math.sin(x * 0.21) + 5 * math.sin(x * 0.07)
                if y < lim and t.opaque(x, y):
                    pix[x, y] = P["ciel_4"] if pix[x, y] == P["eau_2"] else P["neige_ombre"]
        for k in range(rng.randint(7, 11)):
            x0 = ax + rng.randint(-4, 26)
            y0 = ay + rng.randint(2, 18)
            pente = rng.uniform(0.15, 1.1)
            long = rng.randint(int(neige * 0.5), int(neige * 1.4))
            larg = rng.uniform(3.0, 8.0)
            for j in range(long):
                x = int(x0 + j * pente)
                y = y0 + j
                w = max(1, int(larg * (1 - j / long)))
                for dx in range(w):
                    if 0 <= x + dx < W and 0 <= y < H and t.opaque(x + dx, y):
                        pix[x + dx, y] = P["ciel_4"] if pix[x + dx, y] == P["eau_2"] else P["neige_ombre"]
        for k in range(rng.randint(3, 6)):
            x0 = ax - rng.randint(2, 30)
            y0 = ay + rng.randint(6, 30)
            for j in range(rng.randint(10, int(neige))):
                x = int(x0 - j * rng.uniform(0.2, 0.7))
                y = y0 + j
                if 0 <= x < W and 0 <= y < H and pix[x, y] == P["ciel_2"]:
                    pix[x, y] = P["ciel_3"]

    # pics : un secondaire d'un côté, le grand pic près du centre (au-dessus de l'entrée)
    cote = rng.choice((-1, 1))
    sommet(cx + cote * rng.randint(200, 270), rng.randint(55, 95), rng.uniform(1.1, 1.4), rng.uniform(1.0, 1.25),
           rng.uniform(-0.45, -0.25), rng.randint(45, 65))
    sommet(cx + rng.randint(-40, 50), rng.randint(4, 30), rng.uniform(0.9, 1.15), rng.uniform(0.85, 1.1),
           rng.uniform(-0.4, -0.2), rng.randint(90, 120))

    # collines boisées : bord dentelé de cimes, qui s'écarte de l'entrée et redescend aux bords
    def bande_foret(niveau, amp, couleur, couleur_cime, pas, haut_sapin):
        x = 0
        while x < W:
            h = int(niveau + amp * math.sin(x * 0.011 + niveau) + amp * 0.5 * math.sin(x * 0.037))
            h += int(max(0, 80 - abs(x - cx)) * 1.1)
            h = max(h, int(plafond(x)) + 8)
            hs = rng.randint(haut_sapin // 2, haut_sapin)
            for dx in range(-pas, pas + 1):
                xx = x + dx
                if not (0 <= xx < W):
                    continue
                top = h - hs + int(abs(dx) * hs / (pas + 0.5))
                for y in range(max(0, top), H):
                    pix[xx, y] = P[couleur_cime if (y < top + 2 and dx > 0) else couleur]
            x += rng.randint(pas, pas * 2)

    bande_foret(base - 92, 12, "lointain_2", "eau_2", 5, 14)
    bande_foret(base - 70, 14, "eau_1", "eau_2", 6, 18)

    # sous-bois sombre : la lisière des sapins pose sur lui, jusqu'au bas de l'image (le sol le coupe)
    for x in range(W):
        if abs(x - cx) < 34:
            continue
        top = base - 10 + int(2 * math.sin(x * 0.19) + 2 * math.sin(x * 0.07))
        top = max(top, int(plafond(x)) + 10)
        for y in range(top, H):
            pix[x, y] = P["nuit_1" if (x * 5 + y // 7) % 13 else "nuit_2"]

    # sapins de la lisière, en deux rangs, plus petits près de l'entrée ; aucun ne dépasse le plafond
    for rang in range(2):
        for _ in range(70 if rang else 60):
            x = rng.randint(0, W - 1)
            d = abs(x - cx)
            if d < 48:
                continue
            proche = min(1.0, (d - 48) / 120.0)
            h = int(rng.randint(40, 90) * (0.45 + 0.55 * proche)) - (14 if rang == 0 else 0)
            pied_y = base - 4 + rng.randint(0, 8) - (10 if rang == 0 else 0)
            h = min(h, int(pied_y - plafond(x)) - 2)
            if h < 12:
                continue
            for k in range(h):
                demi = int((h - k) * 0.28) + (2 if k % 9 < 3 else 0)
                for dx in range(-demi, demi + 1):
                    xx, yy = x + dx, pied_y - k
                    if 0 <= xx < W and 0 <= yy < H:
                        pix[xx, yy] = P[("eau_1" if rang == 0 else "nuit_2") if dx > demi // 2 else
                                         ("nuit_2" if rang == 0 else "nuit_1")]

    # ---- entrée de la grotte : forme et taille tirées de la graine, petite et discrète
    forme = FORMES_GROTTE[graine % len(FORMES_GROTTE)]
    demi = rng.randint(17, 24)
    haut = rng.randint(58, 72)
    if forme == "basse":
        demi, haut = demi + 8, rng.randint(54, 58)
    elif forme in ("fente", "fissure"):
        demi, haut = rng.randint(12, 15), haut + 6
    penche = rng.uniform(-0.25, 0.25) if forme in ("fente", "fissure", "arche") else 0.0
    bx = cx + rng.randint(-6, 6)
    rugo = rng.uniform(0.4, 1.2)

    def largeur(hh):
        """Demi-largeur de l'ouverture à la hauteur hh au-dessus du seuil (0 si fermée)."""
        if hh < 0:
            return demi                                   # sous le seuil : jusqu'en bas
        if hh > haut:
            return 0.0
        u = hh / haut
        if forme == "arche":
            return demi * (1.0 if u < 0.5 else math.sqrt(max(0.0, 1 - ((u - 0.5) / 0.5) ** 2)))
        if forme == "basse":
            return demi * math.sqrt(max(0.0, 1 - u ** 2))
        if forme == "ogive":
            return demi * (1.0 if u < 0.35 else max(0.0, 1 - (u - 0.35) / 0.65) ** 0.8)
        if forme == "fente":
            return demi * (1.0 - 0.6 * u) * (1.0 if u < 0.85 else (1 - u) / 0.15)
        if forme == "fissure":
            cran = 0.12 if math.sin(u * 17.0) > 0 else -0.12          # bords en crans, sans renflement
            return demi * (1.0 - 0.45 * u + cran) * (1.0 if u < 0.88 else (1 - u) / 0.12)
        return demi * 1.15 * (1.0 if u < 0.3 else math.sqrt(max(0.0, 1 - ((u - 0.3) / 0.7) ** 2)))   # arche_large

    def ouverture(bx, largeur, haut_max):
        for y in range(max(0, base - haut_max - 2), H):
            hh = base - y
            r = largeur(hh)
            if r <= 0.4:
                continue
            r += rugo * math.sin(y * 0.13 + graine) * (1.0 if hh >= 0 else 0.3)
            c = bx + penche * max(0, hh)
            for x in range(int(c - r), int(c + r) + 1):
                if 0 <= x < W:
                    bord = r - abs(x - c)
                    pix[x, y] = P["nuit_1" if bord >= 3 else "nuit_2"]

    # éperon de roche autour de l'entrée (faces du massif : ombre à gauche, soleil à droite) :
    # l'ouverture est creusée dans la paroi, pas découpée dans la forêt
    lr = demi + rng.randint(18, 28)
    hr = haut + rng.randint(16, 30)
    for x in range(bx - lr - 10, bx + lr + 11):
        u = (x - bx) / (lr + 10)
        if abs(u) > 1:
            continue
        top = base - hr * math.sqrt(max(0.0, 1 - abs(u) ** 2.2)) + 3 * math.sin(x * 0.21)
        for y in range(int(top), H):
            arete = bx + 6 + (y - (base - hr)) * 0.2
            pix[x, y] = P["ciel_2" if x < arete else "eau_2"]
        if 0 <= int(top) < H and x > bx:
            pix[x, int(top)] = P["ciel_4"]
        # quelques strates à l'ombre
        for k, y in enumerate(range(int(top) + 10, base, 16)):
            if (x // 6 + k * 2) % 4:
                pix[x, y + int(2 * math.sin(x * 0.08 + k))] = P["ciel_1" if x < bx else "lointain_3"]

    ouverture(bx, largeur, haut)
    # quelques stalactites et un peu de lierre (selon la graine)
    for k in range(rng.randint(0, 4)):
        x = bx + rng.randint(-demi + 4, demi - 4)
        y0 = base - haut + 4
        while y0 < base and pix[x, y0] != P["nuit_1"]:
            y0 += 1
        for j in range(rng.randint(2, 6)):
            if y0 + j < H:
                pix[x, y0 + j] = P["nuit_2"]
    for k in range(rng.randint(1, 4)):
        x = bx + rng.randint(-demi - 6, demi + 6)
        for j in range(rng.randint(8, 22)):
            y = base - haut - 3 + j
            x += rng.choice((0, 0, -1, 1)) if j % 4 == 0 else 0
            if 0 <= x < W and pix[x, y][3]:
                pix[x, y] = P["eau_1" if j % 3 else "aiguille_1"]

    # buissons devant l'entrée : touffes sombres qui cachent les bords de l'ouverture, prolongées
    # jusqu'en bas de l'image (le sol les coupe à sa hauteur, rien ne flotte)
    def buisson(x0, r, haut_b):
        top = base - haut_b
        for x in range(int(x0 - r), int(x0 + r) + 1):
            if not (0 <= x < W):
                continue
            u = (x - x0) / r
            dome = top + haut_b * (1 - math.sqrt(max(0.0, 1 - u * u))) * 0.9
            dome += 1.5 * math.sin(x * 1.3) + 1.0 * math.sin(x * 0.7)
            for y in range(int(dome), H):
                lum = (x - x0) + (dome - y) * 0.3
                if y < dome + 2 and u > -0.2:
                    c = "vegetation_3"
                elif lum > r * 0.25 and y < dome + 6:
                    c = "vegetation_2"
                elif lum < -r * 0.3:
                    c = "vegetation_0"
                else:
                    c = "vegetation_1"
                pix[x, y] = P[c]
        # petites feuilles plus claires sur le dessus
        for _ in range(int(r * 1.5)):
            x = int(x0 + rng.uniform(-r * 0.8, r * 0.8))
            y = int(top + rng.uniform(1, haut_b * 0.6))
            if 0 <= x < W and pix[x, y] in (P["vegetation_1"], P["vegetation_2"]):
                pix[x, y] = P["vegetation_3"]

    gauche = rng.randint(1, 2)
    droite = rng.randint(1, 2)
    for k in range(gauche):
        buisson(bx - demi - rng.randint(-4, 10) - k * 18, rng.randint(9, 15), rng.randint(14, 26))
    for k in range(droite):
        buisson(bx + demi + rng.randint(-4, 10) + k * 18, rng.randint(9, 15), rng.randint(14, 26))
    # parfois une touffe basse au milieu du seuil (sous la hauteur d'un genou)
    if rng.random() < 0.4:
        buisson(bx + rng.randint(-6, 6), rng.randint(6, 9), rng.randint(6, 9))

    # bords : rien au-dessus du plafond, le massif redescend avant chaque bord
    for x in range(W):
        lim = int(plafond(x))
        for y in range(0, min(lim, H)):
            pix[x, y] = VIDE
    t.img.info["fine"] = True
    return t.img
