"""Feuilles des roches à miner de la carte à partir des roches PixelLab (lot 6, commandes/lot6_roches.py).

PixelLab dessine la roche intacte ; ce script en fait la feuille que le jeu attend
(data/carte/generation.json « apparence_carte ») : une ligne par veine (stérile, minerai pauvre, riche,
mêmes points de veine que outils/assets_flancs_carte.py, discrets), une colonne par étape d'épuisement
(une entaille de carrier qui se creuse dans le devant de la roche, ses bords dans l'ombre, des gravats de
la même pierre qui s'amassent au pied). Couleurs : palette + famille PixelLab.

La malachite (22/12) a son propre vert (data/palettes/malachite.json) et se pose en croûtes et en
coulures bien visibles : c'est elle qui ouvre le passage au bronze. Sur les roches grises, les grains
verdâtres du dessin brut sont ramenés au gris, pour qu'on ne les prenne pas pour elle.

Usage : python3 outils/pixellab/roches_pl.py            (toutes les feuilles)
        python3 outils/pixellab/roches_pl.py malachite  (seulement les lignes de malachite et les gris)
"""
import glob, json, math, os, random, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
sys.path.insert(0, os.path.dirname(ICI))
import palette_pl as pp  # noqa: E402
import assets_flancs_carte as afc  # noqa: E402
from generer_assets import P  # noqa: E402

BRUTS = os.path.join(ICI, "bruts", "lot6_roches")
# nom de la feuille : (dessins PixelLab, veines, étapes, entrées d'apparence qui s'en servent)
FEUILLES = {
    "flanc_gris": ("flanc_gris", afc.VEINES_FLANC, 4, ["flanc_gris"]),
    "flanc_sombre": ("flanc_sombre", afc.VEINES_FLANC, 4, ["flanc_sombre", "flanc_cuivre"]),
    "flanc_gres": ("flanc_gres", afc.VEINES_FLANC, 4, ["flanc_gres"]),
    "flanc_granite": ("flanc_granite", afc.VEINES_ETAIN, 4, ["flanc_etain"]),
    "graviers_etain": ("graviers_etain", afc.VEINES_ETAIN, 4, ["graviers_etain"]),
    "bloc_granite": ("bloc_granite", afc.VEINES_BLOC, 3, ["bloc_granite"]),
    "bloc_gres": ("bloc_gres", afc.VEINES_BLOC, 3, ["bloc_gres"]),
    "bloc_basalte": ("bloc_basalte", afc.VEINES_BLOC, 3, ["bloc_basalte"]),
    "bloc_calcaire": ("bloc_calcaire", afc.VEINES_BLOC, 3, ["bloc_calcaire"]),
    "craie_ronde": ("craie_ronde", afc.VEINES_CRAIE, 3, ["craie_ronde"]),
    "craie_petite": ("craie_petite", afc.VEINES_CRAIE, 2, ["craie_petite"]),
    "craie_eboulee": ("craie_eboulee", afc.VEINES_CRAIE, 4, ["craie_eboulee"]),
}


def _rgb(c):
    return tuple(P[c][:3]) if isinstance(c, str) else c


def _veines(a, pts, g):
    """Pose les points de veine (u, v) sur la roche opaque : u le long de la largeur, v du haut de la
    face au pied. Les rognons de silex sont de petites boules noires à cortex clair."""
    op = a[..., 3] > 0
    ys, xs = np.nonzero(op)
    if not len(xs):
        return
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    top = y0 + (y1 - y0) * 0.25          # la face visible commence sous le dessus de la roche
    for u, v, c in pts:
        if c in ("fruit_1", "terre_2") and not 0.22 < u < 0.78:
            continue                      # filets d'ocre : seulement au milieu de la face, pas en travers
        x = int(x0 + u * (x1 - x0))
        y = int(top + v * (y1 - top) * 0.85)
        if isinstance(c, str) and c.startswith("rognon_"):
            r = int(c.split("_")[1]) / 2.0
            for dy in range(-int(r) - 1, int(r) + 2):
                for dx in range(-int(r) - 1, int(r) + 2):
                    d = math.hypot(dx, dy * 1.2)
                    xx, yy = x + dx, y + dy
                    if d <= r + 0.6 and 0 <= yy < a.shape[0] and 0 <= xx < a.shape[1] and op[yy, xx]:
                        a[yy, xx, :3] = _rgb("gris_3") if (dx < 0 and dy < 0 and d > r - 0.8) else _rgb("nuit_1")
            continue
        if 0 <= y < a.shape[0] and 0 <= x < a.shape[1] and op[y, x]:
            a[y, x, :3] = _rgb(c)


