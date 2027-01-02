extends Node3D
## Ce qui porte, roule, flotte ou se dresse sans être un objet de la carte : bêtes de bât, chars et chariots attelés,
## cavaliers, engins de siège, échelles, navires, radeaux, voitures de train, tentes d'un camp, bornes, trophées, armes
## laissées à terre. Chacun suit son double du jeu à plat. Un modèle regarde +z ; ses roues, rames, voiles et bras sont
## des pièces à part. Mesures : data/vue3d.json « vehicules ».

const Convois := preload("res://scripts/convois.gd")
const Monte := preload("res://scripts/monte.gd")
const Belier := preload("res://scripts/belier.gd")
const Echelle := preload("res://scripts/echelle_de_siege.gd")
const Navire := preload("res://scripts/navire.gd")
const Voies := preload("res://scripts/voies_ferrees.gd")
const Troupe := preload("res://scripts/troupe.gd")
const KT := 1.4 / 16.0                 # une unité du dessin des trains, en mètres

var vue: Node3D
var double: Node2D
var rythme := 1
var rang := 0
var attente := 0.0
var _sorte := ""
var _ici := Vector2.INF                # où on le voit (unités du monde)
var _cap := 0.0
var _allure := 0.0                     # m/s
var _chemin := 0.0                     # mètres parcourus, qui tournent les roues
var _rayon := 0.0
var _demi := 0.0
var lourd := false                     # un train, un camion : ce qu'il touche s'écarte (vue_3d._ecarter)
var _bete := false
var _caisse: Node3D = null             # ce qui penche ou tangue
var _roues: Array = []                 # [pièce, rayon, tour déjà fait]
var _betes: Array = []                 # Bete
var _gens: Array = []                  # Acteur en selle ou dans la caisse
var _pieces: Dictionary = {}
var _anneaux: Array = []
var _feu: OmniLight3D = null
var _renes: Array = []
var _hasard := 0.0


## Quelle sorte de chose est o : « » si elle se montre autrement (ou pas du tout).
static func sorte(o: Node) -> String:
	if o is Convois.Marcheur:
		return "" if o.attelee else ("char" if o._char else ("" if o.quoi == "marchand_convoi" else "bete"))
	if o is Convois.Radeau:
		return "radeau"
	if o is Monte:
		return "monte"
	if o is Belier:
		return "engin"
	if o is Echelle:
		return "echelle"
	if o is Navire:
		return "navire"
	if o is Voies.Wagon:
		return "wagon"
	if "def" in o:
		return "etape"
	if o.has_meta("modele3d") or o is Sprite2D and o.texture != null and dessin(o)[0] != "":
		return "dessin"
	return ""


## De quel dessin vient cette texture.
static func _nom(t: Texture2D) -> String:
	return (t.resource_path if t.resource_path != "" else t.resource_name).get_file().get_basename()


## Un simple dessin posé sur la carte -> [modèle, couché au sol].
static func dessin(o: Node2D) -> Array:
	if o.has_meta("modele3d"):
		return [o.get_meta("modele3d")[0], false]
	if o is Troupe.Etendard:
		return [_nom(o.texture), false]
	var f := _nom(o.texture)
	if f == "borne":
		return ["borne_%s" % ("nue" if o.frame > 9 else str(o.frame)), false]
	var c: Dictionary = Donnees.vue3d["vehicules"]
	if c["dessins"].has(f):
		return [str(c["dessins"][f]), false]
	if f.begins_with("ruine_"):
		return [f, false]
	for id in Donnees.outils_en_main["outils"]:
		if str(Outillage.dessin(id).get("feuille", "")).get_file().get_basename() == f and ResourceLoader.exists("res://assets/modeles/tenu_%s.glb" % id):
			return ["tenu_" + str(id), true]
	return ["", false]


func configurer(v: Node3D, o: Node2D) -> void:
	vue = v
	double = o
	_sorte = sorte(o)
	_hasard = float(absi(hash(o.get_instance_id())) % 1000) / 1000.0
	_caisse = Node3D.new()
	add_child(_caisse)
	match _sorte:
		"char": _monter_char(o.quoi)
		"bete": _betes.append(_atteler(_caisse, o.quoi, Vector3.ZERO))
		"monte": _monter_cavalier()
		"engin": _monter_engin(o._quoi)
		"echelle": _poser(_caisse, "echelle_siege")
		"navire": _monter_navire()
		"radeau": _poser(_caisse, "radeau")
		"wagon": _monter_wagon(o.qui)
		"dessin": _dresser(dessin(o))
		"etape": _faire_etape(o)


func conf() -> Dictionary:
	return vue.conf["vehicules"]


func eloigner(_d: float) -> void:
	pass


