"""Le seau de bois cerclé (Axel, 24/12 : un seau par villageois pour éteindre un incendie).

- props/atelier/seau_0.png et _1.png : la pièce posée sur la peau, d'où outils/dessins_objets.py tire le livre,
  le sac et l'icône (à relancer ensuite) ;
- sprites/outils_main/seau_plein.png et seau_vide.png : le seau tenu par l'anse, une case par angle
  (data/outils_en_main.json « objets_tenus », 90 degrés : il pend).

Usage : python3 outils/assets_seau.py
"""
import json, math, os
import numpy as np
from PIL import Image
from assets_vetements import ASSETS, PALETTE, Dessin, piece

ANGLES = 32
CASE = 44


def seau(plein):
    d = Dessin(76, 92, 7)
    d.peindre(d.corde([(14, 36), (18, 14), (38, 5), (58, 14), (62, 36)], 3.0), "osier", 2, 0.15 * np.sin((d.x + d.y) * 1.5), 0.05)
    corps = d.forme([(12, 34), (64, 34), (57, 84), (38, 88), (19, 84)], False)
    cx = 38
    lame = (d.x - cx) / (1.18 - d.y * 0.004)
    d.peindre(corps, "paille", 20, np.where(np.abs(lame % 9.0 - 4.5) < 0.6, -0.26, 0) + 0.03 * np.sin(d.y * 0.7 + lame), -0.10)
    for y in (46, 72):
        b = corps & (np.abs(d.y - 0.006 * (cx + 26 - d.x) * (d.x - cx + 26) - y) < 3.0)
        d.peindre(b, "bronze", 3, 0, 0.0)
    d.peindre(d.rond(cx, 34, 27, 8), "paille", 2.5, 0, 0.10)
    d.peindre(d.rond(cx, 34.5, 22.5, 5.4), "cuir_sombre", 5, 0, -0.25)
    if plein:
        x, y = d.x - cx, d.y - 35
        eau = (x / 21.5) ** 2 + (y / 4.6) ** 2 < 1
        d.points([(a, b) for b, a in zip(*np.where(eau))], "4f8a9e")
        d.points([(a, b) for b, a in zip(*np.where(eau & (np.sin(d.x * 0.35 + d.y * 1.9) > 0.72)))], "a9d3d8")
    return d.fini()


TEINTES = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in (c.lstrip("#") for c in json.load(open(PALETTE, encoding="utf-8"))["couleurs"].values())])


def teinter(a):
    """Réduire mélange les couleurs : chacune revient à la plus proche de la palette."""
    m = a[..., 3] > 0
    c = a[m][:, None, :3].astype(int)
    a[m, :3] = TEINTES[((c - TEINTES[None]) ** 2).sum(-1).argmin(1)]
    return a


def bande(plein):
    im = seau(plein)
    k = 23 / im.height
    grand = im.resize((round(im.width * k) * 8, 23 * 8), Image.NEAREST if k > 1 else Image.BOX)
    out = Image.new("RGBA", (CASE * ANGLES, CASE))
    for i in range(ANGLES):
        c = Image.new("RGBA", (CASE * 8, CASE * 8))
        c.alpha_composite(grand, (CASE * 4 - grand.width // 2, CASE * 4 - 8))
        c = c.rotate(-(360 / ANGLES * i - 90), Image.NEAREST)
        a = np.array(c.resize((CASE, CASE), Image.BOX))
        a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
        a[a[..., 3] == 0] = 0
        o = a[..., 3] > 0                                        # un liseré sombre : il se détache de l'habit
        bord = ~o & (np.roll(o, 1, 0) | np.roll(o, -1, 0) | np.roll(o, 1, 1) | np.roll(o, -1, 1))
        a[bord] = (0, 0, 0, 255)
        a = teinter(a)
        out.paste(Image.fromarray(a), (i * CASE, 0))
    return out


if __name__ == "__main__":
    faits = []
    im = seau(False)
    for k, v in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
        faits.append("props/atelier/seau_%d.png" % k)
        piece(v).save(os.path.join(ASSETS, faits[-1]))
    for nom, plein in (("plein", True), ("vide", False)):
        faits.append("sprites/outils_main/seau_%s.png" % nom)
        bande(plein).save(os.path.join(ASSETS, faits[-1]))
    faits += ["ui/ressources/seau.png", "ui/objets/seau.png", "ui/objets/sac/seau.png"]
    p = json.load(open(PALETTE, encoding="utf-8"))
    p["assets"] = sorted(set(p["assets"]) | set(faits))
    with open(PALETTE, "w", encoding="utf-8") as s:
        json.dump(p, s, ensure_ascii=False, indent=2)
        s.write("\n")
