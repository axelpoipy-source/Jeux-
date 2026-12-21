#!/usr/bin/env python3
"""Marque les cheveux (et la barbe) des personnages pour qu'on puisse en changer la teinte en jeu
(personnalisation du départ, demande d'Axel du 21/12).

Les bruns des cheveux servent aussi au cuir : la couleur seule ne dit pas ce qui est cheveu. Ce
script repère la tête dans chaque image (en recalant la tête de la première image) et y décale d'UN
niveau de bleu les pixels de cheveux : invisible à l'œil, mais le shader
assets/shaders/apparence.gdshader les reconnaît. Les teintes décalées sont déclarées dans
data/palettes/apparence.json et dans data/apparence.json (« cheveux_source »).

À relancer après integrer_heros.py, integrer_tenues.py ou integrer_tribu.py (sans effet sur une
feuille déjà marquée). Usage : python3 outils/pixellab/cles_apparence.py
"""
import json
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage, signal

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
C = 80          # côté d'une image, en pixels fins
COURSES = (1, 2)  # lignes « marche » et « course » des feuilles : les cheveux volent
MARGE = 2       # les mèches bougent un peu d'une image à l'autre

# « teintes » : celles que prennent les cheveux de chaque silhouette ; « zones » : où ils sont dans la
# première image, par vue (lignes haut et bas, colonnes gauche et droite, en pixels fins, bornes comprises)
BRUNS = ["060406", "100503", "1e1514", "210c10", "291c25", "31212b", "3c282f", "3d1b1f", "452e30", "4c2b27",
         "503432", "562f21", "5e3a2c", "633b22", "6b4326", "7a4b2f", "80542d"]
GRIS = ["060406", "100503", "1b1a24", "1e1514", "251c19", "261918", "291c25", "2c2c3f", "2e2c2d", "393738",
        "413f40", "4a4644", "4b4847", "53504e", "56534f", "2e2b3a", "1a202f", "6b6866", "3c282f", "31212b"]
