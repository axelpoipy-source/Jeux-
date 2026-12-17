"""Faune détaillée : un seul dessin de quadrupède paramétré par espèce (moteur outils/art_detail.py).

Une espèce est décrite par un dictionnaire (mesures réelles, formes, robe, attributs) : ajouter une
espèce ne demande qu'une nouvelle entrée dans ESPECES. Mesures : 1 m = 32 pixels fins.
Feuille : ligne 0 repos (8 images), ligne 1 marche (8 images), ligne 2 fuite au galop (6 images).
"""
import math

from art_detail import Figure, pt, lisse01
from etres import _feuille, _allure, ROUX, CREME, GRIS, GRIS_CLAIR, NOIR, SABOT, BOIS_CERF

M = 32  # pixels fins par mètre

BRUN = ["nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_3"]
SOMBRE = ["nuit_1", "nuit_2", "brun_1", "brun_2", "terre_1", "terre_2"]
FAUVE = ["roux_1", "roux_2", "roux_3", "sable_1", "sable_2", "sable_3", "ciel_4"]
ISABELLE = ["roux_2", "roux_3", "roux_4", "roux_5", "sable_2", "sable_3", "ciel_4"]
SABLE = ["roux_2", "sable_1", "sable_2", "sable_3", "ciel_4"]
GRIS_BRUN = ["brun_1", "gris_1", "gris_2", "gris_3", "terre_3", "gris_4", "gris_5"]
CORNE = ["brun_1", "gris_2", "gris_4", "gris_5", "ciel_4"]
IVOIRE = ["gris_3", "terre_4", "sable_3", "ciel_4", "ciel_4"]
CORNE_SOMBRE = ["nuit_1", "nuit_2", "gris_1", "gris_2", "gris_3", "gris_4"]
NEIGE = ["gris_3", "gris_4", "gris_5", "ciel_4", "ciel_4"]

# --------------------------------------------------------------------------- espèces
# garrot, corps (longueur garrot → croupe), prof (hauteur du tronc) en mètres ; ep : épaisseur des
# pattes en px ; cou (longueur px, épaisseur px, angle au-dessus de l'horizontale) ; tete (long, haut px)
ESPECES = {
    "biche": dict(W=96, H=72, garrot=1.05, corps=1.35, prof=0.45, ep=2.6, cou=(14, 5.0, 0.95), tete=(12, 6.5),
                  museau="fin", oreilles=(7, "longue"), queue=("courte", 4), robe=(ROUX, 3), ventre=(CREME, 1),
                  motifs=["miroir"], repos="broute", sabots=True),
    "aurochs": dict(W=128, H=88, garrot=1.8, corps=1.9, prof=0.95, ep=4.4, cou=(8, 9.0, 0.25), tete=(15, 10),
                    museau="large", oreilles=(4, "ronde"), queue=("pompon", 18), robe=(SOMBRE, 3), ventre=None,
                    motifs=["raie_claire"], extras=["cornes_lyre"], bosse=4, repos="broute", sabots=True),
    "cheval": dict(W=112, H=88, garrot=1.4, corps=1.5, prof=0.6, ep=3.1, cou=(17, 6.5, 0.85), tete=(16, 7),
                   museau="cheval", oreilles=(5, "pointue"), queue=("crins", 16), robe=(ISABELLE, 3), ventre=(CREME, 2),
                   pattes_bas=(SOMBRE, 2), motifs=["raie_sombre"], extras=["criniere"], repos="broute", sabots=True),
    "sanglier": dict(W=80, H=48, garrot=0.8, corps=1.05, prof=0.5, ep=2.6, cou=(4, 7.5, 0.05), tete=(13, 8.5),
                     museau="groin", oreilles=(4, "pointue"), queue=("fouet", 6), robe=(SOMBRE, 3), ventre=None,
                     extras=["soies", "defenses_sanglier"], bosse=3, repos="fouille", sabots=True),
    "gazelle": dict(W=80, H=64, garrot=0.85, corps=1.0, prof=0.36, ep=2.0, cou=(12, 4.0, 1.0), tete=(10, 5),
                    museau="fin", oreilles=(6, "longue"), queue=("fouet", 5), robe=(SABLE, 2), ventre=(NEIGE, 3),
                    motifs=["bande_flanc", "miroir"], extras=["cornes_annelees"], repos="broute", sabots=True),
    "bouquetin": dict(W=88, H=72, garrot=0.9, corps=1.05, prof=0.5, ep=2.8, cou=(8, 6.5, 0.7), tete=(10, 6.5),
                      museau="fin", oreilles=(5, "pointue"), queue=("courte", 3), robe=(GRIS_BRUN, 3), ventre=(NEIGE, 1),
                      pattes_bas=(SOMBRE, 3), extras=["cornes_bouquetin", "barbiche"], repos="broute", sabots=True),
    "ours": dict(W=112, H=72, garrot=1.2, corps=1.6, prof=0.75, ep=5.0, cou=(6, 10.0, 0.2), tete=(14, 10),
                 museau="ours", oreilles=(3.5, "ronde"), queue=("courte", 3), robe=(BRUN, 3), ventre=None,
                 extras=[], bosse=6, repos="guette", sabots=False, plantigrade=True, pelage="pelage"),
    "lion_cavernes": dict(W=128, H=72, garrot=1.2, corps=1.75, prof=0.55, ep=3.6, cou=(8, 8.0, 0.35), tete=(14, 9),
                          museau="felin", oreilles=(3.5, "ronde"), queue=("pompon", 28), robe=(FAUVE, 4), ventre=(CREME, 3),
                          repos="guette", sabots=False),
    "hyene": dict(W=88, H=64, garrot=0.85, corps=1.0, prof=0.45, ep=2.6, cou=(9, 6.0, 0.5), tete=(12, 7.5),
                  museau="chien", oreilles=(4.5, "ronde"), queue=("touffue", 10), robe=(SABLE, 2), ventre=None, croupe=6,
                  motifs=["taches"], extras=["criniere_courte"], repos="guette", sabots=False),
    "renne": dict(W=104, H=96, garrot=1.15, corps=1.45, prof=0.55, ep=3.0, cou=(12, 6.5, 0.8), tete=(12, 7),
                  museau="fin", oreilles=(5, "longue"), queue=("courte", 4), robe=(GRIS_BRUN, 3), ventre=(NEIGE, 2),
                  motifs=["cou_clair", "miroir"], extras=["bois_renne"], repos="broute", sabots=True),
    "mammouth": dict(W=192, H=152, garrot=3.3, corps=2.9, prof=1.9, ep=8.5, cou=(4, 22.0, 0.35), tete=(26, 30),
                     museau="mammouth", oreilles=(5, "ronde"), queue=("courte", 8), robe=(BRUN, 3), ventre=None,
                     extras=["trompe", "defenses_mammouth", "franges"], bosse=10, croupe=14, repos="trompe", sabots=False, colonnes=True,
                     pelage="pelage"),
    "buffle": dict(W=128, H=88, garrot=1.6, corps=1.8, prof=0.9, ep=4.2, cou=(6, 9.0, 0.15), tete=(15, 10),
                   museau="large", oreilles=(5, "tombante"), queue=("pompon", 16), robe=(SOMBRE, 2), ventre=None,
                   extras=["cornes_casque"], bosse=2, repos="broute", sabots=True),
}

# Taille des cadres en unités du monde = pixels fins / 2 (Donnees.ECHELLE_ART).


def quadrupede(P, nom, graine=3):
    s = ESPECES[nom]
    W, H = s["W"], s["H"]
    lignes = [[_image(P, s, "repos", i, 8, graine) for i in range(8)],
              [_image(P, s, "marche", i, 8, graine) for i in range(8)],
              [_image(P, s, "fuite", i, 6, graine) for i in range(6)]]
    return _feuille(lignes, W, H)


