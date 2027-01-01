extends Node3D
## Ce qui bouge sur un bâtiment : ailes, roues, balanciers, jet d'une fontaine (data/vue3d.json « mobiles »). Il se pose
## avec le modèle et vit tout seul, jamais loin de l'œil. « arret » : rien ne tourne (pas d'eau, pas de courant).

var vue: Node3D
var arret := false
var _pieces: Array = []                # [nœud, réglage]
var _t := 0.0
var _elan := 1.0
var _objet: Node = null                # le bâtiment du jeu : arrêté, plus rien n'y bouge ni n'y fume
var _fumees: Array = []
var _revoir := 0.0


## Ce bâtiment a-t-il quelque chose qui bouge ou qui fume ? Un foyer sur « un_sur » est allumé, toujours les mêmes.
static func vaut(v: Node3D, nom: String, qui: int, o: Node = null) -> bool:
	return v.conf["mobiles"].has(nom) or o != null and "suivi" in o and (Ecuries.s_attelle(o) or Ecuries.a_un_haras(o)) or _cheminees(o) != [] or _foyer(v, nom, qui)


## Le pied de ses fumées : celles d'une centrale, ou celles d'une usine (« flammes » de type fumée).
static func _cheminees(o: Node) -> Array:
	if o == null or not "def" in o:
		return []
	var c = o.def.get("camp", {})
	var l: Array = c.get("courant", {}).get("fumees", []).duplicate() if c is Dictionary else []
	for f in o.def.get("flammes", []):
		if str(f["type"]).begins_with("fumee"):
			l.append([f["x"], f["y"]])
	return l


## Rien n'y bouge : pas d'eau, pas de courant, ou une machine à vapeur éteinte.
func _a_l_arret() -> bool:
	if not is_instance_valid(_objet) or vue.carte.camp.arrete(_objet):
		return true
	var v: Node = vue.carte.cite.vapeur if vue.carte.cite != null else null
	return v != null and v.bloc(_objet).has("produit") and not v.tourne(_objet)


static func _foyer(v: Node3D, nom: String, qui: int) -> bool:
	return v.conf["foyers"]["modeles"].any(func(d): return nom.begins_with(d)) and qui % int(v.conf["foyers"]["un_sur"]) == 0


static func monter(v: Node3D, nom: String, qui := 1, o: Node = null) -> Node3D:
	var r: Node3D = load("res://scripts/vue3d/rouage_3d.gd").new()
	r.vue = v
	r._objet = o
	for x in _cheminees(o):
		r._fumer("usine", v.bouche(nom, float(x[0]) / v.U), qui + r._fumees.size())
	if _foyer(v, nom, qui):
		r._fumer("maison", v.bouche(nom), qui)
	r._t = float(absi(hash(nom)) % 97)
	if o != null and "suivi" in o and (Ecuries.s_attelle(o) or Ecuries.a_un_haras(o)):
		r._abriter()
	for c in v.conf["mobiles"].get(nom, []) if v.conf["mobiles"].has(nom) else []:
		if str(c["fait"]) == "fusee":
			r._pas_de_tir = c
			continue
		if not v.existe(str(c["modele"])):
			continue
		var n: Node3D = v.scene(str(c["modele"]))
		n.position = Vector3(c["en"][0], c["en"][1], c["en"][2])
		r.add_child(n)
		r._pieces.append([n, c])
	return r


func _fumer(sorte: String, en: Vector3, graine: int) -> void:
	var q: Node3D = vue.fumee(sorte, graine)
	q.position = en
	add_child(q)
	_fumees.append(q)


func _process(delta: float) -> void:
	if not vue.active or not is_visible_in_tree():
		return
	if global_position.distance_squared_to(vue.camera.global_position) > 14400.0:
		return
	if _objet != null and vue.horloge > _revoir:
		_revoir = vue.horloge + 1.0
		arret = _a_l_arret()
		for q in _fumees:
			q.visible = not arret
		if _betes != null and is_instance_valid(_objet):
			_abriter()
	if not _pas_de_tir.is_empty():
		_lancer()
	_elan = move_toward(_elan, 0.0 if arret else 1.0, delta / 4.0)
	_t += delta * _elan
	for p in _pieces:
		var n: Node3D = p[0]
		var c: Dictionary = p[1]
		var v := float(c.get("vite", 0.5))
		match str(c["fait"]):
			"tourne":
				var a := fposmod(_t * v, TAU)
				n.rotation = Vector3(a, 0, 0) if c["axe"] == "x" else Vector3(0, 0, a)
			"courant":                   # une roue poussée par-dessous : elle va au pas de l'eau qui passe
				var w := _courant(c)
				_au_fil += delta * (w - _au_fil)
				_tourne = fposmod(_tourne + _au_fil * _elan * delta, TAU)
				n.rotation.x = _tourne
				if _ecume != null:
					_ecume.emitting = absf(_au_fil) * _elan > 0.12
					_ecume.speed_scale = clampf(absf(_au_fil) * 1.6, 0.6, 1.6)
			"balance":
				n.rotation.z = float(c["angle"]) * sin(_t * v)
			"monte":
				n.position.y = float(c["en"][1]) + float(c["course"]) * sin(_t * v)
			"piston", "bielle":          # la crosse va et vient, la bielle suit le bouton de la manivelle (« rayon », « long »)
				var a := _t * v
				var haut := float(c["rayon"]) * sin(a)
				var long := float(c["long"])
				n.position.x = float(c["en"][0]) + float(c["rayon"]) * cos(a) - sqrt(long * long - haut * haut)
				if c["fait"] == "bielle":
					n.rotation.z = asin(haut / long)
			"jet":
				n.visible = _elan > 0.05
				n.scale = Vector3(1.0, _elan * (1.0 + 0.035 * sin(_t * 5.3) + 0.02 * sin(_t * 11.0)), 1.0)
				n.rotation.y = _t * 0.35



