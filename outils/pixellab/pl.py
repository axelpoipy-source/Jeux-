"""Petit client de l'API PixelLab v2 (abonnement d'Axel) avec suivi des dépenses.

La clé n'est jamais dans le code : le proxy de l'environnement l'injecte (on envoie « Bearer dummy »).
Chaque appel payant est noté dans outils/pixellab/depenses.jsonl (solde avant/après, ce qui a été fait),
pour tenir le compte dans docs/remplacement-art.md.
"""
import base64, json, os, sys, time, urllib.request, urllib.error

API = "https://api.pixellab.ai/v2"
ICI = os.path.dirname(os.path.abspath(__file__))
JOURNAL = os.path.join(ICI, "depenses.jsonl")


def _req(methode, chemin, corps=None, brut=False):
    url = chemin if chemin.startswith("http") else API + chemin
    data = json.dumps(corps).encode() if corps is not None else None
    r = urllib.request.Request(url, data=data, method=methode,
                               headers={"Authorization": "Bearer dummy", "Content-Type": "application/json"})
    for essai in range(6):
        try:
            with urllib.request.urlopen(r, timeout=300) as rep:
                b = rep.read()
                return b if brut else json.loads(b or b"{}")
        except urllib.error.HTTPError as e:
            texte = e.read().decode(errors="replace")
            if e.code in (423, 429, 502, 503, 504) and essai < 5:
                time.sleep(int(e.headers.get("Retry-After", "10") or 10))
                continue
            raise RuntimeError(f"{methode} {chemin} -> {e.code} {texte[:800]}")
        except (urllib.error.URLError, TimeoutError) as e:
            if essai < 5:
                time.sleep(5)
                continue
            raise


def get(chemin, brut=False):
    return _req("GET", chemin, brut=brut)


def post(chemin, corps):
    return _req("POST", chemin, corps)


def solde():
    return float(get("/balance")["subscription"]["generations"])


def noter(quoi, avant, apres, extra=None):
    with open(JOURNAL, "a") as f:
        f.write(json.dumps({"date": time.strftime("%Y-%m-%d %H:%M"), "quoi": quoi, "cout": round(avant - apres, 2),
                            "solde": apres, **(extra or {})}, ensure_ascii=False) + "\n")


def attendre_tache(job_id, pause=8, limite=1200):
    t0 = time.time()
    while time.time() - t0 < limite:
        j = get(f"/background-jobs/{job_id}")
        st = j.get("status")
        if st in ("completed", "failed", "cancelled", "error"):
            return j
        time.sleep(pause)
    raise TimeoutError(job_id)


def b64(chemin):
    return {"type": "base64", "base64": base64.b64encode(open(chemin, "rb").read()).decode()}


def telecharger(url, dest):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    if url.startswith("data:"):
        open(dest, "wb").write(base64.b64decode(url.split(",", 1)[1]))
    else:
        req = urllib.request.Request(url, headers={"Authorization": "Bearer dummy"} if "pixellab" in url else {})
        open(dest, "wb").write(urllib.request.urlopen(req, timeout=300).read())
    return dest


if __name__ == "__main__":
    print(solde())
