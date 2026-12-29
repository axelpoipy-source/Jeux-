#!/usr/bin/env python3
"""La voix du conteur de la cinématique d'ouverture : lit les « lignes » de data/cinematique.json et
écrit assets/audio/voix/<ligne>[_homme|_femme].ogg, avec leurs durées dans data/cinematique_voix.json.

Voix de synthèse Supertonic 3 (gratuite, licence OpenRAIL-M : jeu vendu permis, à condition de dire que
la voix est générée par ordinateur ; c'est écrit à la fin de la cinématique). Rien n'est embarqué dans
le jeu que le son. Chaque phrase est dite plusieurs fois : on garde la prise la mieux comprise par une
reconnaissance vocale (Whisper), puis celle dont l'intonation est la plus ample. Ensuite : graves
réchauffés et niveau égalisé, sans écho (demande d'Axel, 22/12).

Préparer (une fois) :
  pip install sherpa-onnx soundfile scipy numpy
  https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2
  https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-base.tar.bz2
Usage : python3 outils/voix_cinematique.py <dossier supertonic> <dossier whisper> [--voix 9] [ligne…]
"""
import argparse
import difflib
import glob
import json
import os
import re
import subprocess
import tempfile
import unicodedata
from multiprocessing import Pool

import numpy as np
import sherpa_onnx as so
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "audio", "voix")
DUREES = os.path.join(RACINE, "data", "cinematique_voix.json")
PRISES = 4
moteur = oreille = None


def preparer(sup, whi):
    global moteur, oreille
    g = lambda d, m: glob.glob(os.path.join(d, m))[0]
    moteur = so.OfflineTts(so.OfflineTtsConfig(model=so.OfflineTtsModelConfig(supertonic=so.OfflineTtsSupertonicModelConfig(
        duration_predictor=g(sup, "duration*"), text_encoder=g(sup, "text_enc*"), vector_estimator=g(sup, "vector*"),
        vocoder=g(sup, "vocoder*"), tts_json=g(sup, "tts.json"), unicode_indexer=g(sup, "unicode*"), voice_style=g(sup, "voice*")), num_threads=1)))
    oreille = so.OfflineRecognizer.from_whisper(encoder=g(whi, "*encoder.int8.onnx"), decoder=g(whi, "*decoder.int8.onnx"),
                                                tokens=g(whi, "*tokens.txt"), language="fr", num_threads=1)


def mots(t):
    t = unicodedata.normalize("NFD", t.lower().replace("'", " ").replace("-", " ")).encode("ascii", "ignore").decode()
    return re.sub("[^a-z ]", "", t).split()


def entendu(x, sr):
    f = oreille.create_stream()
    f.accept_waveform(16000, resample_poly(x, 160, sr // 100).astype(np.float32))
    oreille.decode_stream(f)
    return f.result.text


def couper(x, sr):
    e = np.convolve(np.abs(x), np.ones(400) / 400, "same")
    i = np.where(e > 0.008)[0]
    return x[max(0, i[0] - int(0.03 * sr)):i[-1] + int(0.12 * sr)]


def intonation(x, sr):
    """Écart entre notes hautes et basses de la voix, en demi-tons."""
    n, notes = int(0.04 * sr), []
    for i in range(0, len(x) - n, n // 2):
        w = x[i:i + n] - x[i:i + n].mean()
        if np.sqrt((w ** 2).mean()) < 0.03:
            continue
        a = np.fft.irfft(np.abs(np.fft.rfft(w, 2 * n)) ** 2)[:n]
        bas, haut = int(sr / 350), int(sr / 55)
        k = bas + a[bas:haut].argmax()
        if a[k] > 0.5 * a[0]:
            notes.append(sr / k)
    return 12 * np.log2(np.percentile(notes, 92) / np.percentile(notes, 8)) if len(notes) > 5 else 0.0


def dire(travail):
    nom, texte, vitesse, voix = travail
    meilleure = None
    for k in range(PRISES):
        c = so.GenerationConfig()
        c.sid, c.speed, c.num_steps, c.extra = voix, vitesse * (1 - 0.02 * k), 14 + 2 * k, {"lang": "fr"}
        a = moteur.generate(texte, c)
        x = couper(np.array(a.samples, np.float32), a.sample_rate)
        t = entendu(x, a.sample_rate)
        juste = difflib.SequenceMatcher(None, mots(texte), mots(t)).ratio()
        ton = intonation(x, a.sample_rate)
        note = 20 * juste + min(ton, 9)
        if meilleure is None or note > meilleure[0]:
            meilleure = (note, x, a.sample_rate, juste, ton, t)
    _, x, sr, juste, ton, t = meilleure
    y = habiller(x, sr)
    with tempfile.TemporaryDirectory() as d:
        sf.write(os.path.join(d, "v.wav"), y, sr)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(d, "v.wav"), "-c:a", "libvorbis", "-q:a", "5",
                        os.path.join(SORTIE, nom + ".ogg")], check=True)
    return nom, round(len(x) / sr, 2), juste, ton, t


def habiller(x, sr):
    x = x + 0.45 * sosfilt(butter(1, 180, "low", fs=sr, output="sos"), x)
    x = sosfilt(butter(2, 60, "high", fs=sr, output="sos"), x)
    n = int(0.03 * sr)
    e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same")) + 1e-5
    x = x * np.minimum(1, 0.09 / e) ** 0.35
    f = int(0.02 * sr)
    x[:f] *= np.linspace(0, 1, f)
    x[-3 * f:] *= np.linspace(1, 0, 3 * f)
    # même force pour toutes les phrases, sans dépasser le plafond
    return x * min(0.115 / np.sqrt((x ** 2).mean()), 0.95 / np.abs(x).max())


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("supertonic")
    p.add_argument("whisper")
    p.add_argument("--voix", type=int, default=9)
    p.add_argument("lignes", nargs="*")
    o = p.parse_args()
    os.makedirs(SORTIE, exist_ok=True)
    with open(os.path.join(RACINE, "data", "cinematique.json"), encoding="utf-8") as f:
        lignes = json.load(f)["lignes"]
    travaux = []
    for l in lignes:
        if o.lignes and l["id"] not in o.lignes:
            continue
        textes = l["texte"] if isinstance(l["texte"], dict) else {"": l["texte"]}
        for genre, t in textes.items():
            travaux.append((l["id"] + ("_" + genre if genre else ""), t, l["vitesse"], o.voix))
    durees, langues = {}, {}
    if os.path.exists(DUREES):
        with open(DUREES, encoding="utf-8") as f:
            avant = json.load(f)
        durees = avant["durees"] if o.lignes else {}
        langues = avant.get("langues", {})        # les autres langues : outils/voix_langues.py
    with Pool(4, preparer, (o.supertonic, o.whisper)) as pool:
        for nom, d, juste, ton, t in pool.imap(dire, travaux):
            durees[nom] = d
            print("%-18s %5.2f s  compris %.2f  intonation %4.1f  « %s »" % (nom, d, juste, ton, t.strip()), flush=True)
    with open(DUREES, "w", encoding="utf-8") as f:
        json.dump({"note": "Durée de chaque phrase du conteur, en secondes. Écrit par outils/voix_cinematique.py.",
                   "voix": o.voix, "durees": durees, "langues": langues}, f, ensure_ascii=False, indent=2)
        f.write("\n")
