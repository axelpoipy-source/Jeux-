#!/usr/bin/env python3
"""Atelier : donne un aspect « posé sur la peau » (grand, en relief, avec son ombre) à chaque
ressource qui n'a pas de dessin dédié dans outils/atelier_art.py (fruits, baies, grains,
légumes, plats, vêtements, outils récents…).

Sans cela, l'atelier retombait sur l'icône d'inventaire de 20 pixels, minuscule au milieu des
pièces dessinées en grand. Ici l'icône est agrandie en douceur, puis retravaillée comme les autres
pièces : volume bombé éclairé du haut-gauche, grain de matière, trame, liseré de lumière et bord
dans l'ombre, contour fin et ombre portée sur la peau ; chaque pixel est enfin ramené à la
palette (celle de l'âge et la famille PixelLab d'où viennent les icônes, sans l'orange du feu). Chaque ressource a plusieurs aspects (grain différent, et retournée quand la forme
le permet). Tout est fixé par des graines : l'image produite est toujours la même.

Usage : python3 outils/atelier_icones.py   (depuis la racine du projet, après atelier_art.py)
Écrit assets/props/atelier/icone/*.png et le champ « au_sol » des ressources concernées.
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_art as A  # noqa: E402

DOSSIER = "props/atelier/icone"
# familles dont la forme supporte d'être retournée (tas de baies, de grains…)
RETOURNABLES = {"baies", "fruits", "noix", "legumineuses", "cereales", "legumes"}


def _palette():
    """Teintes permises : la palette de l'âge et celle des assets PixelLab (d'où viennent les
    icônes), sans l'orange vif du feu."""
    teintes = {}
    for fic in ("prehistoire.json", "prehistoire_pixellab.json"):
        for n, h in json.load(open(os.path.join(A.RACINE, "data/palettes", fic)))["couleurs"].items():
            if not n.startswith("feu_"):
                teintes[n] = h
    noms = sorted(teintes)
    return noms, np.array([[int(teintes[n][i:i + 2], 16) for i in (0, 2, 4)] for n in noms], float)


NOMS, COULEURS = _palette()


def _vers_palette(rgb):
    """Chaque pixel (tableau h x w x 3) vers l'indice de la teinte permise la plus proche."""
    h, w, _ = rgb.shape
    flat = rgb.reshape(-1, 3)
    ix = np.empty(len(flat), int)
    for i in range(0, len(flat), 8192):
        d = ((flat[i:i + 8192, None, :] - COULEURS[None]) ** 2).sum(-1)
        ix[i:i + 8192] = d.argmin(-1)
    return ix.reshape(h, w)


