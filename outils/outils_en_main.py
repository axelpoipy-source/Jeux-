"""Outil tenu en main : suivi de la main dans les feuilles des personnages et outils tournés.

Demande d'Axel (20/12) : le personnage se sert visiblement de l'outil qu'il a en main. Les feuilles
PixelLab dessinent un outil figé dans les gestes de frappe (toujours la même hache) ; le jeu compose
donc le geste de chaque outil (data/outils_en_main.json « mouvements », scripts/outillage.gd) avec des
attitudes sans outil prises dans ces feuilles (« poses »), et dessine l'outil en main.

Ce script remplit data/outils_en_main.json :
- « mains » : pour chaque feuille d'adulte (héros, homme, femme ; toutes tenues ; profil, face, dos)
  et chaque rangée de corps, la position de la main et l'angle de l'avant-bras image par image,
  en unités du monde depuis l'origine du sprite (bas au centre du cadre) ; angle en degrés, 0 vers
  l'est, sens des aiguilles d'une montre (y vers le bas).
  La main : parmi les pixels du haut du corps qui ont bougé depuis la première image, ceux les plus
  loin du buste ; l'angle va de l'épaule à la main.
- « repos » : la main hors des gestes (« reglages.repos_animations »), pour montrer ce qu'on tient.
- « poses » : pour chaque feuille, l'image et la main des attitudes dont les mouvements sont faits
  (repos, fente, haut, tendu, bas), voir poses().
- « outils » : pour chaque ressource outil (bloc « outil »), une bande d'images (une par angle) dans
  assets/sprites/outils_main/<id>.png, la prise au centre de chaque case ; l'icône de la ressource
  y est tournée sans mélange de couleurs (agrandie x8, tournée au plus proche, réduite au centre).

Usage : python3 outils/outils_en_main.py   (puis tests/test_outils_en_main.gd)
"""
import json, math, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from dessins_objets import RACINE_PROJET, centrer, reduire, sans_ombre

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(RACINE, "data", "outils_en_main.json")
ASSETS = os.path.join(RACINE, "assets")
SORTIE = "sprites/outils_main"
ART = 2   # pixels d'art par unité du monde


def lire(rel):
    with open(os.path.join(RACINE, rel), encoding="utf-8") as f:
        return json.load(f)


def ecrire(rel, d):
    """Réécrit un JSON en gardant le retrait du fichier existant (1 ou 2 espaces)."""
    chemin = os.path.join(RACINE, rel)
    retrait = 2
    if os.path.exists(chemin):
        with open(chemin, encoding="utf-8") as f:
            lignes = f.read().split("\n")
        if len(lignes) > 1:
            retrait = max(1, len(lignes[1]) - len(lignes[1].lstrip(" ")))
    with open(chemin, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=retrait)
        f.write("\n")


# ------------------------------------------------------------------ feuilles des adultes
def declarations():
    """Déclarations de sprite des adultes : (feuille, animations, vue) pour profil, face et dos."""
    pop = lire("data/population.json")
    out = []
    for v in pop["variantes"]:
        tenues = v["tenues"].values() if isinstance(v, dict) and "tenues" in v else [v]
        for t in tenues:
            if not isinstance(t, dict):
                continue
            out.append((t["feuille"], t["animations"], "", t["cadre"]))
            for vue, d in t.get("directions", {}).items():
                out.append((d.get("feuille", t["feuille"]), d.get("animations", {}), vue, t["cadre"]))
    return out


def plus_grande_tache(m):
    """Plus grande tache de pixels voisins (8-connexité) d'un masque : le bras qui bouge, pas les
    mèches de cheveux qui frémissent."""
    vu = np.zeros(m.shape, bool)
    meilleure = []
    for y0, x0 in zip(*np.nonzero(m)):
        if vu[y0, x0]:
            continue
        pile, tache = [(y0, x0)], []
        vu[y0, x0] = True
        while pile:
            y, x = pile.pop()
            tache.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < m.shape[0] and 0 <= xx < m.shape[1] and m[yy, xx] and not vu[yy, xx]:
                        vu[yy, xx] = True
                        pile.append((yy, xx))
        if len(tache) > len(meilleure):
            meilleure = tache
    r = np.zeros(m.shape, bool)
    for y, x in meilleure:
        r[y, x] = True
    return r


