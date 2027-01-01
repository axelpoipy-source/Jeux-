#!/usr/bin/env python3
"""Les lieux des transports (docs/transports.md) : le quai de marchandises (sa grue, son abri, ce qui attend), la
gare routière et l'arrêt de bus. Même moteur et mêmes palettes que outils/assets_moderne.py.

Usage : python3 outils/assets_gares_route.py [--planche sortie.png]
puis assets_chantiers.py, assets_perils.py et emprises.py.
"""
import numpy as np

import assets_moderne as A
from assets_moderne import B, C, Toile, beton, gravier, pente_u, pente_v, tole, uni, vitre
from assets_maisons_medievales import pignon_g


def planches(teinte, g=3, pas=6):
    return B.planches(teinte, g, pas)


def tonneau(t, u, v, z):
    t.cylindre(u, v, 4.2, z, z + 13, planches(C["peau_3"], 3, 4), C["peau_4"])
    for h in (2, 9):
        t.cylindre(u, v, 4.5, z + h, z + h + 2, uni(C["acier_2"]))


def caisse(t, u, v, z, l=11, h=10, teinte="peau_4"):
    t.boite(u, u + l, v, v + l, z, z + h, planches(C[teinte], 5, 5), planches(C[teinte], 6, 5))
    for a in (u, u + l):
        t.trait((a, v + l, z), (a, v + l, z + h), C["peau_2"], 0.8)
    t.trait((u, v + l, z), (u + l, v + l, z + h), C["peau_2"], 0.7)


def quai_marchandises():
    U, V, Z = 128, 52, 13
    t = Toile(250, 196, U + 2, V + 6)
    # le quai : un massif de pierre, son dallage usé
    t.boite(0, U, 0, V, 0, Z, B.briques(C["calcaire_2"], 21, 6, 11), gravier)
    t.gauche(V, 0, U, Z - 3, Z, uni(C["calcaire_4"]))
    t.droite(U, 0, V, Z - 3, Z, uni(C["calcaire_4"]))
    for i in range(3):                                           # trois marches
        t.boite(6 - i * 0, 20, V, V + 9 - i * 3, i * 4, 4 + i * 4, uni(C["calcaire_3"]), uni(C["calcaire_4"]))
    # l'abri de bois, au fond à gauche : poteaux, marchandises au sec, toit de tôle
    a0, a1, h = 6, 66, 62
    t.gauche(4, a0, a1, Z, h, planches(C["peau_3"], 8, 7))
    t.droite(a0 + 2, 4, 34, Z, h, planches(C["peau_2"], 8, 7))
    caisse(t, 14, 8, Z, 13, 12)
    caisse(t, 30, 8, Z, 13, 12, "peau_3")
    caisse(t, 21, 9, Z + 12, 12, 11)
    for u, v in ((50, 10), (58, 10), (54, 20)):
        tonneau(t, u, v, Z)
    for u in (a0 + 1, (a0 + a1) / 2, a1 - 1):
        t.trait((u, 34, Z), (u, 34, h), C["peau_2"], 1.7)
        t.trait((u, 34, h - 12), (u, 42, h - 2), C["peau_2"], 1.1)
    pente_v(t, 2, 44, a0 - 4, a1 + 4, h + 16, 20, tole(C["acier_4"], 4, 5))
    # la grue à bras : son fût de fer, sa flèche, sa chaîne et le ballot qui pend
    u, v = 92, 20
    t.boite(u - 9, u + 9, v - 9, v + 9, Z, Z + 7, uni(C["beton_4"]), uni(C["beton_5"]))
    for p in ((-5, -5), (5, -5), (-5, 5), (5, 5)):
        t.trait((u + p[0], v + p[1], Z + 7), (u + p[0] * 0.4, v + p[1] * 0.4, Z + 86), C["signal_2"], 1.5)
    for k in range(6):
        z0, z1 = Z + 7 + k * 13, Z + 20 + k * 13
        s0, s1 = 5 - k * 0.5, 5 - (k + 1) * 0.5
        t.trait((u - s0, v + s0, z0), (u + s1, v + s1, z1), C["signal_1"], 1.0)
        t.trait((u + s0, v + s0, z0), (u + s1, v - s1, z1), C["signal_1"], 1.0)
    bout = (u + 52, v + 16, Z + 96)
    t.trait((u, v, Z + 86), bout, C["signal_2"], 2.0)
    t.trait((u, v, Z + 74), bout, C["signal_1"], 1.1)
    t.trait((u, v, Z + 100), bout, C["acier_3"], 0.8)
    t.trait((u, v, Z + 86), (u, v, Z + 100), C["signal_2"], 1.6)
    t.boite(u - 12, u - 3, v - 14, v - 6, Z + 7, Z + 22, uni(C["email_2"]), uni(C["email_3"]))      # le treuil
    t.trait(bout, (bout[0], bout[1], Z + 52), C["acier_2"], 0.8)
    b0, b1 = bout[0] - 7, bout[1] - 7
    t.boite(b0, b0 + 14, b1, b1 + 12, Z + 30, Z + 44, planches(C["peau_4"], 5, 5), planches(C["peau_4"], 6, 5))
    for d in (0, 14):
        t.trait((b0 + d, b1 + 12, Z + 44), (bout[0], bout[1], Z + 52), C["acier_2"], 0.7)
    # devant : des sacs, un tas de grumes, la lanterne
    for i, (a, b, z) in enumerate(((108, 30, 0), (117, 30, 0), (112, 38, 0), (112, 32, 6))):
        t.dome(a, b, 5.5, Z + z, 7, uni(C["calcaire_4" if i % 2 else "calcaire_3"], 3 + i))
    for k, (b, z) in enumerate(((38, 0), (45, 0), (41.5, 5.5))):
        t.boite(34, 74, b, b + 6, Z + z, Z + z + 6, planches(C["peau_2"], 7 + k, 30), planches(C["peau_3"], 9 + k, 30))
        t.droite(74, b + 1, b + 5, Z + z + 1, Z + z + 5, uni(C["peau_5"]))
    t.trait((24, 47, Z), (24, 47, Z + 50), C["email_1"], 1.3)
    t.cylindre(24, 47, 2.6, Z + 50, Z + 58, uni(C["lampe_2"]))
    t.nuit |= t.piece == t.n
    t.dome(24, 47, 3.6, Z + 58, 4, uni(C["email_2"]))
    return t