def dessin(icone, retourner=False):
    def f(g):
        t = A.Toile()
        src = Image.open(icone).convert("RGBA")
        if retourner and g % 2:
            src = src.transpose(Image.FLIP_LEFT_RIGHT)
        bb = src.getbbox() or (0, 0, src.width, src.height)
        src = src.crop(bb)
        # agrandie à environ trois quarts de la toile, comme les pièces dessinées (lissée puis
        # ramenée à la palette : les aplats de l'icône deviennent des modelés tramés, pas des blocs)
        fois = 26 * t.k / max(src.size)
        w, h = max(1, round(src.width * fois)), max(1, round(src.height * fois))
        a = np.array(src).astype(float) / 255.0
        pre = np.dstack([a[:, :, :3] * a[:, :, 3:4], a[:, :, 3]])
        grand = np.dstack([np.array(Image.fromarray((pre[:, :, c] * 65535).astype(np.uint16)).resize((w, h), Image.BICUBIC), float) / 65535
                           for c in range(4)])
        al = np.clip(grand[:, :, 3], 0, 1)
        couleur = np.clip(grand[:, :, :3] / np.maximum(al[:, :, None], 1e-3), 0, 1) * 255
        x0, y0 = (t.w - w) // 2, min(t.h - h, (t.h - h) // 2 + t.k)
        m = A.vide(t)
        m[y0:y0 + h, x0:x0 + w] = al > 0.5
        rgb = np.zeros((t.h, t.w, 3))
        rgb[y0:y0 + h, x0:x0 + w] = couleur
        # le trait noir de l'icône, épaissi par l'agrandissement, est aminci : la pièce garde le
        # contour fin d'un pixel des autres objets de la peau
        Y = rgb @ np.array([0.3, 0.59, 0.11])
        m &= ~((Y < 50) & (A.erosions(m, 2 * t.k) <= 1.5 * t.k))
        # volume : la pièce bombée prend la lumière du haut-gauche, grain de matière et trame
        R = max(2, min(6 * t.k, int(A.erosions(m, 8 * t.k).max())))
        dd = A.erosions(m, R).astype(float)
        haut = np.sqrt(np.clip(1 - (1 - dd / R) ** 2, 0, 1)) * R
        gy, gx = np.gradient(haut)
        nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0)
        lum = (-gx * 0.55 - gy * 0.65) * nz + nz * 0.55 - 0.62
        trame = np.tile(A.BAYER, (t.h // 4 + 1, t.w // 4 + 1))[:t.h, :t.w]
        grain = (A._bruit_doux(t.h, t.w, g + 7, 1.5 * t.k) - 0.5) * 0.5 + (A.hache(t.h, t.w, g) - 0.5) * 0.35
        fac = 1.0 + lum * 0.35 + grain * 0.25 + trame * 0.16
        fac += (m & ~A.decale(m, 1, 1)) * 0.18 - (m & ~A.decale(m, -1, -1)) * 0.15
        rgb = np.clip(rgb * fac[:, :, None], 0, 255)
        ix = _vers_palette(rgb)
        t.a[m] = np.concatenate([COULEURS[ix[m]], np.full((m.sum(), 1), 255.0)], 1).astype(np.uint8)
        t.plein |= m
        return A.finir(t)
    return f


def main():
    ressources = {}
    for fic in sorted(glob.glob(os.path.join(A.RACINE, "data/ressources/*.json"))):
        ressources.update(json.load(open(fic))["ressources"])
    os.makedirs(os.path.join(A.RACINE, "assets", DOSSIER, "petit"), exist_ok=True)
    chemins, petits = {}, {}
    for rid, r in sorted(ressources.items()):
        deja = r.get("au_sol", [])
        if deja and not str(deja[0]).startswith(DOSSIER):
            continue                         # dessin dédié (atelier_art, bronze, antiquité…)
        icone = os.path.join(A.RACINE, "assets", r.get("icone", ""))
        if not r.get("icone") or not os.path.isfile(icone):
            continue
        f = dessin(icone, r.get("famille", "") in RETOURNABLES)
        chemins[rid] = []
        for v in range(3):
            rel = "%s/%s_%d.png" % (DOSSIER, rid, v)
            f(1000 + v * 37 + len(rid)).image().save(os.path.join(A.RACINE, "assets", rel))
            chemins[rid].append(rel)
        k, A.K = A.K, 2
        petits[rid] = "%s/petit/%s.png" % (DOSSIER, rid)
        f(1000 + len(rid)).image().save(os.path.join(A.RACINE, "assets", petits[rid]))
        A.K = k
    for fic in glob.glob(os.path.join(A.RACINE, "data/ressources/*.json")):
        d = json.load(open(fic))
        change = False
        for rid, r in d["ressources"].items():
            if rid in chemins and (r.get("au_sol") != chemins[rid] or r.get("au_sol_petit") != petits[rid]):
                r["au_sol"] = chemins[rid]
                r["au_sol_petit"] = petits[rid]
                change = True
        if change:
            open(fic, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    # leurs teintes viennent des icônes PixelLab : la palette PixelLab les liste (tests/test_assets.gd)
    fic = os.path.join(A.RACINE, "data/palettes/prehistoire_pixellab.json")
    pl = json.load(open(fic))
    neufs = [c for v in chemins.values() for c in v] + list(petits.values())
    garde = [a for a in pl["assets"] if not a.startswith(DOSSIER + "/")]
    if garde + sorted(neufs) != pl["assets"]:
        pl["assets"] = garde + sorted(neufs)
        open(fic, "w").write(json.dumps(pl, ensure_ascii=False, indent=1) + "\n")
    print("%d ressources agrandies d'après leur icône" % len(chemins))


if __name__ == "__main__":
    main()
