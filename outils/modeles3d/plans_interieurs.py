"""Les plans des grands bâtiments, étage par étage : murs, portes, fenêtres, meubles, escaliers, ascenseurs.
python plans_interieurs.py [--verifie] : écrit data/carte/plans_interieurs.json (les murs que l'on touche) ; grands_interieurs.py
en tire les murs que l'on voit. Mesures en mètres depuis le milieu de la porte : x vers la droite, y vers nous (le fond est
négatif) ; le JSON est en unités du monde (16 par mètre)."""
import json
import os
import sys
import numpy as np
from mobilier import MOBILIER, TOURNE

ICI = os.path.dirname(os.path.abspath(__file__))
U, EP = 16., .14                      # unités par mètre ; épaisseur des cloisons
NIVEAU = 3.2                          # d'un étage à l'autre
CAGE, VOLEE, PALIER = 2.8, 3.2, 1.4   # l'escalier : largeur des deux volées, longueur d'une volée, profondeur du palier
CORPS = .25

# Comment on se tient à ce meuble : [geste, x, y, angle], depuis son milieu (pour les habitants).
GENS = {
    "canape": [["chaise", -.45, .10, 0], ["chaise", .45, .10, 0]], "fauteuil": [["chaise", 0, .05, 0]], "chaise": [["chaise", 0, 0, 0]], "tabouret": [["chaise", 0, 0, 0]],
    "banc_public": [["chaise", -.4, .05, 0], ["chaise", .4, .05, 0]], "banc_bois": [["chaise", -.5, 0, 0], ["chaise", .5, 0, 0]], "banc_dossier": [["chaise", -.6, .05, 0], ["chaise", .6, .05, 0]], "banc_eglise": [["chaise", -.7, .05, 0], ["chaise", .2, .05, 0]], "banc_pierre": [["chaise", 0, 0, 0]],
    "table_manger": [["table", -.42, .62, 180], ["table", .42, -.62, 0]], "table_cafe": [["table", 0, .56, 180], ["table", 0, -.56, 0]], "table_longue": [["table", -.8, .78, 180], ["table", .6, -.78, 0]], "table_conseil": [["table", -.8, .78, 180], ["table", .6, -.78, 0]],
    "lit_double": [["couche", -.36, 0, 0]], "lit_simple": [["couche", 0, 0, 0]], "lit_hopital": [["couche", 0, 0, 0]], "lit_hotel_dieu": [["couche", 0, 0, 0]],
    "table_telegraphe": [["table", -.15, -.42, 0]], "bureau_chaise": [["table", 0, -.36, 0]], "pupitre_copiste": [["table", 0, -.42, 0]], "poste_ecrans": [["table", -.45, -.48, 0], ["table", .45, -.48, 0]], "table_studio": [["table", 1.18, .65, 241]],
    "cuisine": [["debout", 0, .7, 180]], "guichet": [["debout", -1.2, -.7, 0], ["debout", 1.2, .7, 180]], "accueil": [["debout", 0, -.7, 0]], "caisse_magasin": [["debout", 0, -.7, 0]], "comptoir": [["debout", 0, -.7, 0]],
    "etabli": [["travaille", 0, .7, 180]], "tour_metal": [["travaille", 0, .7, 180]], "metier_mecanique": [["travaille", 0, 1.0, 180]], "metier_tisser": [["table", 0, .95, 180]], "enclume": [["travaille", .2, .65, 180]], "paillasse": [["travaille", 0, .7, 180]], "pupitre": [["travaille", 0, .7, 180]], "etal": [["debout", 0, -.85, 0]], "meules": [["travaille", 1.25, 0, 270]], "machine_puces": [["travaille", .6, 1.0, 180]],
    "bac_culture": [], "bacs_culture": [["travaille", 0, .7, 180]], "potager": [["travaille", 0, .8, 180]], "jardiniere": [["travaille", 0, .7, 180]], "piano": [["table", 0, .62, 180]], "foyer_forge": [["travaille", 0, 1.2, 180]], "presse_imprimer": [["travaille", .95, .2, 270]],
}


class Plan:
    def __init__(s, nom, l, p, mur, sol, h=NIVEAU, pied=None, zoom=None, porte=True, air=False, plinthe="4a3524", portes_c="5a3a26", lampe="ffdcae"):
        s.nom, s.l, s.p, s.mur, s.sol, s.h, s.pied, s.zoom, s.porte, s.air = nom, l, p, mur, sol, h, pied, zoom or (2.0 if l * p > 110 else 2.4), porte, air
        s.plinthe, s.portes_c, s.lampe = plinthe, portes_c, lampe
        s.cl, s.fen, s.mob, s.plein, s.esc, s.postes, s.lampes, s.asc = [], [], [], [], None, [], [], None
        s.salles = []                  # (x0, y0, x1, y1)
        s.m = None                     # miroir : (x de gauche, largeur)

    # ------------------------------------------------ poser
    def places(s):
        """Où se tiennent les gens (scripts/occupants.gd) : [x, y, geste, sens], 90 degrés = tourné vers nous."""
        R = []
        for nom, x, y, rot in s.mob:
            for g, dx, dy, a in GENS.get(nom, GENS.get(nom.rstrip("0123456789"), [])):
                if g == "couche":
                    continue
                r = np.radians(rot)
                c, n = np.cos(r), np.sin(r)
                R.append([round(float(x + dx * c + dy * n) * U, 1), round(float(y - dx * n + dy * c) * U, 1), g, int((90 - (a + rot)) % 360)])
        return R

    def _x(s, x):
        return x if s.m is None else s.m[0] + (x if not s.m[2] else s.m[1] - x)

    def cloison(s, x0, y0, x1, y1, portes=(), l=1.05, libre=False, bas=None, numero=None):
        """Un mur droit, ses portes (place le long du mur, en mètres). libre : un passage sans cadre ; bas : un muret."""
        a, b = s._x(x0), s._x(x1)
        q = list(portes)
        if x0 != x1:                                             # portes données en x
            q = [s._x(v) for v in q]
        s.cl.append({"a": (min(a, b), min(y0, y1)), "b": (max(a, b), max(y0, y1)), "portes": sorted(q), "l": l, "libre": libre, "bas": bas, "numero": numero})

    def fenetre(s, cote, t, l=1.3, y0=.95, y1=2.35, rideau=None):
        """cote : n (fond), s (devant), o, e ; t : place le long du mur."""
        if cote in "ns":
            t = s._x(t)
        elif s.m is not None and s.m[2]:
            cote = {"o": "e", "e": "o"}[cote]
        s.fen.append((cote, t, l, y0, y1, rideau))

    def meuble(s, nom, x, y, rot=0):
        if s.m is not None and s.m[2]:
            rot = -rot
        s.mob.append((nom, s._x(x), y, int(rot) % 360))

    def miroir(s, x0=None, l=0., oui=True):
        s.m = None if x0 is None else (x0, l, oui)

    def salle(s, x0, y0, x1, y1):
        return Salle(s, x0, y0, x1, y1)

    def bloc(s, x0, y0, x1, y1):
        """Une masse pleine (gaine, conduit) : des murs, rien dedans."""
        a, b = sorted((s._x(x0), s._x(x1)))
        s.plein.append((a, min(y0, y1), b, max(y0, y1)))

    def escalier(s, x, y, haut, bas):
        """Milieu du devant de la cage ; elle s'enfonce vers le fond."""
        s.esc = (x, y, bool(haut), bool(bas))

    def ascenseur(s, x, y):
        s.meuble("ascenseur", x, y + .33)
        s.asc = (x, y + .33 + .75)

    def poste(s, x, y):
        s.postes.append((s._x(x), y))

    def lampe_en(s, x, y):
        s.lampes.append((s._x(x), y))

    def marches(s):
        """En quoi sont les marches : bois, pierre ou fer."""
        return "fer" if s.mur[0] in ("brique", "tole", "beton") else "bois" if s.sol[0] == "planche" and not s.nom.startswith(("tour_jardin", "immeuble")) else "pierre"

    # ------------------------------------------------ ce qui arrête
    def murs(s):
        r = []
        for c in s.cl:
            (x0, y0), (x1, y1) = c["a"], c["b"]
            e = EP / 2
            if x0 != x1:
                t = [x0 - e] + [v for q in c["portes"] for v in (q - c["l"] / 2, q + c["l"] / 2)] + [x1 + e]
                r += [(t[i], y0 - e, t[i + 1], y0 + e) for i in range(0, len(t), 2)]
            else:
                t = [y0 - e] + [v for q in c["portes"] for v in (q - c["l"] / 2, q + c["l"] / 2)] + [y1 + e]
                r += [(x0 - e, t[i], x0 + e, t[i + 1]) for i in range(0, len(t), 2)]
        r += s.plein
        if s.esc:
            x, y, h, b = s.esc
            d = CAGE / 2
            f = y - VOLEE - PALIER
            r += [(x - d - EP, f, x - d, y), (x + d, f, x + d + EP, y), (x - .1, y - VOLEE, x + .1, y)]
            if not h:
                r.append((x - d, y - VOLEE, x - .1, y))
            if not b:
                r.append((x + .1, y - VOLEE, x + d, y))
        return r

    def corps(s):
        """Les meubles qui arrêtent : rectangles et ronds."""
        r, o = [], []
        for nom, x, y, rot in s.mob:
            l, p, h, forme = MOBILIER[nom][2:]
            if forme == "rect":
                if rot % 180 == 90:
                    l, p = p, l
                r.append((x - l / 2, y - p / 2, x + l / 2, y + p / 2, nom))
            elif forme == "rond":
                o.append((x, y, l / 2 * .96, nom))
        return r, o

    def verifie(s):
        """Rien ne se chevauche, on va partout, et jusqu'à chaque meuble."""
        dit = []
        murs, (rs, os_) = s.murs(), s.corps()
        for k, a in enumerate(rs):
            if a[0] < -s.l / 2 - .03 or a[2] > s.l / 2 + .03 or a[1] < -s.p - .03 or a[3] > .03:
                dit.append("%s sort des murs (%.2f %.2f)" % (a[4], (a[0] + a[2]) / 2, (a[1] + a[3]) / 2))
            for m in murs:
                if min(a[2], m[2]) - max(a[0], m[0]) > .04 and min(a[3], m[3]) - max(a[1], m[1]) > .04 and a[4] != "ascenseur":
                    dit.append("%s (%.2f %.2f) dans un mur %s" % (a[4], (a[0] + a[2]) / 2, (a[1] + a[3]) / 2, np.round(m, 2).tolist()))
            for b in rs[k + 1:]:
                if min(a[2], b[2]) - max(a[0], b[0]) > .03 and min(a[3], b[3]) - max(a[1], b[1]) > .03:
                    dit.append("%s et %s se chevauchent (%.2f %.2f)" % (a[4], b[4], (a[0] + a[2]) / 2, (a[1] + a[3]) / 2))
        for i, (x, y, r, n) in enumerate(os_):
            for a in [m + ("mur",) for m in murs] + rs:
                if np.hypot(x - np.clip(x, a[0], a[2]), y - np.clip(y, a[1], a[3])) < r - .05:
                    dit.append("%s (%.2f %.2f) dans %s" % (n, x, y, a[4]))
            for x2, y2, r2, n2 in os_[i + 1:]:
                if np.hypot(x - x2, y - y2) < r + r2 - .05:
                    dit.append("%s et %s se chevauchent" % (n, n2))
            if abs(x) + r > s.l / 2 + .06 or y - r < -s.p - .06 or y + r > .06:
                dit.append("%s sort des murs" % n)
        pas = .125
        X, Z = np.meshgrid(np.arange(-s.l / 2, s.l / 2 + .01, pas), np.arange(-s.p, .01, pas))
        libre = (np.abs(X) <= s.l / 2 - CORPS) & (Z <= -CORPS) & (Z >= -s.p + CORPS)
        for a in murs + rs:
            libre &= np.hypot(X - np.clip(X, a[0], a[2]), Z - np.clip(Z, a[1], a[3])) >= CORPS
        for x, y, r, n in os_:
            libre &= np.hypot(X - x, Z - y) >= r + CORPS
        from scipy.ndimage import label
        q, n = label(libre)
        dep = (0., -.5) if s.porte else (s.esc[0], s.esc[1] + .5)
        j, i = int(round((dep[1] + s.p) / pas)), int(round((dep[0] + s.l / 2) / pas))
        if not libre[j, i]:
            dit.append("l'arrivée est prise")
            return dit
        la = q == q[j, i]
        for k in range(1, n + 1):
            t = q == k
            if k != q[j, i] and t.sum() * pas * pas > .25:
                dit.append("coin fermé de %.1f m² vers (%.1f %.1f)" % (t.sum() * pas * pas, X[t].mean(), Z[t].mean()))
        for a in rs + [(x - r, y - r, x + r, y + r, n) for x, y, r, n in os_]:
            d = np.hypot(X - np.clip(X, a[0], a[2]), Z - np.clip(Z, a[1], a[3]))
            if not (la & (d < .8)).any():
                dit.append("%s (%.2f %.2f) hors d'atteinte" % (a[4], (a[0] + a[2]) / 2, (a[1] + a[3]) / 2))
        for x, y in s.postes + ([s.asc] if s.asc else []):
            if not (la & (np.hypot(X - x, Z - y) < .5)).any():
                dit.append("poste (%.2f %.2f) hors d'atteinte" % (x, y))
        return dit

    def json(s):
        u = lambda *v: [round(float(q) * U, 1) for q in v]
        d = {"largeur": round(s.l * U), "hauteur": round(s.p * U), "mur": round(s.h * U), "zoom": s.zoom, "murs": [u(*m) for m in s.murs()],
             "mob": [[n, *u(x, y), r] for n, x, y, r in s.mob]}
        if s.esc:
            d["escalier"] = u(s.esc[0], s.esc[1]) + [int(s.esc[2]), int(s.esc[3])]
            d["marches"] = s.marches()
        if s.asc:
            d["ascenseur"] = u(*s.asc)
        if s.postes:
            d["postes"] = [u(*q) for q in s.postes]
        pl = s.places()
        if pl:
            d["places"] = pl
        if s.lampes:
            d["lampes"] = [u(*q) for q in s.lampes]
        if s.lampe != "ffdcae":
            d["teinte_lampe"] = s.lampe
        if s.air:
            d["plein_air"] = True
        if not s.porte:
            d["sans_porte"] = True
        return d


