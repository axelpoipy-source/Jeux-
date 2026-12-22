#!/usr/bin/env python3
"""Moitiés de la scène des cheminées par Pixen (1 génération la vue de 572x456, texte seul).

Usage : python3 outils/pixellab/cheminees_pixen.py <graine…> -> bruts/cinematique/cheminees_x<graine>.png
        python3 outils/pixellab/cheminees_pixen.py assembler -> bruts/cinematique/cheminees.png (vues 13 et 11)
"""
import base64, os, sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

import pl

BRUTS = os.path.join(pl.ICI, "bruts", "cinematique")
TEXTE = ("Epic low-angle view of the industrial revolution at its peak: a dense forest of colossal round brick factory chimneys "
         "towering over tiny factories, row behind row down to the horizon, iron bands and ladders, soot-black rims; every chimney "
         "pours out enormous thick rolling billows of pitch black smoke that merge into a vast black ceiling covering the top of the "
         "sky; fierce burning orange and crimson sunset behind the shafts, strong backlight and rim light; at the bottom low saw-tooth "
         "factory roofs with small glowing windows and a wide empty flat cobbled road across the whole width. Dark, grand, "
         "powerful, cinematic panorama, extremely detailed fine pixel art, no people, no text.")


def un(g):
    dest = os.path.join(BRUTS, f"cheminees_x{g}.png")
    if os.path.exists(dest):
        return
    r = pl.post("/create-image-pixen", {"description": TEXTE, "image_size": {"width": 572, "height": 456},
                                        "detail": "highly detailed", "outline": "lineless", "view": "side", "seed": int(g)})
    j = pl.attendre_tache(r["background_job_id"], pause=5) if "background_job_id" in r else {"last_response": r}
    i = (j.get("last_response") or {}).get("image")
    if i:
        open(dest, "wb").write(base64.b64decode(i["base64"].split(",")[-1]))
    print(g, "ok" if i else j, flush=True)


# bord droit de la cheminée géante de la vue 13 (y, x) : la vue 11 commence juste derrière elle
BORD = [(90, 537), (100, 543), (124, 543), (130, 538), (180, 539), (183, 546), (205, 546),
        (210, 541), (298, 545), (302, 554), (318, 554), (326, 546), (400, 551), (410, 553), (456, 553)]


def assembler():
    """La couture passe derrière la cheminée géante ; une seule route, sans marquage au sol (l'un et l'autre trop modernes)."""
    a, b = (np.asarray(Image.open(os.path.join(BRUTS, f"cheminees_x{g}.png")).convert("RGB")) for g in (13, 11))
    x0, sol = 1104 - 572, 430
    b = b.copy()
    b[442:447] = b[[439, 440, 441, 448, 449]]
    o = np.zeros((456, 1104, 3), "uint8")
    bord = np.interp(range(456), *zip(*BORD)).round().astype(int)
    for haut, bas, x, bombe in ((0, 40, 558, 11), (40, 73, 551, 9), (73, 90, 540, 7)):      # sa fumée, en volutes
        for y in range(haut, bas):
            bord[y] = round(x + bombe * np.sin(np.pi * (y - haut + 0.5) / (bas - haut)) ** 0.6)
    s = b[300:350, 335:430]      # un seul soleil : celui de gauche
    s[s[..., 2] > 150] = (255, 203, 92)
    o[:, x0:] = b
    for y in range(456):
        o[y, :bord[y]] = a[y, :bord[y]]
    o[sol:, x0:] = b[sol:]
    o[sol:, :x0] = b[sol:, :x0][:, ::-1]
    Image.fromarray(o).save(os.path.join(BRUTS, "cheminees.png"))


if __name__ == "__main__":
    if sys.argv[1:] == ["assembler"]:
        assembler()
        sys.exit()
    avant = pl.solde()
    with ThreadPoolExecutor(3) as ex:
        list(ex.map(un, sys.argv[1:]))
    pl.noter("cinématique, cheminées Pixen : " + " ".join(sys.argv[1:]), avant, pl.solde())
    print("solde", pl.solde())
