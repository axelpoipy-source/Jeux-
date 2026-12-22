#!/usr/bin/env python3
"""Dessins du guide du début de partie, « la Main des Anciens » (demande d'Axel du 20/12 : un tuto
qui guide le joueur pas à pas dans les premières technologies, avec des objectifs et un guide).

- ui/guide/main.png : le visage du guide, une main négative soufflée à l'ocre rouge sur une paroi,
  comme celles des grottes ornées (le motif de l'arbre des savoirs, en petit et en couleur) ;
- ui/guide/fleche.png : la flèche d'ocre qui flotte au-dessus de la chose à faire ;
- ui/guide/coche.png : la coche d'ocre d'un objectif atteint ;
- ui/trop_loin.png : des pas et une flèche, ancien signe « trop loin », remplacé par une phrase (22/12) ; ne sert plus qu'à
  l'ancienne note de mise à jour qui l'annonçait.

Pixels fins, palette de la préhistoire, contour sombre ; pas d'orange vif (réservé au feu).
Usage : python3 outils/assets_guide.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def fin(t, chemin, contour=True):
    if contour:
        t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def _bruit(x, y):
    """Bruit stable (pas d'aléatoire) pour le grain de la paroi et le souffle d'ocre."""
    v = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
    return v - math.floor(v)


def _main(cx, cy, k):
    """Silhouette de main ouverte : (centre, rayon) des cercles qui la composent, doigts écartés."""
    pts = []
    # paume
    for dx, dy, r in ((0, 2, 3.8), (-1.3, 4, 3.3), (1.3, 4, 3.3), (0, 0, 3.4)):
        pts.append((cx + dx * k, cy + dy * k, r * k))
    # doigts : angle depuis la verticale (vers la droite > 0), longueur
    for ang, long, base in ((-62, 6.0, (-3.4, 2.5)), (-30, 7.6, (-2.4, -1.6)), (-8, 8.6, (-0.6, -2.4)),
                            (14, 8.0, (1.4, -2.1)), (36, 6.4, (3.0, -0.8))):
        a = math.radians(ang)
        bx, by = cx + base[0] * k, cy + base[1] * k
        n = 8
        for i in range(n + 1):
            t = i / n
            pts.append((bx + math.sin(a) * long * t * k, by - math.cos(a) * long * t * k, (1.15 - 0.2 * t) * k))
    return pts


def _dans(pts, x, y):
    return any((x - px) ** 2 + (y - py) ** 2 <= r * r for px, py, r in pts)


def ic_main(t):
    """Paroi ronde, main négative : l'ocre soufflé autour de la main laisse la paroi nue dessous."""
    w = t.img.width
    c = (w - 1) / 2
    R = c - 0.6
    main = _main(c, c + 1.6, 0.95)
    for y in range(w):
        for x in range(w):
            d = math.hypot(x - c, y - c)
            if d > R:
                continue
            g = _bruit(x, y)
            # paroi de calcaire : claire au centre, plus sombre au bord, grain
            fond = "pierre_2" if d < R - 2.2 else "gris_4"
            if g < 0.18:
                fond = "gris_4" if fond == "pierre_2" else "gris_3"
            t.px(x, y, fond)
            if _dans(main, x, y):
                continue
            # souffle d'ocre : dense contre la main, s'éclaircit vers le bord
            pres = min(math.hypot(x - px, y - py) - r for px, py, r in main)
            densite = 1.0 if pres < 1.6 else max(0.0, 1.0 - (pres - 1.6) / 4.5)
            if g < densite:
                t.px(x, y, "ocre_rouge_3" if g < densite * 0.55 else "ocre_rouge_2")
    # bord de la paroi
    for a in range(0, 360, 3):
        x = c + math.cos(math.radians(a)) * (R + 0.3)
        y = c + math.sin(math.radians(a)) * (R + 0.3)
        t.px(x, y, "roche_ombre")


def ic_fleche(t):
    """Flèche d'ocre pointée vers le bas, comme peinte au doigt : hampe épaisse, pointe large."""
    w = t.img.width
    c = (w - 1) / 2
    t.membre((c, 1.5), (c, 10.5), 2.6, 2.3, "ocre_rouge_2")
    t.poly([(1, 9), (w - 2, 9), (c, t.img.height - 2)], "ocre_rouge_2")
    # lumière à gauche, ombre à droite
    t.membre((c - 1, 2), (c - 1, 10), 0.8, 0.8, "ocre_rouge_4")
    t.ligne((2.5, 10), (c - 0.5, t.img.height - 4), "ocre_rouge_3")
    t.ligne((c + 1.5, 2), (c + 1.5, 9), "ocre_rouge_1")
    t.ligne((c + 1.5, t.img.height - 4), (w - 3, 10), "ocre_rouge_1")


def ic_coche(t):
    """Coche d'ocre : un trait court puis un long, d'un geste."""
    t.membre((3, 10), (7.5, 15), 1.8, 1.6, "ocre_rouge_3")
    t.membre((7.5, 15), (16, 3.5), 1.6, 1.2, "ocre_rouge_3")
    t.membre((3, 9.5), (7.5, 14), 0.6, 0.6, "ocre_rouge_4")
    t.membre((7.5, 14), (15.5, 3.5), 0.6, 0.5, "ocre_rouge_4")


def ic_trop_loin(t):
    """Trop loin : des pas à faire. Deux empreintes montent en biais, une flèche d'ocre les prolonge."""
    def pied(x, y, s):
        t.ellipse(x, y, 2.1, 3.0, "sable_3")
        t.ellipse(x - s * 0.4, y + 4.4, 1.6, 1.5, "sable_3")
        for k, (dx, dy) in enumerate(((-2.0, -3.4), (0.0, -4.4), (2.0, -3.4))):
            t.rect(x + dx - 0.4, y + dy - 0.4, x + dx + 0.4, y + dy + 0.4, "sable_3")
    pied(5, 20, 1)
    pied(12, 13, -1)
    t.membre((17, 13), (22, 8), 1.5, 1.5, "ocre_rouge_3")
    t.poly([(17.5, 4), (26, 3), (25, 11.5)], "ocre_rouge_3")
    t.ligne((18.5, 4.5), (25, 3.8), "ocre_rouge_4")


def tout():
    for chemin, dessin, w, h, contour in (("ui/guide/main.png", ic_main, 24, 24, True),
                                          ("ui/guide/fleche.png", ic_fleche, 16, 20, True),
                                          ("ui/guide/coche.png", ic_coche, 20, 20, True),
                                          ("ui/trop_loin.png", ic_trop_loin, 28, 28, True)):
        t = Toile(P, w, h)
        dessin(t)
        fin(t, chemin, contour)


if __name__ == "__main__":
    tout()
    print("Dessins du guide : ui/guide/")
