#!/usr/bin/env python3
"""Les champs que l'on bêche soi-même (demande d'Axel du 24/12 : « une zone plantée », plus un carré posé),
dessinés par code faute de crédit PixelLab, dans les couleurs de la palette PixelLab.

  tiles/carte/labour.png        la terre bêchée : 16 colonnes (masques de coins) x 16 rangées (motif de
                                4 x 4 cases), comme les autres sols ; le bord ondule, jamais un carré.
  sprites/champs/<culture>.png  un rang de culture large d'une case : 6 allures en colonnes, un âge par
                                rangée (semé, levée, jeune, haut, mûr, chaume).
Les cultures sont celles de data/champs.json. Usage : python3 outils/assets_champs.py
"""
import json, math, os, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.join(ICI, "pixellab")]
import palette_pl as pp  # noqa: E402

ASSETS = os.path.join(ICI, "..", "assets")
T = 32            # pixels d'art par case
K = 4             # le motif de la terre se répète toutes les K cases
L, H = 48, 48     # un rang : une case (32 px) et ce qui en déborde ; le pied est à PIED du haut
PIED = 42
ALLURES = 6
AGES = ["seme", "levee", "jeune", "haut", "mur", "chaume"]


def rvb(*h):
    return [tuple(int(x[i:i + 2], 16) for i in (0, 2, 4)) for x in h]


TERRE = rvb("32261e", "4c3e2a", "513b25", "5a442a", "6e5636", "7c5e46", "8d6b44")
VERT = rvb("24461e", "455323", "47682e", "618038", "658736", "819e49")
VERT_GRIS = rvb("213512", "455323", "526149", "5c674d", "697255", "87957c")
OR = rvb("5a442a", "80542d", "8d6b44", "bda06a", "d4c76b", "f9d976")
PALE = rvb("5a442a", "6e5636", "888554", "bda06a", "d4c19d", "e2dabf")
ROUX = rvb("321d0d", "562f21", "6b4326", "80542d", "8d6b44", "b59c80")
BLEUS = ("545f6e", "6c96d2", "6c96d2", "dbdcd2")
PAILLE = rvb("5a442a", "6e5636", "888554", "bda06a", "ccb28e", "d6cb95")


def periodique(rng, n, octaves):
    """Bruit lisse de n x n pixels, qui se raccorde à lui-même."""
    y, x = np.mgrid[:n, :n] / n * 2 * np.pi
    b = np.zeros((n, n))
    for f, a in octaves:
        for _ in range(5):
            i, j = rng.integers(-f, f + 1, 2)
            if i == j == 0:
                i = f
            b += a * np.sin(i * x + j * y + rng.uniform(0, 2 * np.pi)) / 2.2
    return b


# ---------------------------------------------------------------- la terre
def terre():
    rng = np.random.default_rng(1224)
    n = T * K
    y, x = np.mgrid[:n, :n]
    ondule = periodique(rng, n, [(1, 1.6), (3, 0.8)])
    grain = rng.normal(0, 1, (n, n))
    mottes = periodique(rng, n, [(9, 0.5), (15, 0.5)])
    # deux billons par case : clairs sur le dos, sombres au creux
    phase = (y + ondule) / 16.0 * 2 * np.pi
    lum = 3.0 + 1.55 * np.cos(phase - 0.5) + 0.75 * mottes + 0.42 * grain
    # quelques mottes et cailloux, une ombre dessous
    for _ in range(70):
        cx, cy, r = rng.integers(0, n), rng.integers(0, n), rng.uniform(1.0, 2.3)
        dx = (x - cx + n / 2) % n - n / 2
        dy = ((y - cy + n / 2) % n - n / 2) * 1.35
        d = np.hypot(dx, dy)
        lum = np.where(d < r, 4.6 - (dx + dy) * 0.5, lum)
        lum = np.where((d >= r) & (d < r + 1.1) & (dy > 0), 0.7, lum)
    coul = np.array(TERRE)[np.clip(np.round(lum), 0, 6).astype(int)]
    bord = periodique(rng, n, [(5, 0.10), (11, 0.09), (21, 0.05)])
    planche = np.zeros((T * K * K, T * 16, 4), "uint8")
    v, u = np.mgrid[:T, :T] / T + 0.5 / T
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    for m in range(16):
        c = [(m >> b) & 1 for b in range(4)]
        w = (c[0] * (1 - u) + c[1] * u) * (1 - v) + (c[2] * (1 - u) + c[3] * u) * v
        for r in range(K * K):
            i, j = r % K, r // K
            z = (slice(j * T, j * T + T), slice(i * T, i * T + T))
            # au plus près d'un coin (w proche de 0 ou 1) le bruit ne déchire rien
            f = w + bord[z] * np.clip(4 * w * (1 - w), 0, 1)
            t = np.zeros((T, T, 4), "uint8")
            t[..., :3] = coul[z]
            t[..., 3] = (f > 0.42) * 255
            # la terre rejetée au bord : plus sombre, puis quelques miettes dans l'herbe
            t[(f > 0.42) & (f < 0.50), :3] = TERRE[1]
            t[(f > 0.42) & (f < 0.455), :3] = TERRE[0]
            miettes = (f > 0.26) & (f <= 0.42) & (grain[z] > 1.55)
            t[miettes] = TERRE[2] + (255,)
            planche[r * T:r * T + T, m * T:m * T + T] = t
    planche[:, :T] = 0
    return Image.fromarray(planche)


