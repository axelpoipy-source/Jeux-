"""Personnages vus de face et de dos (carte vue de dessus), moteur : outils/art_detail.py.

La vue de dessus montre le personnage en 3/4 : quand il monte vers le haut de l'écran on le voit
de dos, quand il descend on le voit de face ; de profil il garde les feuilles existantes
(PixelLab pour le héros, outils/etres.py pour la tribu). Ces feuilles-ci complètent les profils :
mêmes cadres de 64 x 64 pixels fins (32 x 32 unités), mêmes pieds au bas du cadre (y = 61), mêmes
rampes de couleurs, mêmes tenues (pagne, peaux, léger) et un style « héros » calqué sur la feuille
PixelLab (fourrure brun sombre, bandes molletières, cheveux longs).

Lignes de chaque feuille (voir LIGNES) : repos, marche, course, ramasser (action), cueillir,
cueillir en hauteur, frapper (abattre, miner, tailler), boire. Mesures en pixels fins.
"""
import math

from art_detail import Figure
from etres import _feuille, PEAU, CHEVEUX, FOURRURE, CUIR, ROUX, LIN

# rampes du héros, relevées sur sa feuille PixelLab (sprites/humain.png)
HEROS_PEAU = ["terre_1", "terre_2", "terre_3", "terre_4", "sable_2"]
HEROS_FOURRURE = ["nuit_1", "terre_1", "terre_1", "terre_2", "terre_3", "sable_1"]
HEROS_CHEVEUX = ["nuit_1", "nuit_1", "terre_1", "terre_2", "terre_3"]
HEROS_BANDES = ["nuit_1", "terre_1", "terre_2", "terre_3"]

# (nom, nombre d'images, images par seconde)
LIGNES = [("idle", 6, 4), ("marche", 8, 12), ("course", 8, 18), ("action", 6, 10), ("cueillir", 6, 10),
          ("cueillir_haut", 6, 10), ("frapper", 6, 10), ("boire", 6, 8)]


# ======================================================================== poses
# Une pose : pour chaque côté de l'écran (G, D) le pied (lever, avance) et la main (dx, dy par
# rapport à l'épaule, devant = la main passe devant le buste) ; bob (le corps descend), accroupi
# (0..1), tete (décalage vertical), cligne, cheveux (balancement).
def _base():
    return dict(piedG=(0.0, 0.0), piedD=(0.0, 0.0), mainG=(-1.5, 16.0, False), mainD=(1.5, 16.0, False),
                bob=0.0, accroupi=0.0, tete=0.0, cligne=False, cheveux=0.0, outil=False)


def _repos(i, n):
    p = _base()
    s = math.sin(2 * math.pi * i / n)
    p["bob"] = 0.4 + 0.4 * s
    p["mainG"] = (-1.5, 16.0 - 0.4 * s, False)
    p["mainD"] = (1.5, 16.0 - 0.4 * s, False)
    p["cligne"] = i == n - 2
    p["cheveux"] = 0.3 * s
    return p


def _marche(i, n, course=False):
    p = _base()
    f = 2 * math.pi * i / n
    lev, av = (4.0, 3.0) if course else (2.8, 2.0)
    for c, ph in (("G", f), ("D", f + math.pi)):
        p["pied" + c] = (lev * max(0.0, math.cos(ph)), av * math.sin(ph))
    if course:
        # bras pliés, mains à hauteur de poitrine, qui battent en sens contraire des jambes
        for c, ph, sx in (("G", f + math.pi, -1), ("D", f, 1)):
            s = math.sin(ph)
            p["main" + c] = (sx * (0.5 - 1.0 * max(0.0, s)), 11.0 - 2.6 * s, s > 0.3)
        p["bob"] = 1.4 * abs(math.sin(f)) - 0.6
        p["tete"] = 0.6
    else:
        for c, ph, sx in (("G", f + math.pi, -1), ("D", f, 1)):
            s = math.sin(ph)
            p["main" + c] = (sx * (1.5 - 1.2 * max(0.0, s)), 16.0 - 1.6 * s, False)
        p["bob"] = 0.8 * abs(math.sin(f))
    p["cheveux"] = 0.6 * math.sin(2 * f + 1)
    return p


