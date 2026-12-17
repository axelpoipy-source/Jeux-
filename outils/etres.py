"""Personnages et animaux détaillés (moteur : outils/art_detail.py).

Chaque fonction rend une feuille d'animation : une ligne par état (repos, marche…), une colonne
par image, tous les cadres de même taille. Le personnage et les animaux sont tournés vers la droite
(le jeu retourne l'image pour aller à gauche). Mesures en pixels fins, 1 m = 32 px.
"""
import math

from PIL import Image

from art_detail import Figure, pt, lisse01

# Rampes de matière (du sombre au clair), toutes tirées de la palette de l'âge.
PEAU = ["peau_1", "peau_2", "peau_3", "peau_4", "peau_5"]
CHEVEUX = ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2"]
FOURRURE = ["brun_1", "terre_1", "terre_2", "terre_3", "terre_4", "sable_3"]
CUIR = ["brun_1", "brun_2", "terre_1", "terre_2", "terre_3"]
ROUX = ["brun_1", "roux_1", "roux_2", "roux_3", "roux_4", "roux_5"]
CREME = ["roux_3", "roux_4", "roux_5", "sable_3", "ciel_4"]
BOIS_CERF = ["brun_2", "terre_2", "terre_3", "terre_4", "sable_3", "ciel_4"]
GRIS = ["nuit_1", "gris_1", "gris_2", "gris_3", "gris_4", "gris_5", "ciel_4"]
GRIS_CLAIR = ["gris_2", "gris_3", "gris_4", "gris_5", "ciel_4"]
PLUME = ["brun_1", "brun_2", "roux_1", "roux_2", "roux_3", "roux_4", "roux_5"]
SABOT = ["nuit_1", "nuit_2", "brun_1", "brun_2"]
NOIR = ["nuit_1", "nuit_1", "nuit_2", "gris_1"]
BEC = ["gris_1", "gris_2", "sable_1", "sable_2", "sable_3"]
PEAU_CLAIRE = ["peau_2", "peau_3", "peau_4", "peau_5", "ciel_4"]
CHEVEUX_ROUX = ["nuit_1", "brun_1", "roux_1", "roux_2", "roux_3"]
CHEVEUX_GRIS = ["nuit_1", "gris_1", "gris_2", "gris_3", "gris_4"]
LIN = ["roux_2", "roux_4", "sable_1", "sable_2", "sable_3", "ciel_4"]


def _feuille(cadres, w, h):
    lignes = len(cadres)
    cols = max(len(l) for l in cadres)
    f = Image.new("RGBA", (w * cols, h * lignes), (0, 0, 0, 0))
    for li, l in enumerate(cadres):
        for co, im in enumerate(l):
            f.paste(im, (co * w, li * h))
    f.info["fine"] = True
    return f


# ======================================================================== humain
def _pose_marche(i, n):
    f = 2 * math.pi * i / n
    pose = {}
    for cote, dec in (("A", 0.0), ("B", math.pi)):
        ph = f + dec
        a = 0.44 * math.sin(ph)
        balance = max(0.0, math.cos(ph))                       # jambe qui revient vers l'avant
        genou = 0.1 + 0.85 * max(0.0, math.cos(ph - 0.35)) ** 1.8 + 0.1 * max(0.0, math.sin(ph - 0.6)) * (1 - balance)
        pied = -0.35 * max(0.0, -math.sin(ph) - 0.6) * 2.5 if balance < 0.2 else 0.2 * balance
        pose["cuisse" + cote] = a
        pose["genou" + cote] = genou
        pose["pied" + cote] = pied
        s = -0.4 * math.sin(ph)
        pose["epaule" + cote] = s
        pose["coude" + cote] = 0.12 + 0.3 * max(0.0, s / 0.4)
    pose["penche"] = 0.08
    pose["souffle"] = 0.0
    pose["tete"] = 0.03 * math.sin(2 * f)
    pose["cligne"] = False
    pose["cheveux"] = 0.6 + 0.4 * math.sin(2 * f + 1)
    return pose


def _pose_repos(i, n):
    f = 2 * math.pi * i / n
    s = math.sin(f)
    return dict(cuisseA=0.10, genouA=0.12, piedA=0.0, cuisseB=-0.08, genouB=0.06, piedB=0.0,
                epauleA=0.06 + 0.02 * s, coudeA=0.18, epauleB=-0.05 + 0.02 * s, coudeB=0.22,
                penche=0.02, souffle=0.5 + 0.5 * s, tete=0.02 * s, cligne=(i == n - 2),
                cheveux=0.2 * s)


def _pose_action(i, n):
    # se pencher, tendre le bras, frapper ou cueillir, se relever
    k = [0.15, 0.45, 0.8, 0.95, 0.6, 0.25][i % 6]
    return dict(cuisseA=0.35 * k + 0.05, genouA=0.55 * k + 0.1, piedA=0.0, cuisseB=-0.15, genouB=0.4 * k + 0.05, piedB=0.0,
                epauleA=0.35 + 0.9 * k, coudeA=0.6 - 0.4 * k, epauleB=0.25 + 0.6 * k, coudeB=0.5,
                penche=0.12 + 0.55 * k, souffle=0.0, tete=-0.15 * k, cligne=False, cheveux=0.5 * k)


def humain(P, tenue="peaux", sexe="homme", enfant=False, cheveux=CHEVEUX, peau=PEAU, graine=1):
    """Feuille du personnage, cadres de 64 x 64 pixels fins (32 x 32 unités).
    Ligne 0 : repos (6 images). Ligne 1 : marche (8 images). Ligne 2 : action (6 images).
    tenue : "pagne" (sans vêtement), "peaux" (vêtement chaud : fourrure cousue, guêtres, bottes)
    ou "leger" (vêtement léger : cuir fin ample et clair, manches longues, couvre-chef, sandales)."""
    W = H = 64
    lignes = []
    for gen, n in ((_pose_repos, 6), (_pose_marche, 8), (_pose_action, 6)):
        lignes.append([_humain_image(P, gen(i, n), tenue, sexe, enfant, cheveux, peau, graine) for i in range(n)])
    return _feuille(lignes, W, H)


