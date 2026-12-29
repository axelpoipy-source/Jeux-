extends Node3D
## Une chose qui vit, bouge ou change : personnage, bête, feu, bâtiment posé. Elle suit son double de la carte plate :
## même place, même geste. Sans modèle, elle garde son dessin, debout face à la caméra.

const GESTES := {"marche": "marche", "course": "course", "fuite": "course", "idle": "repos", "assis": "assis", "accroupi": "assis",
	"idle_couche": "couche", "vol": "vol", "plane": "plane", "nage": "nage"}
var vue: Node3D
var double: Node2D
var modele := ""
var _corps: Node3D = null
var _joueur: AnimationPlayer = null
var _dessin: Sprite3D = null
var _avant := Vector2.INF
var _cap := 0.0
var _allure := 0.0
var _feu: OmniLight3D = null
var _flammes: Array = []
var _hasard := 0.0
var _pas: Dictionary = {}              # mètres parcourus par une boucle de chaque allure
var _tombe := false


func configurer(v: Node3D, o: Node2D) -> void:
	vue = v
	double = o
	if "membre_id" in o:
		modele = "femme" if "feuille" in o and str(o.feuille()).contains("femme") else "homme"
	else:
		modele = vue.modele_de(o.def, o.position)
	if modele != "" and ResourceLoader.exists("res://assets/modeles/%s.glb" % modele):
		_corps = vue.scene(modele, not "def" in o or o.def.has("comportement"))
		add_child(_corps)
		var js := _corps.find_children("*", "AnimationPlayer", true, false)
		if not js.is_empty():
			_joueur = js[0]
			for a in _joueur.get_animation_list():
				_joueur.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["tombe", "attaque"] else Animation.LOOP_LINEAR
			_pas = Donnees.vue3d_allures.get(modele, {"marche": 1.45, "course": 2.9})
			_bete = "def" in o and _joueur.has_animation("couche") and o.def.has("comportement")
			if _bete:
				_echine = Echine.new()
				_corps.find_children("*", "Skeleton3D", true, false)[0].add_child(_echine)
			_hasard = float(absi(hash(double.get_instance_id())) % 1000) / 1000.0
	else:
		_dessin = Sprite3D.new()
		add_child(_dessin)
	if "def" in o and o.def.has("flammes"):
		_allumer()


func _allumer() -> void:
	_feu = OmniLight3D.new()
	_feu.light_color = Color("ff9440")
	_feu.omni_range = 10.0
	_feu.omni_attenuation = 1.1
	_feu.position = Vector3(0, 0.85, 0)
	add_child(_feu)
	for k in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qm.center_offset = Vector3(0, 0.5, 0)
		q.mesh = qm
		var fm: ShaderMaterial = vue.matiere("flamme").duplicate()
		fm.set_shader_parameter("graine", k * 3.7)
		fm.set_shader_parameter("force", 0.8)
		q.material_override = fm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3([0.0, 0.13, -0.12][k], 0.10, [0.0, 0.1, -0.08][k])
		q.scale = Vector3(0.95, 1.25, 1.0) * [1.0, 0.72, 0.66][k]
		add_child(q)
		_flammes.append(q)


func suivre(delta: float) -> void:
	visible = double.visible
	if not visible:
		return
	var p: Vector2 = double.position
	position = vue.vers3(p)
	if "_hauteur_vol" in double:
		position.y += double._hauteur_vol / vue.U
		if double.def.has("aquatique"):
			position.y = maxf(position.y + 0.12, vue.eau(p) - 0.10 - 0.05 * float(double.def["aquatique"].get("profondeur_px", [3])[0]))
		elif str(double.def.get("comportement", {}).get("type", "")) == "voler":
			position.y += float(double.def["comportement"].get("hauteur_px", [60])[0]) / vue.U
	if _avant != Vector2.INF and delta > 0.0:
		var d := p - _avant
		var v: float = d.length() / vue.U / delta
		_allure = lerpf(_allure, v if v < 20.0 else 0.0, 1.0 - exp(-12.0 * delta))
		if _bete:
			_mener(p, delta)
		elif d.length() > 0.02:
			_cap = lerp_angle(_cap, atan2(d.x, d.y), 1.0 - exp(-10.0 * delta))
	_avant = p
	if not _bete and _allure < 0.15 and "regard" in double and double.regard != Vector2.ZERO:
		_cap = lerp_angle(_cap, atan2(double.regard.x, double.regard.y), 1.0 - exp(-7.0 * delta))
	if _corps:
		_corps.rotation.y = _cap
		_animer()
	elif _dessin and "sprite" in double and double.sprite != null:
		vue.regler_dessin(_dessin, double.sprite)
	if _feu:
		var vif: bool = not double.eteint and double.chantier.is_empty()
		_feu.visible = vif
		_feu.light_energy = 1.6 + 0.25 * sin(Time.get_ticks_msec() * 0.011) + 0.15 * sin(Time.get_ticks_msec() * 0.027)
		for q in _flammes:
			q.visible = vif


