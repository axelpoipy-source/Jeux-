#!/usr/bin/env python3
"""Prospection de l'étain dans les torrents (demande d'Axel du 20/12).

- Bancs de graviers d'un torrent de montagne, vus de dessus (3/4) : une langue de sable mouillé
  au bord du courant, couverte de galets roulés (granite gris et rosé, quartz blanc). Une feuille
  par dessin (trois dessins, jamais deux bancs pareils) : une ligne par veine (stérile, cassitérite
  pauvre, cassitérite riche, mêmes noms que data/objets/minage.json), une colonne par étape
  d'épuisement (le banc se creuse de cuvettes lavées, les galets écartés s'amassent sur le côté).
  Les grains de cassitérite sont noirs, lourds, à reflet gras : discrets, mais on les voit.
- Icône de la batée (écuelle de bois large et plate, du gravier au fond).

Couleurs de la palette de la préhistoire uniquement. Dessiné directement en pixels fins.
Sortie : assets/sprites/carte/graviers_etain_<n>.png, assets/ui/ressources/batee.png.

Usage : python3 outils/assets_prospection.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, nouvelle_fine, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402

W, H = 48, 28                      # cadre en unités du monde (data : « cadre »)
VEINES = ["sterile", "cassiterite_pauvre", "cassiterite_riche"]
ETAPES = 4
GRAINS = {"sterile": 0, "cassiterite_pauvre": 7, "cassiterite_riche": 16}

# galets : (clair, moyen, ombre) — granite gris, granite rosé, quartz, schiste sombre
GALETS = [("gris_5", "gris_4", "gris_2"), ("peau_5", "pierre_2", "pierre_1"),
          ("ciel_4", "gris_5", "gris_3"), ("gris_4", "gris_3", "roche_ombre"),
          ("sable_3", "pierre_2", "gris_3")]


def dans_banc(x, y, w, h, forme):
    """Distance normalisée (< 1 : dans le banc) d'un point à la langue de graviers, bord ondulé."""
    cx, cy = w / 2.0, h * 0.52
    a = math.atan2(y - cy, x - cx)
    r = 1.0 + 0.10 * math.sin(a * 3 + forme[0]) + 0.06 * math.sin(a * 5 + forme[1])
    dx = (x - cx) / (w * 0.47 * r)
    dy = (y - cy) / (h * 0.40 * r)
    return math.sqrt(dx * dx + dy * dy)


def dessiner_cellule(img, ox, oy, rng_base, forme, galets, veine, etape):
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(rng_base)
    # sable mouillé : plus sombre côté courant (en haut, l'eau est derrière le banc), plus clair et
    # sec vers l'avant ; ombre portée au pied
    for y in range(h):
        for x in range(w):
            d = dans_banc(x, y, w, h, forme)
            if d >= 1.0:
                # ombre douce sous le bord avant
                if d < 1.12 and y > h * 0.55 and (x + y) % 2 == 0:
                    img.putpixel((ox + x, oy + y), P["terre_1"])
                continue
            haut = y < h * 0.52 - (h * 0.18) * math.cos((x / w - 0.5) * math.pi)
            if d > 0.95:
                c = "terre_2" if haut else ("sable_1" if y > h * 0.5 else "terre_3")
            elif haut:
                c = "terre_3" if rng.random() < 0.7 else "sable_1"
            else:
                r = rng.random()
                c = "sable_2" if r < 0.55 else ("sable_1" if r < 0.8 else "sable_3")
            img.putpixel((ox + x, oy + y), P[c])
    # cuvettes lavées (une de plus à chaque étape) : sable gorgé d'eau, bord relevé
    creux = []
    rc = random.Random(rng_base + 77)
    for k in range(etape):
        for _ in range(30):
            cx, cy = rc.uniform(w * 0.2, w * 0.8), rc.uniform(h * 0.35, h * 0.75)
            if dans_banc(cx, cy, w, h, forme) < 0.7 and all(math.hypot(cx - a, cy - b) > 16 for a, b, _r in creux):
                creux.append((cx, cy, rc.uniform(6.5, 9.0)))
                break
    for cx, cy, r in creux:
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r * 1.4), int(cx + r * 1.4) + 1):
                dd = math.hypot((x - cx) / 1.4, y - cy) / r
                if dd < 1.0 and 0 <= x < w and 0 <= y < h:
                    c = "eau_1" if dd < 0.45 else ("terre_2" if dd < 0.75 else ("terre_3" if y < cy else "sable_3"))
                    img.putpixel((ox + x, oy + y), P[c])
    # galets : moins nombreux à mesure qu'on lave (écartés en tas sur le côté gauche)
    reste = [g for i, g in enumerate(galets) if i % (ETAPES + 1) >= etape or i % 3 == 0]
    tas = [g for i, g in enumerate(galets) if not (i % (ETAPES + 1) >= etape or i % 3 == 0)]
    for k, (gx, gy, gr, teinte) in enumerate(tas):
        a = k * 2.3
        reste.append((w * 0.13 + math.cos(a) * 5, h * 0.62 + math.sin(a) * 3 - k * 0.6, gr * 0.85, teinte))
    reste.sort(key=lambda g: g[1])
    for gx, gy, gr, teinte in reste:
        if any(math.hypot(gx - a, gy - b) < r for a, b, r in creux):
            continue
        clair, moyen, ombre = GALETS[teinte]
        for y in range(int(gy - gr), int(gy + gr) + 2):
            for x in range(int(gx - gr * 1.3), int(gx + gr * 1.3) + 2):
                dx, dy = (x - gx) / (gr * 1.3), (y - gy) / gr
                dd = dx * dx + dy * dy
                if not (0 <= x < w and 0 <= y < h):
                    continue
                if dd < 1.0:
                    c = clair if dx + dy < -0.55 else (moyen if dx + dy < 0.45 else ombre)
                    img.putpixel((ox + x, oy + y), P[c])
                elif dd < 1.45 and dy > 0.3:
                    img.putpixel((ox + x, oy + y), P["terre_1"])
    # grains de cassitérite : noirs, lourds, au fond des creux et entre les galets ; un reflet gras
    n = GRAINS[veine]
    rg = random.Random(rng_base + 991)
    poses = 0
    for _ in range(n * 20):
        if poses >= n:
            break
        x, y = rg.uniform(w * 0.12, w * 0.88), rg.uniform(h * 0.3, h * 0.82)
        if dans_banc(x, y, w, h, forme) > 0.82:
            continue
        x, y = int(x), int(y)
        if img.getpixel((ox + x, oy + y)) in (P["gris_5"], P["peau_5"], P["ciel_4"]):
            continue
        img.putpixel((ox + x, oy + y), P["nuit_1"])
        img.putpixel((ox + x + 1, oy + y), P["nuit_2"])
        if (x + y) % 3 != 0:
            img.putpixel((ox + x, oy + y + 1), P["brun_1"])
        if poses % 3 == 0:
            img.putpixel((ox + x, oy + y - 1), P["gris_4"])     # reflet gras
        poses += 1


