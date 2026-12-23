"""Lot 16 (demande d'Axel du 22/12, crédit épuisé ce jour-là) : la peau de l'atelier et son sol d'herbe par PixelLab.
En attendant, outils/atelier_prairie.py les peint par code.

Usage : python3 commandes/lot16_atelier.py demander             (2 essais de chaque, une génération l'essai)
        python3 commandes/lot16_atelier.py integrer PEAU SOL    (numéros des essais choisis, 1 ou 2)
Les essais bruts vont dans bruts/lot16_atelier/. L'intégration écrit les mêmes fichiers que
outils/atelier_prairie.py : rien à changer dans data/ ; vérifier avec tests/capture_atelier.gd.
"""
import base64
import os
import sys

import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(ICI, ".."), os.path.join(ICI, "..", "..")]
import atelier_prairie as ap  # noqa: E402
import atelier_sols as sols  # noqa: E402

DOSSIER = os.path.join(ICI, "..", "bruts", "lot16_atelier")
# taille maximale de create-image-pixen : 512 x 512 de surface, sans détourage au-delà de 256 x 256
DEMANDES = {
    "peau": ((640, 384), "large aurochs hide with fur, seen from directly above, unrolled flat on the ground, horizontal, neck on the "
             "left, tail on the right, four short legs spread at the corners, thick realistic brown fur combed from the dark dorsal "
             "stripe to pale cream belly edges, soft folds, slightly curled irregular edges, fills the whole canvas, "
             "wide empty back with nothing on it, no head, no stakes, isolated on flat solid magenta background"),
    "sol": ((512, 512), "seamless natural meadow ground texture seen from directly above, dense short green grass with individual blades, "
            "a few taller tufts, small patches of bare brown earth, tiny pebbles, very few small wild flowers, "
            "even soft light, no path, no objects, no border"),
}


def demander():
    import pl
    avant = pl.solde()
    os.makedirs(DOSSIER, exist_ok=True)
    for nom, ((l, h), texte) in DEMANDES.items():
        for essai in (1, 2):
            dest = os.path.join(DOSSIER, "%s_%d.png" % (nom, essai))
            if os.path.exists(dest):
                continue
            r = pl.post("/create-image-pixen", {"description": texte, "image_size": {"width": l, "height": h},
                                                "detail": "highly detailed", "view": "high top-down", "seed": essai})
            if "background_job_id" in r:
                r = pl.attendre_tache(r["background_job_id"], pause=4).get("last_response") or {}
            im = r.get("image") or r["images"][0]
            open(dest, "wb").write(base64.b64decode(im["base64"].split(",")[-1]))
            print(dest, flush=True)
    pl.noter("lot16 atelier : peau et sol d'herbe", avant, pl.solde())


def detourer(im):
    """Retire le fond magenta, puis centre la peau dans le cadre de l'atelier."""
    a = np.asarray(im.convert("RGBA")).copy()
    r, v, b = (a[..., k].astype(int) for k in range(3))
    a[(r - v > 70) & (b - v > 70), 3] = 0                          # le magenta demandé, partout où il est (aucun dans le pelage)
    cadre = Image.new("RGBA", (ap.PEAU_W, ap.PEAU_H), (0, 0, 0, 0))
    cadre.paste(Image.fromarray(a, "RGBA"), ((ap.PEAU_W - im.width) // 2, (ap.PEAU_H - im.height) // 2))
    return cadre


def recoudre(im):
    """Cache la jointure du motif répété sous une bande de brins d'herbe plantés en travers."""
    px = np.asarray(im.convert("RGB")).astype(float).copy()
    h, l = px.shape[:2]
    rng = np.random.RandomState(16)
    pieds = [(rng.uniform(0, l), rng.normal(0, 7) % h) for _ in range(l * 2)]
    pieds += [(rng.normal(0, 7) % l, rng.uniform(0, h)) for _ in range(h * 2)]
    for x, y in sorted(pieds, key=lambda p: (p[1] + h / 2) % h):
        ap.brin(px, h, l, x, y, -np.pi / 2 + rng.normal(0, .55), rng.uniform(6, 13), rng.normal(0, .5),
                ap.VERTS[rng.randint(3)], 1 + (rng.rand() < .5), rng.normal(0, .25))
    return ap.couleurs(Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)).convert("RGBA")).convert("RGB")


def integrer(peau, sol):
    brut = [Image.open(os.path.join(DOSSIER, "%s_%s.png" % p)) for p in (("peau", peau), ("sol", sol))]
    ap.couleurs(detourer(brut[0])).save(os.path.join(ap.ASSETS, "ui/atelier_peau_bete.png"))
    for nom in sols.SOLS:                                          # l'ombre et l'herbe du bord suivent la nouvelle silhouette
        sols.bord(nom).save(os.path.join(ap.ASSETS, "ui/atelier/bord_%s.png" % nom))
    recoudre(brut[1]).save(os.path.join(ap.ASSETS, "ui/atelier_prairie.png"))


if __name__ == "__main__":
    if sys.argv[1:2] == ["demander"]:
        demander()
    elif sys.argv[1:2] == ["integrer"] and len(sys.argv) == 4:
        integrer(*sys.argv[2:])
    else:
        sys.exit(__doc__)
