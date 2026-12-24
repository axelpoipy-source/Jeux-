extends SceneTree
## Monde vivant (demande d'Axel du 21/12) : après le premier feu de la tribu, des tribus voisines
## apparaissent peu à peu, rares au début puis plus nombreuses avec les savoirs et le temps ; elles
## grandissent palier par palier, chacune avec son propre retard, jamais d'un coup ; leurs ouvriers
## prennent l'outil du joueur (hache de bronze…) ; des routes relient les villages et des marchands
## y circulent ; rien ne change sous les yeux du joueur.
## Usage : godot --headless --path . -s tests/test_monde_vivant.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _site: Dictionary = {}
var _attente := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _fin() -> void:
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


func _maitriser(mv, id: String, t: float) -> void:
	var tech = root.get_node("Technologies")
	tech.etats[id]["etat"] = "maitrisee"
	mv.maitrises[id] = t


## Établissements actifs dans un grand carré autour du départ.
func _actifs(mv, t: float, r := 9000.0) -> Array:
	var res := []
	for tt in mv._territoires_autour(Vector2.ZERO, r):
		var s: Dictionary = mv.site(tt)
		if not s.is_empty() and mv.etat_site(s, t)["actif"]:
			res.append(s)
	return res


func _donnees() -> void:
	var donnees = root.get_node("Donnees")
	var mv: Dictionary = donnees.monde_vivant
	verifier(not mv.is_empty(), "data/monde_vivant.json est lu")
	var ids_tech := {}
	for t in donnees.technologies:
		ids_tech[t["id"]] = true
	var manque := []
	for p in mv["paliers"]:
		if p.has("technologie") and not ids_tech.has(p["technologie"]):
			manque.append(p["technologie"])
		for b in p.get("batiments", []):
			if not donnees.objets.has(b["id"]):
				manque.append(b["id"])
		if p.has("outil") and not donnees.outils_en_main["outils"].has(p["outil"]):
			manque.append(p["outil"])
	for cl in mv["habitants"]["modeles"]:
		for id in mv["habitants"]["modeles"][cl]:
			if not donnees.objets.has(id):
				manque.append(id)
	verifier(manque.is_empty(), "paliers : savoirs, bâtiments, outils et habitants existent %s" % [manque])
	# l'ordre de l'histoire : les paliers suivent la date de leur savoir
	var date_prec := 1e12
	var ordre_ok := true
	for p in mv["paliers"]:
		if p.has("technologie"):
			var d := float(donnees.technologies_par_id[p["technologie"]].get("il_y_a_ans", 0))
			if d > date_prec:
				ordre_ok = false
				print("  palier %s (%d ans) après un palier plus récent" % [p["id"], d])
			date_prec = d
	verifier(ordre_ok, "les paliers suivent l'ordre chronologique réel")
	var h: Dictionary = donnees.objets["voisin_homme"]
	verifier(not h.has("recrue") and h.get("comportement", {}).has("habitant") and h.has("sprite"), "un voisin hérite du nomade sans être une recrue")
	var c: Dictionary = donnees.objets["voisin_comptoir"]
	verifier(c.get("camp", {}).has("transformations"), "le comptoir d'un village garde ses échanges")
	verifier(not (donnees.objets["voisin_maison"].get("camp") is Dictionary), "une maison voisine n'est pas un bâtiment du camp du joueur")


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 4000:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	if _n == 3:
		_donnees()
		_partie.nouvelle_partie(2)
		return false
	if _n < 10 or _partie.monde == null or _partie.humain == null:
		return false
	var k = _partie.monde
	var mv = k.vivant
	var jour: float = mv.jour_s()
	match _etape:
		0:
			_partie.hud.fermer_panneau()
			verifier(mv != null, "le monde vivant est en place")
			verifier(_actifs(mv, etat.temps_jeu).is_empty(), "avant le premier feu : aucune tribu voisine")
			# premier feu de la tribu
			var p: Vector2 = _partie.humain.position + Vector2(30, 0)
			k.placer_objet("feu_tribu", p)
			etat.signaler("feu_tribu_allume")
			_etape = 1
			_attente = _n + 1500
		1:
			if not mv.eveille and _n < _attente:
				return false
			mv._sites.clear()
			var tm0 := Time.get_ticks_usec()
			for tt in mv._territoires_autour(_partie.humain.position, 4600.0):
				mv.site(tt)
			print("  calcul des places de %d territoires : %d ms" % [mv._territoires_autour(_partie.humain.position, 4600.0).size(), (Time.get_ticks_usec() - tm0) / 1000])
			verifier(mv.eveille, "le premier feu éveille le monde")
			var t0: float = mv.eveil
			var debut := _actifs(mv, t0 + 1.0).size()
			var total := 0
			for tt in mv._territoires_autour(Vector2.ZERO, 9000.0):
				if not mv.site(tt).is_empty():
					total += 1
			print("  %d places possibles, %d tribus au premier feu" % [total, debut])
			verifier(total > 30, "assez de places pour des établissements")
			verifier(debut <= total * 0.25, "au début, les tribus sont rares (%d / %d)" % [debut, total])
			# le temps passe et les savoirs viennent : de plus en plus de voisins
			var t := t0
			var ids := []
			for p in root.get_node("Donnees").monde_vivant["paliers"]:
				if p.has("technologie"):
					ids.append(p["technologie"])
			var compte_prec := debut
			var croissant := true
			for i in ids.size():
				t += jour * 0.8
				_maitriser(mv, ids[i], t)
				var c := _actifs(mv, t).size()
				if c < compte_prec:
					croissant = false
				compte_prec = c
			t += jour * 6.0
			var fin := _actifs(mv, t).size()
			print("  %d établissements après tous les paliers" % fin)
			verifier(croissant and fin > debut * 2 and fin >= total * 0.6, "plus le temps avance, moins ils sont rares")
			# un établissement grandit sans jamais rétrécir, un palier après l'autre
			var site_vu: Dictionary = {}
			for s in _actifs(mv, t0 + jour * 0.5):
				site_vu = s
				break
			if site_vu.is_empty():
				site_vu = _actifs(mv, t)[0]
			_site = site_vu
			var prec := -1
			var monotone := true
			var etapes := {}
			var tt2: float = mv.etat_site(_site, t)["depuis"]
			while tt2 < t:
				var e: Dictionary = mv.etat_site(_site, tt2)
				var nb: int = e["batiments"].size()
				if nb < prec:
					monotone = false
				prec = nb
				etapes[nb] = true
				tt2 += jour * 0.1
			verifier(monotone, "un établissement ne rétrécit jamais")
			verifier(etapes.size() >= 6, "il grandit par petites étapes (%d tailles différentes)" % etapes.size())
			var ef: Dictionary = mv.etat_site(_site, t)
			print("  stade final : %s, %d bâtiments, %d habitants, outil %s, routes %s" % [ef["stade"].get("id", ""), ef["batiments"].size(), ef["habitants"], ef["outil"], ef["routes"]])
			verifier(ef["outil"] == "hache_fer", "à l'âge du fer, ses ouvriers ont des haches de fer")
			var vieux := []
			for s in _actifs(mv, t):
				for id in mv.etat_site(s, t + jour * 20.0)["batiments"]:
					if id in ["voisin_abri", "voisin_tente", "voisin_hutte", "voisin_maison"] and not id in vieux:
						vieux.append(id)
			verifier(vieux.is_empty(), "à la fin, plus d'abri, de tente ni de hutte à côté des thermes %s" % [vieux])
			# un savoir maîtrisé n'arrive pas partout au même moment
			var tb: float = mv.maitrises["bronze"]
			var avant := 0
			var apres := 0
			var tous := 0
			for s in _actifs(mv, tb):
				var p0: Dictionary = mv.etat_site(s, tb + jour * 0.2)["paliers"]
				var p1: Dictionary = mv.etat_site(s, tb + jour * 12.0)["paliers"]
				tous += 1
				if p0.has("bronze"):
					avant += 1
				if p1.has("bronze"):
					apres += 1
			print("  bronze : %d / %d voisins juste après, %d / %d douze jours plus tard" % [avant, tous, apres, tous])
			verifier(tous > 0 and avant < tous and apres == tous, "le bronze gagne les voisins peu à peu, pas d'un coup")
			# on avance le jeu pour de bon jusqu'à cet instant
			etat.temps_jeu = t
			_etape = 2
		2:
			# le héros s'approche de l'établissement suivi : il est posé hors de vue, puis on le voit
			var h: Node2D = _partie.humain
			h.position = _site["centre"] + Vector2(700, 0)
			k.suivre(h.position, true)
			mv.maj()
			verifier(mv._construits.has(_site["cle"]), "l'établissement est posé quand on approche (hors de vue)")
			h.position = _site["centre"] + Vector2(0, 150)
			k.suivre(h.position, true)
			_etape = 3
			_attente = _n + 200
		3:
			if _n < _attente:
				return false
			mv.maj()
			var b: Dictionary = mv._construits.get(_site["cle"], {})
			var bat := 0
			var hab := 0
			var ouvriers := 0
			for o in b.get("noeuds", []):
				if not is_instance_valid(o):
					continue
				if o.def.get("comportement", {}).has("habitant"):
					hab += 1
					if o.outil != "":
						ouvriers += 1
				else:
					bat += 1
			print("  posé : %d bâtiments, %d habitants dont %d ouvriers" % [bat, hab, ouvriers])
			verifier(bat >= 10 and hab >= 6 and ouvriers >= 1, "village posé avec ses habitants et ses ouvriers")
			# aucun arbre sur la place d'un bâtiment
			var arbres_dedans := 0
			for e in k.morceaux.values():
				for o in e["noeuds"]:
					if is_instance_valid(o) and "def" in o and o.cle != "" and not o.def.has("comportement") and not o.def.has("aquatique") and mv.reserve(o.position):
						arbres_dedans += 1
						print("  dans une place : ", o.def["id"], " ", o.position, " ", o.cle)
			verifier(arbres_dedans == 0, "aucune végétation sur la place des bâtiments voisins")
			# rien ne change sous les yeux du joueur
			var sig: String = b.get("sig", "")
			_maitriser(mv, "imprimerie", etat.temps_jeu - jour * 10.0)
			for p in root.get_node("Donnees").monde_vivant["paliers"]:
				if p.has("technologie"):
					mv.maitrises[p["technologie"]] = minf(float(mv.maitrises.get(p["technologie"], 0.0)), etat.temps_jeu - jour * 9.0)
			mv.invalider()
			var tm1 := Time.get_ticks_usec()
			mv.maj()
			var duree_maj := (Time.get_ticks_usec() - tm1) / 1000.0
			print("  une mise à jour du monde vivant : %.1f ms" % duree_maj)
			verifier(mv._construits[_site["cle"]]["sig"] == sig, "l'établissement ne change pas sous les yeux du joueur")
			verifier(mv.carte.atlas != null and mv.carte.atlas.marques.has("voisins:" + str(_site["cle"])), "le village découvert est marqué sur la carte du monde")
			# routes et marchands
			var tm2 := Time.get_ticks_usec()
			mv.maj()
			var duree2 := (Time.get_ticks_usec() - tm2) / 1000.0
			print("  mise à jour suivante : %.1f ms" % duree2)
			verifier(duree2 < 12.0, "une mise à jour par seconde reste légère (%.1f ms)" % duree2)
			var liste: Array = mv.routes(_partie.humain.position, etat.temps_jeu)
			var avec_marchands := liste.filter(func(r): return r["marchands"] > 0)
			print("  %d routes autour, %d avec des marchands" % [liste.size(), avec_marchands.size()])
			verifier(liste.size() >= 1, "des routes relient les établissements")
			verifier(mv._routes_dessin.marques.size() > 20, "les routes sont dessinées (%d marques)" % mv._routes_dessin.marques.size())
			verifier(not avec_marchands.is_empty(), "des marchands circulent sur les routes")
			# un convoi : le héros va le long d'une route, loin des convois, puis on en suit un
			_etape = 4
			_attente = _n + 30
		4:
			if _n < _attente:
				return false
			if mv._convois.is_empty():
				# déplacer le héros vers le milieu d'une route à marchands pour faire naître un convoi
				for r in mv.routes(_partie.humain.position, etat.temps_jeu):
					if r["marchands"] > 0:
						var ch: PackedVector2Array = r["points"][0]
						_partie.humain.position = ch[ch.size() / 2] + Vector2(0, 600)
						k.suivre(_partie.humain.position, true)
						mv.maj()
						break
			verifier(not mv._convois.is_empty(), "un convoi de marchands est sur la route")
			if mv._convois.is_empty():
				_fin()
				return true
			var grp: Array = mv._convois.values()[0]
			_site = {"p0": grp[0].position, "marchand": grp[0]}
			verifier(grp.size() >= 2, "le marchand mène ses chevaux de bât")
			_etape = 5
			_attente = _n + 240
		5:
			if _n < _attente:
				return false
			var m: Node = _site["marchand"]
			verifier(is_instance_valid(m) and m.position.distance_to(_site["p0"]) > 4.0, "le marchand avance sur la route")
			verifier(is_instance_valid(m) and m.est_interactif(), "on peut aborder le marchand pour échanger")
			# sauvegarde
			var d: Dictionary = k.vers_dict()
			verifier(d.get("vivant", {}).get("eveil", -1.0) >= 0.0 and d["vivant"]["maitrises"].has("bronze"), "l'éveil et les dates des savoirs sont sauvegardés")
			_fin()
			return true
	return false
