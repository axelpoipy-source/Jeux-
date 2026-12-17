#!/usr/bin/env python3
"""Assets du monde sans fin : lacs, rivières profondes, océan, montagnes enneigées, cascades,
sources chaudes, volcans au loin, embarcations.

Réutilise les outils de dessin de generer_assets.py (palette de l'âge, nouvelle(), sauver()) :
on dessine en taille logique, sauver() se charge de la finesse d'affichage. Génération
déterministe (graines fixes).

Usage : python3 outils/assets_monde.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import (BAYER, P, VIDE, contour, disque, fond_prairie, houppier, nouvelle, profil,  # noqa: E402
                            px, rect, sauver, silhouette, arbres_lointains)


# ---------------------------------------------------------------- fonds du plan principal
def _eau_lointaine(img, rng, y0, y1):
    """Plan d'eau qui s'étend jusqu'à la rive d'en face : reflets du ciel en bandes tramées."""
    for y in range(y0, y1):
        for x in range(480):
            c = "eau_2" if y < y0 + 2 else "eau_1"
            if y >= y0 + 2 and (y - y0) % 5 == 1 and BAYER[y % 4][x % 4] < 7:
                c = "eau_2"
            px(img, x, y, c)
    for _ in range(40):
        x, y = rng.randint(0, 470), rng.randint(y0 + 3, y1 - 2)
        for k in range(rng.randint(2, 6)):
            px(img, x + k, y, "ciel_3")


def _roseaux(img, rng, x0, x1, base, n):
    for _ in range(n):
        x = rng.randint(x0, x1)
        h = rng.randint(5, 11)
        for k in range(h):
            px(img, x + (1 if k > h - 3 and x % 2 else 0), base - k, "vegetation_1" if k < h - 2 else "vegetation_2")
        if rng.random() < 0.4:
            rect(img, x, base - h - 2, x, base - h, "terre_1")


def fond_lac(nom, graine):
    """Lac : collines au loin, forêt sur la rive d'en face, puis l'eau jusqu'au premier plan."""
    rng = random.Random(graine)
    img = nouvelle(480, 270)
    h1 = profil(rng, 182, 9, [(1, 0.6), (3, 0.4)], bord=188)
    silhouette(img, h1, "ciel_2", lumiere="ciel_3")
    arbres_lointains(img, rng, h1, 10, "ciel_2", (3, 5))
    rive = profil(rng, 196, 3, [(2, 0.7), (6, 0.3)], bord=198)
    silhouette(img, rive, "ciel_1", "ciel_2")
    arbres_lointains(img, rng, rive, 34, "ciel_1", (3, 7))
    _eau_lointaine(img, rng, 202, 270)
    # rives proches : roseaux aux deux bouts (le lac occupe le milieu du segment)
    for x in range(480):
        if x < 24 or x > 456:
            for y in range(200, 270):
                px(img, x, y, "vegetation_1" if y > 201 else "vegetation_3")
    _roseaux(img, rng, 0, 40, 206, 18)
    _roseaux(img, rng, 440, 479, 206, 18)
    sauver(img, "backgrounds/%s.png" % nom)