# ---------------------------------------------------------------- les cultures
class Toile:
    def __init__(self):
        self.p = np.zeros((H, L, 4), "uint8")

    def pt(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < L and 0 <= y < H:
            self.p[y, x] = c + (255,)

    def tige(self, x, y, h, penche, coul, bas=None):
        """Une tige qui part de (x, y) et se courbe vers penche ; rend son sommet."""
        n = max(2, int(h))
        for k in range(n):
            t = k / (n - 1)
            self.pt(x + penche * t * t, y - k, bas if bas and t < 0.3 else coul)
        return x + penche, y - n + 1

    def feuille(self, x, y, l, sens, coul, monte=0.5):
        for k in range(int(l)):
            t = k / max(1, l - 1)
            self.pt(x + sens * k * 0.9, y - monte * l * math.sin(t * 2.2), coul)


def epi(t, x, y, genre, p, rng):
    s = rng.choice([-1, 1])
    if genre == "ble":                       # deux rangs serrés, barbes courtes
        for k in range(8):
            t.pt(x, y - k, p[4] if k % 2 else p[3])
            t.pt(x + s, y - k, p[5] if k % 3 else p[4])
            t.pt(x - s, y - k, p[2] if k % 2 else p[3])
        for d in (-2, 0, 2):
            t.pt(x + d, y - 9, p[3]); t.pt(x + d * 1.2, y - 10, p[2])
    elif genre == "orge":                    # l'épi se couche, longues barbes
        for k in range(7):
            a = k * 0.17
            q, r = x + s * k * (0.35 + a * 0.5), y - k * (0.95 - a * 0.5)
            t.pt(q, r, p[4]); t.pt(q, r + 1, p[3]); t.pt(q - s, r, p[5] if k % 2 else p[4])
        for d in range(3):
            for k in range(6):
                t.pt(x + s * (4 + k * 0.9), y - 5 - d + k * (0.15 + 0.28 * d), p[2 + (k + d) % 2])
    elif genre == "avoine":                  # grains pendus à une panicule
        for k in range(9):
            t.pt(x, y - k, p[2])
            if k % 2 == 0:
                for d in (-1, 1):
                    l = 1 + (8 - k) // 3 + (k == 0)
                    t.pt(x + d, y - k, p[2])
                    t.pt(x + d * (l + 1), y - k + 1, p[4]); t.pt(x + d * (l + 1), y - k + 2, p[5])
    elif genre == "seigle":                  # fin, long, un peu bleu
        for k in range(10):
            q = x + s * k * k * 0.03
            t.pt(q, y - k, p[4] if k % 2 else p[3]); t.pt(q + s, y - k, p[3] if k % 2 else p[2])
        t.pt(x + s * 4, y - 11, p[3])
    elif genre == "riz":                     # une panicule fine qui retombe, grains en gouttes
        for k in range(12):
            a = k / 11
            q, r = x + s * k * 0.62, y - 5 * math.sin(a * 2.4) + a * a * 5
            t.pt(q, r, p[3])
            if k % 2:
                t.pt(q, r + 1, p[4]); t.pt(q + s, r + 2, p[5])
    elif genre == "sorgho":                  # grosse tête dense
        for k in range(11):
            r = 2.6 * math.sin((k + 1) / 12 * math.pi) + 0.6
            for d in range(-3, 4):
                if abs(d) <= r:
                    t.pt(x + d, y - k, p[min(5, 2 + (d * -s + 2) // 2 + (k + d) % 2)])


def cereale(t, age, c, rng):
    haut, genre = c["haut"], c["epi"]
    vert, sec = c["vert"], c["sec"]
    if age == "chaume":
        for x in np.linspace(9, 39, 13):
            x += rng.uniform(-1, 1); y = PIED + rng.integers(-2, 2); h = rng.integers(3, 7)
            t.tige(x, y, h, rng.uniform(-1, 1), PAILLE[rng.integers(2, 5)], PAILLE[1])
        return
    if age == "levee":
        for x in np.linspace(9, 39, 9):
            x += rng.uniform(-1, 1); y = PIED + rng.integers(-2, 2)
            t.feuille(x, y, 3, -1, vert[3], 1.1); t.feuille(x, y, 3, 1, vert[5], 1.1); t.pt(x, y, vert[1])
        return
    part = {"jeune": 0.42, "haut": 0.82, "mur": 1.0}[age]
    p = sec if age == "mur" else vert
    # un arrière-plan serré et sombre, puis des touffes de deux ou trois tiges qui s'ouvrent en éventail
    for x in np.linspace(7, 41, 24):
        x += rng.uniform(-1, 1)
        t.tige(x, PIED - rng.integers(0, 4), haut * part * rng.uniform(0.45, 0.8), rng.uniform(-2, 2), p[1], p[0])
    n = c["pieds"]
    pieds = sorted(((x + rng.uniform(-1.8, 1.8), PIED + rng.integers(-3, 3)) for x in np.linspace(9.5, 38.5, n)), key=lambda q: q[1])
    for x, y in pieds:
        touffe = haut * part * rng.uniform(0.84, 1.08)
        for sens in rng.permutation([-1, 0, 1])[:c["tiges"]]:
            h = touffe * rng.uniform(0.82, 1.02) - 2 * abs(sens)
            penche = sens * rng.uniform(1.5, 4.0) + rng.uniform(-0.8, 0.8)
            k = int(rng.integers(2, 4))
            sx, sy = t.tige(x + sens * 0.6, y, h, penche, p[k], p[1])
            if age == "mur":
                epi(t, sx, sy, genre, sec[:5] + [sec[5] if rng.random() < 0.45 else sec[4]], rng)
            elif age == "haut":                  # l'épi vert se forme
                for q in range(6):
                    t.pt(sx, sy - q, vert[4]); t.pt(sx + 1, sy - q, vert[5] if q % 2 else vert[3])
        for _ in range(3 if age != "mur" else 2):    # les feuilles retombent
            t.feuille(x, y - touffe * rng.uniform(0.1, 0.6), rng.integers(4, 8), rng.choice([-1, 1]), p[rng.integers(2, 5)], 0.55)


def legume(t, age, c, rng):
    vert, sec = c["vert"], c["sec"]
    if age == "chaume":
        for x in np.linspace(10, 38, 8):
            x += rng.uniform(-1.5, 1.5); y = PIED + rng.integers(-2, 2)
            t.tige(x, y, rng.integers(2, 5), rng.uniform(-2, 2), PAILLE[rng.integers(1, 4)])
            t.feuille(x, y, 3, rng.choice([-1, 1]), PAILLE[2], 0.3)
        return
    if age == "levee":
        for x in np.linspace(10, 38, 7):
            x += rng.uniform(-1, 1); y = PIED + rng.integers(-2, 2)
            t.pt(x, y, vert[2]); t.pt(x, y - 1, vert[3])
            for d in (-1, 1):
                t.pt(x + d, y - 2, vert[5]); t.pt(x + 2 * d, y - 2, vert[4])
        return
    part = {"jeune": 0.5, "haut": 0.9, "mur": 1.0}[age]
    h, r = c["haut"] * part, c["large"] * (0.6 + 0.4 * part)
    # des touffes de petites feuilles, claires en haut à gauche
    for x in np.linspace(12, 36, c["pieds"]):
        x += rng.uniform(-1, 1); y = PIED + rng.integers(-1, 2)
        nb = int(h * r * 0.5)
        pts = []
        for _ in range(nb):
            a, d = rng.uniform(0, math.pi), math.sqrt(rng.uniform(0, 1))
            pts.append((x + math.cos(a) * d * r, y - math.sin(a) * d * h))
        t.tige(x, y, h * 0.6, 0, vert[1])
        for q, s in sorted(pts, key=lambda z: -z[1]):
            l = (y - s) / h * 3.2 - (q - x) / r * 0.9 + rng.uniform(-0.6, 0.9)
            pal = sec if age == "mur" and rng.random() < 0.22 else vert
            k = int(np.clip(1 + l, 0, 5))
            # une foliole : deux pixels clairs, son ombre dessous
            for d in (0, 1):
                t.pt(q + d, s, pal[k]); t.pt(q + d, s + 1, pal[max(0, k - 1)])
            t.pt(q + 2, s + 1, pal[max(0, k - 2)]); t.pt(q, s + 2, pal[max(0, k - 2)])
        for _ in range({"jeune": 0, "haut": 2, "mur": 2}[age]):
            q, s = x + rng.uniform(-r, r) * 0.75, y - rng.uniform(0.2, 0.85) * h
            if age == "haut":                # fleurs
                t.pt(q, s, c["fleur"]); t.pt(q + 1, s, c["fleur"])
            else:                            # gousses mûres
                for k in range(c["gousse"]):
                    t.pt(q, s + k, sec[4 if k else 5]); t.pt(q + 1, s + k, sec[3])


def lin(t, age, c, rng):
    """Des tiges fines et serrées, toutes droites ; en été une fleur bleue au bout de chacune, puis des capsules rondes."""
    vert, sec = c["vert"], c["sec"]
    if age in ("chaume", "levee"):                   # arraché plutôt que coupé : il ne reste que quelques brins
        return cereale(t, age, dict(c, epi="ble"), rng)
    part = {"jeune": 0.45, "haut": 0.95, "mur": 1.0}[age]
    p = sec if age == "mur" else vert
    for x in np.linspace(7, 41, 22):
        t.tige(x + rng.uniform(-1, 1), PIED - rng.integers(0, 4), c["haut"] * part * rng.uniform(0.5, 0.85), rng.uniform(-1, 1), p[1], p[0])
    for x in sorted(np.linspace(8, 40, 19), key=lambda q: (q * 7) % 5):
        y = PIED + rng.integers(-3, 3)
        h = c["haut"] * part * rng.uniform(0.8, 1.05)
        x += rng.uniform(-1, 1)
        for d in (0, rng.choice([-2, 2])):           # la tige se divise tout en haut
            sx, sy = t.tige(x, y, h - abs(d), d + rng.uniform(-0.8, 0.8), p[rng.integers(2, 5)], p[1])
            if age == "haut" and rng.random() < 0.7:
                fleur = c["fleurs"]
                for a, b, k in ((0, -1, 2), (-1, 0, 1), (1, 0, 1), (0, 0, 3), (0, 1, 0)):
                    t.pt(sx + a, sy + b, fleur[k])
            elif age == "mur":
                t.pt(sx, sy, sec[5]); t.pt(sx + 1, sy, sec[4]); t.pt(sx, sy + 1, sec[3]); t.pt(sx + 1, sy + 1, sec[2])
        for k in range(2):
            t.feuille(x, y - h * rng.uniform(0.2, 0.7), 2, rng.choice([-1, 1]), p[rng.integers(2, 5)], 1.0)


def graines(t, c, rng):
    for x in np.linspace(10, 38, 8):
        x += rng.uniform(-1.5, 1.5); y = PIED + rng.integers(-2, 2)
        t.pt(x, y, c["sec"][4]); t.pt(x + 1, y, c["sec"][3]); t.pt(x, y + 1, TERRE[0])


C = {
    "ble": dict(f=cereale, haut=25, pieds=6, tiges=3, epi="ble", vert=VERT, sec=OR),
    "orge": dict(f=cereale, haut=23, pieds=6, tiges=2, epi="orge", vert=VERT, sec=PALE),
    "avoine": dict(f=cereale, haut=25, pieds=5, tiges=2, epi="avoine", vert=VERT_GRIS, sec=PALE),
    "seigle": dict(f=cereale, haut=28, pieds=6, tiges=2, epi="seigle", vert=VERT_GRIS, sec=PAILLE),
    "sorgho": dict(f=cereale, haut=29, pieds=4, tiges=1, epi="sorgho", vert=VERT, sec=ROUX),
    "riz": dict(f=cereale, haut=22, pieds=7, tiges=2, epi="riz", vert=VERT, sec=OR),
    "lentille": dict(f=legume, haut=12, large=5, pieds=4, gousse=2, vert=VERT, sec=PAILLE, fleur=rvb("dbdcd2")[0]),
    "pois": dict(f=legume, haut=21, large=6, pieds=3, gousse=4, vert=VERT, sec=OR, fleur=rvb("e2dabf")[0]),
    "pois_chiche": dict(f=legume, haut=15, large=6, pieds=3, gousse=3, vert=VERT_GRIS, sec=PAILLE, fleur=rvb("b9b3a4")[0]),
    "lin": dict(f=lin, haut=24, vert=VERT, sec=PAILLE, fleurs=rvb(*BLEUS)),
}


def lin_sauvage():
    """Une touffe de lin en fleur, à cueillir dans les prés : 16 x 18 unités, trois allures."""
    ims = []
    for i in range(3):
        rng = np.random.default_rng([77, i])
        t = Toile()
        lin(t, "haut", C["lin"], rng)
        a = t.p
        y, x = np.mgrid[:H, :L]
        a[(np.abs(x - 24) > 5 + (PIED - y) * 0.42 + rng.uniform(-1, 1, (H, L)))] = 0
        ims.append(Image.fromarray(a).crop((8, H - 40, 40, H - 4)))
    return ims


def culture(nom):
    c = C[nom]
    im = Image.new("RGBA", (L * ALLURES, H * len(AGES)))
    for j, age in enumerate(AGES):
        for i in range(ALLURES):
            rng = np.random.default_rng([sum(map(ord, nom)), j, i])
            t = Toile()
            graines(t, c, rng) if age == "seme" else c["f"](t, age, c, rng)
            im.paste(Image.fromarray(t.p), (i * L, j * H))
    return im


def declarer(rels):
    """Ajoute ces images à la famille PixelLab (data/palettes), chacune à sa place, sans rien déranger."""
    with open(pp.FICHIER, encoding="utf-8") as f:
        d = json.load(f)
    l = d["assets"]
    neufs = [r for r in rels if r not in l]
    for r in neufs:
        l.insert(next((i for i, x in enumerate(l) if x > r), len(l)), r)
    if neufs:
        with open(pp.FICHIER, "w", encoding="utf-8") as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")


def vignette(pleine):
    """Un petit champ rond de 48 x 36 unités, pour le livre et l'arbre : la terre seule, ou du blé dessus."""
    terre_, ble = terre(), culture("ble")
    im = Image.new("RGBA", (96, 72))
    cases = {(0, 0), (1, 0), (0, 1), (1, 1)}
    for j in range(-1, 2):
        for i in range(-1, 2):
            m = sum(1 << b for b in range(4) if (i + (b & 1), j + (b >> 1)) in cases)
            r = (i % K) + K * (j % K)
            im.paste(terre_.crop((m * T, r * T, m * T + T, r * T + T)), (32 + i * T, 24 + j * T))
    if pleine:
        for j in range(2):
            for k, y in enumerate((10, 26)):
                for i in range(2):
                    x0, x1 = (0, L) if (j, k) in ((0, 1), (1, 0)) else ((8, L) if i == 0 else (0, L - 8))
                    v = (i + j * 2 + k * 3) % ALLURES
                    rang = ble.crop((v * L + x0, 4 * H, v * L + x1, 5 * H))
                    haut = 8 + j * T + y - PIED
                    im.alpha_composite(rang, (16 + i * T - 8 + x0, max(0, haut)), (0, max(0, -haut)))
    return im


def main():
    rels = ["tiles/carte/labour.png"] + ["sprites/champs/%s.png" % n for n in C]
    os.makedirs(os.path.join(ASSETS, "sprites/champs"), exist_ok=True)
    terre().save(os.path.join(ASSETS, rels[0]))
    for n, r in zip(C, rels[1:]):
        culture(n).save(os.path.join(ASSETS, r))
    for nom, pleine in (("parcelle", True), ("parcelle_nue", False)):
        rels.append("sprites/champs/%s.png" % nom)
        vignette(pleine).save(os.path.join(ASSETS, rels[-1]))
    for i, im in enumerate(lin_sauvage()):
        rels.append("sprites/props/lin_sauvage_%d.png" % (i + 1))
        im.save(os.path.join(ASSETS, rels[-1]))
    declarer(rels)
    print("champs :", len(rels), "planches")


if __name__ == "__main__":
    main()