class Salle:
    """Une salle : on adosse les meubles à ses murs (n : le fond, s : devant, o : à gauche, e : à droite). t : mètres depuis
    le coin gauche (ou du fond) ; négatif : depuis l'autre coin ; None : au milieu."""
    def __init__(s, p, x0, y0, x1, y1):
        bord = lambda v, ext: 0. if abs(v - ext) < .01 else EP / 2
        if p.m is not None and p.m[2]:
            s.x0 = x0 + bord(p._x(x0), p.l / 2)
            s.x1 = x1 - bord(p._x(x1), -p.l / 2)
        else:
            s.x0 = x0 + bord(p._x(x0), -p.l / 2)
            s.x1 = x1 - bord(p._x(x1), p.l / 2)
        s.y0, s.y1, s.p = y0 + bord(y0, -p.p), y1 - bord(y1, 0.), p
        a, b = sorted((p._x(s.x0), p._x(s.x1)))
        p.salles.append((a, s.y0, b, s.y1))

    def _t(s, t, a, b, l):
        return (a + b) / 2 if t is None else a + t if t >= 0 else b + t

    def n(s, nom, t=None, e=.0):
        l, p = MOBILIER[nom][2:4]
        s.p.meuble(nom, s._t(t, s.x0, s.x1, l), s.y0 + (.03 if MOBILIER[nom][5] == "mur" else p / 2 + .03) + e, 0)

    def s(s, nom, t=None, e=.0):
        l, p = MOBILIER[nom][2:4]
        s.p.meuble(nom, s._t(t, s.x0, s.x1, l), s.y1 - (.03 if MOBILIER[nom][5] == "mur" else p / 2 + .03) - e, 180)

    def o(s, nom, t=None, e=.0):
        l, p = MOBILIER[nom][2:4]
        s.p.meuble(nom, s.x0 + (.03 if MOBILIER[nom][5] == "mur" else p / 2 + .03) + e, s._t(t, s.y0, s.y1, l), 90)

    def e(s, nom, t=None, e=.0):
        l, p = MOBILIER[nom][2:4]
        s.p.meuble(nom, s.x1 - (.03 if MOBILIER[nom][5] == "mur" else p / 2 + .03) - e, s._t(t, s.y0, s.y1, l), 270)

    def c(s, nom, x=0., y=0., rot=0):
        s.p.meuble(nom, (s.x0 + s.x1) / 2 + x, (s.y0 + s.y1) / 2 + y, rot)


# ================================================================== la tour jardin et l'immeuble
ENDUIT = lambda c: ("enduit", c)
PARQUET, CARREAUX = ("planche", "a9794c"), ("carreau", "cfc8b8")
LITS = ("lit_double", "lit_double2", "lit_double3")
CANAPES = ("canape", "canape2", "canape3")
CUISINES = ("cuisine", "cuisine2", "cuisine3")
TAPIS = ("tapis", "tapis2", "tapis3")


def appart_rue(p, x0, y0, k, num, miroir=False, vide=False):
    """Un appartement de 6 x 7,4 m côté rue : entrée, salle de bain, cuisine ouverte, séjour, chambre."""
    p.miroir(x0, 6., miroir)
    y1 = y0 + 7.4
    p.cloison(0, y0, 6, y0, [4.5], numero=num)
    p.cloison(2.9, y0, 2.9, y0 + 2.1, [y0 + 1.15], .95)
    p.cloison(0, y0 + 2.1, 2.9, y0 + 2.1)
    p.cloison(0, y0 + 3.9, 2.9, y0 + 3.9)
    p.cloison(2.9, y0 + 3.9, 2.9, y1, [y0 + 4.65], .95)
    b = p.salle(0, y0, 2.9, y0 + 2.1)
    b.o("baignoire", None)
    b.n("lavabo", 1.55)
    b.s("wc", 1.35)
    c = p.salle(0, y0 + 2.1, 2.9, y0 + 3.9)
    c.n(CUISINES[k % 3], 1.25)
    c.o("frigo", -.36)
    ch = p.salle(0, y0 + 3.9, 2.9, y1)
    s = p.salle(2.9, y0, 6, y1)
    p.fenetre("s", 1.3, rideau=k)
    p.fenetre("s", 4.5, 1.9, .5, rideau=k + 1)
    p.lampe_en(4.4, y0 + 5.2)
    if vide:                                                          # le logement du joueur : il le meuble lui-même
        s.e("plante_pot", -.45)
        s.e("table_manger", 2.9)
        return p.miroir()
    ch.o(LITS[k % 3], 1.72)
    ch.n("armoire", .75)
    if k % 2:
        ch.s("plante_pot2", .4)
    s.e("table_manger" if k % 2 else "table_manger2", 2.9)
    s.e(CANAPES[(k + 1) % 3], 5.35)
    s.c(TAPIS[k % 3], .25, 1.72, 90)
    s.o("television" if k % 3 else "bibliotheque", 6.2)
    s.e("plante_palme" if k % 2 else "plante_pot", -.42)
    s.e("tableau" if k % 2 else "tableau2", 5.35)
    s.e("etagere_murale", 1.0)
    ch.e("tableau2" if k % 2 else "tableau", 2.5)
    p.miroir()


def appart_jardin(p, x0, y0, y1, k, num, miroir=False):
    """Le grand appartement du fond, 8,6 x 6,6 m : deux chambres, salle de bain, séjour en L."""
    p.miroir(x0, 8.6, miroir)
    p.cloison(0, y1, 8.6, y1, [7.3], numero=num)
    p.cloison(8.6, y0 + 4.6, 8.6, y1)
    p.cloison(3.1, y0, 3.1, y1, [y0 + 2.65, y0 + 5.0], .95)
    p.cloison(0, y0 + 3.2, 3.1, y0 + 3.2)
    p.cloison(3.1, y0 + 2.0, 5.1, y0 + 2.0, [4.5], .95)
    p.cloison(5.1, y0, 5.1, y0 + 2.0)
    a = p.salle(0, y0, 3.1, y0 + 3.2)
    a.o(LITS[(k + 1) % 3], 1.5)
    a.s("armoire", .8)
    a.n("plante_pot", .32)
    a.n("tableau2", 1.5)
    e = p.salle(0, y0 + 3.2, 3.1, y1)
    e.o("lit_simple" if k % 2 else "lit_superpose", .62)
    e.s("bureau_chaise", .9)
    e.e("bibliotheque", .62)
    e.c(TAPIS[(k + 1) % 3], .15, -.1, 0)
    b = p.salle(3.1, y0, 5.1, y0 + 2.0)
    b.n("baignoire", None)
    b.o("wc", 1.35)
    b.e("lavabo", 1.2)
    s = p.salle(3.1, y0 + 2.0, 8.6, y1)
    f = p.salle(5.1, y0, 8.6, y0 + 2.0)
    f.n(CUISINES[(k + 1) % 3], 1.3)
    f.n("frigo", -.4)
    s.c("table_manger", 1.0, -1.25, 90)
    s.s(CANAPES[k % 3], 1.7)
    s.c(TAPIS[(k + 2) % 3], -1.1, 1.0)
    s.c("table_basse", -1.1, .75)
    s.o("plante_palme", -.45)
    s.e("television", 2.1)
    s.e("plante_pot", 3.15)
    p.fenetre("n", 1.5, rideau=k)
    p.fenetre("n", 4.1, .7, 1.4)
    p.fenetre("n", 6.4, 1.6, 1.3)
    p.fenetre("o", y0 + 1.5)
    p.fenetre("o", y0 + 4.9, rideau=k + 1)
    p.lampe_en(6.0, y0 + 4.2)
    p.miroir()


def studio(p, x0, y0, y1, k, num, miroir=False):
    """Un deux-pièces de 6 x 4,6 m au fond de l'immeuble."""
    p.miroir(x0, 6., miroir)
    p.cloison(0, y1, 6, y1, [4.9], numero=num)
    p.cloison(2.9, y0, 2.9, y1, [y0 + 3.9], .95)
    p.cloison(0, y0 + 2.75, 1.85, y0 + 2.75)
    p.cloison(1.85, y0 + 2.75, 1.85, y1, [y0 + 3.85], .9)
    c = p.salle(0, y0, 2.9, y0 + 2.75)
    c.o(LITS[k % 3], 1.0)
    c.e("bibliotheque" if k % 2 else "commode", .75)
    b = p.salle(0, y0 + 2.75, 1.85, y1)
    b.o("lavabo", .45)
    b.o("wc", 1.3)
    s = p.salle(2.9, y0, 6, y1)
    s.n(CUISINES[k % 3], 1.3)
    s.c("table_manger2" if k % 2 else "table_manger", .78, -.15)
    s.o("fauteuil", 2.6)
    s.o("tableau2", 2.05)
    p.fenetre("n", 1.4, rideau=k)
    p.fenetre("n", 4.4, 1.4, 1.3)
    p.fenetre("o", y0 + 1.2)
    p.lampe_en(4.4, y0 + 2.4)
    p.miroir()


def coeur(p, g, haut, bas, devant, fond, x=3.4):
    """Le noyau : la cage d'escalier au milieu, l'ascenseur à sa gauche, la gaine à sa droite."""
    d = CAGE / 2 + EP
    p.escalier(0, fond + VOLEE + PALIER, haut, bas)
    p.bloc(-x, fond, -d, fond + VOLEE + PALIER)
    p.bloc(d, fond, x, fond + VOLEE + PALIER)
    p.ascenseur(-(x + d) / 2 + (.06 if x > 3.2 else 0), fond + VOLEE + PALIER)


def tour_etage(n):
    k = n
    p = Plan("tour_jardin_%s" % "abc"[n % 3], 24, 16, ENDUIT(("e3dccb", "dfe2d4", "e6d8c4")[n % 3]), PARQUET, pied=("enduit", ("7d9074", "8a7a5e", "6f8a8a")[n % 3], 1.0), porte=False)
    coeur(p, 1, True, True, -11.4, -16)
    appart_jardin(p, -12, -16, -9.4, k, 1)
    appart_jardin(p, 3.4, -16, -9.4, k + 1, 2, True)
    for i in range(4):
        appart_rue(p, -12 + 6 * i, -7.4, k + i, 3 + i, i % 2 == 1, n == 0 and i == 2)
    for i in range(1, 4):
        p.cloison(-12 + 6 * i, -7.4, -12 + 6 * i, 0)
    p.fenetre("o", -8.4, 1.2, .3)
    p.fenetre("e", -8.4, 1.2, .3)
    for y in (-6.0, -1.6):
        p.fenetre("o", y)
        p.fenetre("e", y)
    c = p.salle(3.4 - 2.0, -11.4, 3.4, -9.4)
    p.meuble("plante_palme", 2.95, -10.95)
    for x in (-11, -7, 7, 11):                                       # jamais sur un mur qu'on voit de dos : il s'efface, elles flotteraient
        p.meuble("applique", x, -9.36 + EP / 2, 0)
    for x in (-8.5, 0, 8.5):
        p.lampe_en(x, -8.4)
    return p


def tour_hall():
    p = Plan("tour_jardin_hall", 24, 16, ENDUIT("ddd8c8"), ("carreau", "bdb49e"), pied=("enduit", "6f8a72", 1.0))
    coeur(p, 1, True, False, -11.4, -16)
    p.cloison(-12, -9.4, -3.4, -9.4, [-7.0], 1.6, libre=True)           # la salle commune
    p.cloison(-3.4, -11.4, -3.4, -9.4)
    p.cloison(3.4, -9.4, 12, -9.4, [7.0], 1.6, libre=True)              # la serre des habitants
    p.cloison(3.4, -11.4, 3.4, -9.4)
    p.cloison(-5.2, -7.2, -5.2, 0, [-3.6], 1.6, libre=True)             # le café
    p.cloison(-12, -7.2, -5.2, -7.2)
    p.cloison(5.2, -7.2, 5.2, 0, [-5.9, -2.0], 1.1)                      # la laverie, les vélos
    p.cloison(5.2, -7.2, 12, -7.2)
    p.cloison(5.2, -4.0, 12, -4.0)
    h = p.salle(-5.2, -7.2, 5.2, 0)
    h.o("accueil", 1.6, .9)
    h.e("boites_lettres", 2.9)
    h.c("tapis", 0, .6)
    for s in (-1, 1):
        p.meuble("bac_arbre" if s < 0 else "bac_arbre2", s * 2.6, -.75)
    h.o("banc_public", -1.3)
    h.c("canape", 2.6, .1, 180)
    p.meuble("plante_palme", 3.0, -10.8)
    c = p.salle(-12, -7.2, -5.2, 0)
    c.n("caisse_magasin", 1.2, .75)
    c.n("etagere_murale", 1.2)
    c.n("etal_boutique", 3.3)
    c.n("plante_palme", -.5)
    for x, y in ((1.2, 4.0), (3.4, 3.6), (1.2, 5.9), (3.6, 5.8)):
        p.meuble("table_cafe", c.x0 + x, c.y0 + y)
    c.o("tableau", 4.0)
    l = p.salle(5.2, -7.2, 12, -4.0)
    for i in range(5):
        l.n("machine_laver", 2.2 + i * .8)
    l.s("banc_bois", 3.6)
    l.e("linges", -.8)
    v = p.salle(5.2, -4.0, 12, 0)
    for i in range(6):
        v.n("velo" if i % 2 else "velo2", 1.3 + i * .92)
    v.s("etabli", 4.6)
    a = p.salle(-12, -16, -3.4, -9.4)
    a.c("table_longue", -1.4, -.2)
    a.n("cuisine2", 1.6)
    a.n("frigo", 3.3)
    a.n("etagere_livres", -1.1)
    a.e("piano", 2.6)
    a.o("plante_palme", -.5)
    a.o("tapisserie", 3.0)
    g = p.salle(3.4, -16, 12, -9.4)
    for i in range(3):
        g.n("bacs_culture", 1.5 + i * 2.7)
    for i in range(2):
        g.c("jardiniere" if i else "potager", -1.9 + 3.0 * i, .1)
    g.e("bac_arbre2", -1.0)
    g.s("etabli", 1.3)
    for x in (-10.3, -7.4, 7.0, 10.2):
        p.fenetre("s", x, 2.2, .5, 2.5)
    for x in (-3.4, 3.4):
        p.fenetre("s", x, 1.6, .4, 2.5)
    for y in (-3.4, -12.6):
        p.fenetre("o", y, 2.2, .5, 2.5)
        p.fenetre("e", y if y < -5 else -2.2, 2.2, .9, 2.5)
    for x in (-10, -6.0, 6.0, 9.0):
        p.fenetre("n", x, 1.8, 2.42 if x > 0 else 1.5, 2.95 if x > 0 else 2.5)
    for x, y in ((0, -4), (-8.6, -3.4), (8.6, -5.6), (8.6, -2), (-7.7, -12.6), (7.7, -12.6), (0, -8.5)):
        p.lampe_en(x, y)
    return p


