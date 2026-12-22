#!/usr/bin/env python3
"""Les trois boutons de l'atelier (demande d'Axel du 22/12 : le logo « fabriquer » ne se comprenait pas).

- fabriquer : un poing serré sur le percuteur frappe un silex, des éclats volent ;
- reprendre : une flèche ramène les pièces dans le sac ;
- livre : le livre de recettes ouvert, pages dessinées.
Chaque dessin existe en grand pour les boutons (ui/atelier/bouton_*.png, 40 x 32 pixels fins) et en petit
(ui/icone_*.png, 24 x 24) partout ailleurs dans le jeu. Le silex et le percuteur sont ceux de PixelLab.

Usage : python3 outils/assets_boutons_atelier.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "pixellab"))
import palette_pl as pp  # noqa: E402

UI = os.path.normpath(os.path.join(ICI, "..", "assets", "ui"))
K = 8                                    # on dessine 8 fois plus grand, puis on réduit au pixel
CONTOUR = (27, 26, 36, 255)
PEAU = [(94, 58, 44), (133, 86, 63), (168, 118, 86), (201, 154, 119)]
CREME = [(156, 122, 78), (200, 164, 104), (232, 216, 192)]


class Toile:
    def __init__(self, l, h):
        self.l, self.h = l, h
        self.im = Image.new("RGBA", (l, h), (0, 0, 0, 0))

    def forme(self, trace, contour=True):
        """trace(dessin, echelle) dessine en grand ; la forme réduite est cernée puis posée par-dessus le reste."""
        g = Image.new("RGBA", (self.l * K, self.h * K), (0, 0, 0, 0))
        trace(ImageDraw.Draw(g))
        self.poser(pp.reduire(g, 1 / K), contour)

    def poser(self, im, contour=True):
        a = np.asarray(im).copy()
        plein = a[..., 3] > 120
        a[..., 3] = np.where(plein, 255, 0)
        if contour:
            p = np.pad(plein, 1)
            bord = (p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]) & ~plein
            a[bord] = CONTOUR
        self.im.alpha_composite(Image.fromarray(a, "RGBA"))

    def objet(self, nom, cote, x, y, tourne=0):
        o = Image.open(os.path.join(UI, "objets", nom + ".png")).convert("RGBA")
        if tourne:
            o = o.rotate(tourne, Image.BICUBIC, expand=True)
            o = o.crop(o.getbbox())
        o = pp.reduire(o, cote / max(o.size))
        c = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        c.paste(o, (x, y))
        self.poser(c)


def P(*pts):
    return [(x * K, y * K) for x, y in pts]


def rond(d, x, y, rx, ry, c):
    d.ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], fill=c)


def boudin(d, x0, y0, x1, y1, r, c):
    d.line(P((x0, y0), (x1, y1)), fill=c, width=int(2 * r * K))
    rond(d, x0, y0, r, r, c)
    rond(d, x1, y1, r, r, c)


def fabriquer(l, h):
    s = min(h / 32, l / 40)                                        # tout est décrit pour 40 x 32
    dx, dy = (l - 40 * s) / 2, (h - 32 * s) / 2
    t = Toile(l, h)

    def q(x, y):
        return x * s + dx, y * s + dy
    # avant-bras qui descend du coin haut droit
    def bras(d):
        boudin(d, *q(41, -1), *q(31, 8), 4.6 * s, PEAU[1])
        boudin(d, *q(40, -3), *q(29.5, 6.5), 2.6 * s, PEAU[2])
    t.forme(bras)
    x, y = q(12.5, 6)
    t.objet("percuteur", 16 * s, round(x), round(y))
    # poing : le dos de la main, puis quatre doigts repliés sur la pierre et le pouce
    def paume(d):
        rond(d, *q(29, 9.5), 5.4 * s, 5.4 * s, PEAU[2])
        rond(d, *q(28.2, 8.2), 3.4 * s, 3.2 * s, PEAU[3])
    t.forme(paume)
    if s > .9:
        for i, (x0, y0, x1, y1) in enumerate([(26, 5.2, 19.5, 6), (27, 8.8, 19.8, 9.8), (27.6, 12.4, 21, 13.4), (28, 15.6, 23, 16.6)]):
            def doigt(d):
                boudin(d, *q(x0, y0), *q(x1, y1), 1.75 * s, PEAU[2])
                boudin(d, *q(x0, y0 - .7), *q(x1 + .5, y1 - .7), .8 * s, PEAU[3])
            t.forme(doigt)
    else:
        for (x0, y0, x1, y1) in [(27, 6, 19.5, 7), (28, 12, 21, 13.5)]:
            t.forme(lambda d: boudin(d, *q(x0, y0), *q(x1, y1), 2.3 * s, PEAU[3]))
    x, y = q(2, 16.5)
    t.objet("silex", 18 * s, round(x), round(y))
    # le choc : éclats clairs et traits qui jaillissent du point de frappe
    d = ImageDraw.Draw(t.im)
    cx, cy = q(10.5, 16)
    for a, r0, r1 in ((190, 4, 8), (225, 5, 10), (262, 5, 10)) if s > .9 else ((200, 3, 5), (245, 3, 6)):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        d.line([(cx + ca * r0, cy + sa * r0), (cx + ca * r1, cy + sa * r1)], fill=CREME[2] + (255,), width=1)
    if s > .9:
        for ex, ey in ((25, 24), (29, 21), (31, 27)):
            t.forme(lambda g: g.polygon(P((ex - 1.6, ey + 1), (ex, ey - 1.6), (ex + 2, ey + .4)), fill=(168, 163, 154)))
    return t.im


def rendre(l, h):
    s = min(h / 32, l / 40)
    dx, dy = (l - 40 * s) / 2, (h - 32 * s) / 2
    t = Toile(l, h)

    def q(x, y):
        return x * s + dx, y * s + dy
    R = pp._rgb
    c0, c1, c2, c3 = R("553423"), R("7a4b2f"), R("9c6740"), R("bd8c5e")
    # sac de cuir ouvert, à gauche
    def sac(d):
        d.polygon(P(q(3, 17), q(24, 17), q(26, 25), q(23, 30), q(4, 30), q(1, 25)), fill=c1)
        d.polygon(P(q(4, 18), q(16, 18), q(15, 28), q(5, 28), q(3, 25)), fill=c2)
        d.polygon(P(q(5, 19), q(9, 19), q(8, 26), q(5, 26)), fill=c3)
    t.forme(sac)
    def bouche(d):
        rond(d, *q(13.5, 17), 11 * s, 3.4 * s, c3)
        rond(d, *q(13.5, 17.2), 8.8 * s, 2.0 * s, R("33231b"))
    t.forme(bouche)
    if s > .9:                                                     # couture et lien
        d = ImageDraw.Draw(t.im)
        for i in range(6):
            x, y = q(4 + i * 3.6, 23.5)
            d.line([(x, y), (x + 1, y)], fill=R("e2c993") + (255,))
    # flèche épaisse, en arc, qui plonge dans le sac
    def fleche(d):
        pts = [q(26.5 + 11 * math.cos(a), 13.5 + 10 * math.sin(a)) for a in np.linspace(math.radians(40), math.radians(-180), 40)]
        d.line(P(*pts), fill=CREME[2], width=int(4.4 * s * K), joint="curve")
        rond(d, *pts[0], 2.2 * s, 2.2 * s, CREME[2])
        d.polygon(P(q(9.2, 11.5), q(21.8, 11.5), q(15.5, 19.5)), fill=CREME[2])
    t.forme(fleche)
    return t.im


def livre(l, h):
    s = min(h / 32, l / 40)
    dx, dy = (l - 40 * s) / 2, (h - 32 * s) / 2
    t = Toile(l, h)

    def q(x, y):
        return x * s + dx, y * s + dy
    R = pp._rgb
    # couverture de cuir, puis deux pages bombées
    t.forme(lambda d: d.polygon(P(q(1, 6), q(39, 6), q(39, 29), q(22, 29), q(20, 31), q(18, 29), q(1, 29)), fill=R("7a4b2f")))

    def page(sens):
        def f(d):
            haut = [q(20 + sens * u * 17, 5 - 2.6 * math.sin(math.pi * u ** .7)) for u in np.linspace(0, 1, 16)]
            bas = [q(20 + sens * u * 17, 27 - 2.6 * math.sin(math.pi * u ** .7)) for u in np.linspace(1, 0, 16)]
            d.polygon(P(*(haut + bas)), fill=R("e2c993"))
            d.polygon(P(q(20, 5), q(20 + sens * 3.4, 3.6), q(20 + sens * 3.4, 25.6), q(20, 27)), fill=R("c8a468"))
        return f
    t.forme(page(-1))
    t.forme(page(1))
    d = ImageDraw.Draw(t.im)
    encre, rouge = R("6b4f36") + (255,), R("9a2430") + (255,)
    if s > .9:
        # à gauche un biface dessiné, à droite les lignes de la recette
        d.polygon([q(9.5, 7), q(13, 13), q(11.5, 18), q(7.5, 18), q(6, 13)], outline=encre, fill=R("a8a39a") + (255,))
        d.line([q(9.5, 8), q(9, 17)], fill=R("56534f") + (255,))
        d.line([q(5, 21.5), q(14, 21.5)], fill=encre)
        for y, x1 in ((7, 34), (10, 32), (13, 34), (16, 30), (19, 33), (22, 29)):
            d.line([q(25, y), q(x1, y)], fill=rouge if y == 7 else encre)
    else:
        for y in (7, 11, 15, 19):
            for x0, x1 in ((6, 14), (25, 34)):
                d.line([q(x0, y), q(x1, y)], fill=encre)
    return t.im


def main():
    for nom, f in (("fabriquer", fabriquer), ("rendre", rendre), ("livre", livre)):
        pp.quantifier(f(40, 32)).save(os.path.join(UI, "atelier/bouton_%s.png" % nom))
        pp.quantifier(f(24, 24)).save(os.path.join(UI, "icone_%s.png" % nom))


if __name__ == "__main__":
    main()