def _image(P, s, etat, i, n, graine):
    W, H = s["W"], s["H"]
    fig = Figure(P, W, H)
    sol = H - 2
    f = i / n
    garrot = s["garrot"] * M
    L = s["corps"] * M
    D = s["prof"] * M
    ep = s["ep"]
    R, rb = s["robe"]
    tex = s.get("pelage", "poil_court")
    cl, ce, ca = s["cou"]
    tl, th = s["tete"]
    # place : le garrot à 60 % de la largeur utile, la tête devant
    gx = (W - L - tl - cl * math.cos(ca)) / 2 + L + 2
    tangage = 0.0
    baisse = 0.0
    if etat == "repos":
        phases, appui, amp, flex = None, 1.0, None, 0.0
        if s.get("repos") in ("broute", "fouille"):
            baisse = [0.0, 0.35, 0.8, 1.0, 1.0, 0.85, 0.45, 0.1][i]
        elif s.get("repos") == "trompe":
            baisse = 0.3 * (0.5 - 0.5 * math.cos(2 * math.pi * f))
    elif etat == "marche":
        phases = {"AR_l": 0.0, "AV_l": 0.25, "AR_p": 0.5, "AV_p": 0.75}
        appui, amp, flex = 0.66, {"AR": 0.3, "AV": 0.3}, 1.0
    else:
        lourd = s["garrot"] > 2.0
        if lourd:   # les très grands animaux ne galopent pas : amble rapide
            phases = {"AR_l": 0.0, "AV_l": 0.0, "AR_p": 0.5, "AV_p": 0.5}
            appui, amp, flex = 0.55, {"AR": 0.36, "AV": 0.36}, 1.0
        else:
            phases = {"AR_l": 0.0, "AR_p": 0.1, "AV_l": 0.45, "AV_p": 0.56}
            appui, amp, flex = 0.38, {"AR": 0.62, "AV": 0.66}, 1.4
            tangage = 0.08 * math.sin(2 * math.pi * f + 0.6)

    def construire(gy):
        cy_ = gy + s.get("croupe", 0) + math.sin(tangage) * L

        def sur_corps(t, prof):
            x = gx - L + (L + 4) * t
            y = cy_ + (gy - cy_) * t + prof
            return (x, y)

        pattes = []
        for nm, loin in (("AR", True), ("AV", True), ("AR", False), ("AV", False)):
            avant = nm == "AV"
            if phases is None:
                bal, lev, a_amp, fl = (0.05 if loin else -0.04) * (1 if avant else -1), 0.0, 1.0, 0.0
            else:
                bal, lev = _allure(f + phases[nm + ("_l" if loin else "_p")], appui)
                a_amp, fl = amp[nm], flex
            if avant:
                haut = sur_corps(0.9 if not loin else 0.86, D * 0.62)
                Lp = garrot - D * 0.62
                a0 = bal * a_amp * 0.8
                angs = [a0 + 0.12, a0 - 0.04, a0 - 1.5 * lev * fl, a0 - 1.3 * lev * fl + 0.2]
                segs = [Lp * 0.27, Lp * 0.33, Lp * 0.29, Lp * 0.11]
                rayons = [ep * 1.3, ep * 0.85, ep * 0.6, ep * 0.5, ep * 0.48]
                if s.get("colonnes"):
                    rayons = [ep * 1.2, ep * 0.95, ep * 0.85, ep * 0.8, ep * 0.8]
            else:
                haut = sur_corps(0.1 if not loin else 0.14, D * 0.5)
                Lp = (garrot + s.get("croupe", 0) * 0 - D * 0.5) / 0.9
                a0 = bal * a_amp * 0.7
                angs = [a0 + 0.45 + 0.45 * lev * fl, a0 - 0.55 + 0.3 * lev * fl, a0 + 0.05 - 0.4 * lev * fl, a0 + 0.1]
                segs = [Lp * 0.31, Lp * 0.31, Lp * 0.28, Lp * 0.1]
                rayons = [ep * 1.65, ep * 1.0, ep * 0.62, ep * 0.5, ep * 0.48]
                if s.get("colonnes"):
                    rayons = [ep * 1.4, ep * 1.0, ep * 0.85, ep * 0.8, ep * 0.8]
            if s.get("plantigrade"):
                angs[-1] = a0 + 1.4 if not avant else a0 + 1.2
            pts = [haut]
            for Ls, an in zip(segs, angs):
                pts.append(pt(pts[-1], an, Ls))
            pattes.append((nm, loin, haut, rayons, pts))
        return sur_corps, pattes

    gy = sol - garrot
    sur_corps, pattes = construire(gy)
    bas = max(p[4][-1][1] for p in pattes)
    dy = sol - bas
    if etat == "fuite" and phases and appui < 0.5:
        dy = min(dy, 0.0) - 3 * max(0.0, math.sin(2 * math.pi * f + 1.2))
    gy += dy
    sur_corps, pattes = construire(gy)

    # --- pattes
    rb_bas = s.get("pattes_bas", (R, rb))
    for (nm, loin, haut, rayons, pts) in pattes:
        z = 1 if loin else 20
        b = rb - (1 if loin else 0)
        grp = (nm + "_loin") if loin else "corps"
        fig.ajoute(fig.masque_membre(pts[:3], rayons[:3]), R, b, z, grp, texture=tex, ancre=haut, graine=graine)
        fig.ajoute(fig.masque_membre(pts[2:], rayons[2:]), rb_bas[0], rb_bas[1] - (1 if loin else 0), z + 0.05, grp, ancre=pts[2])
        bout = pts[-1]
        if s.get("sabots"):
            fig.ajoute(fig.masque_poly([(bout[0] - ep * 0.55, bout[1] - 2.4), (bout[0] + ep * 0.5, bout[1] - 2.2),
                                        (bout[0] + ep * 0.85, bout[1] + 0.4), (bout[0] - ep * 0.55, bout[1] + 0.4)]),
                       SABOT, 2, z + 0.1, grp)
        else:
            fig.ajoute(fig.masque_ellipse(bout[0] + ep * 0.3, bout[1] - ep * 0.35, ep * 0.85, ep * 0.55),
                       rb_bas[0], rb_bas[1] - 1, z + 0.1, grp)
            for k in range(3):
                fig.pixel(bout[0] + ep * 0.9 + 0.2, bout[1] - k * 0.8, "nuit_1") if k == 1 else None

    # --- tronc
    bosse = s.get("bosse", 0)
    prof = [0.1, -0.02, 0.02, -0.08 - bosse / max(1, D), -0.1 - bosse * 0.8 / max(1, D), 0.25, 0.75, 1.0, 0.94, 0.72, 0.7, 0.45]
    ts = [0.0, 0.18, 0.45, 0.72, 0.9, 1.05, 1.06, 0.9, 0.62, 0.35, 0.1, -0.04]
    corps = [sur_corps(t, p * D) for t, p in zip(ts, prof)]
    ancre = sur_corps(0, 0)
    fig.ajoute(fig.masque_lisse(corps), R, rb, 10, "corps", texture=tex, ancre=ancre, graine=graine)
    if s.get("ventre"):
        VR, vb = s["ventre"]
        v = [sur_corps(0.3, 0.68 * D), sur_corps(0.7, 0.86 * D), sur_corps(0.86, 1.0 * D), sur_corps(0.6, 0.95 * D), sur_corps(0.3, 0.74 * D)]
        fig.ajoute(fig.masque_lisse(v, 3), VR, vb, 11, "corps", ancre=ancre)
    for mo in s.get("motifs", []):
        _motif(fig, mo, sur_corps, D, R, rb, ancre, graine)
    # muscles de la cuisse et de l'épaule proches
    h_ar = pattes[2][2]
    fig.ajoute(fig.masque_ellipse(h_ar[0] + ep * 0.3, h_ar[1] + ep * 0.2, ep * 1.85, ep * 2.1), R, rb, 21, "corps", texture=tex, ancre=h_ar, graine=graine)
    h_av = pattes[3][2]
    fig.ajoute(fig.masque_ellipse(h_av[0], h_av[1] + ep * 0.2, ep * 1.4, ep * 1.85), R, rb, 21, "corps", texture=tex, ancre=h_av, graine=graine)
    _queue(fig, s, sur_corps, etat, f, D, R, rb, graine)

    # --- cou et tête
    base = sur_corps(0.97, D * 0.3)
    ang_cou = ca
    if etat == "fuite":
        ang_cou = ca * 0.6
    tx = base[0] + math.cos(ang_cou) * cl
    ty = base[1] - math.sin(ang_cou) * cl - th * 0.2
    if baisse:
        bx, by = base[0] + cl * 0.75 + tl * 0.35, sol - th * 0.7
        tx += (bx - tx) * baisse
        ty += (by - ty) * baisse
    if etat == "marche":
        ty += 0.8 * math.sin(4 * math.pi * f)
    ang = -0.1 + (1.3 if s["museau"] not in ("mammouth",) else 0.3) * baisse + (0.2 if etat == "fuite" else 0)
    ca_, sa_ = math.cos(ang), math.sin(ang)

    def tp(u, v):
        return (tx + u * ca_ - v * sa_, ty + u * sa_ + v * ca_)

    fig.ajoute(fig.masque_membre([base, ((base[0] + tx) / 2, (base[1] + ty) / 2 - 1), (tx, ty + th * 0.1)],
                                 [ce, ce * 0.85, max(2.5, th * 0.42)]), R, rb, 14, "cou", texture=tex, ancre=base, graine=graine)
    _tete(fig, s, tp, tl, th, R, rb, etat, i, graine, baisse)
    for ex in s.get("extras", []):
        _extra(fig, ex, s, tp, tl, th, sur_corps, D, R, rb, etat, f, baisse, base, sol, graine)
    return fig.rendu()


