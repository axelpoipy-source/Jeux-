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
		if d.length() > 0.02:
			_cap = lerp_angle(_cap, atan2(d.x, d.y), 1.0 - exp(-10.0 * delta))
	_avant = p
	if _allure < 0.15 and "regard" in double and double.regard != Vector2.ZERO:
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
	if a == "marche" and _allure < 0.05:
		a = "repos"
	# les gens : au pas, au trot ou à la course selon leur vraie vitesse, avec un peu de marge pour ne pas hésiter
	if _joueur.has_animation("trot") and (a in ["marche", "course"] or (a == "repos" and _allure > 0.35)):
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
		_joueur.play(a, 0.25 if a != "vol" else 0.0)
		if a in ["repos", "vol", "nage", "broute"]:
			_joueur.seek(_hasard * _joueur.current_animation_length)
	# le pied reste où il se pose : la cadence suit le chemin parcouru
	_joueur.speed_scale = 1.0
	if a in ["marche", "trot", "course", "nage"]:
		_joueur.speed_scale = clampf(_allure * _joueur.current_animation_length / float(_pas.get("marche" if a == "nage" else a, 1.45)), 0.35, 3.0)


var _ne := Time.get_ticks_msec()
