"""Lots d'objets « pro » PixelLab génériques (lot 5 et suivants) : un fichier de commande décrit des
objets du jeu à redessiner, chacun en plusieurs variantes, regroupés par taille de lot ; le script
demande les lots, récupère les images et les intègre (feuille + « variantes » de l'objet dans data/).

Commande (dictionnaire Python dans commandes/<nom>.py) :
  STYLE = "…"                        # style commun à tous les objets du lot
  OBJETS = {objet_id: {"taille": 32|40|84|128…, "texte": "…", "n": 3,
                       "dossier": "sprites/…",       # où écrire les PNG (sous assets/)
                       "canevas": None | [l, h],      # garder la taille d'image d'origine (pied calé en bas)
                       }}
Usage : python3 lots_pro.py <nom> demander | recuperer | integrer
"""
import glob, importlib, io, json, os, sys, time, zipfile
from PIL import Image
import pl
import palette_pl as pp

PLAFOND = {42: 64, 85: 16, 170: 4}   # candidats par lot selon la taille


def _par_lot(taille):
    for t, n in sorted(PLAFOND.items()):
        if taille <= t:
            return n
    return 1


def _cmd(nom):
    sys.path.insert(0, os.path.join(pl.ICI, "commandes"))
    return importlib.import_module(nom)


def _chemins(nom):
    return os.path.join(pl.ICI, "bruts", nom + ".json"), os.path.join(pl.ICI, "bruts", nom)


def _lots(c):
    """[(taille, [(clé, texte)])] : clé = objet#k, découpés au plafond de candidats."""
    par_taille = {}
    for oid, o in c.OBJETS.items():
        textes = o.get("textes") or [o["texte"]] * o.get("n", 1)
        for k, t in enumerate(textes):
            # chaque variante a sa propre description (formes différentes : jamais deux tas pareils)
            par_taille.setdefault(o["taille"], []).append(("%s#%d" % (oid, k + 1), t))
    lots = []
    for t, items in sorted(par_taille.items()):
        n = _par_lot(t)
        lots += [(t, items[i:i + n]) for i in range(0, len(items), n)]
    return lots


def demander(nom):
    c = _cmd(nom)
    suivi, _ = _chemins(nom)
    s = json.load(open(suivi)) if os.path.exists(suivi) else {"lots": []}
    for n, (t, items) in enumerate(_lots(c)):
        if n < len(s["lots"]):
            continue
        corps = {"description": c.STYLE, "size": t, "view": getattr(c, "VUE", "top-down")}
        if len(items) > 1 or _par_lot(t) > 1:
            corps["item_descriptions"] = [d for _, d in items]
        r = pl.post("/create-1-direction-object", corps)
        s["lots"].append({"taille": t, "cles": [k for k, _ in items], "objet": r["object_id"]})
        json.dump(s, open(suivi, "w"), indent=1)
        print(nom, n, t, len(items), r.get("status"), flush=True)
    print("solde", pl.solde())


def recuperer(nom):
    suivi, dossier = _chemins(nom)
    s = json.load(open(suivi))
    os.makedirs(dossier, exist_ok=True)
    while any(not l.get("fini") for l in s["lots"]):
        for l in s["lots"]:
            if l.get("fini"):
                continue
            o = pl.get(f"/objects/{l['objet']}")
            if o["status"] == "review":
                l["crees"] = pl.post(f"/objects/{l['objet']}/select-frames",
                                     {"indices": list(range(len(o.get("frame_urls") or [])))})["created_object_ids"]
            elif o["status"] == "completed":
                l["crees"] = [l["objet"]]
            elif o["status"] in ("failed", "error"):
                print("ÉCHEC", l["cles"][0], o.get("status"), flush=True)
                l["fini"] = True
                continue
            else:
                continue
            for c, oid in zip(l["cles"], l["crees"]):
                z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{oid}/zip", brut=True)))
                open(os.path.join(dossier, c.replace("#", "_") + ".png"), "wb").write(
                    z.read([f for f in z.namelist() if f.endswith(".png")][0]))
            l["fini"] = True
            json.dump(s, open(suivi, "w"), indent=1)
            print("lot ok", nom, l["cles"][0], flush=True)
        time.sleep(15)


def _objets_data():
    """{id: (fichier, données, objet)} pour tous les objets de data/objets."""
    out = {}
    for f in sorted(glob.glob(os.path.join(pp.RACINE, "data", "objets", "*.json"))):
        d = json.load(open(f))
        for o in d.get("objets", []):
            out[o["id"]] = (f, d, o)
    return out


def recadrer(im, canevas=None):
    """Image PixelLab -> couleurs permises, rognée ; posée sur un canevas aux côtés multiples de 4
    (ou de la taille donnée), centrée, pied en bas (2 px de marge)."""
    im = pp.quantifier(im)
    im = im.crop(im.getbbox())
    if canevas:
        w, h = canevas
    else:
        w, h = -(-im.width // 4) * 4, -(-(im.height + 2) // 4) * 4
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c.alpha_composite(im, ((w - im.width) // 2, h - 2 - im.height) if im.height + 2 <= h else ((w - im.width) // 2, h - im.height))
    return c


def integrer(nom):
    c = _cmd(nom)
    _, dossier = _chemins(nom)
    objets = _objets_data()
    touches, faits = set(), []
    for oid, spec in c.OBJETS.items():
        bruts = sorted(glob.glob(os.path.join(dossier, oid + "_*.png")))
        if spec.get("manuel"):
            continue                      # feuille à plusieurs lignes ou animée : faite par apres()
        if not bruts or oid not in objets:
            print(oid, "rien à intégrer" if bruts else "pas d'image", flush=True)
            continue
        f, d, o = objets[oid]
        ims = [pp.quantifier(Image.open(b)) for b in bruts]
        ims = [i.crop(i.getbbox()) for i in ims if i.getbbox()]
        if spec.get("canevas"):
            w, h = spec["canevas"]
        else:
            w = -(-max(i.width for i in ims) // 4) * 4
            h = -(-(max(i.height for i in ims) + 2) // 4) * 4
        chemins = []
        for k, im in enumerate(ims):
            cv = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            cv.alpha_composite(im, ((w - im.width) // 2, max(0, h - 2 - im.height)))
            chemin = "%s/%s_pl_%d.png" % (spec.get("dossier", "sprites/pl"), oid, k + 1)
            os.makedirs(os.path.dirname(os.path.join(pp.RACINE, "assets", chemin)), exist_ok=True)
            cv.save(os.path.join(pp.RACINE, "assets", chemin))
            chemins.append(chemin)
        faits += chemins
        sp = o.setdefault("sprite", {})
        sp["feuille"] = chemins[0]
        if len(chemins) > 1:
            sp["variantes"] = chemins
        else:
            sp.pop("variantes", None)
        sp["cadre"] = [w // 2, h // 2]
        nom_anim = next(iter(sp.get("animations", {"statique": 0})))
        sp["animations"] = {nom_anim: {"ligne": 0, "frames": 1, "fps": 1}}
        touches.add(f)
        print(oid, len(chemins), (w, h), flush=True)
    for f in touches:
        d = next(v[1] for v in objets.values() if v[0] == f)
        with open(f, "w") as h:
            h.write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    pp.declarer(faits)
    if hasattr(c, "apres"):
        c.apres()
    print(len(faits), "images")


if __name__ == "__main__":
    {"demander": demander, "recuperer": recuperer, "integrer": integrer}[sys.argv[2]](sys.argv[1])