def _motif(fig, mo, sur_corps, D, R, rb, ancre, graine):
    if mo == "miroir":
        m = [sur_corps(-0.03, 0.05 * D), sur_corps(0.06, 0.1 * D), sur_corps(0.07, 0.55 * D), sur_corps(-0.04, 0.5 * D)]
        fig.ajoute(fig.masque_lisse(m, 3), NEIGE, 2, 11, "corps", ancre=ancre)
    elif mo == "bande_flanc":
        m = [sur_corps(0.15, 0.58 * D), sur_corps(0.85, 0.66 * D), sur_corps(0.85, 0.76 * D), sur_corps(0.15, 0.68 * D)]
        fig.ajoute(fig.masque_poly(m), BRUN, 2, 11.5, "corps", ancre=ancre, plat=True)
    elif mo == "raie_claire":
        fig.trait(sur_corps(0.12, 0.05 * D), sur_corps(0.82, 0.0), "terre_3")
    elif mo == "raie_sombre":
        fig.trait(sur_corps(0.02, 0.06 * D), sur_corps(0.9, 0.0), "brun_1")
    elif mo == "cou_clair":
        m = [sur_corps(0.9, 0.0), sur_corps(1.07, 0.2 * D), sur_corps(1.04, 0.8 * D), sur_corps(0.88, 0.6 * D)]
        fig.ajoute(fig.masque_lisse(m, 3), NEIGE, 1, 11, "corps", ancre=ancre)
    elif mo == "taches":
        import random
        r = random.Random(graine)
        for _ in range(14):
            t, p = r.uniform(0.05, 0.95), r.uniform(0.15, 0.75)
            x, y = sur_corps(t, p * D)
            fig.pixel(x, y, "brun_2")
            fig.pixel(x + 1, y, "brun_2")
            fig.pixel(x, y + 1, "terre_1")


def _queue(fig, s, sur_corps, etat, f, D, R, rb, graine):
    typ, lq = s["queue"]
    q0 = sur_corps(-0.03, 0.12 * D)
    bat = 0.15 * math.sin(2 * math.pi * f) if etat == "repos" else 0.08 * math.sin(4 * math.pi * f)
    if etat == "fuite":
        bat -= 0.5
    if typ == "courte":
        fig.ajoute(fig.masque_membre([q0, (q0[0] - 1.5, q0[1] + lq)], [lq * 0.4 + 0.6, lq * 0.25 + 0.5]), R, rb - 1, 12, "queue")
        return
    a1 = 0.35 + bat
    q1 = (q0[0] - math.sin(a1) * lq * 0.5, q0[1] + math.cos(a1) * lq * 0.5)
    q2 = (q1[0] - math.sin(a1 * 0.6) * lq * 0.5, q1[1] + math.cos(a1 * 0.6) * lq * 0.5)
    if typ == "touffue":
        fig.ajoute(fig.masque_membre([q0, q1, q2], [1.8, 2.8, 1.4]), R, rb, 9, "queue", texture="pelage", ancre=q0, graine=graine)
        fig.ajoute(fig.masque_membre([q1, q2], [1.4, 1.2]), BRUN, 1, 9.1, "queue")
    elif typ == "fouet":
        fig.ajoute(fig.masque_membre([q0, q1, q2], [1.2, 0.9, 0.7]), R, rb - 1, 9, "queue")
        fig.ajoute(fig.masque_ellipse(q2[0], q2[1], 1.4, 1.8), NOIR, 2, 9.1, "queue", plat=True)
    elif typ == "pompon":
        fig.ajoute(fig.masque_membre([q0, q1, q2], [1.4, 1.0, 0.8]), R, rb - 1, 9, "queue")
        fig.ajoute(fig.masque_ellipse(q2[0], q2[1] + 1, 1.8, 2.6), BRUN, 1, 9.1, "queue", texture="pelage", ancre=q2, graine=graine)
    elif typ == "crins":
        q3 = (q2[0] - 1, q2[1] + lq * 0.25)
        fig.ajoute(fig.masque_lisse([(q0[0] + 1, q0[1] - 1), (q1[0] - 2.5, q1[1]), (q3[0] - 2, q3[1]), (q3[0] + 2, q3[1] - 1),
                                     (q1[0] + 2, q1[1]), (q0[0] + 2, q0[1] + 2)], 3), BRUN, 2, 9, "queue", texture="cheveux",
                   ancre=q0, graine=graine)


def _tete(fig, s, tp, tl, th, R, rb, etat, i, graine, baisse):
    mu = s["museau"]
    u = tl / 12.0
    v = th / 7.0
    if mu in ("fin", "cheval"):
        forme = [(-3.5, -3.4), (1, -3.9), (5, -2.8), (10, -1.2), (12.5, 0.2), (12.4, 2.3), (9.5, 3.3), (5, 3.5), (0.5, 4.3), (-3.5, 3.2)]
    elif mu == "large":
        forme = [(-4, -3.6), (2, -4.0), (8, -2.6), (11.5, -0.8), (12.2, 2.4), (11, 3.8), (5, 3.8), (0, 4.4), (-4, 3.2)]
    elif mu == "groin":
        forme = [(-4, -4.4), (2, -3.6), (8, -1.0), (12, 0.6), (12.6, 3.2), (10, 3.8), (4, 4.0), (-1, 4.6), (-4, 3.6)]
    elif mu == "ours":
        forme = [(-4, -3.8), (1, -4.3), (5, -2.8), (8.5, -1.0), (11.6, -0.2), (12, 1.6), (10.5, 2.8), (5, 3.4), (0, 4.0), (-4, 3.2)]
    elif mu == "felin":
        forme = [(-4, -3.4), (1, -4.2), (5, -3.3), (8.5, -1.6), (10.5, 0.2), (10.8, 2.2), (9, 3.4), (4, 4.0), (-1, 4.4), (-4, 3.0)]
    elif mu == "chien":
        forme = [(-3.5, -3.2), (1, -3.8), (4, -2.6), (6, -1.0), (11, -0.3), (11.5, 1.0), (10.2, 2.4), (5, 2.8), (2, 4.2), (-3, 3.6)]
    else:  # mammouth : crâne en dôme, front haut
        forme = [(-5, -1), (-3, -4.6), (1, -5.2), (5, -3.6), (7, -0.5), (7.5, 2.5), (6.5, 4.5), (1, 4.5), (-4, 3.5)]
    pts = [tp(a * u, b * v) for a, b in forme]
    fig.ajoute(fig.masque_lisse(pts, 4), R, rb, 16, "tete", texture=s.get("pelage", "poil_court"), ancre=tp(0, 0), graine=graine)
    # oeil
    if mu == "mammouth":
        oe = tp(3.5 * u, -1.0 * v)
    else:
        oe = tp(2.8 * u, -1.4 * v)
    fig.pixel(oe[0], oe[1], "nuit_1")
    fig.pixel(oe[0] + 1, oe[1], "nuit_1")
    fig.pixel(oe[0], oe[1] - 1, R[max(0, rb - 2)])
    if mu in ("felin", "chien"):
        fig.pixel(oe[0] - 1, oe[1], "sable_2")
    # naseau, mufle, bouche
    if mu in ("fin", "cheval", "large", "ours", "felin", "chien"):
        bout = tp(11.6 * u if mu not in ("felin",) else 10.2 * u, 0.6 * v)
        fig.ajoute(fig.masque_ellipse(bout[0], bout[1], max(1.2, 1.4 * u), max(1.2, 1.3 * v)), NOIR, 1, 17, "tete", plat=True)
        b0, b1 = tp(5 * u, 3.0 * v), tp(10.5 * u, 2.6 * v)
        fig.trait(b0, b1, R[max(0, rb - 2)])
    elif mu == "groin":
        g = tp(12.2 * u, 1.9 * v)
        fig.ajoute(fig.masque_ellipse(g[0], g[1], 1.4, 2.2), ["brun_2", "terre_2", "terre_3", "terre_4"], 2, 17, "tete")
    # oreilles
    lo, forme_o = s["oreilles"]
    for k, (du, z, b) in enumerate(((-1.6, 15.5, rb - 1), (0.0, 17.5, rb))):
        b0 = tp((-2.5 + du) * u, -3.0 * v)
        if forme_o == "pointue":
            pointe = tp((-3.2 + du) * u, -3.0 * v - lo)
            m = fig.masque_poly([tp((-3.6 + du) * u, -2.4 * v), pointe, tp((-0.8 + du) * u, -3.2 * v)])
        elif forme_o == "longue":
            pointe = tp((-6.0 + du) * u, -3.0 * v - lo * 0.7)
            m = fig.masque_membre([b0, ((b0[0] + pointe[0]) / 2, (b0[1] + pointe[1]) / 2), pointe], [1.6, 2.2, 0.6])
        elif forme_o == "tombante":
            pointe = tp((-5.0 + du) * u, -1.0 * v)
            m = fig.masque_membre([b0, pointe], [1.6, 2.4])
        else:
            m = fig.masque_ellipse(b0[0] - 0.5, b0[1] - lo * 0.4, lo * 0.55 + 0.6, lo * 0.55 + 0.4)
        fig.ajoute(m, R, b, z, "oreille%d" % k)


