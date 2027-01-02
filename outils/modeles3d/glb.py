"""Écrit un modèle .glb : points, couleurs, lustre (UV.x), souplesse au vent (UV.y), os et animations."""
import json
import struct
import numpy as np


def quat(m):
    """Matrice 3x3 -> quaternion x, y, z, w."""
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2
        return np.array([(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4])
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = np.sqrt(max(m[i, i] - m[j, j] - m[k, k] + 1, 1e-12)) * 2
    q = np.zeros(4)
    q[i], q[j], q[k], q[3] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s, (m[k, j] - m[j, k]) / s
    return q


def ecrire(chemin, surfaces, os=None, anims=None, serre=True):
    """surfaces : {nom de matière: maillage}. os : [(nom, parent, position locale)]. anims : {nom: (temps, {os: rotations
    (t,4)}, {os: positions (t,3)}[, {os: tailles (t,3)}])}."""
    buf, vues, acc = bytearray(), [], []

    def ajoute(a, comp, typ, cible=None, borne=False, norm=False, pas=None):
        while len(buf) % 4:
            buf.append(0)
        v = {"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes}
        if cible:
            v["target"] = cible
        if pas:
            v["byteStride"] = pas
        vues.append(v)
        buf.extend(a.tobytes())
        x = {"bufferView": len(vues) - 1, "componentType": comp, "count": len(a), "type": typ}
        if norm:
            x["normalized"] = True
        if borne:
            x["min"], x["max"] = np.atleast_1d(a.min(axis=0)).tolist(), np.atleast_1d(a.max(axis=0)).tolist()
        acc.append(x)
        return len(acc) - 1

    prims, mats = [], []
    for nom, m in surfaces.items():
        nv = len(m["v"])
        # le moteur (rendu Compatibility) défait lui-même le gamma des couleurs de points
        l = np.clip(m["c"], 0, 1)
        l = np.where(l <= .0031308, l * 12.92, 1.055 * l ** (1 / 2.4) - .055)
        col = np.concatenate([l, np.clip(m["ao"], 0, 1)[:, None]], 1)
        uv = np.stack([m["g"], m.get("s", np.zeros(nv))], 1)
        at = {"POSITION": ajoute(m["v"].astype("<f4"), 5126, "VEC3", 34962, True),
              "NORMAL": ajoute((np.c_[m["n"], np.zeros(nv)] * 127).round().astype("i1"), 5120, "VEC3", 34962, norm=True, pas=4) if serre
              else ajoute(m["n"].astype("<f4"), 5126, "VEC3", 34962),
              "COLOR_0": ajoute((col * (255 if serre else 65535)).round().astype("u1" if serre else "<u2"), 5121 if serre else 5123, "VEC4", 34962, norm=True),
              "TEXCOORD_0": ajoute((np.clip(uv, 0, 1) * 65535).round().astype("<u2"), 5123, "VEC2", 34962, norm=True) if serre
              else ajoute(uv.astype("<f4"), 5126, "VEC2", 34962)}
        if "uv2" in m:
            at["TEXCOORD_1"] = ajoute(m["uv2"].astype("<f4"), 5126, "VEC2", 34962) if m["uv2"].min() < 0 or m["uv2"].max() > 1 else ajoute((np.clip(m["uv2"], 0, 1) * 65535).round().astype("<u2"), 5123, "VEC2", 34962, norm=True)
        if os:
            at["JOINTS_0"] = ajoute(m["j"].astype("<u2"), 5123, "VEC4", 34962)
            at["WEIGHTS_0"] = ajoute(m["w"].astype("<f4"), 5126, "VEC4", 34962)
        prims.append({"attributes": at, "indices": ajoute(m["f"].astype("<u2" if nv < 65536 else "<u4").reshape(-1), 5123 if nv < 65536 else 5125, "SCALAR", 34963),
                      "material": len(mats)})
        mats.append({"name": nom, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .8}})
    g = {"asset": {"version": "2.0", "generator": "outils/modeles3d"}, "scene": 0, "materials": mats,
         "meshes": [{"name": "corps", "primitives": prims}]}
    if not os:
        g["nodes"] = [{"name": "modele", "mesh": 0}]
        g["scenes"] = [{"nodes": [0]}]
    else:
        n = len(os)
        rang = {o[0]: i for i, o in enumerate(os)}
        noeuds, monde = [], []
        for nom, par, pos in os:
            noeuds.append({"name": nom, "translation": [float(x) for x in pos], "children": []})
            monde.append(np.asarray(pos, float) + (monde[rang[par]] if par else 0))
            if par:
                noeuds[rang[par]]["children"].append(rang[nom])
        for x in noeuds:
            if not x["children"]:
                del x["children"]
        ibm = np.tile(np.eye(4), (n, 1, 1))
        for i in range(n):
            ibm[i][3, :3] = -monde[i]
        g["skins"] = [{"joints": list(range(n)), "inverseBindMatrices": ajoute(ibm.astype("<f4").reshape(n, 16), 5126, "MAT4")}]
        noeuds.append({"name": "modele", "mesh": 0, "skin": 0})
        g["nodes"] = noeuds
        g["scenes"] = [{"nodes": [rang[o[0]] for o in os if not o[1]] + [n]}]
        if anims:
            g["animations"] = []
            for nom, (t, rots, poss, *tailles) in anims.items():
                ta = ajoute(np.asarray(t, "<f4"), 5126, "SCALAR", None, True)
                ch, sm = [], []
                for d, chemin_, typ in ((rots, "rotation", "VEC4"), (poss, "translation", "VEC3"), (tailles[0] if tailles else {}, "scale", "VEC3")):
                    for o, a in d.items():
                        sm.append({"input": ta, "output": ajoute(np.asarray(a).astype("<f4"), 5126, typ), "interpolation": "LINEAR"})
                        ch.append({"sampler": len(sm) - 1, "target": {"node": rang[o], "path": chemin_}})
                g["animations"].append({"name": nom, "channels": ch, "samplers": sm})
    g["bufferViews"], g["accessors"], g["buffers"] = vues, acc, [{"byteLength": len(buf)}]
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    buf += b"\0" * (-len(buf) % 4)
    with open(chemin, "wb") as s:
        s.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(buf)))
        s.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        s.write(struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))


