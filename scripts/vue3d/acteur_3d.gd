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
var _bati: Node3D = null               # sur un chantier : le bâtiment qui monte, sa forme pâle par-dessus
var _monte: Array = []                 # ses matières
var _haut := 1.0
var _rayon := 0.0                      # un corps qui bouge : sa demi-largeur et sa demi-longueur (m)
var _demi := 0.0
var _part := 0.0
var rythme := 1                         # il se montre une image sur tant (vue_3d.gd « _recenser »)
var rang := 0
var attente := 0.0
var _etats: Array = []                 # vide, à moitié, plein : les mêmes modèles, plus ou moins garnis


func configurer(v: Node3D, o: Node2D) -> void:
	vue = v
	double = o
	_quidam = "sprite" in o and "_decl" in o and not "def" in o and not "membre_id" in o
	if "membre_id" in o or _quidam:
		modele = corps_de(o)
	else:
		modele = vue.modele_de(o.def, o.position)
	if modele == "homme" and "_decl" in o and str(o._decl.get("feuille", "")).contains("femme"):
		modele = "femme"
	if modele != "" and ResourceLoader.exists("res://assets/modeles/%s.glb" % modele):
		_corps = vue.scene(modele, not "def" in o or o.def.has("comportement"))
		if modele in ["homme", "femme", "enfant"]:
			_habits = vue.robes.lire(o, modele)
			vue.robes.vetir(_corps, _habits)
		add_child(_corps)
		var rang_r := absi(hash(str(o.position)))
		if "def" in o and (not "chantier" in o or o.chantier.is_empty()) and vue.Rouage.vaut(vue, modele, rang_r, o):
			_corps.add_child(vue.Rouage.monter(vue, modele, rang_r, o))
		var js := _corps.find_children("*", "AnimationPlayer", true, false)
		if not js.is_empty():
			_joueur = js[0]
			for a in _joueur.get_animation_list():
				_joueur.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["tombe", "attaque"] else Animation.LOOP_LINEAR
			_pas = Donnees.vue3d_allures.get(modele, {"marche": 1.45, "course": 2.9})
			if Demarche.sait(_joueur):
				_demarche = Demarche.new()
				_demarche.configurer(_joueur, _pas)
				_expression = Mimique.new()
				_expression.configurer(_corps.find_children("*", "Skeleton3D", true, false)[0], float(absi(hash(o.get_instance_id())) % 100) / 100.0)
				_mains = Mains.new()
				_mains.configurer(vue, _corps.find_children("*", "Skeleton3D", true, false)[0])
			_hasard = float(absi(hash([double.position.round(), modele])) % 1000) / 1000.0
			_bete = "def" in o and Allure.sait(_joueur) and o.def.has("comportement")
			_libre = not _bete and _demarche == null and "def" in o and (o.def.has("comportement") or o.def.has("aquatique"))
			if _bete:
				_echine = Echine.new()
				_corps.find_children("*", "Skeleton3D", true, false)[0].add_child(_echine)
				_train = Allure.new()
				_train.configurer(_joueur, _pas, _echine, _hasard)
		if vue.existe(modele + "_e1"):
			_etats = [_corps]
			for k in 2:
				_etats.append(vue.scene("%s_e%d" % [modele, k + 1]))
				add_child(_etats[-1])
	elif "def" in o and not str(o.def.get("id", "")) in vue.conf["invisibles"]:
		_dessin = Sprite3D.new()
		add_child(_dessin)
	if "chantier" in o and not o.chantier.is_empty():
		_ouvrir_chantier()
	if "def" in o and o.def.get("flammes", []).any(func(f): return not str(f["type"]).begins_with("fumee")):
		_allumer()
	elif "def" in o and o.def.has("lumiere"):
		_eclaircir(o.def["lumiere"])
	if _corps != null and "def" in o and not o.def.has("comportement") and not o.def.has("aquatique"):
		var b: AABB = vue.maillage(modele).get_aabb()
		if b.size.y >= float(vue.conf["decor"]["devant"]["arbre_m"]) - 0.6:
			_masse = AABB(b.position, b.size * Vector3(1.0, 0.90, 1.0))
	var fume: Node3D = vue.vapeur(str(o.def.get("id", ""))) if "def" in o else null
	if fume != null:
		add_child(fume)
	if _bete or _demarche:
		for mi in _corps.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.mesh.get_aabb()
			_rayon = maxf(_rayon, b.size.x * 0.42) if _bete else 0.24
			_demi = maxf(_demi, b.size.z * 0.5 - _rayon) if _bete else 0.0
	elif modele != "" and "def" in o and not o.def.has("comportement") and not o.def.has("aquatique"):
		var b: Basis = vue.pose_de(o.def, modele, o.position, Vector3.ZERO).basis if o.chantier.is_empty() and not o.est_bati() else Basis.IDENTITY
		for c in (_etats if not _etats.is_empty() else [_corps]):
			c.basis = b
		_cap = b.get_euler().y
		rotation.y = -float(o.tour)
		_leger = vue.leger(o.def) if o.chantier.is_empty() and not o.est_bati() else 0
		_assise = Basis(Vector3.UP, rotation.y) * b
		laisser_la_place()


var _leger := 0                        # une pierre, un buisson : il s'écarte de ce qui pèse plus que lui
var _assise := Basis.IDENTITY


## Pose sa forme là où rien ne la mord : hors du mur qu'on vient de monter.
func laisser_la_place() -> void:
	vue.formes.retirer(double.get_instance_id())
	if _leger > 0:
		double.ecart_3d = vue.formes.ecart(str(double.def.get("id", "")), modele, double.position, _assise)
	vue.formes.poser(double.get_instance_id(), modele, double.position + double.ecart_3d, _assise, double, _leger)


var _habits: Dictionary = {}
var _loin := false
var _revoir := 0.0


## De loin, un maillage allégé ; de temps en temps, on regarde s'il s'est changé.
func eloigner(d: float) -> void:
	_pattes_nettes = d < float(vue.conf["betes"]["nettes_m"])
	_s_effacer(d)
	if _habits.is_empty():
		return
	var c: Dictionary = vue.conf["habits"]
	var loin: bool = d > float(c["loin_m"]) * vue.finesse + (-2.0 if _loin else 2.0)
	var h := _habits
	if vue.horloge > _revoir and ("membre_id" in double or _quidam):
		_revoir = vue.horloge + float(c["revoir_s"])
		h = vue.robes.lire(double, modele)
	if loin != _loin or h != _habits:
		_loin = loin
		_habits = h
		vue.robes.vetir(_corps, h, loin)


var _pale := 1.0
var _pales: Array = []


## Une bête ou quelqu'un tout contre l'objectif laisse voir derrière : il pâlit, puis revient.
func _s_effacer(d: float) -> void:
	if modele == "" or double == vue.partie.humain or not ("def" in double and double.def.has("comportement") or not "def" in double):
		return
	var yeux: bool = vue.regard.part > 0.5     # par ses yeux, on regarde les gens et les bêtes en face : ils ne pâlissent que contre le visage
	var pres := maxf(0.45, _demi * 0.6) if yeux else maxf(1.3, _demi + 0.9)
	var veut := clampf((d - pres) / (0.4 if yeux else 1.0), 0.12, 1.0)
	if veut >= 1.0 and _pale >= 1.0 or absf(veut - _pale) < 0.01:
		return
	_palir(move_toward(_pale, veut, 0.12))


func _palir(part: float) -> void:
	_pale = part
	if _pale >= 1.0:
		for x in _pales:
			if is_instance_valid(x[0]):
				x[0].set_surface_override_material(x[1], x[3])
		_pales.clear()
		return
	if _pales.is_empty():
		for mi in _corps.find_children("*", "MeshInstance3D", true, false):
			for k in mi.mesh.get_surface_count():
				var avant: Material = mi.get_surface_override_material(k)
				var mt: ShaderMaterial = vue.decor._pali(mi.get_active_material(k))
				if mt != null:
					mi.set_surface_override_material(k, mt)
					_pales.append([mi, k, mt, avant])
	for x in _pales:
		x[2].set_shader_parameter("efface", _pale)