def _extra(fig, ex, s, tp, tl, th, sur_corps, D, R, rb, etat, f, baisse, base, sol, graine):
    u, v = tl / 12.0, th / 7.0
    if ex == "cornes_lyre":
        for k, (z, d) in enumerate(((15.4, -1.0), (18.5, 0.0))):
            r0 = tp(-0.5 * u + d, -3.2 * v)
            pts = [r0, (r0[0] + 3, r0[1] - 2), (r0[0] + 6, r0[1] - 3), (r0[0] + 7 + d, r0[1] - 7), (r0[0] + 5.5 + d, r0[1] - 10)]
            fig.ajoute(fig.masque_membre(pts, [1.8, 1.7, 1.4, 1.0, 0.6]), IVOIRE, 2 + k, z, "corne%d" % k, contraste=0.8)
            fig.pixel(pts[-1][0], pts[-1][1], "nuit_2")
    elif ex == "cornes_casque":
        for k, z in enumerate((15.4, 18.5)):
            r0 = tp(-0.2 * u - k, -3.6 * v)
            pts = [(r0[0] + 3, r0[1] - 1), (r0[0] - 2, r0[1] - 1), (r0[0] - 5, r0[1] + 3), (r0[0] - 3, r0[1] + 7), (r0[0] + 1, r0[1] + 6)]
            fig.ajoute(fig.masque_membre(pts, [2.6, 2.4, 1.8, 1.2, 0.6]), CORNE_SOMBRE, 3 + k, z, "corne%d" % k, contraste=0.8)
    elif ex == "cornes_bouquetin":
        for k, z in enumerate((15.4, 18.5)):
            r0 = tp(0.0 * u - k, -3.4 * v)
            pts = [r0]
            a = -1.4
            for j in range(7):
                a -= 0.28
                pts.append((pts[-1][0] + math.cos(a) * 4.0, pts[-1][1] + math.sin(a) * 4.0))
            fig.ajoute(fig.masque_membre(pts, [2.2, 2.1, 2.0, 1.8, 1.5, 1.3, 1.0, 0.6]), BOIS_CERF[:5], 2 + k, z, "corne%d" % k, contraste=0.8)
            for j in range(1, 6):
                p, q = pts[j], pts[j + 1]
                fig.pixel((p[0] + q[0]) / 2 + 1, (p[1] + q[1]) / 2, "terre_2")
    elif ex == "cornes_annelees":
        for k, z in enumerate((15.4, 18.5)):
            r0 = tp(0.2 * u - k * 1.2, -3.2 * v)
            pts = [r0, (r0[0] - 2, r0[1] - 5), (r0[0] - 3, r0[1] - 10), (r0[0] - 2, r0[1] - 13)]
            fig.ajoute(fig.masque_membre(pts, [1.0, 0.9, 0.7, 0.4]), CORNE_SOMBRE, 3 + k, z, "corne%d" % k, plat=True)
            for j in range(1, 4):
                fig.pixel(r0[0] - 1 - j * 0.6, r0[1] - 2 - j * 2.5, "gris_3")
    elif ex == "bois_renne":
        for k, (z, d) in enumerate(((15.4, -2.0), (18.5, 0.0))):
            r0 = tp(-0.5 * u + d * 0.5, -3.6 * v)
            pts = [r0]
            a = -2.0 + d * 0.05
            for j in range(6):
                a += 0.32
                pts.append((pts[-1][0] + math.cos(a) * 5.0, pts[-1][1] + math.sin(a) * 5.0))
            m = fig.masque_membre(pts, [1.5, 1.4, 1.2, 1.1, 1.0, 0.8, 0.6])
            for j in (2, 4, 5):
                p = pts[j]
                m |= fig.masque_membre([p, (p[0] + 2.5, p[1] - 3.5)], [0.9, 0.5])
            pal = tp(1.5 * u, -4 * v)
            if k:   # empaumure frontale du renne
                m |= fig.masque_membre([r0, (pal[0] + 3, pal[1] - 3), (pal[0] + 5, pal[1] - 1)], [1.0, 1.4, 0.6])
            fig.ajoute(m, BOIS_CERF, 2 + k, z, "bois%d" % k, contraste=0.8)
    elif ex == "criniere":
        nuq = tp(-3.0 * u, -3.2 * v)
        m = fig.masque_membre([nuq, ((nuq[0] + base[0]) / 2 - 1, (nuq[1] + base[1]) / 2 - 2.5), (base[0] - 3, base[1] - D * 0.25)], [2.0, 2.6, 2.0])
        fig.ajoute(m, BRUN, 2, 18.8, "criniere", texture="cheveux", ancre=nuq, graine=graine)
        t = tp(-1.5 * u, -4.2 * v)
        fig.ajoute(fig.masque_lisse([t, (t[0] + 4, t[1] + 1), (t[0] + 3.5, t[1] + 3), (t[0], t[1] + 2)], 2), BRUN, 2, 18.9, "criniere")
    elif ex == "criniere_courte":
        nuq = tp(-3.0 * u, -3.0 * v)
        fig.ajoute(fig.masque_membre([nuq, sur_corps(0.92, -1.5), sur_corps(0.55, -0.5)], [1.6, 1.8, 0.8]), BRUN, 2, 13, "corps",
                   texture="cheveux", ancre=nuq, graine=graine)
    elif ex == "soies":
        fig.ajoute(fig.masque_membre([sur_corps(0.25, -0.5), sur_corps(0.6, -2.5), sur_corps(0.95, -2.0), tp(-3 * u, -3.6 * v)],
                                     [0.8, 1.8, 2.0, 1.0]), BRUN, 1, 13, "corps", texture="cheveux", ancre=sur_corps(0, 0), graine=graine)
    elif ex == "defenses_sanglier":
        d = tp(10.5 * u, 3.2 * v)
        fig.ajoute(fig.masque_membre([d, (d[0] + 1.0, d[1] - 2.5), (d[0] - 0.5, d[1] - 3.8)], [0.9, 0.8, 0.4]), IVOIRE, 2, 18, "defense")
    elif ex == "barbiche":
        b = tp(6.5 * u, 3.6 * v)
        fig.ajoute(fig.masque_membre([b, (b[0] - 0.5, b[1] + 4)], [1.4, 0.6]), SOMBRE, 3, 17.5, "barbe")
    elif ex == "trompe":
        b0 = tp(6.5 * u, 2.0 * v)
        bal = 0.15 * math.sin(2 * math.pi * f * (2 if etat != "repos" else 1))
        pts = [b0]
        a = 0.15 + bal + 0.6 * baisse
        for j in range(6):
            pts.append((pts[-1][0] + math.sin(a) * 6.5, pts[-1][1] + math.cos(a) * 6.5))
            a -= 0.1 + (0.35 if j > 3 else 0) - 0.4 * baisse
        bas = min(p[1] for p in pts)
        fig.ajoute(fig.masque_membre(pts, [6.0, 5.0, 4.2, 3.5, 2.8, 2.2, 2.0]), R, rb - 1, 19, "trompe", texture="pelage", ancre=b0, graine=graine)
        for j in range(1, 6):   # plis
            p = pts[j]
            fig.trait((p[0] - 2, p[1]), (p[0] + 1, p[1] + 0.5), R[max(0, rb - 1)])
    elif ex == "defenses_mammouth":
        for k, (z, d) in enumerate(((17.0, -2.0), (19.5, 0.0))):
            b0 = tp(5.5 * u + d, 3.6 * v)
            pts = [b0]
            a = 0.35
            for j in range(7):
                pts.append((pts[-1][0] + math.sin(a) * 6.0, pts[-1][1] + math.cos(a) * 6.0))
                a += 0.42
            fig.ajoute(fig.masque_membre(pts, [2.6, 2.6, 2.4, 2.1, 1.8, 1.4, 1.0, 0.6]), IVOIRE, 2 + k, z, "defense%d" % k, contraste=0.8)
    elif ex == "franges":
        # jupe de longs poils sous le ventre, bord effiloché qui ondule
        haut, bas = [], []
        for j in range(15):
            t = 0.02 + j * 0.068
            x, y = sur_corps(t, D * 0.6)
            haut.append((x, y))
            o = 1.2 * math.sin(2 * math.pi * f + j * 0.9)
            bas.append((x + o - 1, y + D * 0.5 + (5 if j % 2 else 1)))
        fig.ajoute(fig.masque_poly(haut + bas[::-1]), R, rb - 1, 9, "franges", texture="cheveux", ancre=sur_corps(0, 0), graine=graine)


