"""Lot 7 : réserves du camp (vide ; moyen et plein en « états » PixelLab, etats_pl.py), poissons vus de
dessus (nage animée par ondulation), décor de grotte, couches et établi (liste « Visuels à refaire avec
PixelLab », rangs 5, 6 et 8)."""
import json, os
import numpy as np
from PIL import Image

STYLE = ("prehistoric stone age survival game, seen from a low top-down 3/4 angle, highly detailed pixel art, "
         "natural muted earthy colors, realistic, no shadow, transparent background, no text, no orange, no fire")

G = "sprites/grotte"
POISSONS = {
    "poisson": "brown trout with dark and faint red spots",
    "poisson_saumon": "atlantic salmon, silvery blue-grey back with small black spots",
    "poisson_brochet": "northern pike, long olive-green body with pale bars, flat duck-bill snout",
    "poisson_carpe": "common carp, deep bronze-olive body with large scales",
    "poisson_tanche": "tench, thick dark olive-green body, tiny scales, rounded fins",
    "poisson_bar": "european sea bass, silvery grey streamlined body",
    "poisson_maquereau": "atlantic mackerel, blue-green back with dark wavy stripes",
    "poisson_dorade": "gilt-head sea bream, deep silvery oval body, dark spot behind the head",
}
# PixelLab les a dessinés la tête à gauche : retournés, car toutes les feuilles de bêtes regardent vers
# la droite (sinon ils nagent à reculons ; Axel, 22/12).
TETE_A_GAUCHE = ["poisson_carpe", "poisson_tanche", "poisson_maquereau", "poisson_dorade"]
OBJETS = {}
for oid, t in POISSONS.items():
    OBJETS[oid] = {"taille": 40, "manuel": True, "dossier": "sprites/poissons", "textes": [
        "a single %s seen straight from above swimming horizontally to the right, dorsal view, slim, under clear water" % t,
        "a single %s seen from above swimming to the right, body slightly curved, dorsal view" % t]}
OBJETS.update({
    "stalagmite_petite": {"taille": 40, "dossier": G, "canevas": [40, 40], "textes": [
        "small limestone stalagmite stump on a cave floor, wet cream and grey calcite",
        "two short stubby stalagmites side by side on a cave floor, pale calcite",
        "small cluster of tiny calcite stalagmites in a shallow drip pool",
        "small cone-shaped stalagmite with wet glistening tip, beige calcite",
        "broken short stalagmite stump with flat top, grey and ochre calcite layers",
        "low rounded calcite boss on a cave floor, cream flowstone"]},
    "ossements_ours": {"taille": 40, "dossier": G, "textes": [
        "old cave bear skull with long fangs and a few scattered bones on a cave floor",
        "scattered cave bear bones: jawbone, ribs and a femur, yellowed and old",
        "cave bear skeleton remains half buried in clay: skull and vertebrae",
        "pile of old bear bones and a broken skull in a hollow of the cave floor"]},
    "couche_feuilles": {"taille": 40, "dossier": "sprites", "textes": [
        "long flat sleeping bed of dry leaves and ferns on the floor, seen from above",
        "flat bedding of dry grass and leaves on the floor, oval shape"]},
    "couche_peaux": {"taille": 40, "dossier": "sprites", "textes": [
        "flat sleeping bed of furry animal hides spread on the floor, seen from above",
        "two overlapping fur hides spread flat as a bed on the floor"]},
    "etabli_taille": {"taille": 40, "dossier": "sprites", "textes": [
        "flint knapping spot: flat anvil stone, hammerstone, antler billet and scattered flint flakes",
        "stone tool workshop on the ground: flat stone block, flint cores, sharp flakes and a leather pad"]},
    # 84 px
    "peau_provisions": {"taille": 84, "manuel": True, "dossier": "sprites/camp", "textes": [
        "large tanned animal hide spread flat on the ground, pegged at the corners with wooden stakes, empty"]},
    "remise": {"taille": 84, "manuel": True, "dossier": "sprites/camp", "textes": [
        "prehistoric open storage shed: four wooden posts, thatched reed roof, two empty wooden lattice shelves underneath"]},
    "stalagmite_grande": {"taille": 84, "dossier": G, "textes": [
        "tall limestone stalagmite rising from a cave floor, wet cream calcite with ochre bands",
        "tall slender stalagmite with rippled sides, pale grey calcite",
        "tall twin stalagmites fused at the base, beige and cream calcite",
        "tall thick stalagmite like melted candle wax, cream and light brown",
        "tall stalagmite with a broken tip, layered grey and ochre calcite",
        "tall knobbly stalagmite with small drip ledges, white and beige"]},
    "paroi_ornee": {"taille": 84, "dossier": G, "textes": [
        "low cave wall boulder of limestone with red ochre prehistoric paintings of aurochs",
        "limestone cave rock face with black charcoal paintings of horses",
        "cave rock with red ochre hand stencils and dots",
        "cave rock with a red ochre painting of a deer and a bison",
        "cave rock face with black charcoal mammoth outlines",
        "cave rock with red and black painted ibex and lines",
        "cave rock with faint ochre engraved horse heads",
        "cave rock with red ochre dots and a black painted lion"]},
    "paroi_lisse": {"taille": 84, "manuel": True, "dossier": G, "textes": [
        "smooth pale limestone cave wall boulder, clean flat face, unpainted",
        "smooth cream limestone rock face in a cave, flat clean surface, unpainted",
        "pale smooth calcite cave wall section with a flat face, unpainted",
        "light grey smooth limestone cave rock with a wide flat face, unpainted"]},
    # 128 px
    "colonne_calcite": {"taille": 128, "dossier": G, "textes": [
        "tall calcite column joining cave floor and ceiling, cream flowstone ripples",
        "tall thin calcite pillar in a cave, wet beige with darker bands",
        "tall thick calcite column like draped curtains, pale cream",
        "tall calcite column with knobbly bulges, grey and ochre"]},
    "puits_de_jour": {"taille": 128, "dossier": G, "textes": [
        "pool of pale daylight falling on a cave floor through a hole above, with moss, ferns and fallen leaves",
        "patch of soft daylight on a cave floor, small ferns, moss and wet stones",
        "round patch of light on a cave floor with fallen twigs, moss and a puddle"]},
    "sortie_grotte": {"taille": 128, "dossier": G, "textes": [
        "cave exit seen from inside: a bright opening in the rock with daylight, rough stone arch, scree"]},
})


