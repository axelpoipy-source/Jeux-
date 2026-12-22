"""Oiseaux redessinés par PixelLab (personnages v3 sans squelette, vue 3/4 basse, profil vers l'est) :
repos (picore), marche (sautille), vol (battements). Usage : python3 oiseaux_pl.py creer | animer | recuperer | integrer
Suivi : bruts/oiseaux.json ; exports ZIP : bruts/oiseaux/<id>/."""
import glob, io, json, os, sys, zipfile
from PIL import Image
import pl
import palette_pl as pp

SUIVI = os.path.join(pl.ICI, "bruts", "oiseaux.json")
COMMUN = "wild bird, realistic proportions, natural muted colors, highly detailed, no orange"
# id : (description, taille px de la génération)
OISEAUX = {
    "corbeau": ("common raven, glossy black plumage, heavy black beak", 48),
    "choucas": ("western jackdaw, small dark grey crow with pale grey nape and pale eye", 40),
    "perdrix": ("grey partridge, plump brown-grey bird with chestnut face and dark belly patch", 40),
    "pigeon_ramier": ("wood pigeon, blue-grey bird with white neck patch and pinkish breast", 40),
    "ganga": ("pin-tailed sandgrouse, sandy speckled plumage, long pointed tail", 40),
    "goeland": ("herring gull, white head and body, pale grey wings with black tips, yellow beak", 48),
    "outarde": ("great bustard, large ground bird, grey head, barred brown back, white underparts", 64),
    "heron": ("grey heron, tall grey wading bird, long neck, long yellow beak, black crest stripe", 64),
}
ANIMS = [
    ("idle", "stands on the ground and pecks at the ground, small head movements", 6),
    ("marche", "walks forward on the ground with small hopping steps", 6),
    ("vol", "flies forward flapping its wings, seen from the side", 6),
]
# Taille au sol en unités du monde (hauteur de l'oiseau debout ; l'homme en fait 30). PixelLab ne descend
# pas assez bas en taille de génération : ses dessins sont réduits à l'intégration (Axel, 22/12 : « les
# oiseaux sont trop gros », le corbeau arrivait à la poitrine de l'homme).
HAUTEUR = {"corbeau": 11, "choucas": 8.5, "perdrix": 8, "pigeon_ramier": 8.5, "ganga": 8, "goeland": 10.5,
           "outarde": 14, "heron": 17}
FPS = {"idle": 5, "marche": 8, "vol": 10}


def _s():
    return json.load(open(SUIVI)) if os.path.exists(SUIVI) else {}


def _g(s):
    json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)


def creer(seuls=None):
    s = _s()
    for b, (texte, t) in OISEAUX.items():
        if b in s or (seuls and b not in seuls):
            continue
        r = pl.post("/create-character-v3", {"description": texte + ", " + COMMUN, "image_size": {"width": t, "height": t},
                                              "view": "low top-down", "template_id": "custom", "detail": "high detail",
                                              "outline": "single color black outline", "name": "oiseau " + b})
        s[b] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
        _g(s)
        print(b, r.get("status"), flush=True)


def creer_vol(seuls=None):
    """Le vol : un second personnage, l'oiseau ailes déployées vu de profil, animé à part."""
    s = _s()
    for b, (texte, t) in OISEAUX.items():
        if b not in s or "vol" in s[b] or (seuls and b not in seuls):
            continue
        r = pl.post("/create-character-v3", {"description": texte + ", in flight with wings spread wide open, seen from the side, " + COMMUN,
                                              "image_size": {"width": t, "height": t}, "view": "side", "template_id": "custom",
                                              "detail": "high detail", "outline": "single color black outline", "name": "oiseau vol " + b})
        s[b]["vol"] = {"perso": r.get("character_id"), "job": r.get("background_job_id")}
        _g(s)
        print(b, "vol", r.get("status"), flush=True)