def tour_toit():
    p = Plan("tour_jardin_toit", 24, 16, ENDUIT("c9c3b2"), ("carreau", "b3a88e"), porte=False, air=True, h=1.15)
    coeur(p, 1, False, True, -11.4, -16)
    for i, x in enumerate((-9.9, -6.4, 6.4, 9.9)):
        for j, y in enumerate((-15.2, -13.3)):
            p.meuble("potager", x, y)
    for x in (-10.6, -7.9, 7.9, 10.6):
        p.meuble("jardiniere" if x < 0 else "jardiniere2", x, -.5, 180)
    for x, y, n in ((-11.3, -9.5, "bac_arbre"), (11.3, -9.5, "bac_arbre2"), (-4.6, -1.0, "bac_arbre2"), (4.6, -1.0, "bac_arbre"), (-11.3, -4.5, "bac_arbre2"), (11.3, -4.5, "bac_arbre")):
        p.meuble(n, x, y)
    p.meuble("table_longue", 0, -4.9)
    for s in (-1, 1):
        p.meuble("banc_public", s * 2.0, -.45, 180)
        p.meuble("table_cafe", s * 6.3, -5.2)
        p.meuble("table_cafe", s * 8.2, -3.6)
        p.meuble("canape", s * 7.4, -9.2, 0)
        p.meuble("plante_palme", s * 5.9, -9.2)
        p.meuble("plante_pot", s * 2.95, -10.0)
    return p


def immeuble_etage(n):
    p = Plan("immeuble_%s" % "ab"[n % 2], 18, 14, ENDUIT(("e6dcc6", "dcdcd4")[n % 2]), ("planche", "96683f"), pied=("enduit", ("a8805a", "6f7f94")[n % 2], 1.0), porte=False)
    coeur(p, 1, True, True, -9.4, -14, 3.0)
    studio(p, -9, -14, -9.4, n, 1)
    studio(p, 3, -14, -9.4, n + 1, 2, True)
    for i in range(3):
        appart_rue(p, -9 + 6 * i, -7.4, n + i + 1, 3 + i, i % 2 == 1, n == 0 and i == 1)
    for x in (-3, 3):
        p.cloison(x, -7.4, x, 0)
    for c in "oe":
        p.fenetre(c, -8.4, 1.1, .4)
        p.fenetre(c, -1.6)
        p.fenetre(c, -6.3, .7, 1.4) if c == "o" else None
    for x in (-6, 0, 6):
        p.lampe_en(x, -8.4)
    p.meuble("plante_pot", 2.55, -9.0)
    return p


def immeuble_haut():
    """Le dernier étage : la même chose, sous les toits, sans volée qui monte."""
    p = immeuble_etage(1)
    p.nom = "immeuble_haut"
    p.esc = p.esc[:2] + (False, True)
    return p


def immeuble_hall():
    p = Plan("immeuble_hall", 18, 14, ENDUIT("ded3bb"), ("carreau", "b9ad97"), pied=("enduit", "7a4a3a", 1.0))
    coeur(p, 1, True, False, -9.4, -14, 3.0)
    p.cloison(-2.4, -7.4, -2.4, 0, [-5.9], 1.1)                          # l'épicerie, à gauche
    p.cloison(2.4, -7.4, 2.4, 0, [-5.9], 1.1)                            # la loge de la concierge
    p.cloison(-9, -7.4, -2.4, -7.4)
    p.cloison(2.4, -7.4, 9, -7.4)
    p.cloison(-3, -14, -3, -9.4)
    p.cloison(-9, -9.4, -3, -9.4, [-5.0], 1.1)                            # la cave à vélos
    p.cloison(3, -9.4, 9, -9.4, [5.0], 1.1)                               # la buanderie
    h = p.salle(-2.4, -7.4, 2.4, 0)
    h.o("boites_lettres", -2.0)
    h.e("banc_public", -1.9)
    h.e("plante_palme", -.5)
    h.c("tapis", 0, 1.7, 90)
    b = p.salle(-9, -7.4, -2.4, 0)
    b.n("etal_boutique", 1.0)
    b.n("etal_boutique2", 2.7)
    b.o("etal_boutique", 3.2)
    b.o("etal_boutique2", 4.9)
    b.c("etal_boutique2", .2, .6)
    b.c("etal_boutique", .2, 1.05, 180)
    b.e("caisse_magasin", -1.6, .8)
    b.s("sacs_grain", 1.0)
    b.n("caisses", -1.9)
    l = p.salle(2.4, -7.4, 9, 0)
    l.n("cuisine", -1.4)
    l.e("lit_double2", -1.3)
    l.e("table_manger", 2.3)
    l.s("bureau_chaise", 1.9)
    l.c("poele", -.6, .6)
    l.n("armoire", 2.2)
    v = p.salle(-9, -14, -3, -9.4)
    for i in range(4):
        v.n("velo" if i % 2 else "velo2", .6 + i * .95)
    v.e("caisses", 1.0)
    v.o("etabli", -1.2)
    w = p.salle(3, -14, 9, -9.4)
    for i in range(4):
        w.n("machine_laver", 1.8 + i * .8)
    w.e("linges", 2.6)
    w.c("banc_bois", .4, .5)
    for x in (-7.2, -4.4):
        p.fenetre("s", x, 2.0, .5, 2.5)
    for x in (4.0, 7.0):
        p.fenetre("s", x, 1.3, rideau=1)
    for c in "oe":
        p.fenetre(c, -8.4, 1.1, .4)
        p.fenetre(c, -11.6)
        p.fenetre(c, -5.6 if c == "o" else -3.4)
    for x, y in ((0, -3.6), (-5.7, -3.6), (5.7, -3.6), (0, -8.4), (-6, -11.6), (6, -11.6)):
        p.lampe_en(x, y)
    return p


# ================================================================== le télégraphe
def telegraphe():
    p = Plan("bureau_telegraphe", 9.6, 8.6, ENDUIT("d8cba6"), ("planche", "8c6240"), h=3.4, pied=("planche", "5d4029", 1.15))
    # le guichet coupe la salle : le public devant, les télégraphistes derrière ; un portillon à droite
    for x in (-2.86, .94):
        p.meuble("guichet", x, -3.9)
    p.cloison(2.95, -3.9, 4.8, -3.9, [4.0], 1.0, bas=1.05)
    f = p.salle(-4.8, -8.6, 4.8, -4.2)
    f.c("table_telegraphe", -2.9, .1, 0)
    f.c("table_telegraphe", -.6, .1, 0)
    f.c("table_telegraphe", 1.7, .1, 0)
    f.n("casier_courrier", -1.15)
    f.n("piles_daniell", 1.0)
    f.n("carte_lignes", 3.7)
    f.n("horloge_murale", 5.35)
    f.e("sacs_courrier", 2.1)
    d = p.salle(-4.8, -3.6, 4.8, 0)
    d.o("banc_dossier", 1.9)
    d.e("banc_dossier", 2.1)
    d.s("poele", 1.5)
    d.s("horloge_pied", -1.6)
    d.s("plante_pot", .45)
    d.o("tableau", 1.9)
    d.e("tableau2", 2.1)
    for x in (-2.9, 2.5):
        p.fenetre("s", x, 1.2, 1.25, 2.6)
    for y in (-6.4, -1.9):
        p.fenetre("o", y, 1.2, 1.25, 2.6) if y < -3 else None
        p.fenetre("e", -5.2, 1.0, 1.25, 2.6) if y < -3 else None
    p.fenetre("n", 1.9, 1.0, 1.3, 2.6)
    for x in (-2.9, -.6, 1.7):
        p.meuble("suspension", x, -6.3)
    p.meuble("suspension", 0, -2)
    for x, y in ((-2.5, -6.2), (1.5, -6.2), (0, -2)):
        p.lampe_en(x, y)
    p.poste(-1, -3.1)
    return p


# ================================================================== l'Antiquité
MARBRE, TERREC = "d8ccb0", "a8583a"


def bains():
    p = Plan("bains", 15, 11, ENDUIT("d9b98c"), ("carreau", "c9a983"), h=3.8, pied=("enduit", "9c3f2e", 1.3), lampe="ffd09a")
    p.cloison(-7.5, -7.4, 7.5, -7.4, [-5.4, 0, 5.4], 1.5, libre=True)
    p.cloison(-3.2, -11, -3.2, -7.4)
    p.cloison(3.2, -11, 3.2, -7.4)
    s = p.salle(-7.5, -7.4, 7.5, 0)
    s.c("bassin", 0, -.2)
    for x in (-3.6, 3.6):
        for y in (-5.9, -1.9):
            p.meuble("colonne", x, y)
    for x in (-1, 1):
        p.meuble("banc_pierre", x * 7.2, -3.7, -90 * x)
        p.meuble("vasque", x * 6.7, -1.0)
        p.meuble("linges", x * 7.2, -5.9, -90 * x)
        p.meuble("torche_murale", x * 7.47, -5.0, -90 * x)
        p.meuble("torche_murale", x * 7.47, -2.3, -90 * x)
    g = p.salle(-7.5, -11, -3.2, -7.4)
    g.n("petit_bassin", None)
    m = p.salle(-3.2, -11, 3.2, -7.4)
    m.n("petit_bassin", None)
    m.o("banc_pierre", 1.6)
    m.e("banc_pierre", 1.6)
    d = p.salle(3.2, -11, 7.5, -7.4)
    d.n("petit_bassin", None)
    for x in (-5.4, 5.4):
        p.fenetre("s", x, 1.1, 2.3, 3.2)
    for x in (-5.4, 0, 5.4):
        p.fenetre("n", x, 1.1, 2.4, 3.2)
        p.lampe_en(x, -9)
    for x in (-5, 0, 5):
        p.lampe_en(x, -3.6)
    p.poste(0, -2.0)
    return p


def thermes():
    p = Plan("thermes", 20, 14, ENDUIT("dcc59c"), ("carreau", "b9a98e"), h=4.6, pied=("taille", "b7a88a", 1.5), lampe="ffd09a")
    p.cloison(-10, -9.2, 10, -9.2, [-6.6, 0, 6.6], 1.8, libre=True)
    p.cloison(-3.8, -14, -3.8, -9.2)
    p.cloison(3.8, -14, 3.8, -9.2)
    p.meuble("bassin", -2.6, -4.6)
    p.meuble("bassin", 4.0, -4.6)
    for x in (-8.2, -5.6, .7, 7.3):
        for y in (-7.6, -1.5):
            p.meuble("colonne", x, y)
    for x in (-1, 1):
        for y in (-3.2, -6.0):
            p.meuble("banc_pierre", x * 9.72, y, -90 * x)
        p.meuble("statue", x * 9.4, -8.5, -90 * x)
        p.meuble("vasque", x * 9.3, -.9)
        for y in (-1.9, -4.6, -7.2):
            p.meuble("torche_murale", x * 9.97, y, -90 * x)
    p.meuble("linges", 3.0, -.4, 180)
    p.meuble("linges", 5.0, -.4, 180)
    for a, b, q in ((-10, -3.8, "petit_bassin"), (-3.8, 3.8, "bassin"), (3.8, 10, "petit_bassin")):
        g = p.salle(a, -14, b, -9.2)
        g.n(q, None, .2)
        g.o("banc_pierre", 2.4)
        g.e("banc_pierre", 2.4)
        p.lampe_en((a + b) / 2, -11.6)
        p.fenetre("n", (a + b) / 2, 1.8, 2.7, 4.0)
    for x in (-6.4, 6.4):
        p.fenetre("s", x, 1.8, 2.5, 3.9)
    for x in (-6, 0, 6):
        p.lampe_en(x, -4.6)
    p.poste(.7, -3.0)
    return p


def forge():
    p = Plan("forge", 9, 7.4, ("moellon", "9a8c78"), ("terre", "6a5340"), h=3.4, lampe="ffb070", portes_c="4a3222")
    s = p.salle(-4.5, -7.4, 4.5, 0)
    s.n("foyer_forge", None, .05)
    p.meuble("soufflet", -1.62, -6.6, 90)
    p.meuble("enclume", .9, -4.7)
    p.meuble("bac_trempe", -1.1, -4.6)
    s.e("etabli", 2.6)
    s.e("outils_mur", 2.6)
    s.n("tas_charbon", -1.2)
    s.o("lingots", 1.3)
    s.o("ratelier_armes", 4.0)
    s.s("tonneaux", 1.3)
    s.s("caisses", -1.3)
    for c in "oe":
        p.fenetre(c, -4.9 if c == "e" else -5.0, .9, 1.9, 2.7) if c == "o" else None
    p.fenetre("s", 2.6, .9, 1.5, 2.4)
    p.meuble("torche_murale", -4.47, -2.0, 90)
    p.lampe_en(0, -5.6)
    p.lampe_en(0, -2.2)
    p.poste(.1, -5.2)
    return p


def caserne():
    p = Plan("caserne", 16, 11, ("brique", "a8674a"), ("pave", "948a78"), h=3.4, pied=("enduit", "b59a74", 1.0), lampe="ffc080")
    p.cloison(-2.4, -11, -2.4, 0, [-3.0, -8.4], 1.2)
    p.cloison(4.0, -11, 4.0, -5.2)
    p.cloison(4.0, -5.2, 8, -5.2, [6.0], 1.2)
    d = p.salle(-8, -11, -2.4, 0)
    for i in range(4):
        d.o("lit_superpose", 1.0 + i * 2.55)
    for i in range(2):
        d.e("coffre", 1.4 + i * 4.2)
    d.e("coffre", -1.0)
    s = p.salle(-2.4, -11, 4.0, 0)
    s.c("table_longue", .6, 1.2)
    s.n("ratelier_armes", 1.5)
    s.n("ratelier_armes", -1.5)
    s.c("mannequin_armure", .2, -3.3)
    s.c("mannequin_armure", 1.6, -3.3)
    a = p.salle(4.0, -11, 8, -5.2)
    a.n("ratelier_armes", None)
    a.e("ratelier_armes", 3.2)
    a.o("mannequin_armure", 2.0, .15)
    a.o("mannequin_armure", 3.2, .15)
    for t in (1.6, 4.4):
        a.e("bouclier", t) if t > 4.3 else None
    q = p.salle(4.0, -5.2, 8, 0)
    q.e("bureau_chaise", 2.6)
    q.s("coffre", -2.6)
    q.n("bouclier", .8)
    q.n("bouclier", -.8)
    for t in (2.6, 6.2, 8.8):
        d.o("torche_murale", t - .35 if t < 3 else t)
    for x in (-6.2, -4.2, 2.4, 6.0):
        p.fenetre("s", x, .7, 1.7, 2.6)
        p.fenetre("n", x, .7, 2.5, 3.1) if x < 2 else None
    for x, y in ((-4.6, -3), (-4.6, -8), (.8, -3), (.8, -8), (6, -8), (6, -2.6)):
        p.lampe_en(x, y)
    p.poste(1.0, -6.0)
    return p