MALACHITE = os.path.join(pp.RACINE, "data", "palettes", "malachite.json")
GRISES = ("flanc_gris", "flanc_granite", "bloc_granite")     # feuilles dont on neutralise les grains verts


def _sans_vert(a):
    """Grains verts ou bleu-vert d'une roche grise -> le gris de même clarté."""
    c = a[..., :3].astype(int)
    vert = (a[..., 3] > 0) & (np.maximum(c[..., 1], c[..., 2]) > c[..., 0] + 5)
    l = (c @ np.array([0.3, 0.59, 0.11]))
    out = a.copy()
    out[vert, :3] = np.stack([l * 1.03, l, l * 0.95], -1)[vert].clip(0, 255).astype(np.uint8)
    return np.array(pp.quantifier(Image.fromarray(out)))


def _malachite(a, base, riche, rng):
    """Croûtes de malachite sur les faces de la roche : taches rondes en grappes, ombrées par le modelé
    de la pierre (les joints noirs restent), avec des coulures sous chacune."""
    teintes = [_h(h) for h in json.load(open(MALACHITE))["couleurs"].values()]
    op = base[..., 3] > 0
    lum = base[..., :3].astype(float) @ np.array([0.3, 0.59, 0.11])
    ys, xs = np.nonzero(op)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    w, h = x1 - x0, y1 - y0
    seuils = np.percentile(lum[op & (lum > 32)], [30, 65, 93])
    masque = np.zeros(op.shape, bool)
    yy, xx = np.mgrid[0:op.shape[0], 0:op.shape[1]]
    n = 6 if riche else 3
    for k in range(n):
        cx = x0 + w * (0.14 + 0.72 * (k + rng.uniform(0.2, 0.8)) / n)
        cy = y0 + h * rng.uniform(0.3, 0.72)
        for _ in range(rng.randint(4, 6) if riche else 3):       # grappe de rognons
            r = rng.uniform(2.5, 5.0) if riche else rng.uniform(1.6, 3.0)
            px, py = cx + rng.uniform(-6, 6), cy + rng.uniform(-4, 4)
            masque |= (xx - px) ** 2 + ((yy - py) * 1.25) ** 2 <= r * r
        for _ in range(3 if riche else 1):                       # coulures le long de la face
            px, l = int(cx + rng.uniform(-6, 6)), rng.randint(5, 13)
            masque |= (np.abs(xx - px) <= (yy < cy + l * 0.5)) & (yy >= cy) & (yy <= cy + l)
    masque &= op & (lum > 32) & (yy < y1 - 3)
    rang = np.digitize(lum, seuils)
    for t in range(4):
        a[masque & (rang == t), :3] = teintes[t]
    return a, masque