func animer(oui: bool) -> void:
	for b in _betes:
		b.joueur.active = oui


func inerte() -> bool:
	return _sorte == "dessin"


func perime() -> bool:
	return _sorte == "wagon" and double.qui != get_meta("quoi", "") or _sorte == "navire" and str([double.type, double.canons, Navire.epoque_a_bord()]) != get_meta("quoi", "")


func pousser(_v: Vector2, _delta: float) -> void:
	pass


func _poser(ou: Node3D, nom: String, p := Vector3.ZERO) -> Node3D:
	if not vue.existe(nom):
		return null
	var n: Node3D = vue.scene(nom, true)
	ou.add_child(n)
	n.position = p
	return n


func _roue(ou: Node3D, nom: String, p: Vector3, r: float, autour := Vector3.RIGHT) -> void:
	var n := _poser(ou, nom, p)
	if n != null:
		_roues.append([n, r, autour])


# ------------------------------------------------------------------ les bêtes
class Bete:
	var corps: Node3D
	var joueur: AnimationPlayer
	var os: Skeleton3D
	var pas: Dictionary
	var c: Dictionary
	var hasard := 0.0

	## Au pas, au trot ou au galop : les pattes suivent le chemin parcouru.
	func aller(v: float) -> void:
		var ici := joueur.current_animation
		var a := "repos"
		if v > 0.08:
			a = "marche"
			if v > float(pas["marche"]) * float(c["pas_par_s"]) * (1.12 if ici == "marche" else 0.92):
				a = "trot" if joueur.has_animation("trot") and v < float(pas.get("trot", 1.6)) * float(c["trot_par_s"]) * (1.12 if ici == "trot" else 0.92) else "course"
		if not joueur.has_animation(a):
			a = "marche"
		if ici != a:
			var phase := joueur.current_animation_position / maxf(joueur.current_animation_length, 0.01) if ici in ["marche", "trot", "course"] else hasard
			joueur.play(a, 0.4)
			joueur.seek(phase * joueur.current_animation_length)
		joueur.speed_scale = 1.0 if a == "repos" else clampf(v * joueur.current_animation_length / float(pas.get(a, 1.5)), 0.3, 3.0)


## Une bête et son harnais (data/vue3d.json « vehicules » « betes »).
func _atteler(ou: Node3D, quoi: String, p: Vector3, harnais: Variant = null, robe := Color.WHITE) -> Bete:
	var b := Bete.new()
	var d: Dictionary = conf()["betes"].get(quoi, {"modele": quoi, "harnais": []})
	var nom := str(d["modele"])
	b.corps = _poser(ou, nom, p)
	b.os = b.corps.find_children("*", "Skeleton3D", true, false)[0]
	b.joueur = b.corps.find_children("*", "AnimationPlayer", true, false)[0]
	for a in b.joueur.get_animation_list():
		b.joueur.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["tombe", "attaque"] else Animation.LOOP_LINEAR
	b.pas = Donnees.vue3d_allures[nom]
	b.c = vue.conf["betes"]
	b.hasard = fposmod(_hasard + _betes.size() * 0.37, 1.0)
	if robe != Color.WHITE:
		_teinter(b.corps, robe)
	for h in (d["harnais"] if harnais == null else harnais):
		_seller(b, str(h))
	return b


## Pose une pièce modelée sur la bête debout : elle suit l'os qui la porte.
func _seller(b: Bete, nom: String, teinte := Color.WHITE) -> Node3D:
	var a := BoneAttachment3D.new()
	var os := "tete" if nom.begins_with("bride") else "torse"
	a.bone_name = os
	b.os.add_child(a)
	var n := _poser(a, nom)
	if n != null:
		n.transform = b.os.get_bone_global_rest(b.os.find_bone(os)).affine_inverse()
		if teinte != Color.WHITE:
			_teinter(n, teinte)
	return n


func _teinter(n: Node3D, c: Color) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			var mt: Material = mi.get_active_material(k)
			if mt is ShaderMaterial:
				mt = mt.duplicate()
				mt.set_shader_parameter("teinte", c)
				mi.set_surface_override_material(k, mt)


# ------------------------------------------------------------------ chars et chariots
func _monter_char(quoi: String, p := Vector3.ZERO) -> void:
	var d: Dictionary = conf()["chars"][quoi]
	_rayon = 0.0
	if quoi == "belier":
		_monter_engin("belier")
	else:
		_poser(_caisse, quoi, p)
		for z in d["essieux"]:
			_roue(_caisse, quoi + "_roue", p + Vector3(0, float(d["rayon"]), z), float(d["rayon"]))
	for q in d["places"]:
		_betes.append(_atteler(self, str(d["bete"]), p + Vector3(q[0], 0, q[1]), d["harnais"]))


