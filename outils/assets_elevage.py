#!/usr/bin/env python3
"""Bêtes d'élevage (Axel, 24/12 : « l'élevage d'animaux ») : la chèvre, le cochon, la vache, le mouton et le cheval
nés à l'enclos, et leurs petits, tirés des feuilles de leur ancêtre sauvage (bouquetin, sanglier, aurochs, mouflon, cheval).
Le mouflon lui-même est tiré du bouquetin (« mouflon ») : robe rousse, selle claire, cornes enroulées. Comme dans la réalité, la bête
domestique est plus petite que la sauvage et sa robe est plus claire et plus variée ; mêmes poses, mêmes pieds posés.
Écrit sprites/elevage/<bête>_<robe>[_face|_dos].png et les blocs « sprite » de data/objets/elevage.json.
À relancer si le dessin d'un ancêtre change.
Usage : python3 outils/assets_elevage.py   (depuis la racine du projet)
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab"))
import palette_pl as pp  # noqa: E402

DOSSIER = "sprites/elevage"
RANGEES = ["idle", "marche", "fuite"]
CORNES_MOUFLON = {"": 13, "_face": 11, "_dos": 13}      # hauteur des cornes du bouquetin, au-dessus de la tête
MOUFLON = ["1b1a24", "33211f", "553423", "74492f", "95673f", "c2966a"]
CORNE = [(38, 30, 32), (112, 90, 72), (158, 134, 104), (200, 178, 142)]
# dessin : la feuille dont on part, si ce n'est pas celle de l'ancêtre (le mouton n'a pas les cornes du mouflon)
# robe : du plus sombre au plus clair ; taille : part de la taille de l'ancêtre ; cornes : lignes du haut
# (pixels fins de l'ancêtre, par vue) où un petit n'a pas les siennes ; en négatif, elles partent de côté
BETES = {
    "chevre": {"de": "bouquetin", "taille": 0.86, "petit": 0.62, "cornes": {"": 11, "_face": 10, "_dos": 10}, "robes": {
        "blanche": ["1b1a24", "4a4644", "7e6860", "b9b3a4", "e8d8c0", "f2ead8"],
        "rousse": ["1b1a24", "3d2620", "5e3a2c", "7c5e46", "a87656", "ccb28e"]}},
    "cochon": {"de": "sanglier", "taille": 0.9, "petit": 0.5, "robes": {
        "rose": ["291c25", "5e3a3c", "95625a", "c08878", "dcab98", "f0d2c2"],
        "tachete": ["1b1a24", "2e2c2d", "4a4644", "7a7670", "b59c80", "e2c993"]}},
    "vache": {"de": "aurochs", "taille": 0.8, "petit": 0.46, "cornes": {"": -29, "_face": -29, "_dos": -29}, "robes": {
        "rousse": ["1b1a24", "3d2620", "553423", "7c5e46", "a87656", "d4c19d"],
        "claire": ["291c25", "4a3628", "7e6860", "b59c80", "d4c19d", "f2ead8"]}},
    # « laine » : la toison de chaque robe ; « sans_cornes » : l'adulte non plus n'en a pas
    "mouton": {"de": "mouflon", "dessin": "bouquetin", "taille": 0.84, "petit": 0.56, "cornes": {"": 13, "_face": 14, "_dos": 13}, "sans_cornes": True, "robes": {
        "blanc": ["1b1a24", "4a4644", "7e6860", "b59c80", "d4c19d", "f2ead8"],
        "tete_noire": ["1b1a24", "1b1a24", "2e2c2d", "3a3436", "4a4644", "7a7670"],
        "brun": ["1b1a24", "2e2020", "3d2620", "553423", "7c5e46", "a87656"]},
        "laine": {"blanc": ["7e6860", "b9a994", "ddd0b8", "f2ead8"], "tete_noire": ["7e6860", "b59c80", "d4c19d", "e8d8c0"],
                  "brun": ["3d2620", "5e3a2c", "7c5e46", "a08060"]}},
    "chien": {"de": "loup", "taille": 0.84, "petit": 0.52, "robes": {
        "fauve": ["1b1a24", "4a2f24", "8a5a38", "b98452", "dcb27c", "f2e2c0"],
        "feu": ["1b1a24", "221e24", "2e2c2d", "4a3a34", "8a5a38", "c08a58"],
        "clair": ["291c25", "5e4a3c", "a08468", "d0b894", "ecdcc0", "f8f0e0"]}},
    "cheval_domestique": {"de": "cheval", "taille": 0.98, "petit": 0.6, "robes": {
        "bai": ["1b1a24", "2e2020", "553423", "7c4a30", "a0643e", "c9956a"],
        "gris": ["1b1a24", "2e2c2d", "5a5654", "8a8480", "b9b3a4", "e2dccc"],
        "alezan": ["291c25", "4a2a22", "6e3e2a", "95593a", "b8784c", "dcab7c"]}},
}


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _clarte(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def teindre(im, robe):
    """La clarté de chaque pixel choisit sa place dans la robe ; le modelé du dessin reste."""
    tons = [_rgb(h) for h in robe]
    clartes = sorted(_clarte(p) for p in im.get_flattened_data() if p[3] > 128)
    bas, haut = clartes[len(clartes) // 50], clartes[-len(clartes) // 50]
    res = Image.new("RGBA", im.size)
    a, b = im.load(), res.load()
    for y in range(im.height):
        for x in range(im.width):
            p = a[x, y]
            if p[3] <= 128:
                continue
            f = max(0.0, min(0.999, (_clarte(p) - bas) / (haut - bas))) ** 0.8 * (len(tons) - 1)
            i = int(f)
            b[x, y] = tuple(round(tons[i][k] + (tons[i + 1][k] - tons[i][k]) * (f - i)) for k in range(3)) + (255,)
    return res


def ecorner(im, n):
    """Un petit n'a pas encore de cornes : les n premières lignes de l'image s'effacent, et ce qui n'y tenait plus."""
    if n == 0:
        return im
    a = np.asarray(im).copy()
    a[:im.getbbox()[1] + n] = 0
    zones, nb = nd.label(a[..., 3] > 128, np.ones((3, 3)))
    if nb > 1:
        a[zones != 1 + np.argmax(np.bincount(zones.ravel())[1:])] = 0
    return Image.fromarray(a)


def _tete(a, vue):
    """Le haut du crâne d'une image déjà sans cornes : le point le plus haut du côté de la tête."""
    op = a[..., 3] > 128
    ys, xs = np.nonzero(op)
    if vue == "":
        droite = xs > xs.max() - 13
        ys, xs = ys[droite], xs[droite]
    y = ys.min()
    return int(round(xs[ys <= y + 1].mean())), int(y)


