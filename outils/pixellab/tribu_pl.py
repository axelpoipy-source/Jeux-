"""Lot 2b : la tribu redessinée par PixelLab, même méthode que le héros (personnage 8 directions,
vue 3/4 basse, gabarit « mannequin », 64 px ; l'enfant plus petit).

Trois personnes (homme, femme, enfant) en pagne, puis deux tenues par personne tirées du même
personnage (POST /v2/create-character-state : même visage, mêmes couleurs) : vêtement chaud (fourrure)
et vêtement léger (fibres tressées). Chaque tenue reçoit les 8 gestes de la tribu en face, dos, profil.
Usage : python3 tribu_pl.py creer | tenues | animer | recuperer
Suivi : bruts/tribu.json ; exports ZIP : bruts/tribu/<personne>_<tenue>/.
"""
import io, json, os, sys, time, zipfile
import pl

SUIVI = os.path.join(pl.ICI, "bruts", "tribu.json")
COMMUN = ("muted earthy natural colors, prehistoric, realistic proportions, detailed, no weapon, no orange")
PERSONNES = {
    "homme": ("prehistoric hunter-gatherer man, lean and wiry, short curly black hair and thin beard, tanned skin, "
              "wearing only a simple hide loincloth tied with a cord, barefoot", 64),
    "femme": ("prehistoric hunter-gatherer woman, long braided dark brown hair, light brown skin, "
              "wearing a simple hide wrap skirt and a hide band across the chest, barefoot, bone bead necklace", 64),
    "enfant": ("prehistoric child about eight years old, small and slim, messy short brown hair, "
               "wearing a small hide loincloth, barefoot", 48),
}
TENUES = {
    "vetement_chaud": "now dressed for the cold: thick brown fur coat with hood down, fur leggings and fur-wrapped boots",
    "vetement_leger": "now dressed for heat: light loose sleeveless tunic of pale woven plant fibers, sandals",
}
TROIS = ["south", "north", "east"]
ANIMS = [
    ("idle", {"template_action": "idle breathing", "mode": "pixminimax"}),
    ("marche", {"template_action": "walking"}),
    ("course", {"template_action": "running"}),
    ("action", {"action_description": "crouches down, picks a small stone up from the ground with one hand, and stands back up", "frame_count": 8}),
    ("cueillir", {"action_description": "leans slightly forward and picks berries from a low bush in front with both hands, bringing them to the chest", "frame_count": 8}),
    ("cueillir_haut", {"action_description": "reaches up high with one arm to pick a fruit from a tree branch above the head, then lowers the arm", "frame_count": 8}),
    ("frapper", {"action_description": "raises a grey flint hand stone overhead with both hands and strikes it down hard in front, chopping", "frame_count": 8}),
    ("boire", {"action_description": "kneels down, scoops water with cupped hands and drinks from them", "frame_count": 8}),
]


def _suivi():
    return json.load(open(SUIVI)) if os.path.exists(SUIVI) else {}


def _garder(s):
    json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)


def creer():
    s = _suivi()
    for p, (texte, taille) in PERSONNES.items():
        if p + "_" in s:
            continue
        r = pl.post("/create-character-v3", {"description": texte + ", " + COMMUN, "image_size": {"width": taille, "height": taille},
                                              "view": "low top-down", "template_id": "mannequin", "detail": "high detail",
                                              "outline": "single color black outline", "name": "tribu " + p})
        s[p + "_"] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
        _garder(s)
        print(p, r, flush=True)


def tenues():
    s = _suivi()
    for p in PERSONNES:
        for t, texte in TENUES.items():
            cle = p + "_" + t
            if cle in s:
                continue
            r = pl.post("/create-character-state", {"character_id": s[p + "_"]["perso"], "edit_description": texte,
                                                     "state_name": t, "use_color_palette_from_reference": False})
            s[cle] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
            _garder(s)
            print(cle, r, flush=True)


def animer(cles=None):
    s = _suivi()
    for cle, v in s.items():
        if (cles and cle not in cles) or v.get("anims"):
            continue
        v["anims"] = {}
        for nom, opts in ANIMS:
            corps = {"character_id": v["perso"], "mode": "v3", "directions": TROIS, "animation_name": nom}
            corps.update(opts)
            r = pl.post("/characters/animations", corps)
            v["anims"][nom] = r.get("background_job_ids")
            _garder(s)
            print(cle, nom, r.get("status"), flush=True)


def recuperer():
    s = _suivi()
    for cle, v in s.items():
        if not cle.endswith("_"):      # l'export d'un personnage contient toutes ses tenues
            continue
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{v['perso']}/zip", brut=True)))
        d = os.path.join(pl.ICI, "bruts", "tribu", cle.rstrip("_"))
        z.extractall(d)
        print(cle, len(z.namelist()), "fichiers")


if __name__ == "__main__":
    {"creer": creer, "tenues": tenues, "animer": lambda: animer(sys.argv[2:] or None), "recuperer": recuperer}[sys.argv[1]]()
