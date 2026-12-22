"""Pièces de l'atelier détourées : PixelLab avait posé chaque ressource du lot 11 sur son propre bout de
cuir à contour noir, façon autocollant, alors que l'atelier est déjà une peau. Ce script retire ce cuir
des images brutes (bruts/lot11_atelier/), sans nouvelle génération, et réécrit assets/props/atelier/.
Il corrige aussi des dessins faux : le biface, dessiné comme un outil à manche.
À faire suivre de python3 outils/dessins_objets.py (livre, sac et icônes tirés des pièces).

Usage : python3 atelier_detoure.py            (toutes les pièces)
        python3 atelier_detoure.py planche    (contrôle : /tmp/atelier_detoure.png, rien n'est écrit)
"""
import glob, os, re, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
import palette_pl as pp

ICI = os.path.dirname(os.path.abspath(__file__))
BRUTS = os.path.join(ICI, "bruts", "lot11_atelier")
DOS = os.path.join(pp.RACINE, "assets", "props", "atelier")
OMBRE = (133, 86, 63, 255)
VOISINS = np.ones((3, 3))
REDESSINES = {"percuteur", "argile", "viande_crue", "herbes", "ocre"}   # refaits ou reteintés (outils/dessins_objets.py)

# cuir réduit à son seul contour : on garde ce qui est à l'intérieur
CONTOUR = set("eclat gravats_ocre hache_bronze hache_fer hache_polie hematite lunettes noix ocre pieces "
              "champignons lance mortier lampe_graisse poisson_cru".split())
# objet brun, de la teinte du cuir, mais bien fermé par son trait noir : on sépare par le trait
TRAIT = set("aiguille_aimantee argent argile bois faucille_bronze livre ostracon pic_fer silex soc "
            "tablette_argile viande_crue viande_cuite".split())
LES_DEUX = {"colle", "faucille"}                  # une partie se détache par le trait, l'autre par la teinte
ENTIER = {"panier", "papier", "peau"}             # posés sans cuir dès l'origine
UN_SEUL = set("cereales poisson_grille voile epieu soc faucille faucille_bronze bijou_or".split())
# même teinte et trait ouvert : découpe à la main (repère de l'image brute, 84 x 84)
DECOUPE = {
    "cuir": [(17, 9), (60, 7), (68, 12), (71, 15), (71, 60), (65, 67), (21, 67), (17, 62)],
    "tisane": [(21, 16), (24, 12), (42, 11), (61, 13), (64, 18), (62, 36), (57, 47), (49, 51), (36, 51), (28, 46), (23, 34)],
}
RONDS = {"roue": (41, 36, 34.5)}
MIETTES = {"arc": [(0, 0, 14, 84)]}               # restes de cuir isolés à effacer


def _brut(cle):
    return np.array(Image.open(os.path.join(BRUTS, cle + "_1.png")).convert("RGBA")).astype(float)


def _lumiere(a):
    return a[..., :3] @ np.array([.3, .59, .11])


def _profondeur(masque):
    return nd.distance_transform_edt(np.pad(masque, 1))[1:-1, 1:-1]


def _garder(masque, mini):
    lab, k = nd.label(masque, VOISINS)
    if k == 0:
        return masque
    tailles = nd.sum(masque, lab, range(1, k + 1))
    return np.isin(lab, [i + 1 for i in range(k) if tailles[i] >= mini])


def _plus_grand(masque):
    lab, k = nd.label(masque, VOISINS)
    return lab == 1 + int(np.argmax(nd.sum(masque, lab, range(1, k + 1))))


def _dans_le_contour(a):
    op, l = a[..., 3] > 128, _lumiere(a)
    plein = nd.binary_fill_holes(nd.binary_closing(np.pad(op, 3), VOISINS))[3:-3, 3:-3]
    prof = _profondeur(plein)
    g = _garder(op & (prof > 6), 20)
    g = g | nd.binary_dilation(g, iterations=6, mask=op & ((l >= 57) | (prof > 6)))
    return g | (nd.binary_dilation(g, VOISINS) & op)


def _par_le_trait(a, noir=45):
    op, l = a[..., 3] > 128, _lumiere(a)
    lab, k = nd.label(op & (l >= noir))
    bord = nd.binary_dilation(~np.pad(op, 1), iterations=4)[1:-1, 1:-1]
    zones = [((lab == i) & bord, np.median(a[lab == i][:, :3], axis=0)) for i in range(1, k + 1)]
    cuir = max(zones, key=lambda z: z[0].sum())[1]
    ids = []
    for i, (au_bord, teinte) in enumerate(zones):
        ecart = np.abs(teinte - cuir).max()
        if ecart < 14 or (au_bord.any() and ecart < 34):
            ids.append(i + 1)
    est_cuir = np.isin(lab, ids)
    g = op & (lab > 0) & ~est_cuir
    return _avec_trait(g, op & (lab == 0), est_cuir | ~op)


