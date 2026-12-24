#!/usr/bin/env python3
"""Sons de la crue, des seaux et des combats : télécharge les choix de plan_dangers.json (aperçu HQ de Freesound,
licence CC0 vérifiée sur la page de chacun), en tire les extraits adoucis et les range dans un dossier de travail.
Rien n'entre dans le jeu tant qu'Axel n'a pas choisi : « integrer » ne copie que ses choix.
Usage : python3 outils/sons_cc0/dangers.py preparer <travail>
        python3 outils/sons_cc0/dangers.py integrer <travail> <choix.json>   (choix.json : {"cor": 0, "metal": -1, …})"""
import html, json, os, re, shutil, subprocess, sys, time, urllib.parse
from concurrent.futures import ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from traiter import boucle, coups, ecrire, fondus, lire, niveau, passe_bas, passe_haut, rogner, SR

TOUT = json.load(open(os.path.join(ICI, "plan_dangers.json")))
PLAN, JEU = TOUT["sons"], TOUT["jeu"]
RACINE = os.path.join(ICI, "..", "..")
AUDIO = os.path.join(RACINE, "assets", "audio", "dangers")
SONS = os.path.join(RACINE, "data", "sons.json")


def curl(*a):
    return subprocess.run(["curl", "-sL", "-m", "120", "-A", "Mozilla/5.0", *a], capture_output=True).stdout


def fiche(ident, pool):
    """Page, auteur et licence d'un enregistrement ; refuse tout ce qui n'est pas CC0."""
    f = os.path.join(pool, f"{ident}.json")
    if os.path.exists(f):
        return json.load(open(f))
    for _ in range(5):
        h = curl(f"https://freesound.org/s/{ident}/").decode("utf8", "replace")
        m = re.search(r'data-mp3="([^"]+)"', h)
        if m:
            break
        time.sleep(2)
    else:
        raise SystemExit(f"{ident} : page illisible")
    if "creativecommons.org/publicdomain/zero" not in h:
        raise SystemExit(f"{ident} : pas en CC0")
    x = {"id": ident, "titre": html.unescape(re.search(r'data-title="([^"]*)"', h).group(1)),
         "auteur": urllib.parse.unquote(re.search(rf"/people/([^/\"]+)/sounds/{ident}/", h).group(1)),
         "page": f"https://freesound.org/s/{ident}/", "mp3": m.group(1).replace("-lq.mp3", "-hq.mp3")}
    open(os.path.join(pool, f"{ident}.mp3"), "wb").write(curl(x["mp3"]))
    json.dump(x, open(f, "w"), ensure_ascii=False)
    return x


def extraits(s, ident, debut, duree, pool):
    x = passe_haut(lire(os.path.join(pool, f"{ident}.mp3"), debut, duree), s.get("haut", 45))
    x = passe_bas(x, s.get("bas", 9000))
    if s["genre"] == "boucle":
        return [niveau(boucle(x, 24.0, min(2.0, len(x) / SR / 5)), s["db"], 0.6)]
    if s["genre"] == "coup":
        res = []
        avant = s.get("avant", 0.04)
        for m in coups(x, s["longueur"] + avant, s.get("ecart", 0.3), 3, avant):
            res.append(niveau(fondus(m, min(0.006, avant), min(0.12, len(m) / SR / 3)), s["db"], 0.55))
        return res
    x = rogner(x)
    a, b = s.get("fondus", [0.02, 0.4])
    n = len(x) / SR
    return [niveau(fondus(x, min(a, n / 4), min(b, n / 2)), s["db"], 0.6)]


def preparer(travail):
    pool, sortie = os.path.join(travail, "pool"), os.path.join(travail, "sortie")
    os.makedirs(pool, exist_ok=True)
    os.makedirs(sortie, exist_ok=True)
    ids = sorted({c[0] for s in PLAN.values() for c in s["choix"]})
    with ThreadPoolExecutor(4) as e:
        fiches = dict(zip(ids, e.map(lambda i: fiche(i, pool), ids)))
    index = {}
    for slot, s in PLAN.items():
        index[slot] = []
        for ident, debut, duree in s["choix"]:
            noms = []
            for k, x in enumerate(extraits(s, ident, debut, duree, pool)):
                ogg = s["genre"] == "boucle" or len(x) > 4 * SR
                noms.append(f"{slot}__{ident}_{k + 1}" + (".ogg" if ogg else ".wav"))
                ecrire(os.path.join(sortie, noms[-1]), x, ogg)
            index[slot].append({**fiches[ident], "fichiers": noms})
    json.dump(index, open(os.path.join(travail, "index.json"), "w"), ensure_ascii=False, indent=1)
    print(len(index), "sons,", sum(len(v) for v in index.values()), "choix")


def integrer(travail, choix):
    """Copie les sons gardés et les branche dans data/sons.json ; un son refusé n'y laisse aucune trace."""
    index = json.load(open(os.path.join(travail, "index.json")))
    choix = json.load(open(choix))
    d = json.load(open(SONS))
    os.makedirs(AUDIO, exist_ok=True)
    gardes = {}
    for slot, i in choix.items():
        if i < 0:
            continue
        c = index[slot][i]
        gardes[slot] = []
        for k, f in enumerate(c["fichiers"]):
            nom = slot + (f"_{k + 1}" if len(c["fichiers"]) > 1 else "") + os.path.splitext(f)[1]
            shutil.copyfile(os.path.join(travail, "sortie", f), os.path.join(AUDIO, nom))
            gardes[slot].append("dangers/" + nom)
        print(f"| dangers/{slot} | {c['titre']} | {c['auteur']} | {c['page']} |")      # lignes de SOURCES.md
    for slot, fichiers in gardes.items():
        if PLAN[slot]["genre"] != "boucle":
            s = {"fichiers": fichiers, "volume_db": JEU["volumes"][slot], "hauteur": [0.93, 1.07], "bus": "Bruits"}
            if slot in JEU["portees"]:
                s["portee_px"] = JEU["portees"][slot]
            d["sons"][slot] = s
    garder = lambda ids: [i for i in ids if i in d["sons"]]
    d["moments"] = {}
    for m, x in JEU["moments"].items():
        x = {**x, "sons": garder(x["sons"])}
        if "par_outil" in x:
            x["par_outil"] = {o: garder(ids) for o, ids in x["par_outil"].items() if garder(ids)}
        if x["sons"] or x.get("par_outil"):
            d["moments"][m] = x
    d["ambiances"] = [a for a in d["ambiances"] if a["id"] not in choix]      # les sons d'un autre tour restent
    d["ambiances"] += [{**a, "fichier": gardes[a["id"]][0]} for a in JEU["ambiances"] if a["id"] in gardes]
    for a in d["ambiances"]:
        if a["id"] == "pluie" and "pluie_forte" in gardes:
            a["sauf_meteo"] = ["orage"]          # l'averse d'orage a son propre son
    for son, g in JEU["gestes"].items():
        for anim in g["animations"]:
            if son in gardes:
                d["gestes"][anim]["par_outil"] = {g["outil"]: son}
    with open(SONS, "w") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    {"preparer": preparer, "integrer": integrer}[sys.argv[1]](*sys.argv[2:])
