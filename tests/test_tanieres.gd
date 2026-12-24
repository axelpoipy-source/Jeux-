extends SceneTree
## Tanières d'ours (Axel, 22/12 et 23/12 : « la tanière de l'ours est forcément dans une grotte ») : chaque
## ours a une vraie grotte où l'on entre, bien posée (biome, eau, entrée dégagée), rare, la même pour une
## même graine ; sa salle est au fond, celle des autres grottes jamais, celle du départ non plus ; il y
## dort le jour et tout l'hiver, visible dedans et pas dehors, et l'inverse le soir ; il grogne avant de
## charger, laisse partir qui recule, se recouche, et la torche ou un cri le tiennent.
## Usage : godot --headless --path . -s tests/test_tanieres.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t := 0
var _ours: Node = null
var _seuil := Vector2.ZERO
var _sante0 := 0.0
var _alertes: Array = []
var _grotte := {}                  # une grotte habitée du monde, dans laquelle on entre à la fin
var _dedans: Node = null


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_tanieres.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").alerte.connect(func(_id, texte): _alertes.append(texte))
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _sante() -> float:
	return float(root.get_node("Etat").membre(_partie.humain.membre_id)["besoins"]["sante"])


func _regler(heure: float, saison: int) -> void:
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	var jour := float(donnees.population["tribu"]["duree_jour_s"])
	var liste: Array = donnees.saisons["saisons"]
	var rang := posmod(saison - int(donnees.saisons.get("saison_depart", 0)), liste.size())
	etat.temps_jeu = (rang * float(donnees.saisons["duree_jours"]) + 2.0 + heure) * jour


func _saison(id: String) -> int:
	var liste: Array = root.get_node("Donnees").saisons["saisons"]
	for i in liste.size():
		if liste[i]["id"] == id:
			return i
	return 0


## Pose un ours et sa tanière à d unités du joueur, dans un terrain dégagé (dedans : l'ours de la salle).
func _nouvel_ours(d: float, heure: float, saison: String, dedans := false) -> void:
	if _ours and is_instance_valid(_ours):
		_partie.monde.retirer_objet(_ours)
	_regler(heure, _saison(saison))
	_seuil = _partie.humain.position + Vector2(d, 0)
	# rien entre elle et le personnage : on juge l'ours, pas les arbres de ce monde
	for o in _partie.monde.autour(_partie.humain.position + Vector2(d / 2.0, 0), absf(d) / 2.0 + 60.0):
		if o != _partie.humain and not o.def.has("comportement"):
			_partie.monde.retirer_objet(o)
	_ours = _partie.monde.placer_objet("ours", _seuil)
	_ours.loger(_seuil, dedans)
	_alertes.clear()
	_sante0 = _sante()
	_t = _n


func _generation() -> void:
	var gen = _partie.monde.gen
	var donnees = root.get_node("Donnees")
	var conf: Dictionary = donnees.carte["tanieres"]
	var grottes_du_pays: Dictionary = donnees.carte["rencontres"]["groupes"].filter(func(g): return g["id"] == "grottes")[0]
	var ours := 0
	var habitees := 0
	var libres := 0
	var sans_piste := 0
	var mal := []
	for my in range(-16, 17):
		for mx in range(-16, 17):
			if not gen.morceau_elu(donnees.carte["predateurs"], mx, my) and not gen.morceau_elu(conf, mx, my) and not gen.morceau_elu(grottes_du_pays, mx, my):
				continue
			var objets: Array = gen.morceau(mx, my)["objets"]
			var grottes: Array = objets.filter(func(o): return o["id"] == "grotte")
			for o in objets.filter(func(b): return b["id"] == "ours"):
				ours += 1
				if not o.has("taniere") or grottes.filter(func(g): return g["cle"] == o["chez"] and g.get("habitee", "") == "ours" and g["pos"].distance_to(o["taniere"]) < 40.0).size() != 1:
					mal.append("ours %s sans grotte" % o["pos"])
			for o in grottes:
				if not o.has("habitee"):
					libres += 1
					continue
				habitees += 1
				var p: Vector2 = o["pos"]
				if _grotte.is_empty():
					_grotte = o
				if objets.filter(func(b): return b.get("chez", "") == o["cle"] and b["id"] == "ours").size() != 1:
					mal.append("%s sans ours" % p)
				if not objets.any(func(b): return b.get("chez", "") == o["cle"] and b["id"] == "abords_taniere"):
					mal.append("%s : rien ne dit qu'un ours y vit" % p)
				for q in [p, p + Vector2(-30, 0), p + Vector2(30, 0), p + Vector2(0, 40)]:
					if gen.sommet_brut(roundi(q.x / 16.0), roundi(q.y / 16.0))[2] != "":
						mal.append("%s dans l'eau" % q)
				for b in objets:
					if b != o and b["pos"].y > p.y and not b.has("chez") and not donnees.objets.get(b["id"], {}).has("comportement") \
							and b["id"] != "_reflet" and gen.boite(b["id"], b["pos"]).has_point(p - Vector2(0, 10)):
						mal.append("%s cache l'entrée en %s" % [b["id"], p])
				var encore: Array = gen.morceau(mx, my)["objets"]
				if not encore.any(func(b): return b["id"] == o["id"] and b["pos"] == p and b["cle"] == o["cle"] and b.get("habitee", "") == "ours"):
					mal.append("%s change d'une fois à l'autre" % p)
			for o in objets.filter(func(b): return b["id"] == "ours" and b["piste"].size() < 2):
				sans_piste += 1
	print("%d ours, %d grottes habitées, %d sans ours, %d sans piste" % [ours, habitees, libres, sans_piste])
	verifier(sans_piste * 5 <= ours, "des traces de pas mènent à presque toutes")
	verifier(habitees >= 3 and habitees <= 33 * 33 / 16, "rares, mais on en croise")
	verifier(habitees == ours, "un ours par grotte habitée, une grotte pour chaque ours")
	verifier(mal.is_empty(), "grottes bien posées %s" % str(mal.slice(0, 5)))
	verifier(conf["par_espece"].keys() == ["ours"], "seuls les ours en ont une")


