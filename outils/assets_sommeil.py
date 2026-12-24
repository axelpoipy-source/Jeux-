#!/usr/bin/env python3
"""Dormir (demandes d'Axel du 23/12 : « refais l'animation dormir dans le lit », puis « on dirait
3 images posées les unes sur les autres »).

Le dormeur est vu d'en haut, blotti sur le flanc, genoux ramassés. C'est le geste « ramasser » des
feuilles PixelLab du personnage : il plie les genoux, bascule sur le côté (images tournées une à
une, jamais de saut), puis respire. Mêmes traits, mêmes tenues, cheveux toujours marqués
(outils/pixellab/cles_apparence.py). Rien n'est plaqué par-dessus lui : le lit remonte sur son flanc
(des pixels du bord bas manquent, on y voit les feuilles) et son ombre le creuse.

Sorties, dans assets/sprites/sommeil/ : <personne>.png (une ligne par tenue, IMAGES en colonnes),
ombre_<personne>.png (mêmes lignes ; ombre large puis ombre de contact, que le jeu pose en
transparence), les lits à taille d'homme et z.png. La scène est décrite dans data/sommeil.json.
À relancer après toute régénération des feuilles de personnages ou des lits ; les palettes sont
déclarées ici même. Usage : python3 outils/assets_sommeil.py
"""
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SPRITES = os.path.join(RACINE, "assets", "sprites")
SORTIE = os.path.join(SPRITES, "sommeil")
C = 80                       # côté d'une image, en pixels fins
SOL, MILIEU = 77, 56         # ligne des pieds debout, ligne du milieu du lit
GENS = ["heros_pl", "tribu_pl_homme", "tribu_pl_femme", "tribu_pl_enfant"]
TENUES = ["", "_cape_fourrure", "_vetement_chaud", "_vetement_leger"]
IMAGES = ["plie_1", "plie_2", "plie_3", "bascule_1", "bascule_2", "bascule_3", "bascule_4", "ouvert", "expire", "mi", "inspire"]
# ligne du geste où il plie les genoux, de profil, et image où il est blotti : « ramasser », ou
# « boire » (à genoux) pour le chasseur, dont les cheveux et la cape cachent le visage s'il s'accroupit
PLIER = {"heros_pl": (7, 4), "heros_pl_cape_fourrure": (7, 4), "heros_pl_vetement_chaud": (3, 3), "heros_pl_vetement_leger": (3, 3)}
PAUPIERE, LISIERE = "682a2c", "32261e"
LIT = (60, 46)               # taille du matelas ; l'image a 48 px de haut (grille de 4 px)
LITS = {                     # nom -> [dessin PixelLab, tourné ?, coin et taille de sa matière, oreiller ?]
    "lit_feuilles_1": ("pl/lit_feuilles_pl_1.png", True, (11, 4, 28, 28), True),
    "lit_feuilles_2": ("pl/lit_feuilles_pl_2.png", True, (11, 4, 28, 28), True),
    "couche_feuilles_1": ("couche_feuilles_pl_1.png", True, (3, 4, 34, 28), False),
    "couche_feuilles_2": ("couche_feuilles_pl_1.png", True, (3, 4, 34, 28), False),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def ouvrir(nom):
    return Image.open(os.path.join(SPRITES, nom + ".png")).convert("RGBA")


# ------------------------------------------------------------------ le dormeur
def geste(feuille, ligne, image):
    """Une image du geste « ramasser », tournée vers la gauche et sans ce qu'il a dans les mains."""
    img = feuille.crop((image * C, ligne * C, (image + 1) * C, (ligne + 1) * C))
    a = np.array(img)
    if ligne == 7:                          # l'eau et son reflet
        c = a[..., :3].astype(int)
        a[(a[..., 3] > 0) & (c[..., 2] > c[..., 0] + 8) & (c[..., 2] > 90)] = 0
        haut = np.nonzero(a[..., 3].any(1))[0][0]
        clair = (a[..., 3] > 0) & (c.min(-1) > 130) & (c.max(-1) - c.min(-1) < 26)
        clair[:haut + 20] = clair[:, :40] = False
        a[clair] = 0
    bouts, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
    corps = 1 + int(np.argmax(ndimage.sum(bouts > 0, bouts, range(1, n + 1))))
    a[bouts != corps] = 0
    return Image.fromarray(a).transpose(Image.FLIP_LEFT_RIGHT)


def fermer(img):
    """Paupière baissée : le blanc de l'œil devient un trait."""
    img = img.copy()
    haut = img.getbbox()[1]
    for y in range(haut + 4, haut + 20):
        for x in range(C - 62, C - 44):
            r, v, b, a = img.getpixel((x, y))
            if a and min(r, v, b) > 140 and max(r, v, b) - min(r, v, b) < 90:
                img.putpixel((x, y), rgb(PAUPIERE))
    return img


def doubler(a):
    """Agrandit deux fois en suivant les diagonales (scale2x) : aucune couleur nouvelle."""
    code = (a.astype(np.uint32) * np.array([1, 256, 65536, 16777216], np.uint32)).sum(-1)
    p = np.pad(code, 1)
    h, b, g, d = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    o = np.repeat(np.repeat(code, 2, 0), 2, 1)
    o[0::2, 0::2] = np.where((g == h) & (g != b) & (h != d), h, code)
    o[0::2, 1::2] = np.where((h == d) & (h != g) & (d != b), d, code)
    o[1::2, 0::2] = np.where((g == b) & (g != h) & (b != d), g, code)
    o[1::2, 1::2] = np.where((b == d) & (b != g) & (d != h), d, code)
    return np.dstack([(o >> k) & 255 for k in (0, 8, 16, 24)]).astype(np.uint8)


def tourner(img, angle):
    """Rotation nette, sans mélange de couleurs."""
    if angle == 90:
        r = img.transpose(Image.ROTATE_90)
    else:
        a = np.array(img)
        for _ in range(3):
            a = doubler(a)
        r = Image.fromarray(a).rotate(angle, Image.NEAREST)
        a = np.array(r)[4::8, 4::8]
        r = Image.fromarray(a)
    return r.crop(r.getbbox())


def poser(img, x, y):
    """Le milieu de l'image en (x, y)."""
    out = Image.new("RGBA", (C, C))
    out.alpha_composite(img, (int(round(x - img.width / 2)), int(round(y - img.height / 2))))
    return out


def soulever(img, part):
    """Le flanc se gonfle : tout ce qui est au-dessus de la ligne « part » monte d'un pixel."""
    a = np.array(img)
    haut, bas = img.getbbox()[1], img.getbbox()[3]
    m = haut + int((bas - haut) * part)
    a[haut - 1:m - 1] = a[haut:m].copy()
    return Image.fromarray(a)


BRUIT = ndimage.gaussian_filter(np.random.default_rng(3).normal(size=(C, C)), 0.8)
BRUIT /= BRUIT.std()


def enfoncer(img):
    """Le lit remonte sur le bord bas du corps ; son contour noir s'adoucit au contact des feuilles."""
    a = np.array(img)
    plein = a[..., 3] > 0
    bord = plein & ~ndimage.binary_erosion(plein, np.ones((3, 3)))
    a[bord & (a[..., :3].max(-1) < 26)] = rgb(LISIERE)
    dessous = lambda n: plein & ~np.roll(plein, -n, 0)
    noye = (dessous(3) & (BRUIT > 0.35)) | (dessous(1) & (BRUIT > -0.4))
    noye[:, :img.getbbox()[0] + 17] = False           # le visage reste entier
    a[noye] = 0
    bouts, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
    for k in range(1, n + 1):                         # pas de pixel perdu dans les feuilles
        if (bouts == k).sum() < 12:
            a[bouts == k] = 0
    return Image.fromarray(a)


def personne(nom, sortie=None, feuilles=None):
    """feuilles : (feuille du personnage, feuille d'origine) par ligne ; par défaut, les TENUES.
    Les tenues d'époque passent les leurs (outils/assets_tenues_epoque.py)."""
    sortie = sortie or nom
    feuilles = feuilles or [(nom + t, nom + t) for t in TENUES]
    corps = Image.new("RGBA", (C * len(IMAGES), C * len(feuilles)))
    ombres = Image.new("RGBA", (C * 2, C * len(feuilles)))
    for r, (feuille, origine) in enumerate(feuilles):
        f = ouvrir(feuille)
        ligne, n = PLIER.get(origine, (3, 4))
        vues = [geste(f, ligne, k) for k in (1, 2, 3)]
        pose = geste(f, ligne, n)
        b = pose.getbbox()
        debut = np.array([(b[0] + b[2]) / 2, (b[1] + b[3]) / 2])
        for k, angle in enumerate((0, 24, 48, 70)):
            t = angle / 90.0
            im = tourner(pose, angle) if angle else pose.crop(b)
            x, y = debut * (1 - t) + np.array([C / 2, MILIEU]) * t
            vues.append(poser(im, x, y))
        ouvert = poser(tourner(pose, 90), C / 2, MILIEU)
        clos = poser(tourner(fermer(pose), 90), C / 2, MILIEU)
        vues += [enfoncer(ouvert), enfoncer(clos), enfoncer(soulever(clos, 0.3)), enfoncer(soulever(clos, 0.55))]
        for c, im in enumerate(vues):
            corps.paste(im, (c * C, r * C))
        plein = np.array(clos)[..., 3] > 0
        visible = np.array(vues[-3])[..., 3] > 0
        fait = ndimage.binary_closing(np.pad(plein, 12), np.ones((3, 3)), 5)[12:-12, 12:-12]
        flou = ndimage.gaussian_filter(np.maximum(np.roll(fait, (3, 2), (0, 1)), fait).astype(float), 1.4)
        for c, seuil in enumerate((0.22, 0.62)):
            o = np.zeros((C, C, 4), np.uint8)
            o[(flou > seuil) & ~(plein & ~visible)] = rgb("1b1a24")
            ombres.paste(Image.fromarray(o), (c * C, r * C))
    corps.save(os.path.join(SORTIE, sortie + ".png"))
    ombres.save(os.path.join(SORTIE, "ombre_%s.png" % sortie))


# ------------------------------------------------------------------ lits, z
def recoudre(src, l, h, graine, bloc=13, joint=5):
    """Une nappe l x h de la matière src : morceaux tirés au sort, cousus là où ils se ressemblent."""
    rng = np.random.default_rng(graine)
    s = src[..., :3].astype(int)
    out = np.zeros((h + bloc, l + bloc, 3), int)
    pas = bloc - joint
    for y in range(0, h, pas):
        for x in range(0, l, pas):
            choix = []
            for _ in range(60):
                j, i = rng.integers(0, s.shape[0] - bloc + 1), rng.integers(0, s.shape[1] - bloc + 1)
                p = s[j:j + bloc, i:i + bloc]
                e = ((p - out[y:y + bloc, x:x + bloc]) ** 2).sum(-1)
                choix.append(((e[:, :joint].sum() if x else 0) + (e[:joint].sum() if y else 0), len(choix), p, e))
            _, _, p, e = min(choix, key=lambda c: c[:2])
            garde = np.ones((bloc, bloc), bool)
            if x:
                garde &= couture(e[:, :joint], bloc)
            if y:
                garde &= couture(e[:joint].T, bloc).T
            out[y:y + bloc, x:x + bloc][garde] = p[garde]
    return out[:h, :l].astype(np.uint8)


def couture(e, bloc):
    """Le chemin de moindre écart, de haut en bas : vrai à droite du chemin."""
    n, m = e.shape
    cout = e.astype(float).copy()
    for y in range(1, n):
        for x in range(m):
            cout[y, x] += cout[y - 1, max(0, x - 1):x + 2].min()
    g = np.ones((bloc, bloc), bool)
    x = int(cout[-1].argmin())
    for y in range(n - 1, -1, -1):
        g[y, :x] = False
        if y:
            a = max(0, x - 1)
            x = a + int(cout[y - 1, a:x + 2].argmin())
    return g


def ranger(im, nom):
    out = Image.new("RGBA", (60, 48))
    out.paste(im, (0, 48 - im.height))
    out.save(os.path.join(SORTIE, nom + ".png"))


def lit(nom, source, tourne, zone, oreiller, graine):
    img = ouvrir(source[:-4])
    if tourne:
        img = img.transpose(Image.ROTATE_90)
    src = np.array(img)
    x, y, l, h = zone
    mat = src[y:y + h, x:x + l]
    teintes = np.unique(mat[mat[..., 3] > 0][:, :3], axis=0)
    lum = lambda c: c[..., 0] * 0.3 + c[..., 1] * 0.59 + c[..., 2] * 0.11
    L, H = LIT
    n = recoudre(mat, L, H, graine)
    # contour en feuilles qui dépassent, bourrelet éclairé en haut à gauche, ombré en bas à droite
    yy, xx = np.mgrid[:H, :L]
    b = np.random.default_rng(graine + 9).normal(size=(H, L))
    b = ndimage.gaussian_filter(b, 0.7)
    b /= b.std()
    forme = np.abs((xx - L / 2 + 0.5) / (L / 2 - 1.5)) ** 3.4 + np.abs((yy - H / 2 + 0.5) / (H / 2 - 1.5)) ** 3.4 + b * 0.10 < 1
    bouts, k = ndimage.label(forme)
    forme = bouts == 1 + int(np.argmax(ndimage.sum(forme, bouts, range(1, k + 1))))
    loin = ndimage.distance_transform_edt(np.pad(forme, 1))[1:-1, 1:-1]
    bosse = ndimage.gaussian_filter(np.sqrt(np.clip(loin / 6.0, 0, 1)), 1.0)
    gy, gx = np.gradient(bosse)
    eclat = 1.0 + 1.1 * (gx * 0.6 + gy * 0.9) - 0.62 * (loin <= 1.0)
    voulu = np.clip(n * eclat[..., None], 0, 255)
    ecart = ((voulu[:, :, None, :] - teintes[None, None].astype(float)) ** 2 * np.array([0.3, 0.59, 0.11])).sum(-1)
    n = teintes[ecart.argmin(-1)]
    out = np.zeros((H, L, 4), np.uint8)
    out[forme, :3], out[forme, 3] = n[forme], 255
    im = Image.fromarray(out)
    if oreiller:
        # la peau roulée du dessin d'origine, agrandie et glissée sous la tête
        o = img.crop(img.getbbox()).crop((0, 9, 9, 27)).resize((13, 22), Image.NEAREST)
        a = np.array(o)
        fond = np.isin(a[..., 0].astype(int) + a[..., 2], [0])
        a[fond & (a[..., 3] == 0)] = 0
        im.alpha_composite(Image.fromarray(a), (3, 17))
    ranger(im, nom)


def peau(nom, source):
    """La peau étendue, à taille d'homme : ses lignes et colonnes sont doublées de loin en loin."""
    img = ouvrir(source)
    img = img.crop(img.getbbox())
    img = img.resize((56, 44), Image.NEAREST)
    out = Image.new("RGBA", LIT)
    out.paste(img, (2, 1))
    ranger(out, nom)


def lettre_z():
    """Le petit « z » du sommeil, ombré pour se lire de jour comme de nuit."""
    corps = ["#####", "...#.", "..#..", ".#...", "#####"]
    im = Image.new("RGBA", (8, 8))
    plein = {(x + 1, y + 1) for y, l in enumerate(corps) for x, c in enumerate(l) if c == "#"}
    for x in range(8):
        for y in range(8):
            if (x, y) in plein:
                im.putpixel((x, y), rgb("e2dabf"))
            elif (x - 1, y - 1) in plein or (x, y - 1) in plein:
                im.putpixel((x, y), rgb("31212b"))
    im.save(os.path.join(SORTIE, "z.png"))


def declarer():
    """Les dessins gardent les familles de couleurs de leurs personnages : on les y déclare."""
    noms = ["sprites/sommeil/%s" % f for f in sorted(os.listdir(SORTIE)) if f.endswith(".png")]
    for fichier in ("prehistoire_pixellab", "apparence"):
        chemin = os.path.join(RACINE, "data", "palettes", fichier + ".json")
        texte = open(chemin, encoding="utf-8").read()
        d = json.loads(texte)
        d["assets"] = [n for n in d["assets"] if not n.startswith("sprites/sommeil/")] + noms
        indent = 1 if texte.startswith("{\n \"") else 2
        with open(chemin, "w", encoding="utf-8") as s:
            json.dump(d, s, ensure_ascii=False, indent=indent)
            s.write("\n" if texte.endswith("\n") else "")


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    for nom in GENS:
        personne(nom)
    for k, (nom, (source, tourne, zone, oreiller)) in enumerate(LITS.items()):
        lit(nom, source, tourne, zone, oreiller, 20 + k)
    peau("couche_peaux_1", "couche_peaux_pl_1")
    peau("couche_peaux_2", "couche_peaux_pl_2")
    lettre_z()
    declarer()
