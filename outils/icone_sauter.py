"""L'icône du bouton « sauter » (version 3D) : une silhouette en plein bond, deux traits d'élan sous elle.
Écrit assets/ui/icone_sauter.png et sa version lisse. python3 outils/icone_sauter.py"""
import os
from PIL import Image, ImageDraw
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets")
S = 32                                   # finesse du tracé : 16 unités de côté
PEAU, OMBRE, ELAN = (232, 217, 192, 255), (200, 168, 160, 255), (240, 232, 216, 235)
im = Image.new("RGBA", (16 * S, 16 * S))
d = ImageDraw.Draw(im)


def membre(pts, l, c):
    p = [(x * S, y * S) for x, y in pts]
    d.line(p, fill=c, width=int(l * S), joint="curve")
    for x, y in p:
        r = l * S / 2
        d.ellipse((x - r, y - r, x + r, y + r), fill=c)


membre([(6.9, 8.4), (4.6, 9.6), (2.4, 9.0)], 1.5, OMBRE)          # jambe arrière, tendue
membre([(7.9, 4.9), (5.6, 5.6), (4.3, 4.3)], 1.15, OMBRE)         # bras arrière
membre([(8.2, 5.0), (7.2, 8.2)], 2.5, PEAU)                       # torse
membre([(7.4, 8.4), (10.2, 8.5), (10.9, 11.0)], 1.6, PEAU)        # jambe avant, repliée
membre([(8.5, 4.7), (11.0, 4.9), (12.6, 3.3)], 1.2, PEAU)         # bras avant, levé
d.ellipse((8.1 * S, 0.9 * S, 11.0 * S, 3.8 * S), fill=PEAU)
for x0, x1, y in ((4.0, 12.0, 14.4), (6.2, 9.8, 12.9)):
    membre([(x0, y), (x1, y)], 0.7, ELAN)
petite = im.resize((32, 32), Image.LANCZOS)
petite.putalpha(petite.getchannel("A").point(lambda a: 255 if a > 110 else 0))
import json                                                        # noqa: E402 (les teintes de l'âge seulement)
P = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in json.load(open(A + "/../data/palettes/prehistoire.json"))["couleurs"].values()]
px = petite.load()
for x in range(32):
    for y in range(32):
        if px[x, y][3]:
            px[x, y] = min(P, key=lambda c: sum((a - b) ** 2 for a, b in zip(c, px[x, y]))) + (255,)
        else:
            px[x, y] = (0, 0, 0, 0)
petite.save(A + "/ui/icone_sauter.png")
im.resize((64, 64), Image.LANCZOS).save(A + "/lisse/ui/icone_sauter.lisse", "WEBP", lossless=True)
