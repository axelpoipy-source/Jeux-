#!/usr/bin/env python3
"""Les machines et voitures des transports (docs/transports.md) : locomotives électrique et diesel, train à grande
vitesse, wagons de toute sorte, camions et bus, modelés en volume comme ceux de outils/assets_train.py, qui les
peint et range leurs planches dans data/trains_planches.json.
"""
import math

import numpy as np

import assets_train as T

M, G = T.M, T.G
FONTE, FER, VERRE, LAITON, TOIT, ROUGE, BOIS, CREME = T.FONTE, T.FER, T.VERRE, T.LAITON, T.TOIT, T.ROUGE, T.BOIS, T.CREME
PNEU = G("nuit_1", "nuit_1", "brun_1", "brun_1", "gris_1", "gris_2")
VERT_E = G("vegetation_0", "vegetation_1", "vegetation_2", "vegetation_2", "vegetation_3", "vegetation_3")
BLEU_V = G("nuit_bleue_1", "nuit_bleue_2", "guede_1", "guede_2", "guede_2", "guede_3")
ACIER = G("gris_2", "gris_3", "gris_4", "gris_5", "neige_ombre", "neige_2")
BLANC = G("gris_4", "gris_5", "neige_ombre", "neige_2", "neige_1", "neige_1")
JAUNE = G("terre_3", "roux_5", "bronze_4", "bronze_5", "bronze_5", "sable_2")
GRENAT = G("garance_1", "garance_1", "garance_1", "garance_2", "garance_2", "garance_2")
CUIVRE = G("roux_2", "roux_3", "roux_4", "peau_3", "peau_4", "peau_5")
MINERAI = G("brun_1", "peau_1", "ocre_rouge_1", "roux_2", "peau_2", "roux_4")
ROUILLE = G("ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_2", "ocre_rouge_3", "ocre_rouge_4")
PIERRE = G("gris_1", "gris_2", "gris_3", "pierre_1", "pierre_2", "gris_5")
ARGILE = G("roux_2", "terre_2", "terre_3", "peau_3", "terre_4", "sable_1")
TOILE_V = G("vegetation_0", "vegetation_0", "aiguille_1", "aiguille_2", "vegetation_2", "terre_3")
SOMBRE = G("nuit_1", "nuit_1", "brun_1", "brun_1", "gris_1", "gris_1")
PI = math.pi


# ------------------------------------------------------------------ pièces communes
def coque(v, a, b, zb, demi, haut, bandes, rond=0.3, galbe=0.42, decal=None):
    """Une caisse galbée de a à b : demi(x) sa demi-largeur, haut(x) son toit, bandes [(z de, z à, couleurs)]."""
    demi = demi if callable(demi) else (lambda x, k=demi: k + 0 * x)
    haut = haut if callable(haut) else (lambda x, k=haut: k + 0 * x)

    q = np.linspace(0, 1, 2000)
    q = q ** 8 / (q ** 8 + (1 - q) ** 8) * PI / 2
    fin = np.concatenate([q, PI - q[-2::-1]])                        # des points également serrés tout autour, sans trou au faîte
    L = np.cumsum(np.hypot(*(np.diff(q, prepend=q[0]) for q in (8 * np.sign(np.cos(fin)) * np.abs(np.cos(fin)) ** rond, 18 * np.abs(np.sin(fin)) ** galbe))))

    def f(u, w):
        x = a + (b - a) * u
        t = np.interp(w * L[-1], L, fin)
        c, s = np.cos(t), np.sin(t)
        return x, demi(x) * np.sign(c) * np.abs(c) ** rond, zb + (haut(x) - zb) * np.abs(s) ** galbe
    for z0, z1, g in bandes:
        v.surface(f, int((b - a) * 3.2), 190, g, decal, garde=lambda x, y, z, z0=z0, z1=z1: (z >= z0) & (z < z1))
    for x in (a, b):                                       # les deux bouts
        for z0, z1, g in bandes:
            v.surface(lambda u, w: (x + 0 * u, (w * 2 - 1) * demi(np.array(x)), zb + (haut(np.array(x)) - zb) * u), 90, 50, g,
                      garde=lambda X, y, z, z0=z0, z1=z1: (z >= z0) & (z < z1) & (np.abs(y) <= demi(np.array(x)) * np.clip(1 - ((z - zb) / max(0.1, float(haut(np.array(x))) - zb)) ** 7, 0, 1) ** 0.5))


def vitre(v, x0, x1, y, z0, z1, g=VERRE):
    v.surface(lambda u, w: (x0 + (x1 - x0) * u, y + 0 * u, z0 + (z1 - z0) * w), int(abs(x1 - x0) * 4) + 3, int((z1 - z0) * 4) + 3, g, lambda u, w: 0.9 * (w + u > 1.15) - 0.3)


def face(v, x, y0, y1, z0, z1, g=VERRE, recul=0.0):
    """Une vitre ou une plaque de face (pare-brise) ; recul : penchée vers l'arrière."""
    v.surface(lambda u, w: (x - recul * w, y0 + (y1 - y0) * u, z0 + (z1 - z0) * w), int((y1 - y0) * 4) + 3, int((z1 - z0) * 4) + 3, g, lambda u, w: 0.9 * (w + u > 1.15) - 0.3)


def bogie(v, x, tour, r=3.6, g=FONTE):
    for c in (-1, 1):
        for d in (-4.6, 4.6):
            T.roue(v, x + d, c, r, tour * 6 / T.IMAGES * 1.5, g, 6)
        v.boite(x - 6.6, x + 6.6, c * 7.0 - 0.5, c * 7.0 + 0.5, 3.4, 5.0, FONTE, 0.5)


def essieux(v, xs, tour):
    for c in (-1, 1):
        for x in xs:
            T.roue(v, x, c, 4.2, tour * 6 / T.IMAGES * 1.5, FONTE, 6)


def phare(v, x, y, z, r=1.0):
    v.boule(x, y, z, r, G("neige_1", "neige_1", "neige_1", "neige_1", "neige_1", "neige_1"), 0.6)


