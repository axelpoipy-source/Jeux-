#!/usr/bin/env python3
"""Fenêtre du sac, côté personnage (demande d'Axel, 23/12) : la niche où il se tient, une par âge, et
les silhouettes en creux des emplacements vides (tête, épaules, corps, cou, dos).
Dessin direct en pixels fins, palette de l'âge.

Usage : python3 outils/assets_tenue.py   (depuis la racine du projet)
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_fin import Toile  # noqa: E402

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTES = os.path.join(RACINE, "data/palettes")
ANTIQUITE = os.path.join(PALETTES, "antiquite.json")


def _couleurs(nom):
    return json.load(open(os.path.join(PALETTES, nom)))["couleurs"]


def _rvba(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


P = {k: _rvba(v) for k, v in {**_couleurs("antiquite.json"), **_couleurs("prehistoire.json")}.items()}
L, H, SOL = 168, 248, 204          # niche en pixels fins ; SOL : où le mur rejoint le sol


def _ecrire(t, chemin):
    chemin = os.path.join(RACINE, "assets", chemin)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    t.img.save(chemin)


# ------------------------------------------------------------------ murs et sols
def _bruit(rng, pas):
    """Bruit lisse sur une grille de pas pixels, entre 0 et 1."""
    g = [[rng.random() for _ in range(L // pas + 3)] for _ in range(H // pas + 3)]

    def lire(x, y):
        x, y = x / pas, y / pas
        i, j = int(x), int(y)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        haut = g[j][i] * (1 - u) + g[j][i + 1] * u
        bas = g[j + 1][i] * (1 - u) + g[j + 1][i + 1] * u
        return haut * (1 - v) + bas * v
    return lire


def _roche(t, y0, y1, teintes, rng, relief=5.0):
    """Paroi bosselée : hauteur en bruit à trois échelles, éclairée d'en haut à gauche. teintes : de la
    plus sombre à la plus claire."""
    b = [(_bruit(rng, 34), 1.0), (_bruit(rng, 13), .5), (_bruit(rng, 5), .2)]

    def h(x, y):
        return sum(f(max(x, 0), max(y, 0) * 1.5 % (H - 1)) * k for f, k in b)
    n = len(teintes)
    for y in range(y0, y1 + 1):
        for x in range(L):
            pente = (h(x, y) - h(x - 2, y - 2)) * relief
            c = (n - 1) / 2 + pente + (h(x, y) - .85) * 1.6
            t.px(x, y, teintes[max(0, min(n - 1, int(c + .5)))])


def _sol(t, base, clair, sombre, rng, grain):
    t.rect(0, SOL, L - 1, H - 1, base)
    t.rect(0, SOL, L - 1, SOL + 3, sombre)                 # pied du mur, dans l'ombre
    for _ in range(26):
        x, y = rng.randint(2, L - 10), rng.randint(SOL + 6, H - 4)
        t.rect(x, y, x + rng.randint(1, 6), y, rng.choice([clair, sombre]))
    for _ in range(grain):
        x, y = rng.randint(3, L - 4), rng.randint(SOL + 8, H - 5)
        t.px(x, y, clair)
        t.px(x + 1, y, clair)
        t.px(x, y + 1, sombre)
        t.px(x + 1, y + 1, sombre)


def _main_negative(t, cx, cy, peint, creux, rng, k=1.0):
    """Main posée contre la paroi, ocre soufflé autour (Chauvet, Pech Merle)."""
    for _ in range(int(230 * k)):
        a, r = rng.random() * math.tau, (0.55 + abs(rng.gauss(0, .3))) * 15 * k
        t.px(cx + r * math.cos(a), cy - 2 * k + r * math.sin(a), peint)
    t.ellipse(cx, cy + 3 * k, 5 * k, 5 * k, creux)
    for (dx, dy) in ((-5, -8), (-1.8, -11), (1.8, -10.5), (5, -8)):
        t.membre((cx + dx * .7 * k, cy + 1 * k), (cx + dx * k, cy + dy * k), 1.5 * k, 1.1 * k, creux)
    t.membre((cx - 4 * k, cy + 4 * k), (cx - 9.5 * k, cy - 1 * k), 1.5 * k, 1.1 * k, creux)


def _mur_grotte(t, rng):
    _roche(t, 0, SOL, ["roux_1", "terre_1", "roux_2", "terre_2", "roux_3"], rng)
    for _ in range(4):                                      # fissures
        x, y = rng.randint(0, L), rng.randint(6, SOL - 20)
        for _k in range(rng.randint(8, 22)):
            t.px(x, y, "roux_1")
            t.px(x + 1, y, "terre_2")
            x += rng.choice([-1, 0, 1])
            y += 1
    for (x, h, w) in ((8, 34, 8), (30, 16, 6), (52, 10, 5), (84, 14, 6), (108, 20, 7), (134, 30, 7), (160, 46, 9)):
        t.poly([(x - w, 0), (x + w, 0), (x + 1, h), (x - 1, h)], "roux_1")
        t.poly([(x - w + 3, 0), (x, 0), (x, h - 4)], "terre_1")
    _main_negative(t, 24, 66, "ocre_rouge_2", "roux_4", rng)
    _main_negative(t, 146, 84, "ocre_rouge_2", "roux_4", rng, .9)
    _main_negative(t, 128, 46, "ocre_rouge_1", "roux_4", rng, .7)
    for k in range(6):                                      # points d'ocre alignés
        t.ellipse(12 + k * 5, 100 + (k % 2), 1.4, 1.4, "ocre_rouge_2")
    _sol(t, "terre_2", "terre_3", "terre_1", rng, 16)


def _briques(t, x0, y0, x1, y1, joint, teintes, w, h, rng):
    t.rect(x0, y0, x1, y1, joint)
    for r, y in enumerate(range(y0, y1 + 1, h)):
        for x in range(x0 - (w // 2 if r % 2 else 0), x1 + 1, w):
            a, b = max(x0, x), min(x1, x + w - 2)
            if b >= a:
                c = rng.choice(teintes)
                t.rect(a, y, b, min(y1, y + h - 2), c[0])
                t.rect(a, y, b, y, c[1])


def _tenture(t, x0, y0, x1, y1, fond, clair, lisere, motif, frange):
    """Étoffe pendue au mur derrière le personnage : lisières, bandes, franges."""
    t.rect(x0 - 4, y0 - 4, x1 + 4, y0 - 2, "terre_1")
    t.rect(x0 - 4, y0 - 4, x1 + 4, y0 - 4, "terre_3")
    t.rect(x0, y0 - 1, x1, y1, fond)
    for y in range(y0, y1, 4):
        for x in range(x0 + (y // 4 % 2) * 2, x1, 4):
            t.px(x, y, clair)
    for x in (x0 + 2, x1 - 3):
        t.rect(x, y0 - 1, x + 1, y1, lisere)
    for y in (y0 + 4, y1 - 22):
        t.rect(x0, y, x1, y + 1, lisere)
        t.rect(x0, y + 14, x1, y + 15, lisere)
        motif(t, x0, x1, y + 8)
    for x in range(x0, x1, 4):
        t.rect(x, y1 + 1, x + 1, y1 + 5, frange)


def _vagues(c, c2):
    def dessin(t, x0, x1, y):
        for cx in range(x0 + 10, x1 - 6, 12):
            t.ellipse(cx, y, 4, 4, c)
            t.ellipse(cx, y, 2, 2, c2)
    return dessin


def _grecque(c):
    def dessin(t, x0, x1, y):
        for x in range(x0 + 8, x1 - 12, 12):
            t.rect(x, y - 4, x + 8, y - 4, c)
            t.rect(x, y - 4, x, y + 4, c)
            t.rect(x + 8, y - 4, x + 8, y + 1, c)
            t.rect(x + 4, y + 1, x + 8, y + 1, c)
            t.rect(x, y + 4, x + 11, y + 4, c)
    return dessin


def _losanges(c, c2):
    def dessin(t, x0, x1, y):
        for cx in range(x0 + 11, x1 - 6, 12):
            t.poly([(cx - 5, y), (cx, y - 4), (cx + 5, y), (cx, y + 4)], c)
            t.poly([(cx - 2, y), (cx, y - 1), (cx + 2, y), (cx, y + 1)], c2)
    return dessin


def _mur_bronze(t, rng):
    _briques(t, 0, 0, L - 1, SOL, "bronze_1", [("terre_2", "terre_3"), ("roux_3", "roux_4"), ("terre_2", "sable_1")], 22, 11, rng)
    _tenture(t, 20, 24, 147, 172, "guede_2", "guede_3", "bronze_4", _vagues("bronze_4", "guede_1"), "lin_3")
    _sol(t, "sable_1", "sable_2", "terre_2", rng, 12)


def _mur_fer(t, rng):
    for x in range(0, L, 16):                               # planches de la grande maison
        t.rect(x, 0, x + 15, SOL, rng.choice(["terre_1", "roux_2"]))
        t.rect(x, 0, x, SOL, "brun_1")
        t.rect(x + 1, 0, x + 1, SOL, "terre_2")
        for _ in range(8):
            y = rng.randint(0, SOL - 20)
            veine = x + rng.randint(4, 12)
            t.rect(veine, y, veine, y + rng.randint(6, 18), "roux_1")
    _tenture(t, 20, 24, 147, 172, "garance_1", "garance_2", "gris_4", _vagues("gris_5", "garance_1"), "lin_2")
    _sol(t, "terre_2", "terre_3", "terre_1", rng, 14)


def _mur_classique(t, rng):
    _roche(t, 0, SOL, ["roux_3", "terre_2", "terre_2", "terre_3"], rng, 1.2)      # enduit peint, soubassement sombre
    t.rect(0, 0, L - 1, 22, "gris_5")
    t.rect(0, 0, L - 1, 1, "ciel_4")
    t.rect(0, 22, L - 1, 23, "gris_3")
    _grecque("terre_1")(t, -4, L + 12, 12)
    t.rect(0, SOL - 26, L - 1, SOL, "terre_1")
    t.rect(0, SOL - 28, L - 1, SOL - 27, "gris_5")
    for x in (3, L - 24):                                   # colonnes cannelées
        t.rect(x, 34, x + 20, SOL - 8, "gris_5")
        for k in range(3, 20, 4):
            t.rect(x + k, 34, x + k, SOL - 8, "gris_4")
        t.rect(x + 17, 34, x + 20, SOL - 8, "gris_4")
        t.rect(x, 34, x + 1, SOL - 8, "ciel_4")
        for (dx, y0, y1, c) in ((-2, 24, 28, "ciel_4"), (0, 29, 33, "gris_4"), (-2, SOL - 7, SOL - 1, "gris_5")):
            t.rect(x + dx, y0, x + 20 - dx, y1, c)
            t.rect(x + dx, y1, x + 20 - dx, y1, "gris_3")
    _sol(t, "gris_4", "gris_5", "gris_3", rng, 0)
    for x in range(-32, L + 32, 32):                        # dalles en fuite
        t.ligne((L / 2 + (x - 64) * .8, SOL + 4), (L / 2 + (x - 64) * 1.25, H - 1), "gris_3")
    t.rect(0, SOL + 20, L - 1, SOL + 20, "gris_3")


def _mur_medieval(t, rng):
    _briques(t, 0, 0, L - 1, SOL, "gris_1", [("gris_2", "gris_3"), ("gris_2", "gris_2"), ("roche_ombre", "gris_3")], 26, 15, rng)
    _tenture(t, 20, 24, 147, 172, "garance_1", "garance_2", "bronze_4", _losanges("bronze_4", "guede_2"), "bronze_3")
    for x in range(0, L, 24):                               # plancher de chêne
        t.rect(x, SOL, x + 23, H - 1, "terre_1")
    _sol(t, "terre_1", "terre_2", "brun_2", rng, 0)
    for y in range(SOL + 10, H, 12):
        t.rect(0, y, L - 1, y, "brun_1")


def _mur_industriel(t, rng):
    """Vestiaire d'atelier : lambris vernis, papier peint à fleurettes, tuyau de laiton et sa bague."""
    t.rect(0, 0, L - 1, SOL, "patine_1")
    for k, x in enumerate(range(8, L, 20)):                 # semis en quinconce, jamais aligné au cordeau
        for y in range(10 + (k % 2) * 13, SOL - 62, 26):
            dx, dy = rng.randint(-2, 2), rng.randint(-2, 2)
            t.px(x + dx, y + dy, "lin_3")
            for a, b in ((-1, 0), (1, 0), (0, -1)):
                t.px(x + dx + a, y + dy + b, "patine_2")
            t.ligne((x + dx, y + dy + 1), (x + dx + rng.randint(-2, 2), y + dy + 5), "aiguille_2")
    haut = SOL - 58
    t.rect(0, haut, L - 1, SOL, "roux_2")
    for x in range(0, L, 28):                               # panneaux du lambris
        t.rect(x + 4, haut + 12, x + 23, SOL - 10, "roux_3")
        t.rect(x + 6, haut + 14, x + 21, SOL - 12, "roux_2")
        t.rect(x + 4, SOL - 10, x + 23, SOL - 10, "roux_1")
        t.rect(x, haut + 6, x, SOL, "roux_1")
    t.rect(0, haut, L - 1, haut + 1, "roux_4")
    t.rect(0, haut + 2, L - 1, haut + 5, "roux_3")
    t.rect(0, haut + 6, L - 1, haut + 6, "roux_1")
    for dx, c in enumerate(("brun_1", "bronze_3", "bronze_5", "bronze_4", "bronze_3", "bronze_2", "brun_1")):
        t.rect(12 + dx, 0, 12 + dx, haut - 1, c)
    for y in (26, 104):
        t.rect(10, y, 20, y + 6, "bronze_2")
        t.rect(11, y + 1, 19, y + 4, "bronze_4")
        t.rect(11, y + 1, 12, y + 4, "bronze_5")
    for x in range(0, L, 20):                               # plancher de sapin
        t.rect(x, SOL, x + 19, H - 1, "terre_1")
    _sol(t, "terre_2", "terre_3", "terre_1", rng, 0)
    for y in range(SOL + 9, H, 11):
        t.rect(0, y, L - 1, y, "brun_2")


