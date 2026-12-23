#!/usr/bin/env python3
"""Un objet = un seul dessin, le même sur la peau de l'atelier, dans le livre de recettes et dans le sac
(demande d'Axel du 22/12 : « les icônes dans le livre et sur la peau ne sont pas cohérentes »).

La source est la pièce posée sur la peau : le premier aspect « au_sol » de la ressource. Le script en tire,
sans rien redessiner :
- « dessin »     ui/objets/<id>.png          la pièce rognée, sans son ombre, à sa taille (livre, choix de l'atelier) ;
- « dessin_sac » ui/objets/sac/<id>.png      la même tenant dans 36 px (cases du sac, ingrédients du livre) ;
- « icone »      ui/ressources/<id>.png      la même tenant dans 20 px (barre, coûts, arbre des savoirs).

Avant cela, les planches du lot 15 de PixelLab (outils/pixellab/commandes/lot15_objets.py) sont découpées et
posées sur la peau : props/atelier/<id>_0.png et son miroir <id>_1.png.

Usage : python3 outils/dessins_objets.py          (à relancer dès qu'une pièce de la peau change ;
                                                   tests/test_recettes.gd vérifie que tout est accordé)
        python3 outils/dessins_objets.py planche  (contrôle : /tmp/dessins_objets_<n>.png, rien n'est écrit)
"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(ICI, "pixellab"), os.path.join(ICI, "pixellab", "commandes")]
import palette_pl as pp  # noqa: E402
import lot15_objets as lot  # noqa: E402

RACINE_PROJET = pp.RACINE
ASSETS = os.path.join(pp.RACINE, "assets")
OMBRE = (133, 86, 63)
PEAU, SAC, ICONE = 64, 36, 20        # côté maximal, en pixels d'art
VOISINS = np.ones((3, 3))

# dans la dernière planche, ces reprises n'ont pas été retenues : la première version est la bonne
ECARTES_K = {"kit_allumage", "amadou", "harpon"}
# objets d'une planche mal rangée : où est leur centre (en cases, colonne puis ligne)
PLACES = {"vetement_chaud": (0.6, 2.6), "pirogue": (2.1, 2.1)}


# ------------------------------------------------------------------ planches du lot 15
def _grain(c, op):
    """Grain de pierre sur un aplat : bosses douces et mouchetures, ombre vers le bas à droite."""
    h, l = op.shape
    rng = np.random.default_rng(15)
    y, x = np.mgrid[:h, :l]
    doux = nd.gaussian_filter(rng.normal(size=(h, l)), 2.2)
    fin = nd.gaussian_filter(rng.normal(size=(h, l)), 0.6)
    relief = doux - np.roll(doux, (1, 1), (0, 1))           # éclairé du haut à gauche
    lum = 1.04 - 0.30 * ((x / l + y / h) / 2) ** 2 + 0.10 * relief / relief.std() + 0.06 * fin / fin.std()
    trait = (c @ (0.3, 0.59, 0.11)) < 60
    return np.where((trait | ~op)[..., None], c, c * lum[..., None]).clip(0, 245).astype("uint8")


# mottes du lot 11, bien modelées mais de la teinte d'une pierre ou d'une autre motte : reteintées
TERRES = {"argile": (1.22, 0.86, 0.68), "ocre": (1.35, 0.52, 0.40)}


def _terre(cle):
    import atelier_detoure
    a = np.array(atelier_detoure._detourer(cle).convert("RGBA")).astype(float)
    lum = a[..., :3] @ (0.3, 0.59, 0.11)
    a[..., :3] = np.where((lum < 45)[..., None], a[..., :3], (lum[..., None] * TERRES[cle]).clip(0, 235))
    return Image.fromarray(a.astype("uint8"))


def _retouches(cle, a):
    """Petites corrections à la main sur le dessin brut (tableau h x l x 4)."""
    r, v, b = (a[..., i].astype(int) for i in range(3))
    h = a.shape[0]
    y = np.arange(h)[:, None]
    if cle == "kit_allumage":            # la boucle de métal jaune devient une couture de cuir
        boucle = (r > 170) & (v > 120) & (b < 150) & (y > h * 0.5)
        a[boucle, :3] = (110, 62, 34)
    elif cle == "amadou":                # l'amadouvier pousse contre l'écorce, sans pied
        a[int(h * 0.66):, :, 3] = 0
    elif cle == "cape_fourrure":         # tache verte sous l'ourlet
        a[(v > r) & (v > b) & (a[..., 3] > 0), 3] = 0
    elif cle == "percuteur":             # un galet beige, pas une lune blanche
        a[..., :3] = _grain(a[..., :3] * (0.95, 0.89, 0.78), a[..., 3] > 0)
    elif cle == "meule":                 # la molette est une pierre, pas une bûche
        brun = r > b + 25
        a[brun, :3] = (a[brun][:, :3] @ (0.3, 0.59, 0.11) * 1.35).clip(0, 235)[:, None] * (1.0, 0.98, 0.94)
    return a


def _decouper(p):
    """{objet: image} : chaque morceau de la planche va à la case la plus proche."""
    a = np.array(Image.open(os.path.join(lot.DOSSIER, "planche_%s.png" % p)).convert("RGBA"))
    objets = [o for o, _ in lot.PLANCHES[p][1]]
    cote = a.shape[0] / 3
    centres = np.array([PLACES.get(o, (i % 3 + 0.5, i // 3 + 0.5)) if p == "j" else (i % 3 + 0.5, i // 3 + 0.5)
                        for i, o in enumerate(objets)]) * cote
    lab, k = nd.label(nd.binary_dilation(a[..., 3] > 128, VOISINS), VOISINS)
    a_qui = np.full(k + 1, -1)
    for i, (cy, cx) in enumerate(nd.center_of_mass(lab > 0, lab, range(1, k + 1))):
        a_qui[i + 1] = int(np.argmin(((centres - (cx, cy)) ** 2).sum(1)))
    res = {}
    for i, o in enumerate(objets):
        b = a.copy()
        b[..., 3] = np.where((a_qui[lab] == i) & (a[..., 3] > 128), 255, 0)
        im = Image.fromarray(b)
        im = Image.fromarray(_retouches(o, np.array(im.crop(im.getbbox()))))
        res[o] = im.crop(im.getbbox())
    return res


def dessins_du_lot():
    res = {}
    for p in sorted(lot.PLANCHES):
        for o, im in _decouper(p).items():
            if not (p == "k" and o in ECARTES_K):
                res[o] = reduire(pp.quantifier(im), PEAU)
    for o in TERRES:
        res[o] = reduire(pp.quantifier(_terre(o)), PEAU)
    return res


# ------------------------------------------------------------------ tailles
def reduire(im, cote):
    """L'image tenant dans un carré : moyenne par surface, puis chaque pixel reprend une teinte du dessin
    (aucune couleur nouvelle) et le trait sombre du contour est refermé."""
    l, h = im.size
    if max(l, h) <= cote:
        return im
    a = np.array(im).astype(float)
    op = a[..., 3] > 128
    teintes = np.unique(a[op][:, :3], axis=0)
    t = (max(1, round(l * cote / max(l, h))), max(1, round(h * cote / max(l, h))))
    plans = [np.where(op, a[..., i], 0) for i in range(3)] + [op.astype(float)]
    r = np.stack([np.array(Image.fromarray(p.astype("float32")).resize(t, Image.BOX)) for p in plans], -1)
    plein = r[..., 3] > 0.42
    c = r[..., :3] / np.maximum(r[..., 3:], 1e-6)
    bord = plein & ~nd.binary_erosion(np.pad(plein, 1), iterations=1)[1:-1, 1:-1]
    c = np.where(bord[..., None], c * 0.62, c)
    ix = ((pp.lab(np.clip(c, 0, 255))[..., None, :] - pp.lab(teintes)[None, None]) ** 2).sum(-1).argmin(-1)
    out = np.zeros(plein.shape + (4,), "uint8")
    out[..., :3] = np.where(plein[..., None], teintes[ix], 0)
    out[..., 3] = plein * 255
    return Image.fromarray(out)


def sans_ombre(im):
    """La pièce de la peau sans son ombre portée, rognée."""
    a = np.array(im.convert("RGBA"))
    vide = a[..., 3] == 0
    ombre = ~vide & (a[..., :3] == OMBRE).all(-1)
    lab, _ = nd.label(vide | ombre)
    dehors = np.isin(lab, np.unique(lab[vide]))
    a[dehors] = 0
    im = Image.fromarray(a)
    return im.crop(im.getbbox())


def centrer(im, cote=None):
    """Sur un carré de « cote », ou sur la plus petite toile aux côtés multiples de 4."""
    l, h = (cote, cote) if cote else (-(-im.width // 4) * 4, -(-im.height // 4) * 4)
    c = Image.new("RGBA", (l, h))
    c.alpha_composite(im, ((l - im.width) // 2, (h - im.height) // 2))
    return c


def piece(im):
    """L'objet posé sur la peau : 160 x 160, ombre portée en bas à droite."""
    c = Image.new("RGBA", (160, 160))
    x, y = (160 - im.width) // 2, (160 - im.height) // 2 - 4
    c.paste(Image.new("RGBA", im.size, OMBRE + (255,)), (x + 3, y + 4), im.split()[3])
    c.alpha_composite(im, (x, y))
    return c


