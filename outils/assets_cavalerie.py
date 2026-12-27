#!/usr/bin/env python3
"""Chevaux de guerre (idée 4 de la guerre, 26/12) : le cheval PixelLab, sellé et bridé.

- sprites/guerre/cheval_monte.png, _face, _dos : bride, rênes et jambes du cavalier. Trois lignes : repos, trot, galop ;
- sprites/guerre/cheval_attele.png, _face, _dos : bride et collier, pour tirer un char ;
- sprites/guerre/tapis.png, _face, _dos : le tapis de selle, en clair, que le jeu teint à la couleur du camp ;
- sprites/antiquite/ecurie.png : l'écurie, trois stalles sous un toit de bardeaux (outils/relief.py) ;
- props/atelier/cheval_selle_0.png, char_guerre_0.png et leurs miroirs (relancer outils/dessins_objets.py) ;
- ui/bataille/cavalier.png, char.png, ui/armee/vide_monture.png ;
- data/montures.json : où s'assoit le cavalier, image par image (scripts/monte.gd).

Usage : python3 outils/assets_cavalerie.py [planche]   puis godot --headless --path . --import
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import relief as R
from icones_fines import P, PALETTES, RACINE
from moulins_relief import bardeaux, bois
from relief import boite, cone

ASSETS = os.path.join(RACINE, "assets")
CASE = 104
# la ligne et les colonnes de la feuille d'origine qu'on garde : au départ, le cheval se met encore en route
LIGNES = [("repos", 0, range(0, 8)), ("trot", 1, range(1, 9)), ("galop", 2, range(5, 9))]
LARGE = 8
NOIR, CUIR, CUIR_S, CUIR_C = P["nuit_1"], P["terre_2"], P["terre_1"], P["terre_4"]
PEAU, PEAU_S = P["peau_3"], P["peau_2"]
LAINE = [P["gris_4"], P["gris_5"], P["ciel_4"]]


def rgba(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,) if isinstance(c, str) else tuple(int(v) for v in c[:3]) + (255,)


def seul(a):
    """Le cheval sans les grains perdus autour."""
    m, n = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
    if n:
        a[m != 1 + int(np.argmax(np.bincount(m.ravel())[1:]))] = 0
    return a


def haut(m, x):
    y = np.nonzero(m[:, x])[0]
    return int(y.min()) if y.size else CASE


def membre(d, pts, l, c, bord=NOIR):
    d.line(pts, fill=rgba(bord), width=l + 2, joint="curve")
    d.line(pts, fill=rgba(c), width=l, joint="curve")


def jambe(im, tapis, hanche, genou, pied, bout):
    """La jambe nue du cavalier, chaussée haut ; elle passe devant le tapis."""
    j = Image.new("RGBA", (CASE, CASE))
    d = ImageDraw.Draw(j)
    membre(d, [hanche, genou, pied], 5, PEAU)
    d.line([(genou[0] - 1, genou[1] + 1), (pied[0] - 2, pied[1])], fill=rgba(PEAU_S), width=1)
    mi = ((genou[0] + 2 * pied[0]) // 3, (genou[1] + 2 * pied[1]) // 3)
    membre(d, [mi, pied, bout], 4, CUIR_S)
    d.line([mi, (pied[0], pied[1] - 1)], fill=rgba(CUIR), width=1)
    im.paste(j, (0, 0), j)
    t = np.array(tapis)
    t[np.array(j)[..., 3] > 0] = 0
    return Image.fromarray(t)


def lainage(tapis, m, poly, bord=2):
    """Une étoffe posée sur la bête : elle ne dépasse que d'un pixel au-dessus de son dos."""
    z = Image.new("L", (CASE, CASE))
    ImageDraw.Draw(z).polygon(poly, fill=255)
    z = (np.array(z) > 0) & ndimage.binary_dilation(m, iterations=1)
    bas = z & ~ndimage.binary_erosion(z, iterations=bord, border_value=0)
    t = np.array(tapis)
    y, x = np.nonzero(z)
    t[y, x] = rgba(LAINE[1])
    t[bas] = rgba(LAINE[2])
    t[z & ~np.roll(z, 1, 1)] = rgba(LAINE[0])
    t[z & ~np.roll(z, -1, 0)] = rgba(NOIR)
    return Image.fromarray(t)