def suivre(feuille, ligne, frames, cadre, vue, recul):
    im = np.array(Image.open(os.path.join(ASSETS, feuille)).convert("RGBA")).astype(int)
    cw, ch = cadre[0] * ART, cadre[1] * ART
    imgs = [im[ligne * ch:(ligne + 1) * ch, i * cw:(i + 1) * cw] for i in range(frames)]
    pleines = [a for a in imgs if (a[..., 3] > 0).sum() > 50]
    if not pleines:
        print("  rangée vide (pas de suivi) :", feuille, ligne)
        return None
    f0 = pleines[0]
    m0 = f0[..., 3] > 0
    ys, xs = np.nonzero(m0)
    haut, bas = ys.min(), ys.max()
    h = bas - haut
    cx = xs.mean()
    buste = np.array([cx, haut + 0.35 * h])
    res = []
    bouges = []
    for a in imgs:
        m = a[..., 3] > 0
        bouge = m & ~m0
        bouge[int(haut + 0.6 * h):, :] = False
        bouges.append(plus_grande_tache(bouge))
    # images où le bras bouge franchement : la main est au bout de la nouvelle silhouette. Les
    # autres (bras le long du corps, au début et à la fin) : on suit le poing d'image en image en
    # cherchant le motif qui lui ressemble le plus autour de sa place précédente.
    seuil = max(30, 0.5 * max(b.sum() for b in bouges))
    poings = [None] * len(imgs)
    for i, bouge in enumerate(bouges):
        if bouge.sum() < seuil:
            continue
        yy, xx = np.nonzero(bouge)
        d = (xx - buste[0]) ** 2 + (yy - buste[1]) ** 2
        k = np.argsort(-d)[:4]
        poings[i] = np.array([xx[k].mean(), yy[k].mean()])
    if all(p is None for p in poings):
        return None
    R = 4
    def motif(a, p):
        x = min(a.shape[1] - 1, max(0, int(round(p[0]))))
        y = min(a.shape[0] - 1, max(0, int(round(p[1]))))
        pad = np.pad(a, ((R, R), (R, R), (0, 0)))
        return pad[y:y + 2 * R + 1, x:x + 2 * R + 1]
    def chercher(a, modele, p, rayon=16):
        meilleur, best = p, None
        for dy in range(-rayon, rayon + 1):
            for dx in range(-rayon, rayon + 1):
                q = p + [dx, dy]
                if not (0 <= q[0] < a.shape[1] and 0 <= q[1] < a.shape[0]):
                    continue
                e = float(((motif(a, q) - modele) ** 2).sum()) + 8.0 * (dx * dx + dy * dy)
                if best is None or e < best:
                    best, meilleur = e, q
        return meilleur
    # on ne garde que les images où le bras est levé (de la première à la dernière image franche) ;
    # un creux entre deux suit le poing de l'image précédente
    sures = [i for i, p in enumerate(poings) if p is not None]
    debut, fin = sures[0], sures[-1]
    for i in range(debut + 1, fin):
        if poings[i] is None:
            poings[i] = chercher(imgs[i], motif(imgs[i - 1], poings[i - 1]), poings[i - 1])
    for i in range(len(poings)):
        if not (debut <= i <= fin):
            poings[i] = None
    for i, a in enumerate(imgs):
        main = poings[i]
        if main is None:
            res.append(None)
            continue
        cote = 0.0 if vue == "" else (1.0 if main[0] > cx else -1.0)
        epaule = np.array([cx + cote * 0.2 * h, haut + 0.3 * h])
        v = main - epaule
        n = max(1e-6, float(np.hypot(*v)))
        main = main - v / n * recul
        ang = math.degrees(math.atan2(v[1], v[0]))
        res.append([round((main[0] + 0.5 - cw / 2) / ART, 1), round((main[1] + 0.5 - ch) / ART, 1), round(ang, 1)])
    # un saut isolé (une mèche ou un pan de cape pris pour la main) : la moyenne des voisines
    for i in range(1, len(res) - 1):
        a, b, c = res[i - 1], res[i], res[i + 1]
        if None in (a, b, c):
            continue
        da = math.hypot(b[0] - a[0], b[1] - a[1])
        dc = math.hypot(b[0] - c[0], b[1] - c[1])
        if da > 8 and dc > 8 and math.hypot(a[0] - c[0], a[1] - c[1]) < 8:
            res[i] = [round((a[k] + c[k]) / 2, 1) for k in range(3)]
    return {"images": list(range(debut, fin + 1)), "suivi": [res[i] for i in range(debut, fin + 1)]}