def _ramasser(i, n):
    # s'accroupir, tendre les deux mains vers le sol devant soi, se relever
    k = [0.2, 0.55, 0.9, 1.0, 0.65, 0.3][i % 6]
    p = _base()
    p["accroupi"] = k
    p["mainG"] = (-1.5 + 4.5 * k, 16.0 + 3.0 * k, k > 0.5)
    p["mainD"] = (1.5 - 4.0 * k, 16.0 + 4.0 * k, k > 0.5)
    p["tete"] = 1.2 * k
    p["cheveux"] = 0.5 * k
    return p


def _cueillir(i, n):
    # les mains vont et viennent devant la poitrine, l'une après l'autre
    p = _base()
    f = 2 * math.pi * i / n
    a, b = max(0.0, math.sin(f)), max(0.0, -math.sin(f))
    p["mainG"] = (3.0 + 2.0 * a, 9.0 - 3.0 * a, True)
    p["mainD"] = (-3.0 - 2.0 * b, 9.0 - 3.0 * b, True)
    p["bob"] = 0.3
    p["cheveux"] = 0.2 * math.sin(f)
    return p


def _cueillir_haut(i, n):
    # bras levés, sur la pointe des pieds, une main puis l'autre qui tire une branche
    p = _base()
    f = 2 * math.pi * i / n
    a, b = max(0.0, math.sin(f)), max(0.0, -math.sin(f))
    p["mainG"] = (-1.0 + 1.5 * a, -12.0 - 2.5 * a + 4.0 * b, False)
    p["mainD"] = (1.0 - 1.5 * b, -12.0 - 2.5 * b + 4.0 * a, False)
    p["bob"] = -1.0
    p["tete"] = -0.8
    return p


def _frapper(i, n):
    # l'outil monte au-dessus de la tête à deux mains, puis s'abat devant soi
    k = [0.4, 0.85, 1.0, 0.3, -0.4, -0.1][i % 6]
    p = _base()
    if k > 0:
        y = 8.0 - 22.0 * k
        p["mainG"] = (4.5, y, False)
        p["mainD"] = (-4.5, y, False)
    else:
        y = 12.0 - 8.0 * k
        p["mainG"] = (5.0, y, True)
        p["mainD"] = (-4.0, y, True)
    p["bob"] = 1.2 if k < 0 else 0.0
    p["accroupi"] = 0.25 if k < 0 else 0.0
    p["tete"] = 0.8 if k < 0 else -0.4 * k
    p["outil"] = True
    p["cheveux"] = -0.4 * k
    return p


def _boire(i, n):
    # à genoux au bord de l'eau, les mains en coupe qui montent à la bouche
    k = [0.0, 0.4, 1.0, 1.0, 0.6, 0.1][i % 6]
    p = _base()
    p["accroupi"] = 1.0
    p["mainG"] = (5.5 - 1.5 * k, 19.0 - 15.0 * k, True)
    p["mainD"] = (-5.5 + 1.5 * k, 19.0 - 15.0 * k, True)
    p["tete"] = 1.5 - 1.0 * k
    return p


POSES = {"idle": _repos, "marche": _marche, "course": lambda i, n: _marche(i, n, True), "action": _ramasser,
         "cueillir": _cueillir, "cueillir_haut": _cueillir_haut, "frapper": _frapper, "boire": _boire}


# ======================================================================== dessin
def humain(P, vue="face", tenue="peaux", sexe="homme", enfant=False, cheveux=CHEVEUX, peau=PEAU, graine=1):
    """Feuille d'un personnage vu de face (vue="face") ou de dos (vue="dos").
    tenue : "pagne", "peaux", "leger" (voir outils/etres.py) ou "heros" (style de la feuille PixelLab)."""
    if tenue == "heros":
        peau, cheveux = HEROS_PEAU, HEROS_CHEVEUX
    lignes = []
    for nom, n, _fps in LIGNES:
        lignes.append([_image(P, vue, POSES[nom](i, n), tenue, sexe, enfant, cheveux, peau, graine) for i in range(n)])
    return _feuille(lignes, 64, 64)