# --------------------------------------------------------------------------- petits mammifères
PETITS = {
    "lapin": dict(W=40, H=32, long=0.38, haut=0.2, oreilles=(5, 1.3), robe=(GRIS_BRUN, 4), ventre=(NEIGE, 2), queue="blanche"),
    "lievre_desert": dict(W=44, H=36, long=0.45, haut=0.22, oreilles=(7, 1.6), robe=(SABLE, 2), ventre=(NEIGE, 2), queue="noire"),
    "marmotte": dict(W=44, H=36, long=0.5, haut=0.22, oreilles=(2, 1.6), robe=(BRUN, 4), ventre=(FAUVE, 3), queue="touffue",
                     debout=True),
}


def petit(P, nom, graine=4):
    """Lapin, lièvre, marmotte. Ligne 0 repos (6 images : nez, oreilles ; la marmotte se dresse),
    ligne 1 marche en petits bonds (6 images), ligne 2 fuite en grands bonds (6 images)."""
    s = PETITS[nom]
    lignes = [[_petit(P, s, e, i, 6, graine) for i in range(6)] for e in ("repos", "marche", "fuite")]
    return _feuille(lignes, s["W"], s["H"])


def _petit(P, s, etat, i, n, graine):
    W, H = s["W"], s["H"]
    fig = Figure(P, W, H)
    sol = H - 2
    f = i / n
    Lc, Hc = s["long"] * M, s["haut"] * M
    R, rb = s["robe"]
    saut, etire, dresse = 0.0, 0.0, 0.0
    if etat == "marche":
        saut = 3.0 * max(0.0, math.sin(2 * math.pi * f))
        etire = math.sin(2 * math.pi * f)
    elif etat == "fuite":
        saut = 7.0 * max(0.0, math.sin(2 * math.pi * f))
        etire = 1.6 * math.sin(2 * math.pi * f)
    elif s.get("debout") and i in (2, 3, 4):
        dresse = 1.0
    cx = W / 2 - 2
    by = sol - Hc / 2 - saut
    # corps : ovale, s'allonge en l'air, se ramasse à l'atterrissage
    lx = Lc / 2 * (1 + 0.18 * etire)
    ly = Hc / 2 * (1 - 0.1 * etire)
    if dresse:
        corps = fig.masque_lisse([(cx - 2, sol), (cx - 4, sol - Hc * 0.8), (cx - 1, sol - Hc * 1.9), (cx + 3, sol - Hc * 1.8),
                                  (cx + 3, sol - Hc * 0.6), (cx + 1, sol)], 4)
        tete = (cx + 2, sol - Hc * 2.0)
    else:
        corps = fig.masque_lisse([(cx - lx, by + ly * 0.3), (cx - lx * 0.6, by - ly), (cx + lx * 0.3, by - ly * 0.85),
                                  (cx + lx, by - ly * 0.2), (cx + lx * 0.7, by + ly), (cx - lx * 0.5, by + ly)], 4)
        tete = (cx + lx * 0.95, by - ly * 0.75)
    # patte arrière (grande) et patte avant
    pa = (cx - lx * 0.45, by + ly * 0.5)
    pied = (pa[0] - 1 - 3 * max(0.0, etire), sol - (saut * 0.4 if saut else 0))
    fig.ajoute(fig.masque_membre([pa, (pied[0] + 1, pied[1] - 2), (pied[0] + 5, pied[1])], [3.0, 1.6, 1.2]), R, rb - 1, 5, "pattes")
    av = (cx + lx * 0.5, by + ly * 0.5)
    pav = (av[0] + 2 * etire, sol - saut * 0.5) if not dresse else (cx + 4, sol - Hc * 1.2)
    fig.ajoute(fig.masque_membre([av, pav], [1.4, 1.0]), R, rb - 1, 12, "pattes")
    fig.ajoute(corps, R, rb, 10, "corps", texture="poil_court", ancre=(cx, by), graine=graine)
    VR, vb = s["ventre"]
    if not dresse:
        fig.ajoute(fig.masque_ellipse(cx + lx * 0.1, by + ly * 0.6, lx * 0.55, ly * 0.35), VR, vb, 10.5, "corps")
    else:
        fig.ajoute(fig.masque_ellipse(cx + 1.5, sol - Hc * 1.0, 1.8, Hc * 0.6), VR, vb, 10.5, "corps")
    # queue
    q = (cx - lx - 0.5, by - ly * 0.2) if not dresse else (cx - 4, sol - 2)
    if s["queue"] == "touffue":
        fig.ajoute(fig.masque_membre([q, (q[0] - 4, q[1] + 1)], [1.8, 1.4]), BRUN, 2, 9, "queue")
    else:
        fig.ajoute(fig.masque_ellipse(q[0], q[1], 1.7, 1.6), NEIGE if s["queue"] == "blanche" else NOIR, 3, 11, "queue")
    # tête, oeil, nez qui frémit, oreilles
    tx, ty = tete
    fig.ajoute(fig.masque_lisse([(tx - 3, ty - 2.5), (tx + 1.5, ty - 3), (tx + 4.8, ty - 0.5), (tx + 5.0, ty + 1.2),
                                 (tx + 2, ty + 2.6), (tx - 3, ty + 2.4)], 3), R, rb, 13, "tete", texture="poil_court", ancre=tete, graine=graine)
    fig.pixel(tx + 1, ty - 1, "nuit_1")
    fig.pixel(tx + 1.8, ty - 1.4, "ciel_4")
    fig.pixel(tx + 4.8, ty + (0 if i % 2 else 0.6), "fruit_2")
    lo, eo = s["oreilles"]
    dress = -0.25 if etat == "fuite" else (0.12 * math.sin(2 * math.pi * f * 2) if etat == "repos" else 0.0)
    for k, (dx, z, b) in enumerate(((-1.5, 12.5, rb - 1), (0.0, 14, rb))):
        b0 = (tx - 1 + dx, ty - 2)
        a = -1.85 + dress - k * 0.12
        bout = (b0[0] + math.cos(a) * lo, b0[1] + math.sin(a) * lo)
        if lo > 4:
            fig.ajoute(fig.masque_membre([b0, ((b0[0] + bout[0]) / 2, (b0[1] + bout[1]) / 2), bout], [eo * 0.8, eo, eo * 0.6]), R, b, z, "oreille%d" % k)
            if k:
                fig.trait(((b0[0] * 2 + bout[0]) / 3, (b0[1] * 2 + bout[1]) / 3), bout, R[max(0, rb - 2)])
        else:
            fig.ajoute(fig.masque_ellipse(b0[0], b0[1], 1.4, 1.2), R, b, z, "oreille%d" % k)
    return fig.rendu()


# --------------------------------------------------------------------------- oiseaux
CORBEAU = ["nuit_1", "nuit_1", "nuit_2", "ciel_1", "gris_1", "ciel_2"]
PIGEON = ["gris_1", "gris_2", "gris_3", "gris_4", "ciel_2", "gris_5"]
BLANC = ["gris_2", "gris_4", "gris_5", "ciel_4", "ciel_4"]
PLUMES = ["brun_1", "brun_2", "roux_1", "roux_2", "roux_3", "roux_4", "roux_5"]