def _silhouette(im, ligne, i, cadre):
    """Le corps (plus grande tache) d'une image d'une feuille, et ce qui traîne à côté (pixels)."""
    cw, ch = cadre[0] * ART, cadre[1] * ART
    m = im[ligne * ch:(ligne + 1) * ch, i * cw:(i + 1) * cw, 3] > 0
    corps = plus_grande_tache(m)
    return corps, int(m.sum() - corps.sum())


def _main_basse(corps, vue):
    """La main d'un corps penché : de profil le point le plus avancé, de face et de dos le bout du bras
    droit de l'image, sous la taille. (x, y) en pixels de la case, None si le bras ne descend pas."""
    ys, xs = np.nonzero(corps)
    haut, h = ys.min(), ys.max() - ys.min()
    m = corps.copy()
    m[:int(haut + 0.45 * h)] = False
    m[int(haut + (0.93 if vue == "" else 0.90) * h):] = False
    yy, xx = np.nonzero(m)
    if len(xx) < 10:
        return None
    k = np.argsort(-(xx + 0.5 * yy))[:8]
    return xx[k].mean() - 1.0, yy[k].mean() - 1.0


def poses(feuille, anims, vue, cadre, mains, repos):
    """Les attitudes dont les gestes d'outils sont faits (« mouvements »), prises dans les images que la
    feuille a déjà : {pose: [rangée, image, x, y]}, la main en unités du monde.
      repos : debout ; garde : debout, l'avant-bras plié ; fente : grand pas, bras en avant ;
      haut : bras levé ; tendu : bras à l'horizontale ; bas : penché, la main près du sol."""
    im = np.array(Image.open(os.path.join(ASSETS, feuille)).convert("RGBA"))
    cw, ch = cadre[0] * ART, cadre[1] * ART
    def ligne(n):
        return int(anims[n]["ligne"]) if n in anims else -1
    out = {}
    pts = repos.get(str(ligne("idle")))
    if not pts:
        return None
    out["repos"] = [ligne("idle"), 0] + pts[0]
    pas = [(ligne(n), i, p) for n in ("course", "marche") for i, p in enumerate(repos.get(str(ligne(n))) or [])]
    l, i, p = max(pas, key=lambda q: q[2][0]) if pas else (ligne("idle"), 0, pts[0])
    out["fente"] = [l, i] + p
    leve = mains.get(str(ligne("cueillir_haut")))
    if leve:
        c = list(zip(leve["images"], leve["suivi"]))
        i, p = min(c, key=lambda q: q[1][1])
        out["haut"] = [ligne("cueillir_haut"), i] + p[:2]
        # le bras à l'horizontale : le plus loin du corps, à hauteur d'épaule
        i, p = max(c, key=lambda q: q[1][0] - 0.05 * abs(q[1][2]))
        out["tendu"] = [ligne("cueillir_haut"), i] + p[:2]
    else:
        out["haut"] = list(out["fente"])
        out["tendu"] = list(out["fente"])
    meilleur = None
    for n in ("cueillir", "action"):
        if n not in anims:
            continue
        for i in range(int(anims[n]["frames"])):
            a = im[ligne(n) * ch:(ligne(n) + 1) * ch, i * cw:(i + 1) * cw, 3]
            if (a > 0).sum() < 50:
                continue
            corps, reste = _silhouette(im, ligne(n), i, cadre)
            q = _main_basse(corps, vue)
            if q is None:
                continue
            note = q[1] + 0.5 * q[0] - 0.15 * reste
            if meilleur is None or note > meilleur[0]:
                meilleur = (note, [ligne(n), i, round((q[0] + 0.5 - cw / 2) / ART, 1), round((q[1] + 0.5 - ch) / ART, 1)])
    out["bas"] = meilleur[1] if meilleur else list(out["repos"])
    return out


