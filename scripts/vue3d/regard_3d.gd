extends Node
## Regarder le monde en 3D par les yeux du personnage : toujours, et seulement, en survie (Axel, 2 janvier : « mets le jeu
## uniquement en première personne en survie »), si on veut en créatif, qui a aussi sa caméra libre : elle vole où l'on veut
## pendant que le personnage attend. Ce que vise le point du milieu : scripts/vue3d/visee_3d.gd. Réglages :
## data/vue3d.json « yeux » et « libre ».

var vue: Node3D
var visee := preload("res://scripts/vue3d/visee_3d.gd").new()
var impose := false                   # un essai qui veut la survie telle qu'on la joue (les autres la regardent du dehors)
var libre := false
var part := 0.0                       # 0 : la caméra le suit de dehors ; 1 : on voit par ses yeux
var lieu := Vector2.ZERO              # caméra libre : sa place (unités du monde)
var haut := 2.0                       # et son altitude (m)
var tangage := 0.0                    # vers où l'on lève les yeux (radians, vers le haut)
var _penche := 0.0                    # de combien il baisse les yeux de lui-même vers ce qu'il fait
var _vole := Vector3.ZERO             # vitesse de la caméra libre (m/s)
var _tete := Vector3(0, 1.55, 0)      # où sont ses yeux, par rapport à ses pieds
var _recul := 0.0
var _ombre: MeshInstance3D = null      # l'ombre de sa tête quand on ne la voit pas
var _os: Skeleton3D = null
var _os_de: Node3D = null
var _sans_main := 9.0                 # secondes depuis que le joueur a tourné le regard lui-même
var _lachee := false                  # Alt : la souris rendue pour toucher les boutons
var _vraie_souris := false
var _voulait := false
var _appui := Vector2.INF
var _glisse := 0.0
var _viseur: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visee.vue = vue


func _exit_tree() -> void:
	if tenue():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ------------------------------------------------------------------ choisir
func veut_yeux() -> bool:
	return obligatoire() or Etat.option("yeux")


## En survie, pas d'autre vue que la sienne.
func obligatoire() -> bool:
	return not Etat.creatif and (impose or not vue.partie.forcer_3d)


func choisir_yeux(oui: bool) -> void:
	fermer_libre()
	if obligatoire():
		return
	Etat.regler_option("yeux", oui)
	_lachee = false
	if oui:
		tangage = -0.08


## Voit-on par ses yeux en ce moment ? Partout, sauf au-dessus de la cité et au loin, devant une ville qu'on assiège.
func yeux() -> bool:
	var p: Node = vue.partie
	return not libre and vue.active and veut_yeux() and not p.vue_haute and is_nan(p.regard_trace.x) and vue.regarde == null \
		and p.humain != null and p.hud != null and p.hud.visible


## Ce membre est celui par les yeux de qui l'on regarde.
func est(h: Node2D) -> bool:
	return part > 0.0 and h == vue.partie.humain


func ouvrir_libre() -> void:
	var p: Node = vue.partie
	if libre or not Etat.creatif or not vue.active or p.vue_haute:
		return
	if not vue.carte.au_grand_air(p.humain.position):
		p.hud.phrase_au_dessus(Langue.t("La caméra libre se prend dehors."), p.humain)
		return
	p.humain.annuler()
	var c: Vector3 = vue.camera.position
	lieu = Vector2(c.x, c.z) * vue.U + vue.origine
	haut = c.y
	tangage = vue.camera.rotation.x
	_penche = 0.0
	_vole = Vector3.ZERO
	_lachee = false
	libre = true
	vue.carte.regard = lieu


func fermer_libre() -> void:
	if not libre:
		return
	libre = false
	var p: Node = vue.partie
	if not p.vue_haute and vue.carte != null and is_instance_valid(vue.carte):
		vue.carte.regard = Vector2(NAN, NAN)
		if p.humain != null and lieu.distance_to(p.humain.position) > float(vue.conf["libre"]["loin_u"]):
			p._recadrer()


# ------------------------------------------------------------------ tourner les yeux
func regarde_seul() -> bool:
	return libre or part > 0.5


