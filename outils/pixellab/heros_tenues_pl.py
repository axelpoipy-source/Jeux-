"""Tenues du héros PixelLab : vêtement chaud (fourrure) et vêtement léger (fibres tressées), tirées du
personnage du héros (POST /v2/create-character-state : même visage, mêmes couleurs), comme la tribu
(tribu_pl.py). Chaque tenue reçoit les gestes du héros (anims_heros.py) : 8 en face, dos et profil,
plus lancer, pêcher et ramer de profil.
Usage : python3 heros_tenues_pl.py tenues | capes | animer | recuperer
La cape de fourrure (capes) est aussi tirée des trois personnes de la tribu (bruts/tribu.json).
Suivi : bruts/heros_tenues.json ; export ZIP : bruts/heros/ (le personnage et toutes ses tenues).
"""
import io, json, os, sys, time, zipfile
import pl

PERSO = "78e31449-1d00-40fc-874b-06a13f3d28da"
SUIVI = os.path.join(pl.ICI, "bruts", "heros_tenues.json")
TROIS = ["south", "north", "east"]
ANIMS_HEROS = [
    ("idle", {"template_action": "idle breathing", "mode": "pixminimax"}, TROIS),
    ("marche", {"template_action": "walking"}, TROIS),
    ("course", {"template_action": "running"}, TROIS),
    ("action", {"action_description": "crouches down, picks a small stone up from the ground with one hand, and stands back up", "frame_count": 8}, TROIS),
    ("cueillir", {"action_description": "leans slightly forward and picks berries from a low bush in front of him with both hands, bringing them to his chest", "frame_count": 8}, TROIS),
    ("cueillir_haut", {"action_description": "reaches up high with one arm to pick a fruit from a tree branch above his head, then lowers his arm", "frame_count": 8}, TROIS),
    ("frapper", {"action_description": "raises a grey flint hand stone overhead with both hands and strikes it down hard in front of him, chopping", "frame_count": 8}, TROIS),
    ("boire", {"action_description": "kneels down, scoops water with cupped hands and drinks from them", "frame_count": 8}, TROIS),
    ("lancer", {"action_description": "throws a long wooden spear forward with a strong overhand throw, his hand ends empty", "frame_count": 8}, ["east"]),
    ("pecher", {"action_description": "holds a wooden fishing spear with both hands and stabs it straight down into the water in front of his feet, then pulls it back up", "frame_count": 8}, ["east"]),
    ("ramer", {"action_description": "kneels low and paddles with a long wooden paddle on one side, rhythmic paddling strokes", "frame_count": 8}, ["east"]),
]
TENUES = {
    "vetement_chaud": "now dressed for the cold: thick brown fur coat with hood down, fur leggings and fur-wrapped boots",
    "vetement_leger": "now dressed for heat: light loose sleeveless tunic of pale woven plant fibers, sandals",
}
# première protection, avant l'aiguille : une peau à poils jetée sur les épaules (héros et tribu)
CAPE = ("cape_fourrure", "now wearing a simple untailored brown fur hide draped over the shoulders like a cape, "
        "tied at the neck with a leather cord, still wearing the loincloth underneath, bare legs, barefoot")
TRIBU = os.path.join(pl.ICI, "bruts", "tribu.json")


def _suivi():
    return json.load(open(SUIVI)) if os.path.exists(SUIVI) else {}


def _garder(s):
    json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)


def tenues():
    s = _suivi()
    avant = pl.solde()
    for t, texte in TENUES.items():
        if t in s:
            continue
        r = pl.post("/create-character-state", {"character_id": PERSO, "edit_description": texte,
                                                 "state_name": t, "use_color_palette_from_reference": False})
        s[t] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
        _garder(s)
        print(t, r, flush=True)
    pl.noter("héros : 2 tenues (create-character-state)", avant, pl.solde())


def capes():
    """La cape de fourrure pour le héros, l'homme, la femme et l'enfant de la tribu."""
    s = _suivi()
    tr = json.load(open(TRIBU))
    persos = {"heros": PERSO, **{p: tr[p + "_"]["perso"] for p in ("homme", "femme", "enfant")}}
    avant = pl.solde()
    for p, perso in persos.items():
        cle = CAPE[0] if p == "heros" else p + "_" + CAPE[0]
        if cle in s:
            continue
        r = pl.post("/create-character-state", {"character_id": perso, "edit_description": CAPE[1],
                                                 "state_name": CAPE[0], "use_color_palette_from_reference": False})
        s[cle] = {"perso": r.get("character_id"), "job": r.get("background_job_id"), "personne": p}
        _garder(s)
        print(cle, r, flush=True)
    pl.noter("capes de fourrure : héros + tribu (create-character-state)", avant, pl.solde())


def animer(cles=None):
    s = _suivi()
    avant = pl.solde()
    for cle, v in s.items():
        if cles and cle not in cles:
            continue
        v.setdefault("anims", {})
        # la cape de la tribu : gestes principaux seulement (budget) ; integrer_tribu.py comble les
        # autres rangées avec le geste le plus proche (REPLI)
        liste = ANIMS_HEROS if v.get("personne", "heros") == "heros" else \
            [a for a in ANIMS_HEROS if a[0] in ("idle", "marche", "course", "cueillir", "frapper")]
        for nom, opts, dirs in liste:
            if nom in v["anims"]:
                continue
            corps = {"character_id": v["perso"], "mode": "v3", "directions": dirs, "animation_name": nom}
            corps.update(opts)
            while True:     # compte PixelLab : peu de tâches à la fois, on attend qu'une place se libère
                try:
                    r = pl.post("/characters/animations", corps)
                    break
                except RuntimeError as e:
                    if "429" not in str(e):
                        raise
                    time.sleep(30)
            v["anims"][nom] = r.get("background_job_ids")
            _garder(s)
            print(cle, nom, r.get("status"), flush=True)
    pl.noter("gestes des tenues : " + ", ".join(cles or s.keys()), avant, pl.solde())


def recuperer():
    tr = json.load(open(TRIBU))
    for nom, perso in [("heros", PERSO)] + [("tribu/" + p, tr[p + "_"]["perso"]) for p in ("homme", "femme", "enfant")]:
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{perso}/zip", brut=True)))
        z.extractall(os.path.join(pl.ICI, "bruts", nom))
        print(nom, len(z.namelist()), "fichiers")


if __name__ == "__main__":
    {"tenues": tenues, "capes": capes, "animer": lambda: animer(sys.argv[2:] or None), "recuperer": recuperer}[sys.argv[1]]()
