#!/usr/bin/env python3
"""Sons du monde qui manquaient (demande d'Axel du 26/12) : métiers, bêtes, cité, navires, grottes, champs.
Prend les enregistrements de plan_monde.json (Freesound, licence CC0 vérifiée sur chaque page), les adoucit, puis les
branche dans data/sons.json. Un son n'entre dans le jeu que si les DEUX avis de plan_monde.json (« avis ») le disent
naturel et réaliste (règle d'Axel : « deux agents qui soient d'accord à chaque fois »).
Usage : python3 outils/sons_cc0/monde.py preparer <travail>    (fiches, extraits, index.json)
        python3 outils/sons_cc0/monde.py integrer <travail>    (copie les sons acceptés, data/sons.json, SOURCES.md)"""
import json, os, shutil, sys
import numpy as np
from scipy.signal import butter, sosfiltfilt
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from dangers import RACINE, SONS, fiche
from traiter import SR, boucle, ecrire, fondus, lire, passe_bas, passe_haut, rms_db

PLAN = os.path.join(ICI, "plan_monde.json")
AUDIO = os.path.join(RACINE, "assets", "audio", "monde")
SOURCES = os.path.join(RACINE, "assets", "audio", "SOURCES.md")
DEBUT, FIN = 0.012, 0.18                # rien ne claque ni ne se coupe net : montée et descente les plus courtes (s)


def adoucir_cretes(x, ecart_db=14.0):
    """Une crête isolée (cri, choc) ne dépasse pas le niveau moyen des moments forts de plus de ecart_db."""
    n = int(0.02 * SR)
    k = len(x) // n
    fort = np.sqrt(np.mean(np.sort(np.mean(x[:k * n].reshape(k, n) ** 2, axis=1))[-max(1, k // 3):]))
    seuil = max(1e-6, fort * 10 ** (ecart_db / 20))
    return np.tanh(x / seuil) * seuil


def sans_raie(x, raie):
    """Coupe une bande étroite, [fréquence, largeur] en hertz."""
    f, large = raie
    return sosfiltfilt(butter(2, [f - large / 2, f + large / 2], "bandstop", fs=SR, output="sos"), x)


def extrait(s, prise, pool):
    ident, debut, duree = prise
    x = lire(os.path.join(pool, f"{ident}.mp3"), debut, duree)
    x = passe_bas(passe_haut(x, s.get("haut", 90)), s.get("bas", 8000))
    if s["genre"] == "boucle":
        for raie in s.get("raies", []):         # un sifflement tenu qui ressortirait au téléphone
            x = sans_raie(x, raie)
        # une machine qui bat : « croise » et « marge » laissent la boucle durer un nombre entier de coups
        x = boucle(x, s.get("duree", 24.0), s.get("croise", min(2.5, len(x) / SR / 4)), s.get("marge", 1.0))
    else:
        a, b = s.get("fondus", [0.03, 0.4])
        x = fondus(x, max(DEBUT, a), min(max(FIN, b), len(x) / SR / 2))
    x = adoucir_cretes(x, s.get("cretes_db", 14.0))
    x = x * 10 ** ((s["db"] - rms_db(x)) / 20)
    m = np.max(np.abs(x))
    return x * min(1.0, 0.6 / m)


def preparer(travail):
    plan = json.load(open(PLAN))["sons"]
    pool, sortie = os.path.join(travail, "pool"), os.path.join(travail, "sortie")
    os.makedirs(pool, exist_ok=True)
    os.makedirs(sortie, exist_ok=True)
    index = {}
    for id_, s in plan.items():
        index[id_] = []
        for k, prise in enumerate(s["prises"]):
            f = fiche(prise[0], pool)
            ogg = s["genre"] == "boucle" or prise[2] > 3
            nom = id_ + (f"_{k + 1}" if len(s["prises"]) > 1 else "") + (".ogg" if ogg else ".wav")
            ecrire(os.path.join(sortie, nom), extrait(s, prise, pool), ogg)
            index[id_].append({"fichier": nom, **{c: f[c] for c in ("id", "titre", "auteur", "page")}})
    json.dump(index, open(os.path.join(travail, "index.json"), "w"), ensure_ascii=False, indent=1)
    print(len(index), "sons,", sum(len(v) for v in index.values()), "fichiers")


def accepte(s):
    avis = s.get("avis", [])
    return len(avis) == 2 and all(a["accord"] for a in avis)


def integrer(travail):
    """Copie et branche les sons acceptés par les deux avis ; les autres ne laissent aucune trace."""
    tout = json.load(open(PLAN))
    index = json.load(open(os.path.join(travail, "index.json")))
    plan, jeu = tout["sons"], tout["jeu"]
    d = json.load(open(SONS))
    os.makedirs(AUDIO, exist_ok=True)
    lignes, gardes = [], {}
    for id_, s in plan.items():
        if not accepte(s):
            continue
        gardes[id_] = []
        for x in index[id_]:
            shutil.copyfile(os.path.join(travail, "sortie", x["fichier"]), os.path.join(AUDIO, x["fichier"]))
            gardes[id_].append("monde/" + x["fichier"])
        vus = {x["id"]: x for x in index[id_]}
        lignes += [f"| monde/{id_} | {x['titre'].replace('|', '/')} | {x['auteur']} | {x['page']} |" for x in vus.values()]
        if s["genre"] != "boucle":
            d["sons"][id_] = {"fichiers": gardes[id_], "volume_db": s["volume_db"], "hauteur": s.get("hauteur", [0.95, 1.05]), "bus": "Bruits"}
            if "portee_px" in s:
                d["sons"][id_]["portee_px"] = s["portee_px"]
    garder = lambda ids: [i for i in ids if i in d["sons"]]
    for m, x in jeu["moments"].items():
        x = {**x, "sons": garder(x["sons"])}
        if "par_outil" in x:
            x["par_outil"] = {o: garder(ids) for o, ids in x["par_outil"].items() if garder(ids)}
        d["moments"].pop(m, None)
        if x["sons"] or x.get("par_outil"):
            d["moments"][m] = x
    noms = {a["id"] for a in jeu["ambiances"]}
    d["ambiances"] = [a for a in d["ambiances"] if a["id"] not in noms]
    d["ambiances"] += [{"id": a["id"], "fichier": gardes[a["id"]][0], **a} for a in jeu["ambiances"] if a["id"] in gardes]
    d["gestes_sur"] = {k: g for k, g in jeu["gestes_sur"].items() if g["son"] in d["sons"]}
    for e, v in jeu["evenements"].items():
        d["evenements"].pop(e, None)
        if v["moment"] in d["moments"]:
            d["evenements"][e] = v
    for e, son in jeu["especes"].items():
        d["cris"]["especes"].pop(e, None)
        if son in d["sons"]:
            d["cris"]["especes"][e] = son
    d["cris"]["scenes"] = [r for r in jeu["scenes"] if r["son"] in d["sons"]]
    with open(SONS, "w") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write("\n")
    texte = open(SOURCES).read().split("\n")
    texte = [l for l in texte if not l.startswith("| monde/")]
    i = max(k for k, l in enumerate(texte) if l.startswith("| dangers/")) + 1
    open(SOURCES, "w").write("\n".join(texte[:i] + lignes + texte[i:]))
    print(len(gardes), "sons dans le jeu ; laissés de côté :", ", ".join(i for i in plan if i not in gardes) or "aucun")


if __name__ == "__main__":
    {"preparer": preparer, "integrer": integrer}[sys.argv[1]](*sys.argv[2:])