def suivre_repos(feuille, ligne, frames, cadre):
    """La main au repos, à la marche et à la course (« repos ») : le bord avant de la silhouette (à
    droite du cadre), entre la taille et les hanches, un peu en retrait. [x, y] par image, en unités
    du monde depuis l'origine du sprite ; None pour une rangée vide."""
    im = np.array(Image.open(os.path.join(ASSETS, feuille)).convert("RGBA"))
    cw, ch = cadre[0] * ART, cadre[1] * ART
    pts = []
    for i in range(frames):
        m = im[ligne * ch:(ligne + 1) * ch, i * cw:(i + 1) * cw, 3] > 0
        if m.sum() < 50:
            return None
        ys, _ = np.nonzero(m)
        haut, h = ys.min(), ys.max() - ys.min()
        bande = m.copy()
        bande[:int(haut + 0.42 * h)] = False
        bande[int(haut + 0.62 * h):] = False
        yy, xx = np.nonzero(bande)
        k = np.argsort(-xx)[:10]
        pts.append([round((xx[k].mean() - 1.5 - cw / 2) / ART, 1), round((yy[k].mean() + 0.5 - ch) / ART, 1)])
    return pts


# ------------------------------------------------------------------ outils tournés
def axe_icone(a, centre, inverse=False):
    """Prise (x, y) et angle (degrés, vers la tête de l'outil) d'une icône RGBA."""
    m = a[..., 3] > 0
    ys, xs = np.nonzero(m)
    pts = np.stack([xs + 0.5, ys + 0.5], 1)
    moy = pts.mean(0)
    c = np.cov((pts - moy).T)
    w, vec = np.linalg.eigh(c)
    ax = vec[:, np.argmax(w)]
    t = (pts - moy) @ ax
    lo, hi = t.min(), t.max()
    # largeur près de chaque bout : le manche est le bout le plus fin
    perp = np.array([-ax[1], ax[0]])
    u = (pts - moy) @ perp
    def largeur(sel):
        return (u[sel].max() - u[sel].min()) if sel.any() else 0
    bout_lo = largeur(t < lo + (hi - lo) * 0.3)
    bout_hi = largeur(t > hi - (hi - lo) * 0.3)
    if (bout_lo > bout_hi) != inverse:
        ax, t, lo, hi = -ax, -t, -hi, -lo
    if centre:
        prise = moy
    else:
        prise = moy + ax * (lo + 1.0)
    return prise, math.degrees(math.atan2(ax[1], ax[0]))


def tourner(icone, prise, angle_icone, cible, case, k=8):
    """Icône tournée pour que l'axe prise -> tête pointe vers « cible » (degrés), prise au centre
    d'une case de case x case pixels."""
    grand = icone.resize((icone.width * k, icone.height * k), Image.NEAREST)
    toile = Image.new("RGBA", (case * k, case * k), (0, 0, 0, 0))
    ox = int(round(case * k / 2 - prise[0] * k))
    oy = int(round(case * k / 2 - prise[1] * k))
    toile.alpha_composite(grand, (ox, oy))
    # PIL tourne dans le sens inverse des aiguilles d'une montre (y vers le bas : angle négatif)
    toile = toile.rotate(-(cible - angle_icone), resample=Image.NEAREST, center=(case * k / 2, case * k / 2))
    a = np.array(toile)
    # chaque pixel d'arrivée : la couleur la plus présente dans son bloc s'il est couvert au tiers
    # (un manche fin reste continu ; aucune couleur nouvelle n'apparaît)
    petit = np.zeros((case, case, 4), np.uint8)
    for y in range(case):
        for x in range(case):
            b = a[y * k:(y + 1) * k, x * k:(x + 1) * k].reshape(-1, 4)
            op = b[b[:, 3] > 128]
            if len(op) * 3 < len(b):
                continue
            cols, n = np.unique(op[:, :3], axis=0, return_counts=True)
            # le contour sombre l'emporte à égalité de présence : la silhouette reste nette
            lum = cols.astype(int).sum(1)
            petit[y, x, :3] = cols[np.lexsort((lum, -n))[0]]
            petit[y, x, 3] = 255
    return Image.fromarray(petit, "RGBA")