CADRES = {"": ("nuit_1", "terre_3", "sable_2"), "antiquite": ("bronze_1", "bronze_3", "bronze_5"),
          "fer": ("gris_1", "gris_3", "gris_5"), "classique": ("gris_2", "gris_4", "ciel_4"),
          "medieval": ("gris_1", "gris_3", "gris_5"),
          "industriel": ("brun_1", "bronze_3", "bronze_5")}
MURS = {"": _mur_grotte, "antiquite": _mur_bronze, "fer": _mur_fer, "classique": _mur_classique, "medieval": _mur_medieval,
        "industriel": _mur_industriel}


def niche(age):
    t = Toile(P, L, H)
    rng = random.Random("niche " + age)
    MURS[age](t, rng)
    # cadre : liseré de l'âge, coins coupés, points de couture ou rivets
    sombre, moyen, clair = CADRES[age]
    for k, c in enumerate((sombre, moyen, sombre)):
        t.d.rectangle([k, k, L - 1 - k, H - 1 - k], outline=P[c])
    for k in range(6, L - 6, 6):
        t.px(k, 1, clair)
        t.px(k, H - 2, clair)
    for k in range(6, H - 6, 6):
        t.px(1, k, clair)
        t.px(L - 2, k, clair)
    for x in (0, L - 1):
        for y in (0, H - 1):
            for (dx, dy) in ((0, 0), (1, 0), (0, 1)):
                t.img.putpixel((x - dx if x else dx, y - dy if y else dy), (0, 0, 0, 0))
    return t


