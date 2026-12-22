"""Lot 13 : icônes d'interface figuratives (besoins, saisons, temps, ressenti, branches de l'arbre, boutons
du haut) redessinées par PixelLab au style des icônes de ressources. Les symboles purs (croix, zoom,
flèches) et les cadres restent dessinés à la main. Seules les icônes jugées meilleures sont gardées (GARDER)."""
import os
from PIL import Image

STYLE = ("game interface icon for a prehistoric survival game, single object centered, clear readable silhouette, "
         "detailed pixel art, natural muted colors, dark outline, transparent background, no text, no orange")
ICONES = {
    "besoin_eau": "a single drop of clear blue water", "besoin_nourriture": "roasted meat on a bone",
    "besoin_sante": "red heart", "besoin_sommeil": "pale crescent moon with two small stars",
    "saison_printemps": "green sprouting twig with small white blossoms", "saison_ete": "golden wheat ear under a small sun",
    "saison_automne": "brown and red autumn oak leaf", "saison_hiver": "snow-covered small fir tree",
    "temps": "small sun with soft rays", "temps_nuageux": "grey cloud", "temps_pluie": "grey cloud with falling rain",
    "temps_orage": "dark cloud with a lightning bolt", "temps_neige": "cloud with falling snowflakes",
    "temps_brouillard": "wavy bands of pale mist", "ressenti_froid": "white snowflake crystal",
    "ressenti_chaleur": "wavy heat lines rising from a hot stone", "ressenti_rechauffe": "two open hands warmed above a small glow",
    "branche_feu": "small campfire of crossed sticks with a little flame", "branche_chasse": "spear with flint point",
    "branche_outils": "flint hand axe", "branche_habitat": "small hide tent", "branche_vetements": "fur tunic",
    "branche_mines": "antler pick and a lump of ore", "branche_art": "red ochre hand print on a stone",
    "branche_agriculture": "sprouting wheat seedling in soil", "branche_voyage": "pair of leather foot wraps and a walking stick",
    "chasseur": "prehistoric hunter silhouette holding a spear", "poids": "simple wooden balance scale with two stones",
    "point_savoir": "small glowing star of knowledge", "tribu": "three small prehistoric people side by side",
    "vivres": "woven basket full of food", "icone_sac": "leather backpack bag", "icone_livre": "open book of stitched hide pages",
    "icone_carte": "rolled hide map", "icone_camp": "hide tent with a small campfire",
    "icone_arbre": "small tree of knowledge with branches", "icone_logement": "small round hut",
    "icone_manger": "wooden bowl of food", "icone_fabriquer": "hammerstone and flint core", "icone_savoirs": "glowing idea spark above a stone",
    "reserve_ouvrir": "open storage basket", "reglages/musique": "bone flute", "reglages/voix": "storyteller face speaking",
    "reglages/bruits": "rustling leaves and a bird", "reglages/plume": "a bird feather",
}
OBJETS = {k.replace("/", "__"): {"taille": 24, "manuel": True, "texte": v, "n": 1} for k, v in ICONES.items()}
ECARTEES = {"temps", "chasseur", "tribu", "icone_savoirs", "icone_fabriquer", "icone_livre"}   # moins lisibles que les anciennes ; livre et fabriquer : outils/assets_boutons_atelier.py
GARDER = [k for k in ICONES if k not in ECARTEES]


def apres():
    import palette_pl as pp
    br = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bruts", "lot13_ui")
    faits = []
    for k in ICONES:
        if GARDER is not None and k not in GARDER:
            continue
        f = os.path.join(br, k.replace("/", "__") + "_1.png")
        if not os.path.exists(f):
            continue
        dest = os.path.join(pp.RACINE, "assets", "ui", k + ".png")
        w, h = Image.open(dest).size
        im = pp.quantifier(Image.open(f).convert("RGBA"))
        im = im.crop(im.getbbox())
        if im.width > w or im.height > h:
            im.thumbnail((w, h), Image.NEAREST)
        c = Image.new("RGBA", (w, h))
        c.alpha_composite(im, ((w - im.width) // 2, (h - im.height) // 2))
        c.save(dest)
        faits.append("ui/%s.png" % k)
    pp.declarer(faits)
    print(len(faits), "icônes d'interface")