def ecurie():
    p = Plan("ecurie", 13, 9, ("clin", "8a6645"), ("paille", "a88a58"), h=3.6, lampe="ffc080", portes_c="5a3d26")
    for i in range(5):
        x = -4.2 + i * 2.1
        p.meuble("stalle", x, -7.5)
    p.meuble("selles", -6.1, -4.5, 90)
    p.meuble("bottes_foin", -5.5, -.4, 180)
    p.meuble("bottes_foin", -3.5, -.4, 180)
    p.meuble("bottes_foin", 6.1, -4.4, 270)
    p.meuble("sacs_grain", 5.7, -.7, 180)
    p.meuble("tonneaux", 3.9, -.7, 180)
    p.meuble("outils_mur", 6.47, -2.6, 270)
    p.meuble("torche_murale", -6.47, -2.6, 90)
    for c in "oe":
        p.fenetre(c, -2.0 if c == "o" else -5.9, .8, 1.7, 2.5)
    for x in (-4.2, 0, 4.2):
        p.fenetre("n", x, .7, 2.4, 3.0)
        p.lampe_en(x, -4)
    p.poste(0, -5.6)
    return p


def moulin(nom, mat, sol):
    b = Plan(nom + "_bas", 8, 8, mat, sol, h=NIVEAU, lampe="ffc890", portes_c="5a3d26")
    b.escalier(2.4, -3.4, True, False)
    b.meuble("meules", -1.6, -4.6)
    b.meuble("coffre_farine", -3.1, -2.2, 90)
    b.meuble("sacs_grain", -3.3, -.6, 180)
    b.meuble("sacs_grain", 2.9, -.6, 180)
    b.meuble("sacs_grain", -3.3, -7.4)
    b.meuble("tonneaux", 3.3, -2.0, 270)
    b.fenetre("o", -4.6, .7, 1.2, 2.1)
    b.fenetre("s", -2.4, .7, 1.2, 2.1)
    b.fenetre("n", -1.6, .7, 1.2, 2.1)
    b.lampe_en(-1.5, -3.5)
    b.poste(-1.6, -3.0)
    h = Plan(nom + "_haut", 8, 8, mat, ("planche", "8a6644"), h=NIVEAU, porte=False, lampe="ffc890", portes_c="5a3d26")
    h.escalier(2.4, -3.4, False, True)
    h.meuble("arbre_moulin", -1.6, -6.6)
    h.meuble("rouet_bois", -1.6, -6.15)
    h.meuble("sacs_grain", -3.3, -3.6)
    h.meuble("sacs_grain", -3.3, -2.0)
    h.meuble("caisses", -2.9, -.45, 180)
    h.meuble("sacs_grain", .2, -.6, 180)
    h.meuble("coffre", 3.4, -1.3, 270)
    h.fenetre("o", -4.9, .7, 1.2, 2.1)
    h.fenetre("s", -1.3, .8, 1.1, 2.1)
    h.fenetre("s", 2.6, .8, 1.1, 2.1)
    h.lampe_en(-1, -3)
    return [b, h]


def tour_guet():
    r = []
    for k, n in enumerate(("bas", "milieu", "haut")):
        air = n == "haut"
        p = Plan("tour_guet_" + n, 6.4, 8, ("moellon", "a39a88"), ("planche", "7d5c3e") if k else ("pave", "8f8676"), h=1.1 if air else NIVEAU, porte=k == 0, air=air, lampe="ffb870", portes_c="4a3222")
        p.escalier(0, -3.2, not air, k > 0)
        if n == "bas":
            p.meuble("ratelier_armes", -2.9, -5.6, 90)
            p.meuble("tonneaux", 2.5, -7.3, 270)
            p.meuble("coffre", 2.7, -1.6, 270)
            p.meuble("torche_murale", -3.17, -2.2, 90)
            p.meuble("caisses", -2.4, -.45, 180)
        elif n == "milieu":
            p.meuble("lit_simple2", -2.65, -5.8)
            p.meuble("lit_simple", 2.65, -5.8)
            p.meuble("poele", 2.7, -1.0)
            p.meuble("banc_bois", -.6, -.35, 180)
            p.meuble("coffre", -2.8, -2.2, 90)
            for c in "oe":
                p.fenetre(c, -3.6, .35, 1.0, 2.1)
            p.fenetre("s", 1.4, .35, 1.0, 2.1)
        else:
            p.meuble("coffre", -2.8, -1.6, 90)
            p.meuble("tas_charbon", 2.2, -1.2)
            p.meuble("ratelier_armes", -2.9, -6.0, 90)
            p.meuble("caisses", 2.4, -7.4)
        p.lampe_en(0, -2)
        r.append(p)
    return r


def horloge():
    b = Plan("horloge_bas", 6.4, 8, ("taille", "b9ad95"), ("carreau", "a89c86"), h=NIVEAU, lampe="ffc890")
    b.escalier(0, -3.2, True, False)
    b.meuble("banc_dossier", -2.85, -2.0, 90)
    b.meuble("banc_dossier", 2.85, -2.0, 270)
    b.meuble("etabli", 2.75, -5.6, 270)
    b.meuble("armoire_archives", -2.9, -5.6, 90)
    b.fenetre("s", -2.1, .6, 1.2, 2.3)
    b.fenetre("s", 2.1, .6, 1.2, 2.3)
    b.lampe_en(0, -2)
    m = Plan("horloge_milieu", 6.4, 8, ("taille", "b9ad95"), ("planche", "8a6644"), h=NIVEAU, porte=False, lampe="ffc890")
    m.escalier(0, -3.2, True, True)
    m.meuble("cage_horloge", 0, -.9)
    m.meuble("grand_engrenage", .1, -.72)
    m.meuble("petit_engrenage", -.95, -.6)
    m.meuble("etabli", -2.75, -5.6, 90)
    m.meuble("outils_mur", -3.17, -5.6, 90)
    m.meuble("caisses", 2.8, -5.6, 270)
    for c in "oe":
        m.fenetre(c, -2.3, .6, 1.2, 2.3)
    m.poste(0, -1.85)
    m.lampe_en(0, -1.6)
    h = Plan("horloge_haut", 6.4, 8, ("taille", "b9ad95"), ("planche", "8a6644"), h=NIVEAU, porte=False, lampe="ffc890")
    h.escalier(0, -3.2, False, True)
    h.meuble("cloche", 0, -1.1)
    h.meuble("coffre", -2.8, -5.0, 90)
    for c, t in (("s", 0), ("o", -1.8), ("e", -1.8), ("o", -6.4), ("e", -6.4)):
        h.fenetre(c, t, 1.5, .7, 2.6)
    h.lampe_en(0, -2.6)
    return [b, m, h]


# ================================================================== le Moyen Âge
PIERRE_G = ("taille", "b0a68f")


def monastere():
    p = Plan("monastere", 20, 15, PIERRE_G, ("carreau", "a8977a"), h=4.4, lampe="ffc890", portes_c="4a3222")
    p.cloison(-3.6, -15, -3.6, 0, [-3.0, -11.0], 1.3)
    p.cloison(3.6, -15, 3.6, 0, [-3.0, -11.0], 1.3)
    p.cloison(-10, -7.2, -3.6, -7.2)
    p.cloison(3.6, -7.2, 10, -7.2)
    n = p.salle(-3.6, -15, 3.6, 0)                                       # la chapelle
    n.n("autel", None, .1)
    n.n("croix_murale", None)
    for i in range(4):
        for s in (-1, 1):
            p.meuble("banc_eglise", s * 1.95, -9.0 + i * 1.5, 180)
    for s in (-1, 1):
        p.meuble("cierges", s * 2.6, -12.9)
    w = p.salle(-10, -15, -3.6, -7.2)                                     # le scriptorium
    for i in range(3):
        for j in range(2):
            p.meuble("pupitre_copiste", -8.8 + j * 2.3, -13.0 + i * 1.9)
    w.e("etagere_livres", 2.0)
    w.e("etagere_livres2", -1.3)
    r = p.salle(-10, -7.2, -3.6, 0)                                       # le réfectoire
    r.c("table_longue", -.4, -.2)
    r.n("croix_murale", None)
    r.s("tonneaux", 1.0)
    r.s("sacs_grain", -1.2)
    c = p.salle(3.6, -15, 10, -7.2)                                       # le dortoir
    for i in range(4):
        c.e("lit_simple" if i % 2 else "lit_simple2", .9 + i * 1.75)
    for i in range(2):
        c.o("coffre", 1.6 + i * 4.4)
    a = p.salle(3.6, -7.2, 10, 0)                                         # l'herboristerie
    a.n("armoire_pharmacie", 2.0)
    a.n("armoire_pharmacie", 3.5)
    a.e("alambic", 2.6)
    a.s("etabli", -1.6)
    a.c("jardiniere", -.3, .5)
    for x in (-7.8, -5.6, 5.6, 7.8):
        p.fenetre("s", x, .7, 1.6, 3.2)
        p.fenetre("n", x, .7, 2.4, 3.6)
    for y in (-3.6, -9.6, -12.8):
        p.fenetre("o", y, .7, 1.7, 3.2)
        p.fenetre("e", y, .7, 1.9, 3.2)
    for s in (-1, 1):
        p.fenetre("n", s * 2.4, .8, 1.9, 3.7)
    for x, y in ((0, -12), (0, -7), (0, -2.5), (-6.8, -11), (-6.8, -3.5), (6.8, -11), (6.8, -3.5)):
        p.lampe_en(x, y)
    p.poste(-6.9, -8.1)
    return p


def chateau():
    b = Plan("chateau_fort_salle", 20, 14, ("taille", "9c9382"), ("pave", "8f8676"), h=NIVEAU, lampe="ffb870", portes_c="4a3222")
    b.escalier(-8.3, -9.4, True, False)
    b.meuble("trone", 0, -13.0)
    b.meuble("tapis", 0, -10.9, 90)
    b.meuble("tapisserie", -2.6, -13.97)
    b.meuble("tapisserie2", 2.6, -13.97)
    for x in (-3.4, 3.4):
        for y in (-10.4, -6.6, -2.8):
            b.meuble("pilier", x, y)
    b.meuble("table_longue", -6.6, -5.0, 90)
    b.meuble("table_longue", 0, -6.4)
    b.meuble("table_longue", 6.0, -5.0, 90)
    b.meuble("cheminee_pierre", 9.55, -8.9, 270)
    for s in (-1, 1):
        b.meuble("mannequin_armure", s * 1.9, -.6, 180)
    b.meuble("ratelier_armes", 9.7, -12.2, 270)
    b.meuble("coffre", 6.0, -13.6)
    b.meuble("coffre", 4.6, -13.6)
    b.meuble("tonneaux", 9.3, -1.0, 180)
    b.meuble("tonneaux", -9.3, -1.0, 180)
    for y in (-2.9, -6.5):
        b.meuble("torche_murale", -9.97, y, 90)
        b.meuble("torche_murale", 9.97, y + .6, 270)
    for x in (-6.5, 6.5):
        b.fenetre("s", x, .6, 1.5, 2.7)
    for y in (-4.8,):
        b.fenetre("o", y, .6, 1.5, 2.7)
        b.fenetre("e", y + .3, .6, 1.5, 2.7)
    b.meuble("lustre", 0, -4.2)
    b.meuble("lustre", 0, -9.0)
    for x, y in ((0, -11), (0, -4), (-6.6, -5), (6.4, -5), (7.5, -10)):
        b.lampe_en(x, y)
    b.poste(5.3, -12.7)
    h = Plan("chateau_fort_chambres", 20, 14, ("taille", "9c9382"), ("planche", "7d5c3e"), h=NIVEAU, porte=False, lampe="ffb870", portes_c="4a3222")
    h.escalier(-8.3, -9.4, True, True)
    h.cloison(-4.6, -14, -4.6, -7.6, [-9.2], 1.2)
    h.cloison(-10, -7.6, 10, -7.6, [-7.4, 2.6], 1.4)
    h.cloison(3.4, -7.6, 3.4, 0, [-5.9], 1.2)
    c = h.salle(-4.6, -14, 10, -7.6)                                       # la chambre du seigneur
    c.n("lit_hotel_dieu", 4.0)
    c.n("coffre", 2.3)
    c.n("tapisserie", 6.6)
    c.e("cheminee_pierre", 3.2)
    c.c("fauteuil", 4.2, -.4, 90)
    c.c("tapis", -1.0, .9)
    c.n("armoire", 9.2)
    q = h.salle(-10, -7.6, 3.4, 0)                                         # la salle du conseil
    q.c("table_conseil", 0, .4)
    q.s("etagere_livres", 2.0)
    q.s("etagere_livres2", 3.8)
    q.o("tapisserie2", 3.6)
    q.s("coffre", -1.6)
    q.s("globe", -3.2)
    a = h.salle(3.4, -7.6, 10, 0)                                          # la salle des armes
    a.n("ratelier_armes", -1.3)
    a.e("ratelier_armes", 3.2)
    a.e("ratelier_armes", 5.6)
    a.s("mannequin_armure", 1.0, .15)
    a.s("mannequin_armure", 2.0, .15)
    a.s("mannequin_armure", 3.0, .15)
    a.c("coffre", -.2, 0)
    for x in (-5.8, 0.6, 6.5):
        h.fenetre("s", x, .6, 1.2, 2.6) if x != 6.5 else h.fenetre("s", 7.6, .6, 1.2, 2.6)
    h.fenetre("n", 6.4, .7, 1.2, 2.6)
    h.fenetre("o", -3.6 - 2.3, .6, 1.2, 2.6)
    for x, y in ((-2, -10.5), (5, -10.5), (-3.5, -3.6), (6.7, -3.6), (-7.3, -8.6)):
        h.lampe_en(x, y)
    t = Plan("chateau_fort_rempart", 20, 14, ("taille", "9c9382"), ("pave", "948b7a"), h=1.1, porte=False, air=True)
    t.escalier(-8.3, -9.4, False, True)
    for x, y, n, r in ((9.0, -1.2, "tas_charbon", 0), (9.7, -6, "ratelier_armes", 270), (9.7, -10, "ratelier_armes", 270), (-9.3, -1.0, "tonneaux", 180), (0, -13.5, "caisses", 0), (3, -13.4, "sacs_grain", 0), (-5, -.4, "caisses", 180)):
        t.meuble(n, x, y, r)
    return [b, h, t]


