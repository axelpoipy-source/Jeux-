"""Lot 1 : animations du héros PixelLab (vue 3/4, face = south, dos = north, profil = east)."""
import json, sys, pl
PERSO = "78e31449-1d00-40fc-874b-06a13f3d28da"
TROIS = ["south", "north", "east"]
ANIMS = [
    ("idle", {"template_action": "idle breathing", "mode": "pixminimax"}, TROIS),
    ("course", {"template_action": "running"}, TROIS),
    ("action", {"action_description": "crouches down, picks a small stone up from the ground with one hand, and stands back up", "frame_count": 8}, TROIS),
    ("cueillir", {"action_description": "leans slightly forward and picks berries from a low bush in front of him with both hands, bringing them to his chest", "frame_count": 8}, TROIS),
    ("cueillir_haut", {"action_description": "reaches up high with one arm to pick a fruit from a tree branch above his head, then lowers his arm", "frame_count": 8}, TROIS),
    ("frapper", {"action_description": "raises a stone hand axe overhead with both hands and strikes it down hard in front of him, chopping", "frame_count": 8}, TROIS),
    ("boire", {"action_description": "kneels down, scoops water with cupped hands and drinks from them", "frame_count": 8}, TROIS),
    ("lancer", {"action_description": "throws a long wooden spear forward with a strong overhand throw, his hand ends empty", "frame_count": 8}, ["east"]),
    ("pecher", {"action_description": "holds a wooden fishing spear with both hands and stabs it straight down into the water in front of his feet, then pulls it back up", "frame_count": 8}, ["east"]),
    ("ramer", {"action_description": "kneels low and paddles with a long wooden paddle on one side, rhythmic paddling strokes", "frame_count": 8}, ["east"]),
]
seuls = sys.argv[1:]
res = {}
for nom, opts, dirs in ANIMS:
    if seuls and nom not in seuls:
        continue
    corps = {"character_id": PERSO, "mode": "v3", "directions": dirs, "animation_name": nom}
    corps.update(opts)
    r = pl.post("/characters/animations", corps)
    res[nom] = r
    print(nom, r.get("status"), r.get("background_job_ids"))
json.dump(res, open("/tmp/pl/anims_jobs.json", "w"))