def _image(P, vue, p, tenue, sexe, enfant, R_CHEV, R_PEAU, graine):
    W = H = 64
    sol = 61.0
    face = vue == "face"
    e = 0.72 if enfant else 1.0
    heros = tenue == "heros"
    fig = Figure(P, W, H)
    cx = 32.0
    jambe_l = 24.0 * e
    acc = p["accroupi"]
    hy = sol - 2.0 - jambe_l + p["bob"] + acc * 9.0 * e      # hanches
    sy = hy - 15.0 * e                                          # épaules
    rt = 5.6 if not enfant else 5.2
    tx, ty = cx, sy - 3.0 * e - rt + 1.4 + p["tete"]            # centre de la tête
    larg = 5.6 * e                                              # demi-carrure
    R_JAMBE = ROUX if tenue == "peaux" else R_PEAU
    R_HABIT = HEROS_FOURRURE if heros else FOURRURE

    # ---------------------------------------------------------------- cheveux dans le dos (face)
    long = (10.0 if sexe == "femme" else 7.0) * (0.6 if enfant else 1.0)
    if heros:
        long = 9.0
    vent = p["cheveux"]
    if face and tenue != "leger":
        dos = [(tx - rt + 0.4, ty - 1.0), (tx + rt - 0.4, ty - 1.0), (tx + rt + 0.6 + vent * 0.4, ty + long),
               (tx - rt - 0.6 + vent * 0.4, ty + long)]
        fig.ajoute(fig.masque_lisse(dos, 4), R_CHEV, 1, 0.5, "cheveux_dos", texture="cheveux", ancre=(tx, ty), graine=graine)

    # ---------------------------------------------------------------- jambes
    def jambe(c):
        sx = -1 if c == "G" else 1
        lever, avance = p["pied" + c]
        hanche = (cx + sx * 2.9 * e, hy + 1.0)
        # de face le pied qui avance descend vers le spectateur ; de dos il monte
        py = sol - 2.0 - lever + (avance if face else -avance) * 0.8
        px = cx + sx * (3.7 * e + 2.5 * acc)
        genou = ((hanche[0] + px) / 2 + sx * (0.4 + 3.0 * acc), (hanche[1] + py) / 2 - 0.6 * lever - 2.0 * acc)
        z = 3 + (0.5 if (avance > 0) == face else 0) + (0.05 if c == "D" else 0)
        fig.ajoute(fig.masque_membre([hanche, genou], [2.5 * e + 0.2, 1.9 * e + 0.2]), R_JAMBE, 3, z, "jambe" + c, ancre=hanche)
        fig.ajoute(fig.masque_membre([genou, (px, py - 1.0)], [1.9 * e + 0.2, 1.4 * e + 0.2]), R_JAMBE, 3, z + 0.1, "jambe" + c,
                   ancre=genou)
        # pied : de face les orteils pointent vers le bas de l'écran, de dos on voit le talon
        if tenue == "peaux":
            fig.ajoute(fig.masque_membre([(px, py - 3.5), (px + sx * 0.3, py)], [2.2 * e, 2.0 * e]), FOURRURE, 3, z + 0.3,
                       "botte" + c, texture="poil_court", ancre=(px, py), graine=graine)
            for k in (0.3, 0.6):
                y = genou[1] + (py - 4 - genou[1]) * k
                fig.trait((px - 1.8 * e, y), (px + 1.8 * e, y + 0.6), ROUX[2])
        else:
            fig.ajoute(fig.masque_ellipse(px + sx * 0.4, py - 0.2, 1.9 * e + 0.2, 1.4), R_PEAU, 3, z + 0.3, "pied" + c,
                       ancre=(px, py))
            if heros:
                # bandes molletières sombres sur le tibia
                fig.ajoute(fig.masque_membre([(px, py - 9.0 * e), (px, py - 2.5)], [1.9 * e, 1.6 * e]), HEROS_BANDES, 2, z + 0.2,
                           "bandes" + c, ancre=(px, py))
                for k in range(3):
                    y = py - 8.0 * e + k * 2.2
                    fig.trait((px - 1.8, y), (px + 1.8, y + 0.8), HEROS_BANDES[0])
            elif tenue == "leger":
                fig.trait((px - 1.6, py - 1.4), (px + 1.6, py - 1.4), CUIR[1])
    jambe("G")
    jambe("D")

    # ---------------------------------------------------------------- buste
    torse = [(cx - larg, sy + 1.0), (cx + larg, sy + 1.0), (cx + larg - 0.8 * e, sy + 7.0 * e), (cx + 5.0 * e, hy + 1.0),
             (cx - 5.0 * e, hy + 1.0), (cx - larg + 0.8 * e, sy + 7.0 * e)]
    fig.ajoute(fig.masque_lisse(torse, 4), R_PEAU, 3, 5, "corps", ancre=(cx, hy))
    if tenue == "pagne" and face:
        # nombril, pectoraux
        fig.pixel(cx, hy - 4.0 * e, R_PEAU[1])
        if not enfant and sexe == "homme":
            fig.trait((cx - 3.5, sy + 5.5), (cx - 1.0, sy + 6.0), R_PEAU[2])
            fig.trait((cx + 1.0, sy + 6.0), (cx + 3.5, sy + 5.5), R_PEAU[2])
    elif tenue == "pagne" and not face:
        fig.trait((cx, sy + 3.0), (cx, hy - 2.0), R_PEAU[2])          # colonne
    ourlet_bas = hy

    # ---------------------------------------------------------------- vêtements
    if tenue in ("peaux", "heros"):
        ourlet = (8.5 if heros else 9.0) * e
        ourlet_bas = hy + ourlet
        tun = [(cx - larg - 0.8, sy + 0.4), (cx + larg + 0.8, sy + 0.4), (cx + larg + 0.2, sy + 7.0 * e),
               (cx + 6.0 * e, hy + 1.0), (cx + 6.6 * e, hy + ourlet), (cx + 3.0 * e, hy + ourlet + 1.4),
               (cx, hy + ourlet - 0.2), (cx - 3.0 * e, hy + ourlet + 1.2), (cx - 6.6 * e, hy + ourlet),
               (cx - 6.0 * e, hy + 1.0), (cx - larg - 0.2, sy + 7.0 * e)]
        fig.ajoute(fig.masque_lisse(tun, 4), R_HABIT, 2, 8, "tunique", texture="pelage", ancre=(cx, hy),
                   graine=graine)
        for k in range(-6, 7, 2):                                     # franges de l'ourlet
            x = cx + k * e
            y = hy + ourlet + (0.9 if k % 4 else 0.2)
            fig.trait((x, y), (x + 0.3, y + 1.5), R_HABIT[3 if heros else 4])
        if heros:
            # bandoulière de cuir sombre, d'une épaule à la hanche opposée
            a, b = ((cx + larg - 1.0, sy + 0.5), (cx - 4.5 * e, hy + 0.5)) if face else ((cx - larg + 1.0, sy + 0.5), (cx + 4.5 * e, hy + 0.5))
            fig.ajoute(fig.masque_membre([a, b], [1.0, 1.0]), HEROS_BANDES, 1, 9, "sangle", plat=True)
            fig.trait((cx - 5.5 * e, hy - 0.5), (cx + 5.5 * e, hy - 0.5), HEROS_BANDES[0])
        else:
            fig.ajoute(fig.masque_membre([(cx - 5.6 * e, hy - 1.0), (cx + 5.6 * e, hy - 1.0)], [1.1, 1.1]), CUIR, 2, 9, "ceinture",
                       plat=True)
            if face:
                fig.pixel(cx + 1.0, hy + 0.5, CUIR[1])
                fig.pixel(cx + 1.0, hy + 1.5, CUIR[1])
                for k in range(3):                                    # coutures d'os au col
                    fig.pixel(cx - 2.0 + k * 2.0, sy + 1.5 + (k % 2), "ciel_4" if k % 2 == 0 else FOURRURE[4])
    elif tenue == "leger":
        ourlet = 13.0 * e
        ourlet_bas = hy + ourlet
        tun = [(cx - larg - 0.6, sy + 0.4), (cx + larg + 0.6, sy + 0.4), (cx + larg + 0.2, sy + 7.0 * e),
               (cx + 6.0 * e, hy + 1.0), (cx + 7.0 * e, hy + ourlet), (cx - 7.0 * e, hy + ourlet), (cx - 6.0 * e, hy + 1.0),
               (cx - larg - 0.2, sy + 7.0 * e)]
        fig.ajoute(fig.masque_lisse(tun, 4), LIN, 3, 8, "tunique", texture="cuir", ancre=(cx, hy), graine=graine)
        for k in (-4, 0, 4):
            fig.trait((cx + k * e, hy + 2), (cx + k * 1.25 * e, hy + ourlet - 1), LIN[2])
        fig.ajoute(fig.masque_membre([(cx - 5.4 * e, hy - 1.0), (cx + 5.4 * e, hy - 1.0)], [0.8, 0.8]), CUIR, 2, 9, "ceinture",
                   plat=True)
        if face:
            fig.trait((cx - 1.5, sy + 1.0), (cx, sy + 3.5), LIN[1])          # encolure lacée
            fig.trait((cx + 1.5, sy + 1.0), (cx, sy + 3.5), LIN[1])
    else:
        pag = [(cx - 5.4 * e, hy - 1.5), (cx + 5.4 * e, hy - 1.5), (cx + 4.6 * e, hy + 3.0 * e), (cx + 1.6 * e, hy + 5.6 * e),
               (cx - 1.6 * e, hy + 5.6 * e), (cx - 4.6 * e, hy + 3.0 * e)]
        fig.ajoute(fig.masque_lisse(pag, 3), CUIR, 3, 8, "pagne", texture="cuir", ancre=(cx, hy))
        fig.ajoute(fig.masque_membre([(cx - 5.4 * e, hy - 1.5), (cx + 5.4 * e, hy - 1.5)], [0.9, 0.9]), CHEVEUX, 2, 9, "ceinture",
                   plat=True)
        if sexe == "femme":
            ban = [(cx - larg + 0.2, sy + 3.0), (cx + larg - 0.2, sy + 3.0), (cx + larg - 0.6, sy + 7.5), (cx - larg + 0.6, sy + 7.5)]
            fig.ajoute(fig.masque_lisse(ban, 3), CUIR, 3, 8, "bandeau", texture="cuir", ancre=(cx, hy))

    # ---------------------------------------------------------------- bras
    def bras(c):
        sx = -1 if c == "G" else 1
        dx, dy, devant = p["main" + c]
        epaule = (cx + sx * (larg - 0.6), sy + 1.6)
        main = (epaule[0] + sx * dx * e, epaule[1] + dy * e)
        # coude : à mi-chemin, poussé vers l'extérieur
        mx, my = (epaule[0] + main[0]) / 2, (epaule[1] + main[1]) / 2
        coude = (mx + sx * (1.0 + (2.0 if dy < 10 else 0.0)), my + (0.8 if dy < 0 else 0.0))
        # bras levé ou devant : par-dessus le buste ; de dos, une main devant passe derrière le corps
        if devant:
            z = 12 if face else 4
        else:
            z = 10
        fig.ajoute(fig.masque_membre([epaule, coude], [2.0 * e + 0.3, 1.7 * e + 0.3]), R_PEAU, 3, z, "bras" + c, ancre=epaule)
        fig.ajoute(fig.masque_membre([coude, main], [1.7 * e + 0.3, 1.3 * e + 0.3]), R_PEAU, 3, z + 0.1, "bras" + c, ancre=coude)
        fig.ajoute(fig.masque_ellipse(main[0], main[1] + 0.5, 1.6 * e + 0.2, 1.6 * e + 0.2), R_PEAU, 3, z + 0.2, "bras" + c,
                   ancre=main)
        if tenue == "peaux" or heros:
            m1 = (epaule[0] + (coude[0] - epaule[0]) * 0.5, epaule[1] + (coude[1] - epaule[1]) * 0.5)
            fig.ajoute(fig.masque_membre([(epaule[0], epaule[1] - 0.4), m1], [2.9 * e + 0.3, 2.5 * e + 0.3]), R_HABIT,
                       2, z + 0.3, "manche" + c, texture="pelage", ancre=epaule, graine=graine + 3)
            if not heros:
                poignet = (coude[0] + (main[0] - coude[0]) * 0.65, coude[1] + (main[1] - coude[1]) * 0.65)
                fig.ajoute(fig.masque_membre([poignet, poignet], [1.6, 1.6]), CUIR, 3, z + 0.25, "bras" + c, plat=True)
        elif tenue == "leger":
            poignet = (coude[0] + (main[0] - coude[0]) * 0.75, coude[1] + (main[1] - coude[1]) * 0.75)
            fig.ajoute(fig.masque_membre([(epaule[0], epaule[1] - 0.4), coude, poignet], [2.6 * e + 0.3, 2.3 * e + 0.3, 2.0 * e + 0.3]),
                       LIN, 2, z + 0.3, "manche" + c, texture="cuir", ancre=epaule, graine=graine + 3)
        return main, z
    mainG, zG = bras("G")
    mainD, zD = bras("D")
    if p["outil"]:
        # galet ou hachereau tenu à deux mains (le geste vaut pour abattre, miner, tailler)
        ox, oy = (mainG[0] + mainD[0]) / 2, min(mainG[1], mainD[1]) - 1.5
        fig.ajoute(fig.masque_ellipse(ox, oy, 2.6, 2.0), ["nuit_1", "pierre_1", "pierre_2", "gris_4", "gris_5"], 2,
                   max(zG, zD) + 0.5, "outil", ancre=(ox, oy))

    # ---------------------------------------------------------------- cou et tête
    fig.ajoute(fig.masque_membre([(cx, sy + 1.5), (tx, ty + rt - 0.5)], [2.3 * e + 0.2, 2.0 * e + 0.3]), R_PEAU, 3, 10.5, "tete",
               ancre=(tx, ty))
    fig.ajoute(fig.masque_ellipse(tx, ty, rt - 0.4, rt + 0.3), R_PEAU, 3, 11, "tete", ancre=(tx, ty))
    # oreilles
    for sx in (-1, 1):
        fig.ajoute(fig.masque_ellipse(tx + sx * (rt - 0.4), ty + 0.8, 1.2, 1.7), R_PEAU, 2, 10.8, "oreille", ancre=(tx, ty))
    if face:
        ey = ty + 0.4
        for sx in (-1, 1):
            ex = tx + sx * 2.2
            if p["cligne"]:
                fig.trait((ex - 0.8, ey + 0.5), (ex + 0.8, ey + 0.5), R_PEAU[1])
            else:
                fig.pixel(ex - sx * 0.5, ey, "ciel_4")
                fig.pixel(ex + sx * 0.5, ey, "nuit_1")
                fig.pixel(ex + sx * 0.5, ey + 1, "nuit_1")
            fig.trait((ex - 1.3, ey - 1.6), (ex + 1.3, ey - 1.6 - sx * 0.2), R_CHEV[2] if not enfant else R_PEAU[1])
        fig.pixel(tx, ey + 2.0, R_PEAU[1])                            # nez
        fig.pixel(tx - 1.0, ey + 2.4, R_PEAU[2])
        fig.pixel(tx + 1.4, ey + 1.0, R_PEAU[4])                      # pommette éclairée
        fig.trait((tx - 1.2, ey + 3.8), (tx + 1.2, ey + 3.8), R_PEAU[1])  # bouche
        if sexe == "homme" and not enfant and not heros and tenue != "leger":
            barbe = [(tx - rt + 0.6, ty + 1.8), (tx + rt - 0.6, ty + 1.8), (tx + rt - 1.2, ty + 4.6), (tx + 1.5, ty + rt + 1.6),
                     (tx - 1.5, ty + rt + 1.6), (tx - rt + 1.2, ty + 4.6)]
            fig.ajoute(fig.masque_lisse(barbe, 3), R_CHEV, 2, 12, "barbe", texture="cheveux", ancre=(tx, ty), graine=graine)
            fig.trait((tx - 1.2, ey + 3.6), (tx + 1.2, ey + 3.6), R_PEAU[1])
        # chevelure : calotte et mèches qui encadrent le visage jusqu'aux épaules
        chev = [(tx - rt - 0.6, ty + 0.5), (tx - rt + 0.2, ty - rt + 0.6), (tx, ty - rt - 1.2), (tx + rt - 0.2, ty - rt + 0.6),
                (tx + rt + 0.6, ty + 0.5), (tx + rt + 0.2, ty - 1.0), (tx + 1.0, ty - rt + 2.4), (tx - 1.5, ty - rt + 2.0),
                (tx - rt - 0.2, ty - 1.0)]
        if tenue != "leger":
            fig.ajoute(fig.masque_lisse(chev, 4), R_CHEV, 2, 13, "cheveux", texture="cheveux", ancre=(tx, ty), graine=graine)
            for sx in (-1, 1):
                meche = [(tx + sx * (rt - 0.6), ty - 1.5), (tx + sx * (rt + 0.8), ty), (tx + sx * (rt + 0.8 + vent * 0.3), ty + long * 0.7),
                         (tx + sx * (rt - 0.2), ty + long * 0.55), (tx + sx * (rt - 1.0), ty + 1.5)]
                fig.ajoute(fig.masque_lisse(meche, 3), R_CHEV, 2, 12.5, "cheveux", texture="cheveux", ancre=(tx, ty), graine=graine)
    else:
        # de dos : la chevelure couvre la tête et tombe sur le haut du dos
        chev = [(tx - rt - 0.6, ty + 0.5), (tx - rt + 0.2, ty - rt + 0.4), (tx, ty - rt - 1.2), (tx + rt - 0.2, ty - rt + 0.4),
                (tx + rt + 0.6, ty + 0.5), (tx + rt + 1.0 + vent * 0.4, ty + long), (tx + 2.0, ty + long + 1.2),
                (tx - 2.0, ty + long + 0.8), (tx - rt - 1.0 + vent * 0.4, ty + long)]
        if tenue != "leger":
            fig.ajoute(fig.masque_lisse(chev, 4), R_CHEV, 2, 13, "cheveux", texture="cheveux", ancre=(tx, ty), graine=graine)
            for j in range(-2, 3):
                fig.trait((tx + j * 1.6, ty - rt + 1.0), (tx + j * 1.9 + vent * 0.3, ty + long - 1.0), R_CHEV[1 if j % 2 else 3])
            if sexe == "femme" and not heros:
                fig.pixel(tx - 0.5, ty + long * 0.7, CUIR[3])                # lien de la tresse
                fig.pixel(tx + 0.5, ty + long * 0.7, CUIR[3])
    if tenue == "leger":
        # couvre-chef de cuir clair : encadre le visage, couvre la nuque
        if face:
            coiffe = [(tx - rt - 1.0, ty + 3.5), (tx - rt - 0.4, ty - rt + 0.2), (tx, ty - rt - 1.6), (tx + rt + 0.4, ty - rt + 0.2),
                      (tx + rt + 1.0, ty + 3.5), (tx + rt - 0.2, ty + 3.0), (tx + rt - 0.6, ty - 1.4), (tx, ty - rt + 1.6),
                      (tx - rt + 0.6, ty - 1.4), (tx - rt + 0.2, ty + 3.0)]
        else:
            coiffe = [(tx - rt - 1.0, ty + 3.5), (tx - rt - 0.4, ty - rt + 0.2), (tx, ty - rt - 1.6), (tx + rt + 0.4, ty - rt + 0.2),
                      (tx + rt + 1.0, ty + 3.5), (tx + rt + 1.4 + vent * 0.4, ty + 7.0), (tx - rt - 1.4 + vent * 0.4, ty + 7.0)]
        fig.ajoute(fig.masque_lisse(coiffe, 4), LIN, 3, 13.5, "coiffe", texture="cuir", ancre=(tx, ty), graine=graine)
        fig.trait((tx - rt, ty - 1.0), (tx + rt, ty - 1.0), CUIR[2])
    return fig.rendu()