var _cache := false                     # ce bâtiment est entre la caméra et le personnage
var _masse := AABB()                    # la place que prend un bâtiment assez haut pour cacher quelqu'un ; vide sinon


## Un bâtiment qui vient entre la caméra et le personnage pâlit, puis revient (data/vue3d.json « decor » « devant »).
func degager_la_vue(oeil: Vector3, lui: Vector3, delta: float, chercher: bool) -> void:
	if chercher:
		_cache = false
		var antre: bool = modele.begins_with("grotte") and lui != Vector3.INF and (lui - position).dot((lui - oeil) * Vector3(1, 0, 1)) < 0.0
		if not antre and lui != Vector3.INF and position.distance_to(lui) < oeil.distance_to(lui) + _masse.size.length():
			var t := _corps.global_transform.affine_inverse()
			var m := _masse.grow(0.25 if _pale < 1.0 else 0.0)
			for q in [lui, lui - Vector3(0, 0.8, 0)]:             # de la poitrine aux pieds
				_cache = _cache or m.intersects_segment(t * oeil, t * q.move_toward(oeil, 0.5)) != null
	if not _cache and _pale >= 1.0:
		return
	var c: Dictionary = vue.conf["decor"]["devant"]
	var veut := float(c["bati_reste"]) if _cache else 1.0
	if _pale != veut:
		_palir(move_toward(_pale, veut, delta / float(c["fondu_s"])))


## Rien n'y bouge jamais : un coffre, un four éteint.
func inerte() -> bool:
	return not _quidam and _joueur == null and _feu == null and _bati == null and "def" in double and not double.def.has("comportement") and not double.def.has("aquatique")


func avancer(delta: float) -> void:
	if _joueur != null and _demarche == null and _train == null and _joueur.active and _joueur.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_joueur.advance(delta)


## Un être vivant ne se recalcule que quand il est arrivé là où le dernier calcul le mène.
func arrive() -> bool:
	return not (_bete or _libre) or position.is_equal_approx(_pose)


## Entre deux images où il se recalcule, un être vivant un peu loin continue sur sa lancée : on ne le voit jamais figé une
## image sur deux.
func glisser(delta: float) -> void:
	if not visible or assise != null:
		return
	if _demarche != null:
		position += Vector3(_glisse.x, 0.0, _glisse.y) * delta
	elif _bete or _libre:
		position = _pose
		if _bete and _pattes_nettes:           # pas trop loin, ses pattes aussi bougent à chaque image
			_animer_la_bete(delta)
			_deja += delta


func vivant() -> bool:
	return _demarche != null or _bete or _libre


func petit() -> bool:
	return "def" in double and (double.def.has("aquatique") or _rayon < 0.16)


## Hors de l'image, le corps garde sa pose.
func animer(oui: bool) -> void:
	if _joueur != null and _demarche == null and _train == null and _joueur.active != oui:
		_joueur.active = oui
	if _joueur != null and _demarche == null and _train == null:              # vu de loin, il ne change de pose que quand on le déplace
		var seul := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if rythme > 1 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		if _joueur.callback_mode_process != seul:
			_joueur.callback_mode_process = seul
	if _corps != null and _anime != oui:                 # ni l'échine, ni les mains, ni les doigts
		_anime = oui
		_corps.process_mode = Node.PROCESS_MODE_INHERIT if oui else Node.PROCESS_MODE_DISABLED


var _anime := true


## Homme, femme ou enfant : le corps de quelqu'un de la tribu.
static func corps_de(o: Node) -> String:
	var f := str(o.feuille()) if o.has_method("feuille") else (str(o._decl.get("feuille", "")) if "_decl" in o and not "membre_id" in o else "")
	return "enfant" if f.contains("enfant") else ("femme" if f.contains("femme") else "homme")


## L'enfant a grandi : son corps est à refaire.
func perime() -> bool:
	return ("membre_id" in double or _quidam) and modele != corps_de(double)


## Le bâtiment à venir, pâle ; ce qui est déjà déposé le fait monter du sol, en vraie matière.
func _ouvrir_chantier() -> void:
	var r: Dictionary = vue.carte.camp.recette(str(double.chantier.get("recette", "")))
	var nom: String = vue.modele_de(Donnees.objets.get(str(r.get("place_objet", "")), {}), double.position)
	if nom == "":
		return
	var pale: Node3D = vue.scene(nom)
	vue.palir(pale)
	add_child(pale)
	_bati = vue.scene(nom)
	add_child(_bati)
	for mi in _bati.find_children("*", "MeshInstance3D", true, false):
		_haut = maxf(_haut if not _monte.is_empty() else 0.1, mi.mesh.get_aabb().end.y)
		for k in mi.mesh.get_surface_count():
			var mt: Material = mi.mesh.surface_get_material(k)
			if mt is ShaderMaterial:
				mt = mt.duplicate()
				mi.set_surface_override_material(k, mt)
				_monte.append(mt)
	if _dessin:
		_dessin.visible = false


var _vu_pendu := 0
var _pendus: Array = []


## Les outils rangés au râtelier pendent à ses chevilles : deux courts l'un sous l'autre, un long tout seul.
func _pendre() -> void:
	_vu_pendu = hash(double.contenu)
	for x in _pendus:
		x.queue_free()
	_pendus = []
	var c: Dictionary = vue.conf["ratelier"]
	var col := 0
	var dessus := false                     # la cheville du haut de cette colonne porte déjà un outil court
	for long in [false, true]:
		for id in double.contenu:
			var nom := "tenu_" + str(id)
			if not vue.existe(nom):
				continue
			var b: AABB = vue.maillage(nom).get_aabb()
			if (b.size.y > float(c["court_m"])) != long:
				continue
			for i in int(double.contenu[id]):
				if long and dessus:
					col += 1
					dessus = false
				if col >= int(c["colonnes"]):
					return
				var m: Node3D = vue.scene(nom)
				_corps.add_child(m)
				var haut: float = c["rangs_y"][1 if dessus else 0]
				m.position = Vector3(float(c["x0"]) + col * float(c["pas"]) - b.get_center().x, haut + 0.05 - b.end.y if not long else maxf(haut + 0.05 - b.end.y, 0.03 - b.position.y), float(c["z"]) - b.get_center().z)
				_pendus.append(m)
				if long or dessus:
					col += 1
					dessus = false
				else:
					dessus = true


var _noir := false


## Un bâtiment à l'électricité que rien n'alimente garde ses fenêtres noires (scripts/courant.gd).
func _couper_le_courant() -> void:
	if _corps == null or not "def" in double or not double.def.get("sprite", {}).has("nuit") or vue.carte.cite == null:
		return
	var c: Node = vue.carte.cite.courant
	var noir: bool = c.connu() and not (c.tourne(double) or c.bloc(double).has("carburant") or c.bloc(double).is_empty())
	if noir == _noir:
		return
	_noir = noir
	for mi in _corps.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			var mt: Material = mi.mesh.surface_get_material(k)
			if mt == vue.matiere("bati"):
				mt = mt.duplicate()
				mt.set_shader_parameter("allume", 0.0)
				mi.set_surface_override_material(k, mt if noir else null)


func _batir(delta: float) -> void:
	_part = move_toward(_part, vue.part_batie(double) if not double.chantier.is_empty() else 1.0, delta * 0.7)
	_bati.visible = _part > 0.0
	for mt in _monte:
		mt.set_shader_parameter("monte", position.y + _haut * _part)


