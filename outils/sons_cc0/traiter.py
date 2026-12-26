#!/usr/bin/env python3
"""Adoucit les sons CC0 téléchargés : mono, attaques arrondies, aigus un peu calmés, volume doux
et homogène ; boucles d'ambiance sans couture (fondu enchaîné) ; coups découpés dans les séquences.
Écrit sortie/<slot>__<id>[_k].<wav|ogg> et sortie/index.json."""
import json, os, subprocess, sys
import numpy as np
SR = 22050
def lire(f, debut=0, duree=None):
    cmd = ["ffmpeg", "-loglevel", "error", "-ss", str(debut), "-i", f]
    if duree: cmd += ["-t", str(duree)]
    cmd += ["-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True).stdout, np.float32).astype(np.float64)
def ecrire(f, x, ogg=False):
    d = (np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes()
    cmd = ["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-"]
    cmd += (["-c:a", "libvorbis", "-q:a", "4"] if ogg else []) + [f]
    subprocess.run(cmd, input=d, check=True)
def passe_bas(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / np.sqrt(1 + (f / fc) ** 4), len(x))
def passe_haut(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / np.sqrt(1 + (fc / np.maximum(f, 1)) ** 4), len(x))
def rms_db(x):
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
def niveau(x, cible_db, crete=0.7):
    x = x * 10 ** ((cible_db - rms_db(x)) / 20)
    m = np.max(np.abs(x))
    if m > crete:            # compression douce des crêtes plutôt qu'un écrêtage
        x = np.tanh(x / crete) * crete
    return x
def fondus(x, a, b):
    na, nb = int(a * SR), int(b * SR)
    if na: x[:na] *= np.sin(np.linspace(0, np.pi / 2, na)) ** 2
    if nb: x[-nb:] *= np.cos(np.linspace(0, np.pi / 2, nb)) ** 2
    return x
def enveloppe(x, pas=0.01):
    n = int(pas * SR); k = len(x) // n
    return np.sqrt(np.mean(x[:k * n].reshape(k, n) ** 2, axis=1)), n
def rogner(x, seuil_db=-45):
    e, n = enveloppe(x)
    s = 20 * np.log10(e + 1e-9)
    ok = np.where(s > max(seuil_db, s.max() - 40))[0]
    if len(ok) == 0: return x
    return x[max(0, ok[0] * n - int(0.01 * SR)): min(len(x), (ok[-1] + 2) * n)]
def coups(x, longueur, ecart=0.22, combien=3, avant=0.04):
    """Repère les coups (pas, haches, pierres) et en garde quelques-uns, de force moyenne.
    avant : ce qu'on garde avant le sommet (un souffle ou un sifflement monte plus lentement qu'un choc)."""
    e, n = enveloppe(x)
    d = np.diff(e, prepend=0)
    seuil = np.percentile(e, 70)
    pics = []
    for i in range(1, len(e) - 1):
        if e[i] > seuil and d[i] > 0 and e[i] >= e[i + 1] and (not pics or i - pics[-1] > ecart / 0.01):
            pics.append(i)
    if not pics: return [x[:int(longueur * SR)]]
    force = np.array([e[i] for i in pics])
    med = np.median(force)
    ordre = np.argsort(np.abs(force - med))[: combien * 2]
    choisis = sorted(ordre[:combien])
    res = []
    for j in choisis:
        a = max(0, pics[j] * n - int(avant * SR))
        fin = pics[j + 1] * n - int((avant - 0.01) * SR) if j + 1 < len(pics) else len(x)
        b = min(len(x), a + int(longueur * SR), max(a + int(0.08 * SR), fin))
        res.append(x[a:b].copy())
    return res
def boucle(x, duree=24.0, croise=2.0, marge=1.0):
    """Morceau du milieu, refermé sur lui-même par un fondu enchaîné : aucune couture audible."""
    total = len(x) / SR
    duree = min(duree, total - croise - marge)
    debut = max(0.0, (total - duree - croise) / 2)
    a = int(debut * SR); n = int(duree * SR); c = int(croise * SR)
    corps = x[a:a + n].copy()
    queue = x[a + n:a + n + c]
    w = np.sin(np.linspace(0, np.pi / 2, c)) ** 2
    corps[:c] = corps[:c] * w + queue * (1 - w)
    return corps
# réglages par famille : cible de volume (dB RMS), coupe des aigus, attaque, longueur
FAM = {
 "ui": dict(db=-26, bas=7000, attaque=0.004, max=0.6),
 "pas": dict(db=-30, bas=7000, attaque=0.006, coup=0.32),
 "coup": dict(db=-25, bas=8000, attaque=0.006, coup=0.7),
 "geste": dict(db=-27, bas=8000, attaque=0.02, max=2.5),
 "cri": dict(db=-24, bas=9000, attaque=0.03, max=8.0),
 "long": dict(db=-25, bas=9000, attaque=0.05, max=10.0),
 "ambiance": dict(db=-28, bas=10000),
 "musique": dict(db=-23, bas=11000),
}
def famille(slot):
    if slot in ("clic", "ouvrir", "fermer", "page", "valider", "rien"): return "ui"
    if slot.startswith("pas_"): return "pas"
    if slot in ("abattre", "miner", "piocher", "batir"): return "coup"
    if slot in ("arbre_tombe", "tonnerre", "respirer"): return "long"
    if slot.startswith("cri_"): return "cri"
    if slot in ("vent", "pluie", "feu", "riviere", "mer", "oiseaux", "grillons"): return "ambiance"
    if slot.startswith("musique_"): return "musique"
    return "geste"
if __name__ == "__main__":
    cand = json.load(open("pool/candidats.json"))
    os.makedirs("sortie", exist_ok=True)
    index = {}
    for slot, liste in cand.items():
        fam = famille(slot); r = FAM[fam]
        index[slot] = []
        for c in liste:
            if not os.path.exists(c["fichier"]): continue
            if fam == "ambiance":
                x = lire(c["fichier"], 0, 120)
                x = passe_haut(x, 40)
                x = boucle(x)
                if slot == "vent": x = passe_bas(x, 4000)
                sons = [(niveau(passe_bas(x, r["bas"]), r["db"], 0.6), True)]
            elif fam == "musique":
                x = lire(c["fichier"], 0, 100)
                x = fondus(passe_haut(x, 30), 1.5, 4.0)
                sons = [(niveau(passe_bas(x, r["bas"]), r["db"], 0.7), True)]
            else:
                x = rogner(passe_haut(lire(c["fichier"], 0, 60), 60))
                if fam in ("pas", "coup"):
                    morceaux = coups(x, r["coup"])
                else:
                    morceaux = [rogner(x[: int(r["max"] * SR)])]
                sons = []
                for m in morceaux:
                    m = passe_bas(m, r["bas"])
                    m = fondus(m, r["attaque"], min(0.08 if fam in ("pas", "coup", "ui") else 0.6, len(m) / SR / 3))
                    sons.append((niveau(m, r["db"], 0.55), False))
            for k, (s, ogg) in enumerate(sons):
                nom = f"{slot}__{c['id']}" + (f"_{k + 1}" if len(sons) > 1 else "") + (".ogg" if ogg else ".wav")
                ecrire(os.path.join("sortie", nom), s, ogg)
                index[slot].append({"fichier": nom, "source": c["id"]})
        print(slot, len(index[slot]), flush=True)
    json.dump(index, open("sortie/index.json", "w"), indent=1)