def pantographe(v, x, z):
    for c in (-1, 1):
        v.barre((x - 3.4, c * 2.6, z), (x + 2.6, c * 2.6, z + 4.6), 0.34, GRENAT, 0.5)
        v.barre((x + 2.6, c * 2.6, z + 4.6), (x - 1.0, c * 2.6, z + 9.0), 0.3, GRENAT, 0.5)
        v.barre((x - 3.4, c * 2.6, z - 0.6), (x - 3.4, c * 2.6, z + 0.6), 0.8, CUIVRE)
    v.barre((x - 1.0, -5.0, z + 9.2), (x - 1.0, 5.0, z + 9.2), 0.5, FER, 0.6)
    v.barre((x - 3.4, -2.6, z), (x - 3.4, 2.6, z), 0.4, FONTE, 0.4)


# ------------------------------------------------------------------ les machines
def electrique(tour):
    """À la façon des années 1900-1930 : une caisse à deux cabines, capots bas, et le fil pris par un losange."""
    v = T.Volume()
    T.chassis(v, -23, 23, 10.0)
    for x in (-13, 0, 13):
        for c in (-1, 1):
            T.roue(v, x, c, 5.2, tour * 8 / T.IMAGES, GRENAT, 8)
    v.boite(-22, 22, -7.2, 7.2, 7, 8.4, FONTE)
    coque(v, -23, -12, 8, 6.2, 16.5, [(8, 99, VERT_E)])          # les deux capots
    coque(v, 12, 23, 8, 6.2, 16.5, [(8, 99, VERT_E)])
    coque(v, -13, 13, 8, 7.6, 25.5, [(8, 23.6, VERT_E), (23.6, 99, TOIT)])
    for c in (-1, 1):
        v.boite(-13, 13, c * 7.7 - 0.12, c * 7.7 + 0.12, 14.2, 14.9, LAITON, 0.4)
        for x in (-10.8, 7.4):
            vitre(v, x, x + 3.6, c * 7.75, 16.6, 21.6)
        for x in (-4.6, -1.0, 2.6):                              # les persiennes des moteurs
            v.surface(lambda u, w: (x + 2.6 * u, c * 7.75 + 0 * u, 16.4 + 5.2 * w), 14, 30, FONTE, lambda u, w: 1.3 * ((w * 5.2) % 1.1 < 0.5))
        for s in (-1, 1):                                        # persiennes des capots, main courante
            v.surface(lambda u, w: (s * (14.5 + 6.5 * u), c * 6.35 + 0 * u, 10.2 + 3.4 * w), 30, 22, FONTE, lambda u, w: 1.3 * ((u * 6.5) % 1.1 < 0.5))
            v.barre((s * 13.6, c * 6.5, 17.6), (s * 22.6, c * 6.5, 17.6), 0.3, LAITON, 0.5)
    for s in (-1, 1):
        for a, b in ((-6.0, -1.0), (1.0, 6.0)):
            face(v, s * 13.1, a, b, 17.8, 22.4)
        phare(v, s * 23.2, 0, 14.0, 1.3)
        for c in (-1, 1):
            phare(v, s * 23.2, c * 4.4, 10.2, 0.9)
    pantographe(v, -4.5, 25.8)
    for x in (4.5, 8.0):
        v.barre((x, -3, 26.2), (x, 3, 26.2), 0.8, CUIVRE, 0.2)
    return v


def diesel(tour):
    """La locomotive diesel de ligne : nez arrondi, cabine haute, bande claire et chevron."""
    v = T.Volume()
    T.chassis(v, -25, 25, 10.0, z=5.6)
    bogie(v, -14.5, tour)
    bogie(v, 14.5, tour)
    v.boite(-7, 7, -6.4, 6.4, 3.0, 6.6, FONTE)                   # le réservoir
    B = [(7, 9.6, FONTE), (9.6, 16.4, BLEU_V), (16.4, 18.2, CREME), (18.2, 99, BLEU_V)]
    haut = lambda x: np.where(x < 13.5, 24.6, np.where(x < 17.0, 27.0, 27.0 - 7.2 * np.clip((x - 17.0) / 2.6, 0, 1) - 3.6 * np.clip((x - 19.6) / 5.4, 0, 1) ** 2))
    demi = lambda x: 7.6 * np.where(x < 19.6, 1.0, np.sqrt(np.clip(1 - ((x - 19.6) / 6.6) ** 2, 0.02, 1)))
    coque(v, -24.5, 25, 7, demi, haut, B)
    for c in (-1, 1):
        vitre(v, 13.6, 16.8, c * 7.75, 19.4, 24.0)
        for x in (-22, -17.5, -6, -1.5, 3):
            v.surface(lambda u, w: (x + 3.6 * u, c * 7.78 + 0 * u, 18.8 + 3.6 * w), 18, 24, FONTE, lambda u, w: 1.4 * ((w * 3.6) % 0.9 < 0.42))
        for x in (-11.5, 9.0):
            v.boite(x - 1.6, x + 1.6, c * 7.78 - 0.1, c * 7.78 + 0.1, 9.6, 22.6, BLEU_V, -0.8)
        v.barre((12.6, c * 8.0, 8.4), (12.6, c * 8.0, 22.0), 0.3, FER, 0.6)
    for a, b in ((-5.8, -0.5), (0.5, 5.8)):
        face(v, 19.0, a, b, 20.4, 25.4, recul=1.5)
    phare(v, 23.8, 0, 17.4, 1.3)
    for c in (-1, 1):
        phare(v, 23.6, c * 4.6, 11.4, 1.0)
    for x in (-19, -12, -5, 2):                                  # ventilateurs du toit
        v.surface(lambda u, w: (x + 2.5 * u * np.cos(w * 2 * PI), 2.5 * u * np.sin(w * 2 * PI), 24.9 + 0 * u), 14, 70, FONTE, lambda u, w: 1.2 * ((w * 8) % 1 < 0.35))
    v.barre((7.5, 0, 24), (7.5, 0, 27.2), 1.3, FONTE, 0.2)       # l'échappement
    return v