def gare_routiere():
    """Années 1930 : un corps blanc à bandeaux, sa tour d'horloge, et une longue marquise sur trois quais."""
    U, V, H = 150, 54, 66
    t = Toile(306, 262, U + 4, V + 58)
    mur = beton(C["calcaire_4"], 12, 60)
    t.boite(-2, U + 2, -2, V + 56, 0, 3, uni(C["beton_3"]), beton(C["beton_4"], 7, 40))
    for i in range(4):                                           # les lignes des quais, au sol
        t.dessus(18 + i * 38, 20 + i * 38, V + 6, V + 52, 3, uni(C["calcaire_4"]), False)
    t.gauche(V, 0, U, 3, H, mur)
    t.droite(U, 0, V, 3, H, mur)
    socle = B.briques(C["usine_4"], 9)
    t.gauche(V, 0, U, 3, 13, socle)
    t.droite(U, 0, V, 3, 13, socle)
    t.boite(-2, U + 2, -2, V + 2, H - 1, H + 4, uni(C["calcaire_3"]), gravier)
    for z in (H - 9, H - 6):
        t.gauche(V, 0, U, z, z + 1, uni(C["email_3"]))
        t.droite(U, 0, V, z, z + 1, uni(C["email_3"]))
    # les vitrines de la salle d'attente, le guichet, la grande porte
    for a in (7, 29, 105, 127):
        t.baie("g", V, a, 15, 16, 30, C["acier_3"], 1.0, (8, 10))
    t.porte(V, 53, 20, 44, C["email_3"])
    t.porte(V, 77, 20, 44, C["email_3"])
    for a in (8, 31):
        t.baie("d", U, a, 18, 15, 26, C["acier_3"], 0.9, (7, 9))
    # la tour de l'horloge
    a0, a1, b0, b1, T_ = 58, 92, 8, 42, H + 62
    t.boite(a0, a1, b0, b1, H + 4, T_, mur, uni(C["calcaire_3"]))
    for a in (a0 + 4, a1 - 7):
        t.gauche(b1, a, a + 3, H + 4, T_ - 28, uni(C["calcaire_3"]))
    t.boite(a0 - 2, a1 + 2, b0 - 2, b1 + 2, T_, T_ + 4, uni(C["calcaire_3"]), uni(C["beton_6"]))
    for face in ("g", "d"):
        w, z = (A.plan_g if face == "g" else A.plan_d)(t, b1 if face == "g" else a1)
        m = (a0 + a1) / 2 if face == "g" else (b0 + b1) / 2
        d = np.hypot(w - m, z - (T_ - 15))
        t._poser(d < 12, np.array(C["email_2"], float))
        t._poser(d < 10, np.array(C["lampe_3"], float))
        t.nuit |= t.piece == t.n
        aig = ((np.abs(w - m) < 1) & (z > T_ - 15) & (z < T_ - 7)) | ((np.abs(z - (T_ - 15)) < 1) & (w > m) & (w < m + 6))
        t._poser(aig, np.array(C["email_1"], float), False)
    t.trait(((a0 + a1) / 2, 25, T_ + 4), ((a0 + a1) / 2, 25, T_ + 22), C["acier_3"], 0.9)
    # la marquise, sur ses poteaux, bordée d'un néon
    for a in (4, 42, 80, 118, 146):
        t.trait((a, V + 44, 3), (a, V + 44, 54), C["email_3"], 1.8)
    t.boite(-4, U + 4, V + 2, V + 50, 52, 57, uni(C["calcaire_4"]), beton(C["calcaire_3"], 17, 38))
    t.gauche(V + 50, -4, U + 4, 54, 56, uni(C["signal_2"]))
    t.droite(U + 4, V + 2, V + 50, 54, 56, uni(C["signal_2"]))
    for i in range(4):                                           # un disque de couleur par quai
        w, z = A.plan_g(t, V + 50.5)
        d = np.hypot(w - (23 + i * 38), z - 47)
        t._poser(d < 6, np.array(C[("email_3", "signal_2", "laiton_4", "cuivre_4")[i]], float))
        t._poser(d < 3.4, np.array(C["lampe_3"], float))
        t.nuit |= t.piece == t.n
    # bancs et malles sur le quai
    for a in (26, 102):
        t.boite(a, a + 20, V + 38, V + 43, 9, 11, planches(C["peau_4"], 4, 20), planches(C["peau_4"], 5, 20))
        for b in (a + 2, a + 17):
            t.trait((b, V + 43, 3), (b, V + 43, 9), C["acier_2"], 1.0)
    caisse(t, 62, V + 34, 3, 9, 8, "peau_3")
    caisse(t, 72, V + 36, 3, 7, 11)
    return t