def _humain_image(P, p, tenue, sexe, enfant, R_CHEV, R_PEAU, graine):
    W = H = 64
    sol = 61
    e = 0.72 if enfant else 1.0
    cuisse, tibia, pied_l = 12.0 * e, 12.0 * e, 5.5 * e
    buste = 15.0 * e
    bras_l, avbras_l = 10.0 * e, 8.5 * e
    rt = 5.8 if not enfant else 5.4
    fig = Figure(P, W, H)

    def jambes(hy):
        res = {}
        for c in "AB":
            hanche = (31.0, hy)
            genou = pt(hanche, p["cuisse" + c], cuisse)
            cheville = pt(genou, p["cuisse" + c] - p["genou" + c], tibia)
            res[c] = (hanche, genou, cheville)
        return res

    hy = 30.0
    js = jambes(hy)
    bas = max(j[2][1] for j in js.values())
    hy += (sol - 2.0) - bas
    js = jambes(hy)
    hanche = (31.0, hy)
    epaule = pt(hanche, math.pi - p["penche"], buste)
    epaule = (epaule[0], epaule[1] - p["souffle"] * 0.6)
    cou = pt(epaule, math.pi - p["penche"] * 1.2 - p["tete"], 3.0 * e)
    tete = (cou[0] + 1.0, cou[1] - rt + 1.6)

    def jambe(c, loin):
        h, g, ch = js[c]
        z = 2 if loin else 6
        base = 2 if loin else 3
        rj = ROUX if tenue == "peaux" else R_PEAU
        bj = base
        fig.ajoute(fig.masque_membre([h, g], [3.1 * e + 0.3, 2.2 * e + 0.3]), rj, bj, z, "jambe" + c, ancre=h)
        fig.ajoute(fig.masque_membre([g, ch], [2.2 * e + 0.2, 1.5 * e + 0.2]), rj, bj, z + 0.1, "jambe" + c, ancre=g)
        # mollet galbé
        mol = pt(g, p["cuisse" + c] - p["genou" + c], tibia * 0.35)
        fig.ajoute(fig.masque_ellipse(mol[0] - 1.0, mol[1], 1.9 * e + 0.3, 3.2 * e), rj, bj, z + 0.05, "jambe" + c, ancre=g)
        # pied : talon sous la cheville, orteils devant
        ang = p["pied" + c]
        talon = (ch[0] - 1.5, ch[1] + 1.2)
        bout = (talon[0] + math.cos(ang) * pied_l, talon[1] - math.sin(ang) * pied_l)
        if tenue == "peaux":
            fig.ajoute(fig.masque_membre([(ch[0] - 0.3, ch[1] - 2.0), talon, bout], [1.9, 1.6, 1.2]), FOURRURE, base, z + 0.3,
                       "botte" + c, texture="poil_court", ancre=ch, graine=graine)
            # guêtres de cuir lacées sur le tibia
            for k in (0.25, 0.5, 0.75):
                x = g[0] + (ch[0] - g[0]) * k
                y = g[1] + (ch[1] - g[1]) * k
                fig.trait((x - 1.5 * e, y - 0.5), (x + 1.2 * e, y + 0.5), ROUX[1 if loin else 2])
        else:
            fig.ajoute(fig.masque_membre([talon, bout], [1.7, 1.2]), R_PEAU, base, z + 0.3, "pied" + c, ancre=ch)
            if tenue == "leger":
                fig.trait((talon[0], talon[1] + 0.8), (bout[0], bout[1] + 0.8), CUIR[1])
                fig.trait((ch[0] - 0.5, ch[1] - 0.5), (ch[0] + 1.5, ch[1] + 0.8), CUIR[2])

    def bras(c, loin):
        z = 1 if loin else 12
        base = 2 if loin else 3
        s = p["epaule" + c] + p["penche"] * 0.6
        coude = pt(epaule, s, bras_l)
        main = pt(coude, s + p["coude" + c], avbras_l)
        fig.ajoute(fig.masque_membre([epaule, coude], [2.0 * e + 0.3, 1.6 * e + 0.3]), R_PEAU, base, z, "bras" + c, ancre=epaule)
        fig.ajoute(fig.masque_membre([coude, main], [1.6 * e + 0.3, 1.2 * e + 0.2]), R_PEAU, base, z + 0.1, "bras" + c, ancre=coude)
        doigt = pt(main, s + p["coude" + c] + 0.3, 2.2)
        fig.ajoute(fig.masque_membre([main, doigt], [1.4, 0.9]), R_PEAU, base, z + 0.2, "bras" + c, ancre=main)
        if tenue == "peaux":
            # manche courte de fourrure, bracelet de cuir au poignet
            m1 = pt(epaule, s, bras_l * 0.45)
            fig.ajoute(fig.masque_membre([(epaule[0], epaule[1] - 0.5), m1], [2.8 * e + 0.3, 2.4 * e + 0.3]), FOURRURE, base - 1, z + 0.3,
                       "manche" + c, texture="pelage", ancre=epaule, graine=graine + 3)
            poignet = pt(coude, s + p["coude" + c], avbras_l * 0.72)
            fig.ajoute(fig.masque_membre([pt(coude, s + p["coude" + c], avbras_l * 0.55), poignet], [1.6, 1.4]), CUIR, 2 if loin else 3,
                       z + 0.25, "bras" + c, plat=True)
        elif tenue == "leger":
            # manche ample jusqu'au poignet
            poignet = pt(coude, s + p["coude" + c], avbras_l * 0.8)
            fig.ajoute(fig.masque_membre([(epaule[0], epaule[1] - 0.5), coude, poignet], [2.6 * e + 0.3, 2.2 * e + 0.3, 2.0 * e + 0.3]),
                       LIN, base - 1, z + 0.3, "manche" + c, texture="cuir", ancre=epaule, graine=graine + 3)

    bras("B", True)
    jambe("B", True)

    # buste : dos, poitrine, ventre
    perp = (math.cos(p["penche"]), math.sin(p["penche"]))  # vers l'avant du buste
    def bp(t, avant):
        x = hanche[0] + (epaule[0] - hanche[0]) * t + perp[0] * avant
        y = hanche[1] + (epaule[1] - hanche[1]) * t + perp[1] * avant
        return (x, y)
    poitrine = 4.0 if sexe == "homme" else 3.8
    corps = [bp(1.05, -3.0 * e), bp(1.08, 0.5 * e), bp(0.85, poitrine * e), bp(0.6, poitrine * e - 0.4),
             bp(0.35, 3.2 * e), bp(0.05, 3.6 * e), bp(-0.12, 1.8 * e), bp(-0.1, -3.6 * e), bp(0.3, -3.0 * e), bp(0.7, -3.3 * e)]
    fig.ajoute(fig.masque_lisse(corps), R_PEAU, 3, 4, "corps", ancre=hanche)

    jambe("A", False)

    if tenue == "peaux":
        # tunique de fourrure : épaules au milieu des cuisses, ourlet en pointes
        ourlet = 9.0 * e
        tun = [bp(1.08, -3.6 * e), bp(1.12, 1.2 * e), bp(0.85, poitrine * e + 1.0), bp(0.45, 4.0 * e),
               bp(0.0, 4.6 * e), (hanche[0] + 5.2 * e, hanche[1] + ourlet), (hanche[0] + 2.0, hanche[1] + ourlet + 1.5),
               (hanche[0] - 1.5, hanche[1] + ourlet), (hanche[0] - 4.4 * e, hanche[1] + ourlet + 1.0), bp(-0.05, -4.6 * e),
               bp(0.5, -4.0 * e)]
        fig.ajoute(fig.masque_lisse(tun, 4), FOURRURE, 2, 8, "tunique", texture="pelage", ancre=hanche, graine=graine)
        # franges de l'ourlet
        for k in range(-5, 6, 2):
            x = hanche[0] + k * e
            y = hanche[1] + ourlet + (1.0 if k % 4 else 0.3)
            fig.trait((x, y), (x - 0.4, y + 1.6), FOURRURE[4])
        # ceinture de cuir avec noeud
        c0, c1 = bp(0.12, -5.0 * e), bp(0.12, 5.1 * e)
        fig.ajoute(fig.masque_membre([c0, c1], [1.1, 1.1]), CUIR, 2, 9, "ceinture", plat=True)
        fig.pixel(c1[0] - 1, c1[1] + 1.5, CUIR[1])
        fig.pixel(c1[0] - 1, c1[1] + 2.5, CUIR[1])
        # couture d'os sur l'épaule
        for k in range(3):
            q = bp(0.95 - 0.12 * k, 2.0 * e)
            fig.pixel(q[0], q[1], "ciel_4" if k % 2 == 0 else FOURRURE[4])
    elif tenue == "leger":
        # robe de cuir fin, ample, jusqu'aux genoux, serrée d'une cordelette
        ourlet = 13.0 * e
        tun = [bp(1.08, -3.6 * e), bp(1.12, 1.2 * e), bp(0.85, poitrine * e + 0.8), bp(0.45, 4.0 * e),
               bp(0.0, 4.8 * e), (hanche[0] + 6.0 * e, hanche[1] + ourlet), (hanche[0] - 5.2 * e, hanche[1] + ourlet),
               bp(-0.05, -4.8 * e), bp(0.5, -4.0 * e)]
        fig.ajoute(fig.masque_lisse(tun, 4), LIN, 3, 8, "tunique", texture="cuir", ancre=hanche, graine=graine)
        for k in range(-4, 5, 3):   # plis du tissu
            fig.trait((hanche[0] + k * e, hanche[1] + 2), (hanche[0] + k * e * 1.2, hanche[1] + ourlet - 1), LIN[2])
        c0, c1 = bp(0.14, -4.8 * e), bp(0.14, 4.8 * e)
        fig.ajoute(fig.masque_membre([c0, c1], [0.8, 0.8]), CUIR, 2, 9, "ceinture", plat=True)
    else:
        # pagne de cuir
        pag = [bp(0.18, -4.6 * e), bp(0.18, 4.6 * e), (hanche[0] + 4.6 * e, hanche[1] + 4.5 * e), (hanche[0] + 1.0, hanche[1] + 5.5 * e),
               (hanche[0] - 4.0 * e, hanche[1] + 4.0 * e)]
        fig.ajoute(fig.masque_lisse(pag, 3), CUIR, 3, 8, "pagne", texture="cuir", ancre=hanche)
        c0, c1 = bp(0.16, -4.8 * e), bp(0.16, 4.8 * e)
        fig.ajoute(fig.masque_membre([c0, c1], [0.9, 0.9]), CHEVEUX, 2, 9, "ceinture", plat=True)
        if sexe == "femme":
            ban = [bp(0.92, -4.3 * e), bp(0.92, poitrine * e + 0.8), bp(0.62, poitrine * e + 0.3), bp(0.62, -4.3 * e)]
            fig.ajoute(fig.masque_lisse(ban, 3), CUIR, 3, 8, "bandeau", texture="cuir", ancre=hanche)

    # cou et tête (profil tourné vers la droite)
    cx, cy = tete
    fig.ajoute(fig.masque_membre([(epaule[0] - 0.3, epaule[1] + 1), cou, (cx - 0.6, cy + 2.5)], [2.4 * e + 0.2, 2.0 * e + 0.3, 2.2]),
               R_PEAU, 3, 10, "tete", ancre=cou)
    crane = fig.masque_ellipse(cx - 0.3, cy - 0.3, rt + 0.3, rt + 0.4)
    k = rt / 4.6
    visage = [(cx, cy - rt), (cx + 2.8 * k, cy - rt + 0.6), (cx + 4.0 * k, cy - 2.2 * k), (cx + 4.6 * k, cy - 1.0 * k),
              (cx + 4.2 * k, cy - 0.2 * k), (cx + 5.7 * k, cy + 1.8 * k), (cx + 4.6 * k, cy + 2.3 * k),
              (cx + 4.7 * k, cy + 3.0 * k), (cx + 4.1 * k, cy + 3.5 * k), (cx + 4.2 * k, cy + 4.3 * k),
              (cx + 2.6 * k, cy + 5.4 * k), (cx + 0.2, cy + 4.6 * k), (cx - 1.2, cy + 1.0)]
    vis = fig.masque_lisse(visage, 3) if not enfant else fig.masque_poly(visage)
    fig.ajoute(crane | vis, R_PEAU, 3, 11, "tete", ancre=(cx, cy))
    # oeil (blanc, iris sombre), arcade, narine, bouche, oreille
    ex, ey = cx + 2.9 * k, cy - 0.2
    if p["cligne"]:
        fig.trait((ex - 1, ey + 0.4), (ex + 0.4, ey + 0.4), R_PEAU[1])
    else:
        fig.pixel(ex - 1, ey, "ciel_4")
        fig.pixel(ex, ey, "nuit_1")
        fig.pixel(ex, ey + 1, "nuit_1")
        fig.pixel(ex - 1, ey + 1, "ciel_3")
        fig.pixel(ex + 1, ey + 0.4, R_PEAU[2])
    # sourcil (couleur des cheveux), pommette éclairée
    fig.trait((ex - 1.6, ey - 1.6), (ex + 1.2, ey - 1.9), R_CHEV[2] if not enfant else R_PEAU[1])
    fig.pixel(ex + 0.5, ey + 2.4, R_PEAU[4])
    fig.pixel(cx + 4.8 * k, cy + 2.0 * k, R_PEAU[1])
    fig.trait((cx + 3.4 * k, cy + 3.0 * k), (cx + 4.2 * k, cy + 3.0 * k), R_PEAU[1])
    fig.ajoute(fig.masque_ellipse(cx - 0.6, cy + 0.6, 1.3, 1.9), R_PEAU, 2, 11.5, "oreille", ancre=(cx, cy))
    fig.pixel(cx - 0.4, cy + 0.6, R_PEAU[1])
    # barbe courte (homme adulte)
    if sexe == "homme" and not enfant:
        barbe = [(cx + 0.4, cy + 2.0), (cx + 2.5 * k, cy + 3.2 * k), (cx + 4.4 * k, cy + 3.4 * k), (cx + 4.4 * k, cy + 4.6 * k),
                 (cx + 2.8 * k, cy + 5.9 * k), (cx + 0.4, cy + 5.2 * k), (cx - 0.6, cy + 3.0)]
        fig.ajoute(fig.masque_lisse(barbe, 3), R_CHEV, 2, 12, "barbe", texture="cheveux", ancre=(cx, cy), graine=graine)
        fig.trait((cx + 3.4 * k, cy + 3.0 * k), (cx + 4.2 * k, cy + 3.0 * k), R_PEAU[2])
    # chevelure : calotte, masse longue dans le dos qui ondule à la marche
    long = (9.0 if sexe == "femme" else 6.5) * (0.6 if enfant else 1.0)
    vent = p.get("cheveux", 0.0)
    chev = [(cx + 3.6 * k, cy - rt + 1.3), (cx + 1.6, cy - rt - 1.0), (cx - 2.2, cy - rt - 0.6), (cx - rt - 0.6, cy - 1.5),
            (cx - rt - 1.0 - vent * 0.6, cy + long * 0.55), (cx - rt + 0.2 - vent, cy + long), (cx - 2.6, cy + long - 0.8),
            (cx - 1.6, cy + 2.0), (cx - 0.2, cy - 0.6), (cx + 1.6, cy - 2.0), (cx + 3.8 * k, cy - 1.8 * k)]
    fig.ajoute(fig.masque_lisse(chev, 4), R_CHEV, 2, 13, "cheveux", texture="cheveux", ancre=(cx, cy), graine=graine)
    for j in range(3):
        x0 = cx - rt + 1.5 + j * 1.8
        fig.trait((x0 + 1.5, cy - rt + 0.4), (x0 - 0.2, cy + 1.5 + j), R_CHEV[3])
    if tenue == "leger":
        # couvre-chef de cuir clair qui tombe sur la nuque
        coiffe = [(cx + 3.4 * k, cy - rt + 0.6), (cx + 1.0, cy - rt - 1.6), (cx - 2.6, cy - rt - 1.0), (cx - rt - 1.2, cy - 0.5),
                  (cx - rt - 1.6 - vent * 0.5, cy + 6.5), (cx - 1.5, cy + 6.0), (cx - 1.0, cy + 0.5), (cx + 3.6 * k, cy - 2.0 * k)]
        fig.ajoute(fig.masque_lisse(coiffe, 4), LIN, 3, 13.5, "coiffe", texture="cuir", ancre=(cx, cy), graine=graine)
        fig.trait((cx + 3.2 * k, cy - rt + 1.4), (cx - rt, cy - 0.2), CUIR[2])
    elif sexe == "femme":
        # tresse nouée d'un lien de cuir
        fig.pixel(cx - rt + 0.4 - vent, cy + long * 0.7, CUIR[3])
        fig.pixel(cx - rt + 1.4 - vent, cy + long * 0.7, CUIR[3])
    bras("A", False)
    return fig.rendu()