def _nez(x, a, b):
    return np.clip((x - a) / (b - a), 0, 1)


def rapide(tour):
    """Le train à grande vitesse : un long nez fuyant, blanc et bleu."""
    v = T.Volume()
    bogie(v, -16, tour, 3.2, ACIER)
    bogie(v, 10, tour, 3.2, ACIER)
    haut = lambda x: 23.5 - 16.8 * _nez(x, 6, 31) ** 1.75
    demi = lambda x: 7.8 * np.sqrt(np.clip(1 - _nez(x, 12, 31.6) ** 2.3, 0.02, 1))
    B = [(3.0, 5.2, FONTE), (5.2, 9.0, BLANC), (9.0, 11.2, BLEU_V), (11.2, 99, BLANC)]
    coque(v, -24.5, 31, 3.0, demi, haut, B, 0.34, 0.5)
    for c in (-1, 1):
        for i in range(5):
            x = -21 + i * 4.6
            vitre(v, x, x + 3.2, c * 7.95, 14.0, 17.6, SOMBRE if i == 4 else VERRE)
        v.boite(3.6, 6.0, c * 7.95 - 0.1, c * 7.95 + 0.1, 6, 19.5, ACIER, -0.2)
    # le pare-brise épouse le nez
    v.surface(lambda u, w: (11.5 + 7.5 * u, (w * 2 - 1) * (5.2 - 1.0 * u), haut(11.5 + 7.5 * u) + 0.35 - 0.05 * np.abs(w * 2 - 1) ** 2 * 8), 46, 60, SOMBRE, lambda u, w: 1.2 * (np.abs(w - 0.7 + u * 0.3) < 0.07))
    for c in (-1, 1):
        phare(v, 27.6, c * 3.6, 9.8, 0.9)
    return v


# ------------------------------------------------------------------ les wagons
def tombereau(g, graine):
    def f(tour):
        v = T.wagon_houille(tour, False)
        T.tas(v, -13.4, 13.4, 6.9, 15.0, 4.8, g, graine)
        return v
    return f


def plat(charge=""):
    def f(tour):
        v = T.Volume()
        T.chassis(v, -19, 19)
        essieux(v, (-12, 12), tour)
        v.boite(-19, 19, -7.6, 7.6, 7, 8.4, BOIS, 0.1, dessus=M.PONT)
        for c in (-1, 1):
            v.boite(-19, 19, c * 7.7 - 0.2, c * 7.7 + 0.2, 6.6, 8.6, FONTE, 0.8)
            for x in (-17.5, -10.5, -3.5, 3.5, 10.5, 17.5):       # les ranchers
                v.barre((x, c * 7.9, 7), (x, c * 7.9, 18.5), 0.5, FONTE, 0.9)
        if charge == "bois":
            r = np.random.default_rng(4)
            for z, ys in ((10.5, (-5.2, -1.75, 1.75, 5.2)), (13.6, (-3.5, 0, 3.5)), (16.6, (-5.0, -1.7, 1.8, 5.1)), (19.4, (-3.2, 0.3, 3.5))):
                for y in ys:
                    a, b = -17.5 + r.uniform(-1, 1.5), 17.5 + r.uniform(-1.5, 1)
                    rr = r.uniform(1.45, 1.8)
                    v.barre((a, y, z), (b, y, z), rr, M.BOIS_SOMBRE, r.uniform(-0.3, 0.5), 0, rr * 0.9)
                    for x in (a, b):                              # la coupe claire
                        v.surface(lambda u, w: (x + 0 * u, y + rr * u * np.cos(w * 2 * PI), z + rr * u * np.sin(w * 2 * PI)), 12, 46, M.PONT, lambda u, w: 0.6 - 1.2 * (np.abs(u - 0.55) < 0.1))
        elif charge == "acier":
            for z in (9.4, 12.0, 14.6):                           # des poutrelles, calées de bois
                for x in (-12, 0, 12):
                    v.boite(x - 0.7, x + 0.7, -6.6, 6.6, z - 0.9, z - 0.1, BOIS)
                for y in (-5.0, -1.7, 1.7, 5.0):
                    v.boite(-17, 17, y - 1.2, y + 1.2, z, z + 0.45, FER, 0.3)
                    v.boite(-17, 17, y - 0.25, y + 0.25, z, z + 1.7, FER, -0.5)
                    v.boite(-17, 17, y - 1.2, y + 1.2, z + 1.5, z + 1.9, FER, 0.7)
        return v
    return f


def citerne(tour):
    v = T.Volume()
    T.chassis(v, -17, 17)
    essieux(v, (-10.5, 10.5), tour)
    R, z = 6.7, 15.0
    cuve(v, -16, 16, R, z, SOMBRE, (-11, -3.8, 3.8, 11))
    for x in (-11, 11):
        v.boite(x - 1.0, x + 1.0, -6.4, 6.4, 7, 10.5, FONTE)
    v.barre((0, 0, z + R - 0.6), (0, 0, z + R + 2.6), 2.2, FONTE, 0.5)
    v.boule(0, 0, z + R + 2.5, 2.2, FONTE, 0.8, h=0.4)
    for c in (-1, 1):                                            # l'échelle, et la bande du pétrole
        for dx in (-1.1, 1.1):
            v.barre((3 + dx, c * 7.4, 8), (3 + dx, c * 3.4, z + R), 0.28, FER, 0.9)
        for k in range(6):
            t = k / 5
            v.barre((1.9, c * (7.4 - 4 * t), 8.6 + 12 * t), (4.1, c * (7.4 - 4 * t), 8.6 + 12 * t), 0.24, FER, 0.9)
    return v


