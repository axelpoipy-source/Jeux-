#!/usr/bin/env python3
"""Bâtiments à l'échelle (Axel, 24/12 : « il y a aucune notion de proportion »).

Repère : le personnage fait 30 unités de haut, soit 1,70 m. Trois règles :
- ce qu'on manie (four, foyer, établi, nasse) est à sa vraie taille ;
- une habitation est resserrée, comme dans tout jeu vu d'en haut, mais sa porte fait au moins les deux
  tiers du personnage ;
- un monument (tour d'horloge, thermes, agora, haut fourneau) dépasse nettement une maison.

« facteur » dans outils/echelle/batiments.json agrandit ou réduit le dessin d'origine, gardé dans
outils/echelle/sources/. Aucune couleur nouvelle : les pixels sont affinés huit fois en suivant les diagonales
(Scale2x), puis chaque pixel d'arrivée prend la teinte la plus présente sous lui ; il n'y a donc ni flou ni
gros pixels. Le cadre, les flammes et la porte des objets suivent.

Un bâtiment redessiné dans assets/ à sa taille d'origine devient tout seul la nouvelle source. Pour un
nouveau bâtiment, ajouter son id avec son facteur : le reste se remplit au premier passage.

Usage : python3 outils/echelle_batiments.py   puis assets_chantiers.py, assets_perils.py et emprises.py.
Contrôle : python3 outils/echelle_batiments.py --planche sortie.png ; tests/test_echelle.gd.
"""
import glob
import json
import os
import re
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")
DOSSIER = os.path.join(RACINE, "outils", "echelle")
REGISTRE = os.path.join(DOSSIER, "batiments.json")
INTERIEURS = os.path.join(RACINE, "data", "carte", "interieurs.json")
ART = 2           # Donnees.ECHELLE_ART


def registre():
    return json.load(open(REGISTRE, encoding="utf-8"))


def facteur(ident):
    return float(registre()["batiments"].get(ident, {}).get("facteur", 1.0))


# ------------------------------------------------------------------ dessin
def _scale2x(a):
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
    haut, gauche, droite, bas = p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[2:, 1:-1]

    def eg(x, y):
        return (x == y).all(-1)
    out = np.repeat(np.repeat(a, 2, 0), 2, 1)
    coin = ~eg(haut, bas) & ~eg(gauche, droite)
    for c, m, (dy, dx) in ((gauche, eg(gauche, haut), (0, 0)), (droite, eg(haut, droite), (0, 1)),
                           (gauche, eg(gauche, bas), (1, 0)), (droite, eg(bas, droite), (1, 1))):
        out[dy::2, dx::2][coin & m] = c[coin & m]
    return out


def mettre(img, l, h):
    """L'image en l x h pixels, sans couleur nouvelle ni bord flou."""
    a = np.asarray(img.convert("RGBA")).copy()
    a[a[..., 3] < 128] = 0
    if (a.shape[1], a.shape[0]) == (l, h):
        return Image.fromarray(a)
    for _ in range(3):
        a = _scale2x(a)
    ys = np.linspace(0, a.shape[0], h + 1).round().astype(int)
    xs = np.linspace(0, a.shape[1], l + 1).round().astype(int)
    code = a.astype(np.uint32) @ np.array([1 << 24, 1 << 16, 1 << 8, 1], np.uint32)
    out = np.zeros((h, l, 4), np.uint8)
    for y in range(h):
        for x in range(l):
            u, n = np.unique(code[ys[y]:ys[y + 1], xs[x]:xs[x + 1]], return_counts=True)
            c = int(u[n.argmax()])
            out[y, x] = (c >> 24, c >> 16 & 255, c >> 8 & 255, c & 255)
    return Image.fromarray(out)