# ------------------------------------------------------------------ un homme en selle, ou deux dans un char de guerre
func _monter_cavalier() -> void:
	var m: Dictionary = Donnees.combat["montures"]
	var a_char: bool = double._char != null
	if a_char:
		_monter_char(str(double._c["char"]))
	else:
		var robe: Color = double._chevaux[0][0].self_modulate
		var b := _atteler(self, "cheval", Vector3.ZERO, ["harnais_selle", "bride"], robe)
		_seller(b, "tapis_selle", Donnees.couleur(str(m["tapis"].get(str(double._voulu.get("couleur", "")), m["tapis"][""]))))
		_betes.append(b)
	var Acteur: GDScript = load("res://scripts/vue3d/acteur_3d.gd")
	for i in double._hommes.size():
		var g: Node3D = Acteur.new()
		var ou: Node3D = _caisse
		var t := Transform3D(Basis.IDENTITY, Vector3(-0.26 if i == 0 else 0.26, float(conf()["plancher"]), -0.06 if i == 0 else 0.12))
		if not a_char:
			var b: Bete = _betes[0]
			var at := BoneAttachment3D.new()
			at.bone_name = "torse"
			b.os.add_child(at)
			ou = at
			t = b.os.get_bone_global_rest(b.os.find_bone("torse")).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, float(conf()["selle"][0]), float(conf()["selle"][1])))
		g.assise = self
		g.cocher = a_char
		ou.add_child(g)
		g.configurer(vue, double._hommes[i])
		g.transform = t
		_gens.append(g)
	# les rênes, de la main gauche de celui qui mène au mors de chaque bête
	for b in _betes:
		for cote in [-1.0, 1.0]:
			var f := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.008
			cy.bottom_radius = 0.008
			cy.height = 1.0
			cy.radial_segments = 4
			cy.rings = 0
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color("4a3020")
			cy.material = mt
			f.mesh = cy
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(f)
			_renes.append([f, b, cote])


func _tendre_les_renes() -> void:
	if _gens.is_empty():
		return
	var g: Node3D = _gens[-1]
	if g._mains == null:
		return
	var os: Skeleton3D = g._mains.os
	var main: Vector3 = os.global_transform * g._mains._creux("g").origin
	var inv := global_transform.affine_inverse()
	for r in _renes:
		var b: Bete = r[1]
		var k: int = b.os.find_bone("tete")
		var mors: Vector3 = b.os.global_transform * (b.os.get_bone_global_pose(k) * (b.os.get_bone_global_rest(k).affine_inverse() * Vector3(0.10 * r[2], float(conf()["mors"][0]), float(conf()["mors"][1]))))
		var a := inv * main
		var z := inv * mors
		var d := z - a
		r[0].transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), a + d * 0.5)


# ------------------------------------------------------------------ les engins de siège
func _monter_engin(quoi: String) -> void:
	var d: Dictionary = conf()["engins"][quoi]
	for n in d["corps"]:
		_poser(_caisse, str(n))
	for z in d["essieux"]:
		_roue(_caisse, str(d.get("roue", "siege_roue")), Vector3(0, float(d.get("rayon", 0.42)), z), float(d.get("rayon", 0.42)))
	if d.has("bras"):
		var p: Array = d["bras"][1]
		_pieces["bras"] = _poser(_caisse, str(d["bras"][0]), Vector3(p[0], p[1], p[2]))
	set_meta("engin", quoi)


func _servir_l_engin(v: Dictionary) -> void:
	var quoi := str(get_meta("engin"))
	var bras: Node3D = _pieces.get("bras")
	var part := float(v.get("part", -1.0))
	_caisse.position.z = 0.0
	if bras == null:
		return
	var p: Array = conf()["engins"][quoi]["bras"][1]
	match quoi:
		"belier":                            # le tronc recule puis frappe, en se balançant à ses cordes
			var u := 0.0
			if part >= 0.0:
				u = -smoothstep(0.0, 0.42, part) if part < 0.42 else (lerpf(-1.0, 1.0, smoothstep(0.42, 0.56, part)) if part < 0.56 else lerpf(1.0, 0.0, smoothstep(0.56, 1.0, part)))
			else:
				u = 0.05 * sin(vue.horloge * 2.0) * minf(1.0, _allure * 2.0)
			bras.position = Vector3(p[0], float(p[1]) + 0.10 * u * u, float(p[2]) + 0.62 * u)
		"catapulte":                         # la corde se tend, le bras se couche en arrière puis fouette jusqu'au coussin
			var a := -0.95 if v.get("tendue", false) else 0.18
			if part >= 0.0:
				var coup := float(Donnees.combat["coup"]["impact"])
				a = -0.95 if part < coup - 0.08 else lerpf(-0.95, 0.24, smoothstep(coup - 0.08, coup, part))
			bras.rotation.x = lerpf(bras.rotation.x, a, 1.0 if part >= 0.0 else 0.06)
		"bombarde":                          # le coup la fait reculer
			if part >= float(Donnees.combat["coup"]["impact"]):
				_caisse.position.z = -0.55 * (1.0 - smoothstep(0.5, 1.0, part))


