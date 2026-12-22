"""Figurants de la cinématique (paysans, soldats, habitants de la cité) dessinés par PixelLab, même méthode que
la tribu (tribu_pl.py). Usage : python3 figurants_pl.py creer | animer | recuperer | feuilles
Suivi : bruts/figurants.json ; exports : bruts/figurants/<nom>/ ; sortie : assets/cinematique/<nom>[_face|_dos].png
(cadres de 80x88 px, piquier 80x152 ; rangées : repos, marche, course, action, cueillir)."""
import glob, io, json, os, sys, zipfile

from PIL import Image

import pl

SUIVI = os.path.join(pl.ICI, "bruts", "figurants.json")
BRUT = os.path.join(pl.ICI, "bruts", "figurants")
SORTIE = os.path.join(os.path.dirname(os.path.dirname(pl.ICI)), "assets", "cinematique")
COMMUN = ", realistic proportions, highly detailed, natural muted colors, no orange"
E, S, N = "east", "south", "north"
FAUCHE = "bends forward and reaps the wheat with a sickle in a wide swing, gathers the stalks, straightens up"
PERSOS = {
    "serf_a": ("medieval peasant man, blue linen tunic, brown hose, leather belt, wide straw hat", 64, {"idle": [E], "marche": [E]}),
    "serf_b": ("medieval peasant man, olive green tunic with rolled sleeves, brown hose, white linen coif, holding a small iron sickle", 64, {"cueillir": [E]}),
    "serve_a": ("medieval peasant woman, long madder red dress, linen apron, white headscarf, holding a small iron sickle", 64, {"marche": [E], "cueillir": [E]}),
    "serve_b": ("medieval peasant woman, long ochre yellow dress, linen apron, wide straw hat, holding a small iron sickle", 64, {"cueillir": [E]}),
    "piquier": ("late medieval infantry soldier, steel morion helmet, steel breastplate over a dark red gambeson, leather boots, right fist held in front of the chest, empty hands", 64, {"marche": [E]}),
    "artilleur": ("late medieval cannon gunner, steel kettle hat, padded brown and red jacket, leather gloves, leather boots", 64, {"idle": [E], "cueillir": [E]}),
    "cite_h": ("ancient antiquity city man, long white linen tunic with dark red trim, sandals, short beard", 64, {"idle": [E, S, N], "marche": [E], "action": [E]}),
    "cite_h2": ("ancient antiquity merchant man, blue tunic with golden trim, draped cloak, sandals", 64, {"idle": [E], "marche": [E], "action": [E]}),
    "cite_f": ("ancient antiquity city woman, long white pleated dress, blue shawl, golden belt, hair in a bun, sandals", 64, {"idle": [E, S], "marche": [E]}),
    "cite_f2": ("ancient antiquity city woman, long dark red dress, golden jewels, long black hair, sandals", 64, {"idle": [E, S, N], "marche": [E]}),
    "cite_e": ("child about eight years old of an ancient city, short white tunic with golden belt, sandals, curly hair", 48, {"idle": [E, S, N], "marche": [E], "cueillir": [E]}),
}
GESTES = {"idle": {"template_action": "idle breathing", "mode": "pixminimax"}, "marche": {"template_action": "walking"},
          "action": {"action_description": "talks and gestures with one raised hand, pointing ahead, then lowers it", "frame_count": 8},
          "cueillir": {"action_description": FAUCHE, "frame_count": 8}}
PROPRE = {("artilleur", "cueillir"): "leans forward, pushes a ramrod into a cannon with both hands, then steps back",
          ("cite_e", "cueillir"): "bends down and plays with small knucklebones on the ground"}
RANGEES = ["idle", "marche", "course", "action", "cueillir"]


def suivi():
    return json.load(open(SUIVI)) if os.path.exists(SUIVI) else {}


def garder(s):
    json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)


def creer():
    s = suivi()
    for n, (texte, t, _) in PERSOS.items():
        if n not in s:
            r = pl.post("/create-character-v3", {"description": texte + COMMUN, "image_size": {"width": t, "height": t},
                        "view": "low top-down", "template_id": "mannequin", "detail": "high detail",
                        "outline": "single color black outline", "name": "cinématique " + n})
            s[n] = {"perso": r["character_id"], "job": r["background_job_id"], "anims": {}}
            garder(s)
    for n in s:
        print(n, pl.attendre_tache(s[n]["job"])["status"], flush=True)


def animer():
    s = suivi()
    for n, (_, _, g) in PERSOS.items():
        for a, dirs in g.items():
            if a in s[n]["anims"]:
                continue
            corps = {"character_id": s[n]["perso"], "mode": "v3", "directions": dirs, "animation_name": a, **GESTES[a]}
            if (n, a) in PROPRE:
                corps["action_description"] = PROPRE[(n, a)]
            s[n]["anims"][a] = pl.post("/characters/animations", corps).get("background_job_ids")
            garder(s)
            print(n, a, flush=True)


def recuperer():
    s = suivi()
    for n in s:
        for a, js in s[n]["anims"].items():
            for j in js:
                st = pl.attendre_tache(j)["status"]
                if st != "completed":
                    print(n, a, st)
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{s[n]['perso']}/zip", brut=True)))
        for m in z.infolist():      # rester dans le dossier prévu
            d = os.path.realpath(os.path.join(BRUT, n, m.filename))
            if d.startswith(os.path.realpath(BRUT)) and m.filename.endswith((".png", ".json")):
                z.extract(m, os.path.join(BRUT, n))
        print(n, len(z.namelist()), flush=True)


if __name__ == "__main__":
    avant = pl.solde()
    {"creer": creer, "animer": animer, "recuperer": recuperer}[sys.argv[1]]()
    pl.noter("figurants de la cinématique : " + sys.argv[1] + " (solde partagé)", avant, pl.solde())
    print(pl.solde())