# ======================================================================== quadrupèdes
def _patte(fig, haut, segs, angs, rayons, rampe, base, z, groupe, sabot, rampe_bas=None, graine=0):
    """Patte articulée : segs longueurs, angs angles absolus (depuis la verticale), rayons aux
    articulations (len(segs)+1). Le dernier segment est le sabot ou la patte."""
    pts = [haut]
    a = 0.0
    for L, an in zip(segs, angs):
        pts.append(pt(pts[-1], an, L))
    fig.ajoute(fig.masque_membre(pts[:3], rayons[:3]), rampe, base, z, groupe, ancre=haut, graine=graine)
    fig.ajoute(fig.masque_membre(pts[2:], rayons[2:]), rampe_bas or rampe, base, z + 0.05, groupe, ancre=pts[2], graine=graine)
    bout = pts[-1]
    if sabot:
        fig.ajoute(fig.masque_poly([(bout[0] - 1.6, bout[1] - 2.4), (bout[0] + 1.4, bout[1] - 2.2), (bout[0] + 2.4, bout[1] + 0.4),
                                    (bout[0] - 1.6, bout[1] + 0.4)]), SABOT, 2, z + 0.1, groupe, plat=False)
    return pts


def _allure(p, appui):
    """Phase d'une patte → (balancement de -1 arrière à +1 avant, levée 0..1)."""
    p %= 1.0
    if p < appui:
        return 1 - 2 * p / appui, 0.0
    s = (p - appui) / (1 - appui)
    return -1 + 2 * lisse01(s), math.sin(math.pi * s)