func _allumer() -> void:
	_feu = OmniLight3D.new()
	_feu.light_color = Color("ff9440")
	_feu.omni_range = 10.0
	_feu.omni_attenuation = 1.1
	_feu.position = Vector3(0, 0.85, 0)
	add_child(_feu)
	# un feu de camp, ou la petite mèche d'une lampe : sa taille et sa hauteur (data/vue3d.json « flammes »)
	var f: Array = vue.conf["flammes"].get(str(double.def.get("id", "")), [1.0, 0.10])
	_feu.set_meta("force", clampf(float(f[0]) * 2.2, 0.0, 1.0))
	_feu.omni_range = lerpf(5.5, 10.0, _feu.get_meta("force"))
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
		q.position = Vector3([0.0, 0.13, -0.12][k] * float(f[0]), float(f[1]), [0.0, 0.1, -0.08][k] * float(f[0]))
		q.scale = Vector3(0.95, 1.25, 1.0) * [1.0, 0.72, 0.66][k] * float(f[0])
		add_child(q)
		_flammes.append(q)


## Le jour qui tombe dans une grotte, par sa bouche ou par un trou de la voûte ; ou une petite lampe, qui veille la nuit.
func _eclaircir(l: Dictionary) -> void:
	_jour = OmniLight3D.new()
	_jour.omni_range = float(l.get("rayon_px", 100)) / 16.0 * 1.25
	_jour.set_meta("force", float(l.get("energie", 1.0)))
	_jour.set_meta("nuit", float(l.get("nuit", 0.12)) if l.get("selon_jour", false) else -1.0)
	add_child(_jour)
	if not l.get("selon_jour", false):
		_jour.light_color = Color("ffb060")
		_jour.position = Vector3(0, 0.6, 0)
		return
	var puits: bool = modele != ""
	_jour.light_color = Color("cfe2ff")
	_jour.omni_attenuation = 0.7
	_jour.position = Vector3(0, 2.6, 0.3) if puits else Vector3(0, 1.7, 1.2)
	_jour.shadow_enabled = true
	for k in 3 if puits else 2:                 # le faisceau, sa poussière
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qm.center_offset = Vector3(0, 0.5, 0)
		q.mesh = qm
		var mt := ShaderMaterial.new()
		mt.shader = load("res://assets/shaders/relief/rayon.gdshader")
		mt.set_shader_parameter("graine", k * 2.3)
		mt.set_shader_parameter("penche", [0.10, -0.06, 0.02][k])
		mt.set_shader_parameter("force", 0.26 if puits else 0.30)
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3([0.0, 0.25, -0.3][k], 0.05, [0.0, 0.2, -0.15][k] + (0.0 if puits else 0.7))
		q.scale = Vector3([2.0, 1.1, 1.3][k], 4.6, 1.0) if puits else Vector3([4.2, 2.8][k], 3.0, 1.0)
		add_child(q)
		_flammes.append(q)
	if not puits:
		_ouvrir_sur_le_jour()


var _jour: OmniLight3D = null
var _dehors: MeshInstance3D = null      # le plein jour dans la bouche de la grotte, pour qui regarde par les yeux du personnage


