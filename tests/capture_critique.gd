extends SceneTree
## Captures des défauts relevés par le critique (22/12) : personnage sous les arbres le jour et la
## nuit, frontière du froid, livre de recettes, arbre des savoirs, sauvegarde confirmée.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_critique.gd -- dossier largeur hauteur tactile(0|1)

var _p: Node
var _n := 0
var _a: PackedStringArray


func _initialize() -> void:
	_a = OS.get_cmdline_user_args()
	DisplayServer.window_set_size(Vector2i(int(_a[1]), int(_a[2])))
	var e := root.get_node("Etat")
	e.FICHIER_SAUVEGARDE = "user://sauvegarde_capture_critique_%s.json" % _a[3]
	e.effacer_sauvegarde()
	e.regler_option("guide", true)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_a[0], nom])


func _aller(q: Vector2, heure: float) -> void:
	var e := root.get_node("Etat")
	e.temps_jeu = heure * float(e._tribu()["duree_jour_s"])
	_p.humain.position = q
	_p.monde.suivre(q, true)
	_p._cadrer()


## Un endroit caché derrière le plus d'arbres possible, autour du personnage.
func _sous_bois() -> Vector2:
	var mieux: Vector2 = _p.humain.position
	var n_max := 0
	for i in 400:
		var q: Vector2 = _p.humain.position + Vector2(cos(i * 2.4), sin(i * 2.4)) * sqrt(i) * 14.0
		if _p.monde.eau_a(q) != 0:
			continue
		var n := 0
		for o in _p.monde.autour(q, 200.0):
			if o.sprite != null and o._largeur > 40.0 and o.position.y > q.y + 6 and o.position.y < q.y + 70 and o.toucher_en(q - Vector2(0, 12)) == 2:
				n += 1
		if n > n_max:
			n_max = n
			mieux = q
	return mieux


func _process(_delta: float) -> bool:
	_n += 1
	var hud = _p.hud
	var t := root.get_node("Technologies")
	match _n:
		3: _p.nouvelle_partie(8)
		8:
			hud.fermer_panneau()
			if _a[3] == "1":
				hud._taille_barre(true)
				hud._taille_bouton_agir(true)
		40: _photo("1_guide")
		41: _aller(_sous_bois(), 0.4)
		90: _photo("2_foret_jour")
		91: _aller(_p.humain.position, 0.85)
		140: _photo("3_foret_nuit")
		141: _aller(Vector2(384, 96), 0.4)
		190:
			_photo("4_froid")
			for id in ["lit_feuilles", "taille_silex"]:
				t.points = 9
				t.commencer(id)
			t.points = 3
			for r in root.get_node("Donnees").recettes:
				if r["id"] in ["etendre_lit_feuilles", "allumer_feu_tribu"]:
					root.get_node("Etat").recettes_connues[r["id"]] = true
			hud.basculer("arbre")
		230:
			_photo("5_arbre")
			hud.fermer_panneau()
			hud.basculer("livre")
		260:
			_photo("6_livre")
			hud.fermer_panneau()
			_p.sauvegarder(true)
		275:
			_photo("7_sauve")
			return true
	return false
