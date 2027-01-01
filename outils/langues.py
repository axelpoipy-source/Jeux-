#!/usr/bin/env python3
"""Textes du jeu à traduire (scripts/langue.gd), en français dans data/ et dans le code.

  python3 outils/langues.py                    ce qui manque dans chaque langue, et les phrases du code oubliées
  python3 outils/langues.py extraire F.json    écrit les textes qui manquent quelque part : {texte: où}
  python3 outils/langues.py ajouter F.tsv      range des traductions : français, en, de, zh, ja, séparés par une
                                               tabulation (\\n pour un saut de ligne) ; le texte vide est sauté
  python3 outils/langues.py nettoyer           retire des tables ce qui n'est plus dans le jeu
  python3 outils/langues.py police DOSSIER     refait les polices chinoise et japonaise, réduites aux signes
                                               du jeu (DOSSIER/sc et DOSSIER/jp : paquets npm @fontsource/noto-sans-sc
                                               et -jp décompressés ; demande fonttools et brotli)

Une notice (« note », « _doc ») n'est pas un texte du jeu. Ce qui ressemble à une phrase sans en être une est
écarté par IGNORES. Vérifié par tests/test_langues.gd.
"""
import glob
import json
import os
import re
import sys

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LANGUES = ["en", "de", "zh", "ja"]
TECHNIQUES = ["bus", "id", "sprite", "touches", "touches_3d"]
NOMS = ["nom", "verbes", "nom_petit", "nom_sauvage", "gouvernement", "bonnes", "mots", "voir", "complements", "debuts", "fins", "auto"]
SANS_TEXTE = ["emprises.json", "symboles.json", "pont_pieces.json", "marine_planches.json", "marine_naufrages.json",
              "trains_planches.json", "montures.json", "coiffes.json", "sons.json", "mises_a_jour.json",
              "cinematique_voix.json"]
IGNORES = json.load(open(os.path.join(RACINE, "outils/langues_ignores.json"), encoding="utf-8"))


def lire(chemin):
    return json.load(open(os.path.join(RACINE, chemin), encoding="utf-8"))


def se_lit(s):
    return bool(re.search(r"[ %{A-Z]|[^\x00-\x7f]", s))


def textes():
    """{texte: où il est}, dans l'ordre du jeu."""
    res = {}

    def voir(d, cle, parent, ou):
        if isinstance(d, dict):
            for k, v in d.items():
                if k in TECHNIQUES or k.startswith("_") or "note" in k or k in IGNORES["cles"]:
                    continue
                voir(v, k, cle, ou + "/" + k)
        elif isinstance(d, list):
            for v in d:
                voir(v, cle, parent, ou)
        elif isinstance(d, str):
            if not re.search(r"[A-Za-zÀ-ÿ]", re.sub(r"%[.\d]*[a-z]", "", d)) or d in IGNORES["textes"]:
                return
            if re.search(r"\.(png|ogg|json|md|gd)\b", d) or re.fullmatch(r"[a-z0-9_/]+/[a-z0-9_/%]*", d):
                return
            if se_lit(d) or cle in NOMS or parent in NOMS:
                res.setdefault(d, ou)

    for f in sorted(glob.glob(os.path.join(RACINE, "data/**/*.json"), recursive=True)):
        if os.path.basename(f) in SANS_TEXTE or "/langues/" in f:
            continue
        voir(json.load(open(f, encoding="utf-8")), "", "", os.path.relpath(f, os.path.join(RACINE, "data"))[:-5])
    for m in lire("data/mises_a_jour.json")["mises_a_jour"]:          # les nouveautés, anciennes comprises (Axel, 29/12)
        for x in [m["date"]] + [n["texte"] for n in m["notes"]]:
            res.setdefault(x, "mises_a_jour/" + m["id"])
    for x in lire("data/pistes.json")["lieux"].values():
        res.setdefault(x, "pistes/lieux")
    for f in sorted(glob.glob(os.path.join(RACINE, "scripts/*.gd"))):
        for ligne in open(f, encoding="utf-8"):
            if "Langue." not in ligne or ligne.strip().startswith("#"):
                continue
            for appel in re.finditer(r"Langue\.(t|n)\((?=(.*))", ligne):
                reste = appel.group(2)
                n = 2 if appel.group(1) == "n" else 1
                if n == 1:
                    dedans = re.match(r'("(?:[^"\\]|\\.)*")(?: if .*? else ("(?:[^"\\]|\\.)*"))?\)', reste)
                    lus = [x for x in dedans.groups() if x] if dedans else []
                    if not lus and '"' in reste.split(")")[0]:
                        print("appel mal lu, %s : %s" % (os.path.basename(f), ligne.strip()), file=sys.stderr)
                else:
                    lus = re.search(r'("(?:[^"\\]|\\.)*"), ("(?:[^"\\]|\\.)*")', reste).groups()
                for x in lus:
                    res.setdefault(json.loads(x), "code/" + os.path.basename(f))
    return res


