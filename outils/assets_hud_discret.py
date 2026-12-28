#!/usr/bin/env python3
"""Interface discrète de l'écran de jeu (demande d'Axel du 21/12 : « toutes les icônes refaites,
plus discrètes, qu'elles prennent moins de place » ; besoins « dans un truc plus naturel, des
réservoirs qui se vident, pas une barre de jeu d'arcade »).

- Barre du haut : petites icônes de 10 unités (20 pixels fins) sur un disque de cuir de 14 unités,
  au lieu des tuiles de cuir de 22 unités. Le tiroir de perles d'os n'existe plus (Axel, 28/12) ;
  son image ne sert plus qu'aux anciennes notes de mise à jour.
- Réservoirs des besoins : chaque besoin est un petit récipient (gourde, bol, cœur, lune ; feu de la
  tribu, panier de vivres) dessiné deux fois, vide et plein ; le jeu dessine le vide puis le plein
  coupé à la hauteur du niveau : le contenu baisse comme dans un vrai récipient.

Pixels fins, palette de la préhistoire, contour sombre ; l'orange vif seulement pour les flammes.
Usage : python3 outils/assets_hud_discret.py   (depuis la racine du projet)
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, sauver  # noqa: E402
from art_fin import Toile, VIDE  # noqa: E402


def _sauver(t, chemin, contour=True):
    if contour:
        t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


# ------------------------------------------------------------------ barre du haut
def agrandir(img):
    """Double une icône en arrondissant ses diagonales (Scale2x) : traits aussi fins que le reste,
    pas de gros pixels carrés."""
    w, h = img.size
    a = img.convert("RGBA").load()
    out = Image.new("RGBA", (w * 2, h * 2))
    o = out.load()

    def px(x, y):
        return a[x, y] if 0 <= x < w and 0 <= y < h else (0, 0, 0, 0)
    for y in range(h):
        for x in range(w):
            c, n, s, g, d = px(x, y), px(x, y - 1), px(x, y + 1), px(x - 1, y), px(x + 1, y)
            if n != s and g != d:
                e = (g if g == n else c, d if n == d else c, g if g == s else c, d if s == d else c)
            else:
                e = (c, c, c, c)
            o[2 * x, 2 * y], o[2 * x + 1, 2 * y], o[2 * x, 2 * y + 1], o[2 * x + 1, 2 * y + 1] = e
    return out


def pastille_grande(presse=False):
    """Le même disque pour le doigt : 52 pixels fins (26 unités)."""
    t = Toile(P, 52, 52)
    c = 25.5
    t.ellipse(c, c, 25, 25, "terre_1")
    t.ellipse(c, c, 22.5, 22.5, "terre_2" if presse else "nuit_2")
    t.ellipse(c - 1.5, c - 1.5, 19.5, 19.5, "terre_2" if presse else "terre_1")
    for k in range(28):
        a = k / 28 * 2 * math.pi
        t.ellipse(c + 23.6 * math.cos(a), c + 23.6 * math.sin(a), 1.1, 1.1, "sable_2" if k % 2 == 0 else "terre_3")
    _sauver(t, "ui/barre/grand/pastille%s.png" % ("_presse" if presse else ""))


def pastille(presse=False):
    """Disque de cuir sombre cerclé d'os clair : 28 pixels fins (14 unités). Le cercle clair le détache
    des feuillages sombres sur ordinateur (Axel, 24/12) ; la taille n'a pas changé."""
    t = Toile(P, 28, 28)
    c = 13.5
    t.ellipse(c, c, 13, 13, "sable_2")                       # cercle d'os, éclairé d'en haut à gauche
    for y in range(28):
        for x in range(28):
            if 11 <= math.hypot(x - c, y - c) <= 13 and x + y < 24:
                t.px(x, y, "ciel_4" if presse else "sable_3")
    t.ellipse(c, c, 11, 11, "terre_2" if presse else "nuit_2")
    t.ellipse(c - 0.5, c - 0.5, 9.8, 9.8, "terre_2" if presse else "terre_1")
    for k in range(8):                                        # huit entailles : le cercle est sculpté
        a = (k + 0.5) / 8 * 2 * math.pi
        t.px(c + 12.2 * math.cos(a), c + 12.2 * math.sin(a), "terre_3")
    _sauver(t, "ui/barre/pastille%s.png" % ("_presse" if presse else ""))


