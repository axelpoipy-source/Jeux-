extends SceneTree
## Captures des champs bêchés (validation visuelle, 24/12) : le tracé au doigt, la terre ouverte, les
## semis, puis un grand champ mûr de plusieurs cultures aux formes libres.
## Usage (avec un affichage, ex. xvfb-run) : godot --path . -s tests/capture_champs.gd -- dossier [largeur hauteur]

var _p: Node
var _n := 0
var _etape := 0
var _t := 0.0
var _dos := "user://captures_champs"
var _c: Node
var _m := Vector2i.ZERO
var E: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dos = a[0]
	DirAccess.make_dir_recursive_absolute(_dos)
	DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])) if a.size() > 2 else Vector2i(1920, 1080))
	E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_champs.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", false)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _pre() -> void:
	for k in 900:
		var q: Vector2 = _p.humain.position + Vector2.from_angle(k * 2.4) * (3.0 * k)
		var m: Vector2i = _c.case_de(q)
		var bon: bool = _p.monde.morceaux.has(_p.monde.morceau_de(q)) and _p.monde.gen.biome_en(q) == "prairie" if _p.monde.gen.has_method("biome_en") else _p.monde.morceaux.has(_p.monde.morceau_de(q))
		if not bon:
			continue
		for o in _p.monde.autour(q, 110.0):
			if o.def.get("type_decor", "") != "x" and o.position.distance_to(q) < 100.0 and not o.def.has("recrue"):
				bon = bon and not o.def.has("eau")
		for y in range(-5, 6, 2):
			for x in range(-9, 10, 2):
				var b: Dictionary = _c.bechable(m + Vector2i(x, y))
				bon = bon and (b["ok"] or b["raison"].contains("arbre") or b["raison"].contains("rocher") or b["raison"].contains("ierre"))
		if bon:
			_p.humain.position = _c.centre(m) + Vector2(0, 4)
			_m = m
			for o in _p.monde.autour(q, 240.0):
				# rien dans le champ, et pas de grand arbre devant lui
				var e: Vector2 = o.position - q
				if absf(e.x) < 165.0 and (absf(e.y) < 82.0 or e.y > 0.0 and e.y < 165.0 and o.def.get("hauteur", 40) > 30) and not o.def.has("recrue"):
					_p.monde.retirer_objet(o)
			return
	push_error("pas de pré")


## Une tache de champ : ellipse au bord ondulé.
func _tache(centre: Vector2, rx: float, ry: float, culture: String, age: float) -> void:
	for y in range(-8, 9):
		for x in range(-12, 13):
			var v := (Vector2(x, y) - centre) / Vector2(rx, ry)
			if v.length() < 1.0 + 0.13 * sin(v.angle() * 3.0 + centre.x):
				var c := _m + Vector2i(x, y)
				if _c.cases.has(c) or _c.bechable(c)["ok"]:
					if not _c.cases.has(c):
						_c.becher(c)
					if culture != "":
						_c._poser(c, {"c": culture, "t": E.temps_jeu - age * 540.0, "av": ""})


func _process(d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 12:
		_p.hud.fermer_panneau()
		_c = _p.monde.champs
		_pre()
		var T: Node = root.get_node("Technologies")
		for id in ["taille_silex", "agriculture", "legumineuses"]:
			T.etats[id]["etat"] = "maitrisee"
		E.ajouter({"houe": 1, "engrain_sauvage": 30, "orge_sauvage": 12, "lentille_sauvage": 6})
		E.equiper("houe")
		E.temps_jeu += 360.0 * 4.0          # les semis d'avant l'image tombent dans la belle saison
	if _n < 40:
		return false
	_t += d
	match _etape:
		0:
			var arc := []
			for k in 25:
				arc.append(_c.centre(_m) + Vector2(-96 + k * 8, 24.0 * sin(k * 0.26) - 14.0))
			_p.toucher_monde(arc[0])
			for q in arc.slice(1):
				_p.glisser(q)
			for q in arc:
				_p.glisser(q + Vector2(0, 18))
			_suivant()
		1:
			if _t > 0.4:
				_image("1_le_trace")
				_p.relacher()
				_suivant()
		2:
			if _t > 9.0 and _p.humain.occupe():
				_image("2_becher")
				_suivant()
		3:
			if _t > 0.1:
				_c.oublier_trace()
				_p.humain.interrompre()
				_tache(Vector2(0, 0), 7.5, 3.4, "", 0)
				_c.choix = "engrain_sauvage"
				for x in range(-7, 1):
					for y in range(-2, 2):
						if _c.cases.has(_m + Vector2i(x, y)):
							_c._poser(_m + Vector2i(x, y), {"c": "ble", "t": E.temps_jeu, "av": ""})
				_p.humain.position = _c.centre(_m + Vector2i(1, 0))
				_p.toucher_monde(_c.centre(_m + Vector2i(1, 1)))
				_p.glisser(_c.centre(_m + Vector2i(4, 1)))
				_p.relacher()
				_suivant()
		4:
			if _t > 1.0 and _p.humain.occupe():
				_image("3_semer")
				_suivant()
		5:
			_c.oublier_trace()
			_p.humain.interrompre()
			for k in 5:
				_tache(Vector2(-6.4 + k * 3.2, 0.2 * k), 1.5, 3.0, "ble", [0.02, 0.3, 0.55, 0.8, 1.3][k])
			_suivant()
		6:
			if _t > 1.2:
				_image("4_les_ages")
				_suivant()
		7:
			for c in _c.cases.keys():
				_c.oter(c)
			_tache(Vector2(-4.0, -0.6), 5.0, 3.6, "ble", 1.4)
			_tache(Vector2(5.2, -1.6), 3.2, 2.2, "orge", 1.4)
			_tache(Vector2(4.6, 3.0), 3.6, 1.6, "lentille", 1.4)
			_p.humain.position = _c.centre(_m + Vector2i(1, 1))
			E.ajouter({"faucille": 1})
			E.equiper("faucille")
			_suivant()
		8:
			if _t > 1.2:
				_image("5_champs_murs")
				_p.humain.aller_agir(_c.parcelle(_m + Vector2i(-1, 1)))
				_suivant()
		9:
			if _t > 1.0 and _p.humain.occupe() or _t > 6.0:
				_image("6_moisson")
				_suivant()
		_:
			quit()
			return true
	return false


func _suivant() -> void:
	_etape += 1
	_t = 0.0


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_dos, nom])