def cerf(P, graine=7):
    """Cerf élaphe (mâle), cadres 112 x 96 pixels fins (56 x 48 unités). Garrot 1,2 m (38 px),
    corps 1,9 m, bois à 10 andouillers.
    Ligne 0 : repos, 8 images (broute puis relève la tête, oreilles et queue bougent).
    Ligne 1 : marche, 8 images (pas latéral : arrière gauche, avant gauche, arrière droit, avant droit).
    Ligne 2 : fuite au galop, 6 images."""
    W, H = 112, 96
    lignes = []
    lignes.append([_cerf_image(P, W, H, "repos", i, 8, graine) for i in range(8)])
    lignes.append([_cerf_image(P, W, H, "marche", i, 8, graine) for i in range(8)])
    lignes.append([_cerf_image(P, W, H, "galop", i, 6, graine) for i in range(6)])
    return _feuille(lignes, W, H)


def _cerf_image(P, W, H, etat, i, n, graine):
    fig = Figure(P, W, H)
    sol = H - 3
    f = i / n
    # repères du corps : garrot (gx, gy), croupe (cx_, cy_)
    garrot_h = 38
    gx = 66.0
    corps_l = 44.0
    tete_bas = 0.0
    oreille = 0.0
    queue = 0.0
    tangage = 0.0
    if etat == "repos":
        cyc = [0.0, 0.35, 0.8, 1.0, 1.0, 0.85, 0.45, 0.1][i]
        tete_bas = cyc
        oreille = 1.0 if i in (3, 6) else 0.0
        queue = 1.0 if i in (2, 5) else 0.0
        appui, flex = 1.0, 0.0
        phases = None
    elif etat == "marche":
        appui = 0.68
        phases = {"AR_l": 0.0, "AV_l": 0.25, "AR_p": 0.5, "AV_p": 0.75}
        amp = {"AR": 0.32, "AV": 0.30}
        flex = 1.0
    else:  # galop rotatif
        appui = 0.38
        phases = {"AR_l": 0.0, "AR_p": 0.1, "AV_l": 0.45, "AV_p": 0.55}
        amp = {"AR": 0.62, "AV": 0.66}
        flex = 1.5
        tangage = 0.09 * math.sin(2 * math.pi * f + 0.6)
        tete_bas = -0.1
    gy = sol - garrot_h
    if etat == "galop":
        gy -= 4 + 4 * max(0.0, math.sin(2 * math.pi * f + 1.2))
    elif etat == "marche":
        gy -= 0.8 * abs(math.sin(2 * math.pi * f * 2))
    cx_ = gx - corps_l + 6
    cy_ = gy + 1 + math.sin(tangage) * corps_l

    def sur_corps(t, prof):
        """Point du corps : t de 0 (croupe) à 1 (poitrail), prof en px sous la ligne de dos."""
        x = cx_ + (gx + 7 - cx_) * t
        y = cy_ + (gy - cy_) * t + prof
        return (x, y)

    # pattes : haut des membres accroché au corps
    def patte(nom, loin):
        avant = nom.startswith("AV")
        cle = nom + ("_l" if loin else "_p")
        if phases is None:
            bal, lev = (0.06 if loin else -0.04) * (1 if avant else -1), 0.0
            a_amp = 1.0
        else:
            bal, lev = _allure(f + phases[cle], appui)
            a_amp = amp["AV" if avant else "AR"]
        base = 2 if loin else 3
        z = 1 if loin else 20
        rampe = ROUX
        if avant:
            haut = sur_corps(0.9 if not loin else 0.86, 10)
            a0 = bal * a_amp * 0.8
            # épaule-avant-bras quasi verticaux ; le genou (carpe) plie vers l'arrière en levant
            angs = [a0 + 0.15, a0 - 0.05, a0 - 1.55 * lev * flex, a0 - 1.4 * lev * flex + 0.2 * lev]
            segs = [7, 9, 8, 3]
            rayons = [4.5, 2.6, 1.7, 1.3, 1.2]
        else:
            haut = sur_corps(0.1 if not loin else 0.14, 8)
            a0 = bal * a_amp * 0.7
            # cuisse vers l'avant, jarret vers l'arrière, canon vertical
            angs = [a0 + 0.45 + 0.5 * lev * flex, a0 - 0.55 + 0.3 * lev * flex, a0 + 0.05 - 0.4 * lev * flex, a0 + 0.1]
            segs = [10, 10.5, 10, 3]
            rayons = [5.8, 3.2, 1.8, 1.3, 1.2]
        pts = [haut]
        for L, an in zip(segs, angs):
            pts.append(pt(pts[-1], an, L))
        return (haut, segs, angs, rayons, rampe, base, z, nom + str(loin), pts)

    pattes = [patte("AR", True), patte("AV", True), patte("AR", False), patte("AV", False)]
    # posé au sol : décale tout le corps pour que le sabot le plus bas touche le sol
    bas = max(pp[8][-1][1] for pp in pattes)
    dy = sol - bas if etat != "galop" else min(0.0, sol - bas)
    if etat == "galop" and bas < sol - 6:
        dy = 0
    gy += dy
    cy_ += dy
    pattes = [patte("AR", True), patte("AV", True), patte("AR", False), patte("AV", False)]
    for (haut, segs, angs, rayons, rampe, base, z, grp, pts) in pattes:
        _patte(fig, haut, segs, angs, rayons, rampe, base, z, grp if z < 10 else "corps", True, rampe_bas=ROUX, graine=graine)

    # corps : garrot marqué, dos droit, croupe ronde, ventre rentré
    corps = [sur_corps(0.0, 2), sur_corps(0.12, -0.5), sur_corps(0.4, 0.8), sur_corps(0.72, -0.5), sur_corps(0.92, -1.4),
             sur_corps(1.06, 5), sur_corps(1.03, 11.5), sur_corps(0.88, 15.5), sur_corps(0.62, 15.0), sur_corps(0.35, 13.2),
             sur_corps(0.14, 13.0), sur_corps(-0.03, 9)]
    fig.ajoute(fig.masque_lisse(corps), ROUX, 3, 10, "corps", texture="poil_court", ancre=sur_corps(0, 0), graine=graine)
    # ventre et miroir (fesses claires) du cerf
    ventre = [sur_corps(0.28, 12.2), sur_corps(0.7, 13.5), sur_corps(0.82, 15.3), sur_corps(0.32, 13.6)]
    fig.ajoute(fig.masque_lisse(ventre, 3), CREME, 1, 11, "corps", ancre=sur_corps(0, 0))
    miroir = [sur_corps(-0.02, 1), sur_corps(0.05, 2), sur_corps(0.06, 10), sur_corps(-0.04, 9)]
    fig.ajoute(fig.masque_lisse(miroir, 3), CREME, 2, 11, "corps", ancre=sur_corps(0, 0))
    q = sur_corps(-0.02, 1 - queue)
    fig.ajoute(fig.masque_membre([q, (q[0] - 1.5, q[1] + 4 - queue * 2)], [1.6, 1.2]), ROUX, 2, 12, "queue")
    # cuisses : relief musculaire de la jambe proche
    haut_ar = pattes[2][0]
    fig.ajoute(fig.masque_ellipse(haut_ar[0] + 1, haut_ar[1] + 0.5, 6.5, 7.5), ROUX, 3, 21, "corps", texture="poil_court",
               ancre=haut_ar, graine=graine)
    haut_av = pattes[3][0]
    fig.ajoute(fig.masque_ellipse(haut_av[0], haut_av[1] + 0.5, 4.5, 6.5), ROUX, 3, 21, "corps", texture="poil_court",
               ancre=haut_av, graine=graine)

    # cou et tête : la tête descend brouter au repos
    base_cou = sur_corps(0.97 + 0.04 * tete_bas, 5 + 3 * tete_bas)
    t_haut = (gx + 14, gy - 16)
    t_bas = (gx + 17, sol - 6)
    tb = tete_bas
    tx = t_haut[0] + (t_bas[0] - t_haut[0]) * tb
    ty = t_haut[1] + (t_bas[1] - t_haut[1]) * tb
    if etat == "marche":
        ty += 1.0 * math.sin(4 * math.pi * f)
    if etat == "galop":
        tx += 6
        ty += 6 + 2 * math.sin(2 * math.pi * f)
    nuque = (tx - 3, ty + 1)
    fig.ajoute(fig.masque_membre([base_cou, ((base_cou[0] + nuque[0]) / 2 + 1 + tb, (base_cou[1] + nuque[1]) / 2 - 1 + tb), nuque],
                                 [6.8, 5.0, 3.6]), ROUX, 3, 15, "cou", texture="pelage", ancre=base_cou, graine=graine)
    # crinière de cou (cerf en automne)
    gorge = ((base_cou[0] + nuque[0]) / 2 + 3, (base_cou[1] + nuque[1]) / 2 + 4)
    fig.ajoute(fig.masque_lisse([(base_cou[0] + 5, base_cou[1] + 7), (gorge[0] + 2, gorge[1] + 3), (nuque[0] + 3, nuque[1] + 4),
                                 (gorge[0] - 1, gorge[1]), (base_cou[0] + 2, base_cou[1] + 2)], 3),
               [r for r in ROUX[:-1]], 2, 16, "cou", texture="pelage", ancre=base_cou, graine=graine + 1)
    # tête : crâne, chanfrein, mufle (orientée selon la pente du cou)
    ang = -0.35 + 1.7 * tb + (0.25 if etat == "galop" else 0)
    ca, sa = math.cos(ang), math.sin(ang)

    def tp(u, v):
        return (tx + u * ca - v * sa, ty + u * sa + v * ca)
    tete = [tp(-4, -3.6), tp(1, -4.2), tp(6, -3), tp(11, -1.6), tp(13.5, 0), tp(13.6, 2.2), tp(11, 3.2), tp(6, 3.6),
            tp(1, 4.5), tp(-3.5, 3.4)]
    fig.ajoute(fig.masque_lisse(tete, 4), ROUX, 3, 17, "tete", texture="poil_court", ancre=(tx, ty), graine=graine)
    mufle = tp(12.8, 0.6)
    fig.ajoute(fig.masque_ellipse(mufle[0], mufle[1], 1.6, 1.6), NOIR, 1, 18, "tete", plat=True)
    m2 = tp(11.5, 2.8)
    fig.pixel(m2[0], m2[1], CREME[1])
    oe = tp(3.0, -1.2)
    fig.pixel(oe[0], oe[1], "nuit_1")
    fig.pixel(oe[0] + 1, oe[1], "nuit_1")
    fig.pixel(oe[0], oe[1] - 1, ROUX[1])
    fig.pixel(oe[0] + 0.8, oe[1] - 0.4, "ciel_4") if False else None
    lar = tp(5.2, 0.4)
    fig.pixel(lar[0], lar[1], ROUX[1])
    # oreilles
    o_ang = ang - 2.3 - 0.4 * oreille
    for k, (dec, z, rb) in enumerate(((-0.25, 16.5, 2), (0.0, 19, 3))):
        b = tp(-2.5 + k, -2.8)
        bout = (b[0] + math.cos(o_ang + dec) * 8, b[1] + math.sin(o_ang + dec) * 8)
        fig.ajoute(fig.masque_membre([b, ((b[0] + bout[0]) / 2, (b[1] + bout[1]) / 2), bout], [1.8, 2.3, 0.6]), ROUX, rb, z, "oreille" + str(k))
    # bois : merrain courbe vers l'arrière, andouillers vers l'avant
    for k, (z, dx_, base_t) in enumerate(((16.2, -2.5, 2), (19.5, 0.0, 3))):
        r0 = tp(-0.5 + dx_ * 0.4, -3.8)
        pts = [r0]
        an = ang - math.pi / 2 + 0.3 + dx_ * 0.12
        L = [7, 6, 6, 5, 4]
        branches = []
        for j, l in enumerate(L):
            an -= 0.2
            nx, ny = pts[-1][0] + math.cos(an) * l, pts[-1][1] + math.sin(an) * l
            pts.append((nx, ny))
            if j in (0, 1, 2, 3):
                ba = an + 0.95 + (0.15 if j == 0 else 0)
                bl = [6, 5, 5, 4][j]
                branches.append((pts[-1 if j else -2], ((pts[-1 if j else -2][0] + math.cos(ba) * bl), (pts[-1 if j else -2][1] + math.sin(ba) * bl))))
        # fourche terminale
        fin = pts[-1]
        branches.append((fin, (fin[0] + math.cos(an + 0.6) * 4, fin[1] + math.sin(an + 0.6) * 4)))
        m = fig.masque_membre(pts, [1.8, 1.6, 1.4, 1.2, 1.0, 0.7])
        for (a_, b_) in branches:
            m |= fig.masque_membre([a_, b_], [1.1, 0.6])
        fig.ajoute(m, BOIS_CERF, base_t, z, "bois" + str(k), ancre=r0, contraste=0.8)
        for (a_, b_) in branches:
            fig.pixel(b_[0], b_[1], "ciel_4" if k else BOIS_CERF[3])
    return fig.rendu()