def ic_arbre(t):
    """Savoirs : une jeune pousse à trois branches, un bourgeon d'os au bout de chacune."""
    t.membre((10, 18), (10, 9), 1.4, 1.0, "terre_3")
    t.membre((10, 12), (5, 6), 1.0, 0.7, "terre_3")
    t.membre((10, 11), (15, 5), 1.0, 0.7, "terre_3")
    t.membre((10, 9), (10, 3), 0.9, 0.7, "terre_3")
    for (x, y) in ((5, 5), (15.5, 4.5), (10, 2.5)):
        t.ellipse(x, y, 2.2, 2.2, "vegetation_4")
        t.px(x - 0.5, y - 0.5, "sable_3")
    t.ellipse(10, 18.5, 4, 1.2, "terre_2")


def ic_fabriquer(t):
    """Fabriquer : un biface de silex taillé, ses facettes."""
    t.poly([(10, 1.5), (16, 9), (14, 17), (10, 19), (6, 17), (4, 9)], "pierre_1")
    t.poly([(10, 3), (14.5, 9), (12.5, 16), (10, 17.5), (7.5, 16), (5.5, 9)], "pierre_2")
    for (a, b) in (((10, 3), (8, 9)), ((8, 9), (10, 14)), ((10, 14), (12.5, 16)), ((14.5, 9), (11, 10))):
        t.ligne(a, b, "pierre_1")
    t.px(8, 5, "ciel_4")
    t.px(7, 7, "ciel_4")


def ic_sac(t):
    """Sac : une bourse de peau fermée d'un lacet."""
    t.ellipse(10, 13, 7.5, 6, "peau_2")
    t.ellipse(9.5, 12.5, 6, 4.5, "peau_3")
    t.poly([(6, 8), (14, 8), (12.5, 4), (7.5, 4)], "peau_3")
    t.rect(6, 7, 14, 8, "terre_2")
    t.membre((14, 7.5), (17, 11), 0.7, 0.6, "terre_2")
    t.ellipse(17, 11.5, 1.2, 1.2, "sable_3")
    t.px(7, 11, "peau_4")
    t.px(8, 10, "peau_4")


def ic_tribu(t):
    """Tribu : trois petits personnages, deux en retrait et un devant détouré, visages clairs."""
    def perso(x, y, peau, habit, liseré=False):
        if liseré:
            t.ellipse(x, y + 7, 3.6, 3.4, "nuit_1")
            t.ellipse(x, y, 3.0, 3.2, "nuit_1")
        t.ellipse(x, y + 7, 2.6, 2.6, habit)                   # épaules
        t.rect(x - 2.6, y + 7, x + 2.6, y + 10, habit)
        t.ellipse(x, y, 2.0, 2.2, peau)                        # visage
        t.rect(x - 2, y - 2.2, x + 2, y - 1.4, "nuit_2")       # cheveux
        t.px(x - 1, y, "terre_1")
        t.px(x + 1, y, "terre_1")
    perso(4, 5, "peau_3", "terre_2")
    perso(16, 5, "peau_3", "terre_2")
    perso(10, 8, "peau_4", "roux_3", True)


def etiquette():
    """Petit nom au survol : cuir sombre bordé d'une couture claire, 12 pixels fins découpés
    en 9 (marges de 4 pixels), pour un cartouche aussi petit que le mot."""
    t = Toile(P, 12, 12)
    t.rect(0, 1, 11, 10, "terre_1")
    t.rect(1, 0, 10, 11, "terre_1")
    t.rect(1, 1, 10, 10, "nuit_2")
    for k in range(2, 10, 2):
        for (x, y) in ((k, 2), (k, 9), (2, k), (9, k)):
            t.px(x, y, "terre_3")
    _sauver(t, "ui/barre/etiquette.png", contour=False)


def ic_camp(t):
    """Campement : une hutte de peaux conique et ses perches."""
    t.poly([(2, 18), (10, 3), (18, 18)], "peau_2")
    t.poly([(10, 3), (18, 18), (11, 18)], "peau_3")
    t.poly([(8, 18), (10, 11), (12, 18)], "nuit_2")
    t.ligne((8, 1), (11, 5), "terre_2")
    t.ligne((12, 1), (9, 5), "terre_2")
    t.rect(2, 18, 18, 18, "terre_2")