def draperie():
    p = Plan("draperie", 12, 9, ENDUIT("dccaa2"), ("planche", "8c6240"), h=3.4, pied=("planche", "5d4029", 1.0), lampe="ffc890")
    s = p.salle(-6, -9, 6, 0)
    for i, x in enumerate((-4.6, -2.2, .2)):
        p.meuble("metier_tisser" if i % 2 else "metier_tisser2", x, -7.4)
    p.meuble("cuve_teinture", 3.6, -7.9)
    p.meuble("cuve_teinture2", 5.1, -7.9)
    p.meuble("cuve_teinture", 5.1, -6.4)
    s.o("rouleaux_drap", 4.6)
    s.o("rouleaux_drap", 6.4)
    s.e("rouleaux_drap", 4.8)
    p.meuble("etabli", 0, -3.0)
    s.s("caisse_magasin", 2.6, .8)
    s.s("rouleaux_drap", -2.6)
    s.s("caisses", -1.0)
    for x in (-3.4, 3.2):
        p.fenetre("s", x, 1.1, 1.5 if x > 0 else 1.5, 2.6)
    for x in (-4.6, -1.0, 2.2):
        p.fenetre("n", x, 1.0, 1.9, 2.8)
    p.fenetre("e", -2.2, 1.0, 1.2, 2.4)
    for x in (-4, 0, 4):
        p.lampe_en(x, -6)
        p.lampe_en(x, -2)
    p.poste(.9, -5.6)
    return p


def hotel_de_ville():
    b = Plan("hotel_de_ville_bas", 15, 12, ENDUIT("e0d2b0"), ("carreau", "b7a98e"), h=NIVEAU, pied=("planche", "5d4029", 1.15), lampe="ffc890")
    b.escalier(0, -7.4, True, False)
    b.meuble("accueil", -3.6, -4.6)
    b.meuble("accueil", 3.6, -4.6)
    for s in (-1, 1):
        b.meuble("armoire_archives", s * 4.0, -11.72)
        b.meuble("armoire_archives", s * 5.7, -11.72)
        b.meuble("etagere_livres", s * 7.28, -9.6, -90 * s)
        b.meuble("bureau_chaise", s * 4.4, -9.3)
        b.meuble("banc_dossier", s * 7.2, -2.3, -90 * s)
        b.meuble("pilier", s * 2.3, -2.2)
        b.meuble("tableau" if s > 0 else "tableau2", s * 7.47, -2.3, -90 * s)
        b.fenetre("s", s * 4.6, 1.2, 1.1, 2.6)
        b.fenetre("o" if s < 0 else "e", -6.4, 1.1, 1.1, 2.6)
    b.meuble("horloge_pied", 5.9, -.3, 180)
    b.meuble("plante_pot", -6.9, -.45)
    for x in (-4.5, 0, 4.5):
        b.lampe_en(x, -2.6)
        b.lampe_en(x, -9) if x else None
    h = Plan("hotel_de_ville_conseil", 15, 12, ENDUIT("d9c7a0"), ("planche", "8c6240"), h=NIVEAU, porte=False, pied=("planche", "5d4029", 1.15), lampe="ffc890")
    h.escalier(0, -7.4, False, True)
    h.meuble("table_conseil", 0, -3.6)
    for s in (-1, 1):
        h.meuble("banc_dossier", s * 7.2, -5.0, -90 * s)
        h.meuble("banc_dossier", s * 7.2, -2.4, -90 * s)
        h.meuble("tapisserie" if s < 0 else "tapisserie2", s * 7.47, -3.7, -90 * s)
        h.meuble("etagere_livres" if s < 0 else "etagere_livres2", s * 4.2, -11.78)
        h.meuble("etagere_livres2" if s < 0 else "etagere_livres", s * 6.0, -11.78)
        h.meuble("bureau_chaise", s * 4.6, -9.0)
        h.meuble("mannequin_armure", s * 2.1, -7.0)
        h.fenetre("s", s * 2.0, 1.2, .9, 2.6)
        h.fenetre("s", s * 5.0, 1.2, .9, 2.6)
    h.meuble("lustre", 0, -3.6)
    h.poste(0, -2.2)
    for x in (-4.5, 0, 4.5):
        h.lampe_en(x, -3.6)
        h.lampe_en(x, -9) if x else None
    return [b, h]


def universite():
    p = Plan("universite", 18, 13, PIERRE_G, ("carreau", "a89878"), h=4.2, pied=("planche", "5d4029", 1.6), lampe="ffc890")
    p.cloison(-2.2, -13, -2.2, 0, [-3.0, -9.6], 1.2)
    p.cloison(-2.2, -6.4, 9, -6.4, [-.6], 1.3)
    a = p.salle(-9, -13, -2.2, 0)                                       # l'amphithéâtre
    a.n("tableau_noir", None)
    a.n("lutrin", None, 1.0)
    for i in range(4):
        for s in (-1, 1):
            p.meuble("banc_eglise", -5.55 + s * 1.7 - .05, -8.6 + i * 1.75, 180)
    a.o("carte_lignes", 2.2)
    b = p.salle(-2.2, -13, 9, -6.4)                                     # la bibliothèque
    for i in range(4):
        b.n("etagere_livres" if i % 2 else "etagere_livres2", 3.0 + i * 1.75)
    b.e("etagere_livres", 3.4)
    b.c("table_longue", 1.6, .6)
    b.c("globe", -1.6, .2)
    b.o("lutrin", 1.2)
    c = p.salle(-2.2, -6.4, 9, 0)                                        # le cabinet des maîtres
    c.n("armoire_pharmacie", 4.2)
    c.n("astrolabe", 5.6)
    c.n("etagere_livres", 7.2)
    c.e("bureau_chaise", 2.6)
    c.c("table_conseil", 1.6, .8)
    c.s("banc_dossier", -1.4)
    c.s("plante_pot", 4.2)
    for x in (-7.4, -4.0, 4.0, 7.0):
        p.fenetre("s", x, .9, 1.8, 3.4)
    for y in (-4.0, -8.6):
        p.fenetre("o", y, .9, 1.8, 3.4)
    p.fenetre("e", -4.9, .9, 1.8, 3.4)
    p.fenetre("n", 0, .9, 1.9, 3.5)
    p.fenetre("n", -8.2, .7, 1.9, 3.5)
    p.fenetre("n", -3.0, .7, 1.9, 3.5)
    for x, y in ((-5.6, -10.5), (-5.6, -4), (2, -10), (6, -10), (1, -3), (6, -3)):
        p.lampe_en(x, y)
    p.poste(-5.6, -10.2)
    return p


def cathedrale():
    p = Plan("cathedrale", 18, 26, ("taille", "b9ae97"), ("carreau", "b3a68c"), h=7.5, lampe="ffc890", portes_c="4a3222", zoom=2.4)
    for i in range(6):
        for s in (-1, 1):
            p.meuble("pilier", s * 4.6, -3.4 - i * 3.5)
    p.meuble("autel", 0, -23.2)
    p.meuble("croix_murale", 0, -25.97)
    p.meuble("trone", -4.0, -23.4, 90)
    for s in (-1, 1):
        p.meuble("cierges", s * 2.6, -23.0)
        p.meuble("cierges", s * 2.9, -20.0)
        for i in range(7):
            p.meuble("banc_eglise", s * 2.2, -5.2 - i * 1.75, 180)
        for i in range(3):
            p.meuble("statue", s * 8.5, -6.9 - i * 7, -90 * s)
            p.meuble("cierges", s * 8.4, -3.4 - i * 7)
        for i in range(6):
            p.fenetre("o" if s < 0 else "e", -3.4 - i * 3.5 - 1.75, 1.3, 2.5, 6.4, "vitrail")
    p.meuble("chaire", 6.4, -19.2)
    p.meuble("lutrin", -2.0, -20.4)
    p.meuble("vasque", -6.9, -1.2)
    p.meuble("coffre", 6.9, -.5, 180)
    for x in (-5.6, -2.8, 2.8, 5.6):
        p.fenetre("n", x, 1.5, 2.2, 6.6, "vitrail")
    p.fenetre("n", 0, 1.9, 3.6, 7.0, "vitrail")
    for s in (-1, 1):
        p.fenetre("s", s * 5.6, 1.3, 2.5, 6.0, "vitrail")
    for i in range(6):
        p.lampe_en(0, -3 - i * 4)
    for i in range(3):
        p.meuble("lustre", 0, -5 - i * 6)
    p.poste(0, -21.6)
    return p


def halle():
    p = Plan("halle", 18, 12, ("taille", "a89c84"), ("pave", "93897a"), h=4.4, lampe="ffc890", portes_c="4a3222")
    for i, x in enumerate((-7.2, -4.4, 4.4, 7.2)):
        p.meuble(("etal", "etal2", "etal3")[i % 3], x, -9.0)
        p.meuble(("etal2", "etal3", "etal")[i % 3], x, -3.2)
    p.meuble("etal3", -1.5, -9.0)
    p.meuble("etal", 1.5, -9.0)
    for x in (-5.8, -2.6, 2.6, 5.8):
        p.meuble("pilier", x, -6.1)
    p.meuble("tonneaux", -8.3, -11.4)
    p.meuble("caisses", -6.4, -11.6)
    p.meuble("sacs_grain", 8.3, -11.4)
    p.meuble("sacs_grain", 6.7, -11.4)
    p.meuble("caisses", 2.8, -.45, 180)
    p.meuble("sacs_grain", -3.0, -.6, 180)
    for x in (-6.4, 6.4):
        p.fenetre("s", x, 2.0, 1.3, 3.4)
    for x in (-6.5, -2.2, 2.2, 6.5):
        p.fenetre("n", x, 2.0, 2.0, 3.6)
    for c in "oe":
        for y in (-3.5, -8.5):
            p.fenetre(c, y, 2.0, 1.5, 3.4)
    for x in (-6, 0, 6):
        for y in (-3.5, -7.5):
            p.lampe_en(x, y)
    p.poste(0, -7.6)
    return p


def hotel_dieu():
    p = Plan("hotel_dieu", 17, 12, ENDUIT("dccdaa"), ("carreau", "a8906c"), h=4.2, pied=("planche", "5d4029", 1.2), lampe="ffc890")
    s = p.salle(-8.5, -12, 8.5, 0)
    for i in range(4):
        s.o("lit_hotel_dieu", 1.5 + i * 2.3)
        s.e("lit_hotel_dieu", 1.5 + i * 2.3)
    p.meuble("autel", 0, -11.1)
    p.meuble("croix_murale", 0, -11.97)
    p.meuble("cheminee_pierre", -4.2, -11.5)
    p.meuble("armoire_pharmacie", 4.0, -11.78)
    p.meuble("linges", 2.6, -11.7)
    p.meuble("table_soin", -2.6, -6.5)
    p.meuble("table_soin", 2.6, -3.9)
    p.meuble("banc_bois", 0, -6.3)
    p.meuble("tonneaux", -7.7, -.7, 180)
    p.meuble("coffre", 7.6, -.5, 180)
    p.meuble("bureau_chaise", 3.4, -.75, 180)
    for x in (-5.4, 5.6):
        p.fenetre("s", x, 1.0, 1.6, 3.2)
    for i in range(4):
        for c in "oe":
            p.fenetre(c, -9.3 + i * 2.3, .8, 2.4, 3.6)
    for x in (-4.5, 0, 4.5):
        for y in (-3.5, -8):
            p.lampe_en(x, y)
    p.poste(0, -9.6)
    return p


# ================================================================== l'industrie
USINE, DALLE = ("brique", "9a5640"), ("pave", "88827a")
FER = {"plinthe": "3a3c3e", "portes_c": "3f5a4c"}


def observatoire():
    b = Plan("observatoire_bas", 9, 9, ENDUIT("d5cdb8"), ("planche", "8c6240"), h=NIVEAU, pied=("planche", "5d4029", 1.1))
    b.escalier(0, -4.4, True, False)
    b.meuble("etagere_livres", -4.28, -5.2, 90)
    b.meuble("etagere_livres2", -4.28, -6.9, 90)
    b.meuble("etagere_livres2", 4.28, -5.2, 270)
    b.meuble("armoire_archives", 4.2, -7.2, 270)
    b.meuble("bureau_chaise", -3.6, -2.6, 90)
    b.meuble("astrolabe", 3.6, -2.9)
    b.meuble("globe", 3.7, -.9)
    b.meuble("plante_pot", -4.0, -.5)
    b.fenetre("s", -2.4, 1.1, 1.1, 2.5)
    b.fenetre("s", 2.4, 1.1, 1.1, 2.5)
    for x in (-2.6, 2.6):
        b.lampe_en(x, -2.5)
    h = Plan("observatoire_coupole", 9, 9, ENDUIT("3f5068"), ("planche", "6b4a30"), h=NIVEAU, porte=False, pied=("planche", "4a3222", 1.1))
    h.escalier(0, -4.4, False, True)
    h.meuble("grand_telescope", 0, -1.9)
    h.meuble("bureau_chaise", -3.7, -6.2, 90)
    h.meuble("telescope", 3.5, -5.9)
    h.meuble("etagere_livres", 4.28, -7.9, 270)
    h.meuble("carte_lignes", -4.47, -3.2, 90)
    h.meuble("lampadaire", -4.1, -.6)
    h.fenetre("s", 0, 2.6, .9, 3.0)
    h.fenetre("o", -6.4, 1.2, 1.3, 2.6)
    h.fenetre("e", -3.0, 1.2, 1.1, 2.6)
    h.lampe_en(-3, -4.5)
    h.lampe_en(3, -4.5)
    h.poste(1.6, -2.4)
    return [b, h]


