extends SceneTree
## Livre des ressources (demande d'Axel, 22/12 : « un petit livre avec toutes les ressources
## débloquées, et l'explication de comment l'avoir »), usages des bâtiments, points de savoir :
##  - chaque ressource du jeu dit comment on l'obtient, chaque bâtiment à quoi il sert ;
##  - une page s'ajoute quand on a la ressource en main ou qu'un savoir l'ouvre, et se sauvegarde ;
##  - toucher un ingrédient mène à sa page ; aucune page ne déborde du livre.
## Usage : godot --headless --path . -s tests/test_repertoire.gd (avec xvfb-run et sans --headless,
## mesure en plus que chaque page tient dans le livre)

var echecs := 0
var D: Node
var E: Node
var T: Node
var R


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	D = root.get_node("Donnees")
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_repertoire.json"
	E.effacer_sauvegarde()
	_jouer()


## Bas du contenu visible de la page de droite.
func _bas_de_page(l: Control) -> float:
	var haut := 0.0
	for c in l._pages[1].find_children("*", "Control", true, false):
		if c.is_visible_in_tree():
			haut = maxf(haut, c.get_global_rect().end.y - l._pages[1].global_position.y)
	return haut


func _attendre(k: int) -> void:
	for i in k:
		await process_frame


func _jouer() -> void:
	await process_frame
	R = load("res://scripts/repertoire.gd")
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await _attendre(3)
	p.nouvelle_partie(7)
	await _attendre(3)
	var hud = p.hud

	R.actualiser()
	verifier(not ("colle" in R.ressources()), "au départ, la colle de résine n'est pas au livre")
	E.ajouter({"silex": 1})
	verifier("silex" in R.neuves(), "un silex ramassé : sa page s'ajoute, à lire")
	verifier(hud._livre_point.visible, "pastille sur l'icône du livre")
	for id in ["taille_silex", "maitrise_feu", "emmanchement", "abri_branches"]:
		T.maitriser(id)
	verifier("colle" in R.ressources() and "ecorce_bouleau" in R.ressources(), "emmanchement maîtrisé : la colle et l'écorce de bouleau ont leur page")
	var f: Dictionary = R.facons("colle")[0]
	verifier(f["genre"] == "atelier" and f["recette"]["pres_de"] == "feu_camp" and f["savoir"] == "", "colle : elle se cuit au feu")
	verifier(D.lieu_de_fabrication(f["recette"]) == "feu_camp" and D.ou_fabriquer(f["recette"]) == "Touche un feu allumé", "et la page dit de toucher un feu")
	f = R.facons("ecorce_bouleau")[0]
	verifier(f["genre"] == "nature" and f["action"] == "abattre" and f["outil"] == "biface" and "bouleau" in f["noms"], "écorce : abattre un bouleau, au biface (%s)" % [f])
	verifier(R.facons("pot")[0]["savoir"] != "", "pot : un savoir manque encore")

	# une récolte en plusieurs temps dit ses étapes
	var def: Dictionary = D.objets["bouleau_1"]
	def["etapes"] = [{"texte": "Entaille le tronc"}, {"texte": "Attends", "attente_s": 120}]
	def["ressource_etapes"] = {"ecorce_bouleau": 1}
	verifier(R.facons("bois").all(func(x): return x.get("etapes", []).is_empty()), "le bois du même arbre n'a pas ces étapes")
	verifier(R.facons("ecorce_bouleau").any(func(x): return x.get("etapes", []).size() == 2), "« etapes » d'un objet : la page les montre")
	def.erase("etapes")
	def.erase("ressource_etapes")

	# les pages, par le livre
	hud.fermer_panneau()
	hud.ouvrir_ressource("colle")
	await _attendre(6)
	var l: Control = hud._panneau.find_child("Livre", true, false)
	verifier(l != null and l.choix == "colle", "la page de la colle s'ouvre")
	verifier(R.neuves().is_empty() and not hud._livre_point.visible, "livre ouvert : plus rien à signaler")
	var cible: Control = null
	for c in l._pages[1].find_children("*", "HBoxContainer", true, false):
		if c.has_meta("ressource") and c.get_meta("ressource") == "ecorce_bouleau":
			cible = c
	verifier(cible != null, "la page cite l'écorce de bouleau")
	if cible:
		for presse in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = presse
			ev.position = cible.get_global_rect().get_center()
			ev.global_position = ev.position
			cible.gui_input.emit(ev)
		await _attendre(6)
		l = hud._panneau.find_child("Livre", true, false)
		verifier(l.choix == "ecorce_bouleau", "toucher l'écorce ouvre sa page")

	# sauvegarde
	var d: Dictionary = JSON.parse_string(JSON.stringify(E.vers_dict()))
	E.ressources_connues.clear()
	E.depuis_dict(d)
	verifier(E.ressources_connues.get("colle", false), "les pages et leur lecture survivent à la sauvegarde")
	d.erase("ressources_connues")
	E.depuis_dict(d)
	R.actualiser()
	verifier("silex" in R.ressources() and "colle" in R.ressources(), "une ancienne sauvegarde retrouve ses pages")

	# chapitres et sommaire (demande d'Axel, 23/12)
	verifier(R.chapitre_de("ressources", "mure") == "baies" and R.chapitre_de("ressources", "hache_polie") == "outils"
		and R.chapitre_de("ressources", "lance") == "armes" and R.chapitre_de("recettes", "cuire_viande") == "repas"
		and R.chapitre_de("batiments", "batir_puits") == "eau", "chaque chose est au chapitre où on la cherche")
	for partie in ["ressources", "recettes", "batiments"]:
		var tous: Array = D.ressources.keys() if partie == "ressources" else D.recettes.filter(func(r): return r.get("camp", false) == (partie == "batiments")).map(func(r): return r["id"])
		var chs: Array = R.chapitres(partie, tous)
		var n := 0
		for c in chs:
			n += c["contenu"].size()
		verifier(n == tous.size() and chs.size() == D.livre[partie].size() and chs.size() <= 14, "%s : tout est rangé, %d chapitres remplis" % [partie, chs.size()])
	hud.fermer_panneau()
	R.marquer_lues()
	hud.recettes_neuves().clear()
	hud.basculer("livre")
	await _attendre(6)
	l = hud._panneau.find_child("Livre", true, false)
	verifier(l.au_sommaire(), "sans rien de neuf, le livre s'ouvre au sommaire")
	hud.ouvrir_batiment()
	await _attendre(6)
	l = hud._panneau.find_child("Livre", true, false)
	verifier(l.au_sommaire(), "« À quoi ça sert ? » ouvre le sommaire des bâtiments")
	l.aller_au_chapitre("loger")
	await create_timer(0.8, true).timeout
	verifier(l.chapitre == "loger" and l.choix == "construire_abri_branches", "toucher un chapitre montre son contenu (%s)" % l.choix)
	hud.ouvrir_ressource("silex")
	await _attendre(6)
	l = hud._panneau.find_child("Livre", true, false)
	verifier(l.chapitre == "pierres" and l.choix == "silex", "la page d'une ressource s'ouvre dans son chapitre")

	# tout le contenu du jeu, tous savoirs maîtrisés
	for t in D.technologies:
		T.etats[t["id"]]["etat"] = "maitrisee"
	var sans := []
	for id in D.ressources:
		var ff: Array = R.facons(id)
		if ff.is_empty():
			sans.append(id)
		R._noter(id)
	print("sans explication : ", sans)
	# ces baies sont déclarées mais aucun buisson ne les porte sur la carte
	verifier(sans.filter(func(x): return x != "baie_grewia").is_empty(), "chaque ressource dit comment l'obtenir")
	var muets: Array = R.batiments().filter(func(r): return R.usages(r["place_objet"]).is_empty() and R.role(r["place_objet"]) == "")
	verifier(muets.is_empty() and R.batiments().size() > 30, "chaque bâtiment dit à quoi il sert (%s)" % [muets.map(func(r): return r["id"])])
	var sans_role: Array = R.batiments().filter(func(r):
		var mot := str(D.objets[r["place_objet"]].get("role", ""))
		return mot.length() < 20 or mot.length() > 95)
	verifier(sans_role.is_empty(), "chaque bâtiment dit ce qu'il fait en une phrase (%s)" % [sans_role.map(func(r): return r["id"])])
	# ce qu'un meilleur savoir-faire remplace n'est pas redit ; deux produits différents le sont
	var sorties: Array = R.usages("four_potier").filter(func(u): return u.has("sortie")).map(func(u): return u["sortie"].keys()[0])
	verifier(sorties == ["pot", "brique"], "four de potier : des pots et des briques (%s)" % [sorties])
	verifier(R.usages("champ").filter(func(u): return u.has("sortie")).size() == 1, "champ : une seule récolte, la meilleure")
	verifier(R.usages("fosse_reserve").any(func(u): return u.get("liste", []).has("viande_crue")), "fosse : elle dit quels vivres s'y gardent")
	for e in [["roue", "eclairee"], ["briques", "cachee"]]:
		T.etats[e[0]]["etat"] = e[1]
	var us: Array = R.usages("four_potier")
	verifier(us.any(func(u): return u.get("savoir", "") == "roue") and not us.any(func(u): return u.get("sortie", {}).has("brique")),
		"four : la roue entrevue est annoncée, les briques encore cachées ne le sont pas")
	for id in ["roue", "briques"]:
		T.etats[id]["etat"] = "maitrisee"
	var debordent := []
	var suites := 0
	for genre in ["ressources", "batiments"]:
		hud._partie_livre = genre
		hud._ouvrir("livre")
		await _attendre(6)
		l = hud._panneau.find_child("Livre", true, false)
		for id in l.ids:
			l.montrer(id)
			await _attendre(5)
			var suite: Button = l.find_child("Suite", true, false)
			if suite != null:
				suites += 1
				var n := int(suite.text.get_slice("/", 1))
				var hauts := []
				for k in n:
					await _attendre(2)
					hauts.append(_bas_de_page(l))
					suite.pressed.emit()
				await _attendre(2)
				if hauts.max() > l.PAGE.y - 8:
					debordent.append("%s, suite %s" % [id, hauts])
			var page: Control = l._pages[1]
			var haut := 0.0
			var large := 0.0
			for c in page.find_children("*", "Control", true, false):
				if c.is_visible_in_tree():
					var bout: Vector2 = c.get_global_rect().end - page.global_position
					haut = maxf(haut, bout.y)
					large = maxf(large, bout.x)
			if haut > l.PAGE.y - 8 or large > l.PAGE.x - 11:
				debordent.append("%s %dx%d" % [id, large, haut])
	# sans affichage, la police de remplacement est deux fois plus haute : mesure sans valeur
	if DisplayServer.get_name() == "headless":
		print("débordement non mesuré (relancer avec xvfb-run, sans --headless)")
	else:
		verifier(suites > 0, "une page trop pleine a une suite (%d)" % suites)
		verifier(debordent.is_empty(), "aucune page ne déborde du livre (%s)" % [debordent])

	for li in T.conf()["gagner"]["lignes"]:
		verifier(li.get("pratique", false) or T.points_evenement(li["evenement"], true) > 0, "points : « %s » en rapporte bien" % li["texte"])
	hud._ouvrir("points")
	await _attendre(4)
	verifier(hud._panneau != null, "la fenêtre des points s'ouvre")
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
