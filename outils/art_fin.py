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


ICONES_INTERFACE = {
    "besoin_eau": _goutte, "besoin_nourriture": _cuissot, "besoin_sante": _coeur,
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
