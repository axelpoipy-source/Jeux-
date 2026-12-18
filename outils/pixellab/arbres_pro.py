"""Arbres de la bibliothèque redessinés par PixelLab en objets « pro » (POST /v2/create-1-direction-object,
10 générations l'arbre à 256 px : nettement plus détaillé que /map-objects, essai du 18/12 dans
docs/pixellab.md). Une demande par arbre (espèce + variante d'aspect), toutes envoyées puis attendues.
Usage : python3 arbres_pro.py demander [ids…] | recuperer
Bruts : bruts/arbres_pro/<id>.png ; intégration : arbres_pixellab.py.
"""
import io, json, os, sys, time, zipfile
import pl
from arbres_demandes import ESPECES, RACINE

STYLE = ("prehistoric wild nature, seen from a low 3/4 top-down angle like a top-down survival game, "
         "highly detailed pixel art, natural muted colors, detailed bark and foliage, "
         "no ground, no grass, no shadow, transparent background, no orange")
ASPECTS = ["", "old and large, with a broken dead branch", "young and slimmer, lighter foliage",
           "leaning slightly, asymmetric crown", "bushier and denser"]
JOBS = os.path.join(pl.ICI, "bruts", "arbres_pro.json")


def arbres():
    d = json.load(open(os.path.join(RACINE, "data", "objets", "bibliotheque.json")))
    return [x for x in d["objets"] if x.get("categorie") == "arbre" and x.get("espece") in ESPECES]


def taille(o):
    w, h = o["sprite"]["cadre"]
    return max(64, min(256, 2 * max(w, h)))


def demander(ids=None):
    jobs = json.load(open(JOBS)) if os.path.exists(JOBS) else {}
    avant = pl.solde()
    for o in arbres():
        if (ids and o["id"] not in ids) or o["id"] in jobs:
            continue
        v = int(o["id"].rsplit("_", 1)[1]) - 1
        texte = ESPECES[o["espece"]] + (", " + ASPECTS[v % len(ASPECTS)] if ASPECTS[v % len(ASPECTS)] else "") + ", " + STYLE
        r = pl.post("/create-1-direction-object", {"description": texte, "size": taille(o), "view": "top-down"})
        jobs[o["id"]] = {"objet": r["object_id"], "texte": texte, "taille": taille(o)}
        json.dump(jobs, open(JOBS, "w"), indent=1, ensure_ascii=False)
        print(o["id"], r.get("status"), flush=True)
    print("solde", avant, "->", pl.solde())


def recuperer():
    jobs = json.load(open(JOBS))
    dossier = os.path.join(pl.ICI, "bruts", "arbres_pro")
    os.makedirs(dossier, exist_ok=True)
    reste = [i for i in jobs if not os.path.exists(os.path.join(dossier, i + ".png"))]
    while reste:
        for i in list(reste):
            oid = jobs[i]["objet"]
            o = pl.get(f"/objects/{oid}")
            if o["status"] == "review":     # plusieurs candidats (petite taille) : on les garde tous
                r = pl.post(f"/objects/{oid}/select-frames", {"indices": list(range(len(o.get("frame_urls") or [0])))})
                jobs[i]["candidats"] = r["created_object_ids"]
                oid = r["created_object_ids"][0]
                json.dump(jobs, open(JOBS, "w"), indent=1, ensure_ascii=False)
            elif o["status"] in ("failed", "error"):
                print(i, "ÉCHEC", flush=True)
                reste.remove(i)
                continue
            elif o["status"] != "completed":
                continue
            for n, c in enumerate(jobs[i].get("candidats", [oid])):
                z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{c}/zip", brut=True)))
                png = [f for f in z.namelist() if f.endswith(".png")][0]
                open(os.path.join(dossier, i + ("" if n == 0 else "_c%d" % n) + ".png"), "wb").write(z.read(png))
            reste.remove(i)
            print(i, "ok", flush=True)
        if reste:
            time.sleep(15)


if __name__ == "__main__":
    if sys.argv[1] == "demander":
        demander(sys.argv[2:] or None)
    else:
        recuperer()
