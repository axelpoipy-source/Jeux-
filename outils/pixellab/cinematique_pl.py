#!/usr/bin/env python3
"""Décors de la cinématique d'ouverture par PixelLab (demande d'Axel du 22/12).

Une image de PixelLab ne dépasse pas 262 000 pixels ; un décor au pixel fin en demande le double. En deux temps :
  ensemble : la vue entière en 688x284, d'après l'ancien dessin (composition, places) : 25 générations ;
  moitie   : l'ensemble agrandi, redessiné en deux moitiés de 576x456 qui se recouvrent de 48 px : 2 x 25 ;
  coudre   : les deux moitiés assemblées le long de la couture la moins visible, 1104x456.
Une variante (la même vue de nuit, au soir…) repart des moitiés déjà faites : 50 générations.

Usage : python3 outils/pixellab/cinematique_pl.py ensemble|moitie|coudre <décor…>, ou retouche <moitié…>
Les dessins bruts vont dans outils/pixellab/bruts/cinematique/ ; assets : outils/pixellab/integrer_cinematique.py.
"""
import base64, io, os, sys, threading

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pl

ICI = os.path.dirname(os.path.abspath(__file__))
BRUTS = os.path.join(ICI, "bruts", "cinematique")
ANCIENS = os.environ.get("ANCIENS", os.path.join(BRUTS, "references"))
L, H, T, PAS = 1104, 456, 576, 528

STYLE = ("Highly detailed cinematic pixel art background, wide panoramic composition, rich textures, dramatic light, "
         "fine pixels, no people, no animals, no text, no fire. ")
REDESSINER = ("Redraw exactly the reference picture as extremely detailed fine pixel art: same composition, same position "
              "of every shape, same colours and light, same framing edge to edge; add fine texture and small details at "
              "one-pixel scale. Fill the whole canvas, no border. No people, no fire, no text. ")

DECORS = {
    "grotte": "Inside a vast prehistoric cave: rough limestone wall with ochre and charcoal cave paintings of horses, bison, mammoths and hand stencils, hanging stalactites, stalagmites, log pile, bones, warm glow in the middle, deep black edges.",
    "bouche": "View from inside a dark cave through its wide mouth: black jagged rock frame with hanging roots and stalactites, dark cave floor in the foreground, outside a luminous dawn sky and snowy mountains.",
    "monde": "Dawn over an immense wild prehistoric valley: on the left a tall mossy limestone cliff with a dark cave entrance at its foot, a winding river through green hills with scattered oaks and pines, no palm trees, snowy mountains, pink and gold sky, grass and ferns in the foreground.",
    "mains": "Prehistoric cave wall seen close: dozens of hand stencils in red ochre, black and white, painted horses, bison, deer and mammoths, engraved rough limestone, cracks, dim light.",
    "toundra": "Ice age steppe under a pale cold sky: snowy plains with dry grass tufts and frozen streams, great glacier and blue snowy mountains in the distance, wind-blown snow.",
    "cite": "Ancient Mesopotamian city at golden hour: great stepped ziggurat, mud-brick houses, city walls with crenels and a blue-glazed gate, palm trees, a wide river with reed boats, warm dusty light.",
    "champs": "Medieval countryside at harvest: golden wheat field in the whole foreground, small village with stone church and thatched cottages on the left, hedges and patchwork fields, blue hills, big luminous clouds and low sun.",
    "armee": "The Grande Armee of 1806 marching into Prussia, seen from behind: immense endless dense columns of infantry in dark blue greatcoats, white crossed belts, black shakos and knapsacks, a forest of thin bayonets and a few tattered French tricolour flags, filling a vast muddy plain all the way to the horizon; empty straight dirt road in the middle; far away a small dark village with a church spire; colossal black storm clouds with one pale break of light on the horizon. Crushing scale, dread.",
    "batterie": "Battle of Jena 1806, on a ridge: a long battery of big French field cannons on tall spoked wheels, dark blue uniformed gunners beside them, all barrels pointing right across the valley, seen in three-quarter view from the left foreground into the distance; on the right the dense endless lines of the Prussian infantry in dark blue coats with black and white flags, standing in the valley down to the horizon; churned earth, craters, smouldering village far away with thin grey smoke, colossal dark storm clouds. The guns are silent: no muzzle flash, no explosion, no flames.",
    "apres": "The battlefield of 1806 after the battle, dusk, silent and devastated, nobody: broken cannon with a big spoked wheel in the left foreground, torn tricolour flag planted in churned mud, large craters with still water reflecting the pale sky, abandoned drum and black hats, smashed ammunition cart, bare burnt trees, thin grey smoke columns on the horizon, a few crows on the ground, heavy black clouds with pale light.",
    "usines": "Industrial revolution at dusk: brick factories with tall chimneys, glowing windows, iron bridge, gasometer, coal heaps, sooty red-brown sky, railway track running straight across the foreground.",
    "ville": "Futuristic megacity at night: dense glittering skyscrapers with thousands of lit windows, cyan and magenta neon signs, elevated bridges, deep blue haze, wide straight avenue across the bottom.",
    "envol": "Rocket launch site at night: empty concrete launch pad in the centre, no rocket on it, with a tall steel gantry tower on one side, floodlights, fuel tanks, low control buildings, sea and starry deep blue sky.",
    "colonie": "Human colony on another planet: glass domes with gardens and small lit towers inside, solar panels, blue rocky mountains, immense ringed gas giant and small moons in a starry sky.",
    "camp_soir": "Prehistoric tribe camp in a forest clearing at dusk: huts of mammoth bones and hides on the left, thatched round huts on the right and a hide tent behind, wood pile, drying racks, trodden earth in the centre left empty, dark big trees framing, green plain, snowy mountains, pink and violet sky, ferns in the foreground.",
    "village": "The same clearing centuries later on a clear morning, a Neolithic farming village: thatched wattle and daub houses, fences, small fields, wooden granary, well, trodden earth in the centre left empty, big trees framing, snowy mountains, soft pink morning sky.",
    "cite_jour": "The same place millennia later in golden light, a proud ancient walled city of early antiquity: low flat-roofed whitewashed stone houses with awnings and clay jars, no timber framing, temple with columns, stepped tower, high walls and gate, paved square in the centre left empty, snowy mountains, bright sky with golden clouds.",
}
# nom : (décor de départ, ce qui change)
VARIANTES = {
    "vision": ("monde", "Same place in the middle of the night: deep blue moonless light, black silhouettes with cold blue rims, sky filled with stars and the milky way."),
    "clairiere_aube": ("camp_soir", "Same clearing but completely wild and empty: remove every hut, tent, rack and wood pile, only grass, trodden earth, trees and ferns. Early dawn, soft pink and gold sky."),
    "camp_nuit": ("camp_soir", "Same camp in the middle of the night: deep blue night light, sky filled with stars and the milky way, warm orange-brown glow on the huts facing the centre."),
}

