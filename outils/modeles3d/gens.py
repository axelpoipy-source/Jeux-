"""Écrit les gens (homme, femme) avec leurs gestes. python gens.py dossier [homme|femme] ; le corps est gardé en cache :
changer un geste ne refait pas le modèle."""
import json
import os
import pickle
import sys
import numpy as np
from multiprocessing import Pool
from humain import HOMME, FEMME, construire, MAIN_D, MAIN_L, PRISE
from glb import ecrire
from gestes import allures, tous

QUI = {"homme": HOMME, "femme": FEMME, "enfant": dict(FEMME, poil="4a2c1b", poil2="7d5030", muscle=.7, plat=1)}
PETIT, TETE = .66, 1.30                       # un enfant de six ans : plus petit, la tête plus grosse


def rapetisse(ms, os_, a):
    """Le même corps à la taille d'un enfant : tout rapetisse, la tête moins que le reste."""
    noms = [o[0] for o in os_]
    monde = {}
    for n, par, p in os_:
        monde[n] = np.asarray(p, float) + (monde[par] if par else 0)
    t = noms.index("tete")
    ms = {n: dict(m, v=(m["v"] + (m["v"] - monde["tete"]) * (TETE - 1) * ((m["j"] == t) * m["w"]).sum(1)[:, None]) * PETIT) for n, m in ms.items()}
    os_ = [(n, par, np.asarray(p, float) * PETIT) for n, par, p in os_]
    a = {n: (x[0], x[1], {o: q * PETIT for o, q in x[2].items()}) for n, x in a.items()}
    for n in ("chaise", "table"):             # le siège, lui, garde sa hauteur : l'enfant y monte, les pieds ballants
        a[n][2]["bassin"] = a[n][2]["bassin"] + np.array([0, .485 * (1 - PETIT), 0])
    return ms, os_, a


def un(a):
    n, d = a
    c, src = f"/tmp/corps_{n}.pkl", os.path.join(os.path.dirname(os.path.abspath(__file__)), "humain.py")
    if not os.path.exists(c) or os.path.getmtime(c) < os.path.getmtime(src):
        pickle.dump(construire(QUI[n]), open(c, "wb"))
    m, os_ = pickle.load(open(c, "rb"))
    a = tous()
    if n == "enfant":
        m, os_, a = rapetisse(m, os_, a)
    ecrire(f"{d}/{n}.glb", m, os_, a)
    return n, {k: len(x["f"]) for k, x in m.items()}


if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(QUI)
    os.makedirs(d, exist_ok=True)
    with Pool(3) as p:
        for r in p.imap_unordered(un, [(n, d) for n in noms]):
            print(*r, flush=True)
    # le jeu lit la longueur des pas à chaque vitesse, pour que les pieds ne glissent jamais
    f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/vue3d_allures.json")
    a = json.load(open(f))
    for n in noms:
        a[n] = allures()
        if n == "enfant":                     # petites jambes, petits pas plus vifs
            a[n]["foulees"] = [round(x * PETIT, 3) for x in a[n]["foulees"]]
            a[n]["vitesses"] = [round(x * PETIT ** .5, 3) for x in a[n]["vitesses"]]
    a["prises"] = {"mains": {"arc": "g", "panier": "g"}}                          # où et comment chaque main tient un outil (dans l'os de la main) : ses axes, sa place
    for c, s in (("g", 1), ("d", -1)):
        y, z = MAIN_L * (s, 1, 1), MAIN_D * (s, 1, 1)
        x = np.cross(y, z) / np.linalg.norm(np.cross(y, z))
        z = np.cross(x, y)
        k = np.cross(MAIN_D * (s, 1, 1), (-.76 * s, -.65, 0))
        a["prises"]["poing_" + c] = [round(float(q), 4) for q in k / np.linalg.norm(k)]
        a["prises"][c] = [round(float(k), 4) for k in (*x, *y, *z, *(PRISE * (s, 1, 1)))]
    open(f, "w").write(json.dumps(a, ensure_ascii=False, indent=1) + "\n")