func _animer() -> void:
	if _joueur == null or not "sprite" in double or double.sprite == null:
		return
	if "abattue" in double and double.abattue:
		if not _tombe:
			_tombe = true
			_joueur.speed_scale = 1.0
			_joueur.play("tombe", 0.08)
			if Time.get_ticks_msec() - _ne > 1500:
				return
			_joueur.seek(9.0, true)           # déjà à terre quand on arrive
		return
	_tombe = false
	var nom := str(double.sprite.animation).trim_suffix("_face").trim_suffix("_dos")
	var a: String = GESTES.get(nom, "repos")
	if _bete and a in ["marche", "course", "repos"]:
		a = _allure_de_bete()
	elif a == "marche" and _allure < 0.05:
		a = "repos"
	# les gens : au pas, au trot ou à la course selon leur vraie vitesse, avec un peu de marge pour ne pas hésiter
	if not _bete and _joueur.has_animation("trot") and (a in ["marche", "course"] or (a == "repos" and _allure > 0.35)):
		var d: Dictionary = vue.conf["demarche"]
		var h := 0.25 if _joueur.current_animation == "marche" else -0.25
		a = "marche" if _allure < float(d["trot_des_m_s"]) + h else ("trot" if _allure < float(d["course_des_m_s"]) else "course")
	if "_bond" in double and (double._bond > 0.0 or double._ramasse > 0.0) and _joueur.has_animation("attaque"):
		a = "attaque"
	elif a == "repos" and _joueur.has_animation("broute") and "_peur" in double and double._peur == "calme" and double._charge.is_empty() and not double.epuise:
		# tranquille, elle broute un moment, relève la tête, recommence : chacune à son heure
		if fmod(Time.get_ticks_msec() * 0.001 + _hasard * 40.0, 23.0 + 9.0 * _hasard) < 13.0:
			a = "broute"
	if not _joueur.has_animation(a):
		a = "repos" if _joueur.has_animation("repos") else str(_joueur.get_animation_list()[0])
	if _joueur.current_animation != a:
		# d'une allure à l'autre, les pattes gardent leur place dans le pas
		var phase := _joueur.current_animation_position / maxf(_joueur.current_animation_length, 0.01) if _joueur.current_animation in ["marche", "trot", "course"] else -1.0
		_joueur.play(a, (0.4 if _bete else 0.25) if a != "vol" else 0.0)
		if phase >= 0.0 and a in ["marche", "trot", "course"]:
			_joueur.seek(phase * _joueur.current_animation_length)
		if a in ["repos", "vol", "nage", "broute"]:
			_joueur.seek(_hasard * _joueur.current_animation_length)
	# le pied reste où il se pose : la cadence suit le chemin parcouru
	_joueur.speed_scale = 1.0
	if a in ["marche", "trot", "course", "nage"]:
		_joueur.speed_scale = clampf(maxf(_allure, absf(_tourne) * 0.25) * _joueur.current_animation_length / float(_pas.get("marche" if a == "nage" else a, 1.45)), 0.3, 3.0)


var _ne := Time.get_ticks_msec()


# ------------------------------------------------------------------ les bêtes à quatre pattes
## La bête du jeu à plat change de cap d'un coup. Celle qu'on voit la suit comme un vrai corps : elle prend de l'élan,
## freine, tourne en avançant sur une courbe, la tête d'abord, puis l'encolure, le dos et la croupe. Réglé dans
## data/vue3d.json « betes ».
const Echine := preload("res://scripts/vue3d/echine_3d.gd")
var _bete := false
var _echine: SkeletonModifier3D
var _ici := Vector2.INF                # où l'on voit la bête (unités du monde)
var _vit := 0.0                        # sa vitesse (m/s), vers son cap
var _tourne := 0.0                     # sa vitesse de rotation (rad/s)
var _voulue := Vector2.ZERO            # vitesse de la bête du jeu, lissée (m/s)