func tourner(d: Vector2) -> void:
	_sans_main = 0.0
	tangage += _penche                    # il reprend le regard là où il en est
	_penche = 0.0
	vue.lacet = wrapf(vue.lacet - d.x, -PI, PI)
	tangage = clampf(tangage - d.y, deg_to_rad(-84.0), deg_to_rad(84.0))


## Ce qu'il fait de lui-même, il le regarde : son regard va vers son travail, ou vers où ses pas le mènent.
func _suivre_des_yeux(h: Node2D, dt: float) -> void:
	_sans_main += dt
	if obligatoire():                      # le point du milieu est au joueur : rien ne le lui bouge
		_penche = lerpf(_penche, 0.0, 1.0 - exp(-4.0 * dt))
		return
	var vers := Vector2.ZERO
	var baisse := 0.0
	if h.occupe() and h.geste_vers is Vector2:
		vers = h.geste_vers - h.position
		baisse = -atan2(float(vue.conf["yeux"]["baisse_m"]), maxf(vers.length() / vue.U, 0.7)) - tangage
	elif h.pousse == Vector2.ZERO and (h.cible_objet != null or not is_nan(h.cible.x)):
		var a = vue._acteurs.get(h.get_instance_id())
		if a != null and a._allure > 0.4:
			vers = a._glisse
	if _sans_main < float(vue.conf["yeux"]["sans_main_s"]):
		return
	if vers.length() > 0.01:
		var l := atan2(-vers.x, -vers.y)
		if absf(angle_difference(vue.lacet, l)) > 0.25:
			vue.lacet = lerp_angle(vue.lacet, l, 1.0 - exp(-5.0 * dt))
	_penche = lerpf(_penche, minf(baisse, 0.0), 1.0 - exp(-4.0 * dt))


# ------------------------------------------------------------------ placer la caméra
## Après que la caméra de dehors a pris sa place : celle des yeux, ou la libre, la remplace. Renvoie vrai si elle l'a fait.
func poser(h: Node2D, dt: float) -> bool:
	if libre and (vue.partie.vue_haute or not Etat.creatif or not Etat.vivant or not vue.carte.au_grand_air(h.position)):
		fermer_libre()
	var c: Dictionary = vue.conf["yeux"]
	part = move_toward(part, 1.0 if yeux() else 0.0, dt / float(c["passe_s"]))
	var cam: Camera3D = vue.camera
	var loin := Transform3D(cam.basis, cam.position)
	if libre:
		_voler(dt)
		cam.position = Vector3((lieu.x - vue.origine.x) / vue.U, haut, (lieu.y - vue.origine.y) / vue.U)
		cam.basis = _vers()
		cam.fov = lerpf(cam.fov, float(vue.conf["libre"]["ouverture"]), 1.0 - exp(-6.0 * dt))
		_dire_ou(cam.position)
		return true
	if part <= 0.0:
		if _paupieres != null:
			_paupieres.visible = false
			_paupieres.color.a = 0.0
		if cam.fov != float(vue.conf["camera"]["ouverture"]):
			cam.fov = float(vue.conf["camera"]["ouverture"])
			_dire_ou(Vector3.INF)
		return false
	_suivre_des_yeux(h, dt)
	var a: Node3D = vue._acteurs.get(h.get_instance_id())
	var pieds: Vector3 = vue.vers3(h.position)
	if a != null and a._ici != Vector2.INF:
		pieds = a.position
		if _os_de != a or not is_instance_valid(_os):
			_cacher_sa_tete(false)      # celui d'avant retrouve la sienne
			_os_de = a
			var l: Array = a._corps.find_children("*", "Skeleton3D", true, false)
			_os = l[0] if not l.is_empty() else null
			_tete = Vector3(0, 1.55, 0)
		if _os != null and is_instance_valid(_os):
			var k := _os.find_bone("tete")
			if k >= 0:
				# la tête bouge à chaque pas, les yeux bien moins : sans cela on aurait le mal de mer
				var t: Vector3 = _sa_tete(k).origin - a.global_position
				_tete = _tete.lerp(t, 1.0 - exp(-float(c["tete_par_s"]) * dt))
	var devant := Vector3(-sin(vue.lacet), 0, -cos(vue.lacet))
	var oeil := pieds + _tete + Vector3(0, float(c["yeux_m"]), 0) + devant * (float(c["devant_m"]) + float(c["baisse_devant_m"]) * clampf(-sin(tangage + _penche), 0.0, 1.0) * (1.0 - _recul))      # qui baisse la tête l'avance
	_recul = move_toward(_recul, 1.0 if h.en_bateau() else 0.0, dt * 2.0)
	oeil += (Vector3.UP - devant) * float(c["rame_m"]) * _recul      # ses mains passent devant ses yeux quand il rame
	oeil.y = maxf(oeil.y, vue.surface(h.position) + 0.36) if vue.carte.eau_a(h.position) != 0 else oeil.y
	oeil.y = maxf(oeil.y, vue.hauteur(Vector2(oeil.x, oeil.z) * vue.U + vue.origine) + float(c["sol_m"]))      # couché, jamais sous l'herbe
	var d := smoothstep(0.0, 1.0, part)
	_fermer_les_yeux(h, dt)
	cam.position = loin.origin.lerp(oeil, d)
	cam.basis = Basis(loin.basis.get_rotation_quaternion().slerp(_vers().get_rotation_quaternion(), d))
	cam.fov = lerpf(float(vue.conf["camera"]["ouverture"]), float(c["ouverture"]), d)
	# en entrant dans sa tête, on ne voit ni cheveux ni visage de l'intérieur ; ses mains, tout près des yeux, restent entières
	var dedans := (pieds + _tete).distance_to(cam.position) < 0.8
	_cacher_sa_tete(dedans)
	cam.near = float(c["pres_m"]) if dedans else 0.1
	if part > 0.5:
		_dire_ou(cam.position)
	return part > 0.5