# long : longueur bec-queue (m) ; corps (rx, ry px) ; cou px ; pattes px ; bec (long px, forme) ;
# queue px ; aile (envergure px, corde px)
OISEAUX = {
    "corbeau": dict(W=56, H=48, corps=(6.5, 4.2), cou=2, pattes=6, bec=(5, "fort"), queue=8, aile=(38, 8),
                    dos=(CORBEAU, 2), ventre=(CORBEAU, 2), tete=(CORBEAU, 2), bec_c=NOIR, pattes_c=NOIR),
    "choucas": dict(W=40, H=36, corps=(4.6, 3.2), cou=1.5, pattes=5, bec=(3, "fort"), queue=5, aile=(22, 6),
                    dos=(CORBEAU, 2), ventre=(CORBEAU, 2), tete=(PIGEON, 3), bec_c=NOIR, pattes_c=NOIR, oeil="ciel_4"),
    "perdrix": dict(W=36, H=32, corps=(5.0, 3.8), cou=1, pattes=3.5, bec=(2, "court"), queue=3, aile=(16, 6),
                    dos=(GRIS_BRUN, 3), ventre=(PIGEON, 3), tete=(FAUVE, 3), bec_c=CORNE, pattes_c=SABLE, marque="flancs_roux"),
    "pigeon_ramier": dict(W=40, H=36, corps=(5.4, 3.8), cou=1.5, pattes=3.5, bec=(2.2, "court"), queue=6, aile=(24, 7),
                          dos=(PIGEON, 3), ventre=(PIGEON, 4), tete=(PIGEON, 3), bec_c=SABLE, pattes_c=["fruit_1", "fruit_2"], marque="collier"),
    "outarde": dict(W=80, H=80, corps=(10, 7), cou=9, pattes=14, bec=(4, "court"), queue=6, aile=(70, 14),
                    dos=(FAUVE, 3), ventre=(BLANC, 2), tete=(PIGEON, 4), bec_c=CORNE, pattes_c=SABLE, marque="barres"),
    "ganga": dict(W=36, H=32, corps=(5.0, 3.6), cou=1, pattes=2.5, bec=(1.8, "court"), queue=5, aile=(19, 6),
                  dos=(SABLE, 2), ventre=(SABLE, 3), tete=(FAUVE, 4), bec_c=CORNE, pattes_c=SABLE, marque="barres"),
    "heron": dict(W=72, H=80, corps=(8, 5), cou=16, pattes=20, bec=(9, "long"), queue=4, aile=(58, 14),
                  dos=(PIGEON, 3), ventre=(BLANC, 2), tete=(BLANC, 3), bec_c=SABLE, pattes_c=SABLE, marque="huppe"),
    "goeland": dict(W=56, H=52, corps=(7, 4.4), cou=2, pattes=5, bec=(4, "crochet"), queue=5, aile=(45, 9),
                    dos=(PIGEON, 4), ventre=(BLANC, 3), tete=(BLANC, 3), bec_c=SABLE, pattes_c=["fruit_1", "fruit_2"], bouts_ailes=True),
    "buse": dict(W=64, H=48, corps=(8, 4.2), cou=1, pattes=4, bec=(3.5, "crochet"), queue=8, aile=(38, 11),
                 dos=(PLUMES, 3), ventre=(CREME, 2), tete=(PLUMES, 3), bec_c=CORNE, pattes_c=SABLE, rapace=True),
    "vautour": dict(W=112, H=96, corps=(14, 7), cou=7, pattes=6, bec=(6, "crochet"), queue=10, aile=(83, 20),
                    dos=(PLUMES, 2), ventre=(PLUMES, 3), tete=(BLANC, 2), bec_c=CORNE, pattes_c=PIGEON, rapace=True, collerette=True),
}


def oiseau(P, nom, graine=6):
    """Oiseaux qui marchent : ligne 0 repos (4 images : picore, regarde), ligne 1 marche (4),
    ligne 2 vol (6 battements). Rapaces : ligne 0 vol (8), ligne 1 plané (4)."""
    s = OISEAUX[nom]
    if s.get("rapace"):
        lignes = [[_oiseau(P, s, "vol", i, 8, graine) for i in range(8)], [_oiseau(P, s, "plane", i, 4, graine) for i in range(4)]]
    else:
        lignes = [[_oiseau(P, s, e, i, n, graine) for i in range(n)] for e, n in (("repos", 4), ("marche", 4), ("vol", 6))]
    return _feuille(lignes, s["W"], s["H"])


def _aile(fig, s, cx, cy, a, pli, loin, graine):
    env, corde = s["aile"]
    L = env * 0.5 * (1 - 0.35 * pli) * (0.85 if loin else 1.0)
    sx, sy = cx + (0 if loin else 2), cy - (2.5 if loin else 1.5)
    sg = 1 if a >= 0 else -1
    hb = max(0.12, abs(a))
    poignet = (sx + 1 - 3 * pli, sy - sg * L * 0.5 * hb)
    bout = (sx - L * 0.35 - 5 * pli, sy - sg * L * hb)
    c = corde * (1 - 0.4 * pli)
    contour = [(sx + 3, sy), poignet, bout, (bout[0] - 3, bout[1] + sg * 1.5), (poignet[0] - c, poignet[1] + sg * 2.0), (sx - c - 1, sy + sg * 1.5)]
    R, rb = s["dos"]
    z = 1 if loin else 20
    fig.ajoute(fig.masque_lisse(contour, 3), R, rb - (1 if loin else 0), z, "aile%d" % loin, texture="plumes", ancre=(sx, sy), graine=graine)
    for k in range(5):
        t = 0.55 + 0.11 * k
        x = poignet[0] + (bout[0] - poignet[0]) * t - 1
        y = poignet[1] + (bout[1] - poignet[1]) * t
        fig.trait((x, y), (x - 3.5, y + sg * 0.8), R[0] if not s.get("bouts_ailes") else "nuit_1")
    if s.get("bouts_ailes"):
        fig.ajoute(fig.masque_ellipse(bout[0], bout[1], 2.5, 2.0), NOIR, 2, z + 0.1, "aile%d" % loin, plat=True)
        fig.pixel(bout[0], bout[1], "ciel_4")