def cuve(v, a, b, R, z, g, cercles, bande=JAUNE):
    v.barre((a, 0, z), (b, 0, z), R, g, 0.5)
    for s, x in ((-1, a), (1, b)):
        v.surface(lambda u, w: (x + s * 1.8 * np.sqrt(np.clip(1 - u ** 2, 0, 1)), R * u * np.cos(w * 2 * PI), z + R * u * np.sin(w * 2 * PI)), 34, 160, g, lambda u, w: 0.4)
    for x in cercles:
        v.barre((x - 0.4, 0, z), (x + 0.4, 0, z), R + 0.25, FER, -0.2)
    if bande is not None:
        for c in (-1, 1):
            v.surface(lambda u, w: (a + 1 + (b - a - 2) * u, c * (R + 0.15) * np.cos((w - 0.5) * 0.34), z + (R + 0.15) * np.sin((w - 0.5) * 0.34)), int((b - a) * 4), 12, bande)


def bestiaux(tour):
    """À claire-voie, avec un peu de paille et des bêtes qu'on devine."""
    v = T.Volume()
    T.chassis(v, -17, 17)
    essieux(v, (-10.5, 10.5), tour)
    v.boite(-17, 17, -7.2, 7.2, 7, 8, BOIS, 0.3, dessus=JAUNE)
    betes(v, (-11, -2.5, 6, 13), 8)
    claire_voie(v, -17, 17, 7.4, 7.6, 20.4)
    T.toit(v, 17.8, 8.3, 21.4)
    return v


def betes(v, xs, z):
    for i, x in enumerate(xs):
        g = (M.BOIS, BLANC, M.BOIS_SOMBRE, CREME)[i % 4]
        y = (-2.6, 2.4, -2.2, 2.8)[i % 4]
        v.surface(lambda u, w: (x - 4 + 8 * u, y + 2.7 * np.sin(u * PI) ** 0.4 * np.cos(w * 2 * PI), z + 6.6 + 2.5 * np.sin(u * PI) ** 0.4 * np.sin(w * 2 * PI)), 40, 60, g, lambda u, w: -0.9 * ((np.floor(u * 4) + np.floor(w * 5) + i) % 3 < 1))
        v.boule(x + 4.6, y, z + 8.2, 1.5, g, 0.2)
        for dx in (-2.8, 2.6):
            for dy in (-1.3, 1.3):
                v.barre((x + dx, y + dy, z), (x + dx, y + dy, z + 5), 0.5, g, -0.3)


def claire_voie(v, a, b, demi, z0, z1, g=None):
    g = BOIS if g is None else g
    for c in (-1, 1):
        for z in np.arange(z0, z1, 2.9):
            v.boite(a, b, c * demi - 0.3, c * demi + 0.3, z, z + 1.5, g, 0.1)
        for x in np.linspace(a + 0.5, b - 0.5, 7):
            v.boite(x - 0.5, x + 0.5, c * (demi + 0.35) - 0.25, c * (demi + 0.35) + 0.25, z0, z1 + 1.0, g, -0.9)
    for s in (a, b):
        for z in np.arange(z0, z1, 2.9):
            v.boite(s - 0.3, s + 0.3, -demi, demi, z, z + 1.5, g, 0.1)
        for y in (-demi + 0.4, 0, demi - 0.4):
            v.boite(s - 0.45, s + 0.45, y - 0.45, y + 0.45, z0, z1 + 1.0, g, -0.9)


def postal(tour):
    v = T.Volume()
    T.chassis(v, -17, 17)
    essieux(v, (-10.5, 10.5), tour)
    coque(v, -17, 17, 7, 7.5, 24.6, [(7, 10, FONTE), (10, 21.8, JAUNE), (21.8, 99, TOIT)])
    for c in (-1, 1):
        v.boite(-4, 4, c * 7.7 - 0.2, c * 7.7 + 0.2, 8.2, 20.6, CREME, -0.5)
        for x in (-4, 0, 4):
            v.barre((x, c * 8.0, 8.2), (x, c * 8.0, 20.6), 0.3, FONTE, 0.6)
        for x in (-14.6, 8.6):
            for d in (0, 3.4):
                vitre(v, x + d, x + d + 2.5, c * 7.72, 17.0, 20.2)
            # le cornet de la poste
            v.barre((x + 1.2, c * 7.95, 13.2), (x + 4.4, c * 7.95, 13.2), 0.55, BLEU_V, 0.3, 0, 1.5)
    for s in (-1, 1):
        face(v, s * 17.1, -2.4, 2.4, 9, 20, CREME)
    return v


def voiture_acier(tour):
    """La grande voiture d'acier des années 1930-1960 : toit rond, longue rangée de fenêtres."""
    v = T.Volume()
    bogie(v, -15.5, tour)
    bogie(v, 15.5, tour)
    v.boite(-9, 9, -5, 5, 3.4, 6.4, FONTE)
    for s in (-1, 1):
        for c in (-1, 1):
            v.barre((s * 24, c * 4.6, 7.0), (s * 26.4, c * 4.6, 7.0), 1.2, FER)
    coque(v, -24.5, 24.5, 6, 7.9, 25.2, [(6, 8, FONTE), (8, 14.4, GRENAT), (14.4, 20.4, CREME), (20.4, 22.0, GRENAT), (22.0, 99, ACIER)])
    for c in (-1, 1):
        for i in range(9):
            x = -18.4 + i * 4.2
            vitre(v, x, x + 3.1, c * 8.08, 15.2, 19.6)
        for x in (-22.6, 20.2):
            v.boite(x, x + 2.4, c * 8.05 - 0.1, c * 8.05 + 0.1, 8, 20.6, GRENAT, -0.9)
            vitre(v, x + 0.5, x + 1.9, c * 8.2, 15.4, 19.4)
        v.boite(-24, 24, c * 8.05 - 0.08, c * 8.05 + 0.08, 14.0, 14.5, LAITON, 0.5)
    for s in (-1, 1):
        v.boite(s * 25.2 - 0.9, s * 25.2 + 0.9, -3, 3, 8, 21, SOMBRE)
    for x in (-15, -5, 5, 15):
        v.boite(x - 1.2, x + 1.2, -1, 1, 25, 26, FONTE, 0.8)
    return v


