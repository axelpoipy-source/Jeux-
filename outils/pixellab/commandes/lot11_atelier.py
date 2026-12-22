"""Lot 11 : les ressources posées sur la peau de l'atelier (assets/props/atelier/<id>_<k>.png, 160 x 160),
une par ressource, ses autres aspects en miroir ; ombre portée sur la peau comme avant."""
import glob, os, re, sys
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import icones_pro

STYLE = ("single object lying flat on a leather hide seen from above, prehistoric and ancient crafting game, "
         "highly detailed pixel art, natural muted colors, realistic, no shadow, transparent background, no text, no orange, no fire")
DOS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "props", "atelier")
ASPECTS = {}
for f in sorted(glob.glob(os.path.join(DOS, "*_[0-9].png"))):
    m = re.match(r"(.*)_(\d)\.png$", os.path.basename(f))
    ASPECTS.setdefault(m.group(1), []).append(int(m.group(2)))
OBJETS = {k: {"taille": 84, "manuel": True, "texte": icones_pro.EN[k], "n": 1} for k in ASPECTS if k in icones_pro.EN}


def apres():
    """Les images reviennent posées sur un bout de cuir : atelier_detoure.py le retire et écrit les pièces."""
    import atelier_detoure
    atelier_detoure.ecrire()