def _oiseau(P, s, etat, i, n, graine):
    W, H = s["W"], s["H"]
    fig = Figure(P, W, H)
    sol = H - 2
    f = i / n
    rx, ry = s["corps"]
    vol = etat in ("vol", "plane")
    cx = W / 2 - 1
    if vol:
        cy = H * 0.55 + (1.5 * math.sin(2 * math.pi * f) if etat == "vol" else 0.5 * math.sin(2 * math.pi * f))
        incl = 0.0
    else:
        cy = sol - s["pattes"] - ry * 0.8
        incl = -0.3 if s["cou"] > 6 else -0.4
        if etat == "marche":
            cy -= 0.6 * abs(math.sin(2 * math.pi * f))
    a = math.cos(2 * math.pi * f) if etat == "vol" else 0.45 + 0.08 * math.sin(2 * math.pi * f)
    pli = max(0.0, math.sin(2 * math.pi * f)) * 0.9 if etat == "vol" else 0.0
    if vol:
        _aile(fig, s, cx, cy, a, pli, True, graine)
    # pattes (posées) ou repliées (vol)
    Pc = s["pattes_c"]
    if not vol:
        for k, (dec, z) in enumerate(((math.pi, 4), (0.0, 12))):
            ph = 2 * math.pi * f + dec
            pas = 0.35 * math.sin(ph) if etat == "marche" else (0.08 if k else -0.05)
            hanche = (cx - 0.5, cy + ry * 0.6)
            genou = (hanche[0] + math.sin(pas) * s["pattes"] * 0.5, hanche[1] + s["pattes"] * 0.5)
            pied = (hanche[0] + math.sin(pas) * s["pattes"], sol - (1.5 * max(0.0, -math.cos(ph)) if etat == "marche" else 0))
            fig.trait(hanche, genou, Pc[-2] if k else Pc[0])
            fig.trait(genou, pied, Pc[-2] if k else Pc[0])
            fig.trait((pied[0] - 1, pied[1]), (pied[0] + 2.5, pied[1]), Pc[0])
    else:
        fig.trait((cx - 2, cy + ry * 0.8), (cx - 5, cy + ry), Pc[-1])
    # queue
    R, rb = s["dos"]
    lq = s["queue"]
    ca, sa = math.cos(incl), math.sin(incl)

    def cp(u, v):
        return (cx + u * ca - v * sa, cy + u * sa + v * ca)
    queue = [cp(-rx * 0.6, -ry * 0.5), cp(-rx - lq, -ry * 0.1 - (lq * 0.3 if not vol else 0)), cp(-rx - lq - 0.5, ry * 0.25),
             cp(-rx * 0.6, ry * 0.4)]
    fig.ajoute(fig.masque_lisse(queue, 2), R, rb - 1, 8, "queue", texture="plumes", ancre=(cx, cy), graine=graine)
    # corps
    corps = [cp(-rx, 0), cp(-rx * 0.5, -ry), cp(rx * 0.4, -ry * 1.05), cp(rx, -ry * 0.3), cp(rx * 0.8, ry * 0.7), cp(0, ry), cp(-rx * 0.7, ry * 0.6)]
    fig.ajoute(fig.masque_lisse(corps, 4), R, rb, 10, "corps", texture="plumes", ancre=(cx, cy), graine=graine)
    VR, vb = s["ventre"]
    fig.ajoute(fig.masque_lisse([cp(-rx * 0.4, ry * 0.2), cp(rx * 0.85, -ry * 0.1), cp(rx * 0.75, ry * 0.7), cp(0, ry * 0.95), cp(-rx * 0.5, ry * 0.6)], 3),
               VR, vb, 10.5, "corps", texture="plumes", ancre=(cx, cy), graine=graine + 1)
    # aile repliée au repos
    if not vol:
        ail = [cp(-rx * 0.1, -ry * 0.85), cp(rx * 0.5, -ry * 0.6), cp(rx * 0.3, ry * 0.2), cp(-rx - lq * 0.6, ry * 0.05), cp(-rx * 0.8, -ry * 0.5)]
        fig.ajoute(fig.masque_lisse(ail, 3), R, rb, 11, "aile", texture="plumes", ancre=(cx, cy), graine=graine + 2)
        for k in range(3):
            p = cp(-rx * 0.2 - k * rx * 0.3, -ry * 0.1 + k * 0.4)
            fig.trait(p, (p[0] - 3, p[1] + 0.5), R[max(0, rb - 2)])
    marque = s.get("marque")
    if marque == "flancs_roux":
        for k in range(3):
            p = cp(-rx * 0.1 + k * 1.8, ry * 0.35)
            fig.trait(p, (p[0] - 1, p[1] + 1.5), "roux_3")
    elif marque == "barres":
        for k in range(4):
            p = cp(-rx * 0.7 + k * rx * 0.4, -ry * 0.5)
            fig.trait(p, (p[0] + 1.5, p[1] + 0.6), R[max(0, rb - 2)])
    # cou et tête
    picore = (etat == "repos" and i in (1, 2))
    cou = s["cou"]
    TR, tb = s["tete"]
    if vol:
        tx, ty = cp(rx + 1.5 + cou * 0.6, -ry * 0.4)
    else:
        ang_cou = -1.2 if cou > 6 else -0.8
        tx, ty = cp(rx * 0.75 + math.cos(ang_cou) * cou, -ry * 0.5 + math.sin(ang_cou) * cou)
        if picore:
            tx, ty = tx + 2 + cou * 0.2, sol - 3 if cou <= 6 else ty + cou * 0.6
        elif etat == "marche":
            tx += 0.8 * math.sin(4 * math.pi * f)
    rt = max(2.2, ry * 0.62)
    if cou > 1.5:
        fig.ajoute(fig.masque_membre([cp(rx * 0.7, -ry * 0.4), (tx - 0.5, ty + 0.5)], [max(1.4, ry * 0.45), max(1.1, rt * 0.55)]),
                   TR, tb, 12, "tete", texture="plumes", ancre=(tx, ty), graine=graine)
    fig.ajoute(fig.masque_ellipse(tx, ty, rt, rt * 0.9), TR, tb, 13, "tete", texture="plumes", ancre=(tx, ty), graine=graine)
    if s.get("collerette"):
        b = cp(rx * 0.75, -ry * 0.55)
        fig.ajoute(fig.masque_ellipse(b[0], b[1], 3.8, 3.0), BLANC, 2, 12.5, "tete", texture="plumes", ancre=b, graine=graine)
    if marque == "collier":
        b = cp(rx * 0.85, -ry * 0.75)
        fig.pixel(b[0], b[1], "ciel_4")
        fig.pixel(b[0] + 1, b[1], "ciel_4")
    if marque == "huppe":
        fig.trait((tx - 1, ty - 0.5), (tx - 6, ty + 0.5), "nuit_1")
    # bec
    lb, forme = s["bec"]
    B = s["bec_c"]
    pointe_y = ty + (rt * 0.25 if picore else 0)
    if forme == "long":
        m = fig.masque_poly([(tx + rt - 0.8, ty - 0.8), (tx + rt + lb, pointe_y + 0.6), (tx + rt - 0.8, ty + 1.0)])
    elif forme == "crochet":
        m = fig.masque_poly([(tx + rt - 1, ty - 1.2), (tx + rt + lb * 0.7, ty - 1.0), (tx + rt + lb, ty + 0.6), (tx + rt + lb * 0.8, ty + 1.4),
                             (tx + rt + lb * 0.5, ty + 0.8), (tx + rt - 1, ty + 1.2)])
    else:
        m = fig.masque_poly([(tx + rt - 1, ty - 1.2 if forme == "fort" else ty - 0.8), (tx + rt + lb, pointe_y + 0.3), (tx + rt - 1, ty + 1.2)])
    fig.ajoute(m, B, len(B) - 2, 14, "bec", plat=True)
    # oeil
    oe = (tx + rt * 0.25, ty - rt * 0.25)
    cl = (etat == "repos" and i == 3)
    fig.pixel(oe[0], oe[1], s.get("oeil", "nuit_1") if not cl else TR[max(0, tb - 1)])
    if not cl and s.get("oeil"):
        fig.pixel(oe[0] + 1, oe[1], "nuit_1")
    if vol:
        _aile(fig, s, cx, cy, a, pli, False, graine)
    return fig.rendu()


def hibou(P, graine=8):
    """Grand-duc perché : ligne 0 « guet », 6 images (tourne la tête, cligne, aigrettes qui bougent)."""
    W, H = 32, 40
    R = PLUMES
    out = []
    for i in range(6):
        fig = Figure(P, W, H)
        sol = H - 2
        cx = 15
        tourne = [0, 0, 1, 1, 0, -1][i]
        corps = [(cx - 6, sol - 2), (cx - 7, sol - 12), (cx - 4, sol - 19), (cx + 4, sol - 19), (cx + 6.5, sol - 11), (cx + 5, sol - 2)]
        fig.ajoute(fig.masque_lisse(corps, 4), R, 3, 10, "corps", texture="plumes", ancre=(cx, sol), graine=graine)
        fig.ajoute(fig.masque_lisse([(cx - 2, sol - 3), (cx - 2, sol - 15), (cx + 5, sol - 15), (cx + 5.5, sol - 4)], 3), CREME, 2, 11,
                   "corps", texture="plumes", ancre=(cx, sol), graine=graine + 1)
        for k in range(4):
            fig.trait((cx, sol - 5 - k * 3), (cx + 4, sol - 6 - k * 3), "roux_1")
        aile = [(cx - 7, sol - 4), (cx - 7.5, sol - 15), (cx - 3, sol - 17), (cx - 1, sol - 6)]
        fig.ajoute(fig.masque_lisse(aile, 3), R, 2, 12, "aile", texture="plumes", ancre=(cx, sol), graine=graine + 2)
        tx, ty = cx + 0.5 + tourne, sol - 23
        fig.ajoute(fig.masque_ellipse(tx, ty, 6.5, 5.5), R, 3, 13, "tete", texture="plumes", ancre=(tx, ty), graine=graine)
        fig.ajoute(fig.masque_ellipse(tx + 0.5 + tourne, ty + 0.5, 4.8, 3.6), CREME, 2, 13.5, "tete")
        for dx in (-1, 1):   # aigrettes
            b = (tx + dx * 3.5 + tourne, ty - 4)
            fig.ajoute(fig.masque_membre([b, (b[0] + dx * 1.5, b[1] - 4 - (i % 2))], [1.4, 0.6]), R, 2, 14, "aigrette")
        cligne = i == 4
        for dx in (-2.2, 2.2):
            ex = tx + dx + tourne * 1.5
            if cligne:
                fig.trait((ex - 1, ty), (ex + 1, ty), "roux_2")
            else:
                fig.pixel(ex - 0.5, ty, "feu_2" if False else "sable_3")
                fig.pixel(ex + 0.5, ty, "nuit_1")
        fig.pixel(tx + tourne * 1.5, ty + 1.5, "gris_2")
        fig.trait((cx - 2, sol), (cx + 4, sol), "sable_1")   # serres
        out.append(fig.rendu())
    return _feuille([out], W, H)