def frigorifique(tour):
    v = T.Volume()
    T.chassis(v, -18, 18)
    essieux(v, (-11, 11), tour)
    coque(v, -18, 18, 7, 7.6, 25.0, [(7, 8.6, FONTE), (8.6, 22.6, BLANC), (22.6, 99, ACIER)], 0.16, 0.3)
    for c in (-1, 1):
        for x in np.arange(-15, 16, 5):
            v.boite(x - 0.12, x + 0.12, c * 7.66 - 0.1, c * 7.66 + 0.1, 8.6, 22.4, ACIER, -0.6)
        v.boite(-4.6, 4.6, c * 7.8 - 0.25, c * 7.8 + 0.25, 8.8, 21.4, BLANC, 0.3)
        for x in (-4.6, 0.2, 4.6):
            v.barre((x, c * 8.1, 8.8), (x, c * 8.1, 21.4), 0.32, FER, -0.2)
        v.boite(-18, 18, c * 7.72 - 0.08, c * 7.72 + 0.08, 11.6, 12.8, BLEU_V, 0.5)
        # un flocon
        for k in range(3):
            a = k * PI / 3
            v.barre((11 - 2.4 * math.cos(a), c * 7.9, 17.4 - 2.4 * math.sin(a)), (11 + 2.4 * math.cos(a), c * 7.9, 17.4 + 2.4 * math.sin(a)), 0.34, BLEU_V, 0.6)
    for x in (-12.5, 12.5):                                      # les bacs à glace
        v.boite(x - 2, x + 2, -2.4, 2.4, 24.6, 26.2, ACIER, 0.3)
    return v


def caisse_longue(v, a, b, demi, z0, z1, g, cotes=None):
    """Un conteneur : tôle ondulée, montants et portes."""
    onde = lambda n: (lambda u, w: 0.9 * np.sin(u * n * 2 * PI) - 0.1)
    n = (b - a) / 1.9
    for c in (-1, 1):
        v.surface(lambda u, w: (a + (b - a) * u, c * demi + 0 * u, z0 + (z1 - z0) * w), int((b - a) * 4), 50, g, onde(n))
    for s in (a, b):
        v.surface(lambda u, w: (s + 0 * u, (u * 2 - 1) * demi, z0 + (z1 - z0) * w), 60, 50, g, onde(demi / 1.0))
    v.surface(lambda u, w: (a + (b - a) * u, (w * 2 - 1) * demi, z1 + 0 * u), int((b - a) * 4), 60, g, lambda u, w: 0.5 * np.sin(u * n * 2 * PI) + 0.2)
    for s in (a, b):
        for c in (-1, 1):
            v.boite(s - 0.5, s + 0.5, c * demi - 0.4, c * demi + 0.4, z0, z1 + 0.3, g, -0.9)
        v.boite(s - 0.5, s + 0.5, -demi, demi, z1 - 0.5, z1 + 0.3, g, -0.6)
    for c in (-1, 1):
        for z in (z0, z1 - 0.6):
            v.boite(a, b, c * demi - 0.35, c * demi + 0.35, z, z + 0.9, g, -0.7)
    for y in (-3.4, -1.2, 1.2, 3.4):                             # les barres des portes, à l'arrière
        v.barre((a - 0.5, y, z0 + 0.6), (a - 0.5, y, z1 - 0.6), 0.25, ACIER, 0.5)


def conteneur(tour):
    v = T.Volume()
    bogie(v, -16, tour, 3.4)
    bogie(v, 16, tour, 3.4)
    v.boite(-25, 25, -6.6, 6.6, 6, 7.6, FONTE, 0.7)
    for s in (-1, 1):
        for c in (-1, 1):
            v.barre((s * 24.6, c * 4.6, 6.8), (s * 27.0, c * 4.6, 6.8), 1.2, FER)
    caisse_longue(v, -24, -0.8, 7.0, 7.8, 22.6, ROUILLE)
    caisse_longue(v, 0.8, 24, 7.0, 7.8, 22.6, BLEU_V)
    return v


def voiture_rapide(tour):
    v = T.Volume()
    bogie(v, -17, tour, 3.2, ACIER)
    bogie(v, 17, tour, 3.2, ACIER)
    coque(v, -25, 25, 3.0, 7.8, 23.5, [(3.0, 5.2, FONTE), (5.2, 9.0, BLANC), (9.0, 11.2, BLEU_V), (11.2, 99, BLANC)], 0.34, 0.5)
    for c in (-1, 1):
        for i in range(9):
            x = -19 + i * 4.3
            vitre(v, x, x + 3.3, c * 7.95, 13.8, 17.6)
        for x in (-23.4, 21.0):
            v.boite(x, x + 2.4, c * 7.95 - 0.1, c * 7.95 + 0.1, 6, 19.0, ACIER, -0.2)
    for s in (-1, 1):
        v.boite(s * 25.4 - 0.8, s * 25.4 + 0.8, -6.6, 6.6, 5, 20, SOMBRE)
    return v


# ------------------------------------------------------------------ camions et bus
def pneu(v, x, cote, tour, r=3.5, y=5.2, double=False):
    """Une roue de caoutchouc, sa jante et ses écrous qui tournent."""
    a = np.linspace(0, 2 * PI, int(r * 62), endpoint=False)
    larg = 2.6 if double else 1.7
    for dy in np.arange(0, larg, 0.3):
        v.ajouter(x + r * np.cos(a), cote * (y - dy), r + r * np.sin(a), np.cos(a), 0.0, np.sin(a), PNEU, 0.2)
    for q in np.arange(0, r, 0.25):
        g, d = (PNEU, 0.5) if q > r * 0.58 else (ACIER, -0.2)
        v.ajouter(x + q * np.cos(a), cote * (y + 0.05), r + q * np.sin(a), 0.2 * np.cos(a), float(cote), 0.2 * np.sin(a) + 0.2, g, d)
    for k in range(5):
        b = 2 * PI * (k + tour * 5 / 4 * 0.6) / 5
        v.boule(x + r * 0.34 * math.cos(b), cote * (y + 0.2), r + r * 0.34 * math.sin(b), 0.45, FONTE, 0.6)


