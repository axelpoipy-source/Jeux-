extends AnimationTree
## La démarche des gens : une seule marche continue, de la flânerie au sprint. Les tours « va_170 » (deux pas, à 1,70 m/s)
## sont tous au même instant du pas ; on passe de l'un au suivant selon la vitesse vraie, et la cadence suit le chemin
## parcouru : à chaque vitesse, la longueur de pas d'une vraie personne, et des pieds qui ne glissent pas.
## Longueurs : data/vue3d_allures.json, écrit par outils/modeles3d/gens.py.

## Un saut n'attend pas : secondes pour entrer dans ces gestes ou en sortir, au lieu de 0,24.
const UNE_FOIS := ["saut", "saut_elan", "entre_eau", "sort_eau", "coucher"]
const FONDUS := {"saut": 0.07, "saut_elan": 0.1, "coucher": 0.25}
var _vitesses: Array = []
var _foulees: Array = []
var _v := 0.0                          # la vitesse que montre le corps (m/s)
var _geste := ""


static func sait(j: AnimationPlayer) -> bool:
	return j != null and j.has_animation("va_170")


func configurer(j: AnimationPlayer, allures: Dictionary) -> void:
	_vitesses = allures["vitesses"]
	_foulees = allures["foulees"]
	var b := AnimationNodeBlendTree.new()
	var pas := AnimationNodeBlendSpace1D.new()
	pas.min_space = 0.0
	pas.max_space = float(_vitesses[-1])
	pas.sync = true
	for k in _vitesses.size():
		var n := str(allures["tours"][k])
		j.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		pas.add_blend_point(_noeud(n), float(_vitesses[k]))
	b.add_node("pas", pas)
	b.add_node("cadence", AnimationNodeTimeScale.new())
	b.connect_node("cadence", 0, "pas")
	var autres: Array = Array(j.get_animation_list()).filter(func(n): return not str(n).begins_with("va_") and n != "RESET")
	var choix := AnimationNodeTransition.new()
	choix.xfade_time = 0.24
	choix.input_count = autres.size() + 1
	choix.set_input_name(0, "va")
	b.add_node("choix", choix)
	b.connect_node("choix", 0, "cadence")
	for k in autres.size():
		choix.set_input_name(k + 1, autres[k])
		if autres[k] in UNE_FOIS:                # fini, il garde sa dernière pose le temps du fondu
			j.get_animation(autres[k]).loop_mode = Animation.LOOP_NONE
		b.add_node(autres[k], _noeud(autres[k]))
		b.add_node("ou_" + str(autres[k]), AnimationNodeTimeSeek.new())
		b.connect_node("ou_" + str(autres[k]), 0, autres[k])
		b.connect_node("choix", k + 1, "ou_" + str(autres[k]))
	b.connect_node("output", 0, "choix")
	j.get_parent().add_child(self)
	tree_root = b
	anim_player = get_path_to(j)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL      # on l'avance quand on le montre
	active = true


func _noeud(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


## geste : « va » ou le nom d'un geste sur place ; v : la vitesse du corps (m/s). ou : où en est le geste, de 0 à 1 (le
## jeu mène : le coup se voit quand il porte), négatif s'il va tout seul.
func jouer(geste: String, v: float, delta: float, ou := -1.0) -> void:
	if geste != _geste:
		if geste == "va":
			_v = maxf(v, 0.35)
		(tree_root.get_node("choix") as AnimationNodeTransition).xfade_time = float(FONDUS.get(geste, FONDUS.get(_geste, 0.24)))
		_geste = geste
		set("parameters/choix/transition_request", geste)
	if ou >= 0.0 and geste != "va":
		set("parameters/ou_%s/seek_request" % geste, ou * _duree(geste))
	# le corps change d'allure en souplesse, en 0,3 s au plus avec l'élan du héros (Axel, 2/1/2027)
	_v = lerpf(_v, v, 1.0 - exp(-25.0 * delta))
	set("parameters/pas/blend_position", clampf(_v, float(_vitesses[0]), float(_vitesses[-1])))
	set("parameters/cadence/scale", v / foulee(_v))
	advance(delta)


## Longueur de deux pas à la vitesse v ; plus lentement que la flânerie, les pas raccourcissent encore.
func foulee(v: float) -> float:
	for k in range(1, _vitesses.size()):
		if v < float(_vitesses[k]):
			return lerpf(float(_foulees[k - 1]), float(_foulees[k]), clampf(inverse_lerp(float(_vitesses[k - 1]), float(_vitesses[k]), v), 0.0, 1.0))
	return float(_foulees[-1]) * v / float(_vitesses[-1])


func _duree(geste: String) -> float:
	return (get_node(anim_player) as AnimationPlayer).get_animation(geste).length
