#!/usr/bin/env python3
"""Assemble les morceaux d'ambiance à partir des enregistrements CC0 choisis par Axel (tambours,
flûte en bois, tambour sur cadre) : fondus longs, volume bas, aigus adoucis.
Usage : python3 outils/sons_cc0/musique.py <dossier des sons traités> <assets/audio/musique>"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from traiter import lire, ecrire, passe_bas, niveau, fondus, SR

def boucler(x, duree, croise=1.5):
    """Répète x jusqu'à duree secondes, chaque reprise fondue dans la précédente."""
    c = int(croise * SR)
    sortie = x.copy()
    w = np.sin(np.linspace(0, np.pi / 2, c)) ** 2
    while len(sortie) < duree * SR:
        sortie[-c:] = sortie[-c:] * (1 - w) + x[:c] * w
        sortie = np.concatenate([sortie, x[c:]])
    return sortie[: int(duree * SR)]

src, dest = sys.argv[1], sys.argv[2]
os.makedirs(dest, exist_ok=True)
tambours = lire(os.path.join(src, "musique_tambours__198491.ogg"))
flute = lire(os.path.join(src, "musique_flute__750762.ogg"))
cadre = lire(os.path.join(src, "musique_chamane__518943.ogg"))
# jour 1 : les tambours seuls, une minute
x = fondus(passe_bas(tambours[: 70 * SR].copy(), 7000), 4.0, 8.0)
ecrire(os.path.join(dest, "jour_1.ogg"), niveau(x, -27, 0.6), True)
# jour 2 : la flûte posée sur le tambour sur cadre, plus bas derrière (retiré du jeu par Axel le 21/12)
fond = boucler(cadre, len(flute) / SR) * 10 ** (-9 / 20)
n = min(len(fond), len(flute))
x = fondus(passe_bas(flute[:n] + fond[:n] / (np.sqrt(np.mean(fond ** 2)) + 1e-9) * np.sqrt(np.mean(flute ** 2)) * 10 ** (-9 / 20), 7000), 4.0, 8.0)
ecrire(os.path.join(dest, "jour_2.ogg"), niveau(x, -27, 0.6), True)
# nuit : la flûte seule, plus sourde
x = fondus(passe_bas(flute.copy(), 4500), 5.0, 8.0)
ecrire(os.path.join(dest, "nuit_1.ogg"), niveau(x, -29, 0.6), True)
# aube : le tambour sur cadre seul, deux tours, très doux
x = fondus(passe_bas(boucler(cadre, 40), 5000), 5.0, 8.0)
ecrire(os.path.join(dest, "aube_1.ogg"), niveau(x, -30, 0.6), True)
print("Musiques assemblées.")