# moitié à reprendre d'après references/<moitié>_retouche.png, où l'on a effacé à la main ce qui n'allait pas
RETOUCHES = {
    # un aqueduc romain bordait la cité de Mésopotamie (relevé par le critique du 22/12)
    "cite_1": "Right part of an ancient Mesopotamian city at golden hour, around 2000 BC. Keep the sky, the houses on the "
              "left, the distant ziggurat, the river and the boats. Finish the flat empty areas: behind the wall a wide hazy "
              "plain with date palm groves, irrigation canals shining in the sun, barley fields and small mud-brick villages, "
              "low distant hills under the glowing sky. The crenellated mud-brick city wall continues to the right along "
              "the river with plain square towers and only ONE blue-glazed gate, at the left. No aqueduct, no bridge, no big arches, no columns.",
}


def enc(im):
    b = io.BytesIO()
    im.save(b, "PNG")
    return {"type": "base64", "base64": base64.b64encode(b.getvalue()).decode(), "format": "png"}


def brut(nom):
    return os.path.join(BRUTS, nom + ".png")


def demander(nom, texte, taille, ref, usage, voisine=None):
    if os.path.exists(brut(nom)):
        return
    corps = {"description": texte, "image_size": {"width": taille[0], "height": taille[1]}, "no_background": False}
    if ref is not None:
        corps["reference_images"] = [{"image": enc(ref), "size": {"width": ref.width, "height": ref.height},
                                      "usage_description": usage}]
        if voisine and os.path.exists(brut(voisine)):      # l'autre moitié, déjà faite : même ciel, même lumière
            v = Image.open(brut(voisine))
            corps["reference_images"].append({"image": enc(v), "size": {"width": v.width, "height": v.height},
                "usage_description": "The other half of the same panorama, already finished: match its sky, colours and "
                                     "light exactly so both halves join without a seam. Do not copy its objects"})
    try:
        j = pl.attendre_tache(pl.post("/generate-image-v2", corps)["background_job_id"])
        i = j["last_response"]["images"][0]
        d = base64.b64decode(i["base64"].split(",")[-1])
        try:
            im = Image.open(io.BytesIO(d))
        except Exception:
            im = Image.frombytes("RGBA", (i["width"], len(d) // 4 // i["width"]), d)
        im.convert("RGB").save(brut(nom))
        print("ok", nom, im.size, flush=True)
    except Exception as e:
        print("ÉCHEC", nom, str(e)[:300], flush=True)


# décors où la foule est peinte dans l'image, et non posée dessus
PEUPLES = ("armee", "batterie", "apres")


def pour(nom, texte):
    if nom not in PEUPLES:
        return texte
    return texte.replace("no people, no animals, no text, no fire. ", "epic and ominous, no gore, no blood, no text. ").replace(
        "No people, no fire, no text. ", "Every soldier small and precise. No gore, no blood, no text. ")


def ensemble(nom):
    r = Image.open(os.path.join(ANCIENS, nom + ".png")).convert("RGB")
    demander(nom + "_ens", pour(nom, STYLE) + DECORS[nom], (688, 284), r.resize((688, 284), Image.LANCZOS),
             "Keep this composition and the place of things, redraw everything with far richer detail and better light")


def moitie(nom):
    if nom in VARIANTES:
        base, texte = VARIANTES[nom]
        for i in (0, 1):
            demander(f"{nom}_{i}", texte + " Highly detailed fine pixel art, exactly the same framing, same position of "
                     "ground, trees, cliffs and mountains as the reference. Fill the whole canvas edge to edge, no border. No people, no fire, no text.",
                     (T, H), Image.open(brut(f"{base}_{i}")), "The same place: keep framing and positions", f"{nom}_{1 - i}")
        return
    im = Image.open(brut(nom + "_ens")).resize((L, H), Image.LANCZOS)
    for i in (0, 1):
        demander(f"{nom}_{i}", pour(nom, REDESSINER) + DECORS[nom], (T, H), im.crop((i * PAS, 0, i * PAS + T, H)),
                 "The exact picture to redraw, identical composition and framing",
                 None if nom in PEUPLES else f"{nom}_{1 - i}")      # sinon la foule de l'autre moitié est recopiée


def retouche(nom):
    """Refait une moitié ; l'ancienne est à effacer d'abord (elle n'est jamais remplacée en silence)."""
    demander(nom, STYLE + RETOUCHES[nom] + " Fill the whole canvas edge to edge, no border.", (T, H),
             Image.open(os.path.join(ANCIENS, nom + "_retouche.png")).convert("RGB"),
             "The picture to finish: keep framing, sky, light and everything already painted; paint the flat areas")


def coudre(nom):
    """Chemin de moindre écart de haut en bas dans la bande commune (48 px)."""
    import numpy as np
    a, b = (np.asarray(Image.open(brut(f"{nom}_{i}"))).astype(int) for i in (0, 1))
    r = T - PAS
    # l'écart de teinte entre les deux moitiés, réparti en douceur de part et d'autre de la couture
    d = (a[:, PAS:] - b[:, :r]).mean(1)
    k = np.ones(61) / 61
    d = np.stack([np.convolve(np.pad(d[:, i], 30, mode="edge"), k, "valid") for i in range(3)], 1)[:, None] / 2
    p = np.clip(np.arange(T) / 300 - 0.75, 0, 1)[None, :, None]
    a = np.clip(a - d * p, 0, 255).astype(int)
    b = np.clip(b + d * p[:, ::-1], 0, 255).astype(int)
    e = ((a[:, PAS:] - b[:, :r]) ** 2).sum(2).astype(float)
    c = e.copy()
    for y in range(1, H):
        g = np.pad(c[y - 1], 1, constant_values=1e18)
        c[y] += np.minimum(np.minimum(g[:-2], g[1:-1]), g[2:])
    x = int(c[-1].argmin())
    out = np.zeros((H, L, 3), "uint8")
    for y in range(H - 1, -1, -1):
        out[y, :PAS + x] = a[y, :PAS + x]
        out[y, PAS + x:] = b[y, x:]
        if y:
            v = range(max(0, x - 1), min(r, x + 2))
            x = min(v, key=lambda k: c[y - 1, k])
    Image.fromarray(out).save(brut(nom))
    print("cousu", nom, "écart moyen", round((e.min(1) ** .5).mean(), 1))


if __name__ == "__main__":
    os.makedirs(BRUTS, exist_ok=True)
    f = {"ensemble": ensemble, "moitie": moitie, "coudre": coudre, "retouche": retouche}[sys.argv[1]]
    avant = pl.solde()
    fils = [threading.Thread(target=f, args=(n,)) for n in sys.argv[2:]]
    [t.start() for t in fils]
    [t.join() for t in fils]
    if sys.argv[1] != "coudre":
        pl.noter(f"cinématique, {sys.argv[1]} : {' '.join(sys.argv[2:])} (solde partagé avec un autre fil)", avant, pl.solde())
    print("solde", pl.solde())
