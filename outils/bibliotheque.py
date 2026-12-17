#!/usr/bin/env python3
"""Bibliothèque d'éléments de décor et d'objets interactifs, où le jeu pioche pour construire
ses paysages : arbres, rochers, herbes, buissons, fleurs, bois morts.

Chaque élément est dessiné ici (pixel art à la palette de l'âge), rangé dans
assets/bibliotheque/<categorie>/<id>.png et déclaré dans data/objets/bibliotheque.json avec
sa catégorie et ses biomes. Les règles de peuplement (data/peuplement/) peuvent alors demander
une catégorie (« un rocher de désert ») au lieu d'un objet précis : le seed tire une variante.

Ajouter une variante : écrire sa fonction de dessin, l'inscrire dans ELEMENTS, relancer.
Usage : python3 outils/bibliotheque.py   (depuis la racine du projet)
Sortie annexe : outils/planche_bibliotheque.png, planche de toutes les variantes.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, RACINE, contour, nouvelle, px, rect  # noqa: E402

from PIL import Image  # noqa: E402


def disque(img, cx, cy, rx, ry, c, ox=0):
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1:
                px(img, x, y, c, ox)


def masse(img, rng, cx, cy, rx, ry, n, sombre, moyen, clair, ox=0, dx=0):
    """Feuillage en grappes : ombre en bas, lumière en haut à gauche."""
    grappes = []
    for _ in range(n):
        a = rng.random() * math.tau
        d = rng.random() ** 0.6
        grappes.append((cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, rng.randint(4, 7)))
    for gx, gy, r in grappes:
        disque(img, gx + (dx if gy < cy else 0), gy, r, r * 0.85, sombre, ox)
    for gx, gy, r in grappes:
        if gy < cy + ry * 0.3:
            disque(img, gx + (dx if gy < cy else 0) - 1, gy - 1, r - 2, (r - 2) * 0.8, moyen, ox)
    for gx, gy, r in grappes:
        if gy < cy - ry * 0.2:
            disque(img, gx + (dx if gy < cy else 0) - 2, gy - 2, max(1, r // 3), max(1, r // 4), clair, ox)


def tronc(img, x, y0, y1, ep, c="terre_1", lumiere="terre_2", ox=0):
    rect(img, x, y0, x + ep - 1, y1, c, ox)
    rect(img, x, y0, x, y1, lumiere, ox)
    rect(img, x - 2, y1 - 1, x + ep + 1, y1, c, ox)


# ------------------------------------------------------------------ arbres (2 frames : vent)
def chene(img, ox, f, W, H):
    rng = random.Random(11)
    tronc(img, W // 2 - 3, H // 2, H - 1, 6, ox=ox)
    rect(img, W // 2 + 2, H // 2 + 2, W // 2 + 8, H // 2 + 3, "terre_1", ox)  # branche
    masse(img, rng, W // 2, H // 2 - 8, W // 2 - 8, H // 4, 16, "vegetation_1", "vegetation_2", "vegetation_3", ox, f)


def pin(img, ox, f, W, H):
    tronc(img, W // 2 - 1, 14, H - 1, 3, ox=ox)
    for k in range(6):
        y = 8 + k * 8
        larg = 4 + k * 3
        dx = f if k < 3 else 0
        for j in range(6):
            rect(img, W // 2 - larg + j + dx, y + j, W // 2 + larg - j + dx, y + j, "vegetation_0" if j > 3 else "vegetation_1", ox)
        rect(img, W // 2 - larg + 2 + dx, y, W // 2 - 1 + dx, y, "vegetation_2", ox)
    px(img, W // 2 + f, 6, "vegetation_2", ox)
    px(img, W // 2 + f, 7, "vegetation_1", ox)


def bouleau(img, ox, f, W, H):
    rng = random.Random(13)
    rect(img, W // 2 - 1, 18, W // 2 + 1, H - 1, "ciel_4", ox)
    for y in range(20, H - 1, 5):
        px(img, W // 2 - 1 + (y // 5) % 3, y, "nuit_2", ox)
    masse(img, rng, W // 2, 18, W // 2 - 6, 14, 12, "vegetation_2", "vegetation_3", "vegetation_4", ox, f)


def saule(img, ox, f, W, H):
    rng = random.Random(17)
    tronc(img, W // 2 - 2, H // 2, H - 1, 5, ox=ox)
    masse(img, rng, W // 2, H // 2 - 10, W // 2 - 6, 12, 10, "vegetation_1", "vegetation_2", "vegetation_3", ox, f)
    for x in range(6, W - 6, 4):
        long_ = 10 + (x * 7) % 13
        for y in range(H // 2 - 2, H // 2 - 2 + long_):
            if (y + x) % 5:
                px(img, x + (f if y > H // 2 + 4 else 0), y, "vegetation_3" if x % 8 else "vegetation_2", ox)


def palmier(img, ox, f, W, H):
    for y in range(16, H):
        x = W // 2 + int(3 * math.sin((H - y) / 14))
        rect(img, x, y, x + 2, y, "terre_2" if y % 3 else "terre_1", ox)
    cx, cy = W // 2 + int(3 * math.sin((H - 16) / 14)) + 1, 16
    for a in (-2.7, -2.2, -1.6, -1.0, -0.45, 0.2, 2.9):
        for r in range(2, 16):
            x = cx + int(math.cos(a) * r) + (f if r > 8 else 0)
            y = cy + int(math.sin(a) * r * 0.6 + (r * r) / 30)
            px(img, x, y, "vegetation_2", ox)
            px(img, x, y + 1, "vegetation_1", ox)
    disque(img, cx, cy + 2, 2, 2, "terre_1", ox)


def acacia_parasol(img, ox, f, W, H):
    rect(img, W // 2 - 1, 22, W // 2 + 1, H - 1, "terre_1", ox)
    for k in range(10):
        px(img, W // 2 - 1 - k, 22 - k // 2, "terre_1", ox)
        px(img, W // 2 + 1 + k, 22 - k // 2, "terre_1", ox)
    for x in range(4, W - 4):
        bord = abs(x - W // 2) > W // 2 - 8
        y0 = 12 + (1 if bord else 0) + (f if x % 6 < 3 else 0)
        rect(img, x, y0, x, y0 + (3 if bord else 5), "vegetation_1", ox)
        px(img, x, y0, "vegetation_3", ox)


def arbre_mort(img, ox, f, W, H):
    tronc(img, W // 2 - 2, 20, H - 1, 4, "pierre_1", "pierre_2", ox)
    for (x0, y0, dx, n) in [(W // 2, 30, 1, 10), (W // 2 - 2, 24, -1, 9), (W // 2, 20, 1, 6), (W // 2 - 1, 38, -1, 7)]:
        for k in range(n):
            px(img, x0 + dx * k, y0 - k // 2, "pierre_1", ox)


# ------------------------------------------------------------------ rochers (statiques)
def bloc(img, W, H, c1="pierre_1", c2="pierre_2", graine=0, mousse=False, plat=False):
    rng = random.Random(graine)
    ry = H // 3 if plat else H // 2 - 1
    disque(img, W // 2, H - 1, W // 2 - 1, ry, c1)
    disque(img, W // 2 - 2, H - 2 - ry // 3, W // 2 - 5, ry - ry // 3, c2)
    # ombre portée en bas à droite et une fissure oblique (jamais deux traits côte à côte : visage)
    for y in range(H - ry // 2, H):
        for x in range(W // 2, W - 1):
            if img.getpixel((x, y))[3] and ((x - W // 2) + (y - H + ry // 2) * 2) > W // 3:
                px(img, x, y, "nuit_2" if c1 == "pierre_1" else "terre_2")
    x = rng.randint(W // 3, W // 2)
    for k in range(min(4, ry - 1)):
        px(img, x + k // 2, H - ry + 2 + k, "nuit_2")
    if mousse:
        for x in range(3, W - 3):
            if (x * 5) % 7 < 4:
                px(img, x, H - ry - 1 + abs(x - W // 2) * ry // (W // 2), "vegetation_2")
    contour(img, 0, 0, W, H)


def eboulis(img, W, H):
    rng = random.Random(5)
    for _ in range(7):
        x, r = rng.randint(4, W - 5), rng.randint(2, 4)
        disque(img, x, H - r, r, r * 0.8, "pierre_1")
        px(img, x - 1, H - r - 1, "pierre_2")
    contour(img, 0, 0, W, H)


def roche_dressee(img, W, H, c1="pierre_1", c2="pierre_2"):
    for y in range(4, H):
        demi = 3 + (y - 4) * (W // 2 - 4) // (H - 4)
        rect(img, W // 2 - demi, y, W // 2 + demi - 1, y, c1)
        rect(img, W // 2 - demi, y, W // 2 - demi + 2, y, c2)
    contour(img, 0, 0, W, H)


# ------------------------------------------------------------------ herbes, buissons, fleurs (2 frames)
def touffe(img, ox, f, W, H, couleurs, n, hmin, hmax, graine, raide=False):
    rng = random.Random(graine)
    for _ in range(n):
        x, h = rng.randint(1, W - 2), rng.randint(hmin, hmax)
        c = rng.choice(couleurs)
        for y in range(H - h, H):
            pench = 0 if raide else ((H - y) // 5) * (1 if f else 0)
            px(img, x + pench, y, c, ox)


def joncs(img, ox, f, W, H):
    touffe(img, ox, f, W, H, ["vegetation_2", "vegetation_3"], 12, 8, H - 2, 31, raide=True)
    for x in (5, 12, 18):
        rect(img, x + f, H - 14, x + 1 + f, H - 11, "terre_2", ox)  # massettes


def buisson_rond(img, ox, f, W, H, sombre, moyen, clair, graine, baies=None):
    rng = random.Random(graine)
    masse(img, rng, W // 2, H - H // 3, W // 2 - 4, H // 3 - 1, 7, sombre, moyen, clair, ox, f)
    if baies:
        for _ in range(5):
            px(img, rng.randint(5, W - 6), rng.randint(H // 2, H - 3), baies, ox)
    contour(img, ox, 0, W, H)


def ronces(img, ox, f, W, H):
    for k in range(6):
        x0 = 3 + k * 4
        for t in range(14):
            x = x0 + int(4 * math.sin(t / 3 + k)) + (f if t > 7 else 0)
            y = H - 1 - t
            px(img, x, y, "vegetation_1", ox)
            if t % 4 == 2:
                px(img, x + 1, y, "terre_3", ox)


def epineux(img, ox, f, W, H):
    for k in range(9):
        a = math.pi * (0.1 + 0.8 * k / 8)
        for r in range(H - 3):
            x = W // 2 + int(math.cos(a) * r * 1.3) + (f if r > 6 else 0)
            y = H - 1 - int(math.sin(a) * r)
            px(img, x, y, "sable_1" if r % 3 else "terre_2", ox)


def fleurs(img, ox, f, W, H, c, graine):
    rng = random.Random(graine)
    for _ in range(7):
        x, h = rng.randint(1, W - 3), rng.randint(3, H - 2)
        rect(img, x, H - h, x, H - 1, "vegetation_2", ox)
        px(img, x + (f if h > 4 else 0), H - h - 1, c, ox)
        px(img, x + 1 + (f if h > 4 else 0), H - h - 1, c, ox)


# ------------------------------------------------------------------ bois morts
def tronc_couche(img, W, H):
    rect(img, 2, H - 7, W - 5, H - 1, "terre_1")
    rect(img, 2, H - 7, W - 5, H - 6, "terre_2")
    disque(img, W - 5, H - 4, 3, 3, "terre_3")
    px(img, W - 5, H - 4, "terre_1")
    for x in range(4, W - 8, 5):
        px(img, x, H - 8, "vegetation_2")
    contour(img, 0, 0, W, H)


def souche_mousse(img, W, H):
    rect(img, W // 2 - 6, H - 10, W // 2 + 5, H - 1, "terre_1")
    rect(img, W // 2 - 6, H - 10, W // 2 + 5, H - 10, "terre_3")
    rect(img, W // 2 - 8, H - 2, W // 2 + 7, H - 1, "terre_1")
    for x in range(W // 2 - 6, W // 2 + 6, 2):
        px(img, x, H - 9 + (x % 3), "vegetation_2")
    contour(img, 0, 0, W, H)


# ------------------------------------------------------------------ catalogue
PLAINE = ["plaine", "transition", "collines", "riviere"]
FORET = ["foret", "transition"]
DESERT = ["desert", "transition"]
HAUTS = ["collines"]
EAU = ["riviere"]

# id, catégorie, nom, taille, biomes, dessin, animé (2 frames de vent)
ELEMENTS = [
    ("chene", "arbre", "chêne", (64, 72), PLAINE + FORET, chene, True),
    ("pin", "arbre", "pin", (48, 72), HAUTS + FORET, pin, True),
    ("bouleau", "arbre", "bouleau", (40, 64), PLAINE + HAUTS, bouleau, True),
    ("saule", "arbre", "saule", (56, 64), EAU + PLAINE, saule, True),
    ("palmier", "arbre", "palmier dattier", (48, 64), DESERT, palmier, True),
    ("acacia_parasol", "arbre", "acacia parasol", (56, 48), DESERT, acacia_parasol, True),
    ("arbre_mort", "arbre", "arbre mort", (40, 56), DESERT + HAUTS, lambda i, W, H: arbre_mort(i, 0, 0, W, H), False),
    ("rocher_rond", "rocher", "rocher", (32, 20), PLAINE + HAUTS, lambda i, W, H: bloc(i, W, H, graine=1), False),
    ("rocher_moussu", "rocher", "rocher moussu", (36, 24), FORET + EAU, lambda i, W, H: bloc(i, W, H, graine=2, mousse=True), False),
    ("roche_plate", "rocher", "roche plate", (40, 16), PLAINE + HAUTS, lambda i, W, H: bloc(i, W, H, graine=3, plat=True), False),
    ("gres", "rocher", "bloc de grès", (32, 24), DESERT, lambda i, W, H: bloc(i, W, H, "sable_1", "sable_2", graine=4), False),
    ("roche_dressee", "rocher", "aiguille rocheuse", (20, 36), HAUTS + DESERT, roche_dressee, False),
    ("eboulis", "rocher", "éboulis", (32, 12), HAUTS, eboulis, False),
    ("graminees", "herbe", "graminées", (24, 12), PLAINE, lambda i, o, f, W, H: touffe(i, o, f, W, H, ["vegetation_2", "vegetation_3"], 12, 4, 10, 21), True),
    ("herbe_haute", "herbe", "herbes hautes", (24, 20), PLAINE + EAU, lambda i, o, f, W, H: touffe(i, o, f, W, H, ["vegetation_2", "vegetation_3", "vegetation_4"], 14, 8, 18, 22), True),
    ("herbe_seche", "herbe", "herbe sèche", (24, 12), DESERT + HAUTS, lambda i, o, f, W, H: touffe(i, o, f, W, H, ["sable_1", "sable_2", "terre_3"], 10, 3, 10, 23), True),
    ("fougere_aigle", "herbe", "fougère", (28, 20), FORET, lambda i, o, f, W, H: touffe(i, o, f, W, H, ["vegetation_1", "vegetation_2"], 16, 6, 18, 24), True),
    ("joncs", "herbe", "joncs et massettes", (24, 24), EAU, joncs, True),
    ("buisson_vert", "buisson", "buisson", (32, 20), PLAINE + FORET, lambda i, o, f, W, H: buisson_rond(i, o, f, W, H, "vegetation_1", "vegetation_2", "vegetation_3", 41), True),
    ("genet", "buisson", "genêt", (28, 20), PLAINE + HAUTS, lambda i, o, f, W, H: buisson_rond(i, o, f, W, H, "vegetation_2", "vegetation_3", "sable_3", 42, "sable_3"), True),
    ("ronces", "buisson", "ronces", (28, 16), FORET + PLAINE, ronces, True),
    ("epineux", "buisson", "buisson épineux", (28, 16), DESERT, epineux, True),
    ("fleurs_blanches", "fleur", "fleurs blanches", (16, 8), PLAINE + HAUTS, lambda i, o, f, W, H: fleurs(i, o, f, W, H, "ciel_4", 51), True),
    ("fleurs_roses", "fleur", "fleurs roses", (16, 8), PLAINE, lambda i, o, f, W, H: fleurs(i, o, f, W, H, "ciel_3", 52), True),
    ("fleurs_jaunes", "fleur", "fleurs jaunes", (16, 8), PLAINE + DESERT, lambda i, o, f, W, H: fleurs(i, o, f, W, H, "sable_3", 53), True),
    ("tronc_couche", "bois_mort", "tronc couché", (40, 12), FORET + PLAINE, tronc_couche, False),
    ("souche_moussue", "bois_mort", "souche moussue", (24, 12), FORET, souche_mousse, False),
]

# Les arbres de la bibliothèque sont interactifs (on les abat) ; le reste est du décor.
BOIS_PAR_ARBRE = {"chene": 5, "pin": 4, "bouleau": 3, "saule": 3, "palmier": 2, "acacia_parasol": 3, "arbre_mort": 2}


def generer():
    objets = []
    planche = []
    for (id_, cat, nom, (W, H), biomes, dessin, anime) in ELEMENTS:
        frames = 2 if anime else 1
        img = nouvelle(W * frames, H)
        if anime:
            for f in range(frames):
                dessin(img, f * W, f, W, H)
                if cat == "arbre":
                    contour(img, f * W, 0, W, H)
        else:
            dessin(img, W, H)
            if cat == "arbre":
                contour(img, 0, 0, W, H)
        chemin = "bibliotheque/%s/%s.png" % (cat, id_)
        os.makedirs(os.path.join(ASSETS, os.path.dirname(chemin)), exist_ok=True)
        img.save(os.path.join(ASSETS, chemin))
        planche.append((cat, nom, img.crop((0, 0, W, H))))
        anim = {"boucle": {"ligne": 0, "frames": 2, "fps": 2}} if anime else {"statique": {"ligne": 0, "frames": 1, "fps": 1}}
        o = {
            "id": id_,
            "nom": nom,
            "categorie": cat,
            "biomes": sorted(set(biomes)),
            "plan": "decor",
            "sprite": {"feuille": chemin, "cadre": [W, H], "animations": anim},
        }
        if cat == "arbre":
            o.update({
                "plan": "jeu",
                "action": "abattre",
                "libelle_action": "Abattre le %s" % nom if not nom.startswith(("a", "é")) else "Abattre l'%s" % nom,
                "duree_usage": 3.0 + BOIS_PAR_ARBRE[id_] * 0.4,
                "requiert": {"debloque": "abattre", "message": "Il faudrait un outil tranchant."},
                "ressource": {"bois": BOIS_PAR_ARBRE[id_]},
                "evenement": "arbre_abattu",
                "epuisement": {"apres_usages": 1, "trace": "souche"},
            })
        objets.append(o)
    with open(os.path.join(RACINE, "data", "objets", "bibliotheque.json"), "w", encoding="utf-8") as f:
        json.dump({"_doc": "Généré par outils/bibliotheque.py : ne pas éditer à la main.", "objets": objets},
                  f, ensure_ascii=False, indent=2)
        f.write("\n")
    _planche(planche)


def _planche(elements):
    """Planche de toutes les variantes, rangées par catégorie, sur fond de ciel."""
    cats = []
    for c, _, _ in elements:
        if c not in cats:
            cats.append(c)
    larg, haut = 72, 84
    n_col = max(sum(1 for e in elements if e[0] == c) for c in cats)
    img = Image.new("RGBA", (n_col * larg + 8, len(cats) * haut + 8), P["ciel_2"])
    for li, c in enumerate(cats):
        items = [e for e in elements if e[0] == c]
        for k, (_, nom, im) in enumerate(items):
            x = 4 + k * larg + (larg - im.width) // 2
            y = 4 + li * haut + (haut - 4 - im.height)
            sol = 4 + li * haut + haut - 4
            for xx in range(4 + k * larg, 4 + (k + 1) * larg - 4):
                img.putpixel((xx, sol), P["vegetation_1"])
            img.alpha_composite(im, (x, y))
    img = img.resize((img.width * 3, img.height * 3), Image.NEAREST)
    img.save(os.path.join(RACINE, "outils", "planche_bibliotheque.png"))


if __name__ == "__main__":
    generer()
    print("Bibliothèque : %d éléments" % len(ELEMENTS))
