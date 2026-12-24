#!/usr/bin/env python3
"""Chars des caravanes (demande d'Axel du 24/12, data/caravanes.json) : char à bœufs aux roues pleines (bronze),
chariot à rayons chargé d'amphores (Antiquité), chariot bâché (Moyen Âge), char de guerre à deux roues et bélier
couvert de peaux. Chacun a trois planches (profil vers l'est, face, dos) de quatre images : ses roues tournent.
La bête attelée est un dessin à part (vache, cheval), posée devant par scripts/convois.gd.

PixelLab étant épuisé, tout est dessiné par code, à refaire avec PixelLab quand le crédit revient.
Usage : python3 outils/assets_caravanes.py   puis godot --headless --path . --import
"""
import json
import math
import os

from PIL import Image

from assets_age_bronze import AQ, ASSETS
from assets_mises_a_jour import P, Toile, icone

L, H, N = 112, 88, 4         # un cadre de 56 x 44 unités, en pixels fins ; quatre images
SOL = 85
ECRITS = []


def roue(t, x, r, a, sorte, y=None):
    """Roue vue de côté, tournée de a (radians). sorte : « pleine » ou nombre de rayons."""
    y = SOL - r if y is None else y
    t.ellipse(x, y, r, r, "nuit_1")
    if sorte == "pleine":
        t.ellipse(x, y, r - 1, r - 1, "terre_2")
        t.ellipse(x - 0.6, y - 0.8, r - 2.4, r - 2.4, "terre_3")
        dx, dy = math.cos(a), math.sin(a)
        for k in (-0.36, 0.36):                                    # trois planches et leurs deux barres
            c = math.sqrt(1 - k * k) * (r - 2)
            t.ligne((x - dy * k * r - dx * c, y + dx * k * r - dy * c), (x - dy * k * r + dx * c, y + dx * k * r + dy * c), "terre_1")
        for k in (-0.5, 0.5):
            c = r * 0.62
            t.membre((x + dx * k * r - dy * -c, y + dy * k * r + dx * -c), (x + dx * k * r - dy * c, y + dy * k * r + dx * c), 0.9, 0.9, "terre_4")
    else:
        t.ellipse(x, y, r - 1, r - 1, "terre_3")
        t.ellipse(x, y, r - 1, r - 1, "terre_3")
        for k in range(24):                                        # jante éclairée d'en haut
            b = k * math.tau / 24
            t.px(x + math.cos(b) * (r - 2), y + math.sin(b) * (r - 2), "terre_4" if math.sin(b) < 0.2 else "terre_2")
        t.d.ellipse([round(x - r + 3), round(y - r + 3), round(x + r - 3), round(y + r - 3)], fill=(0, 0, 0, 0))
        for k in range(sorte):
            b = a + k * math.tau / sorte
            t.membre((x, y), (x + math.cos(b) * (r - 2.4), y + math.sin(b) * (r - 2.4)), 0.9, 0.9, "terre_4" if math.sin(b) < 0 else "terre_3")
    t.ellipse(x, y, 2.6, 2.6, "nuit_1")
    t.ellipse(x, y, 1.8, 1.8, "bronze_4")
    t.px(x - 1, y - 1, "bronze_5")