def fond_fleuve(nom, graine):
    """Rivière profonde : prairie, saules et aulnes alignés le long du cours d'eau qui s'éloigne."""
    fond_prairie(nom, graine)
    from PIL import Image
    chemin = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "backgrounds", nom + ".png")
    img = Image.open(chemin).convert("RGBA")
    if img.width != 480:      # image déjà affinée par sauver() : on repart de la taille logique
        img = img.resize((480, 270), Image.NEAREST)
    rng = random.Random(graine + 1)
    # la rivière vient de l'horizon et s'élargit vers nous
    for y in range(196, 214):
        t = (y - 196) / 18
        demi = int(4 + t * 60)
        cx = 240 + int(math.sin(t * 2.4) * 18)
        for x in range(cx - demi, cx + demi):
            px(img, x, y, "eau_2" if (y + x // 7) % 6 == 0 else "eau_1")
    # rideau d'arbres de berge
    for k in range(9):
        x = rng.choice([rng.randint(150, 205), rng.randint(275, 330)])
        y = 198 + rng.randint(-1, 3)
        rect(img, x, y - 9, x + 1, y, "nuit_2")
        houppier(img, rng, x, y - 13, 6, "vegetation_0", "vegetation_1", "vegetation_2")
    _roseaux(img, rng, 170, 310, 214, 30)
    sauver(img, "backgrounds/%s.png" % nom)


def fond_mare(nom, graine):
    fond_prairie(nom, graine)


def fond_montagne(nom, graine, decal):
    """Montagne : un massif aux sommets enneigés au centre, éboulis et sapins sur les flancs.
    Les crêtes retombent à la hauteur commune aux deux bords (raccord avec les collines)."""
    rng = random.Random(graine)
    img = nouvelle(480, 270)

    def massif(base, bord, hauteur, centre, largeur, freqs):
        h = profil(rng, base, 6, freqs, bord=bord)
        res = []
        for x in range(480):
            bosse = math.exp(-((x - centre) / largeur) ** 2)
            # arête dentelée : pics et brèches irréguliers sur le haut du massif
            dents = (math.sin(x * 0.11 + graine) * 5 + math.sin(x * 0.37 + graine * 2) * 3 + math.sin(x * 0.83) * 1.5) * bosse
            res.append(int(h[x] - hauteur * bosse - dents))
        return res

    def roche(h, sombre, clair, ombre):
        """Texture de la roche : couloirs d'ombre qui descendent des arêtes, strates claires."""
        for x, hx in enumerate(h):
            pente = h[min(x + 3, 479)] - h[max(x - 3, 0)]
            for y in range(max(0, hx), 214):
                d = y - hx
                c = None
                if pente < -3 and d < 6 and BAYER[y % 4][x % 4] < 5:
                    c = ombre
                elif (y * 3 + x // 9 + (x * 7919) % 5) % 17 == 0:
                    c = clair
                if c:
                    px(img, x, y, c)

    loin = massif(184, 188, 92, 240 + decal, 150, [(1, 0.6), (4, 0.4)])
    silhouette(img, loin, "ciel_2", lumiere="ciel_3")
    sommet = min(loin)
    for x, hx in enumerate(loin):
        # neige des sommets, en coulées sur les pentes
        limite = sommet + 30 + int(5 * math.sin(x * 0.07) + 3 * math.sin(x * 0.23))
        if hx < limite:
            for y in range(hx, min(limite + 3, 270)):
                if y < limite or BAYER[y % 4][x % 4] < 6:
                    px(img, x, y, "ciel_4")
    roche(loin, "ciel_1", "ciel_3", "ciel_1")
    proche = massif(196, 200, 46, 240 - decal, 110, [(2, 0.6), (5, 0.4)])
    silhouette(img, proche, "pierre_1", lumiere="pierre_2")
    roche(proche, "nuit_2", "pierre_2", "nuit_2")
    for x, hx in enumerate(proche):
        if hx < 168:
            prof = 3 + int(2 * math.sin(x * 0.11) + 2) + (168 - hx) // 5
            for y in range(hx, min(hx + prof, 270)):
                if y < hx + 2 or BAYER[y % 4][x % 4] < 11:
                    px(img, x, y, "ciel_4" if BAYER[y % 4][x % 4] < 13 else "ciel_3")
    # sapins sombres sur les flancs bas
    for _ in range(26):
        x = rng.randint(4, 475)
        y = proche[x] + rng.randint(2, 14)
        if y < 184:
            continue
        hauteur = rng.randint(7, 12)
        for k in range(hauteur):
            demi = (hauteur - k) // 3
            rect(img, x - demi, y - k, x + demi, y - k, "vegetation_0")
    sauver(img, "backgrounds/%s.png" % nom)


def fond_ocean(nom, graine):
    """Pleine mer : rien que l'eau jusqu'à l'horizon, écume et houle."""
    rng = random.Random(graine)
    img = nouvelle(480, 270)
    for y in range(180, 270):
        for x in range(480):
            c = "eau_2" if y < 184 else "eau_1"
            if (x * 7 + y * 13) % 37 == 0 and y > 186:
                c = "eau_2"
            px(img, x, y, c)
    for x in range(480):
        px(img, x, 180, "ciel_4")
    for _ in range(80):
        x = rng.randint(0, 470)
        y = rng.randint(186, 230)
        for k in range(rng.randint(3, 9)):
            px(img, x + k, y, "ciel_4" if k % 3 else "eau_2")
    sauver(img, "backgrounds/%s.png" % nom)


# ---------------------------------------------------------------- lointains
def loin_volcan():
    """Volcan au loin : cône régulier, panache de fumée et lueur rougeoyante au cratère."""
    rng = random.Random(720)
    img = nouvelle(480, 270)
    bas = profil(rng, 168, 6, [(1, 0.7), (3, 0.3)], bord=166)
    cx, haut = 300, 100
    h = []
    for x in range(480):
        d = abs(x - cx)
        cone = haut + d * 0.62 if d > 7 else haut + 2   # cratère tronqué
        h.append(int(cone) if cone < bas[x] + 6 else 400)
    silhouette(img, h, "ciel_1", lumiere="ciel_2", bas=215)
    silhouette(img, bas, "ciel_2", lumiere="ciel_3", bas=215)   # collines devant le volcan
    # coulées sombres sur les flancs, en sillons qui s'évasent
    for k in (-2, -1, 1, 2):
        for y in range(haut + 8, 150):
            x = cx + int((y - haut) * 0.18 * k + math.sin(y * 0.3 + k) * 1.2)
            if (y // 2 + k) % 3:
                px(img, x, y, "nuit_2")
    for x in range(cx - 20, cx + 21):
        for y in range(h[x], h[x] + 6):
            if BAYER[y % 4][x % 4] < 8 - abs(x - cx) // 3:
                px(img, x, y, "ciel_4")
    # lueur rouge sombre au cratère (les couleurs du feu restent réservées au feu)
    for x in range(cx - 4, cx + 5):
        px(img, x, haut + 2, "fruit_1")
    px(img, cx - 1, haut + 4, "fruit_1")
    px(img, cx + 2, haut + 6, "fruit_1")
    # panache de fumée qui part avec le vent
    for k in range(26):
        r = 3 + k // 3
        x = cx + k * 3 + rng.randint(-2, 2) + int(math.sin(k * 0.8) * 3)
        disque(img, x, haut - 4 - k * 2.2, r, r * 0.7, "pierre_1" if k < 5 else ("pierre_2" if k < 14 else "ciel_3"))
        if k > 4:
            disque(img, x - 1, haut - 6 - k * 2.2, r * 0.5, r * 0.35, "ciel_3")
    sauver(img, "backgrounds/loin_volcan_a.png")


def loin_sommets():
    """Grande chaîne enneigée à l'horizon."""
    rng = random.Random(730)
    img = nouvelle(480, 270)
    h = profil(rng, 132, 30, [(2, 0.5), (5, 0.3), (11, 0.2)], bord=150)
    h = [int(v - abs(math.sin(x * 0.09)) * 8) for x, v in enumerate(h)]
    silhouette(img, h, "ciel_2", lumiere="ciel_3", bas=215)
    for x, hx in enumerate(h):
        for y in range(hx, min(hx + 8 + (150 - hx) // 3, 215)):
            if y < hx + 3 or BAYER[y % 4][x % 4] < 10:
                px(img, x, y, "ciel_4")
    sauver(img, "backgrounds/loin_sommets_a.png")


def loin_ocean():
    """Au large : l'horizon est vide, à part une île lointaine."""
    rng = random.Random(740)
    img = nouvelle(480, 270)
    x0 = 120
    for x in range(x0, x0 + 70):
        t = (x - x0) / 70
        hy = int(178 - math.sin(t * math.pi) * 9 - rng.random())
        for y in range(hy, 181):
            px(img, x, y, "ciel_2")
    sauver(img, "backgrounds/loin_ocean_a.png")


# ---------------------------------------------------------------- objets
def cascade():
    """Cascade tombant d'un escarpement, 3 images : l'eau défile vers le bas."""
    W, H = 32, 64
    img = nouvelle(W * 3, H)
    for f in range(3):
        ox = f * W
        # parois rocheuses
        for y in range(0, 56):
            g = 6 + int(2 * math.sin(y * 0.3))
            rect(img, 0, y, g, y, "pierre_1", ox)
            rect(img, W - 1 - g, y, W - 1, y, "pierre_1", ox)
            px(img, g, y, "pierre_2", ox)
        # chute d'eau
        for y in range(0, 54):
            for x in range(10, 22):
                c = "eau_1"
                if (y + f * 3 + x * 5) % 9 < 2:
                    c = "ciel_4"
                elif (y + f * 3 + x * 3) % 7 < 2:
                    c = "eau_2"
                px(img, x, y, c, ox)
        # bassin et écume
        rect(img, 4, 56, 27, 63, "eau_1", ox)
        rect(img, 4, 56, 27, 56, "eau_2", ox)
        for k in range(10):
            x = 8 + (k * 7 + f * 5) % 16
            y = 52 + (k * 3 + f) % 5
            px(img, x, y, "ciel_4", ox)
        rect(img, 1, 60, 3, 63, "pierre_1", ox)
        rect(img, 28, 60, 30, 63, "pierre_1", ox)
    sauver(img, "sprites/cascade.png")


def source_chaude():
    """Source chaude : vasque fumante cerclée de roche, la vapeur monte en 3 images."""
    W, H = 48, 32
    img = nouvelle(W * 3, H)
    for f in range(3):
        ox = f * W
        disque(img, 24, 27, 20, 5, "pierre_1", ox)
        disque(img, 24, 26, 16, 3, "eau_2", ox)
        disque(img, 24, 27, 12, 2, "eau_1", ox)
        for x in (7, 14, 33, 40):
            px(img, x, 24, "sable_3", ox)
        for k in range(7):
            cx = 12 + k * 4 + ((k + f) % 2)
            cy = 20 - ((k * 5 + f * 6) % 18)
            r = 1 + ((k + f) % 3)
            disque(img, cx, cy, r, r * 0.8, "ciel_4" if k % 2 else "ciel_3", ox)
    sauver(img, "sprites/source_chaude.png")


def embarcations():
    # radeau : troncs liés vus de profil
    img = nouvelle(32, 8)
    for k, y in enumerate((3, 5)):
        rect(img, 2, y, 29, y + 1, "terre_2" if k == 0 else "terre_1")
    for x in (3, 28):
        px(img, x, 3, "terre_3")
    for x in (7, 16, 25):
        rect(img, x, 2, x, 6, "terre_4")
    contour(img, 0, 0, 32, 8)
    sauver(img, "sprites/radeau.png")
    # pirogue : coque creusée, proue relevée
    img = nouvelle(36, 12)
    for x in range(2, 34):
        t = (x - 2) / 31
        fond = 9 - int(abs(math.sin(t * math.pi)) * 2)
        haut = 6 if 4 < x < 32 else 5
        rect(img, x, haut, x, fond, "terre_1")
        px(img, x, haut, "terre_3")
    rect(img, 5, 7, 30, 7, "nuit_2")
    contour(img, 0, 0, 36, 12)
    sauver(img, "sprites/pirogue.png")
    # picto de la branche « Eau et voyages »
    img = nouvelle(12, 12)
    rect(img, 2, 6, 9, 7, "ciel_4")
    rect(img, 3, 8, 8, 8, "ciel_4")
    rect(img, 5, 1, 5, 5, "ciel_4")
    rect(img, 6, 2, 8, 4, "ciel_4")
    for x in range(0, 12):
        px(img, x, 10 + (x // 2) % 2, "eau_2")
    sauver(img, "ui/branche_voyage.png")


def tout():
    fond_lac("lac_a", 801)
    fond_fleuve("fleuve_a", 811)
    fond_mare("prairie_mare", 821)
    fond_montagne("montagne_a", 831, 30)
    fond_montagne("montagne_b", 841, -40)
    fond_ocean("ocean_a", 851)
    loin_volcan()
    loin_sommets()
    loin_ocean()
    cascade()
    source_chaude()
    embarcations()
    print("Assets du monde générés.")


if __name__ == "__main__":
    tout()
