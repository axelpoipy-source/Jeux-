"""Les paysages de la fenêtre des gares pour la version 3D : la même campagne que outils/assets_train.py « tableau »,
peinte lisse, et les véhicules photographiés par vehicules.gd. À relancer après vehicules.gd.
python3 outils/lisse/transports.py"""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

ICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/lisse/ui/transports")
S = 4                                       # points par pixel du dessin pendant qu'on peint ; 2 à la fin


def h(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)


def bruit(rng, forme, sigma):
    b = gaussian_filter(rng.standard_normal(forme), sigma, mode="wrap")
    return b / b.std()


def paysage(l, haut, voie=True, route=True):
    """haut : pixels de ciel ajoutés au-dessus du dessin de cent ; sans la voie ou sans la route, un pré."""
    rng = np.random.default_rng(31)
    H, L = (100 + haut) * S, l * S
    y, x = np.mgrid[:H, :L].astype(float)
    y, x = y / S - haut, x / S
    t = np.clip((y + haut) / (50 + haut), 0, 1)[..., None]
    a = h("6f93c4") * (1 - t) + h("f2dcc0") * t
    nuage = np.clip(bruit(rng, (H, L), (5 * S, 26 * S)) * .5 + .05, 0, 1)[..., None] * np.clip(1 - t * .9, 0, 1) * .55
    a = a * (1 - nuage) + h("fbeee0") * nuage

    def bord(d):                            # 0 dehors, 1 dedans, adouci sur un point
        return np.clip(d * S + .5, 0, 1)[..., None]

    def colline(a, base, fort, clair, sombre, ph, grain):
        c = base - fort * (np.sin(x[0] / 47 + ph) * .5 + np.sin(x[0] / 19 + ph * 2) * .25 + .6 + .05 * np.sin(x[0] / 4.3 + ph))
        d = y - c[None]
        k = np.clip(d / 14, 0, 1)[..., None]
        teinte = h(clair) * (1 - k) + h(sombre) * k
        teinte = teinte + bruit(rng, (H, L), (1.2 * S, 3 * S))[..., None] * grain
        m = bord(d)
        return a * (1 - m) + teinte * m
    a = colline(a, 40, 13, "a9bcd6", "7f97bb", .4, 1.5)
    a = colline(a, 46, 9, "9db98f", "7ba070", 1.3, 3)
    a = colline(a, 52, 8, "93b455", "6f963f", 2.2, 5)
    # l'herbe : une nappe aux brins couchés par le vent
    pre = h("6d9a3c") + bruit(rng, (H, L), (1.1 * S, .35 * S))[..., None] * 9 + bruit(rng, (H, L), (3 * S, 14 * S))[..., None] * 7
    m = np.clip((y - 51) / 7, 0, 1)[..., None]
    a = a * (1 - m) + pre * m

    def bande(a, haut_, bas, couleur, grain, sg):
        t = couleur + bruit(rng, (H, L), sg)[..., None] * grain
        m = bord(y - haut_ - .25 * np.sin(x / 7)) * bord(bas - y + .25 * np.sin(x / 9 + 1))
        return a * (1 - m) + t * m
    if voie:
        a = bande(a, 56.5, 64.5, h("8d8678"), 20, .35 * S)                     # le ballast
        m = bord(1.9 - np.abs(x % 9 - 2)) * bord(y - 58) * bord(63.6 - y)       # les traverses
        a = a * (1 - m) + (h("5b4330") + bruit(rng, (H, L), (.2 * S, 2 * S))[..., None] * 6) * m
        for j in (58.3, 62.3):                                                   # les rails : le dessus poli, l'âme dans l'ombre
            for d, e, c in ((0, .55, "dfe3e6"), (.55, 1.3, "5a5f66")):
                m = bord(y - j - d) * bord(j + e - y)
                a = a * (1 - m) + h(c) * m
    if route:
        a = bande(a, 75.2, 96.8, h("a79a80"), 12, .4 * S)                       # l'accotement
        a = bande(a, 76.4, 95.6, h("4b4e54"), 4, .3 * S)                        # l'enrobé
        m = bord(y - 85.6) * bord(86.6 - y) * bord(6.5 - np.abs(x % 26 - 6.5))
        a = a * (1 - m) + h("ece8dc") * m
    return a


def image(a):
    H, L = a.shape[:2]
    a = a.reshape(H // 2, 2, L // 2, 2, 3).mean((1, 3))
    return Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8)).convert("RGBA")


def ecrire(im, nom):
    im.save(os.path.join(ICI, nom + ".lisse"), "WEBP", quality=92, method=6)


def tableau():
    for nom, route in (("tableau", True), ("tableau_fer", False)):
        im = image(paysage(612, 28, route=route))

        def poser(qui, gauche, pied, k=1.12, retourne=False):
            v = Image.open(os.path.join(ICI, "rame", qui + ".lisse")).convert("RGBA")
            v = v.crop(v.getbbox())
            v = v.resize((round(v.width * k), round(v.height * k)), Image.LANCZOS)
            v = v.transpose(Image.FLIP_LEFT_RIGHT) if retourne else v
            o = np.zeros((im.height, im.width))                          # son ombre, au ras du sol
            bas = (pied + 28) * 2
            o[bas - 4:bas + 3, gauche * 2 + 6:gauche * 2 + v.width - 6] = 120
            o = gaussian_filter(o, (2, 5))
            im.alpha_composite(Image.fromarray(np.dstack([np.zeros(o.shape + (3,)), o]).astype(np.uint8), "RGBA"))
            im.alpha_composite(v, (gauche * 2, bas - v.height))
            return gauche + v.width / 2 + .5
        gx = 20
        for qui in ("couvert", "citerne", "houille", "plat_bois", "voiture", "tender", "locomotive"):
            gx = poser(qui, round(gx), 63)
        if route:
            poser("camion_benne_pierre", 430, 84, retourne=True)
            poser("camion_bache", 250, 94)
            poser("autobus", 60, 94)
            poser("camion_citerne", 540, 94)
        ecrire(im, nom)


def fonds():
    for nom, bas, voie in (("fond_fer", 66, True), ("fond_route", 97, False)):
        a = paysage(624, 20, voie, not voie)
        ecrire(image(a[(bas + 20 - 84) * S:(bas + 20) * S]), nom)


if __name__ == "__main__":
    tableau()
    fonds()
