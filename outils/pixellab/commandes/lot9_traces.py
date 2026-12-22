"""Lot 9 : traces persistantes sur la carte (souches, cendres, éboulis, éclats, tessons, flaques…),
plusieurs dessins chacune. Écrit props/carte/<trace>_pl_<k>.png et « variantes_carte » de data/traces."""
import glob, json, os
from PIL import Image

STYLE = ("prehistoric stone age survival game, small ground detail seen from a low top-down 3/4 angle, highly detailed "
         "pixel art, natural muted earthy colors, realistic, no shadow, transparent background, no text, no orange, no fire")

TRACES = {
    "souche": ("prehistoria", [
        "freshly cut tree stump with pale wood rings and rough bark, chopped with a stone axe, a few wood chips around",
        "low cut oak stump with jagged chopped top and wood chips",
        "cut birch stump with white bark and pale chopped top",
        "cut pine stump with resin drops and chips around",
        "old cut stump with roots spreading and moss on the bark",
        "small chopped sapling stump with splinters"]),
    "souche_calcinee": ("prehistoria", [
        "burnt black charred tree stump with grey ashes around",
        "charred tree stump split and blackened, cracked charcoal",
        "low burnt stump, black charcoal with grey ash and a few embers gone cold"]),
    "cendres": ("prehistoria", [
        "patch of cold grey ashes and a few charred sticks on the ground",
        "scattered grey and black ashes with small charcoal lumps",
        "round cold ash spot with half-burnt twig ends",
        "thin layer of pale grey ashes blown over the ground"]),
    "eboulis": ("minage", [
        "small heap of broken grey rock rubble and stone chips",
        "scatter of angular stone debris and dust",
        "pile of quarried stone fragments and gravel",
        "loose rubble of broken limestone chunks"]),
    "eclats_debitage": ("prehistoria", [
        "scatter of sharp flint flakes and a small exhausted flint core on the ground",
        "flint knapping debris: many small sharp grey-brown flakes",
        "a few flint chips and a broken flint nodule",
        "scatter of tiny flint shards around a flat stone"]),
    "foyer_pierres": ("prehistoria", [
        "old abandoned hearth: ring of fire-cracked stones with old dark ashes",
        "small ring of blackened stones around cold ashes",
        "broken hearth ring, some stones displaced, dark ashes"]),
    "tessons": ("minage", [
        "a few broken pottery shards of fired brown clay on the ground",
        "scattered fragments of a broken clay pot",
        "pieces of a cracked clay bowl on the ground",
        "small broken shards of dark fired pottery"]),
    "flaque": ("prehistoria", [
        "small shallow rain puddle on the ground reflecting the sky",
        "muddy rain puddle with ripples",
        "two small rain puddles on bare earth",
        "elongated rain puddle in a hollow of the ground"]),
}
OBJETS = {k: {"taille": 40, "manuel": True, "textes": v[1]} for k, v in TRACES.items()}


def apres():
    import palette_pl as pp
    R = pp.RACINE
    br = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bruts", "lot9_traces")
    faits = []
    par_fichier = {}
    for t, (fichier, _) in TRACES.items():
        fichier = "prehistoire" if fichier == "prehistoria" else fichier
        ims = [pp.quantifier(Image.open(f).convert("RGBA")) for f in sorted(glob.glob(os.path.join(br, t + "_[0-9]*.png")))]
        ims = [i.crop(i.getbbox()) for i in ims if i.getbbox()]
        if not ims:
            continue
        w = -(-max(i.width for i in ims) // 4) * 4
        h = -(-max(i.height for i in ims) // 4) * 4
        vs = []
        for k, i in enumerate(ims):
            c = Image.new("RGBA", (w, h))
            c.alpha_composite(i, ((w - i.width) // 2, (h - i.height) // 2))
            nom = "props/carte/%s_pl_%d.png" % (t, k + 1)
            c.save(os.path.join(R, "assets", nom))
            vs.append(nom)
        faits += vs
        par_fichier.setdefault(fichier, {})[t] = vs
    for fichier, ts in par_fichier.items():
        p = os.path.join(R, "data/traces/%s.json" % fichier)
        d = json.load(open(p))
        for t, vs in ts.items():
            dd = d["traces"][t]
            dd.pop("sprite_carte", None)
            dd["variantes_carte"] = vs
            if dd.get("sprite", "").startswith("props/carte/"):
                dd["sprite"] = vs[0]
        open(p, "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    pp.declarer(faits)
