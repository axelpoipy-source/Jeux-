"""Écrit les gens (homme, femme) avec leurs gestes. python gens.py dossier [homme|femme] ; le corps est gardé en cache :
changer un geste ne refait pas le modèle."""
import json
import os
import pickle
import sys
from multiprocessing import Pool
from humain import HOMME, FEMME, construire
from glb import ecrire
from gestes import allures, tous

QUI = {"homme": HOMME, "femme": FEMME}


def un(a):
    n, d = a
    c, src = f"/tmp/corps_{n}.pkl", os.path.join(os.path.dirname(os.path.abspath(__file__)), "humain.py")
    if not os.path.exists(c) or os.path.getmtime(c) < os.path.getmtime(src):
        pickle.dump(construire(QUI[n]), open(c, "wb"))
    m, os_ = pickle.load(open(c, "rb"))
    ecrire(f"{d}/{n}.glb", {"argile": m}, os_, tous())
    return n, len(m["f"])


if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(QUI)
    os.makedirs(d, exist_ok=True)
    with Pool(2) as p:
        for r in p.imap_unordered(un, [(n, d) for n in noms]):
            print(*r, flush=True)
    # le jeu lit la longueur des pas à chaque vitesse, pour que les pieds ne glissent jamais
    f = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/vue3d_allures.json")
    a = json.load(open(f))
    for n in noms:
        a[n] = allures()
    open(f, "w").write(json.dumps(a, ensure_ascii=False, indent=1) + "\n")