def affiner(img, k, graine):
    """Un dessin très agrandi retrouve le trait et le grain des autres : contour ramené à un pixel, et
    un pixel sur cinq d'une matière prend une teinte voisine du dessin, un peu plus claire ou sombre."""
    a = np.asarray(img).copy()
    op = a[..., 3] > 0
    lum = a[..., :3] @ np.array((0.3, 0.59, 0.11))
    noir = op & (lum < 46)
    fond = nd.distance_transform_edt(np.pad(op, 1))[1:-1, 1:-1]
    trop = noir & (fond > 1.0) & (fond <= k + 0.3)
    _, (iy, ix) = nd.distance_transform_edt(~(op & ~noir), return_indices=True)
    a[trop] = a[iy[trop], ix[trop]]
    # le grain, seulement au milieu d'une matière : les arêtes et les joints restent nets
    teintes = np.unique(a[op][:, :3], axis=0).astype(float)
    L = teintes @ np.array((0.3, 0.59, 0.11))
    rng = np.random.default_rng(sum(map(ord, graine)))
    tirage, sens = rng.random(op.shape), rng.random(op.shape) < 0.5
    code = a[..., 0].astype(int) << 16 | a[..., 1].astype(int) << 8 | a[..., 2]
    voisine = {}
    for c in np.unique(code[op]):
        t = np.array((c >> 16, c >> 8 & 255, c & 255), float)
        l = t @ np.array((0.3, 0.59, 0.11))
        for clair in (False, True):
            ok = (L > l * 1.06 + 2) & (L < l * 1.3 + 4) if clair else (L < l * 0.95 - 2) & (L > l * 0.76 - 4)
            e = np.abs((teintes - L[:, None]) - (t - l)).sum(1) + np.where(ok, 0, 999)
            voisine[(int(c), clair)] = teintes[e.argmin()] if e.min() < 30 else t
    plat = op & (tirage < 0.2) & (lum > 60)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        plat &= np.roll(code, (dy, dx), (0, 1)) == code
    for y, x in np.argwhere(plat):
        a[y, x, :3] = voisine[(int(code[y, x]), bool(sens[y, x]))]
    return Image.fromarray(a)


def cadre_mis(cadre, k):
    """Taille en unités, paire : la largeur en pixels d'art reste un multiple de 4."""
    return [int(2 * round(v * k / 2)) for v in cadre]