def _composante(im, n):
    """La n-ième plus grande tache d'un dessin (l'arc sans son fagot de flèches)."""
    lab, k = nd.label(np.array(im)[..., 3] > 0, np.ones((3, 3)))
    # par ordre d'apparition (haut, puis gauche), en laissant les miettes
    gardes = [i for i in range(1, k + 1) if (lab == i).sum() > 100]
    a = np.array(im)
    a[lab != gardes[n]] = 0
    return Image.fromarray(a)


def _allonger(im, longueur):
    """Une arme de hast couchée (pointe à droite) dont la hampe est prolongée jusqu'à « longueur » pixels en
    répétant, une fois sur deux en miroir, un morceau de sa propre hampe : même dessin, vraie taille."""
    a = np.array(im)
    ys, xs = np.nonzero(a[..., 3])
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    manque = longueur - a.shape[1]
    if manque <= 0:
        return Image.fromarray(a)
    # le morceau le plus régulier de la moitié arrière : ni nœud, ni bout taillé
    plein = a[..., 3] > 0
    c = min(range(2, a.shape[1] // 2 - 6), key=lambda x: (plein[:, x:x + 6] != plein[:, x:x + 1]).sum())
    morceau = a[:, c:c + 6]
    ajout = [morceau if i % 2 else morceau[:, ::-1] for i in range(manque // 6 + 1)]
    return Image.fromarray(np.concatenate([a[:, :c + 6], np.concatenate(ajout, 1)[:, :manque], a[:, c + 6:]], 1))


def piece(rid, icone, p):
    """Image tenue, prise et angle d'un outil déclaré dans « reglages.pieces » (voir sa note)."""
    im = icone
    if "px" in p:
        if "source" in p:         # l'arc : tenu, sa corde est dessinée par le jeu
            im = centrer(sans_ombre(Image.open(os.path.join(RACINE_PROJET, p["source"]))))
        else:
            im = Image.open(os.path.join(ASSETS, "ui", "objets", rid + ".png")).convert("RGBA")
        l, h = im.size
        if "composante" in p:
            im = _composante(im, int(p["composante"]))
        r = int(p["px"]) / max(l, h)
        im = reduire(im, int(p["px"]))
        return im, np.array(p["prise"], float) * r, float(p["angle"])
    prise, ang = axe_icone(np.array(im), False)
    m = np.array(im)[..., 3] > 0
    ys, xs = np.nonzero(m)
    case = int(math.ceil((2 * max(math.hypot(x + 0.5 - prise[0], y + 0.5 - prise[1]) for x, y in zip(xs, ys)) + 2) / 4)) * 4
    im = _allonger(tourner(im, prise, ang, 0, case), int(p["longueur"]))
    return im, np.array([im.width * float(p["prise_a"]), im.height / 2.0]), 0.0


def filet_ouvert(px):
    """Le filet étalé sur l'eau, vu de trois quarts : la pièce de l'atelier, aplatie."""
    im = reduire(Image.open(os.path.join(ASSETS, "ui/objets/filet.png")).convert("RGBA"), px)
    im = im.resize((im.width, max(1, int(im.height * 0.62))), Image.NEAREST)
    toile = Image.new("RGBA", (-(-im.width // 4) * 4, -(-im.height // 4) * 4), (0, 0, 0, 0))   # grille de 4 px
    toile.alpha_composite(im, ((toile.width - im.width) // 2, (toile.height - im.height) // 2))
    return toile


def ressources_outils():
    out = {}
    for f in sorted(os.listdir(os.path.join(RACINE, "data", "ressources"))):
        if f.endswith(".json"):
            for rid, r in lire("data/ressources/" + f).get("ressources", {}).items():
                if "outil" in r and r.get("icone"):
                    out[rid] = r
    return out


def palettes(chemins):
    """Une bande d'outil reprend les couleurs de son icône : elle est déclarée dans les familles de
    couleurs (data/palettes/*.json « assets ») qui déclarent l'icône."""
    dos = os.path.join(RACINE, "data", "palettes")
    for f in sorted(os.listdir(dos)):
        if not f.endswith(".json"):
            continue
        p = lire("data/palettes/" + f)
        if "assets" not in p:
            continue
        avant = list(p["assets"])
        for icone, bande in chemins:
            if icone in p["assets"] and bande not in p["assets"]:
                p["assets"].append(bande)
        if p["assets"] != avant:
            ecrire("data/palettes/" + f, p)


def main():
    d = lire("data/outils_en_main.json")
    reg = d["reglages"]
    n_ang = int(reg["angles"])
    recul = float(reg.get("recul_px", 2))

    corps = ["cueillir", "cueillir_haut"]
    mains = {}
    for feuille, anims, vue, cadre in declarations():
        for c in corps:
            a = anims.get(c)
            if a is None:
                continue
            suivi = suivre(feuille, int(a["ligne"]), int(a["frames"]), cadre, vue, recul)
            if suivi is not None:
                mains.setdefault(feuille, {})[str(a["ligne"])] = suivi
    d["mains"] = mains
    repos = {}
    for feuille, anims, vue, cadre in declarations():
        for c in reg["repos_animations"]:
            if c in anims:
                pts = suivre_repos(feuille, int(anims[c]["ligne"]), int(anims[c]["frames"]), cadre)
                if pts is not None:
                    repos.setdefault(feuille, {})[str(anims[c]["ligne"])] = pts
    d["repos"] = repos
    attitudes = {}
    corriges = reg.get("poses_corrigees", {})
    for feuille, anims, vue, cadre in declarations():
        leve = {} if feuille in reg.get("sans_bras_leve", []) else mains.get(feuille, {})
        r = poses(feuille, anims, vue, cadre, leve, repos.get(feuille, {}))
        if r is None:
            continue
        for nom, c in corriges.get(feuille, {}).items():
            r[nom] = list(r[c]) if isinstance(c, str) else [r[nom][0], c[2] if len(c) > 2 else r[nom][1]] + c[:2]
        attitudes[feuille] = r
    d["poses"] = attitudes

    os.makedirs(os.path.join(ASSETS, SORTIE), exist_ok=True)
    outils = {}
    chemins = []
    for rid, r in ressources_outils().items():
        if rid in reg.get("sans_main", []):
            continue
        icone = Image.open(os.path.join(ASSETS, r["icone"])).convert("RGBA")
        if rid in reg.get("tient_dans_px", {}):
            icone = reduire(icone, int(reg["tient_dans_px"][rid]))
        if rid in reg.get("pieces", {}):
            icone, prise, ang = piece(rid, icone, reg["pieces"][rid])
        else:
            prise, ang = axe_icone(np.array(icone), rid in reg.get("prise_centre", []), rid in reg.get("tete_inversee", []))
        a = np.array(icone)[..., 3] > 0
        ys, xs = np.nonzero(a)
        rayon = max(math.hypot(x + 0.5 - prise[0], y + 0.5 - prise[1]) for x, y in zip(xs, ys))
        case = int(math.ceil((2 * rayon + 2) / 4.0)) * 4
        bande = Image.new("RGBA", (case * n_ang, case), (0, 0, 0, 0))
        for i in range(n_ang):
            bande.alpha_composite(tourner(icone, prise, ang, i * 360.0 / n_ang, case), (i * case, 0))
        rel = "%s/%s.png" % (SORTIE, rid)
        bande.save(os.path.join(ASSETS, rel))
        chemins.append((r["icone"], rel))
        outils[rid] = {"feuille": rel, "case": case}
    d["outils"] = outils
    rel = "%s/filet_ouvert.png" % SORTIE
    filet_ouvert(int(reg["filet_ouvert_px"])).save(os.path.join(ASSETS, rel))
    chemins.append(("ui/ressources/filet.png", rel))
    ecrire("data/outils_en_main.json", d)
    palettes(chemins)
    print("%d feuilles suivies, %d outils tournés" % (len(mains), len(outils)))


if __name__ == "__main__":
    main()
