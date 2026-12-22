"""États d'un dessin PixelLab par une phrase (POST /v2/edit-image-pixen, 1 génération l'image) :
réserve vide → moyenne → pleine, paroi lisse → peinte… La composition reste celle de la source.
Usage : python3 etats_pixen.py <commande>   (commandes/<commande>.py définit ETATS = [(source, texte, sortie)],
chemins relatifs à outils/pixellab/)"""
import base64, importlib, os, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
import pl


def un(e):
    src, texte, dest = (os.path.join(pl.ICI, e[0]), e[1], os.path.join(pl.ICI, e[2]))
    if os.path.exists(dest):
        return
    im = Image.open(src).convert("RGBA")
    w, h = -(-im.width // 4) * 4, -(-im.height // 4) * 4
    c = Image.new("RGBA", (w, h))
    c.paste(im, ((w - im.width) // 2, h - im.height))
    tmp = dest + ".tmp.png"
    c.save(tmp)
    r = pl.post("/edit-image-pixen", {"image": pl.b64(tmp), "description": texte, "no_background": True})
    os.remove(tmp)
    j = pl.attendre_tache(r["background_job_id"], pause=5)
    img = (j.get("last_response") or {}).get("image")
    if j.get("status") == "completed" and img:
        open(dest, "wb").write(base64.b64decode(img["base64"]))
        print(os.path.basename(dest), "ok", flush=True)
    else:
        print(os.path.basename(dest), "ÉCHEC", j.get("status"), flush=True)


if __name__ == "__main__":
    sys.path.insert(0, os.path.join(pl.ICI, "commandes"))
    c = importlib.import_module(sys.argv[1])
    for e in c.ETATS:
        os.makedirs(os.path.dirname(os.path.join(pl.ICI, e[2])), exist_ok=True)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(un, c.ETATS))