# ------------------------------------------------------------------ les navires
func _monter_navire() -> void:
	set_meta("quoi", str([double.type, double.canons, Navire.epoque_a_bord()]))
	var n := "navire_" + str(double.type)
	_poser(_caisse, n)
	for s in ["mats", "voiles", "serrees"]:
		_pieces[s] = _poser(_caisse, "%s_%s" % [n, s])
	if double.canons:
		_poser(_caisse, n + "_canons")
	match str(double.type):
		"triere":
			for cote in [1.0, -1.0]:
				var r := Node3D.new()
				_caisse.add_child(r)
				r.position = Vector3(1.25 * cote, float(conf()["rames"]["triere"]), 0)
				r.rotation.y = 0.0 if cote > 0.0 else PI
				_pieces["rame%d" % int(cote)] = _poser(r, n + "_rames")
		"barque":
			_pieces["rames"] = _poser(_caisse, n + "_rames", Vector3(0, float(conf()["rames"]["barque"]), 0))
		"vapeur":
			for cote in [1.0, -1.0]:
				_roue(_caisse, n + "_roue", Vector3(1.94 * cote, 0.92, -0.42), 1.45)
			_pieces["fumee"] = vue.effets.bouffees("vapeur", 44)
			_caisse.add_child(_pieces["fumee"])
			_pieces["fumee"].position = Vector3(0, 5.95, 0.85)
	if int(double.blason) != 0:
		var e := _poser(_caisse, "etendard_%d" % maxi(0, int(double.blason)), Vector3(0, float(conf()["poupe"].get(double.type, 2.0)), -float(Marine.type(double.type)["long_u"]) / 38.0))
		if e != null and int(double.blason) < 0:      # des pirates
			_teinter(e, Color(0.12, 0.12, 0.13))
	_rames_ = str(double.type) in ["triere", "barque"]
	_equiper_le_bord()


var _rames_ := false
var _coup := 0.0


## L'équipage : des gens d'à terre, dans l'habit de l'époque.
func _equiper_le_bord() -> void:
	var l: Array = conf()["equipage"].get(double.type, [])
	if l.is_empty():
		return
	var pont: PackedVector3Array = vue.maillage("navire_" + str(double.type)).get_faces()
	for i in l.size():                       # [x, z, tourné de tant, geste] : debout sur le pont, où qu'il soit
		var y := _dessus(pont, l[i][0], l[i][1])
		if is_nan(y):
			continue
		var g: Node3D = vue.effets.figurant("homme", hash([_hasard, i]), str(l[i][3]))
		_caisse.add_child(g)
		g.position = Vector3(l[i][0], y, l[i][1])
		g.rotation.y = deg_to_rad(float(l[i][2]))


## Le point le plus haut de la coque à la verticale de (x, z), ou NAN.
static func _dessus(f: PackedVector3Array, x: float, z: float) -> float:
	var y := NAN
	for i in range(0, f.size(), 3):
		if minf(f[i].x, minf(f[i + 1].x, f[i + 2].x)) > x or maxf(f[i].x, maxf(f[i + 1].x, f[i + 2].x)) < x:
			continue
		var q = Geometry3D.ray_intersects_triangle(Vector3(x, 12.0, z), Vector3.DOWN, f[i], f[i + 1], f[i + 2])
		if q != null and not q.y <= y:
			y = q.y
	return y