# ------------------------------------------------------------------ silhouettes des emplacements vides
C, O = "sable_1", "terre_2"


def tete():
    t = Toile(P, 36, 36)
    t.ellipse(18, 14, 8.5, 9.5, C)
    t.poly([(14, 22), (22, 22), (23, 27), (13, 27)], C)
    t.poly([(5, 34), (9, 28), (27, 28), (31, 34)], C)
    t.rect(10, 13, 26, 14, O)
    return t


def epaules():
    """Cape jetée sur les épaules, nouée au cou."""
    t = Toile(P, 36, 36)
    t.poly([(13, 6), (23, 6), (29, 12), (33, 31), (3, 31), (7, 12)], C)
    t.poly([(16, 6), (20, 6), (22, 31), (14, 31)], O)
    t.ellipse(18, 8, 2.4, 2.4, C)
    for x in range(4, 32, 4):
        t.poly([(x, 31), (x + 3, 31), (x + 1.5, 34)], C)
    return t


def corps():
    """Tunique à manches."""
    t = Toile(P, 36, 36)
    t.poly([(12, 4), (24, 4), (34, 14), (29, 19), (26, 16), (27, 33), (9, 33), (10, 16), (7, 19), (2, 14)], C)
    t.poly([(14, 4), (22, 4), (18, 11)], O)
    t.rect(10, 21, 26, 22, O)
    return t