## Il dort : ses paupières se ferment, et se rouvrent quand il se lève.
var _paupieres: ColorRect = null

func _fermer_les_yeux(h: Node2D, dt: float) -> void:
	var clos: float = move_toward(_paupieres.color.a if _paupieres != null else 0.0, float(vue.conf["yeux"]["dort_noir"]) if h._couche else 0.0, dt * 0.8)
	if _paupieres == null:
		if clos <= 0.0:
			return
		_paupieres = ColorRect.new()
		_paupieres.color = Color(0.03, 0.02, 0.03, 0.0)
		_paupieres.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paupieres.set_anchors_preset(Control.PRESET_FULL_RECT)
		vue.partie.hud._racine.add_child(_paupieres)
		vue.partie.hud._racine.move_child(_paupieres, 0)
	_paupieres.color.a = clos
	_paupieres.visible = clos > 0.0


## Où est sa tête, même quand elle est repliée.
func _sa_tete(k: int) -> Transform3D:
	return _os.global_transform * _os.get_bone_global_pose(_os.get_bone_parent(k)) * _os.get_bone_rest(k)


## Sa tête se replie sur son cou, chapeau compris ; une forme qu'on ne voit pas garde son ombre entière.
func _cacher_sa_tete(oui: bool) -> void:
	if not is_instance_valid(_os) or not is_instance_valid(_os_de):
		return
	var k := _os.find_bone("tete")
	if k < 0:
		return
	_os.set_bone_pose_scale(k, Vector3.ONE * (0.001 if oui else 1.0))
	_os.set_bone_pose_position(k, _os.get_bone_rest(k).origin if not oui else Vector3.ZERO)      # et le cou rentre dans le col
	if not is_instance_valid(_ombre):
		_ombre = MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 16
		m.rings = 8
		_ombre.mesh = m
		_ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(_ombre)
	_ombre.visible = oui and _os_de.visible
	if oui:
		var o := _sa_tete(k)
		var b := _os.global_transform.basis.orthonormalized()
		_ombre.global_transform = Transform3D(b * Basis.from_scale(Vector3(0.19, 0.27, 0.22)), o.origin + b.y * 0.08)


func _vers() -> Basis:
	return Basis(Vector3.UP, vue.lacet) * Basis(Vector3.RIGHT, clampf(tangage + _penche, -1.5, 1.5))