func _voguer(delta: float) -> void:
	var b: Node2D = double
	var dir := Vector2.from_angle(b.cap)
	_cap = atan2(dir.x, dir.y)
	_ici = b.position
	var t: float = vue.horloge + _hasard * 20.0
	position = vue.vers3_plat(_ici)
	var y: float = vue.surface(_ici)
	position.y = y if y > -50.0 else 0.0
	var gros := float(Marine.type(b.type)["long_u"]) / 200.0
	var danse := 0.035 / maxf(0.4, gros)
	_caisse.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, danse * 0.5 * sin(t * 0.9)) * Basis(Vector3.BACK, danse * sin(t * 1.15 + 1.0))
	_caisse.position = Vector3(0, 0.05 * sin(t * 1.0) + (0.10 if b.type == "barque" else 0.0), 0)      # la barque, basse sur l'eau, ne laisse pas la vague passer par son fond
	var va: float = b.avance
	var serre: bool = b.serree
	var pont: bool = serre and b.z_index != 0
	for s in ["mats", "voiles", "serrees"]:
		if _pieces.get(s) != null:
			_pieces[s].visible = b.fait >= 1.0 and not pont and (s == "mats" or (s == "serrees") == serre)
	# il se bâtit de la quille au pont
	if b.fait < 1.0 or has_meta("chantier"):
		set_meta("chantier", true)
		for mi in _caisse.find_children("*", "MeshInstance3D", true, false):
			for k in mi.mesh.get_surface_count():
				var mt: Material = mi.get_active_material(k)
				if mt is ShaderMaterial:
					if not mi.has_meta("a_lui"):
						mt = mt.duplicate()
						mi.set_surface_override_material(k, mt)
					mt.set_shader_parameter("monte", 100000.0 if b.fait >= 1.0 else position.y + lerpf(-0.6, 3.4, b.fait))
			mi.set_meta("a_lui", true)
	_chemin += va * delta * 2.4
	if _rames_:
		_coup = lerpf(_coup, va, 1.0 - exp(-2.0 * delta))
		var a: float = vue.horloge * 2.6
		var leve := (0.10 * cos(a) + 0.06) * _coup + 0.16 * (1.0 - _coup)
		var tire := 0.42 * sin(a) * _coup
		if _pieces.get("rames") != null:
			_pieces["rames"].rotation = Vector3(tire, 0, 0)
		for c in [1, -1]:
			var r = _pieces.get("rame%d" % c)
			if r != null:
				r.rotation = Vector3(0, tire * 0.6 * c, leve)
	if _pieces.has("fumee"):
		_pieces["fumee"].emitting = va > 0.02 and b.fait >= 1.0
	if b.naufrage != null:
		_sombrer(b.naufrage)
	_sillage(va if b.fait >= 1.0 else 0.0, delta)
	_tirer_la_bordee()


## Il prend l'eau, se couche, puis glisse sous la surface, la proue, la poupe ou le flanc d'abord.
func _sombrer(n: Naufrage) -> void:
	var u := clampf(n.sombre(), 0.0, 1.0)
	var s := smoothstep(0.0, 1.0, u)
	var h := absi(hash([n._graine, "chute"]))
	var roule := (0.35 + 1.1 * float(h % 100) / 100.0) * (1.0 if h % 2 == 0 else -1.0)
	var tangue := [0.75, -0.75, 0.12][h % 3] as float
	_caisse.basis = _caisse.basis * Basis(Vector3.RIGHT, tangue * s) * Basis(Vector3.BACK, roule * smoothstep(0.1, 0.9, u) + 0.12 * clampf(n._s / 4.0, 0.0, 1.0) * signf(roule))
	_caisse.position.y -= lerpf(0.25 * clampf(n._s / 4.0, 0.0, 1.0), float(Marine.type(double.type)["long_u"]) / 16.0 * 0.75, s * s)
	_caisse.visible = u < 1.0
	if _pieces.get("voiles") != null:
		_pieces["voiles"].visible = false
	if not _pieces.has("ecume"):
		_pieces["ecume"] = vue.effets.bouffees("ecume", 40, float(Marine.type(double.type)["long_u"]) / 34.0)
		add_child(_pieces["ecume"])
	_pieces["ecume"].emitting = u > 0.0 and u < 1.0


var _trace: Array = []


## L'écume ouverte par la proue, et la trace qui s'efface derrière.
func _sillage(va: float, _delta: float) -> void:
	if not _pieces.has("sillage"):
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		var l := float(Marine.type(double.type)["long_u"]) / 16.0 * 0.82
		var w := float(Marine.type(double.type)["large_u"]) / 16.0
		pm.size = Vector2(w * 2.4, l * 2.1)
		q.mesh = pm
		var mt: ShaderMaterial = vue.matiere("sillage").duplicate()
		mt.set_shader_parameter("coque", Vector2(w * 0.42 / (w * 1.2), l / (l * 2.1)))
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		q.set_meta("recul", l * 0.5)
		_pieces["sillage"] = q
	var s: MeshInstance3D = _pieces["sillage"]
	s.basis = Basis(Vector3.UP, _cap)
	s.position = Vector3(0, 0.045, 0) - s.basis.z * float(s.get_meta("recul"))
	s.material_override.set_shader_parameter("force", lerpf(0.25, 1.0, va))
	s.visible = double.naufrage == null