def chauve_souris(P, graine=9):
    """Chauve-souris en vol : 6 images, ailes de peau tendues sur les doigts."""
    W, H = 32, 24
    out = []
    for i in range(6):
        fig = Figure(P, W, H)
        f = i / 6
        a = math.cos(2 * math.pi * f)
        cx, cy = 16, 12 + math.sin(2 * math.pi * f)
        for loin in (True, False):
            sg = 1 if a >= 0 else -1
            hb = max(0.15, abs(a))
            ep = (cx + (0 if loin else 1), cy - 1)
            poignet = (cx - 2 + (-1 if loin else 0), cy - sg * 6 * hb)
            d1 = (cx - 8, cy - sg * 9 * hb + sg * 1)
            d2 = (cx - 11, cy - sg * 4 * hb + sg * 1.5)
            mem = [ep, poignet, d1, (cx - 7.5, cy - sg * 5 * hb + sg * 2.5), d2, (cx - 5, cy + sg * 1)]
            fig.ajoute(fig.masque_poly(mem), BRUN, 2 if loin else 3, 1 if loin else 20, "aile%d" % loin, contraste=0.7)
            fig.trait(poignet, d1, "brun_1")
            fig.trait(poignet, d2, "brun_1")
        fig.ajoute(fig.masque_ellipse(cx, cy, 4, 2.6), BRUN, 3, 10, "corps", texture="poil_court", ancre=(cx, cy), graine=graine)
        fig.ajoute(fig.masque_ellipse(cx + 4, cy - 0.5, 2.2, 2.0), BRUN, 3, 11, "tete")
        fig.ajoute(fig.masque_poly([(cx + 3, cy - 2), (cx + 3.5, cy - 5), (cx + 5, cy - 2)]), BRUN, 2, 12, "oreille")
        fig.pixel(cx + 5, cy - 1, "nuit_1")
        out.append(fig.rendu())
    return _feuille([out], W, H)


# --------------------------------------------------------------------------- poissons
ARGENT = ["gris_1", "gris_2", "gris_3", "gris_4", "gris_5", "ciel_4"]
VERDATRE = ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4"]
DORE = ["brun_2", "terre_2", "terre_3", "sable_2", "sable_3"]
EAU_SOMBRE = ["nuit_2", "ciel_1", "eau_1", "eau_2", "ciel_4"]

# long (m), haut (fraction de la longueur), dos, flanc, motif
POISSONS = {
    "truite": dict(long=0.42, haut=0.24, dos=(VERDATRE, 2), flanc=(ARGENT, 3), motif="points"),
    "saumon": dict(long=0.75, haut=0.23, dos=(EAU_SOMBRE, 2), flanc=(ARGENT, 4), motif="points_fins"),
    "brochet": dict(long=0.8, haut=0.16, dos=(VERDATRE, 1), flanc=(VERDATRE, 3), motif="taches_claires", museau="bec"),
    "carpe": dict(long=0.6, haut=0.32, dos=(DORE, 1), flanc=(DORE, 3), motif="ecailles", barbillons=True),
    "tanche": dict(long=0.4, haut=0.3, dos=(VERDATRE, 1), flanc=(VERDATRE, 2), motif=None, barbillons=True),
    "bar": dict(long=0.6, haut=0.27, dos=(ARGENT, 2), flanc=(ARGENT, 4), motif="ligne"),
    "maquereau": dict(long=0.35, haut=0.2, dos=(EAU_SOMBRE, 2), flanc=(ARGENT, 4), motif="zebrures"),
    "dorade": dict(long=0.45, haut=0.38, dos=(ARGENT, 2), flanc=(ARGENT, 4), motif="bandeau_dore"),
}


def poisson(P, nom, graine=10):
    """Poisson de profil, 4 images de nage (le corps ondule, la queue bat). Cadre 48 x 24 pixels fins."""
    s = POISSONS[nom]
    W, H = 48, 24
    out = []
    for i in range(4):
        fig = Figure(P, W, H)
        f = i / 4
        L = s["long"] * M
        h = L * s["haut"]
        x0 = (W - L) / 2 + 1
        cy = H / 2
        ond = lambda t: 1.2 * math.sin(2 * math.pi * (f - t * 0.8)) * t * t   # ondulation, ample vers la queue
        haut, bas = [], []
        for k in range(9):
            t = k / 8
            x = x0 + L * 0.82 * (1 - t)
            e = h / 2 * math.sin(math.pi * (0.12 + 0.88 * (1 - t))) ** 0.7 * (0.35 if t > 0.92 else 1)
            if s.get("museau") == "bec" and t < 0.15:
                e *= 0.75
            haut.append((x, cy - e + ond(t)))
            bas.append((x, cy + e * 0.95 + ond(t)))
        corps = haut + bas[::-1]
        R, rb = s["flanc"]
        fig.ajoute(fig.masque_lisse(corps, 3), R, rb, 10, "corps", texture="plumes" if s["motif"] == "ecailles" else None,
                   ancre=(x0, cy), graine=graine, contraste=1.1)
        D, db = s["dos"]
        dos = haut + [(p[0], p[1] + h * 0.32) for p in haut[::-1]]
        fig.ajoute(fig.masque_poly(dos), D, db, 10.5, "corps", ancre=(x0, cy))
        # queue en fourche
        qx, qy = x0 + L * 0.82 * 0 + 0, cy + ond(1.0)
        bat = 2.0 * math.sin(2 * math.pi * f)
        fig.ajoute(fig.masque_poly([(x0 + 2, qy - 1), (x0 - L * 0.16 + bat * 0.3, qy - h * 0.55 + bat), (x0 - L * 0.08, qy),
                                    (x0 - L * 0.16 + bat * 0.3, qy + h * 0.55 + bat), (x0 + 2, qy + 1)]), D, db + 1, 9, "queue")
        # nageoires dorsale et pectorale
        d0 = haut[4]
        fig.ajoute(fig.masque_poly([d0, (d0[0] - L * 0.08, d0[1] - h * 0.35), (d0[0] - L * 0.16, d0[1] + 0.5)]), D, db, 9, "nageoire")
        pc = (x0 + L * 0.62, cy + h * 0.2)
        fig.ajoute(fig.masque_poly([pc, (pc[0] - L * 0.1, pc[1] + h * 0.3 + 0.8 * math.sin(2 * math.pi * f)), (pc[0] - L * 0.04, pc[1] - 0.5)]),
                   R, rb - 1, 12, "nageoire", plat=True)
        # motif
        mo = s["motif"]
        import random
        r = random.Random(graine + sum(map(ord, nom)))
        if mo in ("points", "points_fins", "taches_claires"):
            for _ in range(int(L / 3)):
                t = r.uniform(0.15, 0.85)
                k = int(t * 8)
                x = x0 + L * 0.82 * (1 - t)
                y = haut[k][1] + r.uniform(0.2, 0.6) * h
                fig.pixel(x, y, "nuit_2" if mo != "taches_claires" else "vegetation_4")
        elif mo == "ligne":
            fig.trait((x0 + L * 0.1, cy + 0.2 + ond(0.85)), (x0 + L * 0.72, cy - h * 0.15), "gris_2")
        elif mo == "zebrures":
            for k in range(1, 7):
                p = haut[k]
                fig.trait(p, (p[0] + 1.2, p[1] + h * 0.35), "nuit_2")
        elif mo == "bandeau_dore":
            fig.trait((x0 + L * 0.66, cy - h * 0.3), (x0 + L * 0.7, cy - h * 0.1), "sable_2")
        # oeil, bouche, opercule, barbillons
        tete = (x0 + L * 0.82 - h * 0.35, cy - h * 0.12)
        fig.pixel(tete[0], tete[1], "nuit_1")
        fig.pixel(tete[0] - 1, tete[1], "ciel_4")
        fig.trait((tete[0] - h * 0.3, cy - h * 0.3), (tete[0] - h * 0.4, cy + h * 0.3), R[max(0, rb - 2)])
        if s.get("barbillons"):
            fig.trait((x0 + L * 0.82, cy + h * 0.1), (x0 + L * 0.82 - 1, cy + h * 0.1 + 2), D[db])
        out.append(fig.rendu())
    return _feuille([out], W, H)