func _ouvrir_sur_le_jour() -> void:
	_dehors = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.4, 4.2)
	_dehors.mesh = qm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.82, 1.0])
	g.colors = PackedColorArray([Color("f6f7ea"), Color("e6edd2"), Color(0.72, 0.80, 0.70, 0.55), Color(0.5, 0.6, 0.6, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.62)
	t.fill_to = Vector2(0.5, 0.14)
	t.width = 128
	t.height = 128
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.albedo_texture = t
	_dehors.material_override = mt
	_dehors.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dehors.position = Vector3(0, 0.8, -0.1)
	_dehors.visible = false
	add_child(_dehors)


func suivre(delta: float) -> void:
	if _jour != null:
		var nuit: float = vue.nuit
		var n: float = _jour.get_meta("nuit")
		var part := lerpf(1.0, n * 0.5, nuit) if n >= 0.0 else maxf(nuit, float(vue.sous_terre))
		_jour.light_energy = float(_jour.get_meta("force")) * 1.5 * part
		_jour.visible = part > 0.02
		if _dehors != null:
			_dehors.visible = vue.regard.part > 0.5
			_dehors.material_override.albedo_color = Color(1.35, 1.35, 1.35) * maxf(part, 0.06)
			_dehors.material_override.albedo_color.a = 1.0
		if n >= 0.0:
			for q in _flammes:
				q.material_override.set_shader_parameter("jour", part)
	visible = double.visible and (not _quidam or double.modulate.a > 0.35) and not (_quidam and double.get("_sommeil") != null and double._sommeil.dedans()) and _entre_dans_sa_hutte() < 0.85
	if _quidam and visible and assise == null:
		_en_armes()
	if not visible:
		return
	var p: Vector2 = double.position
	if _demarche:
		_promener(p, delta)
		return
	if _bete:
		_mener(p, delta)
		_avant = double.position         # elle a pu le faire venir vers elle : ce n'est pas un pas de sa part
		_animer_la_bete(maxf(0.0, delta - _deja))
		_deja = 0.0
		return
	if _libre:
		_accompagner(p, delta)
		_avant = p
		_corps.rotation.y = _cap
		_animer()
		return
	if _leger > 0:
		p += double.ecart_3d
	position = vue.vers3(p)
	position.y = vue.pied_a(p) if not ("def" in double and double.def.has("aquatique")) else vue.hauteur(p)      # le poisson passe sous le pont
	if _bati:
		_batir(delta)
	if "contenu" in double and double.def.get("camp") is Dictionary and double.def["camp"].has("colonnes_x") and hash(double.contenu) != _vu_pendu:
		_pendre()
	if not _etats.is_empty() and double.sprite != null:
		var e := maxi(0, ["vide", "moyen", "plein"].find(str(double.sprite.animation)))
		for k in 3:
			_etats[k].visible = k == e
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
	_couper_le_courant()
	if _feu:
		var vif: bool = not double.eteint and double.chantier.is_empty()
		_feu.visible = vif
		_feu.light_energy = (1.6 + 0.25 * sin(vue.horloge * 11.0) + 0.15 * sin(vue.horloge * 27.0)) * float(_feu.get_meta("force"))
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
	var a: String = _geste_voulu()
	if a == "marche" and _allure < 0.05:
		a = "repos"
	a = _occupation(a)
	if not _joueur.has_animation(a):
		a = "repos" if _joueur.has_animation("repos") else str(_joueur.get_animation_list()[0])
	if _joueur.current_animation != a:
		_joueur.play(a, 0.3 if a != "vol" else 0.16)            # il ouvre ses ailes
		if a in ["repos", "vol", "nage", "broute", "marche"]:
			_joueur.seek(_hasard * _joueur.current_animation_length)
	# le pied reste où il se pose, la nageoire pousse : la cadence suit le chemin parcouru
	_joueur.speed_scale = 1.0
	if a in ["marche", "nage"]:
		_joueur.speed_scale = clampf(maxf(_allure, absf(_tourne) * 0.1 * float(a == "nage")) * _joueur.current_animation_length / float(_pas.get("marche", 1.45)), 0.3, 3.0)


func _geste_voulu() -> String:
	return GESTES.get(str(double.sprite.animation).trim_suffix("_face").trim_suffix("_dos"), "repos")


## Il mord ; ou, tranquille, il broute un moment, relève la tête, recommence : chacun à son heure.
func _occupation(a: String) -> String:
	if "_bond" in double and (double._bond > 0.0 or double._ramasse > 0.0) and _joueur.has_animation("attaque"):
		return "attaque"
	if a == "repos" and _joueur.has_animation("broute") and "_peur" in double and double._peur == "calme" and double._charge.is_empty() and not double.epuise:
		if fmod(vue.horloge + _hasard * 40.0, 23.0 + 9.0 * _hasard) < 13.0:
			return "broute"
	return a


var _ne := Time.get_ticks_msec()


# ------------------------------------------------------------------ les gens
## Le corps suit celui du jeu à plat avec un peu d'inertie : il prend son élan, ralentit avant de s'arrêter, se penche en
## avant quand il accélère, en arrière quand il freine et vers l'intérieur d'un virage. Réglé dans data/vue3d.json
## « demarche ».
const Demarche := preload("res://scripts/vue3d/demarche_3d.gd")
var _demarche: AnimationTree = null
var _marche := 0.0                     # ce qu'il enjambe lève son pied (m)
var _glisse := Vector2.ZERO            # vitesse du corps (m/s)
var _but := Vector2.INF                # où était son double à l'image d'avant
var _elan := 0.0                       # accélération lissée (m/s²)
var _vire := 0.0                       # rotation lissée (rad/s)


var _inertie := 0.0                    # secondes que met le corps à suivre


func _promener(p: Vector2, delta: float) -> void:
	if assise != null:
		_tenir_assis(delta)
		return
	var c: Dictionary = vue.conf["demarche"]
	p.y += _leve
	var entre := _entre_dans_sa_hutte()
	if entre > 0.0:                        # il se baisse, passe la porte et disparaît à l'intérieur ; au réveil, il en ressort
		p = p.lerp(double._sommeil.lit_ou, smoothstep(0.0, 0.9, entre))
	if _ici == Vector2.INF or _ici.distance_to(p) > 8.0 * vue.U:      # il a changé d'endroit d'un coup (chargement, porte)
		_ici = p
		_but = p
		_glisse = Vector2.ZERO
	var avant := _allure
	if delta > 0.0:
		# un ressort sans rebond : pas de départ ni d'arrêt d'un coup
		# dans l'eau il a plus d'élan ; il l'acquiert et le perd peu à peu, sinon il bondit d'un mètre en touchant la rive
		_inertie = lerpf(_inertie, float(vue.conf["nage"]["inertie_s"] if _nage else c["inertie_s"]), 1.0 - exp(-3.0 * delta)) if _inertie > 0.0 else float(c["inertie_s"])
		var w := 2.0 / _inertie
		# résolu exactement, le but avançant à vitesse égale pendant l'image : une image longue ne change rien à son retard
		var v: Vector2 = (p - _but) / vue.U / delta if _but != Vector2.INF and _but.distance_to(p) < 6.0 * vue.U else Vector2.ZERO
		var de: Vector2 = _but if v != Vector2.ZERO else p
		var z: Vector2 = (_ici - de) / vue.U + v * 2.0 / w
		var z1: Vector2 = _glisse - v + z * w
		var e := exp(-w * delta)
		_ici = p + ((z + z1 * delta) * e - v * 2.0 / w) * vue.U
		_glisse = v + (z1 - (z + z1 * delta) * w) * e
		_allure = _glisse.length()
		_elan = lerpf(_elan, clampf((_allure - avant) / delta, -9.0, 9.0), 1.0 - exp(-7.0 * delta))
	_but = p
	position = vue.vers3(_ici)
	var tribu := "franchit" in double
	_marche = lerpf(_marche, vue.formes.marche(_ici, double.franchit if tribu else 0.0), 1.0 - exp(-13.0 * delta))
	var y: float = (vue.pied_a(_ici) if not vue.carte.gen.dedans(_ici) else vue.carte.gen.haut_piece(_ici, vue.carte.interieurs.etages.cote(double))) + _marche + _leve / vue.U
	var saute: bool = tribu and double.en_l_air
	if tribu:
		_dans_l_eau(delta)
		if vue.carte.eau_a(_ici) != 0 and not vue.carte.sur_pont(_ici):
			y = maxf(y, vue.surface(_ici) - vue.NAGE_M + 0.03 * sin(vue.horloge * 1.7 + _hasard * 9.0) * _flotte)
		if saute:
			y = maxf(y, double.altitude)
		if saute != _sautait:          # le pied quitte ou retrouve le sol sans à-coup, même sur une pente
			_sautait = saute
			_rattrape = clampf(position.y - y, -0.6, 0.6)
		_rattrape *= exp(-16.0 * delta)
		y += _rattrape
	position.y = y
	if _quidam and vue.eau(_ici) - position.y > 1.0:       # sans pont, une troupe passe l'eau profonde debout sur ses radeaux
		position.y = vue.surface(_ici) + float(vue.conf["mains"]["fonds"]["radeau"])
	if _quidam and _coucher():
		_demarche.jouer("tombe", 0.0, delta, 0.999 * _chute)
		_mains.tenir("")
		return
	var barque := "" if _quidam else _embarquer()
	var occupe: bool = double.has_method("occupe") and double.occupe()
	var vers := _cap
	if _allure > 0.25:
		vers = atan2(_glisse.x, _glisse.y)
	elif occupe and double.geste_vers is Vector2 and double.geste_vers.distance_to(p) > 1.0:
		vers = atan2(double.geste_vers.x - _ici.x, double.geste_vers.y - _ici.y)     # face à ce qu'il travaille
	elif "_arbre" in double and is_instance_valid(double._arbre) and double._main != null and double._main.visible:
		vers = atan2(double._arbre.position.x - _ici.x, double._arbre.position.y - _ici.y)
	elif double.has_meta("vivant") and double.get_meta("vivant")["vers"].distance_to(p) > 1.0:
		vers = atan2(double.get_meta("vivant")["vers"].x - _ici.x, double.get_meta("vivant")["vers"].y - _ici.y)      # face à qui il parle
	elif "regard" in double and double.regard != Vector2.ZERO:
		vers = atan2(double.regard.x, double.regard.y)
	elif _quidam:
		var q := _regarde()
		if q != Vector2.ZERO:
			vers = atan2(q.x, q.y)
	var par_ses_yeux: bool = tribu and vue.regard.est(double)
	if par_ses_yeux and not occupe and not _nage and barque == "" and (double.pousse != Vector2.ZERO or _allure < 0.25):
		vers = vue.lacet + PI              # on voit par ses yeux : son corps fait face à ce qu'il regarde
	# il se tourne en y mettant du corps : vite mais jamais d'un coup
	var voulu := clampf(angle_difference(_cap, vers) * float(c["tourne"]), -_tourne_max(c), _tourne_max(c))
	_vire = lerpf(_vire, voulu, 1.0 - exp(-14.0 * delta))
	_cap = wrapf(_cap + _vire * delta, -PI, PI)
	if par_ses_yeux:
		_cap = lerp_angle(_cap, vers, 1.0 - exp(-12.0 * delta))
	var penche := clampf(_elan * 0.022, -0.10, 0.14) + 0.55 * smoothstep(0.0, 0.35, entre)
	var cote := clampf(-_vire * _allure * 0.016, -0.17, 0.17)
	_corps.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, penche) * Basis(Vector3.BACK, cote)
	var a := _geste_du_corps(occupe)
	var ou := -1.0
	if barque != "":
		a = "ramer" if _allure > 0.2 else "ramer_repos"
	elif _leve_monte:
		a = "grimper"
	elif tribu and double.saut_s >= 0.0:
		a = "saut_elan" if double.saut_elan else "saut"
		ou = double.part_du_saut()
	elif _nage or _sort_s > 0.0:
		a = _geste_dans_l_eau()
		ou = _ou
	elif _allure > 0.22 and not a.begins_with("couch") and not (_quidam and _ou >= 0.0):
		a = "va"
	elif (occupe or _quidam or a == "coucher") and _ou >= 0.0:
		ou = _ou
	_demarche.jouer(a, _allure, delta, ou)
	_expression.miroir = _mains.occupee()
	_expression.jouer(str(double.get_meta("vivant")["geste"]) if double.has_meta("vivant") and a != "va" and a != "couche" and ou < 0.0 else "", delta)
	_mains.geste = a
	_mains.instant = ou
	_mains.tenir("pagaie" if barque != "" else ("" if a.begins_with("couch") or _nage or _sort_s > 0.0 else _tenu()))
	if a == "va" and double.has_method("empreinte_en"):
		_marquer()


func _entre_dans_sa_hutte() -> float:
	return double._sommeil.part() if "_sommeil" in double and double._sommeil != null and double._sommeil.dedans() and not _quidam else 0.0


var _sautait := false
var _rattrape := 0.0                   # ce qui reste d'un écart de hauteur, vite effacé (m)
var _nage := false
var _flotte := 0.0                     # de 0 à 1 : porté par l'eau
var _entre_s := 0.0                    # secondes qui restent de l'entrée dans l'eau, de la sortie
var _sort_s := 0.0


func _tourne_max(c: Dictionary) -> float:
	return float(vue.conf["nage"]["tourne_max"] if _nage else c["tourne_max"])


## L'eau lui arrive au ventre : il s'allonge sur l'eau et nage ; dès qu'il a pied, il se redresse.
func _dans_l_eau(delta: float) -> void:
	var n: Dictionary = vue.conf["nage"]
	if double.nage != _nage:
		_nage = double.nage
		if _nage:
			_entre_s = float(n["entre_s"]) * (1.0 - clampf(_sort_s / float(n["sort_s"]), 0.0, 1.0))
			_sort_s = 0.0
		elif vue.carte.eau_a(double.position) != 0:
			_sort_s = float(n["sort_s"]) * (1.0 - clampf(_entre_s / float(n["entre_s"]), 0.0, 1.0))
			_entre_s = 0.0
		if vue.carte.effets != null:
			vue.carte.effets.emettre("plouf_3d", double.position)
	_entre_s = maxf(0.0, _entre_s - delta)
	_sort_s = maxf(0.0, _sort_s - delta)
	_flotte = move_toward(_flotte, 1.0 if _nage else 0.0, delta * 1.5)


func _geste_dans_l_eau() -> String:
	var n: Dictionary = vue.conf["nage"]
	_ou = -1.0
	if _sort_s > 0.0:
		_ou = minf(0.999, 1.0 - _sort_s / float(n["sort_s"]))
		return "sort_eau"
	if _entre_s > 0.0:
		_ou = minf(0.999, 1.0 - _entre_s / float(n["entre_s"]))
		return "entre_eau"
	if _allure < 0.22:
		return "surplace"
	return "crawl" if _allure > (float(n["brasse"]) + float(n["crawl"])) / 2.0 else "brasse"


## Posé là d'un coup, immobile, tourné vers « vers » : il n'y est pas venu en marchant.
func placer(vers: Vector2) -> void:
	_ici = double.position
	_avant = _ici
	_glisse = Vector2.ZERO
	_allure = 0.0
	_elan = 0.0
	_vire = 0.0
	_cap = atan2(vers.x, vers.y)


# ------------------------------------------------------------------ habitants, soldats, cavaliers
var _quidam := false                   # un passant ou un soldat : ni membre de la tribu, ni objet de la carte
var assise: Node3D = null              # sa monture ou son char le porte (vehicules_3d.gd)
var cocher := false
var _leve := 0.0                       # de combien d'unités il est au-dessus du sol : une butte, une échelle
var _leve_monte := false
var _chute := 0.0
var _anneaux: Array = []               # à ses pieds : l'ennemi, celui qu'on a choisi


## Où il regarde quand il ne marche pas.
func _regarde() -> Vector2:
	if "_voulu" in double:
		return double._voulu.get("vers", Vector2.ZERO)
	if "_porteur" in double and double._porteur != null and not double._porteur._but.is_empty() and double._porteur._jet >= 0.0:
		return double.cite._pos(double._porteur._but) - double.position
	var v := str(double._vue) if "_vue" in double else ""
	return Vector2(0, 1) if v == "face" else (Vector2(0, -1) if v == "dos" else (Vector2(-1, 0) if double.sprite.flip_h else Vector2(1, 0)))


## Le coup de son arme à l'instant où il en est, sa joie, ou le seau qu'il lance.
func _geste_du_quidam() -> String:
	if "_porteur" in double and double._porteur != null and double._porteur._jet >= 0.0:
		_ou = clampf(double._porteur._jet / float(Outillage.reglages("jeter_seau")["duree"]), 0.0, 0.999)
		return "jeter_seau"
	if not "_bouclier" in double:
		return ""
	var v: Dictionary = double._voulu
	if float(v.get("part", -1.0)) >= 0.0:
		_ou = clampf(float(v["part"]), 0.0, 0.999)
		var m := str(double._mouvement())
		m = str(vue.conf["mains"]["gestes"].get(m, m))
		return m if _joueur.has_animation(m) else "coup_court"
	return "joie" if v.get("joie", false) else ""


## Tombé : il bascule en arrière et reste étendu.
func _coucher() -> bool:
	var r: float = absf(double.sprite.rotation) / (PI / 2.0)
	if r < 0.01 or not "_voulu" in double:
		return false
	_chute = minf(1.0, r)
	_corps.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, -deg_to_rad(86.0) * _chute * _chute)
	position.y += 0.13 * _chute
	for a in _anneaux:
		a.visible = false
	return true