def _par_la_teinte(a, noir=45, tolerance=9):
    op, l, c = a[..., 3] > 128, _lumiere(a), a[..., :3]
    clair = op & (l >= noir)
    prof = _profondeur(op)
    bord = clair & (prof <= 4.5)
    bord &= np.abs(c - np.median(c[bord], axis=0)).max(-1) < 40
    teintes, n = np.unique((c[bord] // 6).astype(int), axis=0, return_counts=True)
    teintes = (teintes[n >= 2] if (n >= 2).any() else teintes) * 6 + 3
    ecart = np.sqrt(((c[..., None, :] - teintes[None, None]) ** 2).sum(-1)).min(-1)
    pareil = clair & (ecart <= tolerance)
    lab, k = nd.label(pareil)
    tailles = nd.sum(pareil, lab, range(1, k + 1))
    ids = [i for i in np.unique(lab[bord]) if i] + [i + 1 for i in range(k) if tailles[i] >= 40]
    cuir = np.isin(lab, ids)
    sombre = op & (l < noir + 12) & ~cuir
    plein = op & ~cuir & ~sombre
    lab, k = nd.label(nd.binary_dilation(plein, VOISINS) & op & ~cuir)
    tailles, fonds = nd.sum(plein, lab, range(1, k + 1)), nd.maximum(prof, lab, range(1, k + 1))
    g = np.isin(lab, [i + 1 for i in range(k) if tailles[i] >= 12 and fonds[i] > 5])
    g = _avec_trait(g, sombre, cuir | ~op)
    return _garder(g | (nd.binary_fill_holes(g) & ~cuir & op), 16)


def _avec_trait(g, noir, dehors):
    """Rend à l'objet son trait noir : celui qui est plus près de lui que du cuir."""
    a_lui, au_cuir = nd.distance_transform_edt(~g), nd.distance_transform_edt(~dehors)
    return g | (noir & (a_lui <= au_cuir) & (a_lui < 4))


def _nettoyer(a, g):
    """Retire les bouts du contour de cuir restés accrochés."""
    clair = _garder(g & (_lumiere(a) >= 57), 8)
    sombre = g & ~clair
    coeur = clair | (nd.binary_dilation(nd.binary_opening(sombre, VOISINS), VOISINS) & sombre)
    return _garder(coeur | (nd.binary_dilation(coeur, VOISINS) & sombre), 20)


def _detourer(cle):
    a = _brut(cle)
    op = a[..., 3] > 128
    if cle in ENTIER:
        g = op
    elif cle in DECOUPE:
        m = Image.new("1", (op.shape[1], op.shape[0]))
        ImageDraw.Draw(m).polygon(DECOUPE[cle], fill=1)
        g = op & np.array(m)
    elif cle in RONDS:
        cx, cy, r = RONDS[cle]
        y, x = np.mgrid[:op.shape[0], :op.shape[1]]
        g = op & ((x - cx) ** 2 + (y - cy) ** 2 <= r * r)
    elif cle in CONTOUR:
        g = _nettoyer(a, _dans_le_contour(a))
    elif cle in LES_DEUX:
        g = _nettoyer(a, _par_le_trait(a)) | _nettoyer(a, _par_la_teinte(a))
    else:
        g = _nettoyer(a, _par_le_trait(a) if cle in TRAIT else _par_la_teinte(a))
    if cle in UN_SEUL:
        g = _plus_grand(g)
    for x0, y0, x1, y1 in MIETTES.get(cle, []):
        lab, k = nd.label(g, VOISINS)
        for i in range(1, k + 1):
            ys, xs = np.where(lab == i)
            if xs.max() < x1 and xs.min() >= x0 and ys.min() >= y0 and ys.max() < y1:
                g = g & (lab != i)
    a[..., 3] = g * 255
    im = Image.fromarray(a.astype("uint8"))
    return im.crop(im.getbbox())


def _teinter(im, gris, clarte):
    """Rapproche une pierre du gris (0 à 1) et l'éclaircit."""
    a = np.array(im).astype(float)
    l = _lumiere(a)[..., None]
    trait = l < 45
    c = (a[..., :3] * (1 - gris) + l * gris) * clarte
    a[..., :3] = np.where(trait, a[..., :3], np.clip(c, 0, 255))
    return Image.fromarray(a.astype("uint8"))


def piece(cle):
    if cle == "biface":                 # une amande taillée sur ses deux faces, sans manche
        return _detourer("racloir")
    if cle == "racloir":                # un éclat large, couché, au tranchant retouché
        return _teinter(_detourer("eclat").transpose(Image.ROTATE_90), 0.6, 1.15)
    return _detourer(cle)


def aspects():
    r = {}
    for f in sorted(glob.glob(os.path.join(DOS, "*_[0-9].png"))):
        m = re.match(r"(.*)_(\d)\.png$", os.path.basename(f))
        if m.group(1) not in REDESSINES and os.path.exists(os.path.join(BRUTS, m.group(1) + "_1.png")):
            r.setdefault(m.group(1), []).append(int(m.group(2)))
    return r


def ecrire():
    faits = []
    for cle, nums in aspects().items():
        im = pp.quantifier(piece(cle))
        for n, a in enumerate(sorted(nums)):
            obj = im.transpose(Image.FLIP_LEFT_RIGHT) if n % 2 else im
            c = Image.new("RGBA", (160, 160))
            x, y = (160 - obj.width) // 2, (160 - obj.height) // 2 - 4
            masque = obj.split()[3].point(lambda v: 255 if v else 0)
            c.paste(Image.new("RGBA", obj.size, OMBRE), (x + 3, y + 4), masque)
            c.alpha_composite(obj, (x, y))
            nom = "props/atelier/%s_%d.png" % (cle, a)
            c.save(os.path.join(pp.RACINE, "assets", nom))
            faits.append(nom)
    pp.declarer(faits)
    print(len(faits), "pièces détourées")


def planche():
    cles, col, t = sorted(aspects()), 13, 104
    o = Image.new("RGBA", (col * t, (len(cles) // col + 1) * (t + 12)), (150, 90, 60, 255))
    d = ImageDraw.Draw(o)
    for i, k in enumerate(cles):
        im = piece(k)
        x, y = i % col * t, i // col * (t + 12)
        o.alpha_composite(im, (x + 8, y + 4))
        d.text((x + 2, y + t - 4), k, fill="white")
    o.save("/tmp/atelier_detoure.png")


if __name__ == "__main__":
    planche() if sys.argv[1:] == ["planche"] else ecrire()