def reanimer(chemin, anims):
    """Remplace les gestes d'un modèle déjà écrit, sans toucher à son corps."""
    d = open(chemin, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    g, bin_ = json.loads(d[20:20 + n]), d[28 + n:]
    sert = {a for m in g["meshes"] for p in m["primitives"] for a in [*p["attributes"].values(), p["indices"]]} | {s["inverseBindMatrices"] for s in g["skins"]}
    buf, vues, acc, neuf = bytearray(), [], [], {}

    def range_(octets, acces, **vue):
        while len(buf) % 4:
            buf.append(0)
        vues.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(octets), **vue})
        buf.extend(octets)
        acc.append(dict(acces, bufferView=len(vues) - 1))
        return len(acc) - 1

    for a in sorted(sert):
        v = g["bufferViews"][g["accessors"][a]["bufferView"]]
        o = v.get("byteOffset", 0)
        neuf[a] = range_(bin_[o:o + v["byteLength"]], g["accessors"][a], **{k: v[k] for k in ("target", "byteStride") if k in v})
    for m in g["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: neuf[a] for k, a in p["attributes"].items()}
            p["indices"] = neuf[p["indices"]]
    for s in g["skins"]:
        s["inverseBindMatrices"] = neuf[s["inverseBindMatrices"]]
    rang = {x.get("name"): i for i, x in enumerate(g["nodes"])}
    g["animations"] = []
    f = lambda a, typ, **k: range_(np.asarray(a).astype("<f4").tobytes(), {"componentType": 5126, "count": len(a), "type": typ, **k})
    for nom, (t, *pistes) in anims.items():
        ta, ch, sm = f(t, "SCALAR", min=[float(np.min(t))], max=[float(np.max(t))]), [], []
        for d_, chemin_, typ in zip(pistes, ("rotation", "translation", "scale"), ("VEC4", "VEC3", "VEC3")):
            for o, a in d_.items():
                sm.append({"input": ta, "output": f(a, typ), "interpolation": "LINEAR"})
                ch.append({"sampler": len(sm) - 1, "target": {"node": rang[o], "path": chemin_}})
        g["animations"].append({"name": nom, "channels": ch, "samplers": sm})
    buf += b"\0" * (-len(buf) % 4)
    g["bufferViews"], g["accessors"], g["buffers"] = vues, acc, [{"byteLength": len(buf)}]
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(chemin, "wb") as s:
        s.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(buf)))
        s.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        s.write(struct.pack("<II", len(buf), 0x004E4942) + bytes(buf))