## Son bouclier au bras, son étendard au dos, l'anneau à ses pieds.
func _en_armes() -> void:
	if not "_bouclier" in double:
		return
	var v: Dictionary = double._voulu
	_leve = float(v.get("haut", 0.0))
	_leve_monte = float(v.get("grimpe", 0.0)) > 0.0
	_mains.bouclier("bouclier_%d" % int(v["blason"]) if double._bouclier != null else "")
	if v.has("etendard") and not has_meta("etendard"):
		set_meta("etendard", true)
		var os := _corps.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var a := BoneAttachment3D.new()
		a.bone_name = "torse"
		os.add_child(a)
		var e: Node3D = vue.scene("etendard_%d" % int(v["etendard"]), true)
		a.add_child(e)
		e.transform = os.get_bone_global_rest(os.find_bone("torse")).affine_inverse() * Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0.05, 0.75, -0.19))
	if double.choisi or v.get("ennemi", false) or not _anneaux.is_empty():
		if _anneaux.is_empty():
			_anneaux = [vue.effets.anneau("fruit_2", 0.52, 0.10), vue.effets.anneau("ciel_4", 0.62, 0.07)]
			for a in _anneaux:
				add_child(a)
		_anneaux[0].visible = v.get("ennemi", false)
		_anneaux[1].visible = double.choisi


## En selle ou debout dans un char : le corps suit sa monture, les bras suivent son arme.
func _tenir_assis(delta: float) -> void:
	var a := _geste_du_quidam()
	var ou := _ou if a != "" and a != "joie" else -1.0
	_corps.basis = Basis.IDENTITY
	if cocher:
		if a == "" or a == "joie":
			a = "guider" if a == "" else "joie"
	else:
		a = str({"": "selle", "joie": "selle", "estoc": "selle_estoc", "lancer": "selle_estoc", "tir_arc": "selle_tir"}.get(a, "selle_taille"))
	_demarche.jouer(a, 0.0, delta, ou)
	_mains.geste = "tir_arc" if a == "selle_tir" else a
	_mains.instant = ou
	_mains.tenir(_tenu())
	if "_voulu" in double:
		_mains.bouclier("bouclier_%d" % int(double._voulu["blason"]) if double._bouclier != null else "")


var _pieds: Array = []                 # le squelette, puis les deux chevilles
var _au_sol := [true, true]


## Où est sa tête, telle qu'on la voit : couché, elle n'est plus au-dessus de ses pieds.
func ou_est_la_tete() -> Vector3:
	var l := _corps.find_children("*", "Skeleton3D", true, false)
	if l.is_empty():
		return global_position
	var k: int = l[0].find_bone("tete")
	return (l[0].global_transform * l[0].get_bone_global_pose(k)).origin if k >= 0 else global_position


