"""Taches de sol (« nappes » de la carte) en tuiles de Wang PixelLab (create-tileset standard, 1 génération
chacune) : deux variantes d'un même sol qui se raccordent toujours. Sortie : sols/nappes/<nappe>.png.
Puis python3 outils/pixellab/nappes_pixellab.py. Usage : python3 nappes_demandes.py [nappe...]"""
import os, sys
import pl
import sols_demandes as sd

NAPPES = {
    "herbe_grasse": ("lush thick dark green grass", "lush thick grass with clover leaves, a bit lighter green"),
    "prairie_fleurie": ("green meadow grass dotted with small white and yellow wildflowers", "meadow grass with small blue and pink wildflowers"),
    "terre_nue": ("bare brown earth with small crumbs and roots", "bare dry brown soil with a few pebbles"),
    "litiere": ("forest leaf litter: fallen brown oak and beech leaves on dark soil", "leaf litter with twigs and a few acorns"),
    "mousse": ("soft dense green moss carpet", "green moss with small star moss tufts and a few dead needles"),
    "aiguilles": ("carpet of fallen brown pine needles", "pine needles with small cones and bits of bark"),
    "herbe_seche": ("dry straw-yellow grass", "dry yellow grass with bare dusty soil between tufts"),
    "terre_craquelee": ("dry cracked pale earth, polygonal mud cracks", "cracked dry clay with dust"),
    "sable_mouille": ("wet darker sand, smooth", "wet sand with small ripples and tiny shells"),
    "galets": ("rounded grey and beige river pebbles packed together", "river pebbles of various sizes with sand between"),
    "lichen": ("grey-green and pale yellow lichen crusts on stony ground", "lichen patches with small grey stones"),
    "eboulis": ("loose grey angular scree stones", "grey scree with gravel and a few larger stones"),
    "vase": ("dark wet mud, glossy", "dark mud with small puddles and bubbles"),
    "roseliere": ("dense green and tan reed bed seen from above", "reeds with a little dark water showing between stems"),
    "neige_tassee": ("packed trampled snow, slightly grey", "packed snow with footprints and small icy patches"),
    "herbier": ("underwater sea grass meadow, long green blades in shallow water", "sea grass with sandy gaps in shallow water"),
}

if __name__ == "__main__":
    sd.ICI = os.path.join(pl.ICI, "sols", "nappes")
    voulus = sys.argv[1:] or list(NAPPES)
    sd.SOLS.update(NAPPES)
    av = pl.solde()
    jobs = []
    for n in voulus:
        if os.path.exists(os.path.join(sd.ICI, n + ".png")):
            continue
        jobs.append(sd.demander(n))
    for n, tid, _ in jobs:
        sd.recuperer(n, tid)
        print("ok", n, flush=True)
    pl.noter("nappes " + ",".join(voulus), av, pl.solde())
