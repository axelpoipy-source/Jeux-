"""Intégration des dessins générés par PixelLab (https://pixellab.ai) dans les assets du jeu.

Les images brutes renvoyées par l'API sont gardées dans outils/pixellab/brut/ (avec un .gdignore :
Godot ne les importe pas) et les demandes qui les ont produites dans outils/pixellab/demandes.json.
Ce script ne fait aucun appel réseau : il retravaille les bruts pour qu'ils passent la validation
de tests/test_assets.gd, puis écrit les feuilles dans assets/.

Nettoyage appliqué à chaque image :
1. alpha binaire (seuil 128) : aucun pixel semi-transparent ;
2. couleurs ramenées à la couleur la plus proche de la palette de l'âge (distance dans l'espace
   Lab), sans jamais utiliser les couleurs réservées au feu ; remplacements ciblés ensuite
   (ex. robe pourpre du cerf → bruns) ;
3. ombre portée et trait de sol retirés (arbres, loup) ;
4. pixels isolés supprimés ;
5. calage : pieds (ou racines) sur le bord bas du cadre, centrés ; le même décalage pour toutes
   les images d'une animation, pour qu'elle ne tremble pas.

Usage : python3 outils/integrer_pixellab.py
"""
import json
import os

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRUT = os.path.join(RACINE, "outils", "pixellab", "brut")
ASSETS = os.path.join(RACINE, "assets")
PALETTE = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json")))

# Feuilles animées : une ligne par animation, dans l'ordre des lignes déclarées dans data/objets.
# (nom du brut, image de départ, nombre d'images) ; les animations brutes commencent par l'image
# fournie à PixelLab (indice 0), d'où le départ à 1.
PERSONNAGES = {
    "sprites/humain.png": {
        "base": "chasseur_64", "cadre": (64, 64),
        "lignes": [("humain_idle8", 1, 8), ("humain_marche16", 1, 16), ("humain_action8", 1, 8)],
    },
    "sprites/aurochs.png": {
        "base": "aurochs", "cadre": (96, 64),
        "lignes": [("aurochs_idle", 1, 4), ("aurochs_marche", 1, 8), ("aurochs_fuite", 1, 8)],
    },
    "sprites/cerf.png": {
        "base": "cerf", "cadre": (72, 64), "miroir": True,
        "lignes": [("cerf_idle", 1, 4), ("cerf_marche", 1, 8), ("cerf_fuite", 1, 8)],
        "remplacer": {"fruit_1": "terre_2", "fruit_2": "terre_3"},
    },
    "sprites/biche.png": {
        "base": "biche", "cadre": (64, 48), "miroir": True,
        "lignes": [("biche_idle", 1, 4), ("biche_marche", 1, 8), ("biche_fuite", 1, 8)],
    },
    "sprites/loup.png": {
        "base": "loup", "cadre": (64, 40),
        "lignes": [("loup_idle", 1, 4), ("loup_marche", 1, 8), ("loup_fuite", 1, 8)],
        "remplacer": {"vegetation_0": "nuit_2", "vegetation_1": "nuit_2", "vegetation_2": "pierre_1",
                      "vegetation_3": "pierre_1", "vegetation_4": "pierre_2", "eau_1": "pierre_1",
                      "ciel_1": "nuit_2", "ciel_2": "pierre_1"},
        # trait de sol clair dessiné sous les pattes
        "sol": {"ciel_2", "ciel_4", "pierre_1", "pierre_2"},
    },
}

# Arbres phares : une seule image, posée telle quelle (cadre = boîte englobante arrondie à 4 px).
ARBRES = {
    "bibliotheque/arbre/chene_pl_jeune.png": {"base": "chene_200", "ombre": True},
    "bibliotheque/arbre/chene_pl_adulte.png": {"base": "chene_adulte", "ombre": True},
    "bibliotheque/arbre/hetre_pl_adulte.png": {"base": "hetre_adulte", "ombre": True},
    "bibliotheque/arbre/pin_pl_adulte.png": {"base": "pin_adulte", "ombre": True},
}


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _lab(c):
    def lin(u):
        u /= 255
        return ((u + 0.055) / 1.055) ** 2.4 if u > 0.04045 else u / 12.92
    r, g, b = map(lin, c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089

    def f(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return (116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z)))