def atelier_machines():
    p = Plan("atelier_machines", 15, 11, USINE, DALLE, h=4.6, **FER)
    for i, x in enumerate((-5.4, -2.2, 2.2, 5.4)):
        p.meuble("tour_metal" if i % 2 == 0 else "tour_metal", x, -8.0)
        p.meuble("perceuse", x, -10.5)
    for x in (-3.8, 3.8):
        p.meuble("arbre_transmission", x, -8.1)
    p.meuble("etabli", -6.0, -4.6)
    p.meuble("etabli", -3.2, -4.6)
    p.meuble("machine_vapeur", 5.6, -4.2)
    p.meuble("volant", 6.55, -4.2)
    p.meuble("lingots", 1.9, -4.6)
    p.meuble("outils_mur", -7.47, -4.0, 90)
    p.meuble("caisses", -6.6, -.5, 180)
    p.meuble("bidons", 2.6, -.7, 180)
    p.meuble("armoire_archives", -4.0, -.4, 180)
    for x in (-5, 5):
        p.fenetre("s", x, 2.2, 1.7, 3.6)
    for x in (-5.2, 0, 5.2):
        p.fenetre("n", x, 2.2, 2.3, 3.9)
    for y in (-7.4,):
        p.fenetre("o", y, 2.2, 1.7, 3.6)
        p.fenetre("e", y, 2.2, 1.7, 3.6)
    for x in (-5, 0, 5):
        for y in (-3, -7.8):
            p.lampe_en(x, y)
            p.meuble("suspension", x + .01, y + 1.2)
    p.poste(-2.2, -7.2)
    return p


def filature():
    r = []
    for k, n in enumerate(("bas", "haut")):
        p = Plan("filature_" + n, 16, 12, USINE, ("planche", "8f6a48"), h=NIVEAU, porte=k == 0, **FER)
        p.escalier(6.3, -7.4, k == 0, k == 1)
        for i in range(3):
            for j in range(3):
                p.meuble("metier_mecanique", -6.1 + i * 3.1, -10.6 + j * 2.9)
            p.meuble("arbre_transmission", -6.1 + i * 3.1, -9.0)
        p.meuble("rouleaux_drap", 7.68, -3.2, 270)
        p.meuble("rouleaux_drap", 7.68, -5.2, 270)
        p.meuble("caisses", 3.4, -11.6)
        p.meuble("sacs_grain", 3.4, -9.9)
        p.meuble("caisses", -7.1, -.5, 180)
        p.meuble("machine_vapeur" if k == 0 else "rouleaux_drap", 4.0, -4.6) if k == 0 else p.meuble("rouleaux_drap", 4.2, -5.0)
        for x in (-5.8, -3.2, 3.2, 5.8):
            p.fenetre("s", x, 1.5, 1.0, 2.7)
        for x in (-6.5, -3.8, -1.1, 1.6):
            p.fenetre("n", x, 1.5, 1.4, 2.8)
        for y in (-3, -6, -9):
            p.fenetre("o", y, 1.5, 1.0, 2.7)
        for x in (-4.6, 0, 4.6):
            for y in (-2.5, -7.5):
                p.lampe_en(x, y)
        if k == 0:
            p.poste(-1.6, -8.9)
        r.append(p)
    return r


def gare():
    p = Plan("gare", 18, 11, ENDUIT("ded0ac"), ("carreau", "b09a78"), h=4.8, pied=("planche", "4a5d48", 1.3))
    p.meuble("guichet", -7.0, -7.6)
    p.cloison(-5.0, -11, -5.0, -7.6, [-8.9], 1.0)
    p.meuble("casier_courrier", -6.9, -10.77)
    p.cloison(5.0, -11, 5.0, -6.4)
    p.cloison(5.0, -6.4, 9, -6.4, [6.2], 1.2)
    q = p.salle(5.0, -11, 9, -6.4)                                        # le buffet
    q.n("caisse_magasin", 1.5, .75)
    q.n("etagere_murale", 1.3)
    q.e("table_cafe", 1.3)
    q.e("table_cafe", 3.0)
    for s in (-1, 1):
        for y in (-5.0, -3.2):
            p.meuble("banc_dossier", s * 2.2, y, 180)
    p.meuble("panneau_departs", 0, -9.0)
    p.meuble("chariot_bagages", 4.0, -9.2)
    p.meuble("chariot_bagages", -4.0, -5.4)
    p.meuble("sacs_courrier", -4.2, -9.9)
    p.meuble("horloge_murale", -2.6, -10.97)
    p.meuble("horloge_murale", 2.6, -10.97)
    p.meuble("carte_lignes", 8.97, -2.6, 270)
    p.meuble("banc_dossier", 8.7, -2.6, 270)
    p.meuble("carte_lignes", -8.97, -2.6, 90)
    p.meuble("banc_dossier", -8.7, -2.6, 90)
    for x in (-8.4, 8.4):
        p.meuble("plante_palme", x, -.6)
    for x in (-5.6, 5.6):
        p.fenetre("s", x, 2.4, 1.5, 3.9)
    for x in (-7.0, 0, 7.0):
        p.fenetre("n", x, 2.2, 2.4, 4.1)
    for x in (-5, 0, 5):
        p.lampe_en(x, -3.5)
        p.lampe_en(x if x else 0, -8.5)
        p.meuble("suspension", x, -4)
    p.poste(-7.0, -6.8)
    return p


def hopital():
    r = []
    for k, n in enumerate(("bas", "haut")):
        p = Plan("hopital_" + n, 18, 13, ENDUIT("e3e4da"), ("carreau", "c9cfc8"), h=NIVEAU, pied=("enduit", "7fa09a", 1.2), porte=k == 0)
        p.escalier(0, -8.4, k == 0, k == 1)
        p.cloison(-9, -6.6, 9, -6.6, [-7.0, 0, 7.0], 1.3) if k else p.cloison(-9, -6.6, 9, -6.6, [-7.0, 0, 7.0], 1.3)
        p.cloison(-1.8, -8.4, -1.8, -6.6)
        p.cloison(1.8, -8.4, 1.8, -6.6)
        if k == 0:
            p.cloison(-3.6, -6.6, -3.6, 0, [-2.6], 1.2)
            p.cloison(3.6, -6.6, 3.6, 0, [-2.6], 1.2)
            h = p.salle(-3.6, -6.6, 3.6, 0)
            h.o("accueil", 1.9, .85)
            h.e("banc_public", 1.5)
            h.e("plante_palme", -.5)
            h.o("plante_pot", -.5)
            g = p.salle(-9, -6.6, -3.6, 0)                                 # la consultation
            g.o("armoire_pharmacie", 1.2)
            g.o("armoire_pharmacie", 2.7)
            g.c("lit_hopital", 1.0, -1.9, 90)
            g.s("bureau_chaise", 1.4)
            g.c("paravent", -.2, .4)
            d = p.salle(3.6, -6.6, 9, 0)                                   # la pharmacie
            d.e("armoire_pharmacie", 1.2)
            d.e("armoire_pharmacie", 2.6)
            d.e("paillasse", 4.8)
            d.c("table_soin", -.6, .2)
            d.s("linges", 1.4)
            o = p.salle(-9, -13, -1.5, -6.6)                                # la salle d'opération
            o.c("table_operation", -.4, -.5)
            o.n("armoire_pharmacie", 1.2)
            o.n("table_soin", 2.6)
            o.o("table_soin", 3.2)
            o.n("linges", 4.4)
            s = p.salle(1.5, -13, 9, -6.6)
            for i in range(4):
                s.n("lit_hopital", 1.2 + i * 1.7)
            s.e("table_soin", 3.6)
            s.c("paravent", .2, .9)
        else:
            for a, b in ((-9, -1.5), (1.5, 9)):
                s = p.salle(a, -13, b, -6.6)
                for i in range(4):
                    s.n("lit_hopital", 1.0 + i * 1.7)
                s.o("table_soin" if a < 0 else "linges", 4.2) if a < 0 else s.e("linges", 4.2)
                s.c("table_soin", 0, .9)
            s = p.salle(-9, -6.6, 9, 0)
            for i in range(7):
                s.s("lit_hopital", 1.2 + i * 2.55)
            for i in (0, 2, 4):
                s.n("armoire_pharmacie" if i % 4 == 0 else "table_soin", 4.2 + i * 2.1 if i else 4.0)
            s.n("linges", 14.0)
        for x in (-7.2, -5.0, 5.0, 7.2):
            p.fenetre("s", x, 1.2, 1.0, 2.6)
            p.fenetre("n", x if abs(x) < 6 else x * .97, 1.2, 1.2, 2.7)
        for c in "oe":
            p.fenetre(c, -5.6 if k else -5.9, 1.0, 1.0, 2.6) if k else None
            p.fenetre(c, -9.0 if c == "o" else -10.6, 1.0, 1.0, 2.6)
        for x in (-6, 0, 6):
            p.lampe_en(x, -3.3)
            p.lampe_en(x, -9.5) if x else None
        r.append(p)
    r[0].poste(1.4, -3.4)
    return r


def cabinet_physique():
    p = Plan("cabinet_physique", 12, 9, ENDUIT("c9b98f"), ("planche", "7d5638"), h=3.8, pied=("planche", "4a3222", 1.3))
    s = p.salle(-6, -9, 6, 0)
    p.meuble("pile_volta", -2.6, -4.9)
    p.meuble("machine_electrostatique", .8, -4.9)
    p.meuble("disque_verre", .8, -4.9)
    s.n("etagere_livres", 1.0)
    s.n("etagere_livres2", 2.8)
    s.n("tableau_noir", None)
    s.n("armoire_pharmacie", -2.6)
    s.n("armoire_pharmacie", -1.2)
    s.e("paillasse", 3.2)
    s.o("telescope", 3.6)
    s.o("globe", 5.2)
    s.e("astrolabe", 5.6)
    p.meuble("table_telegraphe", 3.0, -2.2, 0)
    s.s("bureau_chaise", 1.4)
    s.s("plante_pot", -.5)
    for x in (-3.0, 3.4):
        p.fenetre("s", x, 1.3, 1.25, 2.9)
    for c in "oe":
        p.fenetre(c, -2.6 if c == "o" else -3.0, 1.2, 1.6 if c == "e" else 1.5, 2.9)
    for x in (-3, 0, 3):
        p.lampe_en(x, -5.5)
        p.lampe_en(x, -2) if x else None
        p.meuble("suspension", x, -3.9)
    p.poste(-.9, -4.0)
    return p


def acierie():
    p = Plan("acierie", 20, 14, USINE, ("terre", "5a5049"), h=6., lampe="ffae68", **FER)
    for x in (-5.5, 0, 5.5):
        p.meuble("convertisseur", x, -11.0)
        p.meuble("poche_coulee", x, -7.6)
    for x in (-7.5, -5.5):
        p.meuble("lingots", x, -4.0)
        p.meuble("lingots", -x, -4.0)
    p.meuble("tas_charbon", -8.8, -7.2)
    p.meuble("tas_charbon", 8.8, -7.2)
    p.meuble("pupitre", 9.6, -10.6, 270)
    p.meuble("tuyaux", -9.97, -10.6, 90)
    p.meuble("tuyaux", -9.97, -4.0, 90)
    p.meuble("outils_mur", 9.97, -3.6, 270)
    p.meuble("chariot_bagages", 2.7, -3.9)
    for x in (-7, 7):
        p.fenetre("s", x, 2.6, 2.4, 4.8)
        p.fenetre("n", x, 2.6, 3.4, 5.4)
    for c in "oe":
        p.fenetre(c, -7, 2.6, 2.9, 4.8)
    for x in (-5.5, 0, 5.5):
        p.lampe_en(x, -9.4)
        p.lampe_en(x, -3)
    p.poste(0, -6.6)
    return p


def halle_dynamos():
    p = Plan("halle_dynamos", 17, 11, USINE, ("carreau", "a8a294"), h=5., pied=("carreau", "d5d8cf", 1.5), **FER)
    for x in (-6.0, -3.0, 3.0, 6.0):
        p.meuble("dynamo", x, -7.9)
    p.meuble("machine_vapeur", -7.2, -3.6)
    p.meuble("volant", -6.2, -3.6)
    p.meuble("machine_vapeur", 7.2, -3.6)
    p.meuble("volant", 6.2, -3.6)
    for x in (-5, -3.4, 3.4, 5):
        p.meuble("armoire_electrique", x, -10.7)
    p.meuble("pupitre", 0, -10.55)
    p.meuble("horloge_murale", 0, -10.97)
    p.meuble("etabli", 3.0, -.45, 180)
    p.meuble("bidons", -3.2, -.7, 180)
    for x in (-5.4, 5.4):
        p.fenetre("s", x, 2.4, 1.7, 4.2)
        p.fenetre("n", x, 2.4, 2.6, 4.4)
        p.lampe_en(x, -3.5)
        p.lampe_en(x, -7.5)
        p.meuble("suspension", x, -5.4)
    for c in "oe":
        p.fenetre(c, -7.6, 2.0, 1.7, 4.2)
    p.lampe_en(0, -5)
    p.poste(0, -9.4)
    return p


def pompe_a_feu():
    p = Plan("pompe_a_feu", 9, 9, USINE, DALLE, h=5., lampe="ffb070", **FER)
    p.meuble("pompe_balancier", .2, -5.9)
    p.meuble("chaudiere", -3.3, -2.9, 90)
    p.meuble("tas_charbon", -3.5, -.95)
    p.meuble("tuyaux", -2.6, -8.97)
    p.meuble("outils_mur", 4.47, -3.2, 270)
    p.meuble("etabli", 4.05, -3.2, 270)
    p.meuble("tonneaux", 3.7, -.7, 180)
    for x in (-2.6, 2.6):
        p.fenetre("s", x, 1.1, 1.5, 3.4)
    p.fenetre("n", 2.4, 1.2, 1.8, 3.6)
    for x, y in ((0, -7.6), (0, -3)):
        p.lampe_en(x, y)
    p.poste(.9, -4.4)
    return p


# ================================================================== l'ère moderne et le futur
LISSE, RESINE = ENDUIT("dfe2e0"), ("carreau", "b9c0c0")
MOD = {"plinthe": "55595c", "portes_c": "7d8a90", "lampe": "f2f0e4"}


