extends SceneTree
## Captures des feux et des flammes (validation visuelle, 20/12) : foyer de voyage, grand feu de la
## tribu, foyer de cuisine, four du potier, four du fondeur et arbre frappé par la foudre, de jour
## puis à la tombée de la nuit ; une image toutes les deux images de jeu (pour un GIF).
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --fixed-fps 30 -s tests/capture_feu.gd -- dossier [graine]

const IMAGES := 16
var _partie: Node
var _n := 0
var _args: PackedStringArray
var _moments := [["jour", 0.42], ["soir", 0.78]]
var _i := 0
var _debut := 160         # le feu de l'arbre se calcule d'abord par petits bouts
var _arbre: Node = null


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(int(_args[1]) if _args.size() > 1 else 7)
	if _n == 10:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		var h: Node2D = _partie.humain
		var p: Vector2 = h.position
		# on dégage la place : rien que les feux autour du héros
		for o in k._tous():
			if "def" in o and is_instance_valid(o) and o.position.distance_to(p) < 150.0 and o != h \
					and not (o.def.get("categorie", "") == "arbre" and o.position.distance_to(p + Vector2(110, -20)) < 40.0):
				o.visible = false
		k.placer_objet("feu_camp", p + Vector2(-30, 6))
		k.placer_objet("feu_tribu", p + Vector2(40, 34))
		k.placer_objet("foyer_pierres", p + Vector2(-110, 40))
		k.placer_objet("four_potier", p + Vector2(-120, -30))
		k.placer_objet("four_fondeur", p + Vector2(-60, -50))
		var arbre: Node = null
		for o in k._tous():
			if "def" in o and is_instance_valid(o) and o.def.get("categorie", "") == "arbre" and not o.epuise \
					and (arbre == null or o.position.distance_to(p + Vector2(110, -20)) < arbre.position.distance_to(p + Vector2(110, -20))):
				arbre = o
		if arbre:
			arbre.visible = true
			arbre.position = p + Vector2(110, -20)
			arbre.embraser(root.get_node("Donnees").flammes["incendie_arbre"])
			_arbre = arbre
		h.position = p + Vector2(-8, 10)
	if _n == 11:
		var E: Node = root.get_node("Etat")
		E.temps_jeu = float(E._tribu()["duree_jour_s"]) * (2.0 + float(_moments[_i][1]))
	if _n >= _debut and (_n - _debut) % 2 == 0:
		var k := (_n - _debut) / 2
		if k < IMAGES:
			var img := root.get_texture().get_image()
			img.save_png("%s/%s_%02d.png" % [_args[0], _moments[_i][0], k])
		else:
			_i += 1
			if _i >= _moments.size():
				quit(0)
				return true
			_debut = _n + 4
			if _arbre:       # le soir, le feu a gagné tout l'arbre
				_arbre._brule = float(_arbre._incendie["duree_s"]) * 0.4
			var E: Node = root.get_node("Etat")
			E.temps_jeu = float(E._tribu()["duree_jour_s"]) * (2.0 + float(_moments[_i][1]))
	return false
