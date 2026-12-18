extends SceneTree
## Captures des personnages de face, de dos et de profil sur la carte (validation visuelle).
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_vues.gd -- dossier_de_sortie
## Sortie : vues.png (le héros et la tribu figés dans chaque vue), marche.png (en mouvement).

var _partie: Node
var _n := 0
var _dossier := "user://"
var _gens: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_vues_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		_partie.hud.fermer_panneau()
		for i in 4:
			etat.ajouter_membre(-1 if i < 3 else 6.0)
		etat.temps_jeu = 0.4 * float(etat._tribu()["duree_jour_s"])
		_partie._zoom_cible = 2.5
	if _n == 20:
		# chacun figé dans une vue : de face, de dos, de profil
		var h: Node2D = _partie.humain
		var km: Node = _partie.monde
		var p := h.position
		# une clairière sur la terre ferme, assez large pour la rangée
		for r in range(0, 400, 16):
			var trouve := false
			for a in 16:
				var q: Vector2 = h.position + Vector2(r, 0).rotated(TAU * a / 16.0)
				var libre := true
				for dx in range(-70, 71, 10):
					for dy in range(-30, 50, 10):
						if km.eau_a(q + Vector2(dx, dy)) != 0 or not km.libre(q + Vector2(dx, dy), 10.0, null):
							libre = false
				if libre:
					p = q
					trouve = true
					break
			if trouve:
				break
		# on dégage le décor autour de la rangée (arbres dont le feuillage masquerait les gens)
		for o in km.find_children("*", "Node2D", true, false):
			if not ("membre_id" in o) and o.get_parent() != null and not ("membre_id" in o.get_parent()) \
					and o.global_position.distance_to(p + Vector2(0, 17)) < 150.0 and o.global_position.distance_to(p) > 1.0:
				o.visible = false
		var i := 0
		for id in _partie.humains:
			var v: Node2D = _partie.humains[id]
			_gens.append(v)
			v.set_process(false)
			v.position = p + Vector2(-44 + 22 * (i % 5), 0 if i < 5 else 34)
			i += 1
		for k in _gens.size():
			var v: Node2D = _gens[k]
			v.vue = ["face", "dos", "", "face", "dos"][k % 5]
			v.sprite.play(v._nom_repos())
		_partie.monde.suivre(p, true)
	if _n == 80:
		_capture("vues.png")
		for k in _gens.size():
			var v: Node2D = _gens[k]
			v.vue = ["face", "dos", "", "dos", "face"][k % 5]
			var anim: String = ["marche", "marche", "marche", "course", "frapper"][k % 5]
			v.sprite.play(anim + "_" + v.vue if v.vue != "" else anim)
	if _n == 87:
		_capture("marche.png")
		etat.effacer_sauvegarde()
		return true
	return false