## Boulets et flèches de la bordée, leur feu et leur fumée.
func _tirer_la_bordee() -> void:
	var b: Node2D = double
	var l: Array = _pieces.get("boulets", [])
	if b._bordee < 0.0:
		for m in l:
			m.visible = false
		_pieces.erase("parti")
		return
	if not _pieces.has("parti"):
		_pieces["parti"] = {}
	for i in b._boulets.size():
		var q: Array = b._boulets[i]
		var u: float = (b._bordee - float(q[2])) / (Navire.VOLEE - 0.4)
		while l.size() <= i:
			var m := _poser(self, "boulet_pierre" if b._feu else "tenu_fleche")
			if b._feu:
				m.scale = Vector3.ONE * 0.45
				_teinter(m, Color(0.25, 0.25, 0.27))
			l.append(m)
		_pieces["boulets"] = l
		var de := _au_bord(q[0])
		var vers := _au_bord(q[1])
		vers.y = 0.1
		l[i].visible = u >= 0.0 and u < 0.55
		if u < 0.0:
			continue
		if not _pieces["parti"].has(i):
			_pieces["parti"][i] = true
			if b._feu:
				vue.effets.souffle("canon", global_position + de, (vers - de).normalized())
		var vol := clampf(u / 0.55, 0.0, 1.0)
		var arc := 1.2 if b._feu else 3.0
		l[i].position = de.lerp(vers, vol) + Vector3.UP * arc * 4.0 * vol * (1.0 - vol)
		if not b._feu:
			var d := (vers - de) + Vector3.UP * arc * 4.0 * (1.0 - 2.0 * vol)
			l[i].basis = Basis.looking_at(d, Vector3.UP, true)
		if u >= 0.55 and not _pieces["parti"].has(-1 - i):
			_pieces["parti"][-1 - i] = true
			vue.effets.souffle("gerbe", global_position + vers, Vector3.UP)


func _au_bord(q: Vector2) -> Vector3:
	return Vector3(q.x / vue.U, 1.5, (q.y + 8.0) / vue.U)


# ------------------------------------------------------------------ le train
func _monter_wagon(quoi: String) -> void:
	set_meta("quoi", quoi)
	var d: Dictionary = conf()["trains"].get(quoi, {})
	lourd = true
	_rayon = float(conf()["train_demi_m"])
	_poser(_caisse, "train_" + str(d.get("modele", quoi)))
	for q in d.get("roues", []):           # [modèle, place, rayon], en unités du dessin
		_roue(_caisse, str(q[0]), Vector3(0, float(q[2]) * KT + (0.0 if d.has("route") else 0.10), float(q[1]) * KT), float(q[2]) * KT)
	for z in d.get("petites", []):
		_roue(_caisse, "train_roue", Vector3(0, 4.2 * KT + 0.10, float(z) * KT), 4.2 * KT)
	for z in d.get("grandes", []):
		_roue(_caisse, "train_grande_roue", Vector3(0, 6.4 * KT + 0.10, float(z) * KT), 6.4 * KT)
	if d.has("bielle"):
		_pieces["bielle"] = _poser(_caisse, "train_bielle")
		_pieces["fumee"] = vue.effets.bouffees("train", 34)
		_caisse.add_child(_pieces["fumee"])
		_pieces["fumee"].position = Vector3(0, 33.6 * KT + 0.10, 18.8 * KT)
	for q in d.get("gens", []):            # le mécanicien, debout à ses manettes, habillé comme à terre
		var g: Node3D = vue.effets.figurant("homme", double.get_instance_id(), "repos")
		_caisse.add_child(g)
		g.position = Vector3(float(q[0]), float(q[1]), float(q[2])) * KT + Vector3(0, 0.10, 0)


func _rouler_sur_les_rails(delta: float) -> void:
	var w: Node2D = double
	var d := Vector2.from_angle(w.a)
	_cap = atan2(d.x, d.y)
	_ici = w.position
	if lourd and conf()["trains"].get(double.qui, {}).has("route"):          # en volume, un camion est plus large que son dessin : chacun sa file
		var file: float = float(vue.conf["route"]["file_u"]) - float(Donnees.transports["moyens"]["route"]["voie_u"]) - float(w.serre)
		_ici += Vector2(-d.y, d.x) * maxf(0.0, file)
	var l: float = float(w._long) * 0.35
	_demi = maxf(0.0, float(w._long) * 0.5 / vue.U - _rayon)
	var sol: Callable = vue.pied_a if conf()["trains"].get(double.qui, {}).has("route") else vue.voie_a
	var a: float = sol.call(_ici + d * l)
	var b: float = sol.call(_ici - d * l)
	position = vue.vers3_plat(_ici)
	position.y = maxf((a + b) * 0.5, sol.call(_ici))
	_caisse.basis = Basis(Vector3.UP, _cap) * Basis(Vector3.RIGHT, atan2(b - a, 2.0 * l / vue.U))
	var s: float = w.roule / vue.U
	_allure = lerpf(_allure, absf(s - _chemin) / maxf(delta, 0.001), 0.2) if delta > 0.0 and absf(s - _chemin) < 5.0 else _allure
	_chemin = s
	for r in _roues:
		r[0].rotation.x = fposmod(s / r[1], TAU)
	if _pieces.has("bielle"):
		var t := fposmod(s / (6.4 * KT), TAU)
		_pieces["bielle"].position = Vector3(0, 6.4 * KT + 0.10, 0) + Vector3(0, cos(t), sin(t)) * 3.2 * KT
		_pieces["fumee"].speed_scale = lerpf(0.35, 1.0, clampf(_allure / 4.0, 0.0, 1.0))
		_pieces["fumee"].emitting = true


