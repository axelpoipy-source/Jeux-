"""Toutes les bêtes à quatre pattes : une même façon de faire (corps en gaines ovales, pattes à trois segments, squelette
commun), des mesures par espèce, et leurs allures (repos, brouter, marche, course, chute).

    python faune.py ../../assets/modeles [gestes] [noms…]      (gestes : refait les mouvements, garde les corps)

Mesures : tout est en parts de la hauteur au garrot G (m) ; z vers l'avant, y vers le haut. Écrit aussi
data/vue3d_allures.json : la longueur d'une foulée, pour que les pieds ne glissent pas dans le jeu."""
import json
import os
import sys
import numpy as np
from argile import Forme, assemble, boule, fuseau, meche, nuage, oeuf, rgb, tourner
from glb import ecrire, quat, reanimer
from gestes import arc, plie


def _u(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


def spline(P, n=6):
    """Une courbe douce par les points P (chaque ligne : position puis rayons)."""
    P = np.asarray(P, float)
    if len(P) < 3:
        return P
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(Q) - 2):
        a, b, c, d = Q[i - 1:i + 3]
        for t in np.arange(n) / n:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])


def gaine(P, n=5):
    """Un tuyau ovale. P : (x, y, z, demi-largeur, demi-hauteur), le long d'une courbe."""
    S = spline(P, n)
    S[:, 3:] = np.maximum(S[:, 3:], .002)
    c, r = S[:, :3], S[:, 3:]
    seg = []
    for i in range(len(c) - 1):
        d = c[i + 1] - c[i]
        l = np.linalg.norm(d)
        if l < 1e-6:
            continue
        d = d / l
        co = _u(np.array([1., 0, 0]) - d * d[0])
        seg.append((c[i], d, l, co, np.cross(d, co), r[i], r[i + 1]))
    ra = np.maximum(r[:, 0], r[:, 1])

    def f(p):
        o = np.full(len(p), 1e3)
        for a, d, l, co, ha, r0, r1 in seg:
            q = p - a
            t = np.clip(q @ d / l, 0, 1)
            q = q - (t * l)[:, None] * d
            R = r0 + (r1 - r0) * t[:, None]
            x, y, z = q @ co, q @ ha, q @ d
            m = R.min(axis=1)
            u = np.stack([x / R[:, 0], y / R[:, 1], z / m], 1)
            k0 = np.linalg.norm(u, axis=1)
            k1 = np.linalg.norm(np.stack([x / R[:, 0] ** 2, y / R[:, 1] ** 2, z / m ** 2], 1), axis=1)
            o = np.minimum(o, np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -m))
        return o
    return f, (c - ra[:, None]).min(axis=0), (c + ra[:, None]).max(axis=0)


# ------------------------------------------------------------- les patrons : du plus général au plus particulier
ONGULE = dict(
    G=1.0, tri=5200, poil=.004, brosse=(1, 1, .45),
    # z, y, demi-largeur, demi-hauteur : de la croupe au poitrail
    tronc=[(-.60, .83, .055, .09), (-.52, .80, .135, .165), (-.36, .775, .165, .205), (-.10, .735, .170, .205), (.14, .720, .175, .225), (.34, .735, .150, .235), (.46, .74, .10, .17)],
    cou=[(.36, .80, .115, .20), (.50, .96, .080, .135), (.62, 1.14, .062, .095), (.68, 1.26, .058, .080)],
    # la tête, dans son axe : distance depuis la nuque, écart vers le haut, demi-largeur, demi-hauteur (parts de sa longueur)
    tete=[(-.04, .02, .17, .20), (.14, .04, .21, .24), (.36, .02, .190, .215), (.60, -.01, .135, .165), (.82, -.03, .118, .135), (.97, -.04, .112, .105)],
    lt=.36, inc=-28, front="dos", mufle=.10,
    oreille=(.17, .042, 32, -12), oeil=(.29, .115, .150, .060),
    av=[(.30, .78), (.27, .50), (.30, .285), (.285, .075), (.315, .0)], ar=[(-.40, .80), (-.30, .52), (-.505, .335), (-.455, .075), (-.42, .0)],
    xav=.105, xar=.105, ray_av=(.082, .050, .032, .022), ray_ar=(.115, .062, .034, .023), sabot=(.026, .034, .036), pied="sabot",
    queue=[(-.605, .86), (-.655, .78), (-.66, .68)], rq=(.030, .014), touffe=None,
    dos="6b4527", flanc="8d5f38", bas="d9c19b", pattes="6b4a2f", nez="241a16", crin=None, cornes=None, broute=True, foulee=(1.05, 2.4), saut=0.)


def var(base, **k):
    d = dict(base)
    d.update(k)
    return d


CERVIDE = var(ONGULE)
BOVIN = var(ONGULE, tri=6000,
            tronc=[(-.70, .84, .06, .10), (-.62, .80, .175, .19), (-.44, .765, .21, .245), (-.12, .69, .245, .285), (.14, .685, .235, .300), (.34, .72, .190, .315), (.48, .69, .12, .22)],
            cou=[(.32, .78, .150, .27), (.50, .84, .115, .215), (.64, .92, .098, .160), (.72, .97, .095, .13)],
            tete=[(-.04, .03, .20, .20), (.12, .05, .235, .24), (.36, .02, .20, .215), (.62, -.01, .150, .165), (.86, -.03, .150, .135), (.98, -.05, .130, .10)],
            lt=.40, inc=-38, mufle=.16, oreille=(.17, .055, 8, -8), oeil=(.30, .11, .185, .050),
            av=[(.30, .72), (.25, .46), (.29, .275), (.28, .080), (.31, .0)], ar=[(-.48, .76), (-.36, .50), (-.575, .325), (-.535, .080), (-.50, .0)],
            xav=.135, xar=.135, ray_av=(.110, .070, .046, .034), ray_ar=(.155, .085, .048, .035), sabot=(.040, .040, .050),
            queue=[(-.715, .88), (-.775, .70), (-.765, .42)], rq=(.026, .012), touffe=(.040, .14), foulee=(1.10, 2.1))
CANIDE = var(ONGULE, tri=5000, poil=.008, brosse=(1, .8, .32),
             tronc=[(-.58, .86, .06, .09), (-.50, .82, .125, .155), (-.34, .80, .135, .165), (-.08, .765, .145, .185), (.16, .73, .165, .235), (.34, .74, .150, .235), (.46, .75, .105, .17)],
             cou=[(.34, .84, .135, .195), (.48, .95, .118, .165), (.60, 1.04, .105, .135)],
             tete=[(-.06, .02, .25, .25), (.12, .06, .31, .29), (.32, .04, .275, .25), (.48, -.02, .190, .195), (.72, -.05, .165, .170), (.94, -.05, .145, .150)],
             lt=.30, inc=-7, mufle=.10, oreille=(.120, .052, 62, 2), oeil=(.38, .115, .175, .052),
             av=[(.30, .76), (.25, .49), (.27, .235), (.275, .085), (.335, .025)], ar=[(-.40, .80), (-.27, .52), (-.50, .295), (-.455, .085), (-.395, .025)],
             xav=.095, xar=.090, ray_av=(.092, .055, .040, .036), ray_ar=(.120, .066, .036, .034), sabot=(.046, .034, .066), pied="patte",
             queue=[(-.60, .88), (-.74, .76), (-.82, .58), (-.84, .44)], rq=(.050, .030), qg=.030, broute=False, foulee=(1.25, 3.0))
RONGEUR = var(CANIDE, tri=2600, poil=.010, broute=True)