_COULEURS = {nom: _rgb(h) for nom, h in PALETTE["couleurs"].items()}
_PERMISES = [(nom, c, _lab(c)) for nom, c in _COULEURS.items() if nom not in PALETTE["reservees_feu"]]
_CACHE = {}


def _proche(c):
    if c not in _CACHE:
        L = _lab(c)
        _CACHE[c] = min(_PERMISES, key=lambda t: sum((p - q) ** 2 for p, q in zip(t[2], L)))[0]
    return _CACHE[c]


def _est_ombre(r, g, b):
    """Ombre portée de PixelLab : gris clair peu saturé."""
    mx, mn = max(r, g, b), min(r, g, b)
    return mx > 110 and (mx - mn) < 0.2 * mx


def nettoyer(im, remplacer=None, ombre=False, sol=None):
    im = im.convert("RGBA")
    w, h = im.size
    src = im.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    po = out.load()
    bas = im.getbbox()[3] if im.getbbox() else h
    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a < 128:
                continue
            if ombre and y >= bas - max(6, h // 10) and _est_ombre(r, g, b):
                continue
            nom = _proche((r, g, b))
            if sol and y >= bas - 2 and nom in sol:
                continue
            if remplacer and nom in remplacer:
                nom = remplacer[nom]
            po[x, y] = _COULEURS[nom] + (255,)
    # pixels isolés (aucun voisin opaque sur 8)
    for y in range(h):
        for x in range(w):
            if po[x, y][3] == 0:
                continue
            seul = True
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if (dx or dy) and 0 <= x + dx < w and 0 <= y + dy < h and po[x + dx, y + dy][3]:
                        seul = False
            if seul:
                po[x, y] = (0, 0, 0, 0)
    return out


def _brut(nom):
    return Image.open(os.path.join(BRUT, nom + ".png"))


def feuille(chemin, d):
    cw, ch = d["cadre"]
    rem = d.get("remplacer")
    lignes = []
    for prefixe, debut, n in d["lignes"]:
        l = [nettoyer(_brut("%s_%d" % (prefixe, debut + i)), rem, sol=d.get("sol")) for i in range(n)]
        if d.get("miroir"):
            # PixelLab l'a dessiné tourné vers la gauche : le jeu veut toutes les bêtes vers la droite
            l = [im.transpose(Image.FLIP_LEFT_RIGHT) for im in l]
        lignes.append(l)
    # Calage commun : boîte englobante de toutes les images de la feuille.
    x0 = min(im.getbbox()[0] for l in lignes for im in l)
    x1 = max(im.getbbox()[2] for l in lignes for im in l)
    y1 = max(im.getbbox()[3] for l in lignes for im in l)
    dx = (cw - (x1 - x0)) // 2 - x0
    dy = ch - y1
    cols = max(len(l) for l in lignes)
    sortie = Image.new("RGBA", (cols * cw, len(lignes) * ch), (0, 0, 0, 0))
    for j, l in enumerate(lignes):
        for i, im in enumerate(l):
            case = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            case.alpha_composite(im, (max(0, dx), max(0, dy)), (max(0, -dx), max(0, -dy)))
            sortie.alpha_composite(case, (i * cw, j * ch))
    sortie.save(os.path.join(ASSETS, chemin))
    print("%s : %dx%d, cadre %dx%d px (%dx%d u)" % (chemin, sortie.width, sortie.height, cw, ch, cw // 2, ch // 2))


def arbre(chemin, d):
    im = nettoyer(_brut(d["base"]), d.get("remplacer"), d.get("ombre", False))
    im = im.crop(im.getbbox())
    w, h = -(-im.width // 4) * 4, -(-im.height // 4) * 4
    sortie = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sortie.alpha_composite(im, ((w - im.width) // 2, h - im.height))
    os.makedirs(os.path.dirname(os.path.join(ASSETS, chemin)), exist_ok=True)
    sortie.save(os.path.join(ASSETS, chemin))
    print("%s : %dx%d px (%dx%d u)" % (chemin, w, h, w // 2, h // 2))


if __name__ == "__main__":
    for c, d in PERSONNAGES.items():
        feuille(c, d)
    for c, d in ARBRES.items():
        arbre(c, d)