## Une empreinte là où le pied vient vraiment de se poser.
func _marquer() -> void:
	if _pieds.is_empty():
		var sk: Skeleton3D = _corps.find_children("*", "Skeleton3D", true, false)[0]
		_pieds = [sk, sk.find_bone("pied.g"), sk.find_bone("pied.d")]
	for k in 2:
		var q: Vector3 = _pieds[0].global_transform * _pieds[0].get_bone_global_pose(_pieds[k + 1]).origin
		var h := q.y - global_position.y
		if h > 0.17:
			_au_sol[k] = false
		elif h < 0.125 and not _au_sol[k]:
			_au_sol[k] = true
			q += Vector3(sin(_cap), 0, cos(_cap)) * 0.07
			double.empreinte_en(Vector2(q.x, q.z) * vue.U + vue.origine, -(_cap + PI), 1 if k == 0 else -1)


const Mains := preload("res://scripts/vue3d/mains_3d.gd")
const Mimique := preload("res://scripts/vue3d/expression_3d.gd")
var _expression: SkeletonModifier3D = null      # ses gestes quand il parle (scripts/ames.gd)
var _mains: SkeletonModifier3D = null
var _ou := -1.0                        # où en est son geste
var _coque: Node3D = null              # l'embarcation sous lui
var _nom_coque := ""
var _toile: Node3D = null
var _hisse := 1.0


## Le geste du corps pour ce que fait son double : le mouvement de son outil, sinon le geste demandé.
func _geste_du_corps(occupe: bool) -> String:
	_ou = -1.0
	var sp: AnimatedSprite2D = double.sprite if "sprite" in double else null
	if sp == null:
		return "repos"
	if "_couche" in double and double._couche:
		if _entre_dans_sa_hutte() > 0.0:
			return "repos"
		if double._sommeil != null and double._sommeil.part() < 0.999:
			_ou = double._sommeil.part() * 0.999
			return "coucher"
		return "couche"
	if double.has_meta("vivant"):
		var v: Dictionary = double.get_meta("vivant")
		if v["pose"] != "" or v["geste"] == "joie":
			return "joie" if v["pose"] == "" else str(v["pose"])
		return "repos"
	if _quidam:
		var g := _geste_du_quidam()
		if g != "":
			return g
	var nom := str(sp.animation).trim_suffix("_face").trim_suffix("_dos")
	if nom.begins_with("outil_"):
		nom = nom.trim_prefix("outil_")
		_ou = fposmod((sp.frame + sp.frame_progress) / maxf(1.0, sp.sprite_frames.get_frame_count(sp.animation)), 1.0)
	elif occupe and "geste_voulu" in double:
		nom = double.geste_voulu
	var a: String = GESTES.get(nom, vue.conf["mains"]["gestes"].get(nom, nom))
	if a in ["marche", "course"] or not _joueur.has_animation(a):
		a = "repos"
	if occupe and _ou < 0.0 and "geste_total" in double and _joueur.has_animation(a):
		# un nombre entier de tours : le dernier s'achève avec le geste
		var n := maxf(1.0, roundf(double.geste_total / _joueur.get_animation(a).length))
		_ou = fposmod(double.geste_part() * n, 1.0) if double.geste_part() < 0.999 else 0.999
	return a


## Ce que son double a en main.
func _tenu() -> String:
	if "_outil_main" in double and double._outil_main != null and double._outil_main.visible:
		return double._outil_id
	if _quidam:
		if "_outil" in double:                 # un soldat et son arme ; la torche de celui qui met le feu
			return "torche" if double.has_meta("torche") else str(double._outil)
		if "_porteur" in double and double._porteur != null:
			return "seau_plein" if double._porteur._plein else "seau_vide"
		return ""
	if "outil" in double and "_main" in double and double._main != null and double._main.visible:
		return double.outil                    # un voisin au travail
	return ""


## Sur l'eau : l'embarcation le porte, elle suit son cap et danse un peu. Renvoie son nom, ou "".
func _embarquer() -> String:
	var eau := double.get_node_or_null("DansLEau")
	var b: String = str(eau.bateau) if eau != null else ""
	if b == "":
		if _coque != null:
			_coque.queue_free()
			_coque = null
			_nom_coque = ""
		return ""
	var nom := b + ("_voile" if eau.voile_hissee() else "")
	if nom != _nom_coque and vue.existe(nom):
		if _coque != null:
			_coque.queue_free()
		_coque = vue.scene(nom, true)
		add_child(_coque)
		_nom_coque = nom
		_toile = null
		if nom.ends_with("_voile"):
			_toile = vue.scene("toile_" + b, true)
			_coque.add_child(_toile)
			var q: Array = vue.conf["mains"]["vergues"][b]
			_toile.position = Vector3(q[0], q[1], q[2])
	var t: float = vue.horloge + _hasard * 9.0
	var danse := 0.022 * sin(t * 1.3)
	position.y = maxf(vue.surface(_ici), vue.pied_a(_ici)) + danse + float(vue.conf["mains"]["fonds"].get(b, 0.1))
	if _toile != null and is_instance_valid(_toile):
		# la voile qui viendrait se mettre entre lui et nos yeux remonte à sa vergue
		var vers_oeil: Vector3 = vue.camera.global_position - global_position
		var face := Vector2(sin(_cap), cos(_cap)).dot(Vector2(vers_oeil.x, vers_oeil.z).normalized())
		_hisse = lerpf(_hisse, 1.0 - smoothstep(-0.15, 0.45, face) * 0.88, 1.0 - exp(-3.0 * get_process_delta_time()))
		_toile.scale = Vector3(1, _hisse, lerpf(0.35, 1.0, _hisse))
	if _coque != null:
		_coque.position = Vector3(0, -float(vue.conf["mains"]["fonds"].get(b, 0.1)), 0)
		_coque.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, 0.018 * sin(t * 1.1 + 1.0) - _elan * 0.01) * Basis(Vector3.BACK, 0.022 * sin(t * 0.9))
	return b


# ------------------------------------------------------------------ les bêtes à quatre pattes
## La bête du jeu à plat change de cap d'un coup. Celle qu'on voit la suit comme un vrai corps : elle prend de l'élan,
## freine, tourne en avançant sur une courbe, la tête d'abord, puis l'encolure, le dos et la croupe. Réglé dans
## data/vue3d.json « betes ».
const Echine := preload("res://scripts/vue3d/echine_3d.gd")
const Allure := preload("res://scripts/vue3d/allure_3d.gd")
var _bete := false
var _libre := false                    # un oiseau, un poisson
var _train: AnimationTree = null       # ses allures
var _echine: SkeletonModifier3D
var _ici := Vector2.INF                # où l'on voit la bête (unités du monde)
var _vit := 0.0                        # sa vitesse (m/s), vers son cap
var _tourne := 0.0                     # sa vitesse de rotation (rad/s)
var _voulue := Vector2.ZERO            # vitesse de la bête du jeu, lissée (m/s)
var _file := Vector2.ZERO              # vitesse à laquelle on la voit se déplacer, poussées comprises (m/s)
var _partait := Vector2.ZERO           # la même, au calcul d'avant
var _monte_vite := 0.0                 # et s'élever
var _attend := 0.0                     # depuis quand la bête du jeu n'a pas bougé
var _pas_du_jeu := 0.0                 # le temps entre ses deux derniers pas
var _mesuree := Vector2.ZERO           # sa vitesse, mesurée de l'un à l'autre (m/s)
var _pattes_nettes := true
var _deja := 0.0                       # le temps déjà passé par ses pattes depuis le dernier calcul (s)
var _tire := Vector2.ZERO              # ce qui la ramène à sa vraie place (m/s)


## Où serait la bête du jeu à cet instant. Un peu loin, elle ne vit qu'une image sur deux, et plus loin quelques fois par
## seconde : entre deux de ses pas, on la suit sur sa lancée au lieu de l'attendre puis de la rattraper d'un bond.
func _suivre_le_jeu(p: Vector2, delta: float) -> Vector2:
	_attend += delta
	_partait = _file
	if p != _avant:
		_pas_du_jeu = minf(_attend, 0.5)
		_mesuree = ((p - _avant) / vue.U / maxf(_pas_du_jeu, 0.004)).limit_length(20.0)
		_attend = 0.0
	elif _attend > _pas_du_jeu * 1.6 + 0.02:
		_mesuree = Vector2.ZERO
	_voulue = _voulue.lerp(_mesuree, 1.0 - exp(-9.0 * delta))
	return p + _mesuree * minf(_attend, _pas_du_jeu) * vue.U


