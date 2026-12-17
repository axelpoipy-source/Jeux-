"""Dessin détaillé des êtres vivants (personnages, animaux), en pixels fins.

Principe : une figure est un empilement de pièces (tête, buste, cuisse, patte, aile…). Chaque pièce
est une forme pleine (ellipse, membre effilé, polygone lissé) peinte dans une rampe de la palette de
l'âge. Le modelé est calculé pièce par pièce comme un volume : un pixel proche du bord tourné vers
le haut-avant prend le ton clair, un pixel proche du bord opposé le ton sombre (cylindre ou boule).
Ce n'est pas un éclairage de scène (pas d'ombre portée, pas de lumière colorée) : c'est le modelé
qui donne du relief à chaque muscle et chaque pli.

Ensuite :
- texture propre à chaque matière (mèches de pelage, poils, plumes, coutures), accrochée au repère
  de la pièce pour qu'elle suive le mouvement sans scintiller ;
- trait intérieur d'un pixel là où une pièce passe devant une autre (bras devant le buste…) ;
- contour extérieur d'un pixel très sombre (nuit_1), aligné sur les sprites faits avec PixelLab.

Échelle (docs/direction-artistique.md, « Échelle de référence ») : 1 m = 16 unités du monde =
32 pixels fins. Toutes les mesures de ce fichier sont en pixels fins.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

PX_PAR_M = 32
VIDE = (0, 0, 0, 0)

# Contour extérieur : très sombre et uniforme, comme les sprites produits avec PixelLab
# (docs/direction-artistique.md), pour que les deux sources cohabitent.
CONTOUR = "nuit_1"

# Direction vers la lumière (haut, légèrement vers l'avant de la figure tournée à droite).
LUMIERE = (0.45, -0.89)


def _decalages(dx, dy, n):
    out = []
    for k in range(1, n + 1):
        out.append((int(round(dx * k)), int(round(dy * k))))
    return out


_PAS_L = _decalages(LUMIERE[0], LUMIERE[1], 24)
_PAS_O = _decalages(-LUMIERE[0], -LUMIERE[1], 24)


def _decale(m, dx, dy):
    """m décalé : out[y, x] = m[y + dy, x + dx] (faux hors image)."""
    h, w = m.shape
    out = np.zeros_like(m)
    ys0, ys1 = max(0, -dy), min(h, h - dy)
    xs0, xs1 = max(0, -dx), min(w, w - dx)
    if ys0 < ys1 and xs0 < xs1:
        out[ys0:ys1, xs0:xs1] = m[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
    return out


def _profondeur(m, pas):
    """Nombre de pas consécutifs dans la direction donnée avant de sortir du masque."""
    vivant = m.copy()
    d = np.zeros(m.shape, dtype=np.int16)
    for dx, dy in pas:
        vivant &= _decale(m, dx, dy)
        if not vivant.any():
            break
        d += vivant
    return d


def _hache(x, y, graine):
    v = (np.asarray(x, dtype=np.int64) * 73856093) ^ (np.asarray(y, dtype=np.int64) * 19349663) ^ (graine * 83492791)
    v &= 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 0x5BD1E995) & 0xFFFFFFFF
    return ((v ^ (v >> 15)) & 0xFFFF) / 65535.0


class Piece:
    def __init__(self, masque, rampe, base, z, groupe, texture=None, ancre=(0, 0), graine=0,
                 plat=False, contraste=1.0):
        self.masque = masque
        self.rampe = rampe          # noms de couleurs, du plus sombre au plus clair
        self.base = base            # indice du ton moyen dans la rampe
        self.z = z
        self.groupe = groupe        # pas de trait intérieur entre pièces du même groupe
        self.texture = texture      # None, "pelage", "poil_court", "plumes", "cheveux", "cuir"
        self.ancre = ancre          # repère de la texture (suit la pièce)
        self.graine = graine
        self.plat = plat            # pas de modelé (petits détails : oeil, naseau…)
        self.contraste = contraste


class Figure:
    """Toile d'une image de la feuille : on y ajoute des pièces, puis rendu()."""

    def __init__(self, P, w, h):
        self.P = P
        self.w, self.h = w, h
        self.pieces = []
        self.details = []           # (x, y, nom) pixels posés après le modelé
        self.traits = []            # (p0, p1, nom) lignes posées après le modelé

    # --- formes -------------------------------------------------------------
    def _toile(self):
        im = Image.new("L", (self.w, self.h), 0)
        return im, ImageDraw.Draw(im)

    def masque_ellipse(self, cx, cy, rx, ry):
        im, d = self._toile()
        d.ellipse([cx - rx, cy - ry, cx + rx - 1, cy + ry - 1], fill=255)
        return np.asarray(im) > 0

    def masque_poly(self, pts):
        im, d = self._toile()
        d.polygon([(float(x), float(y)) for x, y in pts], fill=255)
        return np.asarray(im) > 0

    def masque_membre(self, pts, rayons):
        """Membre effilé passant par une suite de points, rayon interpolé entre les points."""
        im, d = self._toile()
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            r0, r1 = rayons[i], rayons[i + 1]
            n = max(2, int(math.hypot(x1 - x0, y1 - y0) * 2))
            for k in range(n + 1):
                t = k / n
                r = r0 + (r1 - r0) * t
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                d.ellipse([x - r, y - r, x + r - 0.01, y + r - 0.01], fill=255)
        return np.asarray(im) > 0

    @staticmethod
    def lisse(pts, n=6):
        """Courbe fermée de Catmull-Rom passant par les points de contrôle."""
        out = []
        m = len(pts)
        for i in range(m):
            p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
            for k in range(n):
                t = k / n
                t2, t3 = t * t, t * t * t
                out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                        + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
        return out

    def masque_lisse(self, pts, n=6):
        return self.masque_poly(self.lisse(pts, n))

    # --- pièces -------------------------------------------------------------
    def ajoute(self, masque, rampe, base, z, groupe, **kw):
        p = Piece(masque, rampe, base, z, groupe, **kw)
        self.pieces.append(p)
        return p

    def pixel(self, x, y, nom):
        self.details.append((x, y, nom))

    def trait(self, p0, p1, nom):
        self.traits.append((p0, p1, nom))

    # --- rendu --------------------------------------------------------------
    def _ton(self, rampe, i):
        return rampe[max(0, min(len(rampe) - 1, i))]

    def _modele(self, p):
        m = p.masque
        h, w = m.shape
        idx = np.full((h, w), p.base, dtype=np.int16)
        if p.plat or not m.any():
            return idx
        dl = _profondeur(m, _PAS_L).astype(np.float32)
        do = _profondeur(m, _PAS_O).astype(np.float32)
        epais = dl + do + 1
        t = (dl + 0.5) / epais                 # 0 = bord éclairé, 1 = bord dans l'ombre
        c = p.contraste
        idx = idx + np.where(t < 0.3 * c, 1, 0) + np.where((t < 0.1 * c) & (epais >= 8), 1, 0) \
            - np.where(t > 1 - 0.4 * c, 1, 0) - np.where((t > 1 - 0.16 * c) & (epais >= 6), 1, 0)
        # reflet net sur les volumes épais (bord haut-avant)
        idx = idx + np.where((dl == 0) & (epais >= 6) & (t < 0.12), 1, 0)
        ys, xs = np.mgrid[0:h, 0:w]
        lx, ly = xs - int(p.ancre[0]), ys - int(p.ancre[1])
        tex = p.texture
        if tex == "pelage":
            # mèches : traits courts inclinés vers l'arrière-bas, un ton plus sombre dans le clair,
            # un ton plus clair dans l'ombre
            r = _hache(lx // 1, (ly + (lx // 3)) // 3, p.graine)
            r2 = _hache(lx + 1, (ly + ((lx + 1) // 3)) // 3, p.graine)
            meche = (r > 0.86) | ((r2 > 0.92) & (t > 0.3))
            idx = idx + np.where(meche & (t < 0.55), -1, 0) + np.where(meche & (t >= 0.75), 1, 0)
        elif tex == "poil_court":
            r = _hache(lx, ly, p.graine)
            idx = idx + np.where((r > 0.965) & (t < 0.6), -1, 0) + np.where((r < 0.025) & (t > 0.6), 1, 0)
        elif tex == "plumes":
            # rangées d'écailles : liseré clair en bas de chaque plume
            rang = (ly + (lx // 4) % 2 * 2) % 4
            idx = idx + np.where((rang == 3) & (t < 0.85), 1, 0) + np.where((rang == 0) & (t > 0.3), -1, 0)
        elif tex == "cheveux":
            r = _hache(lx // 2, 0, p.graine)
            idx = idx + np.where((r > 0.7) & (t < 0.7), 1, 0) + np.where((r < 0.2) & (t > 0.4), -1, 0)
        elif tex == "cuir":
            r = _hache(lx, ly, p.graine)
            idx = idx + np.where((r > 0.95), -1, 0)
        return idx

    def rendu(self, contour=True, traits_interieurs=True):
        h, w = self.h, self.w
        couleur = np.full((h, w), -1, dtype=np.int32)   # indice dans la table des noms
        quelle = np.full((h, w), -1, dtype=np.int32)    # indice de la pièce visible
        noms = []

        def code(nom):
            if nom not in noms:
                noms.append(nom)
            return noms.index(nom)

        ordre = sorted(range(len(self.pieces)), key=lambda i: self.pieces[i].z)
        for i in ordre:
            p = self.pieces[i]
            if not p.masque.any():
                continue
            idx = self._modele(p)
            codes = np.vectorize(lambda k: code(self._ton(p.rampe, int(k))), otypes=[np.int32])(
                np.clip(idx, 0, len(p.rampe) - 1))
            couleur = np.where(p.masque, codes, couleur)
            quelle = np.where(p.masque, i, quelle)
        # trait intérieur : une pièce en arrière qui touche une pièce plus en avant d'un autre groupe
        if traits_interieurs:
            ajout = []
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                voisin = _decale_int(quelle, dx, dy)
                for yy, xx in zip(*np.nonzero((quelle >= 0) & (voisin >= 0) & (voisin != quelle))):
                    a, b = self.pieces[quelle[yy, xx]], self.pieces[voisin[yy, xx]]
                    if a.groupe != b.groupe and b.z > a.z and not b.plat:
                        ajout.append((yy, xx, a))
            for yy, xx, a in ajout:
                couleur[yy, xx] = code(self._ton(a.rampe, a.base - 2))
        # traits et pixels de détail
        im = Image.new("L", (w, h), 0)
        for (p0, p1, nom) in self.traits:
            im.paste(0, (0, 0, w, h))
            ImageDraw.Draw(im).line([tuple(map(round, p0)), tuple(map(round, p1))], fill=255, width=1)
            m = (np.asarray(im) > 0)
            couleur = np.where(m, code(nom), couleur)
            quelle = np.where(m & (quelle < 0), -2, quelle)
        for (x, y, nom) in self.details:
            x, y = int(round(x)), int(round(y))
            if 0 <= x < w and 0 <= y < h:
                couleur[y, x] = code(nom)
                if quelle[y, x] < 0:
                    quelle[y, x] = -2
        # contour sélectif : ton le plus sombre de la pièce voisine
        if contour:
            plein = couleur >= 0
            bord = np.zeros((h, w), dtype=np.int32) - 1
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                v = _decale_int(quelle, dx, dy)
                cible = (~plein) & (bord < 0) & (v >= 0)
                for yy, xx in zip(*np.nonzero(cible)):
                    piece = self.pieces[v[yy, xx]]
                    bord[yy, xx] = code(CONTOUR)
                vd = _decale_int(couleur, dx, dy)
                cible = (~plein) & (bord < 0) & (vd >= 0)
                bord = np.where(cible, code(CONTOUR), bord)
            couleur = np.where(bord >= 0, bord, couleur)
        out = np.zeros((h, w, 4), dtype=np.uint8)
        for k, nom in enumerate(noms):
            out[couleur == k] = self.P[nom]
        return Image.fromarray(out, "RGBA")


def _decale_int(a, dx, dy):
    h, w = a.shape
    out = np.full_like(a, -1)
    ys0, ys1 = max(0, -dy), min(h, h - dy)
    xs0, xs1 = max(0, -dx), min(w, w - dx)
    if ys0 < ys1 and xs0 < xs1:
        out[ys0:ys1, xs0:xs1] = a[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
    return out


def pt(o, ang, long):
    """Bout d'un segment partant de o ; angle depuis la verticale descendante, > 0 vers l'avant."""
    return (o[0] + math.sin(ang) * long, o[1] + math.cos(ang) * long)


def lisse01(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)
