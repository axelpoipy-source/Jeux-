"""Planche et GIF des captures de tests/capture_outil_en_main.gd (contrôle visuel des gestes d'outils).
Usage : python3 outils/planche_outil_en_main.py dossier_captures dossier_sortie"""
import collections, glob, os, sys
from PIL import Image, ImageDraw

entree, sortie = sys.argv[1:3]
os.makedirs(sortie, exist_ok=True)
cas = collections.OrderedDict()
for f in sorted(glob.glob(os.path.join(entree, "*.png"))):
    cas.setdefault(os.path.basename(f).rsplit("_", 1)[0], []).append(Image.open(f).convert("RGB"))
N, C, PAR = 9, 130, 13
for p in range(0, len(cas), PAR):
    lot = list(cas.items())[p:p + PAR]
    planche = Image.new("RGB", (N * C, PAR * C))
    d = ImageDraw.Draw(planche)
    for j, (nom, ims) in enumerate(lot):
        for i in range(min(N, len(ims))):
            im = ims[i * len(ims) // min(N, len(ims))]
            planche.paste(im.crop((35, 35, 35 + C, 35 + C)), (i * C, j * C))
        d.text((3, j * C + 2), nom, fill="white")
        ims[0].resize((400, 400), 0).save(os.path.join(sortie, nom + ".gif"), save_all=True,
            append_images=[i.resize((400, 400), 0) for i in ims[1:]], duration=50, loop=0)
    planche.save(os.path.join(sortie, "planche_%d.png" % (p // PAR)))