## Elle a changé d'endroit d'un coup (chargement, terrier) : on la pose là, sans la faire courir.
func _a_saute(p: Vector2) -> bool:
	return _ici == Vector2.INF or p.distance_to(_avant) / vue.U > 2.0 + 14.0 * minf(_attend, 0.5)


func _reposer(p: Vector2) -> void:
	_ici = p
	_voulue = Vector2.ZERO
	_mesuree = Vector2.ZERO
	_file = Vector2.ZERO
	_tire = Vector2.ZERO
	_sortie = Vector2.ZERO
	_ecarte_voulu = Vector2.ZERO
	_vit = 0.0
	_tourne = 0.0
	_attend = 0.0
	_monte_vite = 0.0
	_cap = atan2(double.regard.x, double.regard.y) if "regard" in double and double.regard != Vector2.ZERO else _hasard * TAU
	position = vue.vers3(_ici)
	position.y = _hauteur_voulue(p)
	_pose = position


func _mener(p: Vector2, delta: float) -> void:
	if _a_saute(p):
		_reposer(p)
		_poser(delta, 0.0)
		return
	if delta <= 0.0:
		return
	if double.abattue:
		_ici = _ici.lerp(p, 1.0 - exp(-3.0 * delta))
		_vit = 0.0
		_file = Vector2.ZERO
		_poser(delta, 0.0)
		return
	var tete := _conduire(_suivre_le_jeu(p, delta), delta, clampf(float(_pas.get("marche", 1.0)), 0.3, 2.2), 1.0)
	_poser(delta, tete)


## Elle avance vers « p » comme un vrai corps : élan, freinage, virage en avançant, la tête d'abord. Rend de combien elle
## tourne la tête.
func _conduire(p: Vector2, delta: float, taille: float, agile: float) -> float:
	var c: Dictionary = vue.conf["betes"]
	var ecart: Vector2 = (p - _ici) / vue.U
	# ce qui la gêne, un tronc ou une voisine : elle ralentit devant et prend le large, en tournant
	var gene := _gene(delta)
	var rejoint: Vector2 = ecart * float(c["rattrape"])
	if _voulue.length() > 0.3:             # partie un peu trop loin, elle ralentit et se laisse rejoindre : elle ne fait pas demi-tour
		var sens := _voulue.normalized()
		var long := rejoint.dot(sens)
		if long < 0.0:
			rejoint = (rejoint - sens * long) * 0.3 + sens * maxf(long, -0.75 * _voulue.length())
	var but: Vector2 = _voulue + rejoint + gene
	var allant := but.length()
	var tete := 0.0
	var vers := _cap
	var bouge := _voulue.length() > 0.12 or ecart.length() > (0.35 + 0.15 * taille if _vit < 0.05 else 0.12)
	# arrêtée un peu plus loin que la bête du jeu : elle ne fait pas demi-tour pour si peu, c'est l'autre qui la rejoint
	if _bete and bouge and _voulue.length() < 0.3 and ecart.length() < 3.0 and ecart.dot(Vector2(sin(_cap), cos(_cap))) < 0.3 * ecart.length() and vue.carte.libre(_ici, 3.0, double) and vue.carte.eau_a(_ici) == 0:
		bouge = false
		double.position = double.position.lerp(_ici, 1.0 - exp(-5.0 * delta))
		_avant = double.position
	if bouge and allant > 0.05:
		vers = atan2(but.x, but.y)
	elif "regard" in double and double.regard != Vector2.ZERO:
		vers = atan2(double.regard.x, double.regard.y)
	var reste := angle_difference(_cap, vers)
	# distancée, elle y met tout son corps : départ plus franc, virage plus serré
	var presse := clampf(ecart.length() - 0.6, 0.0, 1.3)
	if not bouge:
		allant = 0.0
		tete = clampf(reste, -1.1, 1.1)
		if absf(reste) < float(c["tete_seule"]) and absf(_tourne) < 0.3:         # elle tourne la tête, les pattes ne bougent pas
			reste = 0.0
		elif absf(reste) > 0.06:                         # elle se retourne à petits pas, en avançant un peu
			allant = 0.22 * taille * clampf(absf(reste) * 2.0, 0.3, 1.0)
	else:
		# trop de travers : elle ralentit d'abord, puis prend le virage
		allant *= clampf(1.15 - absf(reste) / float(c["travers"]), 0.12, 1.0)
		var contre := minf(0.0, gene.dot(Vector2(sin(_cap), cos(_cap))))
		allant = maxf(0.15 * taille * clampf(1.0 + contre, 0.0, 1.0), allant + contre)      # le nez contre un rocher, elle cesse d'avancer
		tete = clampf(reste * 0.7, -0.8, 0.8)
	var monte := float(c["elan"]) * (0.5 + 0.35 * taille) * (1.0 + 0.5 * presse)
	# lancée, elle freine d'autant plus fort que la place lui manque
	var place := maxf(0.3, ecart.dot(Vector2(sin(_cap), cos(_cap))))
	var freine := clampf((_vit * _vit - allant * allant) * 0.5 / place, float(c["frein"]), float(c["frein"]) * 2.3)
	_vit = move_toward(_vit, allant, (monte if allant > _vit else freine) * delta)
	# plus elle va vite, plus le virage est large
	var tourne_max := minf(float(c["tourne"]) * agile / sqrt(taille), float(c["penche"]) / maxf(_vit, 0.4)) * (1.0 + 0.6 * presse)
	var voulu := clampf(reste * 3.2, -tourne_max, tourne_max)
	_tourne = lerpf(_tourne, voulu, 1.0 - exp(-float(c["souplesse"]) * agile * (1.0 + presse) * delta))
	_cap = wrapf(_cap + _tourne * delta, -PI, PI)
	var avant := Vector2(sin(_cap), cos(_cap))
	# jamais bien loin de sa vraie place, jamais dans un tronc : elle y est ramenée par un élan, pas d'un bond, et jamais à
	# reculons
	var laisse := float(c["ecart_max"]) + 0.18 * _voulue.length()             # lancée, on lui laisse le temps de s'élancer
	var trop := ecart * (1.0 - laisse / ecart.length()) * 3.0 if ecart.length() > laisse else Vector2.ZERO
	var face := minf(0.0, gene.dot(avant))      # un tronc juste devant : elle ne peut pas reculer, elle le contourne
	if face < 0.0:
		gene -= avant.orthogonal() * face * (1.0 if gene.dot(avant.orthogonal()) >= 0.0 else -1.0)
	_tire = _tire.move_toward(_tire.lerp(trop + gene, 1.0 - exp(-12.0 * delta)), float(c["cote"]) * delta)
	var recule := minf(0.0, _tire.dot(avant))
	_file = avant * _vit + _tire - avant * recule
	var moyen := (_partait + _file) * 0.5
	_ici += (moyen - avant * minf(0.0, moyen.dot(avant))) * delta * vue.U      # elle a tourné entre-temps : toujours pas à reculons
	_allure = maxf(0.0, _file.dot(avant))
	return tete


var _pousse := 0
var _cherche := 0.0
var _sortie := Vector2.ZERO            # ce qui reste à faire pour sortir d'un arbre ou d'un rocher (unités)
var _ecarte_voulu := Vector2.ZERO      # la vitesse que lui donnent ses voisins (unités par seconde)
var _ecarte_image := -1
var _pose := Vector3.ZERO              # où la mettre à l'image suivante, quand elle ne se calcule qu'une image sur deux