def loup(P, graine=11):
    """Loup gris, cadres 80 x 56 pixels fins (40 x 28 unités). Garrot 0,75 m (24 px).
    Ligne 0 : repos, 6 images (respire, tourne l'oreille, la queue balance).
    Ligne 1 : trot, 8 images (pattes en diagonale).
    Ligne 2 : course, 6 images (galop allongé)."""
    W, H = 80, 56
    lignes = [[_loup_image(P, W, H, "repos", i, 6, graine) for i in range(6)],
              [_loup_image(P, W, H, "trot", i, 8, graine) for i in range(8)],
              [_loup_image(P, W, H, "course", i, 6, graine) for i in range(6)]]
    return _feuille(lignes, W, H)


def _loup_image(P, W, H, etat, i, n, graine):
    fig = Figure(P, W, H)
    sol = H - 3
    f = i / n
    garrot_h = 24
    gx = 51.0
    corps_l = 30.0
    tangage = 0.0
    if etat == "repos":
        phases, appui = None, 1.0
        souffle = math.sin(2 * math.pi * f)
    elif etat == "trot":
        phases = {"AR_l": 0.0, "AV_p": 0.0, "AR_p": 0.5, "AV_l": 0.5}
        appui, amp, flex = 0.55, {"AR": 0.42, "AV": 0.42}, 1.0
        souffle = 0
    else:
        phases = {"AR_l": 0.0, "AR_p": 0.08, "AV_l": 0.5, "AV_p": 0.6}
        appui, amp, flex = 0.36, {"AR": 0.8, "AV": 0.85}, 1.4
        tangage = 0.1 * math.sin(2 * math.pi * f + 0.5)
        souffle = 0
    gy = sol - garrot_h
    if etat == "course":
        gy -= 2 + 3 * max(0.0, math.sin(2 * math.pi * f + 1.4))
    cx_ = gx - corps_l
    cy_ = gy + 2 + math.sin(tangage) * corps_l

    def sur_corps(t, prof):
        return (cx_ + (gx + 5 - cx_) * t, cy_ + (gy - cy_) * t + prof)

    def patte(nom, loin):
        avant = nom == "AV"
        cle = nom + ("_l" if loin else "_p")
        if phases is None:
            bal, lev, a_amp, fl = (0.05 if loin else -0.04), 0.0, 1.0, 1.0
        else:
            bal, lev = _allure(f + phases[cle], appui)
            a_amp, fl = amp[nom], flex
        base = 2 if loin else 3
        z = 1 if loin else 20
        if avant:
            haut = sur_corps(0.88 if not loin else 0.84, 8)
            a0 = bal * a_amp * 0.75
            angs = [a0 + 0.1, a0 - 0.05, a0 - 1.5 * lev * fl, a0 + 0.6 - 0.3 * lev]
            segs = [5, 6, 5, 2.5]
            rayons = [3.0, 1.9, 1.4, 1.2, 1.2]
        else:
            haut = sur_corps(0.08 if not loin else 0.12, 7)
            a0 = bal * a_amp * 0.65
            angs = [a0 + 0.5 + 0.4 * lev * fl, a0 - 0.6 + 0.3 * lev * fl, a0 + 0.1 - 0.4 * lev * fl, a0 + 0.9]
            segs = [6.5, 6.5, 6, 2.5]
            rayons = [4.0, 2.3, 1.5, 1.2, 1.2]
        pts = [haut]
        for L, an in zip(segs, angs):
            pts.append(pt(pts[-1], an, L))
        return (haut, segs, angs, rayons, base, z, nom + str(loin), pts)

    pattes = [patte("AR", True), patte("AV", True), patte("AR", False), patte("AV", False)]
    bas = max(pp[7][-1][1] for pp in pattes)
    dy = sol - bas
    if etat == "course" and dy < -0.5:
        dy = 0
    gy += dy
    cy_ += dy
    pattes = [patte("AR", True), patte("AV", True), patte("AR", False), patte("AV", False)]
    for (haut, segs, angs, rayons, base, z, grp, pts) in pattes:
        grp = grp if z < 10 else "corps"
        fig.ajoute(fig.masque_membre(pts[:3], rayons[:3]), GRIS, base + 1, z, grp, ancre=haut, texture="poil_court", graine=graine)
        fig.ajoute(fig.masque_membre(pts[2:4], rayons[2:4]), GRIS_CLAIR, base - 1, z + 0.05, grp, ancre=pts[2])
        b = pts[4]
        fig.ajoute(fig.masque_ellipse(b[0] + 0.3, b[1] - 0.6, 2.4, 1.5), GRIS, 2 if z > 1 else 1, z + 0.1, grp)

    # corps : poitrail profond, taille fine, dos à la selle sombre
    corps = [sur_corps(0.0, 1.5), sur_corps(0.2, -0.3), sur_corps(0.55, 0.2), sur_corps(0.85, -1.2), sur_corps(1.04, 3),
             sur_corps(1.05, 9), sur_corps(0.88, 13.5), sur_corps(0.6, 12.5), sur_corps(0.35, 9.5), sur_corps(0.1, 9.5),
             sur_corps(-0.05, 6)]
    fig.ajoute(fig.masque_lisse(corps), GRIS, 4, 10, "corps", texture="pelage", ancre=sur_corps(0, 0), graine=graine)
    selle = [sur_corps(0.05, 0.6), sur_corps(0.5, -0.1), sur_corps(0.9, -1.0), sur_corps(0.86, 4), sur_corps(0.5, 4.5),
             sur_corps(0.1, 4)]
    fig.ajoute(fig.masque_lisse(selle, 4), GRIS, 2, 11, "corps", texture="pelage", ancre=sur_corps(0, 0), graine=graine + 1)
    ventre = [sur_corps(0.38, 9.0), sur_corps(0.8, 11.5), sur_corps(0.9, 13.5), sur_corps(0.55, 12.5), sur_corps(0.3, 10.2)]
    fig.ajoute(fig.masque_lisse(ventre, 3), GRIS_CLAIR, 3, 11, "corps", ancre=sur_corps(0, 0))
    # cuisse proche, épaule proche
    h_ar = pattes[2][0]
    fig.ajoute(fig.masque_ellipse(h_ar[0] + 0.5, h_ar[1], 4.2, 5.0), GRIS, 4, 21, "corps", texture="pelage", ancre=h_ar, graine=graine)
    h_av = pattes[3][0]
    fig.ajoute(fig.masque_ellipse(h_av[0], h_av[1], 3.0, 4.2), GRIS, 4, 21, "corps", texture="pelage", ancre=h_av, graine=graine)
    # queue touffue, pointe noire, portée basse
    q0 = sur_corps(-0.02, 2)
    bat = 0.0
    if etat == "repos":
        bat = 0.18 * math.sin(2 * math.pi * f)
    elif etat == "trot":
        bat = 0.1 * math.sin(4 * math.pi * f)
    q_ang = (1.05 if etat == "repos" else (0.75 if etat == "trot" else 0.35)) + bat
    q1 = (q0[0] - math.sin(q_ang) * 7, q0[1] + math.cos(q_ang) * 7)
    q2 = (q1[0] - math.sin(q_ang - 0.35) * 7, q1[1] + math.cos(q_ang - 0.35) * 7)
    fig.ajoute(fig.masque_membre([q0, q1, q2], [2.0, 3.2, 1.6]), GRIS, 3, 9, "queue", texture="pelage", ancre=q0, graine=graine)
    fig.ajoute(fig.masque_membre([((q1[0] + 2 * q2[0]) / 3, (q1[1] + 2 * q2[1]) / 3), q2], [2.2, 1.4]), NOIR, 2, 9.1, "queue")
    # cou épais (fraise) et tête
    base_cou = sur_corps(0.96, 3)
    if etat == "repos":
        tx, ty = gx + 9, gy - 6 + 0.5 * souffle
    elif etat == "trot":
        tx, ty = gx + 10, gy - 2 + 0.8 * math.sin(4 * math.pi * f)
    else:
        tx, ty = gx + 13, gy + 1 + math.sin(2 * math.pi * f)
    fig.ajoute(fig.masque_membre([base_cou, (tx - 1, ty + 1)], [6.8, 4.6]), GRIS, 4, 14, "cou", texture="pelage", ancre=base_cou, graine=graine)
    fraise = [(base_cou[0] + 2, base_cou[1] - 4), (tx + 1, ty + 3), (tx, ty + 6), (base_cou[0] + 5, base_cou[1] + 7), (base_cou[0], base_cou[1] + 6)]
    fig.ajoute(fig.masque_lisse(fraise, 3), GRIS_CLAIR, 2, 15, "cou", texture="pelage", ancre=base_cou, graine=graine + 2)
    ang = 0.15 if etat != "course" else 0.3

    def tp(u, v):
        ca, sa = math.cos(ang), math.sin(ang)
        return (tx + u * ca - v * sa, ty + u * sa + v * ca)
    tete = [tp(-3.5, -3.2), tp(1.0, -3.8), tp(4.0, -2.6), tp(6.0, -1.0), tp(10.5, -0.4), tp(11.2, 0.8), tp(10.2, 2.2),
            tp(5.0, 2.6), tp(2.0, 4.2), tp(-3.0, 3.6)]
    fig.ajoute(fig.masque_lisse(tete, 4), GRIS, 4, 16, "tete", texture="poil_court", ancre=(tx, ty), graine=graine)
    # masque clair du museau et des joues
    joue = [tp(1.5, 0.8), tp(6.0, 0.4), tp(10.0, 1.4), tp(9.5, 2.4), tp(4.5, 2.8), tp(1.5, 3.6)]
    fig.ajoute(fig.masque_lisse(joue, 3), GRIS_CLAIR, 3, 16.5, "tete", ancre=(tx, ty))
    truffe = tp(10.8, 0.2)
    fig.ajoute(fig.masque_ellipse(truffe[0], truffe[1], 1.3, 1.2), NOIR, 1, 17, "tete", plat=True)
    bouche = [tp(5.0, 2.4), tp(9.6, 2.1)]
    fig.trait(bouche[0], bouche[1], "gris_1")
    oe = tp(3.4, -1.3)
    fig.pixel(oe[0], oe[1], "sable_2")
    fig.pixel(oe[0] + 1, oe[1], "nuit_1")
    fig.pixel(oe[0] - 1, oe[1] + 0.3, "nuit_1")
    # oreilles dressées, triangulaires
    tourne = 0.25 if (etat == "repos" and i in (2, 3)) else 0.0
    for k, (du, z, rb) in enumerate(((-2.5, 15.5, 2), (-1.0, 17.5, 4))):
        b0, b1 = tp(du - 1.2, -3.0), tp(du + 2.2, -3.2)
        pointe = tp(du - 0.5 - tourne * 3, -9.0)
        fig.ajoute(fig.masque_poly([b0, pointe, b1]), GRIS, rb, z, "oreille" + str(k))
        if k:
            int_ = [tp(du - 0.2, -3.6), tp(du - 0.3 - tourne * 3, -7.4), tp(du + 1.2, -3.7)]
            fig.ajoute(fig.masque_poly(int_), NOIR, 2, z + 0.1, "oreille" + str(k), plat=True)
    return fig.rendu()