def dessiner_feuille(n, graine):
    rng = random.Random(graine)
    forme = (rng.uniform(0, 6.28), rng.uniform(0, 6.28))
    w, h = W * ECHELLE, H * ECHELLE
    galets = []
    for _ in range(rng.randint(26, 34)):
        for _essai in range(40):
            x, y = rng.uniform(w * 0.1, w * 0.9), rng.uniform(h * 0.22, h * 0.85)
            r = rng.choice([1.6, 2.0, 2.4, 2.8, 3.4, 4.2])
            if dans_banc(x, y, w, h, forme) < 0.82 - r / 40.0 and all(math.hypot(x - a, y - b) > r + c + 1 for a, b, c, _t in galets):
                galets.append((x, y, r, rng.choice([0, 0, 1, 1, 2, 3, 4])))
                break
    img = nouvelle_fine(W * ETAPES, H * len(VEINES))
    for li, veine in enumerate(VEINES):
        for e in range(ETAPES):
            dessiner_cellule(img, e * w, li * h, graine * 7 + 13, forme, galets, veine, e)
    sauver(img, "sprites/carte/graviers_etain_%d.png" % n)


def icone_batee():
    """Batée vue de trois quarts : écuelle de bois large et plate, gravier et grains noirs au fond."""
    img = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    cx, cy = 9.5, 10.5
    for y in range(20):
        for x in range(20):
            dx, dy = (x - cx) / 8.6, (y - cy) / 6.2
            d = dx * dx + dy * dy
            if d >= 1.0:
                continue
            if d > 0.78:
                c = "terre_1" if dy > 0.2 else ("roux_2" if dx < 0 and dy < 0 else "terre_2")
            elif d > 0.55:
                c = "roux_3" if dy < 0 else "roux_2"
            else:
                c = "terre_3" if dx + dy < 0 else "terre_2"
            img.putpixel((x, y), P[c])
    # flanc extérieur sous le bord (épaisseur du bois)
    for x in range(3, 17):
        y = int(cy + 6.2 * math.sqrt(max(0.0, 1 - ((x - cx) / 8.6) ** 2)))
        if 0 <= y < 20 and y + 1 < 20:
            img.putpixel((x, y), P["brun_1"])
            img.putpixel((x, y + 1), P["nuit_1"] if x in (3, 16) else P["brun_1"])
    # gravier et grains au fond
    for x, y, c in [(8, 11, "gris_4"), (10, 10, "sable_2"), (11, 12, "gris_3"), (7, 12, "sable_2"),
                    (9, 12, "nuit_1"), (10, 12, "nuit_2"), (12, 11, "nuit_1"), (8, 10, "sable_3"), (11, 11, "gris_5")]:
        img.putpixel((x, y), P[c])
    # veinure du bois sur le bord, reflet
    for x, y in [(4, 8), (5, 7), (14, 7), (15, 8)]:
        img.putpixel((x, y), P["roux_4"])
    chemin = os.path.join(ASSETS, "ui/ressources/batee.png")
    img.save(chemin)


def main():
    for n, graine in [(1, 3101), (2, 3207), (3, 3313)]:
        dessiner_feuille(n, graine)
    icone_batee()


if __name__ == "__main__":
    main()