def gare_routiere():
    p = Plan("gare_routiere", 14, 9, LISSE, ("carreau", "b4b2a6"), h=4.2, pied=("carreau", "5f8f86", 1.2), **MOD)
    p.meuble("guichet", -4.9, -6.2)                                       # la vente des billets, fermée sur le côté
    p.cloison(-2.9, -9, -2.9, -6.2, [-7.3], 1.0)
    p.meuble("casier_courrier", -5.0, -8.77)
    p.cloison(3.4, -9, 3.4, -5.0)
    p.cloison(3.4, -5.0, 7, -5.0, [4.6], 1.2)
    q = p.salle(3.4, -9, 7, -5.0)                                         # le buffet
    q.n("caisse_magasin", 1.5, .75)
    q.n("etagere_murale", 1.3)
    q.e("table_cafe", 2.4)
    p.meuble("panneau_departs", .2, -7.4)
    for s in (-1, 1):
        p.meuble("banc_dossier", s * 2.2, -3.6, 180)
    p.meuble("chariot_bagages", 2.3, -6.0)
    p.meuble("carte_lignes", 6.97, -2.5, 270)
    p.meuble("banc_dossier", 6.7, -2.5, 270)
    p.meuble("carte_lignes", -6.97, -2.5, 90)
    p.meuble("banc_dossier", -6.7, -2.5, 90)
    for x in (-6.4, 6.4):
        p.meuble("plante_palme", x, -.6)
    for x in (-4.2, 4.2):
        p.fenetre("s", x, 2.6, .9, 3.2)
    for x in (-4.9, .2, 5.2):
        p.fenetre("n", x, 1.8, 2.4, 3.7)
    for x in (-4, 0, 4):
        p.lampe_en(x, -3.0)
    p.lampe_en(-4.9, -7.4)
    p.lampe_en(.2, -6.5)
    p.lampe_en(5.2, -7.2)
    p.poste(-4.9, -5.4)
    return p


def centrale_electrique():
    p = Plan("centrale_electrique", 20, 14, USINE, ("carreau", "a3a196"), h=6., pied=("carreau", "c9cfca", 1.5), **MOD)
    for x in (-3.2, 3.2):
        p.meuble("turbine", x, -7.6)
    for y in (-10.6, -6.6):
        p.meuble("chaudiere", -8.4, y, 90)
    p.meuble("tas_charbon", -8.9, -3.3)
    for y in (-11.5, -9.9, -8.3):
        p.meuble("armoire_electrique", 9.7, y, 270)
    p.meuble("pupitre", 9.55, -5.6, 270)
    p.meuble("poste_ecrans", 7.0, -3.2)
    p.meuble("tuyaux", -4.0, -13.97)
    p.meuble("tuyaux", 4.0, -13.97)
    p.meuble("bidons", -5.5, -.7, 180)
    for x in (-6, 6):
        p.fenetre("s", x, 2.6, 2.0, 4.8)
        p.fenetre("n", x, 2.6, 3.0, 5.2)
    for x in (-6, 0, 6):
        p.lampe_en(x, -3.4)
        p.lampe_en(x, -9.6)
    p.poste(0, -5.0)
    return p


def salle_accumulateurs():
    """Les rangées de bacs, le tableau au fond, la soude et l'eau pure près de la porte."""
    p = Plan("salle_accumulateurs", 14, 9, USINE, ("carreau", "a8a294"), h=4.2, pied=("carreau", "d5d8cf", 1.3), **FER)
    for y in (-6.9, -4.6, -2.3):
        for x in (-5.2, -2.75, 2.75, 5.2):
            p.meuble("accumulateurs", x, y)
    for x in (-3.6, -2.0, 2.0, 3.6):
        p.meuble("armoire_electrique", x, -8.7)
    p.meuble("pupitre", 0, -8.55)
    p.meuble("horloge_murale", 0, -8.97)
    p.meuble("bidons", -5.9, -.7, 180)
    for x in (-5, 5):
        p.fenetre("s", x, 2.4, 1.2, 3.4)
    for c in "oe":
        p.fenetre(c, -4.6, 2.2, 1.2, 3.4)
    for x in (-4, 4):
        for y in (-3.4, -5.8):
            p.lampe_en(x, y)
        p.meuble("suspension", x, -4.6)
    p.lampe_en(0, -7.2)
    p.poste(0, -7.4)
    return p


def fonderie_aluminium():
    p = Plan("fonderie_aluminium", 18, 12, ("tole", "8f9a9c"), ("beton", "8f8c84"), h=5., **MOD)
    for x in (-6, -2.9, 2.9, 6):
        for y in (-10.6, -7.6):
            p.meuble("four_electrolyse", x, y)
    for x in (-6.5, -4.6, 4.6, 6.5):
        p.meuble("lingots", x, -3.9)
    p.meuble("poche_coulee", 0, -9.0)
    p.meuble("pupitre", 8.55, -2.4, 270)
    p.meuble("armoire_electrique", -8.7, -2.2, 90)
    for x in (-5.5, 5.5):
        p.fenetre("s", x, 2.4, 1.8, 3.8)
        p.fenetre("n", x, 2.4, 2.4, 4.2)
    for x in (-5, 0, 5):
        p.lampe_en(x, -9)
        p.lampe_en(x, -3)
    p.poste(0, -7.6)
    return p


def hangar_tracteurs():
    p = Plan("hangar_tracteurs", 14, 10, ("tole", "8a5a44"), ("beton", "9a958a"), h=4.6, **MOD)
    p.meuble("tracteur_hangar", -4.2, -6.6)
    p.meuble("tracteur_hangar", 0, -7.4)
    p.meuble("bottes_foin", 5.2, -9.6)
    p.meuble("bottes_foin", 5.2, -8.6)
    p.meuble("sacs_grain", 3.2, -9.4)
    p.meuble("etabli", 6.55, -5.4, 270)
    p.meuble("outils_mur", 6.97, -5.4, 270)
    p.meuble("bidons", 6.2, -2.4, 270)
    p.meuble("pneus", -6.5, -2.2, 90)
    p.meuble("caisses", -4.5, -.45, 180)
    for x in (-4.4, 4.4):
        p.fenetre("s", x, 1.8, 1.4, 2.6)
        p.fenetre("n", x, 1.8, 2.2, 3.4)
        p.lampe_en(x, -6.5)
        p.lampe_en(x, -2.5)
    p.poste(2.4, -5.6)
    return p


def antenne_radio():
    p = Plan("antenne_radio", 12, 9, ENDUIT("d2c8b4"), ("planche", "7d5638"), h=3.6, pied=("planche", "4f5f58", 1.2), **MOD)
    p.cloison(-6, -4.6, 6, -4.6, [-4.4, 4.4], 1.05)
    p.cloison(1.6, -9, 1.6, -4.6)
    a = p.salle(-6, -9, 1.6, -4.6)                                         # le studio
    a.c("table_studio", .2, -.1)
    a.o("piano", 1.1)
    a.n("tapisserie2", 1.4)
    a.n("lampadaire", -.4)
    b = p.salle(1.6, -9, 6, -4.6)                                          # la régie
    b.n("console_son", None, .0)
    b.e("armoire_electrique", 2.9)
    c = p.salle(-6, -4.6, 6, 0)
    c.n("accueil", None, .85)
    c.o("canape2", 2.4)
    c.e("etagere_livres", 2.6)
    c.s("plante_palme", .6)
    c.s("plante_pot", -.6)
    for x in (-3.2, 3.2):
        p.fenetre("s", x, 1.7, .9, 2.6)
    p.fenetre("o", -7.9 + 1.6, 1.2, 1.2, 2.6)
    for x, y in ((-2.2, -6.8), (3.8, -6.5), (-3, -2), (3, -2)):
        p.lampe_en(x, y)
    p.poste(3.8, -7.2)
    return p


def garage():
    p = Plan("garage", 14, 10, LISSE, ("beton", "98968e"), h=4.2, pied=("enduit", "a8432c", 1.1), **MOD)
    p.meuble("voiture_garage", -3.6, -7.0)
    p.meuble("pont_levage", -3.6, -7.0)
    p.meuble("voiture_bleue", 2.0, -7.4)
    p.meuble("etabli", 6.55, -7.0, 270)
    p.meuble("etabli", 6.55, -4.6, 270)
    p.meuble("outils_mur", 6.97, -7.0, 270)
    p.meuble("pneus", -6.5, -8.4, 90)
    p.meuble("pneus", -6.5, -6.6, 90)
    p.meuble("bidons", -6.2, -4.4, 90)
    p.meuble("accueil", 4.2, -2.4)
    p.meuble("armoire_archives", 6.7, -1.5, 270)
    p.meuble("plante_pot", -6.5, -.5)
    p.meuble("canape", -4.3, -.5, 180)
    for x in (-4.3, 4.3):
        p.fenetre("s", x, 2.6, .9, 2.9)
        p.fenetre("n", x, 2.0, 1.9, 3.2)
        p.lampe_en(x, -6.4)
        p.lampe_en(x, -2.4)
    p.poste(-.6, -6)
    return p


def aerodrome():
    p = Plan("aerodrome", 17, 15, ("tole", "8f9690"), ("beton", "9a978e"), h=5., **MOD)
    p.meuble("avion", -3.4, -8.2)
    p.meuble("helice", -3.4, -6.45)
    p.cloison(3.6, -15, 3.6, -6.6, [-8.0], 1.2)
    p.cloison(3.6, -6.6, 8.5, -6.6)
    b = p.salle(3.6, -15, 8.5, -6.6)                                       # la salle de contrôle
    b.n("poste_ecrans", None, .5)
    b.n("carte_lignes", None)
    b.e("armoire_electrique", 3.8)
    b.e("canape3", -1.5)
    b.o("bureau_chaise", 4.3)
    p.meuble("etabli", 8.05, -4.6, 270)
    p.meuble("outils_mur", 8.47, -4.6, 270)
    p.meuble("bidons", 7.8, -1.6, 270)
    p.meuble("pneus", -7.6, -13.9, 0)
    p.meuble("caisses", -5.4, -14.5)
    p.meuble("caisses", -1.0, -14.5)
    p.meuble("bidons", -7.7, -1.5, 90)
    for x in (-5, 5):
        p.fenetre("s", x, 3.0, 1.2, 3.6)
        p.lampe_en(x, -3)
    p.fenetre("n", -3.6, 3.0, 2.2, 3.8)
    for y in (-5, -10.5):
        p.fenetre("o", y, 2.6, 1.4, 3.4)
    for x, y in ((-3.4, -9), (-3.4, -13), (6, -10)):
        p.lampe_en(x, y)
    p.poste(5.4, -12.4)
    return p


def usine_engrais():
    p = Plan("usine_engrais", 17, 12, ("tole", "7f8f8c"), ("beton", "98968e"), h=5., **MOD)
    for x in (-6, -3.4, 3.4, 6):
        p.meuble("colonne_synthese", x, -10.6)
    p.meuble("cuve", -6.2, -6.9)
    p.meuble("cuve", -3.4, -6.9)
    p.meuble("cuve_cuivre", 3.4, -6.9)
    p.meuble("cuve", 6.2, -6.9)
    p.meuble("pupitre", 0, -10.8)
    p.meuble("armoire_electrique", 8.2, -3.8, 270)
    for x in (-7.3, -5.6, -3.9):
        p.meuble("sacs_grain", x, -2.9)
    p.meuble("sacs_grain", 5.6, -2.8)
    p.meuble("tuyaux", -8.47, -5, 90)
    p.meuble("tuyaux", -8.47, -9, 90)
    p.meuble("tuyaux", 8.47, -9, 270)
    for x in (-5, 5):
        p.fenetre("s", x, 2.4, 1.6, 3.8)
        p.fenetre("n", x, 2.4, 3.4, 4.6)
        p.lampe_en(x, -8.8)
        p.lampe_en(x, -3.5)
    p.lampe_en(0, -6)
    p.poste(0, -9.6)
    return p


def laboratoire():
    r = []
    for k, n in enumerate(("bas", "haut")):
        p = Plan("laboratoire_" + n, 15, 12, LISSE, RESINE, h=NIVEAU, pied=("enduit", ("8fb0ac", "9aa6bf")[k], .95), porte=k == 0, **MOD)
        p.escalier(0, -7.4, k == 0, k == 1)
        p.cloison(-7.5, -5.4, 7.5, -5.4, [-5.2, 0, 5.2], 1.2) if k == 0 else None
        p.cloison(-2.6, -7.4, -2.6, -5.4) if k == 0 else None
        p.cloison(2.6, -7.4, 2.6, -5.4) if k == 0 else None
        for s in (-1, 1):
            p.meuble("paillasse", s * 4.5, -9.2)
            p.meuble("hotte", s * 5.6, -11.55)
            p.meuble("armoire_pharmacie", s * 3.9, -11.78)
            p.meuble("armoire_pharmacie", s * 7.28, -8.2, -90 * s)
            p.fenetre("o" if s < 0 else "e", -10.4, 1.2, 1.0, 2.6)
            p.lampe_en(s * 4.5, -9)
            p.lampe_en(s * 4.5, -3)
            p.fenetre("s", s * 4.6, 2.2, .95, 2.7)
        if k == 0:
            p.meuble("accueil", -3.6, -3.4)
            p.meuble("canape3", 7.03, -2.4, 270)
            p.meuble("table_basse", 5.6, -2.4, 90)
            p.meuble("plante_palme", 7.1, -.5)
            p.meuble("plante_pot", -7.1, -.5)
            p.meuble("tableau", 7.47, -2.4, 270)
            p.meuble("armoire_archives", -7.2, -3.0, 90)
        else:
            p.meuble("paillasse", -4.6, -4.4)
            p.meuble("paillasse", 4.6, -4.4)
            p.meuble("poste_ecrans", 0, -2.6)
            p.meuble("tableau_noir", 7.47, -2.6, 270)
            p.meuble("baie_serveurs", -7.0, -1.9, 90)
            p.meuble("baie_serveurs", -7.0, -2.7, 90)
            p.poste(2.6, -5.0)
        r.append(p)
    return r