# ------------------------------------------------------------------ tentes, bornes, trophées, armes à terre
var _marchand: Node3D = null
var _expression: SkeletonModifier3D = null
var _face := 0.0


## Il se tourne vers qui lui parle et fait ses gestes (scripts/ames.gd).
func _animer_le_marchand(delta: float) -> void:
	if _marchand == null:
		return
	var v: Dictionary = double.get_meta("vivant", {})
	var vers := _face
	if not v.is_empty():
		var d: Vector2 = v["vers"] - double.position - Vector2(_marchand.position.x, _marchand.position.z) * vue.U
		if d.length() > 1.0:
			vers = atan2(d.x, d.y)
	_marchand.rotation.y = lerp_angle(_marchand.rotation.y, vers, 1.0 - exp(-5.0 * delta))
	var g := str(v.get("geste", ""))
	_expression.jouer("ouvre" if g == "joie" else g, delta)


## Un marchand arrêté : son étal, son âne qui attend, et lui.
func _faire_etape(o: Node2D) -> void:
	var c: Dictionary = vue.conf["etapes"][o.def["id"]]
	_poser(_caisse, str(c["modele"]))
	var a := _atteler(_caisse, "cheval_bate", Vector3(c["ane"][0], 0, c["ane"][1]))
	a.corps.rotation.y = deg_to_rad(float(c["ane"][2]))
	_betes.append(a)
	var g: Node3D = vue.effets.figurant("homme", hash(o.cle if o.cle != "" else str(o.position)), "repos")
	_caisse.add_child(g)
	g.position = Vector3(c["gens"][0], 0, c["gens"][1])
	g.rotation.y = deg_to_rad(float(c["gens"][2]))
	_marchand = g
	_face = g.rotation.y
	_expression = preload("res://scripts/vue3d/expression_3d.gd").new()
	_expression.configurer(g.find_children("*", "Skeleton3D", true, false)[0], 0.3)
	vue.formes.poser(o.get_instance_id(), str(c["modele"]), o.position, Basis.IDENTITY, o)


func _dresser(d: Array) -> void:
	var n := _poser(_caisse, d[0])
	if n == null:
		return
	if d[1]:                                 # couchée dans l'herbe
		n.basis = Basis(Vector3.UP, -double.rotation) * Basis(Vector3.BACK, PI / 2.0)
		n.position.y = 0.07
	elif "flip_h" in double and double.flip_h and not str(d[0]).begins_with("ruine"):
		n.rotation.y = 0.55
	elif double.has_meta("modele3d"):
		n.rotation.y = float(double.get_meta("modele3d")[1])
	if str(d[0]).begins_with("camp_tente"):        # l'entrée vers le feu
		n.rotation.y = 0.7 if not double.flip_h else -0.7
	if str(d[0]) == "trophee":
		for i in double.get_child_count():
			var b: Node = double.get_child(i)
			var p: Array = conf()["trophee"][i % conf()["trophee"].size()]
			var s := _poser(_caisse, _nom(b.texture), Vector3(p[0], p[1], p[2]))
			if s != null:
				s.scale = Vector3.ONE * 0.85