## Ce qui s'efface devant la caméra s'efface bien moins quand c'est un œil : on est dans le paysage, pas derrière.
func _dire_ou(oeil: Vector3) -> void:
	if oeil == Vector3.INF:
		vue.camera.near = 0.1
		_cacher_sa_tete(false)
		RenderingServer.global_shader_parameter_set("devant_l_oeil", float(ProjectSettings.get_setting("shader_globals/devant_l_oeil")["value"]))
		return
	RenderingServer.global_shader_parameter_set("devant_l_oeil", float(vue.conf["yeux"]["feuilles_m"]))
	RenderingServer.global_shader_parameter_set("oeil_vu", oeil)
	# un « personnage » loin sous l'œil : aucune paroi n'est jamais entre les deux (saison.gdshaderinc le reconnaît à cela)
	RenderingServer.global_shader_parameter_set("heros_vu", oeil - Vector3(-sin(vue.lacet) * 0.1, 60.0, -cos(vue.lacet) * 0.1))


func _voler(dt: float) -> void:
	var c: Dictionary = vue.conf["libre"]
	var p: Node = vue.partie
	var d := Vector2.ZERO
	var vite := false
	var monte := 0.0
	if p.hud._panneau == null and not get_tree().paused:
		d = Input.get_vector("gauche", "droite", "haut", "bas")
		vite = Input.is_action_pressed("courir")
		if p.joystick != null and p.joystick.direction != Vector2.ZERO:
			d = p.joystick.direction
			vite = d.length() >= float(Donnees.joystick.get("course_au_dela", 0.92))
		monte = float(Input.is_action_pressed("sauter") or p.hud._bouton_saut.is_pressed()) - float(Input.is_physical_key_pressed(KEY_PAGEDOWN))
		monte += float(Input.is_physical_key_pressed(KEY_PAGEUP))
	var b := _vers()
	var sol: float = maxf(vue.hauteur(lieu), vue.eau(lieu))
	var v: float = float(c["vitesse"]) * (float(c["vite"]) if vite else 1.0) * clampf((haut - sol) / 8.0, 1.0, 2.5)
	_vole = _vole.lerp((b.z * d.y + b.x * d.x + Vector3.UP * clampf(monte, -1.0, 1.0)).limit_length(1.0) * v, 1.0 - exp(-7.0 * dt))
	lieu += Vector2(_vole.x, _vole.z) * vue.U * dt
	haut += _vole.y * dt
	sol = maxf(vue.hauteur(lieu), vue.eau(lieu))
	haut = clampf(haut, sol + float(c["bas_m"]), sol + float(c["haut_m"]))
	vue.carte.regard = lieu


# ------------------------------------------------------------------ souris et doigt
var tenue_pour_essai := false          # sans écran, la souris ne se capture pas : un essai fait comme si

func tenue() -> bool:
	return tenue_pour_essai or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## La souris tourne la tête, sans bouton à tenir, tant qu'aucune fenêtre n'en a besoin.
func veut_la_souris() -> bool:
	if vue.carte == null or not is_instance_valid(vue.carte) or not vue.active or vue.partie.humain == null or vue.partie.hud == null:
		return false
	var h: Node = vue.partie.hud
	return (libre or yeux()) and _vraie_souris and not _lachee and h.visible and h._panneau == null and h._anneau == null and not is_instance_valid(h.outils.bulle) \
		and not is_instance_valid(h._bulle_plan) and (yeux() or not h.trace.actif and vue.partie.placement.is_empty() and not h.outils.actif) and not get_tree().paused and get_window().has_focus()


func _process(_dt: float) -> void:
	var veut := veut_la_souris()
	if tenue() and not veut:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif veut and not tenue() and (not OS.has_feature("web") or not _voulait):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_voulait = veut
	_montrer_le_viseur(yeux() and vue.partie.hud._panneau == null and vue.partie.hud._anneau == null and not vue.partie.humain._couche or veut and tenue())


