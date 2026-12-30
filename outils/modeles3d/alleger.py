"""Ôte des modèles les triangles qui ne changent rien à ce qu'on voit (meshoptimizer) : les points gardés le sont tels quels,
avec leur couleur, leur matière et leurs os. Peut se relancer sans rien abîmer (marque « allege » dans le fichier).
/opt/b3d/v/bin/python alleger.py erreur_mm nom…      (« habit_* » accepté)"""
import ctypes
import fnmatch
import glob
import json
import os
import struct
import sys

import meshoptimizer as mo
import numpy as np

# la bibliothèque oublie de dire les types de cette fonction
_P, _S, _F, _U = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_float, ctypes.c_uint
_simple = mo.simplifier.lib.meshopt_simplifyWithAttributes
_simple.argtypes, _simple.restype = [_P, _P, _S, _P, _S, _S, _P, _S, _P, _S, _P, _S, _F, _U, _P], _S

LUS = {5120: "i1", 5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NB = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def alleger(chemin, erreur):
    d = open(chemin, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    if j["asset"].get("extras", {}).get("allege") or "extensionsUsed" in j:
        return None
    base = 20 + n + 8
    vues = [d[base + v["byteOffset"]:base + v["byteOffset"] + v["byteLength"]] for v in j["bufferViews"]]

    def lire(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        t = np.dtype(LUS[a["componentType"]])
        q = NB[a["type"]]
        pas = v.get("byteStride", t.itemsize * q)
        brut = np.frombuffer(vues[a["bufferView"]], "u1")
        return brut[a.get("byteOffset", 0):][:pas * a["count"]].reshape(a["count"], pas)

    def nombres(i):
        a = j["accessors"][i]
        t = np.dtype(LUS[a["componentType"]])
        x = lire(i)[:, :t.itemsize * NB[a["type"]]].copy().view(t).astype("f4")
        return x / np.iinfo(t).max if a.get("normalized") else x
    avant = apres = 0
    for m in j["meshes"]:
        for p in m["primitives"]:
            at = p["attributes"]
            f = nombres_entiers(vues, j, p["indices"])
            pos = nombres(at["POSITION"])
            avant += len(f) // 3
            attr = [nombres(at["NORMAL"]) * 1.0]
            poids = [erreur / 1000 / .30] * 3          # un écart de lumière ou de couleur compte comme un écart de place
            for k, q in (("COLOR_0", erreur / 1000 / .08), ("TEXCOORD_0", erreur / 1000 / .1)):
                if k in at:
                    x = nombres(at[k])
                    attr.append(x)
                    poids += [q] * x.shape[1]
            attr = np.concatenate(attr, 1).astype("f4")
            sortie = np.zeros(len(f), "u4")
            fi, po, w = f.astype("u4"), np.ascontiguousarray(pos, "f4"), np.asarray(poids, "f4")
            nb = _simple(sortie.ctypes.data, fi.ctypes.data, len(fi), po.ctypes.data, len(po), 12, attr.ctypes.data, attr.shape[1] * 4,
                         w.ctypes.data, len(w), None, 0, erreur / 1000., mo.SIMPLIFY_ERROR_ABSOLUTE, None)
            f = sortie[:nb]
            if nb == 0:
                return None
            garde, f = np.unique(f, return_inverse=True)
            # l'ordre où les triangles s'en servent : plus vite dessiné, mieux compressé
            f = f.reshape(-1).astype("u4")
            premiers = np.unique(f, return_index=True)[1]
            rang = np.argsort(np.argsort(premiers))
            garde = garde[np.argsort(premiers)]
            f = rang[f]
            apres += len(f) // 3
            for i in set(at.values()):
                x = lire(i)[garde]
                vues[j["accessors"][i]["bufferView"]] = x.tobytes()
                j["accessors"][i]["count"] = len(garde)
            a = j["accessors"][p["indices"]]
            t = "<u2" if len(garde) < 65536 else "<u4"
            a["count"], a["componentType"] = len(f), 5123 if t == "<u2" else 5125
            vues[a["bufferView"]] = f.astype(t).tobytes()
    if apres > avant * .93:
        return avant, apres
    buf = bytearray()
    for v, b in zip(j["bufferViews"], vues):
        while len(buf) % 4:
            buf.append(0)
        v["byteOffset"], v["byteLength"] = len(buf), len(b)
        buf += b
    while len(buf) % 4:
        buf.append(0)
    j["buffers"][0]["byteLength"] = len(buf)
    j["asset"].setdefault("extras", {})["allege"] = erreur
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    open(chemin, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(buf)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(buf), 0x004E4942) + buf)
    return avant, apres


def nombres_entiers(vues, j, i):
    a = j["accessors"][i]
    return np.frombuffer(vues[a["bufferView"]], LUS[a["componentType"]], a["count"], a.get("byteOffset", 0)).astype("u4")


if __name__ == "__main__":
    D = "../../assets/modeles"
    tous = sorted(os.path.basename(x)[:-4] for x in glob.glob(D + "/*.glb"))
    A = B = 0
    for n in tous:
        if any(fnmatch.fnmatch(n, q) for q in sys.argv[2:]):
            r = alleger(f"{D}/{n}.glb", float(sys.argv[1]))
            if r:
                A, B = A + r[0], B + r[1]
                if len(sys.argv) < 7:
                    print(n, *r)
    print("triangles :", A, "puis", B)
