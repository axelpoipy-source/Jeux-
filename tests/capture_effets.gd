extends SceneTree
## Captures des effets visuels des actions (validation visuelle) : une image PNG toutes les deux
## images de jeu, scène par scène (abattre, miner, cueillir, courir, fuite d'une bête, gué,
## allumer un feu, buée par temps froid).
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --fixed-fps 30 -s tests/capture_effets.gd -- dossier [graine]

const DUREE := 56          # images de jeu par scène
var _partie: Node
var _n := 0
var _args: PackedStringArray
var _scenes := ["abattre", "miner", "cueillir", "courir", "fuite", "gue", "allumer", "souffle"]
var _i := -1
var _debut := 0
var _img := 0


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _proche(cond: Callable) -> Node:
	var h: Node2D = _partie.humain
	var m: Node = null
	for o in _partie.monde._tous():
		if "def" in o and o.visible and cond.call(o) and _degage(o) and (m == null or h.position.distance_to(o.position) < h.position.distance_to(m.position)):
			m = o
	return m


## Rien de grand autour (la capture doit montrer l'effet, pas un feuillage devant).
func _degage(o: Node) -> bool:
	for v in _partie.monde._tous():
		if v != o and "def" in v and v.visible and v.position.distance_to(o.position) < 34.0 \
				and not v.def.has("comportement"):
			return false
	return true


func _poser(p: Vector2) -> void:
	var h: Node2D = _partie.humain
	h.annuler()
	h.position = p
	_partie.monde.suivre(p, true)
	_partie._cadrer()


func _lancer(nom: String) -> void:
	var h: Node2D = _partie.humain
	var e: Node = _partie.monde.effets
	h._geste_restant = 0.0
	h._geste_fin = Callable()
	h._effet = {}
	match nom:
		"abattre", "miner", "cueillir":
			var o := _proche(func(o): return o.def.get("action", "") == nom and o.est_interactif())
			if o == null:
				print("rien pour ", nom)
				return
			_poser(o.position + Vector2(-(o.rayon_solide + 12.0), 3))
			var anim: String = "miner_percuteur" if nom == "miner" else h.anim_geste(o.def)
			h.geste(5.0, Callable(), o.position, anim)
		"courir":
			h.aller_vers(h.position + Vector2(220, 0), true)
		"fuite":
			var o := _proche(func(o): return o.def.has("comportement") and o.def["comportement"].has("craintif") \
				and o.sprite and o.sprite.sprite_frames.has_animation("fuite"))
			print("bête : ", o.def["id"] if o else "aucune")
			if o:
				_poser(o.position + Vector2(-60, 0))
				h.aller_vers(o.position + Vector2(40, 0), true)
		"gue":
			var k: Node = _partie.monde
			for r in range(1, 160):
				for a in 32:
					var p: Vector2 = h.position + Vector2(cos(TAU * a / 32.0), sin(TAU * a / 32.0)) * r * 8.0
					if k.eau_a(p) == 3 and k.eau_a(p + Vector2(10, 0)) == 3 and k.eau_a(p - Vector2(10, 0)) == 3:
						_poser(p - Vector2(24, 0))
						h.aller_vers(p + Vector2(40, 0))
						return
		"allumer":
			h.geste(5.0, Callable(), null, "tailler")
			h.effet_recette("allumer_feu")
		"souffle":
			for b in root.get_node("Donnees").biomes.get("biomes", {}):
				e._froid_cache[b] = [1e12, true]
			e._souffle.clear()
			var o := _proche(func(o): return o.def.has("comportement") and o.sprite and o.sprite.sprite_frames.has_animation("fuite"))
			if o:
				_poser(o.position + Vector2(-30, 6))


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(int(_args[1]) if _args.size() > 1 else 7)
	if _n == 6:
		_partie.hud.fermer_panneau()
	if _n < 10:
		return false
	if _i < 0 or _n - _debut >= DUREE:
		_i += 1
		if _i >= _scenes.size():
			return true
		_debut = _n
		_img = 0
		_lancer(_scenes[_i])
		return false
	if (_n - _debut) % 2 == 0 and _n - _debut > 4:
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%02d.png" % [_args[0], _scenes[_i], _img])
		_img += 1
	return false