def roues(v, xs, tour, r=3.5, double=()):
    for c in (-1, 1):
        for x in xs:
            pneu(v, x, c, tour, r, 5.4, x in double)
            v.surface(lambda u, w: (x + (r + 1.0) * np.cos(PI * u), c * (3.4 + 2.5 * w), r + (r + 1.0) * np.sin(PI * u)), 40, 12, FONTE, lambda u, w: 0.3)


def cabine(v, a, b, g, haut=20.5, capot=9.0, bande=None):
    """Un museau rond, deux ailes, un pare-brise droit et une portière : le camion des années 1930-1950."""
    c0 = b - capot                                           # là où commence le museau
    bandes = [(5, 99, g)] if bande is None else [(5, 11.5, g), (11.5, 12.8, bande), (12.8, 99, g)]
    coque(v, a, c0, 5, 5.9, haut, [(5, haut - 1.0, g), (haut - 1.0, 99, g)], 0.22, 0.34)
    top = lambda x: 13.4 - 1.5 * _nez(x, c0, b) ** 2
    demi = lambda x: 4.3 - 0.9 * _nez(x, c0 + 2, b) ** 2
    coque(v, c0, b, 5, demi, top, bandes, 0.28, 0.4)
    for c in (-1, 1):
        vitre(v, a + 1.0, c0 - 0.9, c * 6.05, 13.6, 18.4)
        v.barre((a + 0.6, c * 6.05, 6), (a + 0.6, c * 6.05, 18.8), 0.22, FONTE, 0.4)
        v.boule(c0 - 3.4, c * 6.2, 11.8, 0.5, FER, 0.8)
        phare(v, b - 1.6, c * 4.9, 9.0, 1.15)
        v.boite(a + 1, c0 - 0.5, c * 6.3 - 0.7, c * 6.3 + 0.7, 3.8, 4.6, FONTE, 0.8)     # le marchepied
    face(v, c0 + 0.25, -4.9, -0.3, 13.8, 18.6)
    face(v, c0 + 0.25, 0.3, 4.9, 13.8, 18.6)
    for y in np.arange(-2.2, 2.3, 0.9):                                              # la calandre
        v.barre((b + 0.2, y, 5.8), (b + 0.05, y, 11.2), 0.28, ACIER, 0.5)
    v.boite(b + 0.2, b + 1.0, -5.6, 5.6, 4.0, 5.2, ACIER, 0.3)
    v.boite(b, b + 0.3, -1.4, 1.4, 4.6, 5.6, BLANC, 0.3)


def porteur(tour, g, bande=None, b=16.5):
    """Un camion sans sa caisse : châssis, roues, cabine ; la caisse va de -16 à 2."""
    v = T.Volume()
    roues(v, (11.5, -9.5), tour, 3.5, (-9.5,))
    v.boite(-16, 8, -3.0, 3.0, 4.0, 5.6, FONTE, 0.4)
    cabine(v, 2.6, b, g, bande=bande)
    return v


def camion_bache(tour):
    v = porteur(tour, VERT_E)
    v.boite(-16.5, 2.0, -6.4, 6.4, 6.6, 7.6, BOIS, dessus=M.PONT)
    for c in (-1, 1):
        v.boite(-16.5, 2.0, c * 6.4 - 0.3, c * 6.4 + 0.3, 7.6, 11.0, BOIS, 0.2)
    v.boite(-16.8, -16.2, -6.4, 6.4, 7.6, 11.0, BOIS, 0.2)
    bache = lambda x: 21.0 - 0.45 * np.abs(np.sin((x + 16.5) / 18.5 * 4 * PI))           # tendue sur ses arceaux
    coque(v, -16.4, 1.8, 10.6, 6.5, bache, [(10.6, 99, TOILE_V)], 0.3, 0.42, lambda u, w: 0.7 * np.abs(np.cos(u * 4 * PI)) ** 8 - 0.5 * (np.abs(w * 2 - 1) > 0.985))
    for c in (-1, 1):
        for x in np.arange(-15, 1, 2.2):
            v.barre((x, c * 6.75, 10.2), (x + 0.5, c * 6.7, 11.8), 0.2, M.CORDE, 0.5)
    v.surface(lambda u, w: (-16.7 + 0 * u, (u * 2 - 1) * 3.4, 11.2 + 7.4 * w), 30, 34, SOMBRE, garde=lambda x, y, z: (y / 3.4) ** 2 + ((z - 11.2) / 7.4) ** 2 < 1)
    return v


def camion_benne(charge=None, graine=6):
    def f(tour):
        v = porteur(tour, JAUNE)
        for c in (-1, 1):
            v.surface(lambda u, w: (-16.8 + 18.8 * u, c * (5.0 + 1.6 * w), 7 + 8 * w), 64, 30, JAUNE, lambda u, w: -0.2)
            v.surface(lambda u, w: (-16.4 + 18.0 * u, c * (4.5 + 1.6 * w), 7 + 8 * w), 50, 24, FONTE, lambda u, w: 0.4)
            for x in (-16.4, -11.8, -7.2, -2.6, 1.8):
                v.barre((x, c * 5.2, 7), (x, c * 6.9, 15), 0.5, JAUNE, -0.9)
            v.barre((-16.8, c * 6.7, 15.2), (2, c * 6.7, 15.2), 0.5, JAUNE, 0.7)
        for x in (-16.8, 2.0):
            v.surface(lambda u, w: (x + 0 * u, (u * 2 - 1) * (5.0 + 1.6 * w), 7 + 8 * w), 50, 30, JAUNE, lambda u, w: -0.4)
            v.barre((x, -6.7, 15.2), (x, 6.7, 15.2), 0.5, JAUNE, 0.7)
        v.boite(-16.6, 1.8, -5, 5, 6.6, 7.4, FONTE, 0.3)
        v.boite(1.6, 6.0, -6.2, 6.2, 20.9, 21.6, JAUNE, 0.5)                              # la casquette au-dessus de la cabine
        v.boite(1.6, 2.2, -6.2, 6.2, 15, 21.6, JAUNE, -0.3)
        if charge is not None:
            T.tas(v, -15.8, 1.2, 5.6, 12.8, 4.6, charge, graine)
        return v
    return f


