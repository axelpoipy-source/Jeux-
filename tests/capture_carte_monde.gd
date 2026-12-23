extends SceneTree
## Captures de la carte du monde à chaque zoom, autour d'un lieu donné, après une longue marche simulée.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_carte_monde.gd -- dossier_sortie [largeur] [hauteur] [graine] [tactile] [grotte]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _attente := 0


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_carte_monde.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _vue() -> Control:
	for c in _partie.hud._panneau.find_children("*", "Control", true, false):
		if c.has_method("epingler_ici"):
			return c
	return null


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		if "tactile" in _args:
			_partie.hud._taille_barre(true)
		_partie.nouvelle_partie(int(_args[3]) if _args.size() > 3 else 7)
	if _n < 10:
		return false
	if (_n > 900 and _n < 1000) or _partie.monde == null:
		print("ÉCHEC : la partie ne s'ouvre pas")
		return true
	var a = _partie.monde.atlas
	var h: Vector2 = _partie.humain.position
	if _n == 10:
		# une spirale qui s'élargit : ce qu'un explorateur a vu en quelques jours
		for k in 520:
			var ang := k / 520.0 * TAU * 4.0
			var r := 40.0 + k * 4.2
			a.decouvrir(h + Vector2(cos(ang) * r * 1.6, sin(ang) * r), true)
		# un petit camp, un village voisin et ses routes
		for o in [["feu_tribu", 0, 40], ["tente_peaux", -70, 20], ["hutte_herbes", 80, 10], ["champ", 60, 90], ["sechoir", -60, 90], ["puits", 0, 110]]:
			_partie.monde.placer_objet(o[0], h + Vector2(o[1], o[2]))
		a.marquer("voisins:essai", "ui/mises_a_jour/village.png", h + Vector2(-900, 420))
		a.marquer("voisins:loin", "ui/mises_a_jour/village.png", h + Vector2(150, 2700), true)
		a.marquer("voisins:loin2", "ui/mises_a_jour/village.png", h + Vector2(2900, 330), true)
		for r in [["piste", 0.0, false], ["voie", 250.0, true]]:
			var pts := []
			for k in 24:
				pts.append_array([roundi(h.x - 40 * k), roundi(h.y + 60 + (420.0 - r[1]) * k / 23.0 + sin(k * 0.6) * 25.0)])
			a.chemins[r[0]] = {"points": pts, "pavee": r[2]}
		for e in [["eau", -140, 190], ["plante", -320, -130], ["gibier", 500, -300], ["danger", 700, 300]]:
			a.epingler(e[0], h + Vector2(e[1], e[2]))
		# la tribu : cinq au camp, un à la cueillette, un enfant, d'autres très loin et serrés contre les bords
		var etat := root.get_node("Etat")
		for v in [[24, 0, 30, 50], [22, 1, 50, 55], [26, 2, 40, 40], [30, 1, 20, 60], [5, 2, 60, 45], [25, 2, -260, -60], [28, 1, 2600, 200], [27, 1, 2700, 420], [31, 2, 300, 2600], [33, 1, 520, 2500], [29, 1, 700, 2900]]:
			var id: int = etat.ajouter_membre(v[0], v[1])
			if not _partie.humains.has(id):
				_partie._creer_humain(id, h)
			_partie.humains[id].position = h + Vector2(v[2], v[3])
	if _n == 12 and "grotte" in _args:
		_partie.entrer_dans_grotte(_partie.monde.placer_objet("grotte", h + Vector2(0, -60)))
	if "grotte" in _args and _n < 1000:
		# le temps de descendre, puis un tour dans les galeries
		if not _partie.monde.sous_terre(h) or _partie._passe:
			_attente = _n
		if _n < _attente + 20 or _attente == 0:
			return false
		var roche: int = load("res://scripts/generateur_grotte.gd").ROCHE
		for m in _partie.monde.morceaux:
			if a.region(m) == a.region(a.morceau_de_case(a.case_de(h).x, a.case_de(h).y)):
				for q in 40:
					var p: Vector2i = m * a.n + Vector2i(q * 7 % a.n, q * 11 % a.n)
					if _partie.monde.gen.creux(p.x, p.y) != roche:
						a.decouvrir(Vector2(p) * a.case_u, true)
		_n = 1030
		_args.remove_at(_args.find("grotte"))
	if _n == 30 or _n == 1030:
		_partie.hud.guide.set_process(false)
		_partie.hud.guide._carte.visible = false
		_partie.hud.guide._arreter.visible = false
		var t0 := Time.get_ticks_usec()
		a.assembler(a.case_de(h))
		print("rattrapage du dessin : %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
		t0 = Time.get_ticks_usec()
		_partie.hud.basculer("carte")
		print("ouverture : %.1f ms, %d morceaux" % [(Time.get_ticks_usec() - t0) / 1000.0, a.vus.size()])
	if _n > 1000:
		_n -= 1000
	if _n >= 31 and _n < 36:
		print("image %d : %.1f ms" % [_n, _delta * 1000.0])
	if _n >= 40 and (_n - 40) % 10 == 0:
		var z := (_n - 40) / 10
		var v := _vue()
		if z > 0:
			root.get_texture().get_image().save_png("%s/zoom_%d.png" % [_args[0], z - 1])
		if z == v._zooms().size():
			return true
		v.zoomer(z - v._zoom_i)
	return false
