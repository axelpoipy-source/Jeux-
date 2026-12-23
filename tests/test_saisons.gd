extends SceneTree
## Vérifie les saisons : succession printemps, été, automne, hiver ; froid ajouté en hiver ;
## fruits seulement aux saisons de récolte.
## Usage : godot --headless --path . -s tests/test_saisons.gd

var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	var D = root.get_node("Donnees")
	await process_frame
	E.nouvelle_partie(7)
	E.en_cours = false
	var jour := float(E._tribu()["duree_jour_s"])
	var duree := jour * float(D.saisons["duree_jours"])
	var ids := []
	for k in 4:
		E.temps_jeu = duree * k + 1.0
		ids.append(E.saison()["id"])
	verifier(ids == ["ete", "automne", "hiver", "printemps"], "la partie commence en été, puis les saisons se suivent : %s" % [ids])
	E.temps_jeu = duree * 4 + 1.0
	verifier(E.saison()["id"] == "ete", "l'année recommence")
	E.temps_jeu = duree * 2 + 1.0
	verifier(int(E.saison()["climat"].get("froid", 0)) > 0, "l'hiver apporte le froid")
	# le cadran : l'aiguille fait un tour par an et désigne toujours la saison en cours
	var liste: Array = D.saisons["saisons"]
	var juste := true
	var avance := true
	var avant := -1.0
	for k in 48:
		E.temps_jeu = jour * (float(k) + 0.5)
		juste = juste and liste[int(E.avancement_annee() * liste.size())]["id"] == E.saison()["id"]
		var pas: float = fposmod(E.avancement_annee() - avant, 1.0)
		avance = avance and (k == 0 or absf(pas - 1.0 / 48.0) < 0.0001)
		avant = E.avancement_annee()
	verifier(juste, "l'aiguille du cadran désigne la saison en cours, les 48 jours de l'année")
	verifier(avance, "l'aiguille avance du même pas chaque jour")
	E.temps_jeu = jour * 0.5
	verifier(E.saison_suivante()["id"] == "automne" and E.saison_suivante()["dans_jours"] == 12, "au premier jour d'été, l'automne vient dans 12 jours")
	E.temps_jeu = jour * 11.5
	verifier(E.saison_suivante()["dans_jours"] == 1, "au dernier jour d'été, l'automne est pour demain")
	_calendrier(D, jour)
	_cercle(D, jour)
	E.temps_jeu = duree * 2 + 1.0
	var pommier: Dictionary = {}
	for id in D.objets:
		if D.objets[id].get("espece", "") == "pommier":
			pommier = D.objets[id]
	verifier(not pommier.is_empty() and not ("hiver" in pommier["saisons_recolte"]), "pas de pommes en hiver")
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)


## Le calendrier : la date suit les saisons, sans trou ni jour en double, et tient dans ses fenêtres.
func _calendrier(D: Node, jour: float) -> void:
	var conf: Dictionary = D.saisons["calendrier"]
	E.temps_jeu = 1.0
	verifier(E.date() == {"jour": 1, "mois": 5, "annee": 1}, "la partie commence le 1er juin de l'an 1 : %s" % [E.date()])
	var suite := true
	var saisons := {}
	var avant: Dictionary = E.date()
	for k in range(1, 200):
		E.temps_jeu = jour * (float(k) + 0.5)
		var d: Dictionary = E.date()
		if d["jour"] == avant["jour"] + 1:
			suite = suite and d["mois"] == avant["mois"] and d["annee"] == avant["annee"]
		else:
			suite = suite and d["jour"] == 1 and avant["jour"] == 4 and d["mois"] == (avant["mois"] + 1) % 12 \
				and d["annee"] == avant["annee"] + int(d["mois"] == 0)
		if not saisons.has(d["mois"]):
			saisons[d["mois"]] = {}
		saisons[d["mois"]][E.saison()["id"]] = true
		avant = d
	verifier(suite, "200 journées : mois de 4 jours, l'année change en janvier")
	verifier(saisons.size() == 12 and saisons.values().all(func(s): return s.size() == 1)
		and saisons[0].has("hiver") and saisons[2].has("printemps") and saisons[8].has("automne"),
		"chaque mois tient dans une seule saison, à sa vraie place")
	var cal = load("res://scripts/calendrier.gd")
	var tient := true
	var connus := true
	for forme in conf["formes"].values():
		var signes: Dictionary = forme["signes"]
		for c in ["jour", "mois", "annee"]:
			var mots: Array = {"jour": ["1", "2", "3", "4"], "mois": conf["mois"].map(func(m): return m["court"]), "annee": ["AN 88", "8888"]}[c]
			for mot in mots:
				for lettre in mot:
					connus = connus and (lettre == " " or lettre in str(conf["alphabet"]))
				tient = tient and cal.large_mot(mot, signes) <= float(forme[c][2]) * 2.0
	verifier(connus, "chaque lettre du calendrier a son signe tracé à la main")
	verifier(tient, "chaque mois et chaque année tiennent dans leur creux")


## Le cercle du cadran, à tous les âges : bleu profond exactement quand il fait nuit.
func _cercle(D: Node, jour: float) -> void:
	var bleus := []
	for n in ["nuit_bleue_1", "nuit_bleue_2", "nuit_bleue_3"]:
		bleus.append(D.couleur(n).to_html(false))
	for age in ["", "antiquite/", "fer/", "classique/", "medieval/"]:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/%scadran_saisons.png" % age))
		var juste := true
		for k in 100:
			var h := (k + 0.5) / 100.0
			if absf(h - 0.72) < 0.012 or absf(h - 0.97) < 0.012:
				continue                       # au bord, un pixel est à cheval
			E.temps_jeu = jour * h
			var a := h * TAU - PI / 2.0
			var p := Vector2(23.5, 23.5) + Vector2(sin(a), -cos(a)) * 18.4
			juste = juste and (img.get_pixelv(Vector2i(p.round())).to_html(false) in bleus) == E.est_nuit()
		verifier(juste, "cercle du cadran (%s) : bleu la nuit, matière de l'âge le jour" % (age if age else "préhistoire"))