func _mener(p: Vector2, delta: float) -> void:
	var c: Dictionary = vue.conf["betes"]
	var saut: float = p.distance_to(_avant) / vue.U
	if _ici == Vector2.INF or saut > 2.0 or double.abattue:
		if _ici == Vector2.INF or saut > 2.0:
			_ici = p
			_voulue = Vector2.ZERO
			_vit = 0.0
			_cap = atan2(double.regard.x, double.regard.y) if double.regard != Vector2.ZERO else _hasard * TAU
		_ici = _ici.lerp(p, 1.0 - exp(-3.0 * delta))
		_poser(delta, 0.0)
		return
	_voulue = _voulue.lerp((p - _avant) / vue.U / delta, 1.0 - exp(-9.0 * delta))
	var ecart: Vector2 = (p - _ici) / vue.U
	var but: Vector2 = _voulue + ecart * float(c["rattrape"])
	var allant := but.length()
	var taille: float = clampf(float(_pas.get("marche", 1.0)), 0.3, 2.2)
	var tete := 0.0
	var vers := _cap
	var bouge := _voulue.length() > 0.12 or ecart.length() > 0.35 + 0.15 * taille
	if bouge and allant > 0.05:
		vers = atan2(but.x, but.y)
	elif double.regard != Vector2.ZERO:
		vers = atan2(double.regard.x, double.regard.y)
	var reste := angle_difference(_cap, vers)
	if not bouge:
		allant = 0.0
		tete = clampf(reste, -1.1, 1.1)
		if absf(reste) < float(c["tete_seule"]):         # elle tourne la tête, les pattes ne bougent pas
			reste = 0.0
		else:                                            # elle se retourne à petits pas, en avançant un peu
			allant = 0.22 * taille
	else:
		# trop de travers : elle ralentit d'abord, puis prend le virage
		allant *= clampf(1.15 - absf(reste) / float(c["travers"]), 0.12, 1.0)
		tete = clampf(reste * 0.7, -0.8, 0.8)
	var monte := float(c["elan"]) * (0.5 + 0.35 * taille)
	_vit = move_toward(_vit, allant, (monte if allant > _vit else float(c["frein"])) * delta)
	# plus elle va vite, plus le virage est large
	var tourne_max := minf(float(c["tourne"]) / sqrt(taille), float(c["penche"]) / maxf(_vit, 0.4))
	var voulu := clampf(reste * 3.2, -tourne_max, tourne_max)
	_tourne = lerpf(_tourne, voulu, 1.0 - exp(-float(c["souplesse"]) * delta))
	_cap = wrapf(_cap + _tourne * delta, -PI, PI)
	_ici += Vector2(sin(_cap), cos(_cap)) * _vit * delta * vue.U
	# jamais bien loin de sa vraie place
	ecart = (p - _ici) / vue.U
	var libre := float(c["ecart_max"])
	if ecart.length() > libre:
		_ici += ecart * (1.0 - libre / ecart.length()) * (1.0 - exp(-6.0 * delta)) * vue.U
	_allure = _vit
	_poser(delta, tete)


func _poser(delta: float, tete: float) -> void:
	var h := position.y
	position = vue.vers3(_ici)
	position.y = position.y if _hauteur_nulle() else h
	# l'échine suit la courbe ; à toute allure, le corps se penche vers l'intérieur
	var l: float = clampf(float(_pas.get("marche", 1.0)), 0.3, 2.2)
	_echine.courbe = lerpf(_echine.courbe, clampf(_tourne * l * 0.42 / maxf(_vit, 0.7), -0.75, 0.75), 1.0 - exp(-7.0 * delta))
	_echine.tete = lerpf(_echine.tete, tete, 1.0 - exp(-5.0 * delta))
	_corps.rotation.z = lerpf(_corps.rotation.z, clampf(-_tourne * _vit * 0.045, -0.22, 0.22), 1.0 - exp(-6.0 * delta))
	# le corps suit la pente du terrain
	var a: Vector2 = Vector2(sin(_cap), cos(_cap)) * l * 0.4 * vue.U
	_corps.rotation.x = lerpf(_corps.rotation.x, clampf(atan2(vue.vers3(_ici - a).y - vue.vers3(_ici + a).y, l * 0.8), -0.5, 0.5), 1.0 - exp(-8.0 * delta))


func _hauteur_nulle() -> bool:
	return double._hauteur_vol == 0.0


## Au pas, au trot ou au galop selon sa vitesse : on change d'allure quand les pattes iraient trop vite.
func _allure_de_bete() -> String:
	var c: Dictionary = vue.conf["betes"]
	var ici := _joueur.current_animation
	if _vit < 0.05 and absf(_tourne) < 0.25:
		return "repos"
	var v := maxf(_vit, absf(_tourne) * 0.2)
	var pas := float(_pas.get("marche", 1.0)) * float(c["pas_par_s"]) * (1.12 if ici == "marche" else 0.92)
	if v < pas:
		return "marche"
	if _joueur.has_animation("trot") and v < float(_pas.get("trot", 1.6)) * float(c["trot_par_s"]) * (1.12 if ici == "trot" else 0.92):
		return "trot"
	return "course"