def animer_vol():
    s = _s()
    for b, v in s.items():
        w = v.get("vol")
        if not w or w.get("anims"):
            continue
        if pl.get(f"/background-jobs/{w['job']}").get("status") != "completed":
            print(b, "vol pas prêt")
            continue
        r = pl.post("/characters/animations", {"character_id": w["perso"], "mode": "v3", "directions": ["east"],
                                               "animation_name": "vol", "frame_count": 6,
                                               "action_description": "flies forward, flapping its wings in full strokes up and down"})
        w["anims"] = {"vol": r.get("background_job_ids")}
        _g(s)
        print(b, "vol anim", r.get("status"), flush=True)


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
        for nom, texte, n in ANIMS:
            if nom == "vol":
                continue
            r = pl.post("/characters/animations", {"character_id": v["perso"], "mode": "v3", "directions": ["east"],
                                                   "animation_name": nom, "action_description": texte, "frame_count": n})
            v["anims"][nom] = r.get("background_job_ids")
            _g(s)
            print(b, nom, r.get("status"), flush=True)


def recuperer():
    s = _s()
    for b, v in s.items():
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{v['perso']}/zip", brut=True)))
        z.extractall(os.path.join(pl.ICI, "bruts", "oiseaux", b))
        print(b, len(z.namelist()))
        if v.get("vol", {}).get("anims"):
            z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{v['vol']['perso']}/zip", brut=True)))
            z.extractall(os.path.join(pl.ICI, "bruts", "oiseaux", b + "_vol"))


def reduire(im, k):
    """Réduction par moyenne de surface, couleurs pondérées par l'opacité (pas de liseré sombre ni clair)."""
    t = (max(1, round(im.width * k)), max(1, round(im.height * k)))
    return im.convert("RGBa").resize(t, Image.BOX).convert("RGBA")


def integrer():
    obj_f = os.path.join(pp.RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(obj_f))
    par_id = {o["id"]: o for o in obj["objets"]}
    faits = []
    for b in OISEAUX:
        rangs = {}
        for a, _, _ in ANIMS:
            dos = b + "_vol" if a == "vol" and os.path.isdir(os.path.join(pl.ICI, "bruts", "oiseaux", b + "_vol")) else b
            fs = sorted(glob.glob(os.path.join(pl.ICI, "bruts", "oiseaux", dos, "*", "animations", a, "east", "*.png")))
            rangs[a] = [Image.open(f).convert("RGBA") for f in fs]
        if not all(rangs.values()) or b not in par_id:
            print(b, "incomplet")
            continue
        debout = max(bb[3] - bb[1] for bb in (i.getbbox() for i in rangs["idle"]) if bb)
        k = min(1.0, HAUTEUR[b] * 2 / debout)       # 2 px par unité
        rangs = {a: [pp.quantifier(reduire(i, k)) for i in l] for a, l in rangs.items()}
        tous = [i for l in rangs.values() for i in l]
        bb = [i.getbbox() for i in tous if i.getbbox()]
        # rognage commun : tout l'oiseau dans toutes ses poses
        x0 = min(b_[0] for b_ in bb); y0 = min(b_[1] for b_ in bb); x1 = max(b_[2] for b_ in bb); y1 = max(b_[3] for b_ in bb)
        w = -(-(x1 - x0 + 2) // 4) * 4; h = -(-(y1 - y0 + 2) // 4) * 4
        n = max(len(l) for l in rangs.values())
        planche = Image.new("RGBA", (w * n, h * len(ANIMS)))
        for r, (a, _, _) in enumerate(ANIMS):
            for k, im in enumerate(rangs[a]):
                planche.alpha_composite(im.crop((x0, y0, x1, y1)), (k * w + (w - (x1 - x0)) // 2, r * h + h - 1 - (y1 - y0)))
        chemin = "sprites/%s_pl.png" % b
        planche.save(os.path.join(pp.RACINE, "assets", chemin))
        faits.append(chemin)
        sp = par_id[b]["sprite"]
        sp["feuille"] = chemin
        sp["cadre"] = [w // 2, h // 2]
        sp["animations"] = {a: {"ligne": r, "frames": len(rangs[a]), "fps": FPS[a]} for r, (a, _, _) in enumerate(ANIMS)}
        print(b, planche.size)
    open(obj_f, "w").write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")
    pp.declarer(faits)


if __name__ == "__main__":
    f = {"creer": creer, "creer_vol": creer_vol, "animer_vol": animer_vol, "animer": animer, "recuperer": recuperer, "integrer": integrer}[sys.argv[1]]
    f(sys.argv[2:]) if len(sys.argv) > 2 else f()
