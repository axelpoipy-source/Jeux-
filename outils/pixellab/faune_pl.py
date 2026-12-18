"""Lot 3 : la faune redessinée par PixelLab (personnages à quatre pattes, 8 directions, vue 3/4 basse).
Chaque bête : repos, marche, fuite (course) vues de profil, de face et de dos.
Usage : python3 faune_pl.py creer | animer | recuperer
Suivi : bruts/faune.json ; exports ZIP : bruts/faune/<id>/.
"""
import io, json, os, sys, zipfile
import pl

SUIVI = os.path.join(pl.ICI, "bruts", "faune.json")
COMMUN = "wild animal, realistic proportions, natural muted colors, highly detailed, no orange"
# id : (description, gabarit, taille px)
BETES = {
    "lapin": ("wild european rabbit, grey-brown fur, white tail", "dog", 40),
    "lievre_desert": ("cape hare, sandy fur, very long ears", "dog", 44),
    "marmotte": ("alpine marmot, thick brown-grey fur", "dog", 44),
    "loup": ("grey wolf, thick grey fur, pale belly", "dog", 64),
    "hyene": ("spotted hyena, sandy fur with dark spots, sloping back", "dog", 88),
    "renard": None,
    "biche": ("red deer hind, female deer without antlers, light brown coat", "horse", 64),
    "cerf": ("red deer stag, large branching antlers, reddish brown coat", "horse", 72),
    "gazelle": ("gazelle, slender, sandy coat with dark side stripe, ringed horns", "horse", 80),
    "bouquetin": ("alpine ibex, stocky grey-brown goat with long curved ridged horns", "horse", 88),
    "renne": ("reindeer, thick grey-white coat, large antlers", "horse", 104),
    "cheval": ("wild przewalski horse, dun coat, short dark upright mane", "horse", 112),
    "aurochs": ("aurochs bull, extinct wild cattle, very dark brown coat with pale back stripe, long forward-curving horns", "horse", 96),
    "buffle": ("cape buffalo, dark heavy body, thick curved horns", "horse", 128),
    "sanglier": ("wild boar, bristly dark grey-brown coat, small tusks", "bear", 80),
    "ours": ("cave bear, huge brown bear, thick fur", "bear", 112),
    "lion_cavernes": ("cave lion, large maneless lion, pale tawny coat", "lion", 128),
    "mammouth": ("woolly mammoth, long shaggy brown hair, long curved tusks, trunk", "bear", 128),
}
BETES = {k: v for k, v in BETES.items() if v}
TROIS = ["east"]   # profil seulement (budget du 18/12 : les bêtes restent de profil, comme avant)
ANIMS = [
    ("idle", {"template_action": "idle breathing", "mode": "pixminimax"}),
    ("marche", {"action_description": "walks calmly at a slow pace", "frame_count": 8}),
    ("fuite", {"action_description": "runs away fast at full gallop", "frame_count": 8}),
]


def _s():
    return json.load(open(SUIVI)) if os.path.exists(SUIVI) else {}


def _g(s):
    json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)


def creer():
    s = _s()
    for b, (texte, gab, t) in BETES.items():
        if b in s:
            continue
        r = pl.post("/create-character-v3", {"description": texte + ", " + COMMUN, "image_size": {"width": t, "height": t},
                                              "view": "low top-down", "template_id": gab, "detail": "high detail",
                                              "outline": "single color black outline", "name": "faune " + b})
        s[b] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
        _g(s)
        print(b, r.get("status"), flush=True)


def animer():
    s = _s()
    for b, v in s.items():
        if v.get("anims"):
            continue
        st = pl.get(f"/background-jobs/{v['job']}").get("status")
        if st != "completed":
            print(b, "pas prêt :", st)
            continue
        v["anims"] = {}
        for nom, opts in ANIMS:
            corps = {"character_id": v["perso"], "mode": "v3", "directions": TROIS, "animation_name": nom}
            corps.update(opts)
            try:
                r = pl.post("/characters/animations", corps)
            except RuntimeError as e:     # pixminimax plafonne la taille : repos décrit en v3
                if nom != "idle":
                    raise
                corps = {"character_id": v["perso"], "mode": "v3", "directions": TROIS, "animation_name": nom,
                         "action_description": "stands still, breathing calmly, small head movement", "frame_count": 8}
                r = pl.post("/characters/animations", corps)
                print(b, "repos en v3 :", str(e)[:120])
            v["anims"][nom] = r.get("background_job_ids")
            _g(s)
            print(b, nom, r.get("status"), flush=True)


def recuperer():
    s = _s()
    for b, v in s.items():
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{v['perso']}/zip", brut=True)))
        z.extractall(os.path.join(pl.ICI, "bruts", "faune", b))
        print(b, len(z.namelist()))


if __name__ == "__main__":
    {"creer": creer, "animer": animer, "recuperer": recuperer}[sys.argv[1]]()