def feuille(rel, cadre, k):
    """Remet à l'échelle toutes les cases d'une planche."""
    source = os.path.join(DOSSIER, "sources", rel)
    jeu = os.path.join(ASSETS, rel)
    im = Image.open(jeu)
    if not os.path.isfile(source) or (k != 1.0 and im.size == Image.open(source).size):
        os.makedirs(os.path.dirname(source), exist_ok=True)
        shutil.copyfile(jeu, source)
    im = Image.open(source).convert("RGBA")
    l, h = cadre[0] * ART, cadre[1] * ART
    assert im.width % l == 0 and im.height % h == 0, (rel, im.size, cadre)
    nl, nh = (v * ART for v in cadre_mis(cadre, k))
    out = Image.new("RGBA", (im.width // l * nl, im.height // h * nh))
    for j in range(im.height // h):
        for i in range(im.width // l):
            case = mettre(im.crop((i * l, j * h, (i + 1) * l, (j + 1) * h)), nl, nh)
            out.paste(affiner(case, k, rel) if k >= 1.5 else case, (i * nl, j * nh))
    out.save(jeu)


# ------------------------------------------------------------------ données (le fichier garde sa mise en page)
class Fiche:
    """Le texte d'un objet dans son fichier de data/objets."""

    def __init__(self, ident):
        for f in sorted(glob.glob(os.path.join(RACINE, "data", "objets", "*.json"))):
            texte = open(f, encoding="utf-8").read()
            m = re.search(r'\{\s*"id": "%s"' % re.escape(ident), texte)
            if m:
                self.f, self.texte, self.debut = f, texte, m.start()
                self.objet, self.fin = json.JSONDecoder().raw_decode(texte, m.start())
                return
        raise SystemExit("objet inconnu : " + ident)

    def changer(self, motif, valeurs):
        """Remplace, dans l'ordre, les nombres de chaque morceau de l'objet qui suit le motif."""
        bloc = self.texte[self.debut:self.fin]
        vals = iter(valeurs)

        def nombres(m):
            return re.sub(r"-?\d+(\.\d+)?", lambda _: str(next(vals)), m.group(0))
        bloc = re.sub(motif, nombres, bloc)
        assert next(vals, None) is None, (self.f, motif)
        self.texte = self.texte[:self.debut] + bloc + self.texte[self.fin:]
        self.fin = self.debut + len(bloc)

    def ecrire(self):
        json.loads(self.texte)
        open(self.f, "w", encoding="utf-8").write(self.texte)


def porte(ident, x):
    t = open(INTERIEURS, encoding="utf-8").read()
    motif = r'("%s": \{[^{}]*?"porte_x": )-?\d+' % re.escape(ident)
    if re.search(motif, t):
        open(INTERIEURS, "w", encoding="utf-8").write(re.sub(motif, lambda m: m.group(1) + str(x), t))


def appliquer():
    reg = registre()
    pieces = json.load(open(INTERIEURS, encoding="utf-8"))["batiments"]
    faites = set()
    for ident, r in reg["batiments"].items():
        fiche = Fiche(ident)
        o = fiche.objet
        s = o["sprite"]
        k = float(r["facteur"])
        if "cadre" not in r:      # premier passage : la taille d'origine
            r["cadre"] = s["cadre"]
            if "flammes" in o:
                r["flammes"] = [[f["x"], f["y"]] for f in o["flammes"]]
            if pieces.get(ident, {}).get("porte_x"):
                r["porte_x"] = pieces[ident]["porte_x"]
        cadre = cadre_mis(r["cadre"], k)
        feuilles = list(s.get("variantes") or [s["feuille"]])
        dedans = o.get("batiment", {}).get("interieur", {}).get("feuille")
        for rel in feuilles + ([dedans] if dedans else []):
            if rel not in faites:
                feuille(rel, r["cadre"], k)
                faites.add(rel)
        fiche.changer(r'"cadre":\s*\[[^\]]*\]', cadre * (2 if dedans else 1))
        if "flammes" in r:
            f = [round(v * k) for xy in r["flammes"] for v in xy]
            fiche.changer(r'"flammes":\s*\[[^\]]*\]', [v for v in f]) if all(set(d) <= {"type", "x", "y"} for d in o["flammes"]) \
                else _flammes(fiche, f)
        fiche.ecrire()
        if "porte_x" in r:
            porte(ident, round(r["porte_x"] * k))
    with open(REGISTRE, "w", encoding="utf-8") as f:
        f.write('{\n  "note": %s,\n  "batiments": {\n' % json.dumps(reg["note"], ensure_ascii=False))
        f.write(",\n".join("    %s: %s" % (json.dumps(i), json.dumps(r, ensure_ascii=False)) for i, r in reg["batiments"].items()))
        f.write("\n  }\n}\n")


def _flammes(fiche, valeurs):
    """Place des flammes seulement (« x » et « y »), sans toucher à leurs autres réglages."""
    bloc = fiche.texte[fiche.debut:fiche.fin]
    a = bloc.index('"flammes"')
    d = bloc.index("[", a)
    _, fin = json.JSONDecoder().raw_decode(bloc, d)
    vals = iter(valeurs)
    neuf = re.sub(r'("[xy]":\s*)-?\d+(\.\d+)?', lambda m: m.group(1) + str(next(vals)), bloc[d:fin])
    fiche.texte = fiche.texte[:fiche.debut] + bloc[:d] + neuf + bloc[fin:] + fiche.texte[fiche.fin:]
    fiche.fin += len(neuf) - (fin - d)


# ------------------------------------------------------------------ contrôle
def planche(sortie, avant=False):
    """Tous les bâtiments côte à côte, chacun avec le personnage."""
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    heros = heros.crop(heros.getbbox())
    ims = []
    for ident, r in registre()["batiments"].items():
        s = Fiche(ident).objet["sprite"]
        rel = (s.get("variantes") or [s["feuille"]])[0]
        w, h = r["cadre"] if avant else s["cadre"]
        im = Image.open(os.path.join(DOSSIER, "sources", rel) if avant else os.path.join(ASSETS, rel)).convert("RGBA")
        im = im.crop((0, 0, w * ART, h * ART))
        ims.append((ident, im.crop(im.getbbox())))
    rangs, x = [[]], 10
    for ident, im in ims:
        l = max(im.width + heros.width + 16, 90)
        if x + l > 1600:
            rangs.append([])
            x = 10
        rangs[-1].append((ident, im, x))
        x += l
    hauts = [max(im.height for _, im, _ in r) + 26 for r in rangs]
    p = Image.new("RGB", (1600, sum(hauts) + 8), (104, 122, 74))
    d = ImageDraw.Draw(p)
    y = 0
    for r, h in zip(rangs, hauts):
        y += h
        for ident, im, x in r:
            p.paste(im, (x, y - 14 - im.height), im)
            p.paste(heros, (x + im.width + 2, y - 14 - heros.height), heros)
            d.text((x, y - 12), ident, fill="white")
    p.save(sortie)


if __name__ == "__main__":
    if "--planche" in sys.argv:
        planche(sys.argv[-1], "--avant" in sys.argv)
    else:
        appliquer()