## Écarté par un autre corps.
func pousser(v: Vector2, delta: float) -> void:
	if v == Vector2.ZERO or ("abattue" in double and double.abattue):
		return
	_pousse = 8                          # on l'a déplacé : son corps cherche encore où tenir pendant quelques images
	if not _bete:
		_ici += v
		return
	if _ecarte_image != vue._image:
		_ecarte_voulu = Vector2.ZERO
		_ecarte_image = vue._image
	_ecarte_voulu += v / maxf(delta, 0.001)
	if _allure < 0.6 and vue.carte.libre(double.position + v * 0.5, 3.0, double):
		double.position += v * minf(1.0, 4.0 * delta)
		_avant = double.position         # ce n'est pas un pas de sa part


## De quel côté et à quelle vitesse s'écarter (m/s) pour que le corps entier, pas seulement son milieu, reste hors des
## arbres, des rochers et des autres bêtes.
func _gene(delta: float) -> Vector2:
	if not _bete:
		return Vector2.ZERO
	if vue._image - _ecarte_image > 2:
		_ecarte_voulu = Vector2.ZERO
	_pousse = maxi(0, _pousse - 1)
	_cherche += delta
	if double.abattue:
		_sortie = Vector2.ZERO
	elif _cherche > (0.024 if _allure >= 0.05 or _pousse > 0 or _sortie != Vector2.ZERO else 0.3):      # arrêtée, elle regarde encore de temps en temps : un arbre a pu se poser là               # une image sur deux suffit
		_cherche = 0.0
		var s: Vector2 = Vector2(sin(_cap), cos(_cap)) * _demi * vue.U
		var ou := _ici
		for k in [0.0, 0.9, -0.9]:
			ou += vue.formes.sortie(ou + s * k, _rayon * 0.85 * vue.U, double) * 0.8
		var reste: Vector2 = vue.formes.sortie(ou, _rayon * 0.75 * vue.U, double)      # poussé d'un côté puis de l'autre, son milieu ne s'enfonce jamais pour autant
		if reste.length() > 0.22 * vue.U:
			ou += reste * (1.0 - 0.22 * vue.U / reste.length())
		_sortie = ou - _ici
	return ((_ecarte_voulu + _sortie * 8.0) / vue.U).limit_length(3.0)


func _poser(delta: float, tete: float) -> void:
	_montrer(vue.pied_a(_ici), 16.0, delta)
	# l'échine suit la courbe ; à toute allure, le corps se penche vers l'intérieur
	var l: float = clampf(float(_pas.get("marche", 1.0)), 0.3, 2.2)
	_echine.courbe = lerpf(_echine.courbe, clampf(_tourne * l * 0.42 / maxf(_vit, 0.7), -0.75, 0.75), 1.0 - exp(-7.0 * delta))
	_echine.tete = lerpf(_echine.tete, tete, 1.0 - exp(-4.0 * delta))
	_corps.rotation.y = _cap
	_corps.rotation.z = lerpf(_corps.rotation.z, clampf(-_tourne * _vit * 0.045, -0.22, 0.22), 1.0 - exp(-6.0 * delta))
	# le corps suit la pente du terrain
	var a: Vector2 = Vector2(sin(_cap), cos(_cap)) * l * 0.4 * vue.U
	_corps.rotation.x = lerpf(_corps.rotation.x, clampf(atan2(vue.vers3(_ici - a).y - vue.vers3(_ici + a).y, l * 0.8), -0.5, 0.5), 1.0 - exp(-8.0 * delta))


## Calculée une image sur deux, elle fait la moitié du chemin à celle-ci et l'autre moitié à la suivante (« glisser »).
func _montrer(y: float, vite: float, delta: float) -> void:
	var avant := _pose
	_pose = vue.vers3(_ici)
	_pose.y = _a_la_hauteur(avant.y, y, vite, delta)
	if avant.distance_squared_to(_pose) > 4.0:
		position = _pose
	elif rythme == 2:
		var d := (_partait - _file) * delta * 0.125            # sa vitesse change pendant ce temps : elle est un peu avant ou après la moitié
		position = (avant + _pose) * 0.5 + Vector3(d.x, 0.0, d.y)
	else:
		position = _pose


## Le sol monte et descend sous elle sans marche d'escalier.
func _a_la_hauteur(avant: float, vise: float, vite: float, delta: float) -> float:
	if delta <= 0.0 or absf(vise - avant) > 3.0:
		_monte_vite = 0.0
		return vise
	var y := lerpf(avant, vise, 1.0 - exp(-vite * delta))
	_monte_vite = (y - avant) / delta
	return y


func _animer_la_bete(delta: float) -> void:
	if not "sprite" in double or double.sprite == null:
		return
	if double.abattue:
		var deja := not _tombe and Time.get_ticks_msec() - _ne < 1500      # déjà à terre quand on arrive
		_tombe = true
		_train.jouer("tombe", 0.0, delta, deja)
		return
	_tombe = false
	var a := _geste_voulu()
	var pattes := maxf(_allure, absf(_tourne) * 0.25 * clampf(float(_pas.get("marche", 1.0)), 0.3, 1.6))
	if a in ["marche", "course", "repos"]:             # elle marche si on la voit avancer, quoi qu'en dise son dessin à plat
		a = "va" if pattes > (0.05 if _train.geste == "va" else 0.12) else "repos"
	a = _occupation(a)
	_train.jouer(a if _train.sait_faire(a) else "repos", pattes, delta)


# ------------------------------------------------------------------ oiseaux et poissons
## Au sol ou dans l'eau, il avance la tête la première et tourne en avançant ; en vol, il file sur une courbe et penche
## dans ses virages.
func _accompagner(p: Vector2, delta: float) -> void:
	if _a_saute(p):
		_reposer(p)
		return
	if delta <= 0.0:
		return
	var vole := _en_vol()
	var suit := _suivre_le_jeu(p, delta)
	if not vole:
		_conduire(suit, delta, 0.3, 1.5)
	else:
		_vit = _file.length()
		# un ressort sans rebond, qui ne demande jamais plus que ses ailes ne peuvent
		var w := 7.0
		var force: Vector2 = ((suit - _ici) / vue.U * w * w + (_voulue - _file) * 2.0 * w).limit_length(float(vue.conf["betes"]["ailes"]))
		# qui part du mauvais côté se tourne d'abord, et ne file que la tête devant
		var face := Vector2(sin(_cap), cos(_cap)).dot(force.normalized())
		if _file.length() < 2.5:
			force *= clampf(face, 0.04, 1.0)
		_file += force * delta
		_ici += (_partait + _file) * 0.5 * delta * vue.U
		_allure = _file.length()
		var va: Vector2 = _file if _allure > 1.5 else _voulue
		var vers := atan2(va.x, va.y) if va.length() > 0.3 else _cap
		var vif := 6.0 if _allure > 2.5 else 11.0
		_tourne = lerpf(_tourne, clampf(angle_difference(_cap, vers) * 6.0, -vif, vif), 1.0 - exp(-14.0 * delta))
		_cap = wrapf(_cap + _tourne * delta, -PI, PI)
	_corps.rotation.z = lerpf(_corps.rotation.z, clampf(-_tourne * 0.28, -0.6, 0.6) if vole else 0.0, 1.0 - exp(-5.0 * delta))
	_montrer(_hauteur_voulue(_ici), 9.0, delta)


func _en_vol() -> bool:
	return not double.def.has("aquatique") and (double._hauteur_vol > 0.0 or str(double.def.get("comportement", {}).get("type", "")) == "voler")


func _hauteur_voulue(p: Vector2) -> float:
	if double.def.has("aquatique"):                # il passe sous le pont
		return maxf(vue.hauteur(p) + 0.12, vue.eau(p) - 0.10 - 0.05 * float(double.def["aquatique"].get("profondeur_px", [3])[0]))
	var y: float = vue.pied_a(p) + double._hauteur_vol / vue.U
	if str(double.def.get("comportement", {}).get("type", "")) == "voler":
		y += float(double.def["comportement"].get("hauteur_px", [60])[0]) / vue.U
	return y
