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
import matiere as ma  # noqa: E402

T = ct.T


# nappes recousues sans grille (matiere.py) dans ces tuiles pures : hors de « nappes_wang »
SANS_GRILLE = {"vase": (0, 15), "roseliere": (15,), "aiguilles": (0,), "litiere": (0, 15),
               "herbe_grasse": (0, 15), "eboulis": (0, 15)}
# nappes dessinées par carte_tuiles.py dont les taches revenaient toutes les quatre cases : recousues aussi
A_BRASSER = ("lichen", "neige_tassee", "prairie_fleurie", "terre_nue", "herbe_seche")


def generer():
    ct.periode(ct.PERIODE_NAPPE)
    faits = []
    recousues = []
    for nom, tex_f in ct.NAPPES.items():
        src = os.path.join(ICI, "sols", "nappes", nom + ".png")
        if nom in A_BRASSER:
            tex = ma.recoudre([tex_f(np.random.default_rng(ct._graine(nom, "nappe")))], sp.CASES_NAPPE,
                              np.random.default_rng(ct._graine(nom, "couture")), rayon=(10, 18))
            Image.fromarray(ma.planche(nom, tex), "RGBA").save(os.path.join(ct.SORTIE, "nappes", nom + ".png"))
        if not os.path.exists(src):
            continue
        brut = np.array(Image.open(src).convert("RGBA"))
        cible = tex_f(np.random.default_rng(ct._graine(nom, "nappe")))
        wang = sp.accorder(sp.sans_bord(brut), cible)
        dest = os.path.join(ct.SORTIE, "nappes", nom + ".png")
        if nom in SANS_GRILLE:
            tex = ma.recoudre([wang[:, c * T:(c + 1) * T] for c in SANS_GRILLE[nom]], sp.CASES_NAPPE,
                              np.random.default_rng(ct._graine(nom, "couture")))
            Image.fromarray(ma.planche(nom, tex), "RGBA").save(dest)
            recousues.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
            if nom == "vase":            # sur la rive, large d'une case : bord franc, sans déborder sur l'eau
                dest = os.path.join(ct.SORTIE, "nappes", "vase_rive.png")
                Image.fromarray(ma.planche("vase_rive", tex), "RGBA").save(dest)
                recousues.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
            continue
        planche = np.zeros((T * 16, T * 16, 4), np.uint8)
        for code in range(16):
            tex = wang[:, code * T:(code + 1) * T]
            for m in range(16):
                planche[code * T:(code + 1) * T, m * T:(m + 1) * T] = ct.tuile(nom, m, code, tex=tex)
        Image.fromarray(planche, "RGBA").save(dest)
        faits.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
    pp.declarer(faits + recousues)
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
    print("nappes PixelLab :", len(faits) + len(recousues))


if __name__ == "__main__":
    generer()