## Sur plusieurs mondes, on trouve une grotte d'ours sans traverser la carte (le critique, 23/12 : trois
## mondes parcourus sans en voir une seule).
func _frequence() -> void:
	var trop_loin := []
	for g in [13, 14, 22]:
		var gen: RefCounted = load("res://scripts/generateur_carte.gd").new(g)
		var pres := INF
		for my in range(-8, 9):
			for mx in range(-8, 9):
				if gen.morceau_elu(root.get_node("Donnees").carte["tanieres"], mx, my):
					for o in gen.morceau(mx, my)["objets"]:
						if o.has("habitee"):
							pres = minf(pres, o["pos"].distance_to(gen.depart) / 16.0)
		if pres > 250.0:
			trop_loin.append("graine %d : %.0f cases" % [g, pres])
	verifier(trop_loin.is_empty(), "une grotte d'ours à moins de 250 cases du départ %s" % str(trop_loin))


## L'intérieur : la salle de l'ours est là si la grotte est habitée, jamais sinon, sur beaucoup de graines.
func _interieurs() -> void:
	var g_grotte: GDScript = load("res://scripts/generateur_grotte.gd")
	var cu: float = _partie.monde.case_u
	var n: int = _partie.monde.n
	var fautes := []
	var anciennes := 0
	for s in 40:
		for bete in ["ours", "", null]:
			var g: RefCounted = g_grotte.new(3000 + s, "3:%d" % s, Vector2i(0, 1300), "montagne", cu, n, false, bete)
			var nb: int = g.objets.filter(func(o): return o["id"] == "ours").size()
			if bete == null:
				anciennes += nb
			elif nb != (1 if bete == "ours" else 0):
				fautes.append("graine %d (%s) : %d ours" % [3000 + s, bete, nb])
	verifier(fautes.is_empty(), "une salle d'ours dans sa grotte, aucune ailleurs %s" % str(fautes.slice(0, 4)))
	verifier(anciennes > 5 and anciennes < 35, "une grotte déjà visitée avant garde ce qu'elle avait (%d sur 40)" % anciennes)


