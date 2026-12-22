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
OMBRE = (133, 86, 63, 255)


def apres():
    import palette_pl as pp
    br = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bruts", "lot11_atelier")
    faits = []
    for k, aspects in ASPECTS.items():
        f = os.path.join(br, k + "_1.png")
        if not os.path.exists(f):
            continue
        im = pp.quantifier(Image.open(f).convert("RGBA"))
        im = im.crop(im.getbbox())
        if max(im.size) > 120:
            r = 120 / max(im.size)
            im = im.resize((max(1, round(im.width * r)), max(1, round(im.height * r))), Image.NEAREST)
        for n, a in enumerate(sorted(aspects)):
            obj = im.transpose(Image.FLIP_LEFT_RIGHT) if n % 2 else im
            c = Image.new("RGBA", (160, 160))
            x, y = (160 - obj.width) // 2, (160 - obj.height) // 2 - 4
            masque = obj.split()[3].point(lambda v: 255 if v else 0)
            ombre = Image.new("RGBA", obj.size, OMBRE)
            c.paste(ombre, (x + 5, y + 6), masque)
            c.alpha_composite(obj, (x, y))
            nom = "props/atelier/%s_%d.png" % (k, a)
            c.save(os.path.join(pp.RACINE, "assets", nom))
            faits.append(nom)
    pp.declarer(faits)
    print(len(faits), "aspects d'atelier")