def ic_reglages(t):
    """Réglages : une petite roue de pierre crantée, cheville d'os au centre."""
    c = 9.5
    pts = []
    for k in range(40):
        a = k / 40 * 2 * math.pi
        r = 8.5 if (k // 3) % 2 == 0 else 6.5
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    t.poly(pts, "pierre_1")
    t.ellipse(c - 0.6, c - 0.6, 5.4, 5.4, "pierre_2")
    t.ellipse(c, c, 2.6, 2.6, "roche_ombre")
    t.membre((c - 3, c + 3), (c + 3, c - 3), 1.1, 0.9, "sable_3")


def ic_tiroir(t):
    """Tiroir : trois perles d'os enfilées sur un lien de cuir (ouvre les autres icônes)."""
    t.ligne((10, 1), (10, 19), "terre_2")
    for y in (4, 10, 16):
        t.ellipse(10, y, 2.8, 2.4, "sable_3")
        t.px(9, y - 1, "ciel_4")


def ic_manger(t):
    """Manger : un cuissot grillé."""
    t.membre((5, 16), (12, 8), 1.1, 1.1, "ciel_4")
    t.ellipse(4, 17, 1.8, 1.8, "ciel_4")
    t.ellipse(6, 18, 1.4, 1.4, "ciel_4")
    t.ellipse(12.5, 7.5, 5.5, 5, "fruit_1")
    t.ellipse(12, 7, 4, 3.5, "fruit_2")
    t.rect(10, 5, 12, 5, "ciel_3")


def ic_aide(t):
    """Aide et astuces : une bulle de peau claire, trois points d'ocre."""
    t.ellipse(10, 8.5, 8, 6.5, "sable_3")
    t.poly([(5, 13), (9, 13), (4, 18)], "sable_3")
    t.ellipse(10, 8, 6.5, 5, "ciel_4")
    for x in (6.5, 10, 13.5):
        t.ellipse(x, 8.5, 1.1, 1.1, "terre_2")


def ic_carte(t):
    """Carte du monde : une peau tendue dessinée d'une rivière et d'une croix d'ocre (pour le fil
    « carte du monde », qui peut la ranger dans la barre)."""
    t.poly([(2, 4), (8, 2), (12, 4), (18, 2), (18, 16), (12, 18), (8, 16), (2, 18)], "sable_2")
    t.poly([(8, 2), (12, 4), (12, 18), (8, 16)], "sable_3")
    t.ligne((3, 12), (7, 9), "eau_2")
    t.ligne((7, 9), (12, 11), "eau_2")
    t.ligne((12, 11), (17, 7), "eau_2")
    t.ligne((13, 13), (15, 15), "ocre_rouge_3")
    t.ligne((15, 13), (13, 15), "ocre_rouge_3")


def ic_livre(t):
    """Livre de recettes : des feuillets d'écorce cousus dans une couverture de peau, fermoir d'os."""
    t.poly([(3, 4), (16, 2), (17, 16), (4, 18)], "sable_3")          # tranche des pages
    t.poly([(2, 3), (14, 1), (15, 15), (3, 17)], "peau_2")           # couverture
    t.poly([(4, 4), (13, 3), (13.5, 14), (5, 15)], "peau_3")
    t.ligne((3, 3), (4, 17), "terre_2")                              # couture du dos
    for y in (5, 9, 13):
        t.px(3.5, y, "sable_3")
    t.ellipse(9, 9, 2.0, 3.6, "vegetation_4")                        # feuille gravée
    t.ligne((9, 6), (9, 12.5), "vegetation_2")
    t.rect(14, 8, 17, 10, "sable_2")                                  # fermoir


def ic_tri(t):
    """Que ramasser : un panier d'osier, un silex et une baie qui y tombent (tout, ou ce qu'on choisit)."""
    t.poly([(2, 10), (18, 10), (15.5, 18.5), (4.5, 18.5)], "terre_3")
    for x in (5, 8, 11, 14):
        t.ligne((x, 11), (x + (10 - x) * 0.15, 18), "terre_2")
    t.ligne((3, 14), (17, 14), "terre_2")
    t.rect(1, 9, 19, 10, "sable_2")                                   # bord tressé
    t.poly([(6, 1), (9, 4), (7, 7.5), (4, 5)], "pierre_2")            # silex
    t.px(6, 3, "ciel_4")
    t.ellipse(13.5, 4.5, 2.4, 2.4, "fruit_2")                         # baie
    t.px(13, 3.5, "ciel_4")


ICONES_BARRE = {
    "tri": ic_tri,
    "livre": ic_livre,
    "carte": ic_carte,
    "aide": ic_aide,
    "arbre": ic_arbre, "fabriquer": ic_fabriquer, "sac": ic_sac, "tribu": ic_tribu,
    "camp": ic_camp, "reglages": ic_reglages, "tiroir": ic_tiroir, "manger": ic_manger,
}


# ------------------------------------------------------------------ réservoirs des besoins
def _gourde(t, plein):
    """Eau : une gourde de peau à bouchon de bois ; le contenu (eau) se voit par la panse."""
    t.rect(10, 2, 13, 4, "terre_3")              # bouchon
    t.rect(9, 5, 14, 7, "peau_2")                # col
    t.ellipse(11.5, 15, 8.5, 8, "peau_2")        # panse
    t.ellipse(11.5, 15, 6.5, 6, "eau_2" if plein else "nuit_2")
    if plein:
        t.ellipse(10, 13, 3, 2.4, "eau_1")
        t.px(8, 12, "ciel_4")
        t.px(9, 11, "ciel_4")
    t.ligne((5, 8), (9, 6), "terre_2")           # lanière


def _bol(t, plein):
    """Nourriture : une jatte de terre cuite vue en coupe, profonde ; pleine, remplie de baies et
    de grains jusqu'au bord, vide, un creux sombre. Le niveau se lit comme celui de la gourde."""
    t.poly([(1, 5), (23, 5), (20, 20), (4, 20)], "terre_3")          # paroi
    t.rect(7, 21, 17, 22, "terre_2")                                  # pied
    t.poly([(3.5, 7), (20.5, 7), (18.5, 18), (5.5, 18)], "nuit_2")   # creux
    if plein:
        t.poly([(3.5, 7), (20.5, 7), (18.5, 18), (5.5, 18)], "vegetation_2")
        for (x, y, c) in ((6, 8, "fruit_2"), (10, 9, "fruit_1"), (14, 8, "fruit_2"), (18, 9, "sable_3"),
                          (8, 12, "sable_3"), (12, 12, "fruit_2"), (16, 12, "fruit_1"), (7, 16, "fruit_1"),
                          (11, 15, "sable_2"), (15, 16, "fruit_2"), (18.5, 13, "fruit_2")):
            t.ellipse(x, y, 1.6, 1.6, c)
            t.px(x - 0.6, y - 0.6, "ciel_4")
    t.rect(0, 4, 24, 5, "terre_4")                                    # lèvre
    t.ligne((2, 4), (22, 4), "sable_2")


def _coeur(t, plein):
    """Santé : un cœur ; plein, rouge vif, vide, une coque sombre cerclée."""
    def forme(dx, r, nom):
        t.ellipse(7.5 + dx, 8.5, r, r, nom)
        t.ellipse(16.5 - dx, 8.5, r, r, nom)
        t.poly([(2.5 + dx * 1.6, 10), (21.5 - dx * 1.6, 10), (12, 21 - dx * 1.5)], nom)
    forme(0, 5.2, "fruit_1")
    forme(1.2, 3.8, "fruit_2" if plein else "nuit_2")
    if plein:
        t.rect(6, 6, 7, 6, "ciel_4")
        t.px(5, 7, "ciel_4")


def _lune(t, plein):
    """Sommeil : une lune ronde ; pleine, claire et reposée, vide, éteinte."""
    t.ellipse(12, 12, 9.5, 9.5, "lointain_1")
    t.ellipse(12, 12, 8, 8, "ciel_4" if plein else "nuit_2")
    if plein:
        for (x, y, r) in ((9, 9, 1.6), (15, 14, 2), (10, 16, 1.2)):
            t.ellipse(x, y, r, r, "lointain_3")
        t.px(8, 6, "sable_3")
    else:
        t.ellipse(15, 9, 5, 5, "nuit_1")


def _foyer(t, plein):
    """État de la tribu : une grande pierre de foyer creusée, cerclée d'os ; pleine, des braises
    rouges qui affleurent (un liquide plat se coupe bien, des flammes coupées non)."""
    t.ellipse(12, 13, 10.5, 9.5, "sable_2")                  # cercle d'os
    for k in range(10):
        a = k / 10 * 2 * math.pi
        t.px(12 + 10 * math.cos(a), 13 + 9 * math.sin(a), "sable_3")
    t.ellipse(12, 13, 8.5, 7.5, "pierre_1")
    t.ellipse(12, 13.5, 7, 6, "ocre_rouge_2" if plein else "nuit_2")
    if plein:
        for (x, y) in ((9, 11), (14, 12), (11, 15), (15, 16), (8, 15)):
            t.ellipse(x, y, 1.4, 1.1, "ocre_rouge_4")
        t.px(10, 10, "sable_3")


def _panier(t, plein):
    """Vivres de la tribu : un grand panier de vannerie vu en coupe ; plein jusqu'au bord de baies,
    de grains et de viande, vide, un creux sombre (même lecture que la jatte et la gourde)."""
    t.poly([(1, 4), (23, 4), (20, 21), (4, 21)], "terre_3")          # vannerie
    for k in range(6):
        t.ligne((3 + k * 3.6, 5), (5 + k * 2.8, 20), "terre_2")
    t.poly([(4, 6.5), (20, 6.5), (18, 18.5), (6, 18.5)], "nuit_2")   # creux
    if plein:
        t.poly([(4, 6.5), (20, 6.5), (18, 18.5), (6, 18.5)], "fruit_1")
        for (x, y, c) in ((7, 8, "fruit_2"), (11, 8, "sable_3"), (15, 8, "fruit_2"), (18, 9, "sable_2"),
                          (9, 12, "fruit_2"), (13, 12, "sable_2"), (16.5, 13, "fruit_2"), (8, 16, "sable_3"),
                          (12, 16, "fruit_2"), (15.5, 16.5, "sable_3")):
            t.ellipse(x, y, 1.6, 1.6, c)
            t.px(x - 0.6, y - 0.6, "ciel_4")
    t.rect(0, 3, 24, 4, "terre_4")                                    # bord tressé
    for x in range(1, 24, 3):
        t.px(x, 3, "sable_2")


RESERVOIRS = {
    "eau": _gourde, "nourriture": _bol, "sante": _coeur, "sommeil": _lune,
    "tribu": _foyer, "vivres": _panier,
}


def main():
    pastille()
    pastille(True)
    pastille_grande()
    pastille_grande(True)
    etiquette()
    for nom, f in ICONES_BARRE.items():
        t = Toile(P, 20, 20)
        f(t)
        _sauver(t, "ui/barre/%s.png" % nom)
        grande = agrandir(t.img)
        grande.info["fine"] = True
        sauver(grande, "ui/barre/grand/%s.png" % nom)
    for nom, f in RESERVOIRS.items():
        for plein in (False, True):
            t = Toile(P, 24, 24)
            f(t, plein)
            _sauver(t, "ui/reservoir/%s_%s.png" % (nom, "plein" if plein else "vide"))
            grande = agrandir(t.img)      # au doigt, deux fois plus grand
            grande.info["fine"] = True
            sauver(grande, "ui/reservoir/grand/%s_%s.png" % (nom, "plein" if plein else "vide"))
    # le ressenti et le temps qu'il fait, dessinés ailleurs, à la même taille que les réservoirs
    for nom in ("ressenti_chaleur", "ressenti_froid", "ressenti_rechauffe", "temps_nuageux", "temps_pluie",
                "temps_orage", "temps_brouillard", "temps_neige"):
        grande = agrandir(Image.open(os.path.join(ASSETS, "ui", nom + ".png")))
        grande.info["fine"] = True
        sauver(grande, "ui/grand/%s.png" % nom)


if __name__ == "__main__":
    main()
