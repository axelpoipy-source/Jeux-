#!/usr/bin/env python3
"""Revue des sons (26/12) : refait dans assets/audio les remplaçants de plan_revue.json, à partir des aperçus de
Freesound (licence CC0 vérifiée sur chaque page par dangers.fiche) : départs et fins en douceur, niveaux égaux, et
coups choisis au-dessus de 400 Hz, ce qu'un haut-parleur de téléphone rend.
Usage : python3 outils/sons_cc0/revue.py remplacer <travail>
        python3 outils/sons_cc0/revue.py adoucir   (une seule fois : fins coupées net, son décentré)"""
import json, os, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfiltfilt
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from dangers import fiche

PLAN = json.load(open(os.path.join(ICI, "plan_revue.json")))
AUDIO = os.path.join(ICI, "..", "..", "assets", "audio")
SR = 44100
PAS = 220


def lire(f, sr=SR):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(sr), "-t", "60", "-f", "f32le", "-"],
        capture_output=True, check=True)
    return np.frombuffer(r.stdout, np.float32).astype(float)


def ecrire(f, x, sr=SR, sortie=32000):
    codec = (["-c:a", "libvorbis", "-q:a", "3"] if f.endswith("ogg") else []) + ["-ar", str(sortie)]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", *codec, f],
        input=x.astype(np.float32).tobytes(), check=True)


def bande(x, bas, haut):
    x = sosfiltfilt(butter(2, bas, "high", fs=SR, output="sos"), x)
    return sosfiltfilt(butter(2, haut, "low", fs=SR, output="sos"), x)


def force(x, n=PAS):
    return np.sqrt(np.mean(x[:len(x) // n * n].reshape(-1, n) ** 2, 1) + 1e-14)


def niveau(x, db):
    """Met la part la plus forte du son (son tiers le plus sonore) à db, crêtes arrondies."""
    e = np.sort(force(x, 882))[::-1]
    x = x * 10 ** (db / 20) / np.sqrt(np.mean(e[:max(3, int(len(e) * 0.3))] ** 2))
    return np.tanh(x / 0.6) * 0.6 if np.abs(x).max() > 0.6 else x


def fondre(x, montee, fin):
    x = x.copy()
    a, b = int(montee * SR), min(int(fin * SR), len(x) // 2)
    if a:
        x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def coups(x, avant, longueur, ecart, k):
    """Les k gestes les plus nets et de force voisine, sans qu'aucun morde sur l'autre."""
    e, pics = force(bande(x, 400, 9000)), []
    for i in np.argsort(-e):
        if all(abs(i - p) * PAS / SR > ecart for p in pics) and i * PAS > avant * SR and i * PAS + longueur * SR < len(x):
            pics.append(int(i))
        if len(pics) >= max(k * 2, k + 2):
            break
    ecarts = np.abs(np.log(e[pics] / np.median(e[pics])))
    garde = sorted(pics[j] for j in np.argsort(ecarts)[:k])
    return [x[p * PAS - int(avant * SR):p * PAS + int(longueur * SR)] for p in garde]


def boucle(x, duree, joint=2.5):
    duree = min(duree, len(x) / SR - joint)
    n, c = int(duree * SR), int(joint * SR)
    y, w = x[:n].copy(), np.linspace(0, 1, c)
    y[:c] = y[:c] * np.sqrt(w) + x[n:n + c] * np.sqrt(1 - w)
    return y


def remplacer(travail):
    os.makedirs(travail, exist_ok=True)
    for nom, s in PLAN["sons"].items():
        fiche(s["id"], travail)
        x = bande(lire(os.path.join(travail, f"{s['id']}.mp3")), 60, 10000)
        db, base = s.get("db", -24), os.path.join(AUDIO, nom)
        if s["genre"] == "boucle":
            ecrire(base + ".ogg", niveau(boucle(x[int(s["debut"] * SR):], s["duree"]), db))
        elif s["genre"] == "coups":
            tous = coups(x, s["avant"], s["longueur"], s["ecart"], 3)
            for i, n in enumerate(s["prendre"]):
                ecrire(f"{base}_{i + 1}.wav", niveau(fondre(tous[n - 1], 0.012, s["longueur"] / 2.5), db))
        else:
            d = s["duree"]
            y = x[int(s["debut"] * SR):int((s["debut"] + d) * SR)]
            y = fondre(y, s.get("montee", 0.02), 0.15 if d < 0.7 else min(1.2, d / 3))
            ecrire(base + (".wav" if d < 3 else ".ogg"), niveau(y, db))
        print("ok", nom)


def adoucir():
    for f, d in PLAN["adoucir"]["fin"].items():
        f = os.path.join(AUDIO, f)
        ecrire(f, fondre(lire(f), 0, d), sortie=22050)
    for f in PLAN["adoucir"]["centrer"]:
        f = os.path.join(AUDIO, f)
        propre = f + ".propre.ogg"   # musique en stéréo : le filtre d'ffmpeg la laisse telle quelle, hors l'inaudible
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f, "-af", "highpass=f=30", "-c:a", "libvorbis",
            "-q:a", "5", propre], check=True)
        os.replace(propre, f)


if __name__ == "__main__":
    remplacer(sys.argv[2]) if sys.argv[1:2] == ["remplacer"] else adoucir()