def enrouler(im, vue):
    """Les cornes du mouflon : épaisses, annelées, elles partent du front, reculent et reviennent sous la joue."""
    a = np.asarray(im).copy()
    x0, y0 = _tete(a, vue)
    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
    # (centre, rayon, angle de départ, angle d'arrivée) : 0 = devant, 90 = en bas
    if vue == "":
        arcs = [((x0 - 4.0, y0 + 5.0), 6.0, -62, -330)]
    else:
        arcs = [((x0 - 6.0, y0 + 4.2), 4.0, -20, -262), ((x0 + 6.0, y0 + 4.2), 4.0, -160, 82)]
    for (cx, cy), r, d, f in arcs:
        n = 60
        t = np.linspace(0, 1, n)
        ang = np.radians(d + (f - d) * t)
        ray = r * (1 - 0.18 * t)
        px, py = cx + ray * np.cos(ang), cy + ray * np.sin(ang)
        dist = np.hypot(xx[..., None] - px, yy[..., None] - py)
        ep = (2.5 if vue == "" else 1.9) - 1.3 * t
        i = (dist - ep).argmin(-1)
        ecart = (dist - ep).min(-1)
        a[(ecart < 0.9)] = CORNE[0] + (255,)
        dedans = ecart < 0
        clair = np.clip(1.6 - (yy - cy) / r * 0.9, 0.6, 2.99).astype(int) + 1
        anneau = (i // 4) % 3 == 0
        for k in (1, 2, 3):
            a[dedans & (clair == k)] = CORNE[k] + (255,)
        a[dedans & anneau] = CORNE[1] + (255,)
    return Image.fromarray(a)


def mouflon(vue):
    """La feuille du bouquetin devient celle du mouflon."""
    src = Image.open(os.path.join(pp.RACINE, "assets/sprites/bouquetin_pl%s.png" % vue)).convert("RGBA")
    teinte, res = teindre(src, MOUFLON), Image.new("RGBA", src.size)
    for j in range(src.height // 72):
        for i in range(src.width // 72):
            im = teinte.crop((i * 72, j * 72, i * 72 + 72, j * 72 + 72))
            if im.getbbox() is None:
                continue
            a = np.asarray(sans_miettes(ecorner(im, CORNES_MOUFLON[vue]))).copy()
            op = a[..., 3] > 128
            ys, xs = np.nonzero(op)
            yy, xx = np.mgrid[:72, :72]
            bas, haut = ys.max(), ys.min()
            encre = a[..., :3].sum(-1) < 130
            if vue == "":                         # la selle claire du bélier, au milieu du flanc
                m = xs.min() + 0.40 * (xs.max() - xs.min())
                selle = (np.hypot((xx - m) / 6.0, (yy - haut - 15) / 4.6) < 1) & op & ~encre
                a[selle, :3] = (a[selle, :3] * 0.45 + np.array((228, 206, 172)) * 0.55).astype("uint8")
            chaussettes = op & ~encre & (yy > bas - 8)
            a[chaussettes, :3] = (a[chaussettes, :3] * 0.4 + np.array((226, 206, 176)) * 0.6).astype("uint8")
            res.alpha_composite(pp.quantifier(enrouler(Image.fromarray(a), vue)), (i * 72, j * 72))
    rel = "sprites/mouflon%s.png" % vue
    res.save(os.path.join(pp.RACINE, "assets", rel))
    return rel


def toison(im, tons, graine, vue):
    """La laine couvre le corps, pas la tête ni les pattes : ce qui est épais dans la silhouette, gonflé, bouclé."""
    a = np.asarray(im).copy()
    op = a[..., 3] > 128
    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
    rond = np.hypot(*np.mgrid[-5:6, -5:6]) <= 5.2
    corps = nd.binary_opening(op, rond)
    tx, ty = _tete(a, vue)
    if vue == "":                                 # la face reste nue, le front garde sa houppe
        nue = (xx > np.nonzero(op)[1].max() - 9) & (yy > ty + 2) & (yy < ty + 13)
    elif vue == "_face":
        nue = (np.abs(xx - tx) < 5.5 - np.clip(yy - ty - 8, 0, 9) * 0.3) & (yy > ty + 2) & (yy < ty + 16)
    else:
        nue = np.zeros_like(op)
    if not corps.any():
        return im
    x0, y0 = np.nonzero(corps)[1].min(), np.nonzero(corps)[0].min()
    u, v = xx - x0, yy - y0                       # les boucles tiennent à la bête, pas à l'image
    d = nd.distance_transform_edt(~corps)
    laine = d < 1.7 + 0.9 * np.sin(u * 1.35 + graine) * np.cos(v * 1.15)
    laine &= ~(nue & op)
    dedans = nd.distance_transform_edt(laine)
    hv = np.nonzero(laine)[0]
    f = (yy - hv.min()) / max(1, hv.max() - hv.min())
    boucle = np.sin(u * 1.5 + 1.6 * np.sin(v * 0.9)) + np.cos(v * 1.7 + 1.3 * np.sin(u * 0.8))
    i = np.clip(np.round(2.9 - 2.1 * np.clip(f, 0, 1) ** 1.4 + 0.42 * boucle), 0, 3).astype(int)
    i = np.where(dedans <= 1, np.minimum(i, 1), i)
    a[laine, :3] = np.array([_rgb(h) for h in tons])[i][laine]
    a[laine, 3] = 255
    contour = laine & (dedans <= 1) & (f > 0.55)
    a[contour, :3] = _rgb("4a3b34")
    return Image.fromarray(a)


def ecorner_large(im, n):
    """Cornes qui partent de côté (aurochs) : dans les n premières lignes, l'ivoire et les pointes s'effacent ;
    là où la corne passait devant le cou, le poil revient."""
    a = np.asarray(im).copy()
    haut = im.getbbox()[1]
    zone = a[haut:haut + n]
    r, v, b = (zone[..., i].astype(int) for i in range(3))
    op = zone[..., 3] > 128
    clarte = 0.3 * r + 0.59 * v + 0.11 * b
    corne = op & (((clarte > 118) & (r - b < 72)) | ((clarte > 32) & (abs(r - b) < 16)))
    poil = op & ~corne & (clarte > 20)
    for y, x in zip(*np.nonzero(corne)):
        dessus = poil[max(0, y - 12):y, x]
        if dessus.sum() >= 2:
            zone[y, x, :3] = zone[max(0, y - 12):y, x, :3][np.nonzero(dessus)[0][-1]]
        else:
            zone[y, x] = 0
    # le contour de la corne n'entoure plus rien
    for _ in range(12):
        op = a[..., 3] > 128
        voisins = nd.convolve(op.astype(int), np.ones((3, 3), int), mode="constant") - op
        seuls = op & (voisins < 4)
        seuls[haut + n:] = False
        if not seuls.any():
            break
        a[seuls] = 0
    return sans_miettes(Image.fromarray(a))


def contour_du_dos(im):
    """En petit, un bout de contour noir posé sur un pelage clair se lit comme un trait : il prend le ton du poil."""
    a = np.asarray(im).copy()
    for x in range(a.shape[1]):
        ys = np.nonzero(a[:, x, 3] > 128)[0]
        if len(ys) > 3:
            y = ys[0]
            if a[y, x, :3].mean() < 60 and a[y + 1:y + 3, x, :3].mean() > 95:
                a[y, x, :3] = a[y + 1:y + 3, x, :3].mean(0) * 0.72
    return Image.fromarray(a)


def feuille(source, cadre, robe, k, cornes=0, laine=None, vue=""):
    """La feuille de l'ancêtre, image par image, réduite de k et reteinte. Renvoie (planche, cadre en pixels fins)."""
    src = Image.open(os.path.join(pp.RACINE, "assets", source)).convert("RGBA")
    w, h = cadre[0] * 2, cadre[1] * 2
    nw, nh = [-(-round(v * k) // 4) * 4 for v in (w, h)]
    res = Image.new("RGBA", (src.width // w * nw, src.height // h * nh))
    if cornes < 0:            # l'ivoire se reconnaît à sa couleur : avant la robe
        for j in range(src.height // h):
            for i in range(src.width // w):
                im = src.crop((i * w, j * h, i * w + w, j * h + h))
                if im.getbbox():
                    src.paste(ecorner_large(im, -cornes), (i * w, j * h))
    teinte = teindre(src, robe)
    for j in range(src.height // h):
        for i in range(src.width // w):
            im = teinte.crop((i * w, j * h, i * w + w, j * h + h))
            if im.getbbox() is None:
                continue
            im = sans_miettes(ecorner(im, max(0, cornes)))
            petit = pp.reduire(toison(im, laine, i, vue), k) if laine else contour_du_dos(pp.reduire(im, k))
            # les pieds restent à 2 pixels du bas du cadre, comme sur la feuille de l'ancêtre
            haut = nh - 2 - round((h - 2) * k)
            res.alpha_composite(pp.quantifier(petit), (i * nw + (nw - petit.width) // 2, j * nh + max(0, haut)))
    return res, (nw, nh)


def sans_miettes(im):
    """Retire les pixels détachés du corps (restes de l'ancêtre)."""
    a = np.asarray(im).copy()
    zones, nb = nd.label(a[..., 3] > 128, np.ones((3, 3)))
    if nb > 1:
        t = np.bincount(zones.ravel())[1:]
        for z in range(nb):
            if t[z] < t.max() * 0.05:
                a[zones == z + 1] = 0
    return Image.fromarray(a)


def pot_de_lait():
    """Le pot du jeu, plein : l'ouverture sombre devient une nappe de lait, un peu d'ombre sous le bord."""
    a = np.asarray(Image.open(os.path.join(pp.RACINE, "assets/props/atelier/pot_0.png")).convert("RGBA")).copy()
    fond = (a[..., :3] == (50, 29, 13)).all(-1)
    zones, _ = nd.label(fond)
    creux = zones == np.argmax(np.bincount(zones.ravel())[1:]) + 1
    ys = np.where(creux.any(1))[0]
    lait = creux & (np.arange(a.shape[0])[:, None] > ys[0] + len(ys) // 3)
    ombre = lait & ~nd.binary_erosion(lait, iterations=2)
    a[lait, :3] = (240, 236, 222)
    a[ombre, :3] = (206, 190, 166)
    im = pp.quantifier(Image.fromarray(a))
    noms = ["props/atelier/lait_0.png", "props/atelier/lait_1.png"]
    # l'ombre portée reste en bas à droite : on retourne l'objet sans elle
    from dessins_objets import piece, sans_ombre
    nu = sans_ombre(im)
    piece(nu).save(os.path.join(pp.RACINE, "assets", noms[0]))
    piece(nu.transpose(Image.FLIP_LEFT_RIGHT)).save(os.path.join(pp.RACINE, "assets", noms[1]))
    return noms


# petits dessins de l'interface, une lettre par teinte
TEINTES = {"n": (38, 25, 24), "r": (184, 85, 106), "R": (138, 43, 61), "c": (226, 201, 147), "b": (143, 110, 76), "B": (107, 79, 54), "s": (200, 164, 104)}
COEUR = """
..nnn...nnn..
.nrrrn.nrrrn.
nrccrrnrrrrRn
nrcrrrrrrrrRn
nrrrrrrrrrrRn
nrrrrrrrrrRRn
.nrrrrrrrRRn.
..nrrrrrRRn..
...nrrrRRn...
....nrRRn....
.....nRn.....
......n......"""


def icones():
    """Le cœur, la bête menée et la barrière tressée, 20 x 20 pixels fins."""
    faits = []

    def poser(im, nom):
        c = Image.new("RGBA", (20, 20))
        c.alpha_composite(im, ((20 - im.width) // 2, (20 - im.height) // 2))
        c.save(os.path.join(pp.RACINE, "assets/ui", nom))
        faits.append("ui/" + nom)
    lignes = COEUR.strip("\n").split("\n")
    im = Image.new("RGBA", (13, 12))
    for y, l in enumerate(lignes):
        for x, t in enumerate(l):
            if t in TEINTES:
                im.putpixel((x, y), TEINTES[t] + (255,))
    poser(im, "coeur.png")
    # une chèvre au bout de sa corde
    src = Image.open(os.path.join(pp.RACINE, "assets", DOSSIER, "chevre_blanche.png")).crop((0, 0, 64, 64))
    src = src.crop(src.getbbox())
    ch = pp.quantifier(pp.reduire(src, 15 / max(src.size)))
    im = Image.new("RGBA", (20, 20))
    im.alpha_composite(ch, (0, 18 - ch.height))
    for x, y in [(13, 9), (14, 10), (15, 10), (16, 9), (17, 8), (18, 6), (18, 5), (19, 4)]:
        im.putpixel((x, y), TEINTES["s"] + (255,))
        im.putpixel((x, y + 1), TEINTES["B"] + (255,))
    poser(im, "icone_mener.png")
    # trois piquets et leurs branches tressées
    im = Image.new("RGBA", (20, 20))
    for y0 in range(6, 16, 3):
        for x in range(20):
            for k, t in enumerate("cbn"):
                im.putpixel((x, y0 + k), TEINTES[t] + (255,))
    for i, x0 in enumerate((2, 9, 16)):
        for y in range(3, 19):
            devant = y < 6 or y > 14 or ((y - 6) // 3 + i) % 2 == 0
            if devant:
                for k, t in enumerate("sBn"):
                    if x0 + k < 20:
                        im.putpixel((x0 + k, y), TEINTES[t] + (255,))
    poser(im, "icone_barriere.png")
    return faits


def main(voulues=()):
    sauvages = {o["id"]: o for o in json.load(open(os.path.join(pp.RACINE, "data/objets/prehistoire.json")))["objets"]}
    chemin = os.path.join(pp.RACINE, "data/objets/elevage.json")
    objets = json.load(open(chemin))
    par_id = {o["id"]: o for o in objets["objets"]}
    os.makedirs(os.path.join(pp.RACINE, "assets", DOSSIER), exist_ok=True)
    faits = [mouflon(v) for v in ("", "_face", "_dos")]
    for bete, d in BETES.items():
        if voulues and bete not in voulues:
            continue
        sp = sauvages[d.get("dessin", d["de"])]["sprite"]
        for age, k in [("sprite", d["taille"]), ("petit", d["petit"])]:
            variantes, vues, taille = [], {}, None
            for robe, tons in d["robes"].items():
                nom = "%s/%s%s_%s" % (DOSSIER, bete, "_petit" if age == "petit" else "", robe)
                for vue, src in [("", sp["feuille"])] + [("_" + v, q["feuille"]) for v, q in sp["directions"].items()]:
                    im, taille = feuille(src, sp["cadre"], tons, k, d.get("cornes", {}).get(vue, 0) if age == "petit" or d.get("sans_cornes") else 0,
                                         d.get("laine", {}).get(robe), vue)
                    im.save(os.path.join(pp.RACINE, "assets", nom + vue + ".png"))
                    faits.append(nom + vue + ".png")
                variantes.append({"feuille": nom + ".png", "directions": {
                    v: {"feuille": "%s_%s.png" % (nom, v), "animations": q["animations"]} for v, q in sp["directions"].items()}})
            s = {"feuille": variantes[0]["feuille"], "cadre": [taille[0] // 2, taille[1] // 2],
                 "animations": sp["animations"], "directions": variantes[0]["directions"]}
            cible = par_id[bete] if age == "sprite" else par_id[bete]["elevage"]
            cible["sprite" if age == "sprite" else "sprite_petit"] = s
            par_id[bete]["elevage"]["robes" if age == "sprite" else "robes_petit"] = variantes
    pp.declarer(faits + pot_de_lait() + icones())
    with open(chemin, "w") as f:
        f.write(json.dumps(objets, indent=2, ensure_ascii=False) + "\n")
    print(len(faits), "feuilles")


if __name__ == "__main__":
    main(sys.argv[1:])