def _ondule(im, phase, amp):
    """Nage : le corps ondule (la queue, à gauche, bat plus que la tête)."""
    a = np.array(im)
    out = np.zeros_like(a)
    ys, xs = np.nonzero(a[..., 3])
    if not len(xs):
        return im
    x0, x1 = xs.min(), xs.max()
    for x in range(a.shape[1]):
        if x < x0 or x > x1:
            continue
        t = 1 - (x - x0) / max(1, x1 - x0)          # 1 à la queue, 0 au museau
        d = int(round(amp * t * t * np.sin(phase + t * 2.4)))
        col = a[:, x]
        out[:, x] = np.roll(col, d, axis=0)
    return Image.fromarray(out)


def apres():
    import palette_pl as pp
    R = pp.RACINE
    bruts = os.path.join(os.path.dirname(__file__), "..", "bruts", "lot7_camp_grotte")
    faits = []
    d = json.load(open(os.path.join(R, "data/objets/prehistoire.json")))
    for o in d["objets"]:
        if o["id"] not in POISSONS:
            continue
        variantes = []
        for k in (1,):                       # la 2e (poisson courbé, comme sautant) ne nage pas bien
            f = os.path.join(bruts, "%s_%d.png" % (o["id"], k))
            if not os.path.exists(f):
                continue
            im = pp.quantifier(Image.open(f))
            im = im.crop(im.getbbox())
            if o["id"] in TETE_A_GAUCHE:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            if im.width > 44:
                im = im.resize((44, max(1, round(im.height * 44 / im.width))), Image.NEAREST)
            cad = Image.new("RGBA", (48, 24))
            cad.alpha_composite(im, ((48 - im.width) // 2, (24 - im.height) // 2))
            feuille = Image.new("RGBA", (192, 24))
            for i in range(4):
                feuille.alpha_composite(_ondule(cad, i * 1.5708, 2.2), (i * 48, 0))
            chemin = "sprites/poissons/%s_pl_%d.png" % (o["id"], k)
            feuille.save(os.path.join(R, "assets", chemin))
            variantes.append(chemin)
        if variantes:
            sp = o["sprite"]
            sp["feuille"] = variantes[0]
            sp["variantes"] = variantes
            faits += variantes
    open(os.path.join(R, "data/objets/prehistoire.json"), "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    faits += _etages(R, bruts)
    pp.declarer(faits)


def _sans_sol(im):
    """Retire une bande de sol uni que l'édition a parfois glissée sous l'objet."""
    a = np.array(im)
    h = a.shape[0]
    for y in range(h - 1, max(0, h - 10), -1):
        ligne = a[y][a[y, :, 3] > 0]
        if len(ligne) and len(np.unique(ligne[:, :3], axis=0)) <= 3 and len(ligne) > a.shape[1] * 0.5:
            a[y, :, 3] = 0
    return Image.fromarray(a)


def _planche(R, ims, chemin, pied=True):
    import palette_pl as pp
    ims = [pp.quantifier(i) for i in ims]
    ims = [i.crop(i.getbbox()) for i in ims]
    w = -(-max(i.width for i in ims) // 4) * 4
    h = -(-(max(i.height for i in ims) + 2) // 4) * 4
    f = Image.new("RGBA", (w, h * len(ims)))
    for r, i in enumerate(ims):
        f.alpha_composite(i, ((w - i.width) // 2, r * h + h - 2 - i.height))
    f.save(os.path.join(R, "assets", chemin))
    return w, h


def _etages(R, bruts):
    """Réserves vide / moyenne / pleine et parois lisses / peintes : une rangée par état."""
    faits = []
    E = os.path.join(bruts, "etats")
    d = json.load(open(os.path.join(R, "data/objets/camp.json")))
    for o in d["objets"]:
        if o["id"] in ("peau_provisions", "remise"):
            ims = [Image.open(os.path.join(bruts, o["id"] + "_1.png")).convert("RGBA")] + [
                _sans_sol(Image.open(os.path.join(E, "%s_%s.png" % (o["id"], e))).convert("RGBA")) for e in ("moyen", "plein")]
            chemin = "sprites/camp/%s_pl.png" % o["id"]
            w, h = _planche(R, ims, chemin)
            o["sprite"]["feuille"] = chemin
            o["sprite"]["cadre"] = [w // 2, h // 2]
            faits.append(chemin)
    open(os.path.join(R, "data/objets/camp.json"), "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    d = json.load(open(os.path.join(R, "data/objets/grotte.json")))
    for o in d["objets"]:
        if o["id"] != "paroi_lisse":
            continue
        tailles, vs = [], []
        for k in (1, 2, 4):
            ims = [Image.open(os.path.join(bruts, "paroi_lisse_%d.png" % k)).convert("RGBA"),
                   Image.open(os.path.join(E, "paroi_lisse_%d_peinte.png" % k)).convert("RGBA")]
            chemin = "sprites/grotte/paroi_lisse_pl_%d.png" % k
            tailles.append(_planche(R, ims, chemin))
            vs.append(chemin)
        # même cadre pour toutes : on recolle chaque planche au plus grand cadre
        w = max(t[0] for t in tailles); h = max(t[1] for t in tailles)
        for c, (cw, ch) in zip(vs, tailles):
            p = os.path.join(R, "assets", c)
            src = Image.open(p)
            f = Image.new("RGBA", (w, 2 * h))
            for r in range(2):
                f.alpha_composite(src.crop((0, r * ch, cw, (r + 1) * ch)), ((w - cw) // 2, r * h + h - ch))
            f.save(p)
        o["sprite"].update({"feuille": vs[0], "variantes": vs, "cadre": [w // 2, h // 2]})
        faits += vs
    open(os.path.join(R, "data/objets/grotte.json"), "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    return faits


B = "bruts/lot7_camp_grotte/"
ETATS = [
    (B + "peau_provisions_1.png", "add a few provisions on the hide: a small pile of dried meat strips, a little heap of hazelnuts and a bundle of roots; most of the hide still visible", B + "etats/peau_provisions_moyen.png"),
    (B + "peau_provisions_1.png", "the hide is covered with plenty of provisions: piles of dried meat strips, heaps of hazelnuts and berries, bundles of roots, rolled furs and a few flint nodules", B + "etats/peau_provisions_plein.png"),
    (B + "remise_1.png", "put a few stored goods on the shelves: a stack of firewood, two woven baskets and a bundle of dried meat", B + "etats/remise_moyen.png"),
    (B + "remise_1.png", "the shelves are full of stored goods: stacked firewood, woven baskets of nuts and berries, bundles of dried meat and herbs, rolled hides, clay-free leather bags", B + "etats/remise_plein.png"),
    (B + "paroi_lisse_1.png", "add prehistoric red ochre paintings on the flat face: a running aurochs and red hand stencils", B + "etats/paroi_lisse_1_peinte.png"),
    (B + "paroi_lisse_2.png", "add prehistoric paintings on the flat face: a red ochre deer and black charcoal dots", B + "etats/paroi_lisse_2_peinte.png"),
    (B + "paroi_lisse_4.png", "add prehistoric paintings on the flat face: black charcoal horses and red ochre lines", B + "etats/paroi_lisse_4_peinte.png"),
]