def profil(a, monte):
    m = a[..., 3] > 0
    im, tapis = Image.fromarray(a), Image.new("RGBA", (CASE, CASE))
    d = ImageDraw.Draw(im)
    x = 47                                                # le creux du dos
    y = min(haut(m, x), haut(m, x - 3))
    xs = np.nonzero(m[:50].any(0))[0].max()                # le bout du museau
    ym = int(np.mean(np.nonzero(m[:60, xs - 1])[0]))
    for k in range(-5, 5):                                # muserolle et montant de bride
        for px, py in ((xs - 6, ym + k), (xs - 12 + (k + 5) // 5, ym - 5 + k)):
            if m[py, px]:
                im.putpixel((px, py), rgba(CUIR if k % 3 else CUIR_C))
    d.line([(xs - 6, ym + 3), (xs - 16, ym + 13), (x + 12, y - 1)], fill=rgba(CUIR_S), width=1)
    if not monte:                                          # le joug et la sangle de poitrail
        g = x + 11
        d.line([(g, y - 3), (g + 2, y + 22)], fill=rgba(CUIR), width=3)
        d.line([(g + 1, y - 3), (g + 3, y + 22)], fill=rgba(CUIR_C), width=1)
        d.line([(g + 1, y + 12), (x - 24, y + 14)], fill=rgba(CUIR), width=2)
        return im, tapis, (x, y)
    tapis = lainage(tapis, m, [(x - 12, y - 3), (x + 9, y - 3), (x + 9, y + 12), (x - 13, y + 12)])
    d.line([(x - 1, y + 13), (x - 1, y + 25)], fill=rgba(CUIR_S), width=2)
    tapis = jambe(im, tapis, (x + 1, y + 1), (x + 9, y + 11), (x + 5, y + 26), (x + 9, y + 27))
    return im, tapis, (x, y)


def face(a, monte):
    m = a[..., 3] > 0
    im, tapis = Image.fromarray(a), Image.new("RGBA", (CASE, CASE))
    d = ImageDraw.Draw(im)
    x = 44                                                # derrière l'encolure
    y = haut(m, 33) + 2
    tete = np.nonzero(m[:40].any(0))[0].max()
    yt = haut(m, tete - 6)
    for k in range(-7, 5):                                # la muserolle barre le chanfrein
        px, py = tete - 7 + k, yt + 19
        if 0 <= px < CASE and m[py, px]:
            im.putpixel((px, py), rgba(CUIR if k % 3 else CUIR_C))
    if not monte:
        for k in range(-14, 18):
            px, py = 54 + k, y + 18 + abs(k) // 4
            if m[py, px]:
                im.putpixel((px, py), rgba(CUIR_C))
                im.putpixel((px, py + 1), rgba(CUIR))
        return im, tapis, (x, y)
    tapis = lainage(tapis, m, [(x - 17, y - 5), (x + 2, y - 5), (x + 4, y + 11), (x - 15, y + 11)])
    tapis = jambe(im, tapis, (x - 1, y + 1), (x - 6, y + 11), (x - 5, y + 25), (x - 4, y + 28))
    return im, tapis, (x, y)


def dos(a, monte):
    m = a[..., 3] > 0
    im, tapis = Image.fromarray(a), Image.new("RGBA", (CASE, CASE))
    d = ImageDraw.Draw(im)
    y = next(k for k in range(34, 70) if m[k].sum() >= 26 or np.ptp(np.nonzero(m[k])[0]) >= 27) - 1      # le haut de la croupe
    corps = np.nonzero(m[y + 8])[0]
    x = int((corps.min() + corps.max()) / 2)
    if not monte:
        for px in range(corps.min(), corps.max() + 1):
            if m[y + 6, px]:
                im.putpixel((px, y + 6), rgba(CUIR))
        return im, tapis, (x, y)
    tapis = lainage(tapis, m, [(corps.min() - 1, y - 6), (corps.max() + 1, y - 6), (corps.max() + 1, y + 7), (corps.min() - 1, y + 7)])
    for s, bx in ((-1, corps.min()), (1, corps.max())):   # une jambe de chaque côté
        tapis = jambe(im, tapis, (int(bx) - s * 5, y), (int(bx) - s, y + 9), (int(bx), y + 23), (int(bx), y + 24))
    return im, tapis, (x, y)


# ------------------------------------------------------------------ l'écurie
def ecurie():
    s = R.Scene()
    l, p, h = 66, 27, 66                                  # demi-longueur, demi-profondeur, hauteur des murs
    s.plus(boite((0, 0, 1.5), (l + 3, p + 3, 1.5)), (120, 96, 72))
    s.plus(boite((0, p, h / 2), (l, 2, h / 2)), bois((112, 78, 50), 2, 9, 3))
    for x in (-l, l):
        s.plus(boite((x, 0, h / 2), (2, p, h / 2)), bois((128, 90, 58), 2, 8, 5))
    for k in range(4):                                    # les poteaux et les cloisons des stalles
        x = -l + k * 2 * l / 3
        s.plus(cone((x, -p, 0), (x, -p, h + 2), 3.2, 2.8), bois((138, 100, 66), 2, 12, 7 + k))
        if 0 < k < 3:
            s.plus(boite((x, -2, 20), (1.6, p - 3, 20)), bois((104, 72, 48), 2, 7, 15 + k))
    for k in range(3):                                    # les demi-portes
        x = -l + (k + 0.5) * 2 * l / 3
        s.plus(boite((x, -p - 0.5, 15), (18, 1.5, 13)), bois((146, 106, 70), 2, 6, 20 + k))
        s.plus(cone((x - 18, -p - 2.4, 5), (x + 18, -p - 2.4, 25), 1.4), bois((104, 72, 48), 0, 9, 24))
    s.plus(cone((-l - 2, -p, h + 3), (l + 2, -p, h + 3), 3), bois((104, 72, 48), 0, 12, 28))
    n = np.hypot(p + 11, 27)
    for c in (-1, 1):
        m = R.rot("x", -c * np.degrees(np.arctan2(27, p + 11)))
        s.plus(boite((0, c * (p + 11) / 2, h + 31 - 13.5), (l + 8, n / 2 + 1, 1.4), m),
               bardeaux((0, 0, h + 31), (0, c * (p + 11) / n, -27 / n), (1, 0, 0), 41 + c, ((112, 88, 66), (96, 74, 58), (126, 100, 74), (84, 64, 52)), rang=6, larg=6))
    s.plus(cone((-l - 9, 0, h + 32), (l + 9, 0, h + 32), 1.9), bois((92, 64, 44), 0, 9))
    s.plus(boite((-34, -p - 15, 5), (18, 5, 5)), bois((124, 88, 58), 0, 7, 31))     # l'auge
    s.plus(boite((-34, -p - 15, 9.6), (16, 3.4, 1.2)), (196, 164, 96))
    for q in ((40, -p - 14, 7, 9), (52, -p - 17, 5, 7)):      # le foin
        s.plus(R.boule((q[0], q[1], q[2] - 2), (q[3], q[3] * 0.8, q[2])), (190, 160, 88))
    taille, pied = (184, 160), (88, 118)
    im = R.rendre(s, taille, ((0, 0, 0), pied), yaw=-24, pitch=30, ombre=0.35, portee=260, recul=(30, 110, 0.35))
    face_ = Image.open(os.path.join(ASSETS, "sprites/guerre/cheval_attele_face.png")).convert("RGBA")
    r, pr = R.rot("z", 24), np.radians(30)
    for k in (0, 2):                                      # deux têtes au-dessus des portes
        q = r @ np.array([-l + (k + 0.5) * 2 * l / 3, -p, 28.0], np.float32)
        x, y = pied[0] + q[0], pied[1] - (q[1] * np.sin(pr) + q[2] * np.cos(pr))
        tete = np.array(face_.crop((0, 0, CASE, 68)))
        yy, xx = np.mgrid[:68, :CASE]
        tete[(xx < 46) | (yy > 60 + (xx - 46) * 0.12)] = 0    # l'encolure et la tête seulement
        t = Image.fromarray(tete)
        im.alpha_composite(t.crop((0, 30, CASE, 68)), (int(x) - 60, int(y) - 33))
    return im


# ------------------------------------------------------------------ pièces et signes
def permis(im):
    return R.couleurs(im)


def pieces():
    base = Image.open(os.path.join(ASSETS, "sprites/guerre/cheval_attele.png")).convert("RGBA").crop((0, 0, CASE, CASE))
    m = np.array(base)[..., 3] > 0
    t = np.array(lainage(Image.new("RGBA", (CASE, CASE)), m, [(35, 41), (56, 41), (56, 57), (34, 57)])).astype(float)
    t[..., :3] *= (0.75, 0.3, 0.25)                        # le tapis des nôtres
    base.alpha_composite(permis(Image.fromarray(t.astype(np.uint8))))
    char = Image.open(os.path.join(ASSETS, "sprites/caravanes/char_guerre.png")).convert("RGBA").crop((0, 0, 112, 88))
    return {"cheval_selle": base.crop(base.getbbox()), "char_guerre": char.crop(char.getbbox())}


def au_carre(im, cote):
    """Tient dans un carré, sans demi-teinte."""
    k = min(1.0, cote / max(im.size))
    if k < 1.0:
        im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
        a = np.array(im)
        a[..., 3] = np.where(a[..., 3] > 120, 255, 0)
        a[a[..., 3] == 0] = 0
        im = permis(Image.fromarray(a))
    o = Image.new("RGBA", (cote, cote))
    o.paste(im, ((cote - im.width) // 2, (cote - im.height) // 2))
    return o


def rogner4(im):
    o = Image.new("RGBA", ((im.width + 3) // 4 * 4, (im.height + 3) // 4 * 4))
    o.paste(im, ((o.width - im.width) // 2, o.height - im.height))
    return o


def signes():
    im = ecurie()
    faits = {"sprites/antiquite/ecurie.png": rogner4(im.crop(im.getbbox()))}
    p = pieces()
    for nom, im in p.items():
        faits["props/atelier/%s_0.png" % nom] = rogner4(im)
        faits["props/atelier/%s_1.png" % nom] = rogner4(im.transpose(Image.FLIP_LEFT_RIGHT))
    faits["ui/bataille/cavalier.png"] = au_carre(p["cheval_selle"], 48)
    faits["ui/bataille/char.png"] = au_carre(p["char_guerre"], 48)
    v = np.array(au_carre(p["cheval_selle"], 36))
    m = v[..., 3] > 0
    v[m, :3] = P["terre_3"]
    v[m & ~ndimage.binary_erosion(m), :3] = P["terre_2"]
    faits["ui/armee/vide_monture.png"] = Image.fromarray(v)
    for rel, im in faits.items():
        im.save(os.path.join(ASSETS, rel))
    return list(faits)


def declarer(faits):
    """Aux palettes de l'âge et du cheval PixelLab (tests/test_assets.gd)."""
    for f in ("antiquite.json", "antiquite_pixellab.json", "prehistoire_pixellab.json"):
        chemin = os.path.join(PALETTES, f)
        texte = open(chemin, encoding="utf-8").read()
        avant = json.loads(texte)["assets"]
        for marge in (1, 2):                              # le reste du fichier garde sa mise en page
            def ecrire(liste):
                return json.dumps(liste, ensure_ascii=False, indent=marge).replace("\n", "\n" + " " * marge)
            if ecrire(avant) in texte:
                texte = texte.replace(ecrire(avant), ecrire(sorted(set(avant) | set(faits))))
                break
        else:
            raise SystemExit("liste des images introuvable : " + f)
        with open(chemin, "w", encoding="utf-8") as s:
            s.write(texte)


def main():
    faits = []
    places = {}
    for nom, vue, peindre in (("", "profil", profil), ("_face", "face", face), ("_dos", "dos", dos)):
        src = Image.open(os.path.join(ASSETS, "sprites/cheval_pl%s.png" % nom)).convert("RGBA")
        feuilles = {k: Image.new("RGBA", (LARGE * CASE, 3 * CASE)) for k in ("cheval_monte", "cheval_attele", "tapis")}
        for ligne, (allure, rang, cols) in enumerate(LIGNES):
            suivi = []
            for k, c in enumerate(cols):
                if vue != "profil" and allure == "repos" and c > 0:
                    break
                a = seul(np.array(src.crop((c * CASE, rang * CASE, (c + 1) * CASE, (rang + 1) * CASE))))
                for f, monte in (("cheval_monte", True), ("cheval_attele", False)):
                    im, tapis, (x, y) = peindre(a.copy(), monte)
                    feuilles[f].paste(im, (k * CASE, ligne * CASE))
                    if monte:
                        feuilles["tapis"].paste(tapis, (k * CASE, ligne * CASE))
                        suivi.append([(x - CASE / 2) / 2, (y - CASE) / 2])
            places.setdefault(allure, {})[vue] = suivi
        for f, im in feuilles.items():
            t = np.array(im)
            t[t[..., 3] > 0, 3] = 255
            Image.fromarray(t).save(os.path.join(ASSETS, "sprites/guerre/%s%s.png" % (f, nom)))
            faits.append("sprites/guerre/%s%s.png" % (f, nom))
    with open(os.path.join(RACINE, "data/montures.json"), "w") as s:
        s.write(json.dumps({"note": "Écrit par outils/assets_cavalerie.py : où s'assoit le cavalier, en unités du monde depuis les sabots, image par image.",
                            "assise": places}, ensure_ascii=False) + "\n")
    faits += signes()
    declarer(faits)
    print(len(faits), "images")


def planche():
    out = Image.new("RGBA", (LARGE * CASE, 12 * CASE), (98, 110, 66, 255))
    y = 0
    for nom in ("", "_face", "_dos"):
        for f in (("cheval_monte", "tapis"), ("cheval_attele",)):
            for k in f:
                im = Image.open(os.path.join(ASSETS, "sprites/guerre/%s%s.png" % (k, nom)))
                if k == "tapis":
                    a = np.array(im).astype(float)
                    a[..., :3] *= np.array([0.75, 0.3, 0.25])
                    im = Image.fromarray(a.astype(np.uint8))
                im = im.crop((0, 0 if f[0] == "cheval_monte" else CASE * 2, LARGE * CASE, 3 * CASE if f[0] == "cheval_monte" else 3 * CASE))
                out.paste(im, (0, y), im)
            y += CASE * (3 if f[0] == "cheval_monte" else 1)
    out.crop((0, 0, 416, y)).resize((832, y * 2), Image.NEAREST).save("/tmp/chevaux.png")


if __name__ == "__main__":
    main()
    if "planche" in sys.argv:
        planche()