# ------------------------------------------------------------------ à chaque image
func suivre(delta: float) -> void:
	visible = double.visible and double.modulate.a > 0.35
	if not visible:
		return
	match _sorte:
		"navire":
			_voguer(delta)
			return
		"wagon":
			_rouler_sur_les_rails(delta)
			return
		"etape":
			position = vue.vers3(double.position)
			for b in _betes:
				b.aller(0.0)
			_animer_le_marchand(delta)
			return
		"dessin":
			position = vue.vers3(double.position)
			if double.has_meta("modele3d") and double.get_meta("modele3d").size() > 2:      # emporté par la crue
				position.y = maxf(position.y, vue.crue.niveau(double.position)) - 0.12 + 0.05 * sin(vue.horloge * 1.9 + _hasard * 9.0)
				rotation = Vector3(0.05 * sin(vue.horloge * 1.3 + _hasard * 5.0), 0.25 * sin(vue.horloge * 0.4 + _hasard * 7.0), 0.06 * sin(vue.horloge * 1.7 + _hasard * 3.0))
				return
			position.y += double.modulate.a - 1.0 if double.modulate.a < 1.0 else 0.0
			scale.y = clampf(double.scale.y, 0.2, 1.0)
			return
		"radeau":
			position = vue.vers3_plat(double.position)
			position.y = vue.surface(double.position) + 0.02 * sin(vue.horloge * 1.4 + _hasard * 9.0)
			return
		"echelle":
			_porter_l_echelle()
			return
	var v: Dictionary = double._voulu
	var p: Vector2 = double.position
	var avant := _ici
	if _ici == Vector2.INF or _ici.distance_to(p) > 130.0:
		_ici = p
		avant = p
		var d0: Vector2 = v.get("vers", Vector2.DOWN)
		_cap = atan2(d0.x, d0.y)
	_ici = _ici.lerp(p, 1.0 - exp(-10.0 * delta))
	var pas: Vector2 = (_ici - avant) / vue.U
	var vite: float = pas.length() / delta if delta > 0.0 else 0.0
	_allure = lerpf(_allure, vite, 1.0 - exp(-8.0 * delta))
	var vers: Vector2 = v.get("vers", Vector2.ZERO)
	if _allure > 0.35 and pas.length() > 0.001 and (vers == Vector2.ZERO or _sorte == "monte" and pas.normalized().dot(vers.normalized()) > -0.2):
		vers = pas
	var tourne := 0.0
	if vers != Vector2.ZERO:
		tourne = clampf(angle_difference(_cap, atan2(vers.x, vers.y)) * 3.5, -2.4, 2.4)
		_cap = wrapf(_cap + tourne * delta, -PI, PI)
	position = vue.vers3(_ici)
	position.y = maxf(vue.pied_a(_ici), vue.eau(_ici) - 0.45) + float(v.get("haut", 0.0)) / vue.U
	rotation.y = _cap
	# la caisse suit la pente du terrain
	var av: Vector2 = Vector2(sin(_cap), cos(_cap)) * 1.1 * vue.U
	rotation.x = lerpf(rotation.x, clampf(atan2(vue.pied_a(_ici - av) - vue.pied_a(_ici + av), 2.2), -0.45, 0.45), 1.0 - exp(-6.0 * delta))
	_chemin += _allure * delta
	for r in _roues:
		r[0].rotation.x = fposmod(_chemin / r[1], TAU)
	if not _roues.is_empty():                # la route le secoue un peu
		_caisse.rotation.z = 0.012 * sin(_chemin * 5.3) * minf(1.0, _allure)
		_caisse.position.y = 0.012 * absf(sin(_chemin * 7.1)) * minf(1.0, _allure)
	for b in _betes:
		b.aller(maxf(_allure, absf(tourne) * 0.35))
	for g in _gens:
		g.suivre(delta)
	if has_meta("engin"):
		_servir_l_engin(v)
	if not _renes.is_empty():
		_tendre_les_renes()
	if "choisi" in double and (double.choisi or v.get("ennemi", false) or not _anneaux.is_empty()):
		if _anneaux.is_empty():
			var r := 1.75 if _sorte == "engin" or _betes.size() > 1 else 1.15
			_anneaux = [vue.effets.anneau("fruit_2", r, 0.10), vue.effets.anneau("ciel_4", r + 0.1, 0.07)]
			for a in _anneaux:
				add_child(a)
		_anneaux[0].visible = v.get("ennemi", false)
		_anneaux[1].visible = double.choisi


## Portée sur l'épaule, redressée contre le rempart, secouée d'en haut, puis renversée vers le dehors.
func _porter_l_echelle() -> void:
	var dehors: Vector2 = double._dehors
	var n := Vector3(dehors.x, 0, dehors.y).normalized()
	position = vue.vers3(double.position)
	var u := 1.0
	if double.has_meta("portee"):
		var vers: Vector2 = double.get_meta("portee")
		position.y += 1.32
		_caisse.basis = Basis.looking_at(Vector3(vers.x, 0, vers.y), Vector3.UP, true) * Basis(Vector3.RIGHT, PI / 2.0)
		return
	u = float(double.get_meta("leve", 1.0))
	var a := lerpf(PI / 2.0, -0.24, smoothstep(0.0, 1.0, u))      # du sol au mur : la tête part du dehors
	a += 0.05 * sin(vue.horloge * 28.0) * float(double.get_meta("pousse", 0.0))
	if double.has_meta("tombe"):
		a = lerpf(-0.24, PI / 2.0, float(double.get_meta("tombe")))
	_caisse.basis = Basis.looking_at(n, Vector3.UP, true) * Basis(Vector3.RIGHT, a)