ESPECES = {
    "cerf": var(CERVIDE, G=1.25, tri=7000, crin=("cou", "4a2c1b"), cornes="cerf", dos="5f3820", flanc="8d5830", bas="d8bd93", pattes="5c3a24"),
    "biche": var(CERVIDE, G=1.08, dos="7a4e2b", flanc="a06a3c", bas="e0c8a0", pattes="8a5c37",
                 cou=[(.36, .80, .095, .17), (.50, .97, .062, .105), (.62, 1.16, .050, .076), (.68, 1.28, .048, .068)], oreille=(.20, .050, 34, -12)),
    "renne": var(CERVIDE, G=1.10, tri=7000, crin=("fanon", "e4dccb"), cornes="renne", dos="5a4a3d", flanc="7d6a58", bas="ddd2bf", pattes="4d3f34", poil=.007,
                 cou=[(.36, .76, .130, .21), (.52, .86, .105, .165), (.66, .98, .085, .125), (.74, 1.06, .075, .10)], lt=.38, inc=-32, mufle=.13, oreille=(.12, .040, 26, -14),
                 ray_av=(.090, .056, .037, .028), ray_ar=(.122, .066, .038, .028), sabot=(.036, .034, .046)),
    "gazelle": var(CERVIDE, G=.70, tri=4600, cornes="gazelle", dos="a8713a", flanc="c58f50", bas="f3e7d0", pattes="c99a62", bande="4b2f1c", oreille=(.21, .042, 40, -10),
                   ray_av=(.070, .042, .025, .019), ray_ar=(.100, .052, .027, .019), sabot=(.021, .032, .030), foulee=(1.25, 3.4), saut=.06,
                   cou=[(.36, .80, .092, .16), (.48, .98, .058, .098), (.58, 1.17, .048, .072), (.63, 1.28, .046, .066)], queue=[(-.60, .86), (-.66, .76), (-.67, .64)], rq=(.026, .012), touffe=(.022, .06), noir_queue=1),
    "bouquetin": var(CERVIDE, G=.88, tri=6000, cornes="bouquetin", dos="5e4a35", flanc="84694c", bas="cdb796", pattes="4a3828", barbe="4f3b2a", poil=.006,
                     tronc=[(-.60, .84, .055, .10), (-.52, .80, .15, .18), (-.36, .76, .19, .225), (-.10, .71, .205, .235), (.14, .70, .205, .255), (.34, .725, .170, .260), (.46, .73, .11, .18)],
                     cou=[(.36, .80, .130, .20), (.50, .95, .100, .150), (.60, 1.10, .085, .11), (.64, 1.18, .080, .095)], lt=.34, inc=-32, oreille=(.13, .036, 20, -14),
                     ray_av=(.092, .058, .040, .030), ray_ar=(.125, .070, .042, .031), sabot=(.036, .036, .046), queue=[(-.60, .88), (-.645, .85), (-.67, .78)]),
    "mouflon": var(CERVIDE, G=.78, tri=5600, cornes="mouflon", dos="4a3324", flanc="7a5336", bas="e3d6c0", pattes="3d2b20", selle="c4b299", poil=.007, crin=("fanon", "3b281c"),
                   tronc=[(-.60, .83, .055, .10), (-.52, .79, .155, .18), (-.36, .75, .20, .225), (-.10, .70, .215, .235), (.14, .69, .215, .255), (.34, .72, .175, .260), (.46, .73, .11, .18)],
                   cou=[(.36, .80, .135, .21), (.50, .94, .108, .155), (.60, 1.07, .092, .12), (.64, 1.14, .085, .10)], lt=.36, inc=-32, oreille=(.13, .036, 10, -14),
                   ray_av=(.092, .058, .040, .030), ray_ar=(.125, .070, .042, .031), sabot=(.036, .036, .046), queue=[(-.60, .86), (-.64, .82), (-.65, .75)]),
    "chevre": var(CERVIDE, G=.68, tri=5000, cornes="chevre", dos="d8cfc0", flanc="e6dfd2", bas="f2ede2", pattes="c9bca8", barbe="efe8da", poil=.008,
                  tronc=[(-.60, .84, .055, .10), (-.52, .80, .15, .18), (-.36, .75, .20, .225), (-.10, .70, .215, .240), (.14, .70, .200, .250), (.34, .73, .160, .250), (.46, .75, .10, .17)],
                  cou=[(.36, .82, .110, .18), (.48, .97, .082, .125), (.57, 1.12, .070, .095), (.60, 1.20, .068, .085)], lt=.34, inc=-34, oreille=(.19, .042, -6, -10),
                  ray_av=(.085, .052, .038, .028), ray_ar=(.115, .062, .040, .029), sabot=(.034, .036, .044), queue=[(-.60, .88), (-.655, .90), (-.70, .86)], pis=1),
    "mouton": var(CERVIDE, G=.70, tri=5600, dos="e4dac6", flanc="e9e1cf", bas="e2d7c2", pattes="6b5a49", tete_c="5a493b", laine=.030, poil=0.,
                  tronc=[(-.62, .80, .10, .13), (-.52, .76, .215, .23), (-.34, .73, .255, .275), (-.08, .70, .265, .285), (.16, .70, .255, .285), (.36, .74, .215, .270), (.48, .77, .13, .18)],
                  cou=[(.36, .82, .165, .20), (.48, .93, .135, .16), (.57, 1.02, .105, .12)], lt=.33, inc=-32, oreille=(.16, .042, -10, -10),
                  ray_av=(.080, .050, .040, .030), ray_ar=(.110, .062, .042, .031), sabot=(.036, .036, .046), queue=[(-.62, .82), (-.68, .74), (-.69, .60)], rq=(.045, .035)),
    "aurochs": var(BOVIN, G=1.65, tri=7000, cornes="aurochs", dos="2c1d15", flanc="3b271b", bas="4a3324", pattes="2a1c15", raie="8c6b48", mufle_c="cbb79c", poil=.006),
    "vache": var(BOVIN, G=1.32, cornes="vache", dos="8c4a24", flanc="a35c31", bas="d8b48c", pattes="8a4e2a", nez="c98f7c", pis=1, mufle_c="d9b79b",
                 tronc=[(-.72, .90, .06, .08), (-.64, .84, .190, .185), (-.44, .775, .225, .255), (-.12, .695, .260, .300), (.14, .690, .235, .295), (.34, .74, .180, .275), (.46, .72, .11, .19)]),
    "buffle": var(BOVIN, G=1.50, tri=6600, cornes="buffle", dos="2b2725", flanc="38322e", bas="453d37", pattes="2a2624", mufle_c="1d1a19", oreille=(.19, .065, -14, -8), poil=.004,
                  tronc=[(-.70, .82, .06, .10), (-.62, .79, .185, .195), (-.44, .755, .225, .25), (-.12, .68, .260, .295), (.14, .685, .255, .315), (.34, .73, .210, .330), (.48, .69, .135, .23)]),
    "cheval": var(ONGULE, G=1.38, tri=6600, dos="a87844", flanc="bf9058", bas="ead7b4", pattes="33251c", mufle_c="efe2c8", crin=("brosse", "2a1c15"), raie="4a3120", nez="3a2c26", poil=.003,
                  tronc=[(-.62, .85, .06, .09), (-.54, .815, .155, .175), (-.38, .785, .185, .215), (-.10, .72, .195, .225), (.14, .715, .190, .240), (.32, .745, .155, .240), (.44, .75, .10, .17)],
                  cou=[(.32, .83, .110, .22), (.46, .99, .080, .165), (.58, 1.14, .064, .120), (.66, 1.23, .060, .095)],
                  tete=[(-.04, .02, .14, .20), (.12, .02, .180, .235), (.30, -.01, .165, .225), (.52, .005, .118, .160), (.72, .0, .108, .135), (.87, -.015, .118, .140), (.97, -.04, .104, .108)],
                  lt=.385, inc=-46, mufle=.13, ganache=(.20, -.09, .105, .150), oreille=(.125, .036, 74, 4), oeil=(.30, .085, .142, .044),
                  av=[(.27, .74), (.23, .50), (.255, .295), (.245, .085), (.285, .0)], ar=[(-.42, .79), (-.29, .53), (-.52, .345), (-.475, .085), (-.435, .0)],
                  ray_av=(.092, .058, .035, .026), ray_ar=(.135, .074, .037, .027), sabot=(.038, .042, .048), entier=1,
                  queue=[(-.63, .88), (-.70, .76), (-.71, .52), (-.70, .30)], rq=(.026, .012), qg=0., foulee=(1.25, 3.2)),
    "loup": var(CANIDE, G=.80, dos="5b554e", flanc="857a6b", bas="d3c8b4", pattes="a5967f", crin=("collier", "8d8272")),
    "chien": var(CANIDE, G=.58, tri=4600, dos="8a5a2e", flanc="b57d43", bas="ecd9b6", pattes="cfa069", poil=.006, oreille=(.15, .060, 40, 4),
                 queue=[(-.60, .90), (-.72, 1.02), (-.70, 1.20), (-.58, 1.24)], rq=(.045, .030), qg=.02),
    "hyene": var(CANIDE, G=.85, dos="6d5a42", flanc="a08a68", bas="b8a583", pattes="4f4133", taches="3a2c20", crin=("brosse", "4b3a29"), oreille=(.13, .072, 62, 2),
                 tronc=[(-.55, .70, .06, .09), (-.48, .69, .115, .15), (-.34, .715, .135, .175), (-.08, .735, .155, .195), (.16, .745, .175, .235), (.34, .775, .160, .235), (.46, .79, .115, .18)],
                 cou=[(.34, .88, .135, .195), (.50, .99, .115, .165), (.64, 1.06, .105, .135)],
                 tete=[(-.06, .02, .27, .26), (.14, .05, .32, .29), (.34, .03, .28, .26), (.52, -.03, .220, .220), (.74, -.05, .195, .195), (.93, -.055, .165, .170)],
                 ar=[(-.38, .70), (-.25, .45), (-.46, .265), (-.42, .085), (-.36, .025)], queue=[(-.565, .74), (-.65, .64), (-.67, .48)], rq=(.032, .028), qg=.015),
    "lion_cavernes": var(CANIDE, G=1.12, tri=6600, dos="a27c4b", flanc="bd9862", bas="e8d7b2", pattes="c3a06c", crin=("criniere", "7c5631"), oreille=(.09, .060, 50, 0), poil=.005,
                         tronc=[(-.64, .82, .06, .09), (-.55, .78, .135, .165), (-.36, .755, .150, .185), (-.08, .715, .160, .195), (.18, .70, .175, .235), (.36, .725, .155, .230), (.48, .74, .11, .17)],
                         cou=[(.36, .82, .135, .195), (.50, .92, .115, .160), (.60, .99, .105, .13)],
                         tete=[(-.06, .02, .27, .27), (.14, .05, .31, .30), (.34, .05, .31, .29), (.52, .0, .255, .255), (.72, -.03, .240, .245), (.89, -.04, .215, .220)],
                         lt=.30, inc=-4, mufle=.14, oeil=(.42, .13, .185, .040), ray_av=(.100, .066, .052, .048), ray_ar=(.135, .078, .046, .046), sabot=(.060, .038, .076),
                         queue=[(-.65, .84), (-.80, .66), (-.84, .40), (-.94, .30)], rq=(.026, .018), qg=.0, touffe=(.040, .10), foulee=(1.35, 3.2)),
    "ours": var(CANIDE, G=1.12, tri=6600, dos="4a3322", flanc="5f4330", bas="6b4d38", pattes="3a281c", poil=.014, oreille=(.085, .062, 58, 0),
                tronc=[(-.60, .74, .10, .13), (-.52, .74, .195, .215), (-.34, .74, .235, .265), (-.06, .70, .260, .295), (.18, .725, .255, .315), (.36, .74, .215, .285), (.50, .72, .14, .20)],
                cou=[(.36, .82, .190, .24), (.52, .86, .160, .195), (.64, .89, .135, .160)],
                tete=[(-.06, .03, .28, .27), (.14, .06, .33, .31), (.34, .03, .28, .27), (.52, -.04, .215, .215), (.74, -.065, .190, .195), (.93, -.07, .165, .170)],
                lt=.33, inc=-8, mufle=.12, oeil=(.40, .11, .165, .036),
                av=[(.28, .72), (.25, .46), (.28, .200), (.28, .090), (.355, .030)], ar=[(-.40, .74), (-.28, .43), (-.43, .180), (-.42, .090), (-.33, .030)],
                xav=.150, xar=.145, ray_av=(.140, .095, .078, .070), ray_ar=(.175, .110, .080, .070), sabot=(.080, .045, .110),
                queue=[(-.655, .80), (-.69, .77), (-.70, .73)], rq=(.035, .025), qg=0., foulee=(1.05, 2.2), broute=True),
    "sanglier": var(CANIDE, G=.85, dos="33291f", flanc="4a3b2d", bas="5c4b3a", pattes="2b221b", poil=.014, crin=("brosse", "231b15"), defenses=(.10, "e9dfc6"), oreille=(.13, .055, 58, -4), broute=True,
                    tronc=[(-.62, .70, .06, .10), (-.54, .68, .150, .185), (-.36, .67, .185, .235), (-.08, .665, .205, .275), (.16, .69, .205, .305), (.34, .71, .180, .285), (.46, .69, .13, .21)],
                    cou=[(.34, .76, .175, .25), (.48, .76, .150, .205), (.58, .76, .125, .165)],
                    tete=[(-.06, .03, .26, .27), (.12, .05, .26, .27), (.34, .0, .20, .215), (.58, -.045, .135, .155), (.84, -.065, .112, .118), (.99, -.060, .112, .108)],
                    lt=.44, inc=-26, mufle=.12, oeil=(.32, .09, .120, .034),
                    av=[(.28, .66), (.25, .40), (.275, .215), (.27, .070), (.30, .0)], ar=[(-.42, .66), (-.31, .42), (-.485, .270), (-.45, .070), (-.42, .0)],
                    xav=.105, xar=.105, ray_av=(.095, .056, .036, .028), ray_ar=(.130, .070, .038, .028), sabot=(.032, .034, .040), pied="sabot",
                    queue=[(-.63, .74), (-.69, .62), (-.69, .48)], rq=(.014, .008), qg=0., touffe=(.018, .06), foulee=(1.0, 2.3)),
    "cochon": var(CANIDE, G=.72, tri=4400, dos="d99a86", flanc="e4ab97", bas="edbfac", pattes="d29583", nez="cf8674", poil=0., oreille=(.15, .065, 30, 26), broute=True,
                  tronc=[(-.66, .70, .08, .11), (-.57, .68, .195, .215), (-.36, .65, .235, .265), (-.08, .62, .250, .285), (.16, .635, .235, .285), (.36, .67, .195, .250), (.48, .69, .13, .18)],
                  cou=[(.36, .73, .180, .22), (.48, .76, .150, .185), (.58, .78, .130, .155)],
                  tete=[(-.06, .03, .28, .28), (.12, .06, .29, .29), (.34, .0, .24, .24), (.56, -.045, .180, .185), (.80, -.05, .155, .150), (.98, -.04, .150, .140)],
                  lt=.36, inc=-18, mufle=.10, oeil=(.34, .10, .185, .042),
                  av=[(.30, .62), (.27, .38), (.29, .205), (.285, .070), (.315, .0)], ar=[(-.46, .64), (-.35, .40), (-.52, .255), (-.485, .070), (-.455, .0)],
                  xav=.130, xar=.130, ray_av=(.100, .064, .048, .038), ray_ar=(.140, .078, .050, .039), sabot=(.040, .036, .048), pied="sabot",
                  queue=[(-.70, .76), (-.76, .78), (-.77, .70), (-.72, .72)], rq=(.018, .010), qg=0., foulee=(1.0, 2.0)),
    "mammouth": var(ONGULE, G=2.95, tri=9000, dos="4a2d1b", flanc="63402a", bas="4b2f1f", pattes="4a3020", poil=.022, brosse=(1.2, .22, 1.2), crin=("franges", "55351f"), cornes="mammouth", trompe=1, nez="4a3226",
                    tronc=[(-.50, .60, .10, .14), (-.44, .62, .180, .215), (-.30, .67, .225, .275), (-.06, .71, .245, .295), (.12, .75, .235, .300), (.28, .73, .200, .270), (.38, .70, .13, .19)],
                    cou=[(.24, .88, .150, .18), (.34, .93, .150, .165), (.42, .96, .140, .150)],
                    tete=[(-.10, .14, .42, .40), (.10, .22, .47, .50), (.34, .06, .42, .44), (.56, -.10, .30, .30), (.74, -.20, .20, .20)], lt=.34, inc=-48, mufle=0.,
                    oreille=(.10, .055, -30, -60), oeil=(.36, .07, .385, .024),
                    av=[(.22, .66), (.20, .40), (.215, .220), (.215, .070), (.235, .0)], ar=[(-.34, .62), (-.29, .37), (-.345, .200), (-.335, .070), (-.315, .0)],
                    xav=.115, xar=.115, ray_av=(.105, .080, .068, .068), ray_ar=(.120, .084, .068, .068), sabot=(.074, .045, .080), pied="colonne",
                    queue=[(-.50, .66), (-.55, .52), (-.55, .36)], rq=(.018, .010), touffe=(.020, .08), foulee=(.78, 1.15)),
    "lapin": var(RONGEUR, G=.22, dos="7a6650", flanc="96806a", bas="e8dfd0", pattes="a08a70", oreille=(.36, .085, 74, -16), bond=1, poil=.014,
                 tronc=[(-.86, .60, .12, .15), (-.70, .66, .29, .37), (-.42, .72, .34, .43), (-.10, .67, .31, .38), (.18, .60, .27, .33), (.38, .60, .21, .27), (.50, .62, .14, .19)],
                 cou=[(.36, .74, .19, .22), (.48, .86, .17, .19), (.56, .95, .15, .17)],
                 tete=[(-.08, .02, .27, .28), (.16, .05, .31, .33), (.42, .02, .28, .28), (.68, -.05, .21, .21), (.92, -.08, .14, .13)], lt=.56, inc=-20, mufle=.14, oeil=(.42, .10, .26, .066),
                 av=[(.26, .56), (.20, .34), (.30, .17), (.31, .07), (.42, .03)], ar=[(-.46, .56), (-.18, .32), (-.62, .16), (-.48, .055), (-.20, .035)],
                 xav=.14, xar=.21, ray_av=(.12, .075, .060, .060), ray_ar=(.23, .13, .065, .062), sabot=(.070, .042, .14),
                 queue=[(-.90, .66), (-.98, .74), (-1.0, .80)], rq=(.10, .09), qg=.02, queue_c="f1ebe0", foulee=(1.6, 4.2)),
    "marmotte": var(RONGEUR, G=.24, dos="6a4f35", flanc="8f7048", bas="b08a55", pattes="8a6a44", oreille=(.10, .070, 40, -10), poil=.018,
                    tronc=[(-.92, .50, .16, .17), (-.74, .54, .37, .36), (-.42, .60, .43, .42), (-.06, .62, .42, .40), (.24, .62, .36, .36), (.44, .64, .27, .28), (.56, .66, .18, .20)],
                    cou=[(.40, .72, .27, .27), (.52, .79, .23, .23), (.60, .84, .21, .21)],
                    tete=[(-.08, .02, .33, .32), (.16, .05, .37, .35), (.42, .02, .31, .30), (.68, -.04, .23, .22), (.92, -.06, .16, .15)], lt=.52, inc=-12, mufle=.16, oeil=(.44, .10, .27, .054),
                    av=[(.30, .52), (.24, .30), (.32, .15), (.33, .07), (.45, .03)], ar=[(-.50, .50), (-.36, .28), (-.58, .14), (-.54, .06), (-.38, .03)],
                    xav=.22, xar=.24, ray_av=(.14, .10, .075, .075), ray_ar=(.20, .12, .080, .078), sabot=(.085, .042, .12),
                    queue=[(-.95, .52), (-1.15, .40), (-1.38, .30), (-1.55, .30)], rq=(.10, .08), qg=.03, queue_c="3a2a1c", foulee=(1.5, 3.2)),
}
ESPECES["lievre_desert"] = var(ESPECES["lapin"], G=.27, dos="b08a5a", flanc="c9a676", bas="f2e6cf", pattes="d2b388", oreille=(.62, .105, 76, -18))
ESPECES["cheval_domestique"] = var(ESPECES["cheval"], G=1.48, dos="5f3419", flanc="7b4726", bas="8a5533", pattes="2a1a12", mufle_c="4a2f20", raie=None, crin=("longue", "1d130e"))
ESPECES["ane"] = var(ESPECES["cheval"], G=1.16, tri=6000, dos="6b5f55", flanc="87796b", bas="ddd2c0", pattes="7d7065", mufle_c="e6dccb", raie="2e2520", crin=("brosse", "2e2520"), oreille=(.27, .046, 70, 0), lt=.42, poil=.007, foulee=(1.15, 2.6))