def camion_plateau(charge=""):
    def f(tour):
        v = porteur(tour, GRENAT)
        v.boite(-17, 2.0, -6.6, 6.6, 6.6, 7.8, BOIS, dessus=M.PONT)
        for c in (-1, 1):
            for x in (-16.4, -10.3, -4.2, 1.6):
                v.barre((x, c * 6.7, 6.8), (x, c * 6.7, 15.0 if charge == "bois" else 11.4), 0.4, FONTE, 0.8)
            if charge != "bois":
                for z in (8.6, 10.4):
                    v.boite(-17, 2, c * 6.6 - 0.25, c * 6.6 + 0.25, z, z + 1.1, BOIS, 0.2)
        v.boite(1.8, 2.4, -6.4, 6.4, 7, 17, FONTE, 0.5)
        if charge == "bois":
            r = np.random.default_rng(8)
            for z, ys in ((9.5, (-4.6, -1.5, 1.6, 4.7)), (12.3, (-3.1, 0, 3.2)), (14.9, (-4.3, -1.4, 1.5, 4.5)), (17.3, (-2.6, 0.5, 3.3))):
                for y in ys:
                    a, b, rr = -18.5 + r.uniform(-1.5, 1), 1.0 + r.uniform(-1, 0.4), r.uniform(1.3, 1.6)
                    v.barre((a, y, z), (b, y, z), rr, M.BOIS_SOMBRE, r.uniform(-0.3, 0.5))
                    v.surface(lambda u, w: (a + 0 * u, y + rr * u * np.cos(w * 2 * PI), z + rr * u * np.sin(w * 2 * PI)), 12, 46, M.PONT, lambda u, w: 0.6 - 1.2 * (np.abs(u - 0.55) < 0.1))
        elif charge == "acier":
            for z in (8.4, 10.9, 13.4):
                for x in (-13, -2):
                    v.boite(x - 0.6, x + 0.6, -5.8, 5.8, z - 0.6, z, BOIS)
                for y in (-4.4, -1.5, 1.5, 4.4):
                    v.boite(-18, 1.2, y - 1.1, y + 1.1, z, z + 0.4, FER, 0.3)
                    v.boite(-18, 1.2, y - 0.25, y + 0.25, z, z + 1.6, FER, -0.5)
                    v.boite(-18, 1.2, y - 1.1, y + 1.1, z + 1.4, z + 1.8, FER, 0.7)
        return v
    return f


def camion_citerne(tour):
    v = porteur(tour, GRENAT, CREME)
    cuve(v, -15.6, 1.0, 5.6, 12.6, GRENAT, (-15.2, -10, -4.6, 0.6), CREME)
    for x in (-10, -4):
        v.boite(x - 0.9, x + 0.9, -5, 5, 5.4, 9, FONTE)
        v.barre((x - 1.4, 0, 17.6), (x - 1.4, 0, 19.6), 1.3, ACIER, 0.2)
    v.boite(-16.6, 1.4, -0.9, 0.9, 18.0, 18.5, FER, 0.4)
    for dy in (-1.2, 1.2):
        v.barre((-17.4, dy, 6.4), (-17.0, dy, 18.4), 0.25, FER, 0.8)
    for z in np.arange(7.4, 18, 1.9):
        v.barre((-17.4, -1.2, z), (-17.4, 1.2, z), 0.22, FER, 0.8)
    return v


def betaillere(tour):
    v = porteur(tour, BLEU_V)
    v.boite(-17, 2.0, -6.4, 6.4, 6.6, 7.6, BOIS, 0.2, dessus=JAUNE)
    betes(v, (-12, -4.5), 7.4)
    claire_voie(v, -17, 2.0, 6.4, 7.6, 18.0)
    return v


def camion_frigo(tour):
    v = porteur(tour, BLANC, BLEU_V)
    coque(v, -17, 2.2, 6.6, 6.6, 22.4, [(6.6, 8.2, FONTE), (8.2, 20.8, BLANC), (20.8, 99, ACIER)], 0.14, 0.26)
    for c in (-1, 1):
        v.boite(-17, 2.2, c * 6.72 - 0.08, c * 6.72 + 0.08, 10.4, 11.6, BLEU_V, 0.5)
        for k in range(3):
            a = k * PI / 3
            v.barre((-7.5 - 2.6 * math.cos(a), c * 6.9, 16 - 2.6 * math.sin(a)), (-7.5 + 2.6 * math.cos(a), c * 6.9, 16 + 2.6 * math.sin(a)), 0.36, BLEU_V, 0.6)
    for y in (-3.2, 0, 3.2):
        v.barre((-17.2, y, 8.6), (-17.2, y, 20.4), 0.3, FER, -0.2)
    v.boite(2.0, 4.4, -4.2, 4.2, 20.8, 24.0, ACIER, 0.2)                                   # le groupe froid
    face(v, 4.5, -3.2, 3.2, 21.5, 23.3, FONTE)
    return v


def semi(tour):
    """Le tracteur à cabine avancée et son conteneur de douze mètres."""
    v = T.Volume()
    roues(v, (22.5,), tour, 3.5)
    roues(v, (11.0, -15.5, -23.0), tour, 3.5, (11.0, -15.5, -23.0))
    v.boite(4, 26, -3.0, 3.0, 4.0, 5.8, FONTE, 0.4)
    v.boite(-28, 13, -2.6, 2.6, 6.0, 8.0, FONTE, 0.4)
    coque(v, 15.5, 27.2, 4.6, 6.3, lambda x: 23.2 - 1.2 * _nez(x, 23, 27.2) ** 2, [(4.6, 6.4, FONTE), (6.4, 12.4, BLANC), (12.4, 14.0, GRENAT), (14.0, 99, BLANC)], 0.16, 0.24)
    face(v, 27.6, -5.4, 5.4, 14.6, 20.6, recul=0.5)
    for c in (-1, 1):
        vitre(v, 20.4, 25.6, c * 6.45, 14.6, 19.8)
        v.barre((19.6, c * 6.45, 6), (19.6, c * 6.45, 20), 0.22, FONTE, 0.3)
        phare(v, 27.5, c * 4.6, 7.8, 1.0)
        v.boite(26.8, 27.6, c * 7.3 - 0.4, c * 7.3 + 0.4, 14.5, 18.5, FONTE, 0.6)
        v.boite(5, 9, c * 4.6 - 1.3, c * 4.6 + 1.3, 3.2, 6.8, ACIER, -0.2)
    v.boite(27.3, 28.0, -6.2, 6.2, 4.2, 6.2, FONTE, 0.6)
    caisse_longue(v, -28.5, 13.5, 6.6, 8.2, 23.0, VERT_E)
    return v