func _ours_de_la_salle() -> Node:
	for o in _partie.monde.autour(_partie.humain.position, 3000.0):
		if o.def["id"] == "ours" and o._dedans:
			return o
	return null


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 6000:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		_generation()
		_interieurs()
		_frequence()
		var abords: Node = _partie.monde.placer_objet("abords_taniere", _partie.humain.position + Vector2(0, 20))
		verifier(abords.a_plat() and abords.z_index < 0 and not abords._peut_cacher(), "on marche sur les abords, ils ne s'effacent pas")
		_partie.monde.retirer_objet(abords)
		_nouvel_ours(100.0, 0.3, "ete")
		_etape = 1
	if _etape == 1 and _n - _t == 60:
		verifier(_ours._dort and not _ours.visible and not _ours.est_interactif(), "le jour, on ne le voit pas dehors")
		verifier(_alertes.size() == 1, "une phrase prévient devant la grotte %s" % str(_alertes))
		_partie.humain.position = _seuil + Vector2(-15, 0)
		_etape = 2
		_t = _n
	if _etape == 2 and _n - _t == 40:
		verifier(_ours._dort and _alertes.size() == 1, "on peut entrer pendant qu'il dort au fond")
		_partie.humain.position = _seuil + Vector2(-100, 0)
		_nouvel_ours(100.0, 0.3, "ete", true)
		_etape = 3
	if _etape == 3 and _n - _t == 60:
		verifier(_ours._dort and _ours.visible and _ours.sprite.animation == "idle_couche", "dans sa salle, on le voit couché")
		verifier(_alertes.size() == 1, "une phrase prévient avant les abords %s" % str(_alertes))
		_partie.humain.position = _seuil + Vector2(-45, 0)
		_etape = 4
		_t = _n
	if _etape == 4 and _n - _t == 40:
		verifier(not _ours._dort and _ours._defend and _ours._guet > 0.0, "trop près, il se dresse et grogne d'abord")
		verifier(_sante() >= _sante0, "pas de morsure pendant le grognement")
		_partie.humain.position = _seuil + Vector2(-130, 0)
		_etape = 5
		_t = _n
	if _etape == 5 and _n - _t == 300:
		verifier(_sante() >= _sante0, "qui recule n'est pas mordu")
		verifier(_ours._dort and _ours.visible, "l'ours se recouche")
		_partie.humain.position = _seuil + Vector2(-40, 0)
		_etape = 6
		_t = _n
	if _etape == 6 and (_sante() < _sante0 or _n - _t == 600):
		var une := float(_ours.def["comportement"]["predateur"]["degats"]) * float(root.get_node("Donnees").carte["predateurs"]["facteur_degats"])
		var perte := _sante0 - _sante()
		verifier(perte > 0.0 and perte <= une + 1.0, "qui reste est mordu, une fois (-%.0f)" % perte)
		_partie.humain.position = _seuil + Vector2(-150, 0)
		_etape = 7
		_t = _n
	if _etape == 7 and (_ours._dort or _n - _t == 2500):
		verifier(_ours._dort, "après la charge, il retourne se coucher")
		# torche en main : il reste couché
		etat.ajouter({"torche": 1})
		etat.equiper("torche")
		_nouvel_ours(40.0, 0.3, "ete", true)
		_etape = 8
	if _etape == 8 and _n - _t == 120:
		verifier(_ours._dort and _sante() >= _sante0 - 1.0, "torche en main, il ne se lève pas")
		etat.retirer({"torche": 1})
		_nouvel_ours(45.0, 0.65, "hiver", true)
		_etape = 9
	if _etape == 9 and _n - _t == 120:
		verifier(_ours._dort and _ours.visible, "l'hiver, il hiberne même le soir et à deux pas de lui")
		_partie.humain.position = _seuil + Vector2(-20, 0)
		_etape = 10
		_t = _n
	if _etape == 10 and _n - _t == 20:
		verifier(_ours._defend, "collé à lui, on le réveille")
		_ours.agir(_partie.humain.membre_id)
		_etape = 11
		_t = _n
	if _etape == 11 and _n - _t == 60:
		verifier(_ours._recul > 0.0 and not _ours._defend, "crier le fait fuir")
		_nouvel_ours(100.0, 0.62, "ete", true)
		_etape = 12
	if _etape == 12 and _n - _t == 30:
		verifier(not _ours.visible and not _ours.est_interactif(), "le soir venu, sa salle est vide")
		_nouvel_ours(100.0, 0.62, "ete")
		_etape = 13
	if _etape == 13 and _n - _t == 60:
		verifier(_ours.visible and not _ours._dort, "le soir venu, il est dehors")
		_partie.monde.retirer_objet(_ours)
		# une vraie grotte habitée du monde, de bout en bout
		_regler(0.3, _saison("ete"))
		_partie.humain.position = _grotte["pos"] + Vector2(0, 40)
		_partie.monde.suivre(_partie.humain.position, true)
		_etape = 14
		_t = _n
	if _etape == 14 and _n - _t == 90:
		var entree: Node = null
		for o in _partie.monde.autour(_grotte["pos"], 60.0):
			if o.cle == _grotte["cle"]:
				entree = o
		verifier(entree != null and entree.habitee == "ours", "la grotte de l'ours est sur la carte, et l'on y entre")
		if entree != null:
			_partie.entrer_dans_grotte(entree)
		_etape = 15
		_t = _n
	if _etape == 15 and _n - _t == 120:
		var k: Node = _partie.monde
		verifier(k.sous_terre(_partie.humain.position), "on est dedans")
		var g: RefCounted = k.gen.galerie(k.gen.rang_grotte(_partie.humain.position))
		var salle: Array = g.salles.filter(func(s): return s["role"] == "tanniere")
		verifier(salle.size() == 1, "la grotte a la salle de l'ours")
		_partie.humain.position = g._monde(salle[0]["c"]) + Vector2(-80, 0)
		k.suivre(_partie.humain.position, true)
		_etape = 16
		_t = _n
	if _etape == 16 and _n - _t == 60:
		_dedans = _ours_de_la_salle()
		verifier(_dedans != null and _dedans.visible and _dedans._dort, "l'ours est couché dans sa salle")
		# la grotte du départ, elle, n'a jamais d'habitant
		var depart: Node = _partie.monde.placer_objet("grotte", _partie.humain.position)
		verifier(depart.habitee == "", "une grotte posée (celle du départ) n'est à personne")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
