extends AnimationTree
## L'allure d'une bête à quatre pattes : un seul mouvement continu, du pas le plus lent au grand galop. Les tours « va_00 »,
## « va_01 »… (outils/modeles3d/faune.py) sont tous au même instant de la foulée ; on glisse de l'un au suivant selon la
## vitesse vraie, et la cadence suit le chemin parcouru : les pieds ne glissent pas. D'un geste à l'autre, rien ne saute :
## l'écart entre les deux poses fond peu à peu (echine_3d.gd).
## Longueurs et vitesses : data/vue3d_allures.json.

## Secondes pour passer à un geste ; « a>b » : de l'un à l'autre.
const FONDUS := {"va": 0.32, "repos": 0.55, "broute": 1.15, "broute>repos": 0.95, "broute>va": 0.5, "couche": 1.5, "couche>repos": 1.3, "couche>va": 0.7, "attaque": 0.14, "tombe": 0.14}
const UNE_FOIS := ["attaque", "tombe"]
var geste := ""
var _vitesses: Array = []
var _foulees: Array = []
var _passages: Array = []              # [de, à] m/s : entre deux allures, on ne fait que passer
var _v := 0.0                          # la place dans le train des allures (m/s)
var _phase := 0.0                      # où elle en est de sa foulée, de 0 à 1
var _en_haut: Array = []               # de quel côté de chaque passage elle se tient
var _echine: SkeletonModifier3D
var _joueur: AnimationPlayer


static func sait(j: AnimationPlayer) -> bool:
	return j != null and j.has_animation("va_00")


func configurer(j: AnimationPlayer, allures: Dictionary, echine: SkeletonModifier3D, hasard: float) -> void:
	_joueur = j
	_echine = echine
	_phase = hasard
	_vitesses = allures["vitesses"]
	_foulees = allures["foulees"]
	_passages = allures["passages"]
	for q in _passages:
		_en_haut.append(false)
	var b := AnimationNodeBlendTree.new()
	var pas := AnimationNodeBlendSpace1D.new()
	pas.min_space = 0.0
	pas.max_space = float(_vitesses[-1])
	pas.sync = false                       # seuls les deux tours voisins se calculent : l'heure, la même pour tous, vient de « _phase »
	for k in _vitesses.size():
		j.get_animation(str(allures["tours"][k])).loop_mode = Animation.LOOP_LINEAR
		pas.add_blend_point(_noeud(str(allures["tours"][k])), float(_vitesses[k]))
	b.add_node("pas", pas)
	b.add_node("cadence", AnimationNodeTimeSeek.new())
	b.connect_node("cadence", 0, "pas")
	var autres: Array = Array(j.get_animation_list()).filter(func(n): return not str(n).begins_with("va_") and n != "RESET")
	var choix := AnimationNodeTransition.new()
	choix.xfade_time = 0.0
	choix.input_count = autres.size() + 1
	choix.set_input_name(0, "va")
	choix.set_input_reset(0, false)        # elle repart du pas où elle s'est arrêtée
	b.add_node("choix", choix)
	b.connect_node("choix", 0, "cadence")
	for k in autres.size():
		var n := str(autres[k])
		choix.set_input_name(k + 1, n)
		choix.set_input_reset(k + 1, n in UNE_FOIS)
		j.get_animation(n).loop_mode = Animation.LOOP_NONE if n in UNE_FOIS else Animation.LOOP_LINEAR
		b.add_node(n, _noeud(n))
		b.add_node("ou_" + n, AnimationNodeTimeSeek.new())
		b.connect_node("ou_" + n, 0, n)
		b.connect_node("choix", k + 1, "ou_" + n)
	b.connect_node("output", 0, "choix")
	j.get_parent().add_child(self)
	tree_root = b
	anim_player = get_path_to(j)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	active = true
	# une harde ne respire ni ne broute du même mouvement
	for n in autres:
		if not n in UNE_FOIS:
			set("parameters/ou_%s/seek_request" % n, hasard * j.get_animation(n).length)


func _noeud(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func sait_faire(g: String) -> bool:
	return g == "va" or _joueur.has_animation(g)


## g : « va » ou un geste sur place ; v : vitesse des pattes (m/s). fini : on la trouve déjà au bout du geste.
func jouer(g: String, v: float, delta: float, fini := false) -> void:
	if g != geste:
		var s := 0.0 if geste == "" or fini else float(FONDUS.get(geste + ">" + g, FONDUS.get(g, 0.4)))
		if g == "va":
			_v = clampf(v, float(_vitesses[0]), float(_vitesses[-1]))
		geste = g
		if s > 0.0:
			_echine.retenir()
		set("parameters/choix/transition_request", g)
		if fini:
			set("parameters/ou_%s/seek_request" % g, _joueur.get_animation(g).length)
		_regler(v, delta)
		advance(delta)
		if s > 0.0:
			_echine.fondre(s)
		return
	_regler(v, delta)
	advance(delta)
	_echine.avancer(delta)


func _regler(v: float, delta: float) -> void:
	if geste != "va":
		return
	var vers := v
	for k in _passages.size():             # elle choisit une allure et s'y tient, puis en change d'un trait
		var de := float(_passages[k][0])
		var a := float(_passages[k][1])
		_en_haut[k] = v > (lerpf(de, a, 0.3) if _en_haut[k] else lerpf(de, a, 0.75))
		if v > de and v < a:
			vers = a if _en_haut[k] else de
	_v = move_toward(_v, lerpf(_v, vers, 1.0 - exp(-7.0 * delta)), (2.0 + 1.2 * v) * delta)      # une foulée pour passer d'une allure à l'autre
	var ou := clampf(_v, float(_vitesses[0]), float(_vitesses[-1]))
	set("parameters/pas/blend_position", ou)
	_phase = fposmod(_phase + v / foulee(ou) * delta, 1.0)
	set("parameters/cadence/seek_request", _phase)


## Longueur d'une boucle au tour v.
func foulee(v: float) -> float:
	for k in range(1, _vitesses.size()):
		if v < float(_vitesses[k]):
			return lerpf(float(_foulees[k - 1]), float(_foulees[k]), clampf(inverse_lerp(float(_vitesses[k - 1]), float(_vitesses[k]), v), 0.0, 1.0))
	return float(_foulees[-1])
