#!/usr/bin/env python3
"""Cherche des sons CC0 sur Freesound (page de recherche, filtre licence CC0) et télécharge
l'aperçu HQ des meilleurs candidats. Écrit candidats.json (source, auteur, licence)."""
import json, re, sys, os, urllib.parse, subprocess, html
UA = "Mozilla/5.0"
def get(url):
    return subprocess.run(["curl","-s","-m","40","-A",UA,url],capture_output=True).stdout.decode("utf-8","replace")
def chercher(q, dmin, dmax, n=3, tri="Downloads desc"):
    url = "https://freesound.org/search/?" + urllib.parse.urlencode({"q": q, "f": 'license:"Creative Commons 0"', "s": tri})
    s = get(url)
    res = []
    for m in re.finditer(r'<div\s+class="bw-player"(.*?)tabindex', s, re.S):
        b = m.group(1)
        a = dict(re.findall(r'data-([a-z0-9-]+)="([^"]*)"', b))
        try: d = float(a.get("duration", 0))
        except: continue
        r = re.search(r'Average rating of ([0-9.]+)', s[m.end():m.end()+3000])
        note = float(r.group(1)) if r else 0
        if not (dmin <= d <= dmax): continue
        res.append({"id": a["sound-id"], "auteur": a["username"], "titre": html.unescape(a["title"]), "duree": d,
                    "telechargements": int(a.get("num-downloads", 0)), "note": note,
                    "mp3": a["mp3"].replace("-lq.mp3", "-hq.mp3"),
                    "page": f"https://freesound.org/people/{a['username']}/sounds/{a['sound-id']}/",
                    "licence": "CC0 1.0", "requete": q})
    EXCLU = ["urban", "city", "cartoon", "theremin", "werewolf", "ghost", "scary", "gas", "stove", "chair", "fantasy",
             "sword", "baby", "toddler", "door", "desk", "railway", "traffic", "car ", "road", "interior", "village",
             "rooster", "dog", "cat", "synth", "funny", "horror", "game sfx", "laser", "monster", "zombie", "boot",
             "metal", "glass", "plastic", "kitchen", "fountain", "squeak", "match", "lighter", "knuckle", "crack bone"]
    res = [r for r in res if (r["note"] == 0 or r["note"] >= 3.5) and not any(e in r["titre"].lower() for e in EXCLU)]
    return res[:n]
if __name__ == "__main__":
    plan = json.load(open(sys.argv[1]))
    sortie = sys.argv[2]
    os.makedirs(sortie, exist_ok=True)
    tout = json.load(open(os.path.join(sortie, "candidats.json"))) if os.path.exists(os.path.join(sortie, "candidats.json")) else {}
    for slot, (q, dmin, dmax, n) in plan.items():
        if slot in tout and tout[slot]: continue
        c = chercher(q, dmin, dmax, n)
        for k, x in enumerate(c):
            f = os.path.join(sortie, f"{slot}__{x['id']}.mp3")
            if not os.path.exists(f):
                subprocess.run(["curl","-s","-m","120","-A",UA,"-o",f,x["mp3"]])
            x["fichier"] = f
        tout[slot] = c
        print(slot, [(x["titre"][:40], round(x["duree"],1), x["telechargements"]) for x in c], flush=True)
        json.dump(tout, open(os.path.join(sortie, "candidats.json"), "w"), ensure_ascii=False, indent=1)