def cou():
    """Collier de perles et sa pendeloque."""
    t = Toile(P, 36, 36)
    for k in range(15):
        a = math.radians(-20 + k * 220 / 14)
        t.ellipse(18 + 12.5 * math.cos(a), 14 + 12 * math.sin(a), 1.9, 1.9, C)
    t.poly([(15, 27), (21, 27), (18, 34)], C)
    return t


def dos():
    """Panier de portage et ses bretelles."""
    t = Toile(P, 36, 36)
    for x in (11, 25):
        t.membre((x, 12), (x + (2 if x < 18 else -2), 3), 1.5, 1.5, C)
    t.membre((13, 3), (23, 3), 1.5, 1.5, C)
    t.poly([(5, 12), (31, 12), (27, 33), (9, 33)], C)
    for y in (18, 24, 30):
        t.rect(8, y, 28, y, O)
    for x in (13, 18, 23):
        t.rect(x, 15, x, 32, O)
    return t


def main():
    ecrits = []
    for age in MURS:
        chemin = "ui/%stenue_niche.png" % (age + "/" if age else "")
        _ecrire(niche(age), chemin)
        if age:
            ecrits.append(chemin)
    for nom, dessin in {"tete": tete, "epaules": epaules, "corps": corps, "cou": cou, "dos": dos}.items():
        _ecrire(dessin(), "ui/tenue/%s.png" % nom)
    # seules ces images peuvent employer les couleurs propres de l'Antiquité
    d = json.load(open(ANTIQUITE))
    d["assets"] = sorted(set(d["assets"]) | set(ecrits))
    open(ANTIQUITE, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
