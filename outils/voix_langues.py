#!/usr/bin/env python3
"""La voix du conteur dans les autres langues : découpe une prise de Bass (ElevenLabs, les 19 phrases d'affilée,
une pause entre chacune) en assets/audio/voix/<langue>/<ligne>.ogg, et écrit leurs durées dans
data/cinematique_voix.json, « langues », d'où scripts/cinematique.gd déduit tout le déroulé.

  python3 outils/voix_langues.py texte en                 le texte à dire, avec ses indications de ton
  python3 outils/voix_langues.py decouper en prise.mp3 [--whisper DOSSIER]   découpe ; Whisper relit chaque phrase

Demande ffmpeg et numpy ; la relecture, sherpa-onnx et le modèle Whisper « base ». Prises gratuites : interdites
à la vente (docs/dette.md).
"""
import argparse
import difflib
import json
import os
import re
import subprocess

import numpy as np

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DUREES = os.path.join(RACINE, "data/cinematique_voix.json")
HZ = 16000
PAS = 0.02
TONS = {"nuit": "solemn, slow, epic storyteller", "machines": "calm", "cheminees": "epic", "villes": "solemn",
        "tribu": "passionate", "ages": "solemn"}
FORCE = {"machines": -19.5, "cheminees": -15.5}      # LUFS ; les autres : -17


def lire(chemin):
    return json.load(open(os.path.join(RACINE, chemin), encoding="utf-8"))


def lignes(langue):
    table = lire("data/langues/%s.json" % langue)["textes"]
    res = []
    for l in lire("data/cinematique.json")["lignes"]:
        t = l["texte"]["homme"] if isinstance(l["texte"], dict) else l["texte"]
        res.append((l["id"], table[t]))
    return res


def texte(langue):
    return "\n".join(("" if i == 0 else "[pause] ") + ("[%s] " % TONS[n] if n in TONS else "") + t
                     for i, (n, t) in enumerate(lignes(langue)))


def poids(t):
    """Longueur dite, à peu près : un signe chinois ou japonais vaut une syllabe, soit trois lettres."""
    return sum(3.0 if ord(c) > 0x3000 else 1.0 for c in t if c.isalnum()) + 2.0 * len(re.findall(r"\.\.\.|…|[,，、]", t))


def silences(son):
    n = int(HZ * PAS)
    rms = np.sqrt(np.mean(son[: len(son) // n * n].reshape(-1, n) ** 2, axis=1) + 1e-12)
    db = 20 * np.log10(rms / np.percentile(rms, 95))
    muet = db < -34
    res, debut = [], None
    for i, m in enumerate(list(muet) + [False]):
        if m and debut is None:
            debut = i
        elif not m and debut is not None:
            if i - debut >= 9:
                res.append((debut * PAS, i * PAS))
            debut = None
    return res


def couper(son, phrases):
    """Choisit les silences qui séparent les phrases : les plus longs, là où la longueur du texte les attend."""
    trous = silences(son)
    fin = len(son) / HZ
    debut = trous.pop(0)[1] if trous and trous[0][0] < 0.05 else 0.0
    if trous and trous[-1][1] > fin - 0.05:
        fin = trous.pop()[0]
    p = [poids(t) for _, t in phrases]
    parle = fin - debut - sum(sorted((b - a for a, b in trous), reverse=True)[: len(p) - 1])
    debit = parle / sum(p)
    n, m = len(phrases), len(trous)
    cout = np.full((n, m + 1), np.inf)
    d_ou = np.zeros((n, m + 1), int)

    def ecart(k, a, b):
        return abs(np.log(max(b - a, 0.05) / (p[k] * debit))) * 2.0

    for j in range(m):
        cout[0][j] = ecart(0, debut, trous[j][0]) - (trous[j][1] - trous[j][0]) * 1.5
    for k in range(1, n):
        bouts = [m] if k == n - 1 else range(k, m)
        for j in bouts:
            f = fin if j == m else trous[j][0]
            for i in range(k - 1, min(j, m)):
                c = cout[k - 1][i] + ecart(k, trous[i][1], f) - (0.0 if j == m else (trous[j][1] - trous[j][0]) * 1.5)
                if c < cout[k][j]:
                    cout[k][j], d_ou[k][j] = c, i
    j, res = m, []
    for k in range(n - 1, 0, -1):
        i = d_ou[k][j]
        res.append((trous[i][1], fin if j == m else trous[j][0]))
        j = i
    res.append((debut, trous[j][0]))
    return res[::-1]


def relire(son, langue, dossier):
    import sherpa_onnx
    r = sherpa_onnx.OfflineRecognizer.from_whisper(
        encoder=os.path.join(dossier, "base-encoder.int8.onnx"), decoder=os.path.join(dossier, "base-decoder.int8.onnx"),
        tokens=os.path.join(dossier, "base-tokens.txt"), language=langue, num_threads=3)

    def une(a, b):
        s = r.create_stream()
        s.accept_waveform(HZ, np.concatenate([son[int(a * HZ):int(b * HZ)], np.zeros(HZ // 2)]).astype(np.float32))
        r.decode_stream(s)
        return s.result.text.strip()
    return une


def decouper(langue, prise, whisper):
    brut = subprocess.run(["ffmpeg", "-v", "error", "-i", prise, "-ac", "1", "-ar", str(HZ), "-f", "f32le", "-"],
                          check=True, capture_output=True).stdout
    son = np.frombuffer(brut, np.float32)
    phrases = lignes(langue)
    lit = relire(son, langue, whisper) if whisper else None
    dossier = os.path.join(RACINE, "assets/audio/voix", langue)
    os.makedirs(dossier, exist_ok=True)
    durees = {}
    for (nom, t), (a, b) in zip(phrases, couper(son, phrases)):
        a, b = max(0.0, a - 0.05), min(len(son) / HZ, b + 0.10)
        filtre = "afade=t=in:d=0.02,afade=t=out:st=%.3f:d=0.08,loudnorm=I=%s:TP=-1.5:linear=true" % (b - a - 0.08, FORCE.get(nom, -17))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", prise, "-ss", "%.3f" % a, "-to", "%.3f" % b, "-af", "asetpts=PTS-STARTPTS," + filtre,
                        "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", os.path.join(dossier, nom + ".ogg")], check=True)
        durees[nom] = round(b - a, 2)
        dit = lit(a, b) if lit else ""
        net = lambda x: re.sub(r"[\W_]+", "", x.lower())
        print("%-11s %6.2f à %6.2f  %.2f  « %s »%s" % (nom, a, b, difflib.SequenceMatcher(None, net(t), net(dit)).ratio(), t, "  entendu « %s »" % dit if lit else ""))
    d = json.load(open(DUREES, encoding="utf-8"))
    d["langues"][langue] = durees
    with open(DUREES, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write("\n")


if __name__ == "__main__":
    o = argparse.ArgumentParser()
    o.add_argument("quoi", choices=["texte", "decouper"])
    o.add_argument("langue", choices=["en", "de", "zh", "ja"])
    o.add_argument("prise", nargs="?")
    o.add_argument("--whisper")
    o = o.parse_args()
    if o.quoi == "texte":
        print(texte(o.langue))
    else:
        decouper(o.langue, o.prise, o.whisper)