## Le tout premier à voir ce que fait la souris (hud.gd « _input »). Renvoie vrai si c'était pour lui.
func entree(e: InputEvent) -> bool:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_vraie_souris = false
		return false
	if e is InputEventMouse:
		_vraie_souris = e.device != InputEvent.DEVICE_ID_EMULATION
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ALT and (libre or yeux()):
		_lachee = not _lachee
		return true
	if not tenue():
		# dans le navigateur, Échap rend la souris ; un clic dans le paysage ou une touche la reprend
		if OS.has_feature("web") and veut_la_souris() and (e is InputEventKey and e.pressed and not e.echo and e.keycode != KEY_ESCAPE \
				or e is InputEventMouseButton and e.pressed and get_viewport().gui_get_hovered_control() == null):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return e is InputEventMouseButton
		return false
	var h: Node = vue.partie.hud
	var milieu: Vector2 = get_viewport().get_visible_rect().size / 2.0
	h._pointeur = milieu
	h._souris = true
	if e is InputEventMouseMotion:
		if not _sursaut(e.relative):
			tourner(e.relative * deg_to_rad(float(vue.conf["yeux"]["souris_degres"])))
		return true
	if e is InputEventMouseButton:
		e.position = milieu
		e.global_position = milieu
	return false


## Sous Windows, le navigateur glisse parfois, souris tenue, un faux mouvement de plusieurs centaines de points, souvent
## en arrière : la vue sautait puis revenait. Un écart énorme que rien n'annonçait ne compte pas ; s'il dure, c'est la main.
var _geste_px := 0.0
var _sursauts := 0


func _sursaut(d: Vector2) -> bool:
	var l := d.length()
	if l > 110.0 and l > _geste_px * 6.0 and _sursauts < 2:
		_sursauts += 1
		return true
	_sursauts = 0
	_geste_px = lerpf(_geste_px, l, 0.35)
	return false


## Un doigt posé sur le paysage : il glisse, on tourne la tête ; il ne glisse pas, on touche ce qu'il montre.
func au_doigt(e: InputEvent) -> bool:
	if not regarde_seul() or tenue():
		return false
	var p: Node = vue.partie
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if libre and p.monde.champs.houe_en_main():           # la houe trace ses sillons au doigt
				return false
			_appui = e.position
			_glisse = 0.0
			return true
		if _appui == Vector2.INF:
			return false
		var q := _appui
		_appui = Vector2.INF
		if _glisse > float(vue.conf["yeux"]["glisse_px"]):
			return true
		if not yeux():
			p.toucher_monde(p.hud._point_du_monde(q))
			p.relacher()
		elif p.placement.is_empty() and not p.hud.trace.actif:      # le doigt montre lui-même ce qu'il veut
			visee.appuyer("outil", q)
		return true
	if e is InputEventMouseMotion and _appui != Vector2.INF:
		_glisse += e.relative.length()
		if _glisse > float(vue.conf["yeux"]["glisse_px"]):
			tourner(e.relative * deg_to_rad(float(vue.conf["yeux"]["doigt_degres"])))
		return true
	return false


## Le milieu de l'écran, où portent le regard et la main. Il s'ouvre en cercle sur ce qu'on peut atteindre : c'est tout ce
## qui le dit, rien ne brille d'avance.
var _prise := 0.0

func _montrer_le_viseur(oui: bool) -> void:
	if _viseur == null:
		if not oui:
			return
		_viseur = Control.new()
		_viseur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_viseur.draw.connect(func():
			var s := Color(0.10, 0.07, 0.05, 0.55)
			var c := Color(0.98, 0.94, 0.84, 0.95)
			_viseur.draw_circle(Vector2.ZERO, 2.1, s, true, -1.0, true)
			_viseur.draw_circle(Vector2.ZERO, 1.3, c, true, -1.0, true)
			if _prise > 0.02:
				_viseur.draw_arc(Vector2.ZERO, 3.0 + 2.6 * _prise, 0.0, TAU, 40, Color(s, s.a * _prise), 2.2, true)
				_viseur.draw_arc(Vector2.ZERO, 3.0 + 2.6 * _prise, 0.0, TAU, 40, Color(c, c.a * _prise), 1.1, true))
		vue.partie.hud._racine.add_child(_viseur)
		vue.partie.hud._racine.move_child(_viseur, 0)
	_viseur.visible = oui
	_viseur.position = vue.partie.hud._taille_ecran() / 2.0
	var avant := _prise
	_prise = move_toward(_prise, 1.0 if oui and vue.partie.hud._selection != null and vue.partie.placement.is_empty() and not vue.partie.hud.trace.actif and not vue.partie.hud.outils.actif else 0.0, get_process_delta_time() * 8.0)
	if avant != _prise:
		_viseur.queue_redraw()
