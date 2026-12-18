#!/usr/bin/env python3
"""Ritournelles (savoir découvert, maîtrisé, quelqu'un arrive, deuil) jouées avec de vrais
instruments CC0 : une note de kalimba transposée en mélodie pentatonique, et une flûte en os
de mouton. Usage : python3 outils/sons_cc0/ritournelles.py <pool> <sortie>"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from traiter import lire, ecrire, passe_bas, passe_haut, niveau, fondus, rogner, SR

def transposer(x, demitons):
    r = 2 ** (demitons / 12)
    i = np.arange(0, len(x) - 1, r)
    return np.interp(i, np.arange(len(x)), x)

def melodie(note, degres, pas_s, tenue=1.6):
    sortie = np.zeros(int((pas_s * len(degres) + tenue + 0.5) * SR))
    for k, d in enumerate(degres):
        n = transposer(note, d)
        n = n[: int((tenue if k == len(degres) - 1 else pas_s * 2.2) * SR)].copy()
        n = fondus(n, 0.003, min(0.4, len(n) / SR / 3))
        a = int(k * pas_s * SR)
        sortie[a:a + len(n)] += n * (0.8 if k < len(degres) - 1 else 1.0)
    return sortie

def echo(x, retard=0.23, gain=0.3, fois=3):
    y = np.concatenate([x, np.zeros(int(retard * fois * SR))])
    for k in range(1, fois + 1):
        a = int(retard * k * SR)
        y[a:a + len(x)] += x * gain ** k
    return y

pool, dest = sys.argv[1], sys.argv[2]
os.makedirs(dest, exist_ok=True)
kalimba = rogner(passe_haut(lire(os.path.join(pool, "jingle_2__691805.mp3")), 80))
os_ = rogner(passe_haut(lire(os.path.join(pool, "jingle_5__179061.mp3")), 120))
FORMES = {  # degrés en demi-tons (pentatonique mineure), pas entre les notes
    "decouverte": ([0, 3, 7, 12], 0.16),
    "maitrise": ([0, 3, 5, 7, 10, 12], 0.14),
    "arrivee": ([7, 10, 12], 0.2),
    "deuil": ([7, 5, 3, 0], 0.42),
}
for nom, (degres, pas_s) in FORMES.items():
    base = -12 if nom == "deuil" else -5
    x = melodie(kalimba, [d + base for d in degres], pas_s)
    x = echo(passe_bas(x, 6000))
    ecrire(os.path.join(dest, f"{nom}_kalimba.wav"), niveau(fondus(x, 0.0, 0.6), -26, 0.6))
    # flûte en os : la phrase entière, plus grave et plus lente pour le deuil
    f = transposer(os_, {"decouverte": 0, "maitrise": 2, "arrivee": 5, "deuil": -5}[nom])
    f = echo(passe_bas(f, 6000), 0.3, 0.25)
    ecrire(os.path.join(dest, f"{nom}_flute_os.wav"), niveau(fondus(f, 0.02, 0.8), -27, 0.6))
print("Ritournelles faites.")