# ------------------------------------------------------------------ la roue dans la rivière
var _tourne := 0.0
var _au_fil := 0.0                     # sa vitesse (radians par seconde)
var _ecume: CPUParticles3D = null
var _vise := 0.0
var _relire := -1.0


## À quelle vitesse, et dans quel sens, la rivière pousse cette roue.
func _courant(c: Dictionary) -> float:
	if vue.horloge < _relire:
		return _vise
	_relire = vue.horloge + 2.0
	_vise = 0.0
	if _objet == null or not is_instance_valid(_objet):
		return 0.0
	var k := RoueAEau.de(_objet.def)
	if k.is_empty():
		return 0.0
	var w := RoueAEau.moyeu(k, _objet.position, _objet.tour)
	var long: float = vue.courant(w).dot(Vector2(0, 1).rotated(_objet.tour))
	_vise = -long * float(k["prise"]) / float(k["rayon_m"])
	if _ecume == null and long != 0.0:
		_ecume = vue.effets.bouffees("roue")
		_ecume.position = Vector3(c["en"][0], -float(k["sol_m"]) + 0.08, float(c["en"][2]) + signf(long) * float(k["rayon_m"]) * 0.55)
		add_child(_ecume)
	return _vise


# ------------------------------------------------------------------ les bêtes de l'écurie et de la charrette
var _betes: Node3D = null
var _signe := ""


## Le cheval sorti, les poulains, la bête entre les brancards : ceux que montre scripts/ecuries.gd.
func _abriter() -> void:
	if _betes == null:
		_betes = Node3D.new()
		add_child(_betes)
	var c: Dictionary = vue.conf["attelages"]
	var l := []                            # [bête, place, taille, tournée, harnais]
	if Ecuries.s_attelle(_objet):
		if Ecuries.attelee(_objet):
			var id := str(_objet.suivi["tire"]["id"])
			l.append([id, c["charrette"], 1.0, 0.0, c["harnais"].get(id, [])])
	else:
		var bete := str(Elevage.conf("haras")["bete"])
		if Ecuries.chevaux(_objet) >= int(Elevage.conf("haras")["dehors_des"]):
			l.append([bete, c["ecurie"][0], 1.0, -1.9, []])
		for i in mini(Ecuries.poulains(_objet), c["ecurie"].size() - 1):
			l.append([bete, c["ecurie"][i + 1], float(c["poulain"]), [1.3, 2.3][i % 2], []])
	if str(l) == _signe:
		return
	_signe = str(l)
	for n in _betes.get_children():
		n.queue_free()
	for x in l:
		if not vue.existe(x[0]):
			continue
		var n: Node3D = vue.scene(x[0], true)
		_betes.add_child(n)
		n.position = Vector3(x[1][0], x[1][1], x[1][2])
		n.rotation.y = x[3]
		n.scale = Vector3.ONE * float(x[2])
		var j: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var geste := "repos" if x[4] != [] or _betes.get_child_count() % 2 == 0 else "broute"
		j.get_animation(geste).loop_mode = Animation.LOOP_LINEAR
		j.play(geste)
		j.seek(_betes.get_child_count() * 1.7)
		var os: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		for h in x[4]:
			var a := BoneAttachment3D.new()
			a.bone_name = "tete" if str(h).begins_with("bride") else "torse"
			os.add_child(a)
			var q: Node3D = vue.scene(h)
			a.add_child(q)
			q.transform = os.get_bone_global_rest(os.find_bone(a.bone_name)).affine_inverse()


# ------------------------------------------------------------------ la fusée sur son pas de tir
var _pas_de_tir: Dictionary = {}
var _fusee: Node3D = null
var _dessin := ""
var _feu: CPUParticles3D = null
var _nuage: CPUParticles3D = null
var _lueur: OmniLight3D = null


## Elle attend, s'allume, monte et parfois revient se poser : les instants sont ceux de scripts/espace.gd.
func _lancer() -> void:
	var e: Node = vue.carte.cite.espace
	if e == null or e._phase == "":
		return
	var c := _pas_de_tir
	var pied := Vector3(c["en"][0], c["en"][1], c["en"][2])
	var dessin: String = (e._dessin if e._dessin != "" else str(e._fusee()["dessin"])).get_file().get_basename()
	if dessin != _dessin:
		_dessin = dessin
		if _fusee != null:
			_fusee.queue_free()
		_fusee = vue.scene(dessin if vue.existe(dessin) else "fusee")
		add_child(_fusee)
	if _feu == null:
		_feu = vue.effets.bouffees("fusee_feu")
		_nuage = vue.effets.bouffees("fusee_nuage")
		_lueur = OmniLight3D.new()
		_lueur.light_color = Color("ffb060")
		_lueur.omni_range = 16.0
		for n in [_feu, _nuage, _lueur]:
			add_child(n)
	var haut: float = e.hauteur() / vue.U
	_fusee.visible = e._phase != "attente"
	_fusee.position = pied + Vector3(sin(e._temps * 47.0) * 0.012 if e._phase == "allumage" else 0.0, haut, 0.0)
	var brule: bool = e._phase in e.EN_FLAMMES
	_feu.emitting = brule
	_feu.position = _fusee.position + Vector3(0, 0.55, 0)
	_nuage.emitting = brule and haut < 16.0
	_nuage.position = pied + Vector3(0, 0.2, 0.6)
	_lueur.visible = brule
	_lueur.position = _fusee.position
	_lueur.light_energy = 4.0 + sin(e._temps * 31.0) * 0.8