# ------------------------------------------------------------- le corps
def reperes(t):
    """Les points d'attache, en mètres."""
    G = t["G"]
    v = lambda x, zy: np.array([x, zy[1], zy[0]]) * G
    R = {"cou": [np.array([0, y, z]) * G for z, y, _, _ in t["cou"]]}
    T = R["cou"][-1]
    a = np.radians(t["inc"])
    ax, ha = np.array([0, np.sin(a), np.cos(a)]), np.array([0, np.cos(a), -np.sin(a)])
    lt = t["lt"] * G
    R["T"], R["ax"], R["ha"], R["lt"] = T, ax, ha, lt
    R["dans_tete"] = lambda u, h=0., x=0.: T + (ax * u + ha * h + np.array([x, 0, 0])) * lt
    for c, s in (("g", 1), ("d", -1)):
        R["av." + c] = [v(s * t["xav"], q) for q in t["av"]]
        R["ar." + c] = [v(s * t["xar"], q) for q in t["ar"]]
        el, la, inco, rec = t["oreille"]
        o0 = R["dans_tete"](.10, t["tete"][1][3] * .66, s * t["tete"][1][2] * .74)
        i, r = np.radians(inco), np.radians(rec)
        d = _u(np.array([s * np.cos(i), np.sin(i), 0]) + np.array([0, 0, np.sin(r)]))
        R["or." + c] = (o0, o0 + d * el * G, d)
    R["queue"] = [np.array([0, y, z]) * G for z, y in t["queue"]]
    return R


