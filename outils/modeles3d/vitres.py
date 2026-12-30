"""Chaque vitre a son propre tirage : sa fenêtre s'allume ou reste noire tout entière (bati.gdshader).
Range ce tirage dans la fraction de la matière (UV.y). À relancer après tout nouveau bâtiment.
python3 vitres.py          (tous les modèles, sans danger s'il est relancé)"""
import glob
import json
import struct

import numpy as np

VITRES = (10, 18)


def tirer(chemin):
    d = bytearray(open(chemin, "rb").read())
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    base = 20 + n + 8
    lus = {5120: "i1", 5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
    nb = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def lire(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        return np.frombuffer(d, lus[a["componentType"]], a["count"] * nb[a["type"]], base + v["byteOffset"]).reshape(a["count"], -1)
    fait = 0
    for m in j["meshes"]:
        for p in m["primitives"]:
            if j["materials"][p["material"]]["name"] != "bati" or "JOINTS_0" in p["attributes"]:
                continue
            uv = lire(p["attributes"]["TEXCOORD_0"])
            if uv.dtype != np.dtype("<u2"):
                continue
            s = uv[:, 1] / 65535 * 64
            v = np.isin(s.astype(int), VITRES)
            if not v.any():
                continue
            f = lire(p["indices"]).reshape(-1, 3).astype(int)
            f = f[v[f[:, 0]]]
            pos = lire(p["attributes"]["POSITION"])
            # les points d'une même vitre se tiennent
            pere = np.arange(len(uv))
            for _ in range(64):
                bas = pere[f].min(1)
                avant = pere.copy()
                for k in range(3):
                    np.minimum.at(pere, f[:, k], bas)
                pere = pere[pere]
                if (pere == avant).all():
                    break
            neuf = uv[:, 1].copy()
            for c in np.unique(pere[v]):
                qui = np.nonzero(v & (pere == c))[0]
                o = np.round(pos[qui].mean(0), 2)
                t = np.sin(o @ np.array([127.1, 311.7, 74.7])) * 43758.5453
                neuf[qui] = np.round((np.floor(s[qui]) + (np.floor((t - np.floor(t)) * 40) + .5) / 40) / 64 * 65535)
                fait += 1
            a = j["accessors"][p["attributes"]["TEXCOORD_0"]]
            deb = base + j["bufferViews"][a["bufferView"]]["byteOffset"]
            tout = np.array(uv)
            tout[:, 1] = neuf
            d[deb:deb + tout.nbytes] = tout.astype("<u2").tobytes()
    if fait:
        open(chemin, "wb").write(d)
    return fait


if __name__ == "__main__":
    l = [(tirer(c), c) for c in sorted(glob.glob("../../assets/modeles/*.glb"))]
    print(sum(1 for x in l if x[0]), "modèles,", sum(x[0] for x in l), "vitres")
