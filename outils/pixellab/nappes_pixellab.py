"""Planches des taches de sol (assets/tiles/carte/nappes/<nappe>.png) à partir des tuiles de Wang PixelLab
(outils/pixellab/sols/nappes/, nappes_demandes.py) : couleurs accordées à la texture procédurale de la
même nappe (palette de l'âge), colonne = masque des coins couverts, rangée = code de Wang (le jeu le
tire de la graine : « variantes »: "wang" de la nappe dans data/carte/generation.json).
Usage : python3 outils/pixellab/nappes_pixellab.py"""
import json, os, re, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import carte_tuiles as ct  # noqa: E402
import palette_pl as pp  # noqa: E402
import sols_pixellab as sp  # noqa: E402

T = ct.T


def generer():
    ct.periode(ct.PERIODE_NAPPE)
    faits = []
    for nom, tex_f in ct.NAPPES.items():
        src = os.path.join(ICI, "sols", "nappes", nom + ".png")
        if not os.path.exists(src):
            continue
        brut = np.array(Image.open(src).convert("RGBA"))
        cible = tex_f(np.random.default_rng(ct._graine(nom, "nappe")))
        wang = sp.accorder(sp.sans_bord(brut), cible)
        planche = np.zeros((T * 16, T * 16, 4), np.uint8)
        for code in range(16):
            tex = wang[:, code * T:(code + 1) * T]
            for m in range(16):
                planche[code * T:(code + 1) * T, m * T:(m + 1) * T] = ct.tuile(nom, m, code, tex=tex)
        dest = os.path.join(ct.SORTIE, "nappes", nom + ".png")
        Image.fromarray(planche, "RGBA").save(dest)
        faits.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
    pp.declarer(faits)
    # les planches refaites se tirent par code de Wang : liste « nappes_wang » de generation.json
    # (remplacement ciblé : generation.json n'est pas réécrit en entier)
    g = os.path.join(pp.RACINE, "data", "carte", "generation.json")
    s = open(g).read()
    bloc = '  "nappes_wang": {"note": "Planches de nappes en tuiles de Wang PixelLab (outils/pixellab/nappes_pixellab.py) : la rangée est le code de Wang des quatre coins, tiré de la graine (carte.gd), au lieu de la case de la texture périodique.", "part": 0.5, "tuiles": %s},\n' % json.dumps(sorted(faits))
    if '"nappes_wang"' in s:
        s = re.sub(r'  "nappes_wang": .*\n', lambda m: bloc, s, count=1)
    else:
        s = s.replace('  "nappes": [', bloc + '  "nappes": [', 1)
    json.loads(s)
    open(g, "w").write(s)
    print("nappes PixelLab :", len(faits))


if __name__ == "__main__":
    generer()
