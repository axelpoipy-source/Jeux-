#!/usr/bin/env python3
"""Flancs de montagne de la carte vue de dessus (18/12) : la version 3/4 des flancs à miner, qui
n'existaient qu'en vue de côté. Un escarpement de roche qui sort du sol : une table rocheuse
(dessus éclairé, lichens, touffes d'herbe), une paroi verticale à l'avant (joints du granite,
colonnes du basalte, lits du grès), des éboulis au pied. Parfois un second gradin en arrière.

Chaque roche a plusieurs dessins (formes tirées de graines différentes : jamais deux flancs
pareils côte à côte) ; chaque dessin est une feuille complète : une ligne par veine (stérile,
minerai pauvre, minerai riche, mêmes noms que data/objets/minage.json), une colonne par étape
d'épuisement (une entaille de carrier de plus en plus profonde, gravats qui s'amassent au pied).
Les veines sont discrètes (demande d'Axel) et suivent la paroi. Dessiné directement en pixels
fins, couleurs de la palette de la préhistoire uniquement.

Sortie : assets/sprites/carte/<objet>_<n>.png (les flancs, et aussi les blocs et la craie à miner,
dessinés de la même façon). Déclarations : data/carte/generation.json, « apparence_carte ». Les
traces laissées par un flanc ou un bloc épuisé sont dans outils/assets_traces_carte.py.

Usage : python3 outils/assets_flancs_carte.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, nouvelle_fine, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402

VIDE = (0, 0, 0, 0)

# rampe de la paroi (du plus clair au plus sombre), dessus, lichens, joints, grain clair/sombre
ROCHES = {
    "granite": {"paroi": ["gris_5", "pierre_2", "gris_4", "pierre_1", "gris_3", "roche_ombre", "gris_2"],
                "dessus": ["gris_5", "pierre_2", "gris_4", "pierre_1"], "lichen": ["vegetation_4", "sable_3"],
                "joint": "gris_1", "grain": ("peau_5", "gris_1"), "motif": "blocs"},
    "basalte": {"paroi": ["pierre_2", "pierre_1", "gris_3", "roche_ombre", "gris_2", "nuit_2", "gris_1"],
                "dessus": ["gris_4", "pierre_1", "gris_3", "roche_ombre"], "lichen": ["vegetation_3", "vegetation_4"],
                "joint": "nuit_1", "grain": ("ciel_2", "nuit_1"), "motif": "colonnes"},
    "gres": {"paroi": ["sable_3", "sable_2", "terre_4", "sable_1", "terre_3", "terre_2", "terre_1"],
             "dessus": ["sable_3", "sable_2", "terre_4", "sable_1"], "lichen": ["vegetation_4", "vegetation_3"],
             "joint": "terre_1", "grain": ("ciel_4", "terre_2"), "motif": "lits"},
    "calcaire": {"paroi": ["ciel_4", "gris_5", "pierre_2", "gris_4", "pierre_1", "gris_3", "roche_ombre"],
                 "dessus": ["ciel_4", "gris_5", "pierre_2", "gris_4"], "lichen": ["vegetation_4", "sable_3"],
                 "joint": "gris_2", "grain": ("ciel_4", "gris_3"), "motif": "lisse"},
    "craie": {"paroi": ["ciel_4", "sable_3", "gris_5", "terre_4", "pierre_2", "sable_1", "gris_3"],
              "dessus": ["ciel_4", "ciel_4", "sable_3", "gris_5"], "lichen": ["vegetation_4", "vegetation_3"],
              "joint": "gris_3", "grain": ("ciel_4", "sable_1"), "motif": "lisse"},
}

# nom du dessin : (roche, taille logique, veines, étapes, nombre de dessins, graine, blocs (min, max), pieds)
# Les veines et étapes reprennent les lignes et colonnes des feuilles de data/objets/minage.json.
VEINES_FLANC = ["sterile", "ocre_pauvre", "ocre_riche", "silex_pauvre", "silex_riche", "malachite_pauvre", "malachite_riche"]
VEINES_ETAIN = ["sterile", "cassiterite_pauvre", "cassiterite_riche"]
VEINES_BLOC = ["sterile", "ocre_pauvre", "ocre_riche"]
VEINES_CRAIE = ["sterile", "silex_pauvre", "silex_riche"]
FLANCS = {
    "flanc_gris": ("granite", (72, 52), VEINES_FLANC, 4, 4, 9100, (6, 9), True),
    "flanc_sombre": ("basalte", (60, 56), VEINES_FLANC, 4, 4, 9200, (6, 9), True),
    "flanc_gres": ("gres", (80, 46), VEINES_FLANC, 4, 4, 9300, (6, 9), True),
    "flanc_granite": ("granite", (64, 54), VEINES_ETAIN, 4, 3, 9400, (6, 9), True),
    "bloc_granite": ("granite", (32, 32), VEINES_BLOC, 3, 3, 9500, (1, 3), False),
    "bloc_gres": ("gres", (40, 30), VEINES_BLOC, 3, 3, 9550, (1, 2), False),
    "bloc_basalte": ("basalte", (26, 38), VEINES_BLOC, 3, 3, 9600, (2, 3), False),
    "bloc_calcaire": ("calcaire", (36, 32), VEINES_BLOC, 3, 3, 9650, (1, 3), False),
    "craie_ronde": ("craie", (32, 28), VEINES_CRAIE, 3, 3, 9700, (1, 2), False),
    "craie_petite": ("craie", (20, 20), VEINES_CRAIE, 2, 3, 9750, (1, 1), False),
    "craie_eboulee": ("craie", (44, 32), VEINES_CRAIE, 4, 3, 9800, (3, 4), False),
}



# ---------------------------------------------------------------- bruits reproductibles
def onde(rng, n=4):
    """Relief doux : somme de sinus aux phases tirées. t dans [0, 1]."""
    o = [(rng.uniform(0.5, 1.0) / (k + 1), rng.uniform(1.0, 2.0) * (k + 1), rng.uniform(0, 6.28)) for k in range(n)]
    return lambda t: sum(a * math.sin(f * t * 6.28 + p) for a, f, p in o)


def hache(x, y, g):
    h = (x * 374761393 + y * 668265263 + g * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def doux(x, y, g, e=6.0):
    """Bruit de valeur lissé (taches de lichen, plaques de la roche)."""
    xi, yi = math.floor(x / e), math.floor(y / e)
    fx, fy = x / e - xi, y / e - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = hache(xi, yi, g), hache(xi + 1, yi, g)
    c, d = hache(xi, yi + 1, g), hache(xi + 1, yi + 1, g)
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def ton(rampe, s, x, y, g):
    """Couleur de la rampe pour une valeur s (0 clair, 1 sombre), sans trame régulière : la
    limite entre deux tons est brouillée par un bruit fin."""
    s = min(0.999, max(0.0, s + (hache(x, y, g) - 0.5) * 0.16))
    return rampe[int(s * len(rampe))]


# ---------------------------------------------------------------- géométrie
def blocs(rng, w, h, motif, nb=(6, 9), pieds=True):
    """Les blocs de l'escarpement : des prismes de roche serrés les uns contre les autres, plus
    hauts vers l'arrière (le flanc monte vers la montagne). Chaque bloc : centre du pied (x, y),
    demi-largeur rx, demi-profondeur ry (vue en 3/4), hauteur, polygone du dessus."""
    res = []
    n = rng.randint(*nb)
    larg = {"colonnes": (0.09, 0.15), "lits": (0.16, 0.26), "blocs": (0.12, 0.22), "lisse": (0.14, 0.22)}[motif]
    haut_max = h * {"colonnes": 0.62, "lits": 0.42, "blocs": 0.56, "lisse": 0.5}[motif]
    etendue = 0.2 if motif == "colonnes" else 0.3
    if not pieds:
        # bloc isolé : un à quatre gros morceaux qui remplissent le cadre
        larg = (0.3 / n ** 0.5, 0.4 / n ** 0.5)
        haut_max = h * (0.6 if motif == "colonnes" else 0.42)
        etendue = 0.12 * (n - 1)
    for k in range(n):
        arr = rng.random()                                  # 0 devant, 1 au fond
        cx = w * (0.5 + rng.uniform(-etendue, etendue)) if k else w * 0.5
        rx = w * rng.uniform(*larg)
        ry = rx * (rng.uniform(0.45, 0.6) if pieds else rng.uniform(0.38, 0.46))
        cx = min(w - 3 - rx * 1.12, max(3 + rx * 1.12, cx))
        base = h - 6 - arr * h * (0.22 if pieds else 0.1) - ry
        # les blocs du bord sont plus bas : l'escarpement sort du sol, sans pan coupé
        bord = 1 - abs(cx / w - 0.5) * 1.6 if pieds else 1.0
        hb = haut_max * (0.45 + 0.55 * arr) * max(0.25, bord) * rng.uniform(0.75, 1.05)
        if base - ry - hb < 3:
            hb = base - ry - 3
        nv = rng.randint(5, 7)
        a0 = rng.uniform(0, 6.28)
        poly = []
        for v in range(nv):
            a = a0 + v * 6.28 / nv + rng.uniform(-0.25, 0.25)
            f = rng.uniform(0.85, 1.12)
            poly.append((cx + math.cos(a) * rx * f, base + math.sin(a) * ry * f))
        res.append({"poly": poly, "h": hb, "base": base, "cx": cx, "rx": rx})
    # ajouts au pied : deux blocs bas aux bouts, pour que le flanc naisse du sol
    for cx in ((w * 0.12, w * 0.88) if pieds else ()):
        rx = w * 0.09
        base = h - 7 - rx * 0.5
        poly = [(cx + math.cos(a) * rx, base + math.sin(a) * rx * 0.5) for a in [i * 6.28 / 6 + 0.3 for i in range(6)]]
        res.append({"poly": poly, "h": h * 0.08, "base": base, "cx": cx, "rx": rx})
    res.sort(key=lambda b: b["base"])
    return res


def colonne(poly, x):
    """Intersection d'une colonne x avec le polygone convexe : (y haut, y bas, pente du bord bas)
    ou None."""
    ys = []
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % len(poly)]
        if (x0 <= x < x1) or (x1 <= x < x0):
            t = (x - x0) / (x1 - x0)
            ys.append((y0 + t * (y1 - y0), (y1 - y0) / (x1 - x0)))
    if len(ys) < 2:
        return None
    ys.sort()
    return ys[0][0], ys[-1][0], ys[-1][1]


def dessiner_feuille(nom, roche, W, H, veines, etapes, graine, nb, pieds):
    R = ROCHES[roche]
    w, h = W * ECHELLE, H * ECHELLE
    img = nouvelle_fine(W * etapes, H * len(veines))
    rng = random.Random(graine)
    bl = blocs(rng, w, h, R["motif"], nb, pieds)
    # le carrier attaque les blocs de devant, du plus central au plus excentré
    devant = sorted(range(len(bl)), key=lambda i: -bl[i]["base"] + abs(bl[i]["cx"] - w / 2) * 0.6)[:3]
    touffes = [(rng.randrange(len(bl)), rng.uniform(-0.6, 0.6), rng.randint(3, 6)) for _ in range(rng.randint(3, 6))]
    cailloux = [(rng.uniform(0.05, 0.95) * w, h - rng.uniform(3, 9), rng.uniform(1.5, 4))
                for _ in range(rng.randint(5, 9) if pieds else rng.randint(1, 3))]
    for li, veine in enumerate(veines):
        pts = points_veine(veine, random.Random(graine * 7 + li))
        for et in range(etapes):
            cadre = rendre(R, bl, devant, w, h, et * 3 // max(1, etapes - 1), touffes, cailloux, pts, graine)
            for (x, y), c in cadre.items():
                img.putpixel((et * w + x, li * h + y), P[c] if isinstance(c, str) else c)
    sauver(img, "sprites/carte/%s.png" % nom)


def points_veine(veine, rng):
    """Veines en coordonnées de paroi : u le long du flanc (0-1), v de la crête au pied (0-1).
    Renvoie [(u, v, couleur)]."""
    pts = []
    if veine == "sterile":
        return pts
    minerai, riche = veine.rsplit("_", 1)
    riche = riche == "riche"
    if minerai == "ocre":
        # filets d'oxyde de fer, interrompus, qui suivent le pendage
        for k in range(2 if riche else 0):
            v0, pente = rng.uniform(0.3, 0.75), rng.uniform(-0.12, 0.12)
            for i in range(140):
                u = i / 140
                if rng.random() < 0.3:
                    continue
                pts.append((u, v0 + pente * (u - 0.5) + 0.03 * math.sin(u * 9 + k), "fruit_1" if rng.random() < 0.55 else "terre_2"))
        for _ in range(4 if riche else rng.randint(5, 8)):
            u, v = rng.uniform(0.1, 0.9), rng.uniform(0.25, 0.85)
            for d in range(rng.randint(1, 3)):
                pts.append((u + d * 0.006, v, "fruit_1" if d % 2 else "terre_2"))
    elif minerai == "silex":
        # rognons noirs à cortex clair, alignés en lits
        lits = [rng.uniform(0.3, 0.45), rng.uniform(0.6, 0.78)] if riche else [rng.uniform(0.45, 0.7)]
        for v in lits:
            for i in range(rng.randint(3, 4) if riche else 2):
                u = (i + 0.5) / (4 if riche else 2) + rng.uniform(-0.05, 0.05)
                pts.append((u, v, "rognon_%d" % (rng.randint(3, 5) if riche else 3)))
    elif minerai == "malachite":
        u, v = rng.uniform(0.15, 0.5), rng.uniform(0.3, 0.5)
        n = 16 if riche else 0
        for _ in range(n):
            pts.append((u, v, "eau_1" if rng.random() < 0.5 else "vegetation_3"))
            if rng.random() < 0.4:
                pts.append((u, v - 0.03, "eau_2"))
            u += rng.uniform(0.008, 0.025)
            v += rng.choice((0, 0.02, 0.03))
        for _ in range(0 if riche else rng.randint(4, 6)):
            pts.append((rng.uniform(0.1, 0.8), rng.uniform(0.3, 0.85), "eau_1" if rng.random() < 0.5 else "vegetation_3"))
    elif minerai == "cassiterite":
        # filon de quartz blanc où brillent des grains noirs de cassitérite
        v0, pente = rng.uniform(0.35, 0.6), rng.uniform(-0.2, 0.2)
        for i in range(120 if riche else 50):
            u = 0.15 + 0.7 * i / (120 if riche else 50)
            v = v0 + pente * (u - 0.5)
            pts.append((u, v, "ciel_4"))
            if hache(i, 3, 17) < (0.45 if riche else 0.2):
                pts.append((u, v + 0.02, "gris_1"))
            if riche and hache(i, 5, 19) < 0.15:
                pts.append((u, v - 0.02, "brun_1"))
    return pts


def rendre(R, bl, devant, w, h, etape, touffes, cailloux, veines, g):
    """Un cadre : dict (x, y) -> couleur. Les blocs sont peints du fond vers l'avant."""
    out = {}
    face = {}                                     # x -> (y lèvre, y pied) de la face visible devant
    entames = {}                                  # bloc -> part de hauteur ôtée par le carrier
    for k in range(etape):
        for j, i in enumerate(devant[:k + 1]):
            entames[i] = min(1.0, entames.get(i, 0.0) + (0.45 if j == 0 else 0.3))
    gravats = []
    for i, b in enumerate(bl):
        e = entames.get(i, 0.0)
        hb = b["h"] * (1 - e)
        frais = e > 0
        if e >= 1.0:
            gravats.append((b["cx"], b["base"], b["rx"] * 0.9, 8))
            continue
        if frais:
            gravats.append((b["cx"], b["base"] + 3, b["rx"] * 0.8, int(3 + e * 6)))
        xs = [p[0] for p in b["poly"]]
        for x in range(int(min(xs)), int(max(xs)) + 1):
            c = colonne(b["poly"], x + 0.5)
            if c is None or not 0 <= x < w:
                continue
            y_dos, y_pied, pente = c
            levre = y_pied - hb
            # dessus
            for y in range(int(math.ceil(y_dos - hb)), int(math.ceil(levre))):
                if not 0 <= y < h:
                    continue
                t = (levre - y) / max(1.0, y_pied - y_dos)          # 0 à la lèvre, 1 au fond
                s = 0.1 + 0.3 * t + (doux(x, y, g, 7) - 0.5) * 0.45
                cc = ton(R["dessus"], s, x, y, g)
                if not frais and doux(x + 50, y + 13 * i, g, 4) > 0.8:
                    cc = R["lichen"][0] if hache(x, y, g + 1) < 0.6 else R["lichen"][1]
                if frais and hache(x, y, g + 4) < 0.06:
                    cc = R["paroi"][3]                               # éclats, coups de pic
                out[(x, y)] = cc
            # arête du fond
            yd = int(math.ceil(y_dos - hb))
            if 0 <= yd < h:
                out[(x, yd)] = R["paroi"][2]
            # face avant : éclairée quand elle se tourne vers la gauche, sombre vers la droite
            lum = max(-1.0, min(1.0, -pente * 1.4))
            for y in range(int(math.ceil(levre)), int(math.ceil(y_pied)) + 1):
                if not 0 <= y < h:
                    continue
                v = (y - levre) / max(1.0, hb)
                s = 0.42 - 0.28 * lum + 0.35 * v + paroi_motif(R, x, y, levre, i, g)
                if frais:
                    s -= 0.18
                    if ((x + 2 * y) % 9 == 0) and hache(x, y, g) < 0.5:
                        s += 0.3                                    # trace de coup
                cc = ton(R["paroi"], s, x, y, g + 3)
                if y < levre + 1.5:
                    cc = R["dessus"][0] if lum > -0.3 else R["paroi"][1]   # lèvre éclairée
                if y >= y_pied - 0.5:
                    cc = R["paroi"][-1]                              # contact avec le sol
                out[(x, y)] = cc
            if hb > 3:
                face[x] = (levre, y_pied)
    # touffes d'herbe et de mousse sur les dessus encore intacts
    for (bi, du, n) in touffes:
        b = bl[bi]
        if entames.get(bi, 0) > 0:
            continue
        x = int(b["cx"] + du * b["rx"])
        c = colonne(b["poly"], x + 0.5)
        if c is None:
            continue
        y = int((c[0] + c[1]) / 2 - b["h"])
        for k in range(n):
            xx = x + k - n // 2
            hh = 2 + int(hache(xx, y, g) * 3)
            for d in range(hh):
                out[(xx, y - d)] = "vegetation_4" if d == hh - 1 else ("vegetation_3" if k % 2 else "vegetation_2")
    # veines sur les faces de devant
    for (u, v, c) in veines:
        x = int(round(w * (0.08 + 0.84 * u)))
        if x not in face:
            continue
        lv, pd = face[x]
        y = int(round(lv + 2 + v * (pd - lv - 4)))
        if c.startswith("rognon_"):
            l = int(c[-1])
            for dx in range(-1, l + 1):
                for dy in range(-1, 2):
                    if dx in (-1, l) and dy != 0:
                        continue
                    xx = x + dx
                    if xx in face and face[xx][0] + 1 < y + dy < face[xx][1] - 1:
                        out[(xx, y + dy)] = "pierre_2" if dx in (-1, l) or dy != 0 else "nuit_2"
            out[(x + 1, y)] = "ciel_1"                              # reflet de cassure
        elif face[x][0] + 1 < y < face[x][1] - 1:
            out[(x, y)] = c
    # éboulis au pied, et gravats de taille de plus en plus nombreux
    for (x, y, r) in cailloux:
        caillou(out, x, y, r, R, g, w, h)
    r2 = random.Random(g + 77)
    for (cx, by, rx, nb) in gravats:
        for _ in range(nb):
            caillou(out, cx + r2.uniform(-rx, rx), min(h - 3, by + r2.uniform(-2, 6)), r2.uniform(1.2, 3.2), R, g + 1, w, h)
    contour_fin(out, w, h)
    return out