# ------------------------------------------------------------------ écriture
def declarer(faits):
    """Chaque image tirée d'une pièce emploie les teintes de cette pièce : elle est déclarée dans les mêmes
    palettes qu'elle, et nulle part ailleurs. Les images qui n'existent plus sortent des listes."""
    for f in glob.glob(os.path.join(pp.RACINE, "data", "palettes", "*.json")):
        s = open(f, encoding="utf-8").read()
        d = json.loads(s)
        if "assets" not in d:
            continue
        avant = set(d["assets"])
        a = {x for x in avant if os.path.exists(os.path.join(ASSETS, x))}
        if f == pp.FICHIER:
            a |= {rel for rel, source, neuf in faits if neuf}
        a |= {rel for rel, source, _ in faits if source in avant}
        if a != avant:
            d["assets"] = sorted(a)
            retrait = len(s.split("\n")[1]) - len(s.split("\n")[1].lstrip(" "))
            open(f, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=False, indent=retrait) + ("\n" if s.endswith("\n") else ""))


def fichiers():
    """[(chemin, données)] des fichiers de ressources."""
    return [(f, json.load(open(f, encoding="utf-8")))
            for f in sorted(glob.glob(os.path.join(pp.RACINE, "data", "ressources", "*.json")))]


def ecrire():
    neufs, faits = dessins_du_lot(), []

    def poser(im, rel, source=None):
        os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
        im.save(os.path.join(ASSETS, rel))
        faits.append((rel, source, source is None or os.path.basename(source)[:-6] in neufs))
        return rel

    for f, d in fichiers():
        for rid, r in d.get("ressources", {}).items():
            if rid in neufs:
                r["au_sol"] = [poser(piece(neufs[rid]), "props/atelier/%s_0.png" % rid),
                               poser(piece(neufs[rid].transpose(Image.FLIP_LEFT_RIGHT)), "props/atelier/%s_1.png" % rid)]
            r.pop("au_sol_petit", None)
            if not r.get("au_sol"):
                continue
            im = sans_ombre(Image.open(os.path.join(ASSETS, r["au_sol"][0])))
            r["dessin"] = poser(centrer(im), "ui/objets/%s.png" % rid, r["au_sol"][0])
            r["dessin_sac"] = poser(centrer(reduire(im, SAC), SAC), "ui/objets/sac/%s.png" % rid, r["au_sol"][0])
            r["icone"] = poser(centrer(reduire(im, ICONE), ICONE), "ui/ressources/%s.png" % rid, r["au_sol"][0])
        with open(f, "w", encoding="utf-8") as s:
            json.dump(d, s, ensure_ascii=False, indent=2)
            s.write("\n")
    declarer(faits)
    print(len(neufs), "objets redessinés,", len(faits), "images")


def planche():
    neufs, cases = dessins_du_lot(), []
    for _, d in fichiers():
        for rid, r in d.get("ressources", {}).items():
            if rid in neufs or r.get("au_sol"):
                cases.append((rid, neufs[rid] if rid in neufs else sans_ombre(Image.open(os.path.join(ASSETS, r["au_sol"][0])))))
    for n in range(0, len(cases), 60):
        o = Image.new("RGB", (6 * 270, 10 * 144), (150, 110, 75))
        t = ImageDraw.Draw(o)
        for i, (rid, im) in enumerate(cases[n:n + 60]):
            x, y = i % 6 * 270, i // 6 * 144
            for dx, v in [(0, im), (132, reduire(im, SAC)), (208, reduire(im, ICONE))]:
                v = v.resize((v.width * 2, v.height * 2), Image.NEAREST)
                o.paste(v, (x + dx, y + 14), v)
            t.text((x + 2, y), rid, fill="white")
        o.save("/tmp/dessins_objets_%d.png" % (n // 60))


if __name__ == "__main__":
    planche() if sys.argv[1:] == ["planche"] else ecrire()