def _h(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _entaille(a, base, etape, etapes, rng):
    """Étape d'épuisement : une entaille mord le devant de la roche, plus grande à chaque étape. Son fond
    reprend le grain de la roche (décalé), assombri vers le haut (ombre de la lèvre), une lèvre claire de
    pierre fraîche en bas ; des gravats de la même pierre tombent au pied."""
    if etape == 0:
        return a
    op = base[..., 3] > 0
    ys, xs = np.nonzero(op)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    w, h = x1 - x0 + 1, y1 - y0 + 1
    part = etape / max(1, etapes - 1)
    cx = x0 + w * (0.5 + rng.uniform(-0.08, 0.08))
    cy = y0 + h * 0.66
    rx, ry = w * (0.10 + 0.17 * part), h * (0.10 + 0.17 * part)
    pix = base[op][:, :3].astype(int)
    ordre = pix.sum(1).argsort()
    sombre = pix[ordre[len(ordre) // 12]]
    clair = pix[ordre[len(ordre) * 9 // 10]]
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    bord = 1.0 + 0.12 * np.sin(xx * 0.45 + yy * 0.3 + etape * 2.1) + 0.06 * np.cos(yy * 0.8 - xx * 0.35)
    d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    trou = (d < bord) & op & (yy < y1 - 2)
    out = a.copy().astype(float)
    # grain de la roche pris ailleurs sur elle (décalé d'un tiers de largeur)
    sx = x0 + 3 + (xx - x0 + int(w * 0.33)) % max(1, w - 6)
    sy = np.clip(yy - int(h * 0.1), y0 + 3, y1 - 3)
    src = base[sy, sx, :3].astype(float)
    # pas de contour ni de vide : seulement le grain de la pierre
    ok = (base[sy, sx, 3] > 0) & (src.sum(-1) > sombre.sum())
    prof = np.clip((yy - (cy - ry)) / (2 * ry + 1e-6), 0, 1)       # 0 en haut du trou, 1 en bas
    teinte = 0.55 + 0.35 * prof
    remp = np.where(ok[..., None], src, clair[None, None, :]) * teinte[..., None]
    out[trou, :3] = remp[trou]
    haut = trou & (d > bord * 0.5) & (yy < cy - ry * 0.35)
    out[haut, :3] = out[haut, :3] * 0.55 + sombre * 0.35
    out = out.astype(np.uint8)
    # gravats au pied
    for _ in range(int(2 + 7 * part * max(1.0, w / 50))):
        gx = int(rng.uniform(cx - rx * 1.6, cx + rx * 1.6))
        gy = int(min(a.shape[0] - 1, y1 + rng.uniform(-1, 1.5)))
        r = rng.choice((1, 1, 1, 2))
        for dy in range(-r, 1):
            for dx in range(-r, r + 1):
                if 0 <= gx + dx < a.shape[1] and 0 <= gy + dy < a.shape[0] and abs(dx) + abs(dy) <= r:
                    out[gy + dy, gx + dx] = (*(sombre if dy == 0 else clair), 255)
    return np.array(pp.quantifier(Image.fromarray(out)))


def _cadres(b, veine, etapes, n, nom, li):
    """Les étapes d'épuisement d'une roche portant cette veine."""
    av = b.copy()
    minerai, _, richesse = veine.partition("_")
    if minerai != "malachite":
        _veines(av, afc.points_veine(veine, random.Random(hash((nom, n, li)) & 0xFFFF)), n)
        return [_entaille(av, b, et, etapes, random.Random(n * 31 + et)) for et in range(etapes)]
    res = []
    for et in range(etapes):
        c = _entaille(av, b, et, etapes, random.Random(n * 31 + et))
        # la croûte suit l'entaille : son fond garde des veines vertes tant qu'il reste du minerai
        res.append(_malachite(c.copy(), c, richesse == "riche", random.Random("%s:%d:%s" % (nom, n, veine)))[0])
    return res


def malachite():
    """Refait seulement les lignes de malachite, et neutralise le vert des roches grises, dans les
    feuilles déjà faites (les autres veines ne bougent pas)."""
    faits = []
    for nom, (cle, veines, etapes, _) in FEUILLES.items():
        a_du_vert = any(v.startswith("malachite") for v in veines)
        if not a_du_vert and nom not in GRISES:
            continue
        for chemin in sorted(glob.glob(os.path.join(pp.RACINE, "assets", "sprites", "carte", nom + "_pl_*.png"))):
            n = int(chemin.rsplit("_", 1)[1][:-4]) - 1
            f = np.array(Image.open(chemin).convert("RGBA"))
            h, w = f.shape[0] // len(veines), f.shape[1] // etapes
            if nom in GRISES:
                f = _sans_vert(f)
            b = f[:h, :w].copy()
            for li, veine in enumerate(veines):
                if veine.startswith("malachite"):
                    for et, c in enumerate(_cadres(b, veine, etapes, n, nom, li)):
                        f[li * h:(li + 1) * h, et * w:(et + 1) * w] = c
            Image.fromarray(f).save(chemin)
            if a_du_vert:
                faits.append(os.path.relpath(chemin, os.path.join(pp.RACINE, "assets")))
    _declarer_malachite(faits)


def _declarer_malachite(chemins):
    d = json.load(open(MALACHITE))
    d["assets"] = sorted(set(d["assets"]) | set(chemins))
    json.dump(d, open(MALACHITE, "w"), indent=1, ensure_ascii=False)


def generer():
    gen = os.path.join(pp.RACINE, "data", "carte", "generation.json")
    conf = json.load(open(gen))
    app = conf["apparence_carte"]
    faits = []
    for nom, (cle, veines, etapes, entrees) in FEUILLES.items():
        bruts = sorted(glob.glob(os.path.join(BRUTS, cle + "_*.png")))
        if not bruts:
            print(nom, "pas d'image")
            continue
        ims = [pp.quantifier(Image.open(b)) for b in bruts]
        if nom in GRISES:
            ims = [Image.fromarray(_sans_vert(np.array(i))) for i in ims]
        ims = [i.crop(i.getbbox()) for i in ims]
        w = -(-max(i.width for i in ims) // 4) * 4
        h = -(-(max(i.height for i in ims) + 4) // 4) * 4
        chemins = []
        for n, im in enumerate(ims):
            base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            base.alpha_composite(im, ((w - im.width) // 2, h - 3 - im.height))
            b = np.array(base)
            feuille = Image.new("RGBA", (w * etapes, h * len(veines)), (0, 0, 0, 0))
            for li, veine in enumerate(veines):
                for et, cadre in enumerate(_cadres(b, veine, etapes, n, nom, li)):
                    feuille.paste(Image.fromarray(cadre.astype(np.uint8)), (et * w, li * h))
            chemin = "sprites/carte/%s_pl_%d.png" % (nom, n + 1)
            feuille.save(os.path.join(pp.RACINE, "assets", chemin))
            chemins.append(chemin)
        faits += chemins
        if any(v.startswith("malachite") for v in veines):
            _declarer_malachite(chemins)
        for e in entrees:
            a = app[e]
            a["feuille"], a["variantes"], a["cadre"] = chemins[0], chemins, [w // 2, h // 2]
            a["animations"] = {v: {"ligne": li, "frames": etapes, "fps": 1} for li, v in enumerate(veines)}
        print(nom, len(chemins), (w, h))
    pp.declarer(faits)
    # réécriture ciblée des entrées touchées (le reste du fichier garde sa mise en forme)
    texte = open(gen).read()
    debut = texte.index('"apparence_carte"')
    for e in sorted({e for _, _, _, es in FEUILLES.values() for e in es}):
        i = texte.index('"%s": {' % e, debut)
        j = i + len('"%s": ' % e)
        prof = 0
        for k in range(j, len(texte)):
            prof += {"{": 1, "}": -1}.get(texte[k], 0)
            if prof == 0:
                break
        texte = texte[:j] + json.dumps(app[e], ensure_ascii=False) + texte[k + 1:]
    json.loads(texte)
    open(gen, "w").write(texte)


if __name__ == "__main__":
    malachite() if "malachite" in sys.argv[1:] else generer()
