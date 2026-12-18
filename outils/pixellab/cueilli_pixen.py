"""Aspect « cueilli » des baies et fruitiers PixelLab : la même plante sans ses fruits
(POST /v2/edit-image-pixen, 1 génération l'image ; l'effacement par couleur laissait les fruits sombres).
Sortie : bruts/biblio_cueilli/<espece>_<k>.png, lue par biblio_pixellab.py.
Usage : python3 cueilli_pixen.py
"""
import base64, glob, os, sys, time
from concurrent.futures import ThreadPoolExecutor
import pl
from PIL import Image
import biblio_pro as bp

SORTIE = os.path.join(pl.ICI, "bruts", "biblio_cueilli")
TEXTE = "remove all the berries and fruits, keep only the leaves and branches, same plant"


def un(f):
    cle = os.path.basename(f)[:-4]
    dest = os.path.join(SORTIE, cle + ".png")
    if os.path.exists(dest):
        return
    im = Image.open(f).convert("RGBA")       # côtés multiples de 4 exigés : bordure transparente
    w, h = -(-im.width // 4) * 4, -(-im.height // 4) * 4
    cadre = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cadre.paste(im, ((w - im.width) // 2, h - im.height))
    tmp = os.path.join(SORTIE, "_" + cle + ".png")
    cadre.save(tmp)
    r = pl.post("/edit-image-pixen", {"image": pl.b64(tmp), "description": TEXTE, "no_background": True})
    os.remove(tmp)
    j = pl.attendre_tache(r["background_job_id"], pause=5)
    img = (j.get("last_response") or {}).get("image")
    if j.get("status") == "completed" and img:
        open(dest, "wb").write(base64.b64decode(img["base64"]))
        print(cle, "ok", flush=True)
    else:
        print(cle, "ÉCHEC", j.get("status"), flush=True)


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    es = bp._especes()
    fs = [f for f in sorted(glob.glob(os.path.join(bp.DOSSIER, "*.png")))
          if not os.path.basename(f).startswith("_") and es[os.path.basename(f)[:-4].rsplit("_", 1)[0]]["cat"] in ("baies", "fruitier")]
    a = pl.solde()
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(un, fs))
    pl.noter("aspect cueilli de %d baies et fruitiers (edit-image-pixen)" % len(fs), a, pl.solde())