def centrale_nucleaire():
    p = Plan("centrale_nucleaire", 20, 15, ("beton", "b3b3ab"), RESINE, h=6., pied=("enduit", "c9a23a", .5), **MOD)
    p.meuble("reacteur", -4.4, -9.4)
    p.cloison(3.0, -15, 3.0, -5.6, [-7.4], 1.2)
    p.cloison(3.0, -5.6, 10, -5.6, [8.4], 1.2)
    c = p.salle(3.0, -15, 10, -5.6)                                       # la salle de commande
    c.n("ecran_mural", None)
    c.n("pupitre", 1.5)
    c.n("pupitre", 3.5)
    c.n("pupitre", 5.5)
    c.c("poste_ecrans", -1.5, .3)
    c.c("poste_ecrans", 1.5, .3)
    c.e("armoire_electrique", -3.2)
    d = p.salle(3.0, -5.6, 10, 0)
    d.e("turbine", 2.7)
    d.n("armoire_electrique", 1.3)
    d.n("armoire_electrique", 2.9)
    p.meuble("cuve", -8.9, -13.9)
    p.meuble("cuve", -8.9, -3.0)
    p.meuble("combinaison", -2.0, -.6, 180)
    p.meuble("combinaison", -3.1, -.6, 180)
    p.meuble("tuyaux", -9.97, -6.0, 90)
    p.meuble("tuyaux", -9.97, -9.0, 90)
    p.meuble("tuyaux", -4.4, -14.97)
    p.meuble("pupitre", -.9, -14.5)
    for x in (-5.5, 6.5):
        p.fenetre("s", x, 1.8, 2.4, 3.8)
    for x, y in ((-4.4, -12.5), (-4.4, -5), (-8, -9), (0, -2.5), (6.5, -12), (6.5, -8), (6.5, -3)):
        p.lampe_en(x, y)
    p.poste(6.5, -12.9)
    return p


def usine_puces():
    p = Plan("usine_puces", 18, 12, ENDUIT("e6eaec"), ("carreau", "d5dadb"), h=3.8, pied=("enduit", "e0b94a", .3), plinthe="8f979a", portes_c="aeb8bd", lampe="ffe9a0")
    p.cloison(-9, -4.0, 9, -4.0, [0], 1.2, libre=True)
    p.meuble("sas_air", 0, -4.65)
    s = p.salle(-9, -12, 9, -4.0)
    for i in range(3):
        for c in (-1, 1):
            p.meuble("machine_puces", c * (2.6 + i * 2.5), -11.2) if i else None
            p.meuble("machine_puces", c * (3.2 + i * 2.5), -8.0) if i < 2 else None
    p.meuble("poste_ecrans", 0, -10.9)
    h = p.salle(-9, -4.0, 9, 0)
    for i in range(3):
        h.n("combinaison", 3.2 + i * 1.0)
    h.n("banc_bois", 13.0)
    h.o("accueil", None, .85)
    h.e("canape3", None)
    h.s("plante_pot", -.5)
    h.s("plante_palme", .5)
    for x in (-5, 5):
        p.fenetre("s", x, 2.8, .7, 2.9)
        p.lampe_en(x, -2)
        for y in (-9.6, -6.4):
            p.lampe_en(x, y)
    p.poste(1.6, -7.2)
    return p


def centre_spatial():
    b = Plan("centre_spatial_bas", 20, 15, LISSE, RESINE, h=NIVEAU, pied=("enduit", "3c5d80", .95), **MOD)
    b.escalier(-8.0, -10.4, True, False)
    b.meuble("capsule", -3.6, -8.6)
    b.meuble("maquette_fusee", 0, -8.6)
    b.meuble("combinaison", 1.6, -8.2)
    b.cloison(3.4, -15, 3.4, -5.4, [-7.0], 1.2)
    b.cloison(3.4, -5.4, 10, -5.4)
    q = b.salle(3.4, -15, 10, -5.4)                                       # l'atelier d'assemblage
    q.n("machine_puces", 1.5)
    q.n("paillasse", -1.5)
    q.c("etabli", .2, -.6)
    q.e("capsule", 5.9)
    q.o("caisses", 3.6)
    b.meuble("accueil", 2.9, -3.2, 0)
    b.meuble("canape3", -9.53, -3.4, 90)
    b.meuble("canape3", 9.53, -2.6, 270)
    b.meuble("table_basse", -8.0, -3.4, 90)
    b.meuble("plante_palme", -9.5, -.5)
    b.meuble("plante_palme", 9.5, -.5)
    b.meuble("carte_lignes", -2.6, -14.97)
    b.meuble("maquette_fusee", -5.0, -14.2)
    b.meuble("maquette_fusee", 1.6, -14.2)
    h = Plan("centre_spatial_controle", 20, 15, ENDUIT("3a4a58"), RESINE, h=NIVEAU, porte=False, pied=("enduit", "2a3540", .95), **MOD)
    h.escalier(-8.0, -10.4, False, True)
    for x in (-3.2, 1.2, 5.6):
        h.meuble("ecran_mural", x, -14.97)
    for j, y in enumerate((-12.0, -9.0, -6.0)):
        for x in (-3.4, 0, 3.4, 6.8):
            h.meuble("poste_ecrans", x, y, 180)
    for i in range(4):
        h.meuble("baie_serveurs", 9.5, -13.4 + i * .8, 270)
    h.meuble("table_conseil", -6.4, -3.0)
    h.meuble("globe", -9.3, -5.6)
    h.meuble("plante_palme", 9.4, -.6)
    for p in (b, h):
        for x in (-6, -3, 3, 6):
            p.fenetre("s", x, 2.0, .6, 2.8)
        p.fenetre("o", -4.6, 2.0, .6, 2.8) if p is h else None
        for x in (-6, 0, 6):
            for y in (-3.5, -9.5):
                p.lampe_en(x, y)
    h.poste(1.7, -10.4)
    return [b, h]


def centre_calcul():
    r = []
    for k, n in enumerate(("bas", "haut")):
        p = Plan("centre_calcul_" + n, 16, 12, LISSE, RESINE, h=NIVEAU, pied=("enduit", "5a6f8f", .95), porte=k == 0, **MOD)
        p.escalier(6.4, -7.4, k == 0, k == 1)
        for j, y in enumerate((-11.3, -8.6) + ((-5.9,) if k else ())):
            for i in range(12):
                p.meuble("baie_serveurs", -7.3 + i * .78 + (0 if i < 6 else 1.3), y)
        if k == 0:
            p.meuble("accueil", -4.2, -3.4)
            p.meuble("canape3", -7.53, -2.6, 90)
            p.meuble("poste_ecrans", 3.6, -3.4)
            p.meuble("plante_palme", 7.4, -.6)
            p.meuble("plante_pot", -7.5, -.6)
        else:
            for x in (-5.4, -1.8, 1.8, 5.4):
                p.meuble("poste_ecrans", x, -2.0)
            p.meuble("ecran_mural", 7.97, -4.4, 270)
            p.poste(0, -3.7)
        for x in (-5, 5):
            p.fenetre("s", x, 2.6, .8, 2.7)
        for x in (-5, 0, 5):
            for y in (-2.6, -7.2, -10):
                p.lampe_en(x, y) if x < 5 or y > -5 else None
        r.append(p)
    return r


def ferme_verticale():
    r = []
    for k, n in enumerate(("bas", "milieu", "haut")):
        p = Plan("ferme_verticale_" + n, 13, 11, LISSE, RESINE, h=NIVEAU, pied=("enduit", "7fa86a", .95), porte=k == 0, **MOD)
        p.escalier(4.9, -6.4, k < 2, k > 0)
        for j, y in enumerate((-10.6, -8.5, -6.4) + ((-4.3, -2.2) if k else ())):
            for i in range(3):
                p.meuble("bacs_culture" if (i + j + k) % 2 else "bac_hydro", -5.15 + i * 2.55 , y) if k == 0 or True else None
        if k == 0:
            p.meuble("etabli", -5.4, -2.9)
            p.meuble("caisses", -5.7, -.5, 180)
            p.meuble("cuve", 5.5, -3.9)
            p.meuble("pupitre", 6.1, -1.7, 270)
            p.meuble("linges", -3.4, -.3, 180)
        else:
            p.meuble("table_cafe", 4.4, -3.0)
            p.meuble("plante_palme", 6.0, -.6)
        for x in (-4, 4):
            p.fenetre("s", x, 2.6, .5, 2.9)
        for y in (-2.5,):
            p.fenetre("o", y, 1.8, .5, 2.9)
        for x in (-3, 2.9):
            for y in (-3, -7.5):
                p.lampe_en(x, y)
        r.append(p)
    r[0].poste(-1.2, -3.4)
    return r


def centrale_fusion():
    p = Plan("centrale_fusion", 20, 15, ("enduit", "c9d0d4"), RESINE, h=6., pied=("enduit", "4f7f9a", .95), **MOD)
    p.meuble("tokamak", 0, -8.8)
    for s in (-1, 1):
        for i in range(3):
            p.meuble("armoire_electrique", s * 9.7, -13.6 + i * 1.5, -90 * s)
        p.meuble("cuve", s * 5.6, -13.9)
        p.meuble("cuve_cuivre", s * 7.5, -13.9)
        p.meuble("poste_ecrans", s * 6.2, -4.4)
        p.meuble("pupitre", s * 9.5, -7.6, -90 * s)
        p.meuble("plante_palme", s * 9.4, -.6)
        p.fenetre("s", s * 6, 3.0, .8, 3.4)
        for y in (-3.5, -11):
            p.lampe_en(s * 6, y)
    p.meuble("ecran_mural", 0, -14.97)
    p.meuble("pupitre", -1.1, -14.55)
    p.meuble("pupitre", 1.1, -14.55)
    p.lampe_en(0, -4.5)
    p.lampe_en(0, -12.8)
    p.poste(0, -5.3)
    return p


# ================================================================== qui a quel plan
# étages, du bas vers le haut ; « chez soi » : où l'on trouve, au premier étage, le logement du joueur [étage, x0, y0, x1, y1, numéro]
def batiments():
    r = {"tour_jardin": {"etages": [tour_hall()] + [tour_etage(n) for n in range(3)] + [None] * 5 + [tour_toit()], "suite": [0, 1, 2, 3, 1, 2, 3, 1, 2, 9], "logement": [1, 0, -7.4, 6, 0, 5], "ascenseur": True},
         "immeuble": {"etages": [immeuble_hall(), immeuble_etage(0), immeuble_etage(1), immeuble_haut()], "suite": [0, 1, 2, 1, 2, 1, 3], "logement": [1, -3, -7.4, 3, 0, 4], "ascenseur": True}}
    for nom, f in (("bureau_telegraphe", telegraphe), ("bains", bains), ("thermes", thermes), ("forge", forge), ("caserne", caserne), ("ecurie", ecurie),
                   ("moulin_eau", lambda: moulin("moulin_eau", ("moellon", "a39a88"), ("pave", "8f8676"))), ("moulin_vent", lambda: moulin("moulin_vent", ("clin", "8f7050"), ("planche", "7d5c3e"))),
                   ("tour_guet", tour_guet), ("horloge", horloge), ("monastere", monastere), ("chateau_fort", chateau), ("draperie", draperie), ("hotel_de_ville", hotel_de_ville), ("universite", universite), ("cathedrale", cathedrale), ("halle", halle), ("hotel_dieu", hotel_dieu),
                   ("observatoire", observatoire), ("atelier_machines", atelier_machines), ("filature", filature), ("gare", gare), ("hopital", hopital), ("cabinet_physique", cabinet_physique), ("acierie", acierie), ("halle_dynamos", halle_dynamos), ("salle_accumulateurs", salle_accumulateurs), ("pompe_a_feu", pompe_a_feu),
                   ("centrale_electrique", centrale_electrique), ("fonderie_aluminium", fonderie_aluminium), ("hangar_tracteurs", hangar_tracteurs), ("antenne_radio", antenne_radio), ("garage", garage), ("gare_routiere", gare_routiere), ("aerodrome", aerodrome), ("usine_engrais", usine_engrais), ("laboratoire", laboratoire), ("centrale_nucleaire", centrale_nucleaire), ("usine_puces", usine_puces), ("centre_spatial", centre_spatial), ("centre_calcul", centre_calcul),
                   ("ferme_verticale", ferme_verticale), ("centrale_fusion", centrale_fusion)):
        q = f()
        q = q if isinstance(q, list) else [q]
        r[nom] = {"etages": q, "suite": list(range(len(q)))}
    return r


def plans():
    return {p.nom: p for b in batiments().values() for p in b["etages"] if p}


if __name__ == "__main__":
    B = batiments()
    P = plans()
    faux = 0
    for nom, p in P.items():
        for d in p.verifie():
            print(nom, ":", d)
            faux += 1
    print(len(B), "bâtiments,", len(P), "plans,", faux, "fautes")
    sert = sorted({m[0] for p in P.values() for m in p.mob})
    print("meubles jamais posés :", [n for n in MOBILIER if n not in sert])
    if "--verifie" in sys.argv:
        sys.exit(faux > 0)
    cat = {}
    for n in sert:
        l, q, h, forme = MOBILIER[n][2:]
        cat[n] = {"t": [round(l * U, 1), round(q * U, 1)], "h": h, "forme": forme}
        g = GENS.get(n) or GENS.get(n.rstrip("0123456789"))
        if g:
            cat[n]["gens"] = [[a, round(x * U, 1), round(y * U, 1), r] for a, x, y, r in g]
        if n in TOURNE:
            cat[n]["tourne"] = TOURNE[n]
    bat = {}
    for nom, b in B.items():
        bat[nom] = {"etages": [b["etages"][i].nom for i in b["suite"]]}
        if "logement" in b:
            e, *z, n = b["logement"]
            bat[nom]["logement"] = {"etage": e, "zone": [round(v * U) for v in z], "numero": n}
    o = {"note": "Écrit par outils/modeles3d/plans_interieurs.py (ne pas retoucher à la main). L'intérieur des grands bâtiments en 3D, étage par étage : murs [x0, y0, x1, y1] et meubles [sorte, x, y, angle] depuis le milieu de la porte, en unités ; escalier [x, y, monte, descend] ; postes : où l'on fait ce que le bâtiment permet ; « gens » d'un meuble : [geste, x, y, angle].",
         "niveau_m": NIVEAU, "cage": [CAGE * U, VOLEE * U, PALIER * U], "batiments": bat, "meubles": cat, "plans": {n: p.json() for n, p in P.items()}}
    ch = ICI + "/../../data/carte/plans_interieurs.json"
    with open(ch, "w") as f:
        f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v, ensure_ascii=False) if not isinstance(v, dict) else "{\n" + ",\n".join("  %s: %s" % (json.dumps(a), json.dumps(w, ensure_ascii=False, separators=(",", ":"))) for a, w in v.items()) + "\n}") for k, v in o.items()) + "\n}\n")
    print(os.path.getsize(ch) // 1024, "Ko")