def _bus(tour, a, b, bas, haut_, filet, roues_x, n, z0, capot=False):
    v = T.Volume()
    roues(v, roues_x, tour, 3.5, (roues_x[-1],))
    top = lambda x: 23.0 - 2.4 * _nez(x, b - 5, b) ** 2 - 1.6 * _nez(-x, -a - 4, -a) ** 2
    demi = lambda x: 6.5 - 0.9 * _nez(x, b - 4, b) ** 2
    coque(v, a, b, z0, demi, top, [(z0, 4.9, FONTE), (4.9, 11.4, bas), (11.4, 12.4, filet), (12.4, 20.0, haut_), (20.0, 99, haut_)], 0.24, 0.36)
    pas = (b - a - 7.0) / n
    for c in (-1, 1):
        for i in range(n):
            x = a + 2.6 + i * pas
            vitre(v, x, x + pas - 0.9, c * 6.68, 13.4, 18.4)
        phare(v, b + 0.1, c * 3.9, 7.4, 1.1)
    face(v, b + 0.35, -5.0, -0.25, 13.0, 18.4, recul=0.8)
    face(v, b + 0.35, 0.25, 5.0, 13.0, 18.4, recul=0.8)
    v.boite(b - 0.1, b + 0.9, -5.8, 5.8, 3.6, 4.8, ACIER, 0.3)
    face(v, a - 0.2, -4.2, 4.2, 13.2, 18.0)
    return v, pas


def autobus(tour):
    """L'autobus à plate-forme des villes d'entre-deux-guerres, vert et crème, des réclames sur le toit."""
    v, pas = _bus(tour, -20, 19, VERT_E, CREME, LAITON, (12.5, -11.5), 8, 3.4)
    for c in (-1, 1):
        v.boite(14.6, 17.0, c * 6.55 - 0.1, c * 6.55 + 0.1, 4.6, 19.2, VERT_E, -0.8)      # la porte
    v.boite(14, 18.2, -3.4, 3.4, 20.6, 23.6, SOMBRE, 0.4)                                 # la girouette
    face(v, 18.3, -2.8, 2.8, 21.2, 23.0, BLANC)
    v.boite(-14, 10, -0.3, 0.3, 22.8, 25.2, GRENAT, 0.3)
    for x in (-12, -4, 4):
        v.surface(lambda u, w: (x + 5.4 * u, 0.4 + 0 * u, 23.4 + 1.2 * w), 24, 8, CREME)
        v.surface(lambda u, w: (x + 5.4 * u, -0.4 + 0 * u, 23.4 + 1.2 * w), 24, 8, CREME)
    return v


def autocar(tour):
    """L'autocar des campagnes : plus long, arrondi, les valises sanglées sur la galerie."""
    v, pas = _bus(tour, -23, 20, BLEU_V, CREME, GRENAT, (13.5, -12.5), 8, 3.4)
    for c in (-1, 1):
        v.boite(15.4, 18.0, c * 6.55 - 0.1, c * 6.55 + 0.1, 4.6, 19.2, BLEU_V, -0.8)
        v.barre((-18, c * 4.6, 25.2), (4, c * 4.6, 25.2), 0.3, FER, 0.7)
        for x in (-18, -10.5, -3, 4):
            v.barre((x, c * 4.6, 22.6), (x, c * 4.6, 25.2), 0.25, FER, 0.7)
    r = np.random.default_rng(3)
    x = -17.0
    while x < 1.5:
        l = r.uniform(3.0, 5.0)
        y = r.uniform(-1.2, 1.2)
        v.boite(x, x + l, y - 2.6, y + 2.6, 23.0, 23.0 + r.uniform(1.8, 3.2), (M.BOIS, GRENAT, M.BOIS_SOMBRE, JAUNE)[int(r.integers(4))], 0.2)
        x += l + 0.5
    return v


VEHICULES = {
    "electrique": (electrique, 48), "diesel": (diesel, 51), "rapide": (rapide, 57),
    "minerai": (tombereau(MINERAI, 7), 29), "wagon_pierre": (tombereau(PIERRE, 9), 29), "wagon_argile": (tombereau(ARGILE, 11), 29),
    "plat": (plat(), 38), "plat_bois": (plat("bois"), 38), "plat_acier": (plat("acier"), 38), "citerne": (citerne, 36), "bestiaux": (bestiaux, 34), "postal": (postal, 34),
    "voiture_acier": (voiture_acier, 51), "frigorifique": (frigorifique, 36), "conteneur": (conteneur, 52), "voiture_rapide": (voiture_rapide, 51),
    "camion_bache": (camion_bache, 34), "camion_benne": (camion_benne(), 34), "camion_benne_houille": (camion_benne(T.HOUILLE), 34), "camion_benne_minerai": (camion_benne(MINERAI), 34),
    "camion_benne_pierre": (camion_benne(PIERRE), 34), "camion_benne_argile": (camion_benne(ARGILE), 34), "camion_plateau": (camion_plateau(), 34), "camion_plateau_bois": (camion_plateau("bois"), 35),
    "camion_plateau_acier": (camion_plateau("acier"), 35), "camion_citerne": (camion_citerne, 34), "betaillere": (betaillere, 34), "camion_frigo": (camion_frigo, 34), "semi": (semi, 57),
    "autobus": (autobus, 40), "autocar": (autocar, 44),
}
SUR_ROUTE = [n for n in VEHICULES if n.startswith("camion") or n in ("betaillere", "semi", "autobus", "autocar")]