def tranche(t, x, r, a, large=3):
    """Roue vue par la tranche (de face ou de dos) : les clous de la jante défilent."""
    y0 = SOL - 2 * r
    t.rect(x - large, y0, x + large, SOL, "nuit_1")
    t.rect(x - large + 1, y0 + 1, x + large - 1, SOL - 1, "terre_2")
    t.rect(x - large + 1, y0 + 1, x - large + 1, SOL - 2, "terre_3")
    pas = 7
    for k in range(-1, 2 * r // pas + 2):
        y = y0 + 1 + k * pas + a * pas
        if y0 < y < SOL - 1:
            t.rect(x - large + 1, y, x + large - 1, y, "bronze_3")


def planches(t, x0, y0, x1, y1, montants=()):
    t.rect(x0, y0, x1, y1, "terre_3")
    t.rect(x0, y0, x1, y0 + 1, "terre_4")
    for y in range(int(y0) + 5, int(y1), 5):
        t.ligne((x0, y), (x1, y), "terre_1")
        t.ligne((x0, y + 1), (x1, y + 1), "terre_4")
    t.rect(x0, y1 - 1, x1, y1, "terre_1")
    for x in montants:
        t.rect(x, y0 - 3, x + 2, y1, "terre_2")
        t.rect(x, y0 - 3, x, y1, "terre_4")


def sac(t, x, y, r=7, c=("sable_1", "sable_2", "sable_3")):
    t.ellipse(x, y, r, r * 0.8, c[0])
    t.ellipse(x - 1, y - 1, r - 1.6, r * 0.8 - 1.4, c[1])
    t.ellipse(x - 2, y - 2, r * 0.42, r * 0.3, c[2])
    t.rect(x - 1, y - r * 0.8 - 2, x + 1, y - r * 0.8, c[1])


def amphore(t, x, y):
    t.ellipse(x, y, 4, 6, "ocre_rouge_2")
    t.ellipse(x - 1, y - 1, 2.6, 4.6, "roux_4")
    t.rect(x - 1, y - 10, x + 1, y - 5, "ocre_rouge_3")
    t.rect(x - 2, y - 11, x + 2, y - 10, "roux_4")
    t.px(x - 3, y - 7, "ocre_rouge_2")
    t.px(x + 3, y - 7, "ocre_rouge_2")


def timon(t, x, y, y1):
    """Le bras qui va du char à la bête, hors du cadre."""
    t.membre((x, y), (L - 1, y1), 1.4, 1.2, "terre_3")
    t.ligne((x, y - 1), (L - 1, y1 - 1), "terre_4")


# ------------------------------------------------------------------ les chars, de profil
def boeufs(t, i):
    timon(t, 84, 62, 50)
    for x, y, r in ((38, 38, 8), (52, 35, 9), (67, 38, 8), (45, 31, 7), (60, 29, 7)):
        sac(t, x, y, r)
    planches(t, 28, 42, 84, 60, (28, 54, 82))
    roue(t, 56, 17, i * math.pi / N, "pleine")


def rayons(t, i):
    timon(t, 90, 60, 48)
    for x in (30, 39, 48):
        amphore(t, x, 38)
    for x in (62, 74):
        sac(t, x, 37, 8, ("garance_1", "garance_2", "sable_3") if x == 62 else ("sable_1", "sable_2", "sable_3"))
    planches(t, 22, 42, 90, 56, (22, 44, 66, 88))
    for x, r in ((36, 14), (76, 14)):
        roue(t, x, r, i * math.tau / 8 / N, 8)


def bache(t, i):
    timon(t, 94, 60, 47)
    t.poly([(16, 46), (18, 22), (24, 14), (40, 11), (72, 11), (88, 14), (96, 22), (94, 46)], "lin_3")
    t.poly([(18, 24), (24, 15), (40, 12), (72, 12), (88, 15), (92, 20), (24, 25)], "lin_4")
    t.poly([(16, 46), (17, 36), (95, 36), (94, 46)], "lin_2")
    for x in (30, 47, 64, 81):                                     # les arceaux sous la toile
        t.ligne((x, 13), (x - 1, 45), "lin_2")
        t.ligne((x + 1, 13), (x, 45), "lin_4")
    t.poly([(88, 16), (96, 22), (94, 46), (88, 46)], "nuit_2")
    planches(t, 18, 46, 94, 58, (18, 43, 68, 92))
    roue(t, 34, 15, i * math.tau / 10 / N, 10)
    roue(t, 80, 13, i * math.tau / 10 / N, 10)


def guerre(t, i):
    timon(t, 70, 66, 46)
    for x, d in ((40, -5), (44, -2), (37, -8)):                    # carquois et javelots
        t.membre((x, 60), (x + d, 22), 0.8, 0.8, "terre_3")
        t.poly([(x + d - 2, 24), (x + d, 16), (x + d + 2, 24)], "bronze_5")
    t.poly([(34, 66), (32, 50), (44, 46), (60, 38), (76, 34), (80, 38), (78, 66)], "garance_2")
    t.poly([(34, 66), (33, 58), (78, 54), (78, 66)], "garance_1")
    t.membre((32, 50), (46, 46), 1.4, 1.4, "bronze_4")
    t.membre((46, 46), (77, 34), 1.4, 1.4, "bronze_4")
    t.membre((78, 34), (79, 66), 1.4, 1.4, "bronze_3")
    t.ellipse(64, 50, 5, 5, "bronze_4")
    t.ellipse(64, 50, 2, 2, "bronze_5")
    roue(t, 54, 16, i * math.tau / 6 / N, 6)


def belier(t, i):
    timon(t, 92, 72, 54)
    t.membre((18, 56), (104, 56), 3.4, 3.4, "terre_2")             # la poutre, sa tête de bronze
    t.membre((18, 55), (100, 55), 1.4, 1.4, "terre_4")
    t.poly([(94, 50), (106, 51), (110, 56), (106, 61), (94, 62)], "bronze_3")
    t.poly([(94, 50), (106, 51), (108, 54), (94, 56)], "bronze_5")
    for x in (24, 56, 86):
        t.membre((x, 74), (x, 34), 1.8, 1.8, "terre_3")
    t.poly([(14, 40), (26, 18), (84, 18), (96, 40)], "roux_2")     # un toit de peaux mouillées
    for k, c in enumerate(("roux_3", "roux_4", "roux_3", "terre_4", "roux_3")):
        x = 18 + k * 15
        t.poly([(x - 2, 39), (x + 7, 19), (x + 18, 19), (x + 13, 39)], c)
        t.ligne((x + 13, 39), (x + 18, 19), "roux_1")
    t.membre((26, 18), (84, 18), 1.6, 1.6, "terre_4")
    t.membre((20, 73), (92, 73), 2, 2, "terre_2")
    for x in (30, 56, 82):
        roue(t, x, 11, i * math.pi / N, "pleine")


# ------------------------------------------------------------------ de face et de dos
def bout(corps, demi, r):
    """Le char vu par un bout : une caisse entre deux roues vues par la tranche."""
    def dessin(t, i, dos):
        a = i / N if not dos else 1 - i / N                        # la jante vient vers nous, ou s'en va
        corps(t, dos)
        for cote in (-1, 1):
            tranche(t, 56 + cote * demi, r, a)
        if not dos:                                                # le timon descend vers la bête
            t.membre((56, 66), (56, H - 1), 1.6, 1.8, "terre_3")
    return dessin


def c_boeufs(t, dos):
    for x, y, r in ((48, 36, 8), (64, 36, 8), (56, 30, 9)):
        sac(t, x, y, r)
    planches(t, 36, 40, 76, 62, (36, 74))
    t.rect(34, 66, 78, 68, "terre_1")


def c_rayons(t, dos):
    for x in (44, 53) if dos else (59, 68):
        amphore(t, x, 36)
    sac(t, 66 if dos else 46, 36, 8, ("garance_1", "garance_2", "sable_3"))
    planches(t, 36, 40, 76, 58, (36, 74))
    t.rect(34, 68, 78, 70, "terre_1")


def c_bache(t, dos):
    t.poly([(34, 48), (34, 24), (40, 14), (50, 9), (62, 9), (72, 14), (78, 24), (78, 48)], "lin_3")
    t.poly([(36, 24), (41, 15), (50, 10), (62, 10), (70, 14), (44, 22)], "lin_4")
    t.poly([(41, 48), (41, 26), (46, 18), (56, 15), (66, 18), (71, 26), (71, 48)], "nuit_2")
    sac(t, 49, 43, 7)
    sac(t, 63, 42, 7)
    planches(t, 36, 46, 76, 60, (36, 74))
    t.rect(34, 68, 78, 70, "terre_1")


def c_guerre(t, dos):
    if dos:                                                        # ouvert derrière : on y monte
        t.poly([(40, 66), (38, 38), (74, 38), (72, 66)], "garance_1")
        t.rect(43, 44, 69, 66, "nuit_2")
        t.rect(43, 62, 69, 66, "terre_3")
    else:
        t.poly([(40, 68), (38, 40), (44, 34), (68, 34), (74, 40), (72, 68)], "garance_2")
        t.poly([(40, 68), (39, 56), (73, 56), (72, 68)], "garance_1")
        t.ellipse(56, 49, 8, 8, "bronze_3")
        t.ellipse(56, 49, 6, 6, "bronze_4")
        t.ellipse(55, 48, 2.4, 2.4, "bronze_5")
    t.membre((38, 39), (44, 34), 1.4, 1.4, "bronze_4")
    t.membre((44, 34), (68, 34), 1.4, 1.4, "bronze_4")
    t.membre((68, 34), (74, 39), 1.4, 1.4, "bronze_4")
    for x in (42, 46, 70):
        t.membre((x, 40), (x, 20), 0.8, 0.8, "terre_3")
        t.poly([(x - 2, 22), (x, 13), (x + 2, 22)], "bronze_5")


def c_belier(t, dos):
    for x in (38, 74):
        t.membre((x, 74), (x, 36), 1.8, 1.8, "terre_3")
    t.rect(40, 40, 72, 70, "nuit_2")
    t.poly([(30, 42), (56, 14), (82, 42), (76, 44), (56, 24), (36, 44)], "roux_3")
    t.poly([(30, 42), (56, 14), (56, 20), (34, 44)], "roux_4")
    t.membre((30, 42), (56, 14), 1, 1, "terre_4")
    t.membre((82, 42), (56, 14), 1, 1, "terre_4")
    t.ellipse(56, 55, 7, 7, "bronze_3" if not dos else "terre_2")
    t.ellipse(55, 54, 5, 5, "bronze_4" if not dos else "terre_3")
    t.ellipse(54, 53, 2, 2, "bronze_5" if not dos else "terre_4")
    t.rect(34, 71, 78, 74, "terre_2")


CHARS = {"char_boeufs": (boeufs, c_boeufs, 23, 16), "chariot_rayons": (rayons, c_rayons, 24, 14), "chariot_bache": (bache, c_bache, 24, 14),
         "char_guerre": (guerre, c_guerre, 23, 16), "belier": (belier, c_belier, 23, 11)}


def ic_caravane(t):
    """Un char chargé sur une route."""
    t.poly([(0, 27), (31, 23), (31, 28), (0, 31)], "sable_2")
    for x, y, c in ((9, 10, "sable_2"), (16, 8, "garance_2"), (22, 11, "sable_3")):
        t.ellipse(x, y, 4.4, 4, c)
    t.rect(4, 13, 27, 19, "terre_4")
    t.rect(4, 16, 27, 16, "terre_2")
    t.membre((26, 18), (31, 15), 0.9, 0.9, "terre_3")
    for x in (10, 21):
        t.ellipse(x, 22, 5, 5, "terre_2")
        t.ellipse(x, 22, 3.4, 3.4, "terre_4")
        t.ellipse(x, 22, 1.2, 1.2, "nuit_1")


def ic_pont(t):
    """Le pont qui manque : deux rives, l'eau, un tablier en pointillé."""
    t.rect(0, 18, 31, 29, "eau_2")
    t.ligne((9, 23), (13, 23), "ciel_4")
    t.ligne((18, 26), (22, 26), "ciel_4")
    t.poly([(0, 14), (7, 14), (9, 29), (0, 29)], "vegetation_3")
    t.poly([(24, 14), (31, 14), (31, 29), (22, 29)], "vegetation_3")
    for x in (5, 12, 19):
        t.rect(x, 11, x + 4, 14, "terre_4")
        t.rect(x, 14, x + 4, 14, "terre_2")
    t.rect(25, 11, 28, 14, "terre_4")


def ic_troc(t):
    """Deux flèches croisées : ceci contre cela."""
    for y, d, c, o in ((11, 1, "vegetation_4", "vegetation_3"), (21, -1, "sable_3", "sable_1")):
        q, b = (4, 20) if d > 0 else (27, 11)
        t.rect(min(q, b), y - 2, max(q, b), y + 2, c)
        t.rect(min(q, b), y + 1, max(q, b), y + 2, o)
        t.poly([(b, y - 6), (b + 7 * d, y), (b, y + 6)], c)
        t.poly([(b, y + 1), (b + 6 * d, y + 1), (b, y + 6)], o)


def ecrire(img, rel):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS.append(rel)


def main():
    P.update({k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
              for k, v in json.load(open(AQ.AB.PAL_ANTIQ, encoding="utf-8"))["couleurs"].items()})
    for nom, (profil, corps, demi, r) in CHARS.items():
        vues = {"": lambda t, i: profil(t, i), "_face": lambda t, i: bout(corps, demi, r)(t, i, False), "_dos": lambda t, i: bout(corps, demi, r)(t, i, True)}
        for v, dessin in vues.items():
            planche = Image.new("RGBA", (L * N, H), (0, 0, 0, 0))
            for i in range(N):
                t = Toile(P, L, H)
                dessin(t, i)
                t.contour()
                planche.paste(t.img, (i * L, 0))
            ecrire(planche, "sprites/caravanes/%s%s.png" % (nom, v))
    for nom, f in (("caravane", ic_caravane), ("pont_manque", ic_pont), ("troc", ic_troc)):
        icone("ui/voisins/%s.png" % nom, f, 32)
        ECRITS.append("ui/voisins/%s.png" % nom)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ECRITS))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ECRITS), "images")


if __name__ == "__main__":
    main()
