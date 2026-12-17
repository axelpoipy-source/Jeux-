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
import art_fin  # noqa: E402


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
    # l'eau fuit vers l'horizon et les deux rives convergent vers un point de fuite au centre
    sauver(art_fin.eau_en_perspective(img, P, 202, graine, berges=[(20, 100), (460, 380)]), "backgrounds/%s.png" % nom)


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
    """Montagne : deux plans de sommets dessinés en pixels fins (art_fin.plan_montagnes) avec
    faces éclairées et à l'ombre, ravines, neige, alpages et forêts sur les pentes ; le plan du
    fond se fond dans l'air. Les crêtes retombent aux bords (raccord avec les collines)."""
    from generer_assets import graine_de
    from affinage import affiner
    rng = random.Random(graine)
    t = art_fin.Toile(P, 960, 540)
    centre = (240 + decal) * 2
    art_fin.plan_montagnes(t, rng, 376, 376, 190, 0, "loin", neige=0.32, prairie=0.62, foret=0.74,
                           bas=430, fondu_bord=230, pics=[centre - 150, centre + 10, centre + 170])
    proche_f = art_fin.plan_montagnes(t, rng, 404, 400, 100, 0, "milieu", neige=0.14, prairie=0.42,
                                      foret=0.6, bas=430, fondu_bord=200,
                                      pics=[centre - 2 * decal - 120, centre - 2 * decal + 60, centre - 2 * decal + 200])
    proche = [proche_f[2 * x] // 2 for x in range(480)]
    # sapins sombres sur les flancs bas, par-dessus (en taille logique, affinés ensuite)
    img = nouvelle(480, 270)
    for _ in range(26):
        x = rng.randint(4, 475)
        y = proche[x] + rng.randint(2, 14)
        if y < 184 or y > 212:
            continue
        hauteur = rng.randint(7, 12)
        for k in range(hauteur):
            demi = (hauteur - k) // 3
            rect(img, x - demi, y - k, x + demi, y - k, "vegetation_0")
    chemin = "backgrounds/%s.png" % nom
    t.img.alpha_composite(affiner(img, P, graine_de(chemin)).convert("RGBA"))
    t.img.info["fine"] = True
    sauver(t.img, chemin)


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
    sauver(art_fin.eau_en_perspective(img, P, 180, graine), "backgrounds/%s.png" % nom)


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
    """Cascade en pixels fins, dans le style des montagnes (faces planes : ombre bleu-violet à
    gauche, sarcelle au soleil à droite, aucun contour) : un éperon rocheux arrondi coiffé de
    sapins, un ruban d'eau qui s'élargit en tombant, écume et vasque au pied. 4 images, l'eau
    défile vers le bas. 48 x 88 unités ; les 16 du bas sont sous le sol (ancrage_sol)."""
    from PIL import Image
    W, H, N = 96, 176, 4
    pied = 32
    base = H - pied
    img = Image.new("RGBA", (W * N, H), (0, 0, 0, 0))
    pix = img.load()
    cx = W // 2
    rng0 = random.Random(77)
    bosses = [rng0.uniform(-3, 3) for _ in range(12)]

    def bord(y):
        """Demi-largeur de l'éperon à la hauteur y : arrondi en haut, large au pied."""
        u = y / base
        r = 14 + 30 * min(1.0, u * 1.6) ** 0.7
        return r + bosses[int(y / 15) % 12] * (1 - u * 0.5)

    sapins = [(x, rng0.randint(10, 20)) for x in (8, 17, 27, 70, 79, 88)]
    for f in range(N):
        ox = f * W
        haut = 30
        # éperon : une petite corniche au centre d'où sort l'eau, flancs qui redescendent en
        # pente irrégulière jusqu'aux bords (aucune coupure verticale)
        tops = []
        for x in range(W):
            d = abs(x - cx) / (W / 2)
            top = haut + (base - haut) * (max(0.0, d - 0.18) / 0.82) ** 1.3 + bosses[x // 9 % 12] * (1 - d)
            tops.append(int(top))
            for y in range(int(top), H):
                arete = cx + 4 + (y - haut) * 0.25 + 3 * math.sin(y * 0.06)
                pix[ox + x, y] = P["lointain_3" if x < arete else "lointain_4"]
            if 0 <= int(top) < H:
                pix[ox + x, int(top)] = P["eau_1"]          # liseré de mousse sur la crête
        # sapins sombres sur la corniche et le long des flancs
        for (sx, h) in sapins:
            pied_y = max(tops[max(0, sx - 2):sx + 3]) + 3
            for k in range(h):
                demi = int((h - k) * 0.3) + (1 if k % 7 < 2 else 0)
                for dx in range(-demi, demi + 1):
                    x, y = sx + dx, pied_y - k
                    if 0 <= x < W and 0 <= y < H:
                        pix[ox + x, y] = P["nuit_2" if dx > demi // 2 else "nuit_1"]
        # ruban d'eau : naît dans une encoche du sommet et s'élargit
        for y in range(haut + 2, base + 6):
            u = (y - haut) / (base - haut)
            r = 5 + 9 * u
            c0 = cx + 2 * math.sin(y * 0.07)
            for x in range(int(c0 - r), int(c0 + r) + 1):
                d = abs(x - c0) / r
                filet = (y * 1 - f * 6 + (x * 13) % 17) % 12
                if d > 0.8:
                    c = "eau_1"
                elif filet < 2:
                    c = "ciel_4"
                elif filet < 5:
                    c = "eau_2"
                else:
                    c = "eau_2" if d < 0.3 else "eau_1"
                pix[ox + x, y] = P[c]
        # vasque jusqu'en bas (le sol, devant, la coupe à sa hauteur)
        for y in range(base, H):
            r = 26 + (y - base) * 0.3
            for x in range(int(cx - r), int(cx + r) + 1):
                if 0 <= x < W:
                    pix[ox + x, y] = P["eau_1" if y > base + 2 else "eau_2"]
        # écume au pied : bouffées claires qui changent à chaque image
        rng = random.Random(500 + f)
        for _ in range(14):
            x = cx + rng.uniform(-18, 18)
            y = base + rng.uniform(-8, 4)
            rr = rng.uniform(2, 5)
            for yy in range(int(y - rr), int(y + rr) + 1):
                for xx in range(int(x - rr), int(x + rr) + 1):
                    if (xx - x) ** 2 + (yy - y) ** 2 <= rr * rr and 0 <= xx < W and 0 <= yy < H:
                        pix[ox + xx, yy] = P["ciel_4"]
    img.info["fine"] = True
    sauver(img, "sprites/cascade.png")


def source_chaude():
    """Source chaude bien visible, en pixels fins : vasque turquoise sur des terrasses de travertin
    crème (le calcaire déposé par l'eau chaude), cerclée de pierres, et une grosse colonne de
    vapeur qui monte et se défait en 4 images. 64 x 48 unités (128 x 96 pixels fins par image)."""
    from PIL import Image
    W, H, N = 128, 96, 4
    img = Image.new("RGBA", (W * N, H), (0, 0, 0, 0))
    pix = img.load()
    rng0 = random.Random(244)

    def ell(ox, cx, cy, rx, ry, c, haut_seul=False):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if haut_seul and y > cy:
                    continue
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0 and 0 <= x < W and 0 <= y < H:
                    pix[ox + x, y] = P[c]

    # pierres et galets autour (fixes d'une image à l'autre)
    pierres = [(rng0.choice((-1, 1)) * rng0.uniform(34, 58), rng0.uniform(3, 6), rng0.uniform(2, 4))
               for _ in range(10)]
    for f in range(N):
        ox = f * W
        rng = random.Random(900 + f)
        # terrasses de travertin : trois gradins crème, du plus large (bas) au plus étroit
        for k, (cy, rx, ry) in enumerate(((88, 60, 8), (83, 50, 7), (78, 42, 6))):
            ell(ox, 64, cy, rx, ry, "sable_2")
            ell(ox, 64, cy - 1, rx - 1, ry - 1, "sable_3")
            # liseré clair du rebord et petites coulées d'eau qui débordent
            for x in range(64 - rx + 3, 64 + rx - 2):
                yb = int(cy + ry * math.sqrt(max(0.0, 1 - ((x - 64) / rx) ** 2)))
                if 0 <= yb < H:
                    pix[ox + x, yb - 1] = P["ciel_4"]
                    if (x * 7 + k * 3) % 23 == 0:
                        for j in range(1, 4):
                            if yb + j < H:
                                pix[ox + x, yb - 1 + j] = P["eau_2"]
        # la vasque : eau turquoise, fond plus sombre, reflets qui bougent
        ell(ox, 64, 74, 36, 7, "pierre_2")
        ell(ox, 64, 74, 33, 6, "eau_2")
        ell(ox, 64, 75, 24, 4, "eau_1")
        for k in range(6):
            x = 40 + (k * 9 + f * 3) % 48
            y = 72 + (k + f) % 4
            for dx in range(3):
                pix[ox + x + dx, y] = P["ciel_4"]
        # bulles à la surface
        for k in range(4):
            x = 52 + (k * 7 + f * 5) % 24
            pix[ox + x, 74 + (k + f) % 2] = P["ciel_3"]
        # pierres du pourtour
        for (dx, rx, ry) in pierres:
            cx = 64 + dx
            cy = 84 + abs(dx) * 0.12
            ell(ox, cx, cy, rx, ry, "pierre_1")
            ell(ox, cx - 0.5, cy - 0.8, rx - 1, ry - 1, "pierre_2", haut_seul=True)
        # vapeur : une colonne de bouffées qui montent (décalage d'image) et s'amincissent en haut.
        # Toutes les ombres d'abord, puis toutes les lumières : les bouffées se fondent en un seul
        # panache au lieu d'une pile de disques.
        bouffees = []
        for k in range(10):
            phase = (k / 10.0 + f / N) % 1.0
            cy = 68 - phase * 64
            cx = 64 + 7 * math.sin(k * 1.3 + phase * 4.0) + phase * 10
            r = (6 + phase * 8) * (1.0 if phase < 0.7 else max(0.25, (1.0 - phase) / 0.3))
            bouffees.append((cx, cy, r))
        for (cx, cy, r) in bouffees:
            ell(ox, cx - 1.5, cy + 1.5, r, r * 0.8, "ciel_3")
        for (cx, cy, r) in bouffees:
            ell(ox, cx, cy, r, r * 0.8, "ciel_4")
    img.info["fine"] = True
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