def squelette(t):
    R = reperes(t)
    G = t["G"]
    os = [("bassin", None, np.array([0, t["ar"][0][1], t["ar"][0][0]]) * G), ("torse", "bassin", np.array([0, .80, -.02]) * G),
          ("cou1", "torse", R["cou"][0]), ("cou2", "cou1", R["cou"][len(R["cou"]) // 2]), ("tete", "cou2", R["T"])]
    for c in "gd":
        os.append(("oreille." + c, "tete", R["or." + c][0]))
    q = R["queue"]
    for i in range(len(q) - 1):
        os.append((f"queue{i}", "bassin" if i == 0 else f"queue{i - 1}", q[i]))
    if t.get("trompe"):
        for i, p in enumerate(trompe(t, R)[:-1]):
            os.append((f"trompe{i}", "tete" if i == 0 else f"trompe{i - 1}", p[:3]))
    for m, p in (("av", "torse"), ("ar", "bassin")):
        for c in "gd":
            for i, n in enumerate(("haut", "bas", "canon", "pied")):
                os.append((f"{m}.{n}.{c}", p if i == 0 else f"{m}.{('haut', 'bas', 'canon')[i - 1]}.{c}", R[f"{m}.{c}"][i]))
    return R, os


def trompe(t, R):
    G = t["G"]
    d = R["dans_tete"]
    b = d(.66, -.10)
    P = [b, b + np.array([0, -.13, .035]) * G, b + np.array([0, -.28, .045]) * G, b + np.array([0, -.42, .02]) * G, b + np.array([0, -.53, -.015]) * G, b + np.array([0, -.58, .045]) * G]
    r = np.array([.066, .056, .044, .034, .026, .020]) * G
    return np.c_[P, r, r]


def cornes(t, R, f):
    G, d, lt = t["G"], R["dans_tete"], R["lt"]
    k = t["cornes"]
    os_, pale = "c9ad85", "dcc6a0"
    for s in (-1, 1):
        x = lambda *p: np.array(p) * (s, 1, 1)
        if k in ("cerf", "renne"):
            b = d(.08, .22, s * .11)
            if k == "cerf":
                tr = [b, b + x(.055, .135, -.07), b + x(.185, .315, -.12), b + x(.245, .515, -.07), b + x(.205, .695, .03)]
                an = ((0, (.03, .06, .20), .03), (1, (.05, .07, .20), 0), (2, (.07, .12, .19), 0), (3, (.13, .14, -.03), 0), (3, (.02, .20, -.12), 0))
            else:
                tr = [b, b + x(.06, .16, -.14), b + x(.16, .34, -.24), b + x(.20, .56, -.20), b + x(.17, .74, -.04), b + x(.12, .84, .08)]
                an = ((0, (-.03, .02, .22), .02), (0, (.05, .10, .17), .05), (2, (.03, .06, -.12), 0), (3, (.08, .13, .06), 0), (4, (.06, .15, .02), 0), (4, (-.02, .14, -.07), 0), (5, (.02, .11, .08), 0))
            e = G / 1.25
            q = lambda p: b + (p - b) * e
            tr = [q(p) for p in tr]
            f.ajoute(meche([b - x(0, .04, 0) * e, *tr], .024 * e, .009 * e), os_, .006, lustre=.35)
            f.ajoute(boule(b, .030 * e), os_, .008)
            for i, v, h in an:
                v = x(*v) * e
                p = tr[i] + np.array([0, h, 0]) * e
                f.ajoute(meche([p, p + v * .55 + (0, -.01, 0), p + v + (0, .05 * e, 0)], .0155 * e, .005 * e), pale, .006, lustre=.35)
            continue
        if k == "gazelle":
            b = d(.10, .20, s * .09)
            P = [b, b + x(.03, .10, -.05) * G, b + x(.085, .22, -.12) * G, b + x(.10, .34, -.13) * G, b + x(.07, .44, -.08) * G]
            r, col = (.021 * G, .006 * G), "2b211b"
        elif k == "chevre":
            b = d(.08, .20, s * .09)
            P = [b, b + x(.03, .12, -.05) * G, b + x(.06, .22, -.14) * G, b + x(.10, .28, -.25) * G]
            r, col = (.026 * G, .008 * G), "8a7a62"
        elif k == "bouquetin":
            b = d(.12, .18, s * .10)
            P = [b + x(.05 * a / 9 * 2.2, .60 * np.sin(a / 9 * 2.35), -.46 * (1 - np.cos(a / 9 * 2.35)) * .86) * G for a in range(10)]
            r, col = (.052 * G, .012 * G), "6d5b45"
        elif k == "mouflon":
            b = d(.10, .16, s * .12)
            P = [b + x(.05 + .15 * (a / 12) ** .8, .17 * np.sin(a / 12 * 5.0) * (1 - .15 * a / 12), -.17 * (1 - np.cos(a / 12 * 5.0))) * G - x(.05, 0, 0) * G for a in range(13)]
            r, col = (.056 * G, .010 * G), "8b7455"
        elif k == "aurochs":
            b = d(.02, .16, s * .16)
            P = [b, b + x(.12, .02, .02) * G, b + x(.24, .07, .10) * G, b + x(.27, .16, .22) * G, b + x(.20, .26, .30) * G, b + x(.12, .33, .31) * G]
            r, col = (.036 * G, .008 * G), "d5c7a8"
        elif k == "vache":
            b = d(.02, .16, s * .17)
            P = [b, b + x(.08, .01, .01) * G, b + x(.15, .05, .06) * G, b + x(.16, .12, .11) * G]
            r, col = (.026 * G, .007 * G), "d9ccb0"
        elif k == "buffle":
            b = d(.04, .17, s * .08)
            P = [b, b + x(.14, -.03, -.03) * G, b + x(.29, -.07, -.07) * G, b + x(.39, .0, -.08) * G, b + x(.38, .13, -.05) * G, b + x(.30, .22, -.02) * G]
            r, col = (.066 * G, .010 * G), "4d463f"
        else:                                                                            # les défenses du mammouth
            b = d(.62, -.18, s * .22)
            P = [b, b + x(.04, -.13, .06) * G, b + x(.10, -.27, .17) * G, b + x(.14, -.31, .32) * G, b + x(.12, -.25, .45) * G, b + x(.05, -.13, .51) * G, b + x(-.0, -.04, .50) * G]
            r, col = (.046 * G, .016 * G), "d8caa8"
        S = spline(np.array(P), 5)
        u = np.linspace(0, 1, len(S))
        w = r[0] + (r[1] - r[0]) * u ** 1.3
        if k in ("bouquetin", "mouflon", "buffle", "gazelle"):
            w = w * (1 + (.13 if k != "buffle" else .05) * np.maximum(0, np.sin(u * {"bouquetin": 75, "mouflon": 110, "gazelle": 80, "buffle": 60}[k])) * (1 - u) ** .5)
        f.ajoute(gaine(np.c_[S, w * (.8 if k in ("bouquetin", "mouflon") else 1), w], 1), col, .006 * G, lustre=.5)
        if k in ("aurochs", "vache", "buffle"):
            f.ajoute(gaine(np.c_[S[-7:], w[-7:] * 1.04, w[-7:] * 1.04], 1), "2a2019", .004, lustre=.6)


def corps(t):
    f = Forme()
    G = t["G"]
    R = reperes(t)
    d = R["dans_tete"]
    lt = R["lt"]
    g = lambda P: gaine([(0, y * G, z * G, a * G, b * G) for z, y, a, b in P])
    laine = t.get("laine", 0)
    f.ajoute(g(t["tronc"]), t["flanc"], .02 * G)
    f.ajoute(g(t["cou"]), t["flanc"], .09 * G)
    tc = t.get("tete_c", t["flanc"])
    f.ajoute(gaine([(*d(u, h), a * lt, b * lt) for u, h, a, b in t["tete"]]), tc, .035 * G)
    u, h, a, b = t["tete"][-1]
    # la mâchoire, le mufle, les naseaux, la bouche
    if t["mufle"]:
        ch = 0. if t["pied"] == "sabot" else b * .30
        f.ajoute(gaine([(*d(.22, -.13), .12 * lt, .10 * lt), (*d(.52, -.13 - ch * .4), (.085 + ch * .5) * lt, .07 * lt), (*d(.90, -.115 - ch), a * .8 * lt, (.045 + ch * .5) * lt)]), t.get("mufle_c", t["bas"]), .03 * lt)
        if t.get("mufle_c"):
            f.ajoute(gaine([(*d(.80, h + .015), a * 1.12 * lt, b * 1.10 * lt), (*d(.97, h), a * 1.10 * lt, b * 1.05 * lt)]), t["mufle_c"], .02 * lt)
        nz = d(u + a * .45, h + b * .30)
        f.ajoute(oeuf(nz, (a * (.80 if t["pied"] == "sabot" else .62) * lt, b * .58 * lt, a * .55 * lt), (-t["inc"], 0, 0)), t["nez"], .012 * lt, lustre=.75)
        for s in (-1, 1):
            f.creuse(oeuf(d(u + a * .95, h + b * .32, s * a * .42), (a * .20 * lt, b * .17 * lt, a * .4 * lt), (-t["inc"], s * 25, 0)), "0a0605", .004 * lt)
            f.creuse(fuseau(d(u + a * .5, h - b * .62), d(.66, -.10, s * .80 * t["tete"][4][2] if len(t["tete"]) > 5 else .1 * s), .011 * lt, .006 * lt), "35211a", .010 * lt)
    ou, oy, ox, ro = t["oeil"]
    # l'œil affleure la peau, quelle que soit la forme du crâne
    X = np.linspace(0, .6, 240)
    ox = X[np.argmax(f.evalue(np.array([d(ou, oy, x) for x in X])) > 0)] - ro * .42
    t["oeil"] = (ou, oy, ox / .93, ro)
    for s in (-1, 1):
        f.ajoute(oeuf(d(ou - .01, oy + ro * .75, s * ox * .92), (ro * 1.1 * lt, ro * .62 * lt, ro * 1.7 * lt), (-t["inc"], 0, 0)), tc, .02 * lt)          # l'arcade
        f.creuse(boule(d(ou, oy, s * (ox + ro * .55)), ro * .95 * lt), "17100c", .012 * lt)
    for c, s in (("g", 1), ("d", -1)):
        o0, o1, dr = R["or." + c]
        el, la = t["oreille"][0] * G, t["oreille"][1] * G
        S = [(*(o0 - dr * la * .5), la * .55, la * .45), (*(o0 + dr * el * .25), la * .92, la * .42), (*(o0 + dr * el * .60), la * .85, la * .30), (*o1, la * .22, la * .14)]
        av = _u(np.array([s * .62, .10, 1]) - dr * (dr @ np.array([s * .62, .10, 1])))
        # une feuille creuse : large de côté, mince d'avant en arrière
        cote = np.cross(dr, av)
        def feuille(S=S, cote=cote, av=av, dr=dr, dec=0., k=1.):
            P = spline(np.array(S), 4)
            return [(p[:3] + av * dec, p[3] * k, p[4] * k) for p in P]
        def vol(L, cote=cote, av=av, dr=dr):
            def fn(p):
                o = np.full(len(p), 1e3)
                for (a_, w0, e0), (b_, w1, e1) in zip(L[:-1], L[1:]):
                    ab = b_ - a_
                    tt = np.clip((p - a_) @ ab / (ab @ ab), 0, 1)
                    q = p - a_ - tt[:, None] * ab
                    w, e = w0 + (w1 - w0) * tt, e0 + (e1 - e0) * tt
                    k0 = np.sqrt((q @ cote / w) ** 2 + (q @ av / e) ** 2 + (q @ dr / e) ** 2)
                    k1 = np.sqrt((q @ cote / w ** 2) ** 2 + (q @ av / e ** 2) ** 2 + (q @ dr / e ** 2) ** 2)
                    o = np.minimum(o, np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -e))
                return o
            c_ = np.array([x[0] for x in L])
            m = max(x[1] for x in L)
            return fn, c_.min(0) - m, c_.max(0) + m
        f.ajoute(vol(feuille()), t.get("tete_c", t["dos"]), .012 * G)
        f.creuse(vol(feuille(dec=la * .36, k=.70)), t.get("oreille_c", "b98f78"), .006 * G)
    masses(t, R, f)
    # pattes
    for m, ch, ray in (("av", "tronc", t["ray_av"]), ("ar", "tronc", t["ray_ar"])):
        for s in (1, -1):
            P = R[f"{m}.{'g' if s > 0 else 'd'}"]
            a, b_, c_, q = [x * G for x in ray]
            pc = t["pattes"]
            hx = np.array([s * a * .10, 0, 0])
            f.ajoute(gaine([(*(P[0] + (0, a * .3, 0)), a * .55, a * 1.0), (*((P[0] * .55 + P[1] * .45) + hx), a * .78, a * 1.12), (*P[1], b_ * 1.02, b_ * 1.22)]), t["flanc"], .05 * G)
            mi = P[1] * .62 + P[2] * .38
            f.ajoute(gaine([(*P[1], b_, b_ * 1.18), (*mi, b_ * .80, b_ * 1.0), (*P[2], c_ * .98, c_ * 1.05)]), t["flanc"] if t["pied"] != "sabot" or m == "ar" else pc, .03 * G)
            f.ajoute(oeuf(P[2], (c_ * 1.05, c_ * 1.25, c_ * 1.15)), pc, .015 * G)
            f.ajoute(gaine([(*P[2], c_ * .92, c_ * .95), (*(P[2] * .5 + P[3] * .5), q * .95, q * 1.05), (*P[3], q * 1.08, q * 1.12)]), pc, .012 * G)
            sx, sy, sz = [x * G for x in t["sabot"]]
            if t["pied"] == "sabot":
                B = P[4] + np.array([0, sy * .2, -sz * .1])
                f.ajoute(fuseau(P[3], B + (0, sy * .9, -sz * .1), q * .98, q * .92), pc, .008 * G)
                for e in ((0,) if t.get("entier") else (-1, 1)):
                    l = sx * (1. if t.get("entier") else .56)
                    f.ajoute(gaine([(*(B + (e * sx * .52, sy * 1.0, -sz * .15)), l * .80, sz * .62), (*(B + (e * sx * .52, sy * .30, sz * .12)), l * 1.02, sz * .92)]), t.get("sabot_c", "2a211c"), .004 * G, lustre=.5)
                if not t.get("entier"):
                    for e in (-1, 1):
                        f.ajoute(oeuf(P[3] + (e * q * .55, -q * .3, -q * 1.0), (q * .32, q * .45, q * .35)), "2a211c", .004 * G)
            elif t["pied"] == "patte":
                f.ajoute(gaine([(*P[3], q * 1.05, q), (*(P[4] + (0, sy * .55, -sz * .2)), sx * .85, sy * .9), (*(P[4] + (0, sy * .15, sz * .35)), sx * .9, sy * .72)]), pc, .015 * G)
                for i in range(4):
                    e = (i - 1.5) / 1.5
                    p = P[4] + np.array([e * sx * .72, sy * .02, sz * (.62 - .16 * abs(e))])
                    f.ajoute(oeuf(p, (sx * .27, sy * .62, sz * .36)), pc, .006 * G)
                    if G > .3:
                        f.ajoute(meche([p + (0, sy * .15, sz * .28), p + (0, -sy * .25, sz * .55)], sx * .085, sx * .03), "221a16", .002 * G, lustre=.6)
            else:                                                   # les colonnes du mammouth
                f.ajoute(gaine([(*P[3], q * 1.02, q * 1.02), (*(P[4] + (0, .012 * G, 0)), sx, sz)]), pc, .02 * G)
                for i in range(4):
                    e = (i - 1.5) / 1.5
                    f.ajoute(oeuf(P[4] + (e * sx * .66, .018 * G, sz * (.92 - .22 * abs(e))), (sx * .24, .020 * G, .018 * G)), "b9a58c", .004 * G, lustre=.4)
    # la queue
    Q = R["queue"]
    qr = t["rq"]
    n = len(Q) - 1
    rr = [qr[0] + (qr[1] - qr[0]) * i / n + t.get("qg", 0) * np.sin(np.pi * i / n) for i in range(n + 1)]
    f.ajoute(gaine([(*p, r * G, r * G) for p, r in zip(Q, rr)]), t.get("queue_c", t["crin"][1] if t["crin"] and t.get("entier") else t["dos"]), .02 * G)
    if t["touffe"]:
        r, l = t["touffe"]
        dq = _u(Q[-1] - Q[-2])
        f.ajoute(gaine([(*(Q[-1] - dq * .02 * G), r * .5 * G, r * .5 * G), (*(Q[-1] + dq * l * .5 * G), r * G, r * G), (*(Q[-1] + dq * l * G), r * .2 * G, r * .2 * G)]), "2a1c14", .01 * G)
    if t.get("trompe"):
        P = trompe(t, R)
        S = spline(P, 6)
        w = 1 + .05 * np.sin(np.arange(len(S)) * 2.6)
        S[:, 3:] *= w[:, None]
        f.ajoute(gaine(S, 1), t["flanc"], .03 * G)
        f.ajoute(oeuf(d(-.06, .52), (.075 * G, .070 * G, .075 * G)), t["dos"], .05 * G)            # la bosse du crâne
    if t.get("defenses"):
        l, c = t["defenses"]
        for s in (-1, 1):
            b = d(.70, -.10, s * .115)
            f.ajoute(meche([b, b + np.array([s * .035, .01, .02]) * G, b + np.array([s * .045, l * .7, .015]) * G, b + np.array([s * .03, l, -.01]) * G], .014 * G, .004 * G), c, .004 * G, lustre=.6)
    if t.get("barbe"):
        b = d(.50, -.20)
        for i in range(7):
            e = (i - 3) / 3
            f.ajoute(meche([b + np.array([e * .02, 0, -.01 * abs(e)]) * G, b + np.array([e * .022, -.08, .0]) * G, b + np.array([e * .012, -.15 + .03 * abs(e), -.02]) * G], .016 * G, .004 * G), t["barbe"], .012 * G)
    if t.get("pis"):
        z = t["ar"][0][0] + .13
        f.ajoute(oeuf(np.array([0, t["tronc"][2][1] - t["tronc"][2][3] - .02, z]) * G, np.array([.085, .075, .10]) * G), "d9a48f", .03 * G)
        for s in (-1, 1):
            for e in (-1, 1):
                p = np.array([s * .045, t["tronc"][2][1] - t["tronc"][2][3] - .075, z + e * .04]) * G
                f.ajoute(fuseau(p, p - (0, .035 * G, 0), .013 * G, .010 * G), "cf9480", .008 * G)
    if t["crin"] and t["crin"][0] == "criniere":     # une masse de poil d'abord, les mèches ensuite
        C = spline([(0, y, z, a, b) for z, y, a, b in t["cou"]], 8)[2::4]
        f.ajoute(gaine([(*(p[:3] * G + np.array([0, -.03, -.01]) * G), p[3] * G * k, p[4] * G * k) for p, k in zip(C, np.interp(np.linspace(0, 1, len(C)), (0, .6, 1), (1.12, 1.34, 1.02)))]), t["crin"][1], .05 * G)
    ec, br = t["poil"] * G, np.array(t["brosse"])

    def relief(p):
        r = np.zeros(len(p))
        if ec:
            r += ec * nuage(p / G * br, 17 if ec / G > .01 else 26, 3) * np.clip((p[:, 1] / G - .22) * 5, 0, 1)
        if laine:                                                   # la toison : des boucles serrées, sauf tête et pattes
            k = np.clip((p[:, 1] / G - .42) * 12, 0, 1) * np.clip((R["T"][2] / G + .02 - p[:, 2] / G) * 14, 0, 1)
            r += laine * G * (np.abs(nuage(p / G, 13, 2)) * 1.7 + .15) * k
        return r
    m = f.maille(G * (.0125 if G < 2 else .0105), int(t["tri"] * 1.15), relief if ec or laine else None)
    robe(t, R, m)
    if t["cornes"]:                                 # les cornes à part : lisses et plus finement taillées que la robe
        fc = Forme()
        cornes(t, R, fc)
        c = fc.maille(G * .0065, 2600 if t["cornes"] in ("cerf", "renne") else 1500)
        c["uv2"] = np.zeros((len(c["v"]), 2))
        R["cornes"] = c
    return m, R


def masses(t, R, f):
    """Les muscles qui se lisent sous la peau : épaule, avant-bras, croupe, cuisse, joue. Peu fondus, pour qu'un pli les sépare."""
    if t.get("laine") or t.get("bond") or t["pied"] == "colonne":
        return
    G, T, c = t["G"], np.array(t["tronc"]), t["flanc"]
    larg = lambda z, k: np.interp(z, T[:, 0], T[:, k])
    a, b = t["ray_av"][0], t["ray_ar"][0]
    for s in (-1, 1):
        cote = "g" if s > 0 else "d"
        E, C = R[f"av.{cote}"], R[f"ar.{cote}"]
        z = E[0][2] / G
        # l'omoplate monte vers le garrot, en arrière
        f.ajoute(gaine([(s * larg(z - .07, 2) * .84 * G, (larg(z - .07, 1) + larg(z - .07, 3) * .50) * G, (z - .07) * G, a * .42 * G, a * .85 * G),
                        (s * larg(z, 2) * .93 * G, larg(z, 1) * G, z * G, a * .50 * G, a * 1.05 * G),
                        (*(E[0] * .35 + E[1] * .65 + (s * a * .22 * G, 0, 0)), a * .60 * G, a * .85 * G)]), c, .014 * G)
        z = C[0][2] / G
        # la croupe, puis la cuisse qui descend vers le grasset
        f.ajoute(oeuf(np.array([s * larg(z, 2) * .66, larg(z, 1) + .02, z - .01]) * G, np.array([b * .80, b * 1.25, b * 1.30]) * G, (-18, 0, 0)), c, .016 * G)
        f.ajoute(gaine([(*(C[0] * .75 + C[1] * .25 + (s * b * .20 * G, 0, -.030 * G)), b * .66 * G, b * 1.05 * G), (*(C[1] * .80 + C[2] * .20 + (s * b * .14 * G, 0, -.02 * G)), b * .50 * G, b * .70 * G),
                        (*(C[1] * .35 + C[2] * .65 + (0, 0, .0)), t["ray_ar"][2] * 1.15 * G, t["ray_ar"][2] * 1.5 * G)]), c, .014 * G)
        g = t.get("ganache")
        if g:
            f.ajoute(oeuf(R["dans_tete"](g[0], g[1], s * t["tete"][1][2] * .52), np.array([t["tete"][1][2] * .62, g[3], g[2] * 1.5]) * R["lt"], (-t["inc"], 0, 0)), t.get("tete_c", c), .012 * G)


def lame(P, l, e, coul, clair=.35):
    """Une mèche de poil : une lame effilée, plus claire vers la pointe. P : la courbe ; l, e : demi-largeur, demi-épaisseur."""
    S = spline(np.asarray(P, float), 2)
    n = len(S)
    t = np.linspace(0, 1, n)
    d = np.gradient(S, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
    w = l * np.clip(np.minimum(.55 + t * 3, 1.) * np.sqrt(np.clip(1 - t ** 2.4, 0, 1)), .02, 1)
    cote = np.cross(d, np.array([1., 0, 0]) if abs(d[0][0]) < .8 else np.array([0, 1., 0]))
    cote /= np.linalg.norm(cote, axis=1)[:, None]
    pl = np.cross(d, cote)
    v = np.concatenate([S + cote * w[:, None], S + pl * (w * e / l)[:, None], S - cote * w[:, None], S - pl * (w * e / l)[:, None]])
    nn = np.concatenate([cote * .8 + pl * .2, pl, -cote * .8 + pl * .2, -pl])
    f = []
    for i in range(n - 1):
        for k in range(4):
            a, b = k * n + i, ((k + 1) % 4) * n + i
            f += [(a, b, a + 1), (b, b + 1, a + 1)]
    f = np.array(f)
    m = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (m * (nn[f].sum(1))).sum() < 0:
        f = f[:, ::-1]
    c = np.tile(rgb(coul) if isinstance(coul, str) else coul, (4 * n, 1)) * np.tile(.70 + (.30 + clair) * t, 4)[:, None]
    nn /= np.linalg.norm(nn, axis=1)[:, None]
    return {"v": v, "n": nn, "f": f, "c": np.clip(c, 0, 1), "g": np.full(4 * n, .30), "ao": np.tile(.55 + .45 * t, 4), "racine": np.tile(S[0], (4 * n, 1)), "long": np.tile(t, 4)}


def crins(t, R):
    """La crinière, le toupet et la queue du cheval : de vraies mèches, posées par-dessus le corps."""
    if not (t["crin"] and t.get("entier")):
        L = poils(t, R)
        if not L:
            return []
        m = assemble(*L)
        m["racine"] = np.concatenate([x["racine"] for x in L])
        return [m]
    G, rn = t["G"], np.random.default_rng(11)
    genre, c2 = t["crin"][0], rgb(t["crin"][1])
    C = spline([(0, y, z, a, b) for z, y, a, b in t["cou"]], 10)
    out = []
    teinte = lambda: c2 * rn.uniform(.75, 1.5)
    n = 84 if genre == "brosse" else 104
    for i in range(n):
        e = i / (n - 1)
        e = np.clip(e + rn.normal(0, .015), 0, 1)
        j = int((.06 + .94 * e) * (len(C) - 1))
        d = _u(C[min(j + 1, len(C) - 1), :3] - C[max(j - 1, 0), :3])
        h = np.array([0, d[2], -d[1]])
        p = C[j, :3] + h * C[j, 4] * .90 + np.array([rn.uniform(-.012, .012), 0, 0])
        s = rn.uniform(-1, 1)
        if genre == "brosse":                       # droite, comme chez les chevaux sauvages
            l = .115 * (.55 + .6 * np.sin(np.pi * min(1, e * .85 + .12))) * rn.uniform(.85, 1.15)
            P = [p, p + h * l * .55 + d * l * .10 + (s * .010, 0, 0), p + h * l + d * l * .02 + (s * .030, 0, 0)]
            out.append(lame(np.array(P) * G, .021 * G, .010 * G, teinte()))
        else:                                       # longue, qui retombe d'un côté
            s = 1 if i % 6 else -1
            l = rn.uniform(.16, .34)
            w = C[j, 3]
            P = [p, p + h * .030 + (s * .045, 0, 0), p + np.array([s * (w + .030), -.09, .005]), p + np.array([s * (w + .040 + rn.uniform(0, .02)), -.09 - l * .55, rn.uniform(-.02, .02)]), p + np.array([s * (w + .035), -.09 - l, rn.uniform(-.03, .03)])]
            out.append(lame(np.array(P) * G, rn.uniform(.012, .020) * G, .006 * G, teinte()))
    d = R["dans_tete"]
    for i in range(9 if genre == "longue" else 5):
        x = (i - (4 if genre == "longue" else 2)) * .022
        k = 1. if genre == "longue" else .5
        out.append(lame([d(.0, .20, x), d(.10, .275, x * 1.3), d(.10 + .22 * k, .255, x * 1.8), d(.10 + .40 * k, .20, x * 2.0)], .014 * G, .006 * G, teinte()))
    Q = spline(np.array(R["queue"]), 8)
    bout = Q[-1]
    for i in range(62):
        u = rn.uniform(0, .62) ** 1.2
        j = int(u * (len(Q) - 1))
        a = rn.uniform(0, 2 * np.pi)
        r = np.array([np.cos(a), 0, np.sin(a)])
        ep = (.016 + .030 * np.sin(np.pi * min(1, u + .30))) * G
        p = Q[j] + r * .016 * G
        fin = np.array([0, bout[1] + rn.uniform(-.07, .12) * G, bout[2]]) + r * .020 * G
        P = [p, p * .66 + fin * .34 + r * ep * 1.2 + (0, 0, -.012 * G), p * .30 + fin * .70 + r * ep, fin]
        out.append(lame(P, .019 * G, .009 * G, teinte(), .25))
    m = assemble(*out)
    m["racine"] = np.concatenate([x["racine"] for x in out])
    return [m]


def sens_du_poil(t, R, m):
    """UV2 : la place dans le poil, le long puis en travers (m), en négatif pour que la matière le reconnaisse."""
    G = t["G"]
    v = m["v"]
    x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
    le = -z * .96 - y * .28                          # sur le corps, le poil va vers l'arrière et descend un peu
    tr = y * .96 - z * .28 - x
    d = _u(R["cou"][-1] - R["cou"][0])
    k = np.clip((z - R["cou"][0][2]) / (.10 * G), 0, 1)
    le2, tr2 = -(y * d[1] + z * d[2]), y * d[2] - z * d[1] - x
    le, tr = le + (le2 - le) * k, tr + (tr2 - tr) * k
    q = ((v - R["T"]) @ R["ax"])                      # la tête : du nez vers la nuque
    k = np.clip((np.linalg.norm(v - R["T"], axis=1) < R["lt"] * 1.3) * (q / (.12 * G) + .3), 0, 1)
    le2, tr2 = -((v - R["T"]) @ R["ax"]), ((v - R["T"]) @ R["ha"]) - x
    le, tr = le + (le2 - le) * k, tr + (tr2 - tr) * k
    b = max(t["av"][1][1], t["ar"][1][1]) * G          # les pattes : vers le bas
    k = np.clip((b - y) / (.10 * G), 0, 1)
    le, tr = le + (-y - le) * k, tr + ((z + v[:, 0]) - tr) * k
    e = np.clip(1. / G, .8, 2.4)                      # les petites bêtes ont le poil plus fin
    m["uv2"] = np.stack([le * e - 40., tr * e], 1)


def poils(t, R):
    """Crinières, colliers, fanons : des mèches qui suivent le corps."""
    out = []
    if not t["crin"] or t.get("entier"):
        return out
    genre, coul = t["crin"]
    G, rn = t["G"], np.random.default_rng(4)
    C = spline([(0, y, z, a, b) for z, y, a, b in t["cou"]], 8)
    c2 = rgb(coul)
    pele = rgb(t["flanc"])
    part = {"collier": .38, "cou": .70, "fanon": .62}.get(genre, .9)
    v = lambda: (c2 * part + pele * (1 - part)) * rn.uniform(.8, 1.3)
    dirc = lambda i: _u(C[min(i + 1, len(C) - 1), :3] - C[max(i - 1, 0), :3])
    if genre in ("brosse", "longue"):
        n = 34
        for i in range(n):
            e = i / (n - 1)
            j = int(e * (len(C) - 1))
            d = dirc(j)
            h = np.array([0, d[2], -d[1]])
            p = C[j, :3] + h * C[j, 4] * .92
            if genre == "brosse":
                l = (.10 if t["pied"] == "sabot" and t.get("entier") else .075) * (.6 + .6 * np.sin(np.pi * min(1, e * .9 + .1)))
                out.append(lame([p * G, (p + h * l * .6 - d * .01) * G, (p + h * l - d * .035) * G], .024 * G * .72, .024 * G * .30, v()))
            else:
                s = 1 if i % 5 else -1
                out.append(lame([p * G, (p + h * .035 + np.array([s * .04, 0, 0])) * G, (p + np.array([s * (C[j, 3] + .03), -.10, 0])) * G, (p + np.array([s * (C[j, 3] + .035), -.24 - .05 * rn.random(), .01])) * G], .026 * G * .72, .026 * G * .30, v()))
        if genre == "longue":                       # le toupet
            for i in range(5):
                b = R["dans_tete"](.04, .20, (i - 2) * .03)
                out.append(lame([b, R["dans_tete"](.22, .24, (i - 2) * .05), R["dans_tete"](.42, .20, (i - 2) * .06)], .016 * G * .72, .016 * G * .30, v()))
        if genre == "brosse" and not t.get("entier"):      # la raie de poils dressés continue sur le dos
            for i in range(26):
                z = .32 - i * .032
                T = np.array(t["tronc"])
                y = np.interp(z, T[:, 0], T[:, 1] + T[:, 3])
                out.append(lame([np.array([0, y - .02, z]) * G, np.array([rn.uniform(-.01, .01), y + .035, z - .02]) * G, np.array([0, y + .055, z - .06]) * G], .020 * G * .72, .020 * G * .30, v()))
        return out
    if genre == "franges":                          # le mammouth : de longs poils qui pendent
        T = np.array(t["tronc"])
        for i in range(120):
            s = 1 if i % 2 else -1
            z = rn.uniform(-.46, .34)
            a = rn.uniform(-.5, .25)
            y, w, h = [np.interp(z, T[:, 0], T[:, k]) for k in (1, 2, 3)]
            p = np.array([s * w * np.cos(a), y + h * np.sin(a), z])
            l = rn.uniform(.16, .30)
            out.append(lame([p * G, (p + (s * .015, -l * .5, 0)) * G, (p + (s * .0, -l, rn.uniform(-.02, .02))) * G], .022 * G * .72, .022 * G * .30, v()))
        for i in range(22):
            b = R["dans_tete"](rn.uniform(-.05, .3), .55, rn.uniform(-.30, .30))
            out.append(lame([b, b + np.array([0, .03, .03]) * G, b + np.array([rn.uniform(-.02, .02), -.02, .09]) * G], .018 * G * .72, .018 * G * .30, v()))
        return out
    n, amp, lo, bas = {"cou": (120, 2.3, .13, 0), "fanon": (80, 1.1, .15, 1), "collier": (150, 2.7, .095, 0), "criniere": (190, 3.0, .19, 0)}[genre]
    if genre == "criniere":
        C[:, 3:] *= np.interp(np.linspace(0, 1, len(C)), (0, .6, 1), (1.12, 1.34, 1.02))[:, None] * 1.0
    for i in range(n):
        u, a = rn.uniform(.0, .95), rn.uniform(-amp, amp)
        j = int(u * (len(C) - 1))
        d = dirc(j)
        av = -np.array([0, d[2], -d[1]])                # le dessous du cou
        dv = av * np.cos(a) + np.array([np.sin(a), 0, 0])
        p = C[j, :3] + np.array([dv[0] * C[j, 3], dv[1] * C[j, 4], dv[2] * C[j, 4]]) * .86
        l = lo * rn.uniform(.7, 1.15)
        t1 = _u(dv * .6 - d * .7 + np.array([0, -.5, 0]))
        t2 = _u(dv * .1 - d * .6 + np.array([0, -1.0, 0]))
        out.append(lame([p * G, (p + t1 * l * .5) * G, (p + t1 * l * .5 + t2 * l * .5) * G], (.030 if genre != "criniere" else .036) * G * .72, (.030 if genre != "criniere" else .036) * G * .30, v()))
    return out


def robe(t, R, m):
    G = t["G"]
    v, n = m["v"] / G, m["n"]
    T = np.array(t["tronc"])
    y, h = np.interp(v[:, 2], T[:, 0], T[:, 1]), np.interp(v[:, 2], T[:, 0], T[:, 3])
    e = (v[:, 1] - y) / h                                       # -1 le ventre, +1 le dos
    zt = R["T"][2] / G
    sur_corps = (v[:, 2] < T[-1, 0] + .02) & (v[:, 1] > T[:, 1].min() - T[:, 3].max() * 1.08)
    crane = np.linalg.norm((v - R["T"] / G), axis=1) < t["lt"] * 1.25
    pel = np.linalg.norm(m["c"] - rgb(t["flanc"]), axis=1) < .10
    if t.get("laine"):
        pel &= v[:, 1] > .4
    fl = nuage(v, 6, 1) * .22
    dessous = np.abs(v[:, 0]) < np.interp(v[:, 2], T[:, 0], T[:, 2]) * (.62 + fl * .4)      # le ventre, pas les cuisses

    def vers(c, k):
        k = np.clip(k, 0, 1) * pel
        m["c"] += (rgb(c) - m["c"]) * k[:, None]
    vers(t["dos"], (e + fl - .25) * 1.6 * sur_corps)
    C = np.array(t["cou"])
    vers(t["dos"], np.clip((n[:, 1] - .15) * 1.6, 0, 1) * ~sur_corps * (v[:, 1] > .7) * .8)
    vers(t["bas"], (-e + fl - .62) * 3.2 * sur_corps * dessous * np.clip(.55 - n[:, 1] * 1.6 - np.abs(n[:, 0]) * .75, 0, 1) * 2)
    vers(t["bas"], np.clip((-n[:, 1] - .30) * 2.2, 0, 1) * ~sur_corps * (v[:, 1] > .5) * (v[:, 2] > T[-2, 0]))
    if t.get("bande"):
        vers(t["bande"], np.clip(1 - np.abs(e + .34 + fl * .5) * 7, 0, 1) * (v[:, 2] < .32) * (v[:, 2] > -.42) * 1.5)
    if t.get("raie"):
        vers(t["raie"], np.clip(1 - np.abs(v[:, 0]) * 42, 0, 1) * np.clip((n[:, 1] - .6) * 5, 0, 1) * (v[:, 2] < .42) * np.clip((v[:, 2] + .50) * 9, 0, 1) * 1.4)
    if t.get("selle"):
        vers(t["selle"], np.clip(1.4 - np.linalg.norm((v - (0, .78, -.06)) / (.5, .16, .16), axis=1) + fl, 0, 1) * sur_corps)
    if t.get("taches"):
        k = nuage(v, 13, 9, 1)
        vers(t["taches"], np.clip((k - .22) * 9, 0, 1) * (v[:, 1] > .32) * .85 * ~(crane & (v[:, 2] > zt + .12)))
    m["c"] *= (1 + .07 * nuage(v, 5, 8))[:, None]
    m["c"] = np.clip(m["c"], 0, 1)


def yeux(t, R):
    ex = []
    u, h, x, r = t["oeil"]
    lt = R["lt"]
    r *= lt
    coul = {"loup": "b98a2c", "lion_cavernes": "c79a3a"}.get(t.get("nom"), "140d0a")
    for s in (-1, 1):
        o = R["dans_tete"](u, h, s * x * .93)
        e = Forme().ajoute(boule(o, r), coul, 0, lustre=1.).maille(r * .16, 260)
        dehors = _u(np.array([s * .92, .10, .42]))
        q = (e["v"] - o) / r
        if coul != "140d0a":
            e["c"][q @ dehors > .84] = rgb("0b0705")
        e["c"][q @ _u(np.array((s * .75, .75, .5))) > .972] = .8
        e["ao"][:] = 1
        ex.append(e)
    return ex


def peser(t, R, os, m):
    """Chaque point suit les os dont il est le plus près, compte tenu de l'épaisseur de chair autour d'eux."""
    G = t["G"]
    rang = {o[0]: i for i, o in enumerate(os)}
    pos = {o[0]: o[2] for o in os}
    T = np.array(t["tronc"])
    seg = []
    mil = pos["torse"][2]
    def corps_(nom, z0, z1):
        for a in np.linspace(z0, z1, 5):
            y, w, h = [np.interp(a, T[:, 0], T[:, k]) for k in (1, 2, 3)]
            seg.append((nom, np.array([0, y + (h - w) * .4, a]) * G, np.array([0, y - (h - w) * .4, a]) * G, w * G))
    corps_("bassin", T[0, 0] + .06, mil / G - .10)
    corps_("torse", mil / G + .08, T[-1, 0] - .08)
    C = R["cou"]
    k = len(C) // 2
    for i in range(len(C) - 1):
        seg.append(("cou1" if i < k else "cou2", C[i], C[i + 1], (t["cou"][i][2] + t["cou"][i][3]) * .5 * G))
    d = R["dans_tete"]
    seg.append(("tete", d(.06, .02), d(.95, -.04), .15 * R["lt"]))
    seg.append(("tete", d(.02, .35), d(.05, 2.5 if t["cornes"] else .3), .10 * R["lt"]))
    for c in "gd":
        seg.append(("oreille." + c, R["or." + c][0] + R["or." + c][2] * .02 * G, R["or." + c][1], t["oreille"][1] * G * .6))
    Q = R["queue"]
    for i in range(len(Q) - 1):
        seg.append((f"queue{i}", Q[i], Q[i + 1] + (_u(Q[-1] - Q[-2]) * .15 * G if i == len(Q) - 2 else 0), t["rq"][0] * G))
    if t.get("trompe"):
        P = trompe(t, R)
        for i in range(len(P) - 1):
            seg.append((f"trompe{i}", P[i, :3], P[i + 1, :3], P[i, 3]))
    for mm, ray in (("av", t["ray_av"]), ("ar", t["ray_ar"])):
        for c in "gd":
            P = R[f"{mm}.{c}"]
            for i, nn in enumerate(("haut", "bas", "canon", "pied")):
                r = [ray[0] * .72, (ray[1] + ray[2]) / 2, (ray[2] + ray[3]) / 2, ray[3]][i] * G
                a = P[i] if i else P[0] * .45 + P[1] * .55
                seg.append((f"{mm}.{nn}.{c}", a, P[i + 1] + ((0, 0, t["sabot"][2] * .5 * G) if i == 3 else 0), r))
    v = m["v"]
    D = np.full((len(v), len(os)), 1e3)
    for nom, a, b, r in seg:
        if nom.endswith((".g", ".d")) and nom[0] == "a":
            s = 1 if nom.endswith("g") else -1
            loin = np.maximum(0, -s * v[:, 0] - .0) * 3               # jamais la patte d'en face
        else:
            loin = 0
        D[:, rang[nom]] = np.minimum(D[:, rang[nom]], np.linalg.norm(v - a - np.clip((v - a) @ (b - a) / max((b - a) @ (b - a), 1e-9), 0, 1)[:, None] * (b - a), axis=1) - r + loin)
    w = np.exp(-((D - D.min(axis=1, keepdims=True)) / (.040 * G)) ** 2 * 1.2)
    # une articulation plie en douceur le long du membre, sans que la cuisse emporte le ventre
    k = np.argsort(-w, axis=1)[:, :4]
    w = np.take_along_axis(w, k, 1)
    w[w < .02] = 0
    m["j"], m["w"] = k, w / w.sum(axis=1, keepdims=True)
    return m


# ------------------------------------------------------------- les allures
S = lambda x: np.sin(2 * np.pi * x)
Cs = lambda x: np.cos(2 * np.pi * x)
RX = lambda a: tourner(a, 0, 0)


class Rig:
    def __init__(self, t):
        self.t = t
        self.R, self.os = squelette(t)
        self.pos = {n: np.asarray(p, float) for n, _, p in self.os}
        self.par = {n: p for n, p, _ in self.os}
        self.local = [(n, p, self.pos[n] - (self.pos[p] if p else 0)) for n, p, _ in self.os]

    def pose(self, y=0., z=0., bassin=(0, 0, 0), torse=(0, 0, 0), cou1=(0, 0, 0), cou2=(0, 0, 0), tete=(0, 0, 0), queue=(0, 0), oreilles=(0, 0), pieds=None, trompe=0., roule=0., x=0.):
        """Angles en degrés : (piquer du nez > 0, tourner, pencher). pieds : {patte: (dz, dy, pli du canon, pli du pied)} en parts de G."""
        G, t, W, P = self.t["G"], self.t, {}, {}
        base = tourner(*bassin) if not roule else tourner(0, 0, roule) @ tourner(*bassin)
        W["bassin"] = base
        P["bassin"] = self.pos["bassin"] + np.array([x, y, z]) * G
        rel = {"torse": tourner(*torse), "cou1": tourner(*cou1), "cou2": tourner(*cou2), "tete": tourner(*tete)}
        for i, c in enumerate("gd"):
            s = 1 if c == "g" else -1
            rel["oreille." + c] = tourner(oreilles[i], s * oreilles[i] * .6, 0)
        nq = len(self.R["queue"]) - 1
        for i in range(nq):
            rel[f"queue{i}"] = tourner(queue[0] / nq * (1.6 if i == 0 else .8), queue[1] / nq * (.6 + .6 * i), 0)
        for i in range(5 if t.get("trompe") else 0):
            rel[f"trompe{i}"] = tourner(-trompe * (.4 + .3 * i), 0, 0)
        for n, p, l in self.local:
            if p and n in rel:
                W[n] = W[p] @ rel[n]
                P[n] = P[p] + W[p] @ l
        pieds = pieds or {}
        for m, par, vers in (("av", "torse", (0, 0, -1)), ("ar", "bassin", (0, 0, 1))):
            for c in "gd":
                q = self.R[f"{m}.{c}"]
                dz, dy, pc, pp = pieds.get(f"{m}.{c}", (0, 0, 0, 0))
                a = P[par] + W[par] @ (q[0] - self.pos[par])
                if roule:                                            # couchée : les pattes suivent le corps
                    M = W[par]
                    for nn, an in (("haut", dz), ("bas", dy), ("canon", pc), ("pied", pp)):
                        M = M @ RX(an)
                        W[f"{m}.{nn}.{c}"] = M
                    continue
                but = q[3] + np.array([0, dy, dz]) * G
                H = q[0][1] - q[3][1]
                A = -np.degrees(np.arctan2(dz * G, H)) * .85 + pc
                M = RX(A)
                v = M @ (q[2] - q[3])
                l1, l2 = np.linalg.norm(q[1] - q[0]), np.linalg.norm(q[2] - q[1])
                coude, bout = plie(a, portee(a, but + v, l1 + l2), l1, l2, vers)
                W[f"{m}.haut.{c}"] = arc(q[1] - q[0], coude - a)
                W[f"{m}.bas.{c}"] = arc(q[2] - q[1], bout - coude)
                W[f"{m}.canon.{c}"] = arc(q[3] - q[2], but - bout)
                W[f"{m}.pied.{c}"] = RX(pp)
        return {n: (W[p].T @ W[n] if p else W[n]) for n, p, _ in self.os}, P["bassin"]

    def film(self, f, duree, ips=24):
        n = int(round(duree * ips)) + 1
        ts = np.arange(n) / (n - 1) * duree
        r, b = {o[0]: [] for o in self.os}, []
        for i in range(n):
            W, p = self.pose(**f(i / (n - 1)))
            b.append(p)
            for k, M in W.items():
                q = quat(M)
                if r[k] and r[k][-1] @ q < 0:
                    q = -q
                r[k].append(q)
        r = {k: np.array(v) for k, v in r.items()}
        r = {k: v for k, v in r.items() if np.abs(v - v[0]).max() > 1e-4 or np.abs(v[0] - (0, 0, 0, 1)).max() > 1e-4}
        return ts, r, {"bassin": np.array(b)}


def portee(a, but, l):
    """Une patte presque tendue s'allonge de moins en moins : le genou ne claque pas quand elle arrive au bout."""
    d = but - a
    n = np.linalg.norm(d)
    d0 = .90 * l
    return but if n <= d0 else a + d / n * (d0 + (.995 * l - d0) * np.tanh((n - d0) / (.995 * l - d0)))


def pas(u, foulee, pose, leve, av, t, vif=1.):
    """Un pied : posé, il recule avec le sol ; il quitte le sol et s'y pose à la vitesse du sol, sans à-coup ; levé, il
    revient replié. -> dz, dy, pli du canon, pli du pied."""
    u %= 1
    lp = np.hypot(t["av"][3][1] - t["av"][4][1], t["av"][3][0] - t["av"][4][0])
    fin = lambda k: 10 * k * vif                         # le talon se lève avant le pied, puis suit
    if u < pose:
        k = u / pose
        e = np.clip((k - .62) / .38, 0, 1)
        e = e * e * (3 - 2 * e) * .5 + e ** 3 * .5
        return foulee * pose * (.5 - k), lp * .45 * e, fin(e), 42 * e
    k = (u - pose) / (1 - pose)
    m = -min((1 - pose) / pose, 1.1)                     # l'élan du sol, au départ et à l'arrivée
    h = (k ** 3 - 2 * k * k + k) * m + k * k * (3 - 2 * k) + (k ** 3 - k * k) * m
    a = np.sin(np.pi * k)
    a = a * a * (1.5 - .5 * a)                           # part et revient en douceur
    r = (1 - k) ** 3 * (1 + 2.2 * k)
    pli = (78 if av else 34) * vif * a * (1 - .35 * k) + fin(r)
    return foulee * pose * (-.5 + h), leve * a + lp * .45 * r, pli, 42 * r + 55 * a * (1 - k * .8)


def mele(a, b, w):
    """Entre deux attitudes du corps (les pieds à part)."""
    if isinstance(a, tuple):
        return tuple(mele(x, y, w) for x, y in zip(a, b))
    return a + (b - a) * w


TROT = 1.45                       # la foulée du trot, en foulées de pas


# les appuis de chaque patte dans le tour, et la part du tour où elle porte : pas, trot, galop
APPUIS = {"pas": ((0, .22, .5, .72), .64), "trot": ((0, .52, .5, 1.02), .43), "galop": ((0, .40, .11, .53), .27), "amble": ((0, .25, .5, .75), .52), "bond": ((0, .42, .03, .50), .24)}
PATTES = ("ar.g", "av.g", "ar.d", "av.d")


def train(t):
    """Les tours d'une bête, du pas le plus lent au grand galop : [allure, allure suivante, part, foulée (parts de G),
    tours par seconde]. Le jeu passe de l'un au suivant selon la vitesse vraie, comme pour les gens (demarche_3d.gd)."""
    fm, fc = t["foulee"]
    if t.get("bond"):                                      # le lapin sautille, puis bondit
        return [("bond", "bond", 0, fc * k, f) for k, f in ((.16, .9), (.30, 1.5), (.50, 1.9), (.75, 2.4), (1.0, 2.9), (1.3, 3.2))]
    p = [("pas", "pas", 0, fm * k, f) for k, f in ((.36, .36), (.62, .62), (.85, .88), (1.05, 1.12))]
    if t["pied"] == "colonne":                             # le mammouth allonge l'amble, il ne galope pas
        return p + [("pas", "amble", .5, fm * 1.2, 1.18), ("amble", "amble", 0, fc * .98, 1.22), ("amble", "amble", 0, fc * 1.25, 1.35)]
    v = fm * 1.05 * 1.12
    return p + [("pas", "trot", .5, fm * 1.14, 1.26), ("trot", "trot", 0, fm * 1.25, 1.40), ("trot", "trot", 0, fm * 1.50, 1.62), ("trot", "trot", 0, fm * 1.70, 1.80),
                ("trot", "galop", .5, fc * .80, 1.95), ("galop", "galop", 0, fc * .85, 2.05), ("galop", "galop", 0, fc, 2.35), ("galop", "galop", 0, fc * 1.3, 2.6)]


def allures(t):
    g = Rig(t)
    G = t["G"]
    fm, fc = t["foulee"]
    lourd = t["pied"] == "colonne"
    nq = t["pied"] == "patte"

    def pas_(u, k):                                        # k : l'ampleur du pas, 1 pour une foulée ordinaire
        b = Cs(2 * u - .1)
        return dict(y=-.018 + .008 * b * k, bassin=(.8 * S(2 * u) * k, 2.2 * S(u) * k, 1.6 * Cs(u) * k), torse=(-.8 * S(2 * u) * k, -3.5 * S(u) * k, -2.2 * Cs(u) * k), cou1=(3 * k + 2.6 * Cs(2 * u + .15) * k, 1 * S(u) * k, 0),
                    cou2=(1.5 * Cs(2 * u + .1) * k, 0, 0), tete=(-3 * k - 2.5 * Cs(2 * u + .12) * k, .5 * S(u) * k, 0), queue=(5 * S(2 * u) * k, 14 * S(u) * k), oreilles=(4 * S(2 * u) * k, 4 * S(2 * u + .3) * k), trompe=8 + 5 * S(u) * k)

    def amble(u, k):
        b = Cs(2 * u)
        return dict(y=-.02 + .012 * b * k, bassin=(1.5 * S(2 * u) * k, 2 * S(u), 2.5 * Cs(u)), torse=(0., -3 * S(u), -3 * Cs(u)), cou1=(-4 + 3 * b, 0, 0), cou2=(0., 0, 0), tete=(4 - 2 * b, 0, 0), queue=(-25, 12 * S(u)), oreilles=(-20, -20), trompe=26 + 8 * S(u))

    def trot(u, k):                                        # les pattes vont par diagonales, le corps rebondit deux fois
        b = Cs(2 * (u - .46))
        return dict(y=-.030 + .024 * b * k, bassin=(.6 * b, 1.6 * S(u), 1.4 * Cs(u)), torse=(-1.0 * b, -2.4 * S(u), -1.6 * Cs(u)), cou1=(-3 + 2.2 * Cs(2 * (u - .52)), 0, 0), cou2=(1.4 * Cs(2 * (u - .55)), 0, 0),
                    tete=(1 - 2.6 * Cs(2 * (u - .56)), .6 * S(u), 0), queue=(-12 + 7 * Cs(2 * (u - .6)), 7 * S(u)), oreilles=(6 * Cs(2 * (u - .6)), 6 * Cs(2 * (u - .6))), trompe=10.)

    def galop(u, k):                                       # le dos se tend quand les pattes s'ouvrent, s'arrondit quand elles se rejoignent
        bond = t.get("bond")
        sp, sa = (17., .16) if bond else ((10. if nq else 6.), .05 + t["saut"])
        sp, sa = sp * min(k, 1.15), sa * min(k, 1.1)
        o, w = Cs(u - .30), Cs(u - .62)                    # o = 1 : pattes avant posées, dos tendu
        return dict(y=-.035 + sa * .5 * (1 + Cs(u - .78)), bassin=(-5.5 * w * k + sp * .5 * w, 0, 0), torse=(-sp * w + 2.5 * o, 0, 0), cou1=((9 + 6 * Cs(u - .55)) * k, 0, 0), cou2=((4 + 3 * Cs(u - .5)) * k, 0, 0),
                    tete=((-9 - 6 * Cs(u - .5)) * k, 0, 0), queue=((-26 + 14 * Cs(u - .4) if not t.get("entier") else -38 + 10 * Cs(u)) * k, 4 * S(u)), oreilles=(-22 * k, -22 * k), trompe=10.)
    CORPS = {"pas": pas_, "amble": amble, "trot": trot, "galop": galop, "bond": galop}
    PLEIN = {"pas": fm, "amble": fc, "trot": fm * TROT, "galop": fc, "bond": fc}
    # hauteur où passe le pied, et combien la patte se replie
    LEVE = {"pas": (.05, .25) if lourd else (.10, .62), "amble": (.07, .35), "trot": (.15, .95), "galop": (.16, 1.), "bond": (.16, 1.)}

    def tour(x):
        """Une boucle du train : tous commencent quand le postérieur gauche se pose."""
        a, b, w, foulee, _ = x

        def f(u):
            ka, kb = foulee / PLEIN[a], foulee / PLEIN[b]
            if w:
                ka = kb = 1.
            d = {k: mele(v, CORPS[b](u, kb)[k], w) for k, v in CORPS[a](u, ka).items()}
            (pa, ta), (pb, tb) = APPUIS[a], APPUIS[b]
            leve, vif = mele(LEVE[a], LEVE[b], w)
            k = np.clip(ka, .45, 1.15)
            pose = ta + (tb - ta) * w
            if not w:                                      # lentement, le pied porte plus longtemps ; lancé, moins
                pose += .05 * (1 - np.clip(ka, .3, 1.3)) * (1.6 if a == "pas" else 1)
            d["pieds"] = {n: pas(u - p - (q - p) * w, foulee, pose, leve * k, n[:2] == "av", t, vif * (.35 + .65 * k)) for n, p, q in zip(PATTES, pa, pb)}
            return d
        return f

    def repos(u):
        r = S(2 * u)
        c = np.exp(-((u - .30) / .05) ** 2) - .6 * np.exp(-((u - .42) / .04) ** 2)
        d = np.exp(-((u - .72) / .045) ** 2)
        lent = S(u)
        return dict(y=-.004 + .004 * r, bassin=(.25 * r, 0, .5 * lent), torse=(-.4 * r, .5 * lent, -.5 * lent), cou1=(1.2 * r, 7 * lent, 0), cou2=(.8 * r, 6 * lent, 0), tete=(-1.5 * r + 2 * S(u + .2), 6 * S(u - .06), 2 * lent),
                    queue=(3 * r, 26 * np.exp(-((u - .55) / .16) ** 2) * S(4 * u)), oreilles=(26 * c, 26 * d - 10 * c), trompe=4 + 9 * S(u))

    # la tête jusqu'au sol : on cherche une fois pour toutes les angles du cou qui y mènent, le museau devant les pattes
    bout = g.R["dans_tete"](.98, -.08)
    meilleur, angles = 1e9, None
    for k1 in range(0, 100, 4):
        for k2 in range(-12, 44, 8):
            for to in (0, 5, 10):
                te = 68 + t["inc"] - (k1 + k2 + to)                      # la tête garde le nez vers le sol
                W, p = g.pose(torse=(to, 0, 0), cou1=(k1, 0, 0), cou2=(k2, 0, 0), tete=(te, 0, 0))
                M, q = W["bassin"], p
                for n in ("torse", "cou1", "cou2", "tete"):
                    q = q + M @ (g.pos[n] - g.pos[g.par[n]])
                    M = M @ W[n]
                q = (q + M @ (bout - g.pos["tete"])) / G
                c = abs(q[1] - .03) * 8 - q[2] + to * .012 + abs(te) * .003 + abs(k2) * .002
                if c < meilleur:
                    meilleur, angles = c, (to, k1, k2, te)

    def bas(k):
        return dict(torse=(angles[0] * k, 0, 0), cou1=(angles[1] * k, 0, 0), cou2=(angles[2] * k, 0, 0), tete=(angles[3] * k, 0, 0))

    def broute(u):
        r = S(6 * u)
        m = .5 + .5 * S(12 * u)
        k = 1 - .04 * m
        d = bas(k)
        tir = np.exp(-(((u * 3) % 1 - .8) / .08) ** 2)
        d["cou1"] = (d["cou1"][0] - 4 * tir, 5 * S(u), 0)
        d["cou2"] = (d["cou2"][0], 6 * S(u + .1), 0)
        d["tete"] = (d["tete"][0] + 5 * m, 5 * S(u + .15), 4 * tir)
        return dict(y=-.008, queue=(3, 30 * np.exp(-((u - .4) / .12) ** 2) * S(5 * u)), oreilles=(20 * np.exp(-((u - .25) / .03) ** 2), 20 * np.exp(-((u - .7) / .03) ** 2)), pieds={"av.g": (.07, 0, 0, 0), "av.d": (-.05, 0, 0, 0)}, trompe=10 + 12 * m, **d)

    larg = max(x[2] for x in t["tronc"])

    def tombe(u):                                       # les pattes cèdent, le corps bascule sur le flanc, un dernier souffle
        a = np.clip(u / .62, 0, 1)
        k = a * a * (3 - 2 * a)
        reb = np.exp(-np.clip(u - .62, 0, 1) * 14) * np.sin(np.clip(u - .62, 0, 1) * 40) * (u > .62)
        h = t["ar"][0][1]
        y = (h - larg * .96) * k
        q = np.clip((u - .1) / .6, 0, 1)
        q = q * q * (3 - 2 * q)
        P = {"av.g": (-18 * q, 30 * q, 34 * q, 20 * q), "av.d": (14 * q, 12 * q, 18 * q, 14 * q), "ar.g": (20 * q, -34 * q, 34 * q, 20 * q), "ar.d": (-6 * q, -12 * q, 18 * q, 10 * q)}
        return dict(y=-y + .012 * reb, x=.30 * k * h, roule=-88 * k + .01, bassin=(0, 3.5 * k, 0), torse=(-3 * q, 2 * q, 0), cou1=(-6 * q, 14 * q - 5 * reb, 0), cou2=(6 * q, 12 * q, 0), tete=(-10 * q, 8 * q, 0), queue=(8 * q, -20 * q), oreilles=(-14 * q, -14 * q), pieds=P, trompe=4 + 20 * q)

    def attaque(u):                                     # se ramasse, bondit de l'encolure, mord ou encorne, revient
        r = np.interp(u, [0, .30, .48, .62, 1], [0, -1, 1.25, .9, 0])
        corn = 1 if t["cornes"] or t.get("defenses") else 0
        P = {"av.g": (.10 * max(r, 0), .06 * max(r, 0), 10 * max(r, 0), 0), "av.d": (.16 * max(r, 0), .10 * max(r, 0), 20 * max(r, 0), 0)}
        return dict(y=-.03 * abs(r), z=.10 * r, bassin=(-3 * r, 0, 0), torse=(-4 * r, 0, 0), cou1=((-16 * r if not corn else 20 * abs(min(r, 0)) - 14 * max(r, 0)), 0, 0), cou2=(8 * r, 0, 0),
                    tete=((12 * r if not corn else 26 * abs(min(r, 0)) - 26 * max(r, 0)), 0, 0), queue=(-14 * r, 0), oreilles=(-26, -26), pieds=P, trompe=20 * r)

    def couche(u):                                      # couchée sur le ventre, les pattes repliées : elle dort ou rumine
        r = S(2 * u)
        ven = t["tronc"][3][1] - t["tronc"][3][3]
        pl = t["pied"] == "patte"
        P = {k: (((-58, -26, -2, 4) if pl else (-62, 128, -128, 20)) if k[:2] == "av" else (-72, 140, -86 if not pl else -66, 0)) for k in ("av.g", "av.d", "ar.g", "ar.d")}
        return dict(y=-ven + .035 + .004 * r, roule=.01, bassin=(.3 * r, 0, 0), torse=(-1.5, 3, 0), cou1=((26 if pl else 8) + 1.5 * r, 10, 0), cou2=((10 if pl else 4), 14, 0), tete=(-14 if pl else -6, 8 + 5 * S(u), 0),
                    queue=(26, 34), oreilles=(-8 + 20 * np.exp(-((u - .4) / .04) ** 2), -8), pieds=P, trompe=20)

    k = G ** .5
    A = {"couche": g.film(couche, 5., 20), "repos": g.film(repos, 5., 20), "tombe": g.film(tombe, .9, 50), "attaque": g.film(attaque, .7, 50)}
    for i, x in enumerate(train(t)):                    # tous d'une seconde : le jeu règle leur cadence sur le chemin parcouru
        A[f"va_{i:02d}"] = g.film(tour(x), 1., 48)
    if t["broute"]:
        A["broute"] = g.film(broute, 6., 30)
    return g, A


def faire(a):
    nom, dossier = a
    t = var(ESPECES[nom], nom=nom)
    m, R = corps(t)
    g, A = allures(t)
    peser(t, R, g.os, m)
    sens_du_poil(t, R, m)
    ex = yeux(t, R)
    rang = [o[0] for o in g.os].index("tete")
    for e in ex:
        e["j"], e["w"] = np.tile([rang, 0, 0, 0], (len(e["v"]), 1)), np.tile([1., 0, 0, 0], (len(e["v"]), 1))
    if "cornes" in R:
        ex.append(R["cornes"])
        ex[-1]["j"], ex[-1]["w"] = np.tile([rang, 0, 0, 0], (len(ex[-1]["v"]), 1)), np.tile([1., 0, 0, 0], (len(ex[-1]["v"]), 1))
    for e in crins(t, R):                           # une mèche suit l'os où elle pousse ; celles de la queue, toute la queue
        d = {"v": e["racine"]}
        peser(t, R, g.os, d)
        q = {"v": e["v"]}
        peser(t, R, g.os, q)
        arriere = (e["racine"][:, 2] < t["tronc"][1][0] * t["G"])[:, None]
        e["j"], e["w"] = np.where(arriere, q["j"], d["j"]), np.where(arriere, q["w"], d["w"])
        ex.append(e)
    m = assemble(m, *ex)
    m["s"] = np.zeros(len(m["v"]))
    ecrire(f"{dossier}/{nom}.glb", {"argile": m}, g.local, A)
    return nom, len(m["f"]), longueurs(t)


def longueurs(t):
    """Ce que lit le jeu (data/vue3d_allures.json) : chaque tour, la vitesse où il va (m/s), la longueur d'une boucle (m),
    et entre quelles vitesses on change d'allure : on traverse, on n'y reste pas."""
    T = train(t)
    G, f = t["G"], t["foulee"]
    # une petite bête fait ses foulées plus vite qu'une grosse : la cadence suit la longueur des pattes
    vif = np.clip(G, .22, 3.) ** -.25 * 1.05
    v = [round(x[3] * G * x[4] * vif, 3) for x in T]
    return {"marche": round((f[1] * .5 if t.get("bond") else f[0]) * G, 3), "tours": [f"va_{i:02d}" for i in range(len(T))], "vitesses": v,
            "foulees": [round(x[3] * G, 3) for x in T], "passages": [[v[i - 1], v[i + 1]] for i, x in enumerate(T) if x[2]]}


def regeste(a):
    """Seulement les gestes, dans un modèle déjà fait : son corps ne change pas."""
    nom, dossier = a
    t = var(ESPECES[nom], nom=nom)
    reanimer(f"{dossier}/{nom}.glb", allures(t)[1])
    return nom, 0, longueurs(t)


if __name__ == "__main__":
    from multiprocessing import Pool
    geste = "gestes" in sys.argv[2:]
    d, noms = sys.argv[1], [x for x in sys.argv[2:] if x != "gestes"] or list(ESPECES)
    os.makedirs(d, exist_ok=True)
    F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/vue3d_allures.json")
    J = json.load(open(F)) if os.path.exists(F) else {"note": "Écrit par outils/modeles3d/faune.py : mètres parcourus par une boucle de marche ou de course de chaque modèle."}
    with Pool(4) as p:
        for nom, n, f in p.imap_unordered(regeste if geste else faire, [(x, d) for x in noms]):
            J[nom] = f
            print(nom, n, flush=True)
    json.dump(J, open(F, "w"), ensure_ascii=False, indent=1)
