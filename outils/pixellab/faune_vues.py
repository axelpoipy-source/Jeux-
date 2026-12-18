"""Lot 4 bis : les bêtes de face et de dos (marche et fuite vers le sud et le nord) pour les 17 bêtes
de faune_pl.py. Le repos de face/dos est l'image de rotation du personnage (immobile).
Usage : python3 faune_vues.py animer | recuperer   (puis integrer_faune.py)
"""
import io, json, os, sys, zipfile
import pl
import faune_pl as fp

VUES = ["south", "north"]


def animer():
    s = fp._s()
    for b, v in s.items():
        if v.get("vues"):
            continue
        v["vues"] = {}
        for nom, opts in fp.ANIMS:
            if nom == "idle":
                continue
            corps = {"character_id": v["perso"], "mode": "v3", "directions": VUES, "animation_name": nom}
            corps.update(opts)
            r = pl.post("/characters/animations", corps)
            v["vues"][nom] = r.get("background_job_ids")
            fp._g(s)
            print(b, nom, r.get("status"), flush=True)


def recuperer():
    """Attend les tâches puis réexporte chaque bête (le zip contient toutes ses animations)."""
    s = fp._s()
    for b, v in s.items():
        for jobs in v.get("vues", {}).values():
            for j in jobs or []:
                pl.attendre_tache(j)
        z = zipfile.ZipFile(io.BytesIO(pl.get(f"/characters/{v['perso']}/zip", brut=True)))
        z.extractall(os.path.join(pl.ICI, "bruts", "faune", b))
        print(b, len(z.namelist()), flush=True)


if __name__ == "__main__":
    {"animer": animer, "recuperer": recuperer}[sys.argv[1]]()