def arret_bus():
    U, V, H = 46, 20, 50
    t = Toile(104, 106, U + 6, V + 10)
    t.boite(-2, U + 4, -2, V + 6, 0, 3, uni(C["beton_4"]), beton(C["beton_5"], 7, 40))
    # le fond et un côté vitrés, le banc
    t.gauche(2, 2, U - 2, 8, H - 4, vitre(U - 4, H - 12, C["email_3"], (10, 18)))
    t.nuit |= t.piece == t.n
    t.droite(4, 2, V, 8, H - 4, vitre(V - 2, H - 12, C["email_3"], (9, 18)))
    t.gauche(2.4, 24, 38, 16, 38, uni(C["calcaire_4"]))          # le plan des lignes
    for a, z, k in ((26, 32, "signal_2"), (26, 27, "email_3"), (26, 22, "cuivre_4")):
        t.gauche(2.6, a, a + 10, z, z + 2, uni(C[k]), False)
    t.boite(8, 34, 7, 13, 12, 14, planches(C["peau_4"], 4, 26), planches(C["peau_4"], 5, 26))
    for a in (10, 31):
        t.trait((a, 13, 3), (a, 13, 12), C["acier_2"], 1.0)
    for a, b in ((3, V), (U - 3, V), (U - 3, 3)):
        t.trait((a, b, 3), (a, b, H), C["email_3"], 1.5)
    t.boite(-1, U + 1, -1, V + 4, H, H + 5, uni(C["calcaire_4"]), uni(C["email_3"]))
    t.gauche(V + 4, -1, U + 1, H + 1, H + 3, uni(C["signal_2"]), False)
    # le poteau et son disque
    t.trait((U + 3, V + 4, 3), (U + 3, V + 4, 58), C["acier_3"], 1.2)
    w, z = A.plan_g(t, V + 4.5)
    d = np.hypot(w - (U + 3), z - 63)
    t._poser(d < 9, np.array(C["signal_2"], float))
    t._poser(d < 6.6, np.array(C["lampe_3"], float))
    t.nuit |= t.piece == t.n
    m = (np.abs(w - (U + 3)) < 4) & (np.abs(z - 63) < 2.6)       # un petit autobus
    t._poser(m, np.array(C["email_3"], float), False)
    for a in (-2.4, 2.4):
        t._poser(np.hypot(w - (U + 3) - a, z - 60) < 1.3, np.array(C["email_1"], float), False)
    return t


if __name__ == "__main__":
    A.produire({"quai_marchandises": quai_marchandises, "gare_routiere": gare_routiere, "arret_bus": arret_bus}, {}, {})