ENCLOS = ["682a2c", "853f39", "93483c", "9c6740"]     # reflets roux, cheveux seulement s'ils sont entourés de cheveux
SILHOUETTES = {
    "heros_pl": {"teintes": BRUNS, "zones": {
        "": [(16, 30, 25, 46), (31, 38, 25, 29), (31, 34, 38, 44)],
        "_face": [(17, 29, 28, 47), (30, 37, 30, 44)],
        "_dos": [(18, 34, 28, 47), (35, 41, 31, 45)]}},
    "tribu_pl_homme": {"teintes": GRIS, "zones": {
        "": [(16, 34, 29, 48)], "_face": [(16, 31, 27, 47), (32, 34, 32, 42)], "_dos": [(17, 33, 29, 49)]}},
    "tribu_pl_femme": {"teintes": BRUNS, "zones": {
        "": [(17, 31, 26, 41), (32, 45, 25, 32)],
        "_face": [(17, 32, 28, 48), (33, 38, 27, 34), (39, 42, 29, 33)],
        "_dos": [(18, 44, 30, 46)]}},
}
TENUES = ["", "_cape_fourrure", "_vetement_chaud", "_vetement_leger"]
PEAU = ["682a2c", "783434", "853f39", "93483c", "de9467", "eaa977"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def cle(h):
    return h[:4] + "%02x" % (int(h[4:], 16) + 1)


def dans(img, teintes):
    code = img[..., 0].astype(int) << 16 | img[..., 1].astype(int) << 8 | img[..., 2]
    return np.isin(code, [int(t, 16) for t in teintes]) & (img[..., 3] > 0)


def tete_modele(img, conf, vue):
    """Cheveux de la première image (tunique claire : aucun cuir ne s'y confond) et haut du crâne."""
    haut = np.nonzero(img[..., 3])[0].min()
    zone = np.zeros((C, C), bool)
    for y0, y1, x0, x1 in conf["zones"][vue]:
        zone[y0:y1 + 1, x0:x1 + 1] = True
    garde = dans(img, conf["teintes"]) & zone
    return garde, haut


def recaler(img, modele, haut, conf, avant):
    """Décalage (dy, dx) de la tête du modèle qui colle le mieux à cette image, près de celui de l'image
    d'avant (avant) : la tête bouge peu d'une image à l'autre."""
    ch = dans(img, conf["teintes"]).astype(int)
    pe = dans(img, PEAU).astype(int)
    vide = (img[..., 3] == 0).astype(int)
    m_ch, m_pe, m_vi = modele
    a, b = haut - 2, haut + 22               # hauteur du crâne comparée
    # somme des accords, pour tous les décalages d'un coup (corrélation)
    s = np.zeros((C - (b - a) + 1, 2 * C - 1))
    for image, poids in [(ch, 3 * m_ch - 2 * m_vi), (pe, 5 * m_pe), (vide, m_vi)]:
        large = np.pad(image, ((0, 0), (C - 1, C - 1)))
        s += signal.correlate(large, poids[a:b], mode="valid", method="fft")
    dy = np.arange(s.shape[0]) - a
    dx = np.arange(s.shape[1]) - (C - 1)
    s -= 5.0 * np.hypot(dy[:, None] - avant[0], dx[None, :] - avant[1])
    i, j = np.unravel_index(int(np.argmax(s)), s.shape)
    return int(dy[i]), int(dx[j])


def lire(chemin, conf):
    im = np.array(Image.open(chemin).convert("RGBA"))
    # une feuille déjà marquée est d'abord rendue à ses teintes d'origine
    for t in conf["teintes"] + ENCLOS:
        im[dans(im, [cle(t)]), 2] -= 1
    return im


def marquer(chemin, modele_de, conf, vue):
    im = lire(chemin, conf)
    premiere = lire(modele_de, conf)[:C, :C]
    masque, haut = tete_modele(premiere, conf, vue)
    # le crâne tel que comparé : le bas de la zone (épaules, bras) varie trop
    modele = (masque.astype(int), dans(premiere, PEAU).astype(int), 
              ((premiere[..., 3] == 0) & ndimage.binary_dilation(masque, iterations=4)).astype(int))
    zone = ndimage.binary_dilation(masque, np.ones((3, 3)), iterations=MARGE)
    menton = haut + (11 if vue else 15)
    if "vetement_chaud" in chemin and vue != "_face":
        zone[menton + 1:] = False            # la capuche rabattue cache le bas des cheveux
    zone[menton:] = ndimage.binary_dilation(masque, np.ones((3, 3)))[menton:]
    n = 0
    for y in range(0, im.shape[0], C):
        dy, dx = 0, 0
        for x in range(0, im.shape[1], C):
            img = im[y:y + C, x:x + C]
            if not img[..., 3].any():
                continue
            dy, dx = recaler(img, modele, haut, conf, (dy, dx))
            z = ndimage.shift(zone.astype(np.uint8), (dy, dx), order=0) > 0
            teinte = dans(img, conf["teintes"])
            ch = teinte & z
            # au-dessus du menton, les mèches qui volent (course) : tout ce qui touche aux cheveux
            vol = teinte.copy()
            vol[max(0, menton + dy):] = False
            if y // C in COURSES:
                ch |= ndimage.binary_propagation(ch & vol, np.ones((3, 3)), mask=vol)
            lab, k = ndimage.label(ch, np.ones((3, 3)))
            for i in range(1, k + 1):
                if (lab == i).sum() < 4:      # sourcils, yeux, ombres isolées du visage
                    ch[lab == i] = False
            autour = ndimage.convolve(ch.astype(int), np.ones((3, 3), int), mode="constant")
            ch |= dans(img, ENCLOS) & (autour >= 5)
            img[ch, 2] += 1
            n += int(ch.sum())
    Image.fromarray(im).save(chemin)
    return n


def main():
    travaux = [("sprites/%s%s%s.png" % (s, t, vue),
                os.path.join(RACINE, "assets", "sprites", s + "_vetement_leger" + vue + ".png"), conf, vue) for s, conf in SILHOUETTES.items()
               for t in TENUES for vue in ["", "_face", "_dos"]]
    feuilles = [t[0] for t in travaux]
    with Pool() as p:
        nombres = p.starmap(marquer, [(os.path.join(RACINE, "assets", rel), modele, conf, vue)
                                      for rel, modele, conf, vue in travaux])
    for rel, n in zip(feuilles, nombres):
        print(rel, n)
    teintes = sorted(set(BRUNS + GRIS + ENCLOS))
    pal = {
        "age": "prehistoire",
        "famille": "apparence",
        "note": "Teintes des cheveux des personnages, décalées d'un niveau de bleu pour que le shader d'apparence "
                "les distingue du cuir (outils/pixellab/cles_apparence.py). Invisible à l'œil ; à n'employer nulle part ailleurs.",
        "couleurs": {"cheveu_%02d" % i: cle(t) for i, t in enumerate(teintes)},
        "assets": feuilles,
    }
    with open(os.path.join(RACINE, "data", "palettes", "apparence.json"), "w", encoding="utf-8") as f:
        json.dump(pal, f, ensure_ascii=False, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main()
