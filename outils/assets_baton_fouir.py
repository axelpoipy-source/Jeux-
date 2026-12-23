#!/usr/bin/env python3
"""Le bâton à fouir (demande d'Axel du 23/12 : un outil pour dégager le sol), dessiné par code faute de
crédit PixelLab : gros bâton écorcé, un peu tors, bout taillé en biseau clair.

Écrit sa pièce de la peau (props/atelier/baton_fouir_0.png et son miroir _1), dans les couleurs de la
palette PixelLab. Le reste en est tiré par les scripts communs :
  python3 outils/assets_baton_fouir.py && python3 outils/dessins_objets.py && python3 outils/outils_en_main.py
"""
import json, os, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.join(ICI, "pixellab")]
import palette_pl as pp  # noqa: E402
from dessins_objets import piece, ASSETS  # noqa: E402

N = 64
BOIS = [(38, 25, 24), (76, 43, 39), (99, 59, 34), (128, 84, 45), (141, 107, 68), (181, 156, 128)]
TAILLE = [(128, 84, 45), (189, 160, 106), (212, 193, 157), (226, 218, 191)]


def dessiner():
    rng = np.random.default_rng(23)
    y, x = np.mgrid[:N, :N] + 0.5
    # t : le long du bâton, du pommeau (bas à gauche) au biseau (haut à droite) ; u : en travers
    t = ((x - 6) + (58 - y)) / np.sqrt(2) / (52 * np.sqrt(2))
    u = ((x - 6) - (58 - y)) / np.sqrt(2) + 2.2 * np.sin(t * 5.2) - 0.7 * np.sin(t * 13)
    r = 3.9 + 0.5 * np.sin(t * 17) + 1.3 * np.exp(-((t - 0.03) / 0.05) ** 2) + 0.9 * np.exp(-((t - 0.42) / 0.035) ** 2)
    pointe = np.clip((t - 0.78) / 0.22, 0, 1)
    r = r * (1 - 0.72 * pointe)
    dedans = (np.abs(u) < r) & (t > -0.005) & (t < 1.0)
    # lumière en haut à gauche (u négatif), veines dans le sens du bois
    lum = 0.62 - 0.42 * u / np.maximum(r, 1) + 0.16 * np.sin(u * 2.6 + 3 * np.sin(t * 9)) + rng.normal(0, 0.05, (N, N))
    lum -= 0.35 * np.exp(-(((t - 0.42) / 0.02) ** 2 + ((u - 0.4) / 1.6) ** 2))       # un nœud
    im = np.zeros((N, N, 4), "uint8")
    b = np.array(BOIS)[np.clip(lum * 5.4, 0, 5).astype(int)]
    c = np.array(TAILLE)[np.clip(lum * 3.6 + 0.4, 0, 3).astype(int)]
    frais = t > 0.79 + 0.035 * np.sin(u * 1.7)                                       # le bois mis à nu
    im[..., :3] = np.where(frais[..., None], c, b)
    im[..., 3] = dedans * 255
    # contour sombre d'un pixel, à l'extérieur, comme les autres pièces
    p = np.pad(dedans, 1)
    voisin = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    bord = voisin & ~dedans
    im[bord] = (16, 5, 3, 255)
    im = Image.fromarray(im)
    return im.crop(im.getbbox())


def main():
    im = dessiner()
    rels = ["props/atelier/baton_fouir_%d.png" % i for i in (0, 1)]
    piece(im).save(os.path.join(ASSETS, rels[0]))
    piece(im.transpose(Image.FLIP_LEFT_RIGHT)).save(os.path.join(ASSETS, rels[1]))
    with open(pp.FICHIER, encoding="utf-8") as f:
        d = json.load(f)
    if not set(rels) <= set(d["assets"]):
        d["assets"] = sorted(set(d["assets"]) | set(rels))
        with open(pp.FICHIER, "w", encoding="utf-8") as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    print("bâton à fouir :", im.size)


if __name__ == "__main__":
    main()