def oublis():
    """Phrases du code qui s'affichent sans passer par Langue.t (boutons, tuiles, titres, bulles)."""
    res = []
    montre = re.compile(r"\.text = |tooltip_text = |\b(?:_tuile|_signet|_titre|_ligne|_encre|_bouton\w*|_creer|_libelle|_mot|_ecrire|dire|prevenir|expliquer)\(")
    for f in sorted(glob.glob(os.path.join(RACINE, "scripts/*.gd"))):
        for n, ligne in enumerate(open(f, encoding="utf-8"), 1):
            if ligne.strip().startswith(("#", "func ", "static func ")) or not montre.search(ligne):
                continue
            ligne = re.sub(r'\.name = "\w+"|_bouton\w*\(\w+, "\w+"(?=, (?:"ui/|Donnees))', "", ligne)      # des noms de nœuds
            nu = re.sub(r'Langue\.\w+\([^"()]*(?:"(?:[^"\\]|\\.)*"(?:, )?)+', "", ligne.split("  #")[0])
            for x in re.findall(r'"((?:[^"\\]|\\.)*)"', nu):
                lu = re.sub(r"%[.\d]*[a-z]|\[[^\]]*\]|\\\w", "", x)
                if re.search(r"[A-ZÀ-Ý][a-zà-ÿ]{2}|[a-zà-ÿ]{2} [a-zà-ÿ]{2}|[àâéèêîôûç]", lu) and not re.search(r"\.(png|json|gd)|/", x):
                    res.append("%s:%d « %s »" % (os.path.basename(f), n, x))
    return res


def table(langue):
    chemin = os.path.join(RACINE, "data/langues/%s.json" % langue)
    if not os.path.exists(chemin):
        return {"textes": {}, "propres": {}}
    return json.load(open(chemin, encoding="utf-8"))


def ecrire(langue, t):
    os.makedirs(os.path.join(RACINE, "data/langues"), exist_ok=True)
    with open(os.path.join(RACINE, "data/langues/%s.json" % langue), "w", encoding="utf-8") as f:
        json.dump(t, f, ensure_ascii=False, indent=0)
        f.write("\n")


def trous(s):
    """Ce que le code remplit dans une phrase : %s, %d, {hote}… dans l'ordre."""
    return re.findall(r"%%|%[.\d]*[a-z]|\{(?!e\})\w+\}", s)


def manquants():
    t = textes()
    connus = {l: table(l)["textes"] for l in LANGUES}
    return {l: [x for x in t if x not in connus[l]] for l in LANGUES}


def ajouter(fichier):
    tables = {l: table(l) for l in LANGUES}
    faux = 0
    for i, ligne in enumerate(open(fichier, encoding="utf-8"), 1):
        ligne = ligne.rstrip("\n")
        if not ligne:
            continue
        cols = [c.replace("\\n", "\n") for c in ligne.split("\t")]
        if len(cols) != 5:
            print("ligne %d : %d colonnes" % (i, len(cols)), ligne[:80])
            faux += 1
            continue
        for l, mot in zip(LANGUES, cols[1:]):
            if not mot:
                continue
            if trous(mot) != trous(cols[0]):
                print("ligne %d, %s : trous différents" % (i, l), repr(cols[0]), repr(mot))
                faux += 1
                continue
            if "|" in cols[0]:
                tables[l]["propres"][cols[0]] = mot
            else:
                tables[l]["textes"][cols[0]] = mot
    for l in LANGUES:
        ecrire(l, tables[l])
    print("ajouté, %d à revoir" % faux)


def police(dossier):
    from fontTools import merge, subset
    from fontTools.ttLib import TTFont
    noms = {"zh": ("sc", table("zh")), "ja": ("jp", table("ja"))}
    for l, (source, t) in noms.items():
        signes = set("".join(t["textes"].values()) + "".join(t["propres"].values()))
        for f in glob.glob(os.path.join(RACINE, "data/langues/%s/fiches/*.md" % l)):
            signes |= set(open(f, encoding="utf-8").read())
        reduire(dossier, source, {c for c in signes if ord(c) > 0x2000}, l, merge, subset, TTFont)
    reduire(dossier, "jp", set("日本語中文"), "noms", merge, subset, TTFont)


def reduire(dossier, source, signes, nom, merge, subset, TTFont):
    parts = []
    reste = {ord(c) for c in signes}
    for f in sorted(glob.glob(os.path.join(dossier, source, "package/files/*-700-normal*.woff2"))):
        police = TTFont(f)
        ici = reste & set(police.getBestCmap())
        if not ici:
            continue
        reste -= ici
        o = subset.Options()
        o.layout_features = []
        o.drop_tables += ["GSUB", "GPOS", "GDEF", "vhea", "vmtx", "VORG", "BASE"]
        s = subset.Subsetter(o)
        s.populate(unicodes=ici)
        s.subset(police)
        police.flavor = None
        chemin = os.path.join(dossier, "part%d.ttf" % len(parts))
        police.save(chemin)
        parts.append(chemin)
    tout = merge.Merger().merge(parts) if len(parts) > 1 else TTFont(parts[0])
    tout.flavor = "woff2"
    sortie = os.path.join(RACINE, "assets/ui/police/noto_%s.woff2" % nom)
    tout.save(sortie)
    for p in parts:
        os.remove(p)
    print(nom, len(signes), "signes,", os.path.getsize(sortie) // 1024, "Ko ; absents :", "".join(chr(c) for c in sorted(reste)))


if __name__ == "__main__":
    quoi = sys.argv[1] if len(sys.argv) > 1 else ""
    if quoi == "extraire":
        t = textes()
        m = set().union(*manquants().values())
        json.dump({x: t[x] for x in t if x in m}, open(sys.argv[2], "w", encoding="utf-8"), ensure_ascii=False, indent=0)
        print(len(m), "textes")
    elif quoi == "ajouter":
        ajouter(sys.argv[2])
    elif quoi == "nettoyer":
        t = list(textes())
        for l in LANGUES:
            tb = table(l)
            tb["textes"] = {x: tb["textes"][x] for x in t if x in tb["textes"]}
            ecrire(l, tb)
    elif quoi == "police":
        police(sys.argv[2])
    else:
        rate = False
        for l, m in manquants().items():
            print(l, len(m), "textes manquants", m[:5])
            rate = rate or bool(m)
        for x in oublis():
            print("sans Langue.t :", x)
            rate = True
        sys.exit(rate)
