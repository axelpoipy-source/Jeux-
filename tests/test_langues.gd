extends SceneTree
## Vérifie les langues du jeu (scripts/langue.gd, data/langues/) : aucun texte sans traduction, les mêmes
## trous (%s, {nom}) qu'en français, une fiche par savoir, des signes que la police et le calendrier savent
## écrire, et le passage d'une langue à l'autre.
## Usage : godot --headless --path . -s tests/test_langues.gd   (demande python3)

const AUTRES := ["en", "de", "zh", "ja"]

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func trous(texte: String) -> PackedStringArray:
	var r := RegEx.create_from_string("%%|%[.\\d]*[a-z]|\\{(?!e\\})\\w+\\}")
	var res := PackedStringArray()
	for m in r.search_all(texte):
		res.append(m.get_string())
	return res


func _initialize() -> void:
	var D: Node = root.get_node("Donnees")
	await process_frame
	var sortie: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://outils/langues.py")], sortie, true)
	verifier(code == 0, "chaque texte du jeu est traduit (outils/langues.py) : " + str(sortie[0]).strip_edges().replace("\n", " ; "))

	var fiches := {}
	for f in DirAccess.get_files_at("res://data/fiches"):
		if f.ends_with(".md"):
			fiches[f] = true
	var police := load("res://assets/ui/police/nunito_gras.woff2") as FontFile
	for l in AUTRES:
		Langue.prendre(l)
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/langues/%s.json" % l))
		var faux := []
		var tout := ""
		for partie in ["textes", "propres"]:
			for fr in d[partie]:
				tout += str(d[partie][fr])
				if str(d[partie][fr]).strip_edges() == "" or trous(fr) != trous(d[partie][fr]):
					faux.append(fr)
		verifier(faux.is_empty(), "%s : mêmes trous qu'en français %s" % [l, faux.slice(0, 5)])
		var sans := []
		for f in fiches:
			var chemin := "res://data/langues/%s/fiches/%s" % [l, f]
			if FileAccess.file_exists(chemin):
				tout += FileAccess.get_file_as_string(chemin)
			else:
				sans.append(f)
		verifier(not fiches.is_empty() and sans.is_empty(), "%s : %d fiches de savoir %s" % [l, fiches.size(), sans.slice(0, 5)])
		var vus := {}
		var absents := ""
		for i in tout.length():
			var c := tout.unicode_at(i)
			if c <= 32 or c == 0xA0 or c == 0x3000 or vus.has(c):
				continue
			vus[c] = true
			var la := police.has_char(c)
			for s in police.fallbacks:
				la = la or s.has_char(c)
			if not la:
				absents += tout[i]
		verifier(absents == "", "%s : la police sait tout écrire %s" % [l, absents])
		Langue.imposee = l
		D.charger()
		verifier(D.erreurs.is_empty(), "%s : les données se chargent %s" % [l, D.erreurs.slice(0, 3)])
		var brutes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/mises_a_jour.json"))["mises_a_jour"]
		var restees := []
		for i in brutes.size():        # toutes les nouveautés, dans la langue du joueur (Axel, 29/12 : « tout traduire »)
			for k in brutes[i]["notes"].size():
				if i >= D.mises_a_jour.size() or D.mises_a_jour[i]["notes"][k]["texte"] == brutes[i]["notes"][k]["texte"]:
					restees.append(brutes[i]["notes"][k]["texte"])
		verifier(restees.is_empty(), "%s : %d nouveautés, aucune en français %s" % [l, brutes.size(), restees.slice(0, 3)])
		verifier(ResourceLoader.exists("res://assets/cinematique/logo_%s.png" % l), "%s : le logo est traduit" % l)
		var phrases: Array = D.cinematique["lignes"].map(func(x): return x["id"])
		var muettes: Array = phrases.filter(func(x): return not D.cinematique_voix["langues"].get(l, {}).has(x) or not ResourceLoader.exists("res://assets/audio/voix/%s/%s.ogg" % [l, x]))
		verifier(muettes.is_empty(), "%s : le conteur parle cette langue %s" % [l, muettes])
		var cal: Dictionary = load("res://scripts/calendrier.gd")._conf()
		var illisibles := []
		for m in cal["mois"]:
			for c in str(m["court"]) + str(cal["annee"]) % 12:
				if c != " " and not str(cal["alphabet"]).contains(c):
					illisibles.append(c)
		verifier(illisibles.is_empty(), "%s : le calendrier a tous ses signes %s" % [l, illisibles])
	var courtes := []
	for age in ["", "antiquite/", "fer/", "classique/", "medieval/", "industriel/", "moderne/", "futur/"]:
		for forme in D.saisons["calendrier"]["formes"].values():
			var chemin: String = "res://assets/ui/" + age + str(forme["signes"]["image"]).get_file()
			if load(chemin).get_width() < int(forme["signes"]["case"][0]) * str(D.saisons["calendrier"]["alphabet"]).length():
				courtes.append(chemin)
	verifier(courtes.is_empty(), "chaque âge a tous les signes du calendrier %s" % [courtes])
	Langue.imposee = ""
	Langue.prendre("fr")
	D.charger()
	verifier(Langue.t("Retour") == "Retour" and Langue.n(1.5, "%d décret", "%d décrets") == "1 décret", "retour au français")
	Langue.prendre("en")
	verifier(Langue.n(0, "%d décret", "%d décrets") == "0 decrees", "le pluriel suit la langue")
	Langue.prendre("fr")
	print("LANGUES : %s" % ("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs))
	quit(1 if echecs else 0)