def buse(P, graine=5):
    """Buse variable en vol, cadres 64 x 48 pixels fins (32 x 24 unités). Envergure 1,2 m (38 px)
    vue de profil, ailes en raccourci. Ligne 0 : battements, 8 images. Ligne 1 : plané, 4 images
    (ailes tendues qui ondulent à peine)."""
    W, H = 64, 48
    lignes = [[_buse_image(P, W, H, "bat", i, 8, graine) for i in range(8)],
              [_buse_image(P, W, H, "plane", i, 4, graine) for i in range(4)]]
    return _feuille(lignes, W, H)


def _buse_image(P, W, H, etat, i, n, graine):
    fig = Figure(P, W, H)
    f = i / n
    if etat == "bat":
        # descente rapide (puissance), remontée plus lente ailes pliées
        a = math.cos(2 * math.pi * f)
        pli = max(0.0, math.sin(2 * math.pi * f)) * 0.9
        corps_y = 24 + 1.5 * math.sin(2 * math.pi * f)
    else:
        a = 0.15 + 0.08 * math.sin(2 * math.pi * f)
        pli = 0.0
        corps_y = 24 + 0.5 * math.sin(2 * math.pi * f)
    cx, cy = 30.0, corps_y
    # aile lointaine (derrière le corps, plus sombre)
    def aile(loin):
        # vue de profil un peu par-dessous : a = +1 aile haute, -1 aile basse ; la corde (largeur)
        # reste visible pour que le battement se lise
        L = 19.0 * (1 - 0.35 * pli) * (0.85 if loin else 1.0)
        sx, sy = cx + (1 if loin else 3), cy - (2.5 if loin else 1.5)
        sg = 1 if a >= 0 else -1
        hb = max(0.12, abs(a))
        poignet = (sx + 1 - 3 * pli, sy - sg * L * 0.5 * hb)
        bout = (sx - 7 - 6 * pli, sy - sg * L * hb)
        corde = 10.0 * (1 - 0.4 * pli)
        contour = [(sx + 3, sy), poignet, bout, (bout[0] - 3, bout[1] + sg * 1.5),
                   (poignet[0] - corde, poignet[1] + sg * 2.0), (sx - corde - 1, sy + sg * 1.5)]
        base = 2 if loin else 4
        z = 1 if loin else 20
        fig.ajoute(fig.masque_lisse(contour, 3), PLUME, base, z, "aile" + str(loin), texture="plumes", ancre=(sx, sy), graine=graine)
        # rémiges digitées et bord de fuite sombre
        for k in range(5):
            t = 0.55 + 0.11 * k
            x = poignet[0] + (bout[0] - poignet[0]) * t - 1
            y = poignet[1] + (bout[1] - poignet[1]) * t
            fig.trait((x, y), (x - 3.5, y + sg * 0.8), "brun_1")
        if not loin:
            # bande claire des couvertures (marque de la buse)
            q0 = (sx - 2, sy - sg * L * 0.18 * hb)
            q1 = (poignet[0] - 3, poignet[1] + sg * 1.5)
            fig.ajoute(fig.masque_membre([q0, q1], [1.4, 1.1]), CREME, 1, z + 0.1, "aile" + str(loin), plat=True)
    aile(True)
    # corps fuselé, poitrine claire barrée, queue en éventail
    corps = [(cx - 12, cy + 0.5), (cx - 6, cy - 2.8), (cx + 2, cy - 3.6), (cx + 7, cy - 2.6), (cx + 9.5, cy - 0.6),
             (cx + 8, cy + 2.6), (cx + 1, cy + 3.6), (cx - 6, cy + 2.6)]
    fig.ajoute(fig.masque_lisse(corps, 4), PLUME, 4, 10, "corps", texture="plumes", ancre=(cx, cy), graine=graine)
    poitrine = [(cx + 1, cy + 0.6), (cx + 7.5, cy - 0.4), (cx + 7.0, cy + 2.4), (cx + 1, cy + 3.3)]
    fig.ajoute(fig.masque_lisse(poitrine, 3), CREME, 2, 11, "corps", texture="plumes", ancre=(cx, cy), graine=graine)
    queue = [(cx - 11, cy - 1.0), (cx - 19, cy - 1.8), (cx - 20, cy + 1.2), (cx - 19, cy + 3.0), (cx - 11, cy + 2.4)]
    fig.ajoute(fig.masque_lisse(queue, 2), PLUME, 4, 9, "queue", ancre=(cx, cy), graine=graine)
    for k in (-17, -14):
        fig.trait((cx + k, cy - 1.0), (cx + k, cy + 2.4), "brun_2")
    # tête, bec crochu, oeil
    tx, ty = cx + 9.5, cy - 2.0
    fig.ajoute(fig.masque_ellipse(tx, ty, 3.6, 3.2), PLUME, 4, 12, "tete", texture="plumes", ancre=(tx, ty), graine=graine)
    fig.ajoute(fig.masque_poly([(tx + 2.5, ty - 1.2), (tx + 6.0, ty - 0.4), (tx + 6.2, ty + 1.6), (tx + 5.2, ty + 1.0), (tx + 2.8, ty + 1.2)]),
               BEC, 3, 13, "bec")
    fig.pixel(tx + 6.0, ty + 1.8, "gris_1")
    fig.pixel(tx + 1.5, ty - 0.8, "nuit_1")
    fig.pixel(tx + 2.4, ty - 0.8, "sable_2")
    # pattes jaunes repliées sous le corps
    fig.trait((cx - 2, cy + 3.5), (cx - 5, cy + 4.5), "sable_2")
    aile(False)
    return fig.rendu()