def paroi_motif(R, x, y, levre, i, g):
    """Motif propre à la roche sur une face : joints du granite, colonnes du basalte, lits du grès."""
    m = R["motif"]
    s = (hache(i, 0, g) - 0.5) * 0.12
    if m == "blocs":
        if int(y - levre) % 11 == 10 and hache(x // 5, i, g) < 0.7:
            s += 0.35                              # joint horizontal
        if hache(x, y, g + 9) < 0.03:
            s += -0.4 if hache(x, y, g + 10) < 0.5 else 0.4   # feldspath, mica
    elif m == "colonnes":
        cx = (x + int(2 * math.sin(y * 0.2 + i))) % 7
        if cx == 0:
            s += 0.35                              # joint entre deux prismes
        elif cx == 1:
            s -= 0.12
        if int(y - levre) % (9 + i % 4) == 0:
            s += 0.2                               # fissure transversale
    elif m == "lisse":
        if hache(x // 3, (y - int(levre)) // 4, g + i) < 0.05:
            s += 0.3                               # fissure de gel
    elif m == "lits":
        lit = int((y - levre + 1.5 * math.sin(x * 0.11)) // 4)
        s += (hache(lit, i, g) - 0.5) * 0.3
        if hache(lit, 1, g) < 0.25:
            s += 0.18                              # lit tendre, en retrait
    return s


def caillou(out, cx, cy, r, R, g, w, h):
    for y in range(int(cy - r), int(cy + r * 0.7) + 1):
        for x in range(int(cx - r - 1), int(cx + r + 1) + 1):
            dx, dy = (x - cx) / (r + 0.6), (y - cy) / (r * 0.7 + 0.4)
            if dx * dx + dy * dy > 1 or not (0 <= x < w and 0 <= y < h):
                continue
            s = 0.2 + 0.5 * (dy + 1) / 2 + 0.25 * (dx + 1) / 2
            out[(x, y)] = ton(R["paroi"], s, x, y, g + 5)


def contour_fin(out, w, h):
    """Contour sélectif d'un pixel : sombre sous et à droite, adouci en haut à gauche."""
    bord = {}
    for (x, y) in out:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n not in out and 0 <= n[0] < w and 0 <= n[1] < h:
                bord[n] = "nuit_1" if dy >= 0 and dx >= 0 else "gris_2"
    out.update(bord)


def main():
    for nom, (roche, (W, H), veines, etapes, n, graine, nb, pieds) in FLANCS.items():
        for k in range(n):
            dessiner_feuille("%s_%d" % (nom, k + 1), roche, W, H, veines, etapes, graine + 13 * k, nb, pieds)
            print("%s_%d" % (nom, k + 1))


if __name__ == "__main__":
    main()
