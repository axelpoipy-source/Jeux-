class_name Vue3D
extends Node3D
## Le monde montré en 3D (Axel, 29/12 : « on va passer le jeu complet en 3D »). Le jeu garde toutes ses règles sur sa
## carte plate, qui continue de vivre sans être dessinée ; cette vue en lit les objets et les gens, et les montre.
## 16 unités du monde = 1 mètre. Sous terre et chez soi, la carte plate se dessine encore.
## Réglages : data/vue3d.json ; matières : assets/shaders/relief/ ; modèles : assets/modeles/ (outils/modeles3d/).

const U := 16.0
const COUCHE_PLATE := 1 << 10          # la carte plate vit sur cette couche, que l'écran ne dessine plus
const Terrain := preload("res://scripts/vue3d/terrain_3d.gd")
const Piece := preload("res://scripts/vue3d/piece_3d.gd")
const Tapis := preload("res://scripts/vue3d/tapis_3d.gd")
const Decor := preload("res://scripts/vue3d/decor_3d.gd")
const Acteur := preload("res://scripts/vue3d/acteur_3d.gd")
const GardeRobe := preload("res://scripts/vue3d/garde_robe_3d.gd")

var partie: Node
var carte: Node2D
var conf: Dictionary
var origine := Vector2.ZERO            # unités du monde : le zéro de la 3D, près du personnage
var sols: Array = []                   # rang du terrain -> [couleur, part d'herbe]
var rang_roche := 0
var densite := 1.0
var finesse := 1.0                      # portée des modèles entiers (plus petit sur un téléphone)
var decor: Node3D
var formes: RefCounted                 # contours vrais de tout ce qui est posé : ce qu'on voit est ce qu'on touche
var temps: Node3D                       # pluie, neige, brouillard, éclairs
var batis: Node3D                       # clôtures, champs, ponts et plan qu'on tient
var cite: Node3D                        # la ville : maisons, chantiers, rails (scripts/vue3d/cite_3d.gd)
var plans: Node3D                       # ce qu'on projette d'en haut
var chemins: RefCounted                # rues et sentiers peints dans le sol
var lacet := 0.0                       # tour de la caméra autour du personnage (radians)
var plongee := 0.5
var active := false
var camera: Camera3D
var regard: Node                       # par ses yeux, ou la caméra libre (scripts/vue3d/regard_3d.gd)
const Regard := preload("res://scripts/vue3d/regard_3d.gd")
var _soleil: DirectionalLight3D
var _env: Environment
var _terrains: Dictionary = {}         # Vector2i -> Terrain
var _gen: GenerateurCarte              # générateur à part, pour les morceaux lointains
var _travail: Souffle.Travail = null
var robes := GardeRobe.new(self)
var _acteurs: Dictionary = {}          # identifiant d'instance -> Acteur
var _matieres: Dictionary = {}
var _maillages: Dictionary = {}
var _choix: Dictionary = {}
var _bosses := FastNoiseLite.new()
var _trouble := FastNoiseLite.new()
var _points: Array = []


func configurer(p: Node) -> void:
	partie = p
	conf = Donnees.vue3d
	Portrait3D.vue = self
	plongee = deg_to_rad(float(conf["camera"]["plongee"]))
	_points = conf["relief"]["points"]
	_bosses.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bosses.frequency = 0.0035
	_bosses.fractal_octaves = 3
	_trouble.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_trouble.frequency = 0.03
	camera = Camera3D.new()
	camera.fov = float(conf["camera"]["ouverture"])
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	_soleil = DirectionalLight3D.new()
	_soleil.shadow_enabled = true
	_soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_soleil.directional_shadow_max_distance = 45.0
	_soleil.directional_shadow_split_1 = 0.28
	_soleil.shadow_blur = 1.4
	_soleil.shadow_normal_bias = 1.2
	_soleil.shadow_bias = 0.04
	add_child(_soleil)
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var ciel := Sky.new()
	ciel.sky_material = matiere("ciel")
	ciel.process_mode = Sky.PROCESS_MODE_QUALITY       # ses reflets ne servent pas : ne jamais les recalculer
	ciel.radiance_size = Sky.RADIANCE_SIZE_32
	_env.sky = ciel
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_sky_affect = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.1
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.03
	_env.glow_hdr_threshold = 0.95
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.12
	_env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	decor = Decor.new()
	add_child(decor)
	decor.configurer(self)
	formes = Formes.new()
	formes.vue = self
	var incendie: Node3D = preload("res://scripts/vue3d/incendie_3d.gd").new()
	incendie.vue = self
	add_child(incendie)
	batis = Batis.new()
	batis.vue = self
	add_child(batis)
	cite = Cite3D.new()
	cite.vue = self
	add_child(cite)
	plans = Plans.new()
	plans.vue = self
	add_child(plans)
	chemins = Chemins.new()
	chemins.vue = self
	effets = Effets.new()
	effets.vue = self
	add_child(effets)
	ambiance = preload("res://scripts/vue3d/ambiance_3d.gd").new()
	ambiance.vue = self
	add_child(ambiance)
	vols = preload("res://scripts/vue3d/vols_3d.gd").new()
	vols.vue = self
	add_child(vols)
	moulins = Moulins3D.new()
	moulins.vue = self
	add_child(moulins)
	physique = preload("res://scripts/vue3d/physique_3d.gd").new()
	add_child(physique)
	physique.configurer(self)
	mines = Mines3D.new()
	mines.vue = self
	add_child(mines)
	fosses = Fosses3D.new()
	fosses.vue = self
	add_child(fosses)
	bataille = Bataille3D.new()
	bataille.vue = self
	add_child(bataille)
	crue = Crue3D.new()
	crue.vue = self
	add_child(crue)
	var reperes := Reperes3D.new()
	reperes.vue = self
	add_child(reperes)
	var traces := Traces3D.new()
	traces.vue = self
	add_child(traces)
	temps = Temps.new()
	temps.vue = self
	add_child(temps)
	regard = Regard.new()
	regard.vue = self
	add_child(regard)


## La carte vient d'être construite (ou reconstruite).
func montrer(c: Node2D) -> void:
	for t in _terrains.values():
		t.queue_free()
	for a in _acteurs.values():
		a.queue_free()
	_terrains.clear()
	_acteurs.clear()
	decor.vider()
	batis.vider()
	cite.vider()
	physique.vider()
	plans.vider()
	chemins.vider()
	formes.vider()
	if _travail:
		_travail.abandonner()
	if _presse != null:
		_presse.abandonner()
	_travail = null
	_presse = null
	carte = c
	carte.vue3d = self
	carte.gen.en_relief = true        # dès maintenant : une partie reprise à l'étage y cherche son sol
	effets.guetter(carte.objets)
	_gen = GenerateurCarte.new(carte.gen.graine)
	# le même monde : ce que l'un a cherché, l'autre le sait
	_gen._biomes_elus = carte.gen._biomes_elus
	_gen._rivieres_elues = carte.gen._rivieres_elues
	_gen._bancs_trouves = carte.gen._bancs_trouves
	if _gen.reseau != null and carte.gen.reseau != null:
		_gen.reseau._pans = carte.gen.reseau._pans
	_bosses.seed = carte.gen.graine & 0xffff
	sols.clear()
	for t in carte.gen.terrains:
		var s: Array = conf["sols"].get(t["id"], ["808080", 0])
		sols.append([Color(str(s[0])), float(s[1])])
	rang_roche = int(carte.gen.index_terrain["roche"])
	_horizon_ici = Vector2i(1 << 30, 0)
	matiere("eau").set_shader_parameter("plages", not carte.gen._plage.is_empty())
	carte.visibility_layer = COUCHE_PLATE


# ------------------------------------------------------------------ mesures partagées
func altitude(x: float, y: float) -> float:
	return _gen._b("altitude", x, y) * float(_gen.conf["altitudes"].get("etirement", 1.3))


func relief(a: float) -> float:
	for k in range(1, _points.size()):
		if a < float(_points[k][0]):
			return lerpf(float(_points[k - 1][1]), float(_points[k][1]), clampf((a - float(_points[k - 1][0])) / (float(_points[k][0]) - float(_points[k - 1][0])), 0.0, 1.0))
	return float(_points[-1][1])


## Ce qu'ajoutent collines, falaises et ravines en ce point (scripts/relief.gd) : mètres, paroi, éboulis.
func monts(x: float, y: float) -> Vector3:
	return carte.gen.monts.lire(x, y) if carte.gen.monts != null else Vector3.ZERO


## Le sol loin de l'eau, avant qu'on y bâtisse (m).
func sol_nu(p: Vector2) -> float:
	var h := relief(altitude(p.x, p.y))
	if "vallees" in carte.gen and carte.gen.vallees != null:
		h = carte.gen.vallees.sol(p, h)
	return h + bosse(p.x, p.y) * float(conf["relief"]["bosses_m"]) + monts(p.x, p.y).x


## Une montée ralentit, une descente entraîne un peu : part de l'allure à plat, en allant de p vers d.
func effort(p: Vector2, d: Vector2) -> float:
	var l: Array = conf["demarche"]["pente"]
	if sous_terre or dedans >= 0 or not pret_a(p):
		return 1.0
	var m := (pied_a(p + d * U * 0.8) - pied_a(p - d * U * 0.4)) / 1.2
	return clampf(1.0 - m * float(l[0] if m > 0.0 else l[1]), float(l[2]), float(l[3]))


func bosse(x: float, y: float) -> float:
	return _bosses.get_noise_2d(x, y)


## Les buttes d'un champ de bataille : [centre, demi-axes], et les morceaux de sol à refaire pour elles.
var buttes: Array = []
var a_refaire: Dictionary = {}
var changes: Dictionary = {}              # morceaux où une chose vient d'être prise, posée ou abattue


## De combien de mètres une butte soulève le sol en ce point.
func butte(p: Vector2) -> float:
	var h := 0.0
	for b in buttes:
		h = maxf(h, 1.0 - smoothstep(0.25, 1.0, ((p - b[0]) / b[1]).length()))
	return h * float(conf["relief"].get("butte_m", 1.7))


func trouble(x: float, y: float) -> float:
	return _trouble.get_noise_2d(x, y)


func hauteur(p: Vector2) -> float:
	if carte.gen.dedans(p):
		return carte.gen.haut_piece(p)               # l'escalier des grands bâtiments
	var t = _terrains.get(carte.morceau_de(p))
	return t.hauteur(p) if t != null and t.pret else 0.0


## Le sol de p est-il déjà modelé ?
func pret_a(p: Vector2) -> bool:
	var t = _terrains.get(carte.morceau_de(p))
	return t != null and t.pret


## Ce que l'on a sous les pieds en p : le sol, ou le tablier d'un pont.
func pied_a(p: Vector2) -> float:
	return maxf(hauteur(p), batis.tablier(p)) if not carte.ponts.is_empty() else hauteur(p)


## À cette profondeur, l'eau arrive au ventre : on nage (Axel, 1er janvier), le corps à cette hauteur sous l'eau.
const NAGE_M := 1.02


## Le courant de l'eau en p (m/s, sur la carte), calculé sur le vrai lit (terrain_3d._courants) : il porte le nageur et ce
## qui flotte, et fait tourner les roues. Après la pluie, il force.
func courant(p: Vector2) -> Vector2:
	var t = _terrains.get(carte.morceau_de(p))
	return t.courant(p) * vigueur() if t != null and t.pret and not sous_terre else Vector2.ZERO


## Profondeur de l'eau en p (m), négative au sec.
func profondeur(p: Vector2) -> float:
	return eau(p) - hauteur(p)


## À quelle hauteur se tient quelqu'un en p : au sol, sur la pierre où il a sauté, ou porté par l'eau.
func appui(p: Vector2, franchit := 0.0) -> float:
	var y: float = pied_a(p) + formes.marche(p, franchit)
	return maxf(y, surface(p) - NAGE_M) if carte.eau_a(p) != 0 and not carte.sur_pont(p) else y


## Ce qui a un modèle mais pas de contour à hauteur de corps (un caillou, un silex) n'arrête personne.
func se_franchit(o: Node) -> bool:
	if not o.has_meta("franchi"):
		var nom: String = modele_de(o.def, o.position) if "def" in o and not o.est_bati() else ""
		o.set_meta("franchi", nom != "" and existe(nom))
	return o.get_meta("franchi")


## Où passe le dessous des rails en p : sur leur lit de pierres, ou sur le pont.
func voie_a(p: Vector2) -> float:
	return pied_a(p) + 0.08


## La bouche d'une cheminée du modèle nom : son point le plus haut autour de l'abscisse x (mètres), ou partout.
func bouche(nom: String, x := INF) -> Vector3:
	var cle := "%s %.1f" % [nom, x]
	if not _bouches.has(cle):
		var me := maillage(nom)
		var haut := -1.0
		for k in me.get_surface_count():
			for v in (me.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if (x == INF or absf(v.x - x) < 1.6):
					haut = maxf(haut, v.y)
		var s := Vector3.ZERO
		var n := 0
		for k in me.get_surface_count():
			for v in (me.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if (x == INF or absf(v.x - x) < 1.6) and v.y > haut - 0.12:
					s += v
					n += 1
		_bouches[cle] = s / maxi(1, n)
	return _bouches[cle]


var _bouches: Dictionary = {}


## La fumée d'une cheminée (data/vue3d.json « fumees » : teinte, force, largeur, hauteur).
func fumee(sorte: String, graine: int) -> Node3D:
	var c: Dictionary = conf["fumees"][sorte]
	var n := Node3D.new()
	for k in int(c.get("voiles", 3)):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qm.center_offset = Vector3(0, 0.5, 0)
		q.mesh = qm
		var mt: ShaderMaterial = matiere("vapeur").duplicate()
		mt.set_shader_parameter("graine", float(graine % 97) * 0.37 + k * 2.3)
		mt.set_shader_parameter("force", float(c["force"]))
		mt.set_shader_parameter("teinte", Color(str(c["teinte"])))
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3([0.0, 0.12, -0.10][k] * float(c["taille"][0]) * 0.3, -0.15, 0.0)
		q.scale = Vector3(float(c["taille"][0]), float(c["taille"][1]), 1.0) * [1.0, 0.8, 0.9][k]
		n.add_child(q)
	return n


## Part d'herbe du sol en p, de 0 à 1.
func herbe_a(p: Vector2) -> float:
	var t = _terrains.get(carte.morceau_de(p))
	return t.herbe_a(p) if t != null and t.pret else 1.0


## Hauteur de l'eau en p (loin sous terre s'il n'y en a pas).
func eau(p: Vector2) -> float:
	var t = _terrains.get(carte.morceau_de(p))
	return t.eau(p) + (_debit.x * t.riviere(p) if _debit.x != 0.0 else 0.0) if t != null and t.pret else -100.0


## La surface de l'eau en p en ce moment, vague comprise : ce qui flotte y monte et y descend.
func surface(p: Vector2) -> float:
	return eau(p) + houle(p)


## Ce que la houle de la mer soulève en p (m), 0 ailleurs.
func houle(p: Vector2) -> float:
	var t = _terrains.get(carte.morceau_de(p))
	if t == null or not t.pret or not "_large" in t or t._large.is_empty():
		return 0.0
	var l: Vector4 = t.large(p)
	return Houle3D.hauteur((p - origine) / U, l.z, _houle.x, _houle.y) * ((1.0 - l.w) if t._plages else smoothstep(0.0, 4.0, l.z)) if l.z > 0.0 else 0.0


# ------------------------------------------------------------------ le débit des rivières
var _debit := Vector2(0, 1)             # mètres de plus ou de moins, vitesse par rapport à l'ordinaire
var _vise := 0.0
var _regarde_le_ciel := -1000.0


func vigueur() -> float:
	return _debit.y


## La pluie des derniers jours gonfle les rivières, l'été les assèche, la fonte des neiges les remplit au printemps
## (data/vue3d.json « debit »). Tout se relit dans le temps qu'il a fait : rien à garder dans la partie.
func _grossir_les_rivieres(delta: float) -> void:
	var c: Dictionary = conf["debit"]
	_regarde_le_ciel -= delta
	var d_abord := _regarde_le_ciel < -900.0
	if _regarde_le_ciel <= 0.0:
		_regarde_le_ciel = 2.0
		var m := Etat.meteo()
		var n := int(m.get("periode", 0))
		var eau := float(c["pluies"].get(m.get("id", ""), 0.0)) * float(m.get("force", 1.0))
		var garde := 1.0
		for k in range(1, int(c["periodes"]) + 1):
			garde *= float(c["garde"])
			if n - k >= 0:
				eau += garde * float(c["pluies"].get(Etat.temps_periode(n - k, Etat.biome_ici), 0.0))
		_vise = clampf(float(c["saisons"].get(Etat.saison().get("id", ""), 0.0)) + eau, -1.0, 1.0)
	var h := _vise * float(c["monte_m"] if _vise > 0.0 else c["baisse_m"])
	_debit.x = h if d_abord else lerpf(_debit.x, h, 1.0 - exp(-delta / float(c["suit_s"])))
	_debit.y = clampf(1.0 + _debit.x * float(c["force"]), 0.5, 1.7)
	RenderingServer.global_shader_parameter_set("debit", _debit)


var _houle := Vector2(0, 1)             # secondes, force


## Le vent lève la mer ; le temps des vagues avance du même pas que le reste.
func _lever_la_houle(delta: float) -> void:
	var c: Dictionary = conf["vagues"]
	_houle.x = fmod(_houle.x + delta, Houle3D.VAGUE_S * 500.0)
	_houle.y = clampf(float(c["force"]) + (temps._souffle - 1.0) * float(c["vent"]), 0.5, float(c["force_max"]))
	RenderingServer.global_shader_parameter_set("houle", _houle)


## La mer jusqu'à l'horizon : au-delà des morceaux bâtis, de grands carreaux d'eau, là où il n'y a que la mer. Refaite
## quand on change de morceau, et seulement s'il y a de la mer alentour.
var _horizon: MeshInstance3D
var _horizon_ici := Vector2i(1 << 30, 0)


func _prolonger_la_mer() -> void:
	var c: Vector2i = carte.morceau_de(ici())
	if _horizon != null:
		_horizon.visible = not sous_terre and dedans < 0
	var cle := c + Vector2i(0, 1 << 20) * _rayon(ici())
	if cle == _horizon_ici or sous_terre or dedans >= 0 or _travail != null:
		return
	_horizon_ici = cle
	if _horizon == null:
		_horizon = MeshInstance3D.new()
		_horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon.extra_cull_margin = 50.0
		add_child(_horizon)
	var r := _rayon(ici())
	var loin := r + int(conf["vagues"]["horizon_morceaux"])
	var cote: float = carte.n * carte.case_u
	var mer := float(_gen.conf["altitudes"]["mer"])
	var l := 2 * loin + 2
	var ds := PackedFloat32Array()
	for j in l:
		for i in l:
			ds.append((mer - altitude((c.x - loin + i) * cote, (c.y - loin + j) * cote)) / 0.005)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var us := PackedVector2Array()
	var cu := PackedFloat32Array()
	var y := -float(conf["relief"]["berge_m"])
	for j in l - 1:
		for i in l - 1:
			if maxi(absi(i - loin), absi(j - loin)) <= r:
				continue
			var k := j * l + i
			if minf(minf(ds[k], ds[k + 1]), minf(ds[k + l], ds[k + l + 1])) <= 0.0:
				# une terre pas encore bâtie : au loin, si la mer la borde, on la tient pour de l'eau, sinon l'horizon a des trous
				if maxi(absi(i - loin), absi(j - loin)) < r + 3:
					continue
				var au_bord := false
				for z in [Vector2i(-2, 0), Vector2i(3, 0), Vector2i(0, -2), Vector2i(0, 3), Vector2i(-2, -2), Vector2i(3, 3), Vector2i(3, -2), Vector2i(-2, 3)]:
					au_bord = au_bord or ds[clampi(j + z.y, 0, l - 1) * l + clampi(i + z.x, 0, l - 1)] > 0.0
				if not au_bord:
					continue
			for e in [0, 1, l, 1, l + 1, l]:
				vs.append(vers3_plat(Vector2(c.x - loin + i + e % l, c.y - loin + j + e / l) * cote) + Vector3(0, y, 0))
				ns.append(Vector3.UP)
				cs.append(Color(1, 1, 0, 0))
				us.append(Vector2.ZERO)
				cu.append_array(PackedFloat32Array([maxf(ds[k + e], 60.0), -float(conf["vagues"]["fond_m"]), 0.0, 1.0]))
	if vs.is_empty():
		_horizon.mesh = null
		return
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_TEX_UV] = us
	a[Mesh.ARRAY_CUSTOM0] = cu
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	me.surface_set_material(0, matiere("eau"))
	_horizon.mesh = me


func vers3_plat(p: Vector2) -> Vector3:
	return Vector3((p.x - origine.x) / U, 0.0, (p.y - origine.y) / U)


## Point du monde -> point de la 3D, sur le sol.
func vers3(p: Vector2, haut := 0.0) -> Vector3:
	return Vector3((p.x - origine.x) / U, hauteur(p) + haut, (p.y - origine.y) / U)


## Point du monde (haut en unités au-dessus du sol) -> point de l'écran, dans les mesures de l'interface.
func vers_ecran(p: Vector2, haut := 0.0) -> Vector2:
	var q := vers3(p, haut / U)
	if regard.part > 0.5 and p.distance_to(partie.humain.position) < 1.2 * U:      # ce qui se dit au-dessus de lui se lit devant ses yeux
		return get_viewport().get_visible_rect().size * Vector2(0.5, 0.66) - Vector2(0, haut)
	if camera.is_position_behind(q):
		if not regard.regarde_seul():
			return Vector2(-10000, 10000)
		var l := camera.global_transform.affine_inverse() * q             # derrière soi : du côté où se tourner
		return Vector2(signf(l.x) * 10000.0, 2000.0)
	return camera.unproject_position(q)


## Point de l'écran -> point du sol, le long du regard.
func vers_monde(q: Vector2) -> Vector2:
	var o := camera.project_ray_origin(q)
	var d := camera.project_ray_normal(q)
	var t := 0.5
	var avant := t
	while t < 160.0:
		var r := o + d * t
		if r.y <= hauteur(Vector2(r.x, r.z) * U + origine):
			for k in 8:
				var mi := (avant + t) / 2.0
				var rm := o + d * mi
				if rm.y <= hauteur(Vector2(rm.x, rm.z) * U + origine):
					t = mi
				else:
					avant = mi
			break
		avant = t
		t += maxf(0.25, t * 0.02)
	var f := o + d * t
	return Vector2(f.x, f.z) * U + origine


## Le point du monde à donner aux règles du jeu pour ce que montre l'écran en q : sur une chose, le milieu de son
## dessin plat (les règles y retrouvent la chose), sinon le sol.
func point_vise(q: Vector2) -> Vector2:
	var sol := vers_monde(q)
	var meilleur: Node2D = null
	var pres := INF
	for o in carte.autour(sol, 420.0, true) + carte.humains() + (carte.ames.a_toucher() if carte.ames != null else []):
		if not is_instance_valid(o) or not o.visible or o == partie.humain and regard.part > 0.0 or ("def" in o and (not o.offert() or not o.est_interactif())):
			continue
		var t := taille_de(o)
		var pied := vers3(o.position)
		if camera.is_position_behind(pied):
			continue
		var a := camera.unproject_position(pied)
		var b := camera.unproject_position(pied + Vector3(0, t.y, 0))
		var large := absf(b.y - a.y) / maxf(t.y, 0.1) * t.x
		var r := Rect2(minf(a.x, b.x) - large / 2.0, b.y, large, a.y - b.y).grow(4.0)
		var d := camera.global_position.distance_to(pied)
		if r.has_point(q) and d < pres:
			pres = d
			meilleur = o
	if carte.cite != null and carte.cite.existe():
		for l in carte.cite.lots():
			var s = carte.cite._noeuds.get(int(l["k"]))
			if s == null or not is_instance_valid(s) or not s.visible or s.position.distance_squared_to(sol) > 90000.0:
				continue
			var n: String = cite.modele(l, str(l["r"]) if str(l["r"]) != "" else str(l["v"])) if l["t"] != "champs" else ""
			var pied := vers3(s.position)
			if n == "" or camera.global_position.distance_to(pied) > pres:
				continue
			if _dans_la_boite(q, pied, maillage(n).get_aabb()):
				pres = camera.global_position.distance_to(pied)
				meilleur = null
				sol = s.position - Vector2(0, 10)
	if meilleur == null:
		return sol
	return meilleur.rect_clic().get_center()


func _dans_la_boite(q: Vector2, pied: Vector3, b: AABB) -> bool:
	var o := camera.project_ray_origin(q) - pied
	return b.intersects_ray(o, camera.project_ray_normal(q)) != null


## Largeur et hauteur d'une chose, en mètres.
func taille_de(o: Node) -> Vector2:
	var def: Dictionary = o.def if "def" in o else {}
	if def.is_empty():
		return Vector2(0.7, 1.8)
	var nom := modele_de(def, o.position)
	if nom != "":
		var b := maillage(nom).get_aabb()
		return Vector2(maxf(b.size.x, b.size.z) * 0.8, b.size.y) * echelle_de(def)
	var r: Rect2 = o.rect_clic()
	return r.size / U


## Le joueur pousse vers le haut de l'écran : vers où cela mène sur la carte.
func tourner(d: Vector2) -> Vector2:
	return d.rotated(-lacet)


# ------------------------------------------------------------------ matières et modèles
func matiere(nom: String) -> Material:
	if nom == "vitre":
		if _vitre == null:
			_vitre = StandardMaterial3D.new()
			_vitre.albedo_color = Color(0.05, 0.06, 0.08)
			_vitre.roughness = 0.15
			_vitre.emission_enabled = true
			_vitre.emission = Color("cfe0ec")
		return _vitre
	if not _matieres.has(nom):
		var mt := ShaderMaterial.new()
		# mêmes matières, autres habitudes : la pierre et le bois prennent la neige, les aiguilles restent l'hiver
		mt.shader = load("res://assets/shaders/relief/%s.gdshader" % {"bati_mur": "bati_dedans", "aiguilles": "feuillage", "houppes": "feuillage", "houppes_vertes": "feuillage", "houppes_aiguilles": "feuillage", "vivant": "argile", "tapis": "herbe", "roche": "argile", "ecorce": "argile", "mur": "argile", "sol_dedans": "argile"}.get(nom, nom))
		if nom in ["roche", "ecorce"]:
			mt.set_shader_parameter("peinte", true)
			mt.set_shader_parameter("peinture", load("res://assets/shaders/relief/bruits/%s_peinte.png" % nom))
			mt.set_shader_parameter("peinture_ech", Vector2(0.42, 0.42) if nom == "roche" else Vector2(1.1, 0.7))
		if nom in ["argile", "roche", "ecorce", "mur", "sol_dedans"]:
			mt.set_shader_parameter("dehors", true)
		if nom in ["feuillage", "aiguilles", "argile", "roche", "ecorce", "vivant", "mur", "sol_dedans"]:
			mt.set_shader_parameter("feuilles", load("res://assets/modeles/feuilles.png"))
		if nom in ["argile", "ecorce", "roche"]:
			mt.set_shader_parameter("ecorces", load("res://assets/shaders/relief/bruits/ecorces.png"))
		if nom in ["vivant", "argile"]:
			mt.set_shader_parameter("pelage", load("res://assets/shaders/relief/bruits/pelage_peint.png"))
		if nom == "bati_dedans":
			mt.set_shader_parameter("coupe", 0.35)       # un meuble bas ne s'efface que vu d'en dessous, dans l'escalier
		if nom == "mur":
			mt.set_shader_parameter("coupe", true)
		if nom.begins_with("houppes"):
			mt.set_shader_parameter("houppe", true)
			mt.set_shader_parameter("masse", load("res://assets/shaders/relief/bruits/masse_%s.png" % ("aiguilles" if nom == "houppes_aiguilles" else "feuilles")))
		if nom in ["feuillage", "houppes"]:
			mt.set_shader_parameter("caduc", true)
		if nom == "sol_monde":
			for t in ["herbe_peinte", "terre_peinte", "roche_peinte"]:
				mt.set_shader_parameter(t, load("res://assets/shaders/relief/bruits/%s.png" % t))
		if nom == "galerie":
			for t in ["roche_peinte", "terre_peinte"]:
				mt.set_shader_parameter(t, load("res://assets/shaders/relief/bruits/%s.png" % t))
		if nom in ["herbe", "tapis"]:
			mt.set_shader_parameter("teinte_recue", true)
			mt.set_shader_parameter("portee", float(conf["herbe"]["portee_m"]) if nom == "herbe" else Tapis.portee(self))
			mt.set_shader_parameter("pres", 0.0 if nom == "herbe" else Tapis.pres(self))
		_matieres[nom] = mt
	return _matieres[nom]


var _scenes: Dictionary = {}
const Rouage = preload("res://scripts/vue3d/rouage_3d.gd")
func scene(nom: String, vivant := false) -> Node3D:
	var ch := "res://assets/modeles/%s.glb" % nom
	if not _scenes.has(nom):
		_scenes[nom] = load(ch)            # gardée : relue du disque à chaque bête croisée, elle figeait l'image
	var s: Node3D = _scenes[nom].instantiate()
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		_habiller(mi.mesh, vivant, nom)
	return s


## La pierre et le bois des arbres prennent leur matière dessinée : une roche se reconnaît à son nom (« roches »),
## un arbre à son feuillage.
func _habiller(me: Mesh, vivant: bool, nom := "") -> void:
	if nom in ["homme", "femme", "enfant"]:                 # la garde-robe s'en charge
		return
	var roche: bool = conf["roches"].any(func(d): return nom.begins_with(d))
	var noms: Array = range(me.get_surface_count()).map(func(k): return me.surface_get_material(k).resource_name if me.surface_get_material(k) != null else "")
	var arbre: bool = not roche and nom != "abri" and noms.any(func(x): return x in ["feuillage", "aiguilles"] or x.begins_with("houppes"))
	for k in me.get_surface_count():
		var a := me.surface_get_material(k)
		if vivant and a == _matieres.get("argile"):       # déjà montré une fois comme une chose posée là : c'est un vivant
			me.surface_set_material(k, matiere("vivant"))
		elif not a is ShaderMaterial and a != null and a != _vitre:
			me.surface_set_material(k, matiere(a.resource_name if a.resource_name != "argile" else "vivant" if vivant else "roche" if roche else "ecorce" if arbre else "argile"))


func maillage(nom: String) -> Mesh:
	if not _maillages.has(nom):
		var s := scene(nom)
		_maillages[nom] = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		s.free()
	return _maillages[nom]


## Rend pâle tout ce que porte n : ce n'est encore qu'un plan (rouge s'il ne peut pas se poser là).
func palir(n: Node, rouge := false) -> void:
	var nom := "fantome_rouge" if rouge else "fantome"
	if not _matieres.has(nom):
		var mt := ShaderMaterial.new()
		mt.shader = load("res://assets/shaders/relief/fantome.gdshader")
		if rouge:
			mt.set_shader_parameter("teinte", Color("ff6a58"))
		_matieres[nom] = mt
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		mi.material_override = _matieres[nom]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ce qui est déjà déposé sur un chantier, de 0 à 1.
func part_batie(o: Node) -> float:
	var cout: Dictionary = carte.camp.recette(str(o.chantier.get("recette", ""))).get("cout", {})
	var d: Dictionary = carte.camp.depose(o)
	var a := 0.0
	var b := 0.0
	for id in cout:
		a += minf(float(d.get(id, 0)), float(cout[id]))
		b += float(cout[id])
	return a / b if b > 0.0 else 1.0


## Le modèle d'un objet, ou "" s'il n'en a pas encore.
func modele_de(def: Dictionary, p: Vector2) -> String:
	var id := str(def.get("modele_3d", def.get("id", "")))
	if not _choix.has(id):
		var l: Array = []
		for cle in [id, str(def.get("herite_de", "")), str(def.get("espece", "")), str(def.get("categorie", ""))]:      # chez les voisins, on bâtit comme chez nous
			if conf["modeles"].has(cle):
				l = conf["modeles"][cle]
			elif cle != "" and existe(cle):         # un modèle porte le nom de la chose ; « nom2 » en est une variante
				l = [cle, cle + "2"]
			if not l.is_empty():
				break
		_choix[id] = l.filter(existe)
	var c: Array = _choix[id]
	if id.begins_with("galets") and not _au_bord_de_l_eau(p):      # l'eau seule arrondit les pierres : ailleurs, elles sont cassées
		c = ["cailloux", "cailloux2", "cailloux3"]
	return "" if c.is_empty() else c[absi(hash(Vector2i(p))) % c.size()]


var _bords: Dictionary = {}

func _au_bord_de_l_eau(p: Vector2) -> bool:
	if carte == null:                              # au studio des photos (outils/lisse/rendus.gd), pas de carte
		return false
	var q := Vector2i(p)
	if not _bords.has(q):
		_bords[q] = [40.0, 90.0].any(func(r): return range(8).any(func(k): return carte.eau_a(p + Vector2.from_angle(k * PI / 4.0) * r) != 0))
	return _bords[q]


var _existe: Dictionary = {}           # demandé des centaines de fois par image
func existe(nom: String) -> bool:
	if not _existe.has(nom):
		_existe[nom] = ResourceLoader.exists("res://assets/modeles/%s.glb" % nom)
	return _existe[nom]


var _echelles: Dictionary = {}

## Part de son modèle que garde une chose : une pierre à la taille du personnage (data/vue3d.json « pierres »).
func echelle_de(def: Dictionary) -> float:
	var id := str(def.get("id", ""))
	if not _echelles.has(id):
		var t: Dictionary = conf["pierres"]["taille"]
		_echelles[id] = 1.0
		for debut in t:
			if id.begins_with(debut):
				_echelles[id] = float(t[debut])
	return _echelles[id]


## sol : là où la chose repose vraiment, si on l'a écartée de p. Une pierre se couche dans la pente (Axel, 2/1/2027).
func pose_de(def: Dictionary, nom: String, p: Vector2, ici: Vector3, sol := Vector2.INF) -> Transform3D:
	if def.has("camp") or str(def.get("categorie", "")) in conf["poses_droites"] or str(def.get("id", "")) in conf["poses_droites"]:
		return Transform3D(Basis.from_scale(Vector3.ONE * echelle_de(def)), ici)      # bâti, bouche de grotte : tourné vers nous
	var h := absi(hash([Vector2i(p), "pose"]))
	var v: Array = conf["pierres"]["varie"] if str(def.get("categorie", "")) in ["rocher", "bloc_mine", "craie_mine"] else [0.86, 1.14]
	var e := echelle_de(def) * lerpf(float(v[0]), float(v[1]), float(h % 997) / 997.0)
	var b := Basis(Vector3.UP, float(h % 6283) / 1000.0)
	if str(def.get("categorie", "")) in conf["pierres"]["suivent_la_pente"] and not carte.gen.dedans(p):
		var f: Dictionary = formes.de(nom)
		var large: float = float(f.get("r", 0.3)) * e
		var n := normale(p if sol == Vector2.INF else sol, clampf(large, 0.3, 1.2))
		var pente := Vector3.UP.angle_to(n)
		if pente > 0.03:
			# une aiguille de roche reste presque droite, et s'enfonce d'autant ; un bloc se couche tout à fait
			var suit := clampf(1.7 - 0.5 * float(f.get("h", 0.3)) / maxf(0.1, float(f.get("r", 0.3))), 0.35, 1.0)
			b = Basis(Vector3.UP.cross(n).normalized(), pente * suit) * b
			ici -= n * large * (0.08 * pente + 0.9 * tan(minf(pente * (1.0 - suit), 1.0)))
	return Transform3D(b.scaled(Vector3(e, e, e)), ici)


## La droite qui sort du sol en p, prise sur r mètres de part et d'autre.
func normale(p: Vector2, r: float) -> Vector3:
	var h := hauteur(p)
	var v := []
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		v.append(hauteur(p + d * U) if pret_a(p + d * U) else NAN)
	var x: float = (v[0] if not is_nan(v[0]) else h) - (v[1] if not is_nan(v[1]) else h)
	var y: float = (v[2] if not is_nan(v[2]) else h) - (v[3] if not is_nan(v[3]) else h)
	return Vector3(-x / (r * (1.0 if is_nan(v[0]) or is_nan(v[1]) else 2.0)), 1.0, -y / (r * (1.0 if is_nan(v[2]) or is_nan(v[3]) else 2.0))).normalized()


## 0 : ce qui ne bouge pas (un bâtiment) ; 1 : un arbre, un gros bloc ; 2 : une pierre, un buisson, qui laissent la place.
func leger(def: Dictionary) -> int:
	if def.has("camp"):
		return 0
	var c := str(def.get("categorie", ""))
	return 2 if c in conf["decor"]["legers"] else 1 if c in conf["decor"]["lourds"] else 0


var a_ecarter: Dictionary = {}         # morceaux où une pierre doit laisser la place à ce qui vient de se poser


## Une chose pleine vient de se poser en p : si l'herbe d'ici ne la connaissait pas, elle se refait.
func herbe_genee(p: Vector2) -> void:
	var t = _terrains.get(carte.morceau_de(p))
	if t == null or not "a_reherber" in t:
		return
	var cle := Vector2i(p)
	if not t.connus.has(cle):
		t.connus[cle] = true
		if is_instance_valid(t.tapis):         # ses fleurs non plus ne traversent pas une pierre
			t.tapisse = false
		if not t._herbe.is_empty():
			t.a_reherber = true


## Le dessin plat d'une chose sans modèle, debout face à la caméra.
func dessin_de(def: Dictionary, p: Vector2) -> Sprite3D:
	if not def.has("sprite") or str(def.get("id", "")) in conf["invisibles"]:
		return null
	var decl: Dictionary = def["sprite"].duplicate()
	if decl.has("variantes"):
		decl["feuille"] = decl["variantes"][absi(hash(Vector2i(p))) % decl["variantes"].size()]
	var a: AnimatedSprite2D = FabriqueSprites.creer(decl)
	var s := Sprite3D.new()
	regler_dessin(s, a)
	a.free()
	return s


func regler_dessin(s: Sprite3D, a: AnimatedSprite2D) -> void:
	var t: Texture2D = a.sprite_frames.get_frame_texture(a.animation, a.frame) if a.sprite_frames.has_animation(a.animation) else null
	if t == null:
		s.visible = false
		return
	if s.get_meta("image", null) != t:
		s.set_meta("image", t)
		s.texture = Donnees.a_montrer(t)
	s.pixel_size = absf(a.scale.y) / U
	s.centered = a.centered
	s.offset = Vector2(a.offset.x, -a.offset.y) + Vector2(a.position.x, -a.position.y) / maxf(absf(a.scale.y), 0.01) \
		+ (Vector2.ZERO if a.centered else Vector2(0, -t.get_height()))
	s.flip_h = a.flip_h
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


# ------------------------------------------------------------------ à chaque image
func _process(delta: float) -> void:
	_alleger(delta)
	delta = Cadence.pas(delta)               # la vue avance du même pas que le héros, sinon elle tremble autour de lui
	_pas_image = delta
	horloge += delta
	if carte != null and is_instance_valid(carte):
		carte.gen.en_relief = true
	if carte == null or not is_instance_valid(carte) or partie.humain == null or not is_instance_valid(partie.humain):
		_basculer(false)
		return
	var h: Node2D = partie.humain
	sous_terre = carte.gen.sous_terre(h.position)
	dedans = carte.gen.rang_interieur(h.position) if carte.dedans(h.position) else -1
	_basculer((sous_terre or dedans >= 0 or carte.au_grand_air(h.position)) and carte.visible)
	if not active:
		return
	if origine.distance_to(ici()) > 24000.0:
		_recentrer(ici())
	_suivre_terrain(ici() + (_elan_du_heros() if not partie.vue_haute else Vector2.ZERO))
	_suivre_acteurs(delta)
	chemins.suivre(delta)
	_cadrer(h)
	_suivre_plafond()
	_eclaircir_l_herbe()
	temps.avancer(delta, h)
	ambiance.avancer(delta, h)
	vols.avancer(delta, h)
	_lever_la_houle(delta)
	_grossir_les_rivieres(delta)
	_prolonger_la_mer()
	if _piece is GrandePiece:
		_piece.suivre(delta, vise_vu, _nuit_du_ciel())
		if not _a_preparer.is_empty() and GrandePiece.preparer(self, _a_preparer[0], 1.5):
			_a_preparer.pop_front()
	if _image % 3 == 0 or temps.flash > 0.0 or sous_terre or dedans >= 0 or _ciel_change:      # le soleil n'avance pas d'une image à l'autre
		_eclairer()


## Le milieu de ce qu'on regarde : le personnage, ou la cité vue d'en haut.
func ici() -> Vector2:
	if regard.libre:
		return regard.lieu
	return partie._cam if partie.vue_haute and not is_nan(partie._cam.x) else partie.humain.position


func _basculer(oui: bool) -> void:
	_ciel_change = _image < 30
	if oui == active and visible == oui:
		return
	_ciel_change = true
	active = oui
	visible = oui
	Cadence.en_3d = oui
	camera.current = oui
	var ecran := get_viewport()
	# sans ce lissage, chaque brin et chaque contour se découpe en marches d'escalier
	if oui and not _partie_la:
		_partie_la = true
		var k := _palier_de_depart()
		if k > 0:
			regler_la_qualite(k)
		get_tree().root.size_changed.connect(_tailler_l_image)
	_tailler_l_image()
	if oui:
		ecran.canvas_cull_mask &= ~COUCHE_PLATE
	else:
		ecran.canvas_cull_mask |= COUCHE_PLATE


func _recentrer(p: Vector2) -> void:
	origine = (p / (U * 24.0)).floor() * U * 24.0
	_horizon_ici = Vector2i(1 << 30, 0)
	for m in _terrains:
		_terrains[m].position = vers3_plat(Vector2(m) * carte.n * carte.case_u)
		_terrains[m].signature = ""
		_garnir(m)
	batis.tout_refaire()
	cite.tout_refaire()


func _rayon(p: Vector2) -> int:
	return 1 if carte.dedans(p) else int(conf["grotte"]["rayon"] if carte.gen.sous_terre(p) else conf["rayon_lointain"]) + (int(partie.vue_haute) if not regard.libre else 1 + int(regard.haut - hauteur(p) > 15.0))


## On a creusé là : l'herbe y est refaite.
func reherber(coin: Vector2, cote: float) -> void:
	for m in _terrains:
		var t = _terrains[m]
		if "a_reherber" in t and not t._herbe.is_empty():
			var l: float = t.n * carte.case_u
			if Rect2(Vector2(m) * l, Vector2(l, l)).grow(2.0).intersects(Rect2(coin, Vector2(cote, cote))):
				t.a_reherber = true
				t.tapisse = false


var _presse: Souffle.Travail = null     # le décor changé sous les yeux du joueur, mené avant tout le reste


func _suivre_terrain(p: Vector2) -> void:
	var c: Vector2i = carte.morceau_de(p)
	var r := _rayon(p)
	for m in _terrains.keys():
		if maxi(absi(m.x - c.x), absi(m.y - c.y)) > r + 1:
			# le travail qui modelait ce morceau s'en va avec lui : sans cela on l'attendait pour toujours, et plus rien ne se bâtissait
			if _travail != null and (_travail._f.get_object() == _terrains[m] or m in _travail._f.get_bound_arguments()):
				_travail.abandonner()
				_travail = null
			_terrains[m].queue_free()
			decor.oublier(m)
			formes.retirer(m)
			_terrains.erase(m)
	for m in a_ecarter:
		if m is int:
			a_ecarter.erase(m)
			if _acteurs.has(m) and is_instance_valid(_acteurs[m].double):
				_acteurs[m].laisser_la_place()
			break
	# ce qu'on prend disparaît en quelques images, même si le lointain se construit encore ; jamais d'une traite, l'image se figerait
	if _presse == null:
		for m in changes:
			changes.erase(m)
			_presse = Souffle.Travail.new(_garnir.bind(m))
			break
	if _presse != null:
		if _presse.avancer(7.0):
			_presse = null
		return
	if _travail != null:
		if _travail.avancer(8.0 if _prepare else (4.0 if _terrains.size() > 6 else 40.0)):
			_travail = null
		return
	for m in a_refaire.keys():             # une butte s'élève : le nouveau sol prend la place de l'ancien d'un coup
		a_refaire.erase(m)
		if _terrains.has(m) and _terrains[m].pret:
			_travail = Souffle.Travail.new(_refaire.bind(m))
			return
	# le plus proche qui manque
	var voulu := Vector2i.ZERO
	var d := 1 << 30
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var m := c + Vector2i(i, j)
			if i * i + j * j < d and not _terrains.has(m):
				d = i * i + j * j
				voulu = m
	if d <= 2:
		_travail = Souffle.Travail.new(_batir.bind(voulu))
		return
	for m in a_ecarter:                    # une fois les voisins posés, et par petites parts : sinon tout se redispose à chaque voisin
		if m is int:
			continue
		a_ecarter.erase(m)
		if _terrains.has(m) and _terrains[m].pret:
			_terrains[m].signature = ""
			_travail = Souffle.Travail.new(_garnir.bind(m))
			return
		break
	# l'herbe près du personnage passe avant les lointains : il ne la rattrape jamais en courant
	for m in _terrains:
		var t = _terrains[m]
		var pres := maxi(absi(m.x - c.x), absi(m.y - c.y)) <= 1
		if pres and t.pret and "a_reherber" in t and t.a_reherber:
			_travail = Souffle.Travail.new(t.herber.bind(true))
			return
		if pres != not t._herbe.is_empty() and t.pret and not t.get_meta("sans_herbe", false):
			t.set_meta("sans_herbe", pres)       # un morceau sans herbe ne se redemande pas
			_travail = Souffle.Travail.new(t.herber.bind(pres))
			return
		if pres and t.pret and not t.tapisse:
			_travail = Souffle.Travail.new(t.tapisser)
			return
		if not pres:
			t.set_meta("sans_herbe", false)
	if d < 1 << 30:
		_travail = Souffle.Travail.new(_batir.bind(voulu))
		return
	for m in _terrains:                    # le tapis des lointains vient quand tout le pays est là
		if _terrains[m].pret and not _terrains[m].tapisse:
			_travail = Souffle.Travail.new(_terrains[m].tapisser)
			return
	if _image % 3 != 0:
		return
	_tour = (_tour + 1) % maxi(1, _terrains.size())
	_travail = Souffle.Travail.new(_garnir.bind(_terrains.keys()[_tour]))


var _tour := 0
var _prepare := false                  # derrière la cinématique, on bâtit deux fois plus vite


## L'herbe est drue autour de la caméra et clairsemée plus loin : le même tapis, dont on ne dessine qu'une part.
func _eclaircir_l_herbe() -> void:
	var o := camera.global_position
	var h: Dictionary = conf["herbe"]
	var tous := _terrains.keys()               # un morceau par image, chacun son tour
	for _k in tous.size():
		_rang_herbe = (_rang_herbe + 1) % tous.size()
		if _terrains[tous[_rang_herbe]]._herbe.is_empty():
			continue
		for mi in _terrains[tous[_rang_herbe]]._herbe:
			var c: Vector3 = mi.global_position + mi.get_meta("milieu")
			var d := maxf(0.0, Vector2(o.x - c.x, o.z - c.z).length() - 5.0)
			var part := lerpf(1.0, float(h["loin"]), smoothstep(float(h["pres_m"]) * 0.5, float(h["pres_m"]) * 1.5, d / lerpf(1.0, finesse, 0.5)))
			var n: int = roundi(mi.multimesh.instance_count * part * brins)
			if absi(n - mi.multimesh.visible_instance_count) > 8 or mi.multimesh.visible_instance_count < 0:
				mi.multimesh.visible_instance_count = n
		break
	_rang_tapis = (_rang_tapis + 1) % maxi(1, tous.size())
	if not tous.is_empty() and is_instance_valid(_terrains[tous[_rang_tapis]].tapis):
		_terrains[tous[_rang_tapis]].tapis.eclaircir(o)


var _rang_herbe := 0
var _rang_tapis := 0


## Pendant la cinématique : le paysage des alentours et son herbe, pour qu'il sorte de sa grotte dans un pays fini.
func preparer(p: Vector2) -> void:
	if carte == null:
		return
	_prepare = true
	var t0 := Time.get_ticks_msec()
	var c: Vector2i = carte.morceau_de(p)
	while Time.get_ticks_msec() - t0 < 20000 and not _pres_pret(c):
		_suivre_terrain(p)
		await get_tree().process_frame
		if carte == null or not is_instance_valid(carte):
			break
	_prepare = false


## Tout ce qui se voit d'ici se pose avant que l'écran du départ s'efface : rien ne doit surgir sous les yeux.
func poser_tout() -> void:
	for k in 2:
		await get_tree().process_frame
	if not active:
		return
	_rang_recense = 0
	for k in 60:
		_recenser()
		if _rang_recense == 0:
			break
		await get_tree().process_frame
		if not active:
			return
	await decor.trier_tout()
	await decor.chauffer()


func _pres_pret(c: Vector2i) -> bool:
	for j in range(-1, 2):
		for i in range(-1, 2):
			var t = _terrains.get(c + Vector2i(i, j))
			if t == null or not t.pret or not t.tapisse or t._herbe.is_empty() and not t.get_meta("sans_herbe", false):
				return false
	return true


## Tout le paysage autour du personnage est-il posé ?
## Le sol est-il déjà bâti sous p ?
func complet_en(p: Vector2) -> bool:
	var t = _terrains.get(carte.morceau_de(p))
	return t != null and t.pret


func complet() -> bool:
	var r := _rayon(ici())
	return _travail == null and _terrains.size() >= (2 * r + 1) * (2 * r + 1) and _terrains.values().all(func(t): return t.pret and t.tapisse) \
		and _terrains.keys().all(func(m): return maxi(absi(m.x - carte.morceau_de(ici()).x), absi(m.y - carte.morceau_de(ici()).y)) > 1 or not _terrains[m]._herbe.is_empty() or _terrains[m].get_meta("sans_herbe", false))


func _batir(m: Vector2i) -> void:
	var d: Dictionary = carte.morceaux[m]["donnees"] if carte.morceaux.has(m) else await _gen.morceau_etale(m.x, m.y)
	var ou: Vector2 = (Vector2(m) + Vector2(0.5, 0.5)) * carte.n * carte.case_u
	var t: Node3D = (Piece if carte.dedans(ou) else (Galerie if carte.gen.sous_terre(ou) else Terrain)).new()
	t.visible = false
	add_child(t)
	_terrains[m] = t
	await t.batir(self, m, d)
	await _charger_les_modeles(d["objets"])
	if is_instance_valid(t) and _terrains.get(m) == t:
		await _garnir(m)


## Les modèles d'un morceau se lisent un par un, avant qu'il ne se garnisse : tous ensemble, ils figeaient l'image.
func _charger_les_modeles(objets: Array) -> void:
	for o in objets:
		if not Donnees.objets.has(o["id"]):
			continue
		var def: Dictionary = Donnees.objets[o["id"]]
		var nom := modele_de(def, o["pos"])
		if nom == "":
			continue
		if a_part(def) or Batis.famille_3d(def):
			if not _scenes.has(nom) and existe(nom):
				scene(nom).free()
				if Souffle.trop():
					await Souffle.pause()
			continue
		for suf in ["", "_moyen", "_loin", "_fond", "_f"]:
			if not _maillages.has(nom + suf) and (suf == "" or existe(nom + suf)):
				maillage(nom + suf)
				if Souffle.trop():
					await Souffle.pause()


func _refaire(m: Vector2i) -> void:
	if not _terrains.has(m):                       # on est parti entre-temps (sorti d'une mine) : rien à refaire
		return
	var vieux: Node3D = _terrains[m]
	var t: Node3D = vieux.get_script().new()
	t.visible = false
	add_child(t)
	await t.batir(self, m, carte.morceaux[m]["donnees"] if carte.morceaux.has(m) else vieux.donnees)
	if not is_instance_valid(t):
		return
	if is_instance_valid(vieux) and not vieux._herbe.is_empty():
		t.visible = false
		await t.herber(true)
	if is_instance_valid(t):
		await t.tapisser()
	if not is_instance_valid(t):
		return
	if not is_instance_valid(vieux) or _terrains.get(m) != vieux:
		t.queue_free()
		return
	t.visible = true
	_terrains[m] = t
	vieux.queue_free()
	_garnir(m)


## Ce qui ne bouge pas dans ce morceau, à l'état où le jeu le tient. Refait seulement quand quelque chose a changé.
func _garnir(m: Vector2i) -> void:
	var t = _terrains.get(m)
	if t == null or not t.pret:
		return
	var liste: Array = []
	var s := ""
	var charge: Dictionary = carte.morceaux.get(m, {})
	if not charge.is_empty() and not carte._en_attente.any(func(a): return a[0] == m):
		for o in charge["noeuds"]:
			if is_instance_valid(o) and "def" in o and not a_part(o.def) and not Batis.famille_3d(o.def) and o.visible and (not o.epuise or o.def.get("epuisement", {}).has("animation_epuise")):
				var plein: bool = not o.epuise and (not o.def.has("saisons_recolte") or o.en_saison())
				var de := _au_stade(o.def, o.usages)
				var bouge: Vector2 = physique.decalage(o.position)
				if bouge == Vector2.INF:                       # le pied vient de la pousser : elle roule
					s += "roule%d," % int(o.position.x)
					continue
				liste.append([o.def["id"], o.position, de, plein, o, bouge])
				s += "%s%d%s%s," % [de.get("modele_3d", o.def["id"]), int(o.position.x), plein, "" if bouge == Vector2.ZERO else str(bouge)]
	else:
		if not charge.is_empty() and t.signature != "":
			return
		var saison := str(Etat.saison().get("id", ""))
		for o in t.donnees["objets"]:
			if str(o["id"]).begins_with("_"):
				continue
			var def: Dictionary = carte.def_carte(o["id"])
			if def.is_empty() or a_part(def) or carte.retires.has(o["cle"]) or (carte.etats.get(o["cle"], {}) as Dictionary).get("epuise", false) and not def.has("galerie"):
				continue
			var plein: bool = not def.has("saisons_recolte") or saison in def["saisons_recolte"]
			if not plein and def.get("hors_saison", "") == "cache":
				continue
			liste.append([o["id"], o["pos"].round(), _au_stade(def, int((carte.etats.get(o["cle"], {}) as Dictionary).get("usages", 0))), plein])
		s = "loin%d%s" % [liste.size(), saison]
	if s == t.signature:
		return
	t.signature = s
	await t.garnir(liste)


## Une galerie de mine change de forme à mesure qu'on la perce (scripts/gisements.gd).
func _au_stade(def: Dictionary, usages: int) -> Dictionary:
	if not def.has("galerie"):
		return def
	var d := def.duplicate()
	d["modele_3d"] = Gisements.modele(def, usages)
	return d


## Vit et bouge, ou change d'image : à montrer à part, pas avec le décor du morceau.
func a_part(def: Dictionary) -> bool:
	return conf["etapes"].has(def.get("id", "")) or def.has("fosse") or def.has("comportement") or def.has("aquatique") or def.has("flammes") or def.has("lumiere")


func _suivre_acteurs(delta: float) -> void:
	_image += 1
	_recenser()
	while not _a_naitre.is_empty():
		var o = _a_naitre.pop_front()
		if is_instance_valid(o) and not _acteurs.has(o.get_instance_id()):
			_naitre(o)
			_vifs.append(_acteurs[o.get_instance_id()])
			break
	var abrite: bool = partie.humain != null and partie.humain.get("_sommeil") != null and partie.humain._sommeil.dedans()     # il dort dans sa hutte : elle reste entière
	for a in _vifs:
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		if not is_instance_valid(a.double):
			a.visible = false
			continue
		# ce que personne ne regarde avance par plus grands pas : même chemin, bien moins de calcul
		a.attente += delta
		if a is Acteur and a.rythme <= 2 and a.vivant() and not a._demarche:
			a.avancer(delta)
			if not a.arrive():                             # la moitié du chemin qui restait
				a.glisser(delta)
			elif a.rythme == 2:                            # calculé pour deux images d'un coup, celle-ci et la suivante
				a.suivre(a.attente + delta)
				a.attente = -delta
			else:
				a.suivre(a.attente)
				a.attente = 0.0
		elif a.rythme <= 1 or (_image + a.rang) % a.rythme == 0:
			a.suivre(a.attente)
			if a.rythme > 1 and a is Acteur:
				a.avancer(a.attente)
			a.attente = 0.0
		elif a is Acteur and a.rythme == 2:                # entre deux, il continue sur sa lancée
			a.glisser(delta)
	for a in _masses:                                          # un bâtiment ne cache pas le personnage
		if is_instance_valid(a) and is_instance_valid(a.double):
			a.degager_la_vue(camera.global_position, Vector3.INF if partie.vue_haute or abrite or regard.part > 0.5 else vise_vu, delta, (_image + a.rang) % 6 == 0)
	if _image % 2 == 0:
		_ecarter(delta * 2.0)
	_suivre_traits()


var _image := 0
var _ciel_change := true
var _rang_recense := 0
var _vus: Dictionary = {}
var _vifs: Array = []                  # ceux qu'il faut suivre d'image en image ; un coffre, un four éteint : au recensement
var _masses: Array = []                # ceux qui peuvent cacher le personnage
var intrus: Array = []
var _intrus_vus: Array = []
const IntrusType := preload("res://scripts/intrus.gd")


var _a_naitre: Array = []


## Le corps 3D de o.
func _naitre(o: Node2D) -> void:
	var a: Node3D = Vehicules.new() if o.has_meta("en3d") and o.get_meta("en3d") == "chose" or "def" in o and conf["etapes"].has(o.def.get("id", "")) else Acteur.new()
	add_child(a)
	a.configurer(self, o)
	a.rang = _acteurs.size()
	_acteurs[o.get_instance_id()] = a
	a.suivre(0.0)


## Qui est là, et à quel rythme le montrer : à chaque image près de nous et sous nos yeux, une sur deux au loin, une sur
## huit derrière la caméra ; une chose qui ne bouge pas, une sur douze.
## Le tour de la carte se fait par petites parts, une par image.
func _recenser() -> void:
	var pres: Vector2 = ici()
	var tous: Array = carte.objets.get_children()
	var portee := 1.4e6 * minf(1.0, finesse * finesse * 1.6)
	var fin := mini(_rang_recense + maxi(80, tous.size() / 24), tous.size())
	for k in range(_rang_recense, fin):
		var o = tous[k]
		if o is ObjetCarteType and pres.distance_squared_to(o.position) < portee and (o.cle == "" or a_part(o.def)) and not o.def.has("fosse") and not Batis.famille_3d(o.def) and o.pont.is_empty() and not o.chantier.has("pont"):
			_vus[o.get_instance_id()] = o
		elif not o is ObjetCarteType and pres.distance_squared_to(o.position) < portee and (o.has_meta("en3d") if o.has_meta("en3d") else _reconnaitre(o)):
			_vus[o.get_instance_id()] = o
		if o is IntrusType:
			_intrus_vus.append(o)
	_rang_recense = fin
	if fin < tous.size():
		return
	_rang_recense = 0
	var vus := _vus
	_vus = {}
	intrus = _intrus_vus
	_intrus_vus = []
	_a_naitre = []
	_vifs = []
	_masses = []
	for o in carte.humains():
		if is_instance_valid(o):
			vus[o.get_instance_id()] = o
	for id in _acteurs.keys():
		if not vus.has(id) or not is_instance_valid(_acteurs[id].double) or _acteurs[id].perime():
			formes.retirer(id)
			_acteurs[id].queue_free()
			_acteurs.erase(id)
	var oeil := camera.global_position
	var av := -camera.global_basis.z
	var t0 := Time.get_ticks_usec()
	for id in vus:
		if not is_instance_valid(vus[id]):
			continue
		if not _acteurs.has(id):
			if Time.get_ticks_usec() - t0 > 4000 and _terrains.size() > 6 and not _prepare and vus[id] != partie.humain and pres.distance_to(vus[id].position) > 14.0 * U:
				_a_naitre.append(vus[id])      # les corps se montent un par un, les plus proches d'abord : toute une harde d'un coup figeait l'image
				continue
			_naitre(vus[id])
		var q: Node3D = _acteurs[id]
		var vers: Vector3 = q.position - oeil
		var d := vers.length()
		var devant := d < 9.0 or vers.dot(av) > 0.45 * d
		q.eloigner(d)
		if q is Acteur and q._masse.size.y > 0.0:
			_masses.append(q)
		if q.double == partie.humain or q.double == regarde:
			q.rythme = 1
		elif q.inerte():
			q.rythme = 1
			q.suivre(q.attente)
			q.attente = 0.0
			q.animer(devant)
			continue
		else:
			var pres_m := (14.0 if q is Acteur and q.petit() else 34.0) * finesse       # un poisson se voit moins loin qu'un cerf
			q.rythme = (1 if d < pres_m or q is Vehicules and q.bouge() else (2 if d < pres_m * 1.8 or q is Acteur and q.vivant() else 4)) if devant else 10
			if "pas_de_vie" in q.double:
				q.double.pas_de_vie = 4 if q.rythme >= 4 and not q.double.def.get("comportement", {}).has("predateur") else 2
		_vifs.append(q)
		q.animer(devant)


## Un habitant, un soldat, ou une chose qui roule, flotte ou se dresse, sans être un objet de la carte.
func _reconnaitre(o: Node) -> bool:
	if "_decl" in o and "sprite" in o and o.sprite != null and not o._decl.is_empty():
		o.set_meta("en3d", "gens")
	elif Vehicules.sorte(o) != "":
		o.set_meta("en3d", "chose")
	return o.has_meta("en3d")


## Flèches, sagaies et filets en l'air : le modèle suit la course de leur double et se plante où il se plante.
func _suivre_traits() -> void:
	var vus := {}
	for v in get_tree().get_nodes_in_group("traits"):
		var id: int = v.get_instance_id()
		var quoi := str(v.get_meta("trait"))
		var nom := "tenu_" + ("filet_ouvert" if quoi == "filet" else quoi)
		if not existe(nom):
			continue
		vus[id] = true
		if not _traits.has(id):
			_traits[id] = scene(nom, true)
			add_child(_traits[id])
		var m: Node3D = _traits[id]
		m.visible = v.modulate.a > 0.3
		if quoi == "filet":
			var q := vers3(v._s.position)
			q.y = maxf(q.y, eau(v._s.position)) + 0.03 + 1.1 * (1.0 - smoothstep(0.6, 1.0, v.ouvert_3d()))
			m.position = q
			m.scale = Vector3.ONE * lerpf(0.25, 1.0, v.ouvert_3d())
			continue
		var a := vers3(v._a + Vector2(0, 12.0), 1.42)
		var b := vers3(v._b + Vector2(0, 7.0), 0.5)
		var u := clampf(v._t / v._duree, 0.0, 1.0)
		var arc: float = a.distance_to(b) * 0.05
		var vers := (b - a) + Vector3.UP * arc * 4.0 * (1.0 - 2.0 * u)
		if vers.length() < 0.05:
			continue
		var long := 0.72 if quoi == "fleche" else 1.35
		m.transform = Transform3D(Basis.looking_at(vers, Vector3.UP, true), a.lerp(b, u) + Vector3.UP * arc * 4.0 * u * (1.0 - u) - vers.normalized() * long * u)
	for id in _traits.keys():
		if not vus.has(id):
			_traits[id].queue_free()
			_traits.erase(id)


var _traits: Dictionary = {}


const Bataille3D := preload("res://scripts/vue3d/bataille_3d.gd")
const Crue3D := preload("res://scripts/vue3d/crue_3d.gd")
var bataille: Node3D
var mines: Node3D
var vols: Node3D                        # les oiseaux qui traversent le pays (scripts/vue3d/vols_3d.gd)
var fosses: Node3D                     # fossés et canaux creusés dans le sol
var ambiance: Node3D                    # nuages, faisceaux, papillons, feuilles (scripts/vue3d/ambiance_3d.gd)
var moulins: Node3D
var physique: Node3D                    # ce qui tombe, roule et flotte (scripts/vue3d/physique_3d.gd)
const Moulins3D := preload("res://scripts/vue3d/moulins_3d.gd")
const Mines3D := preload("res://scripts/vue3d/mines_3d.gd")
const Fosses3D := preload("res://scripts/vue3d/fosses_3d.gd")
var crue: Node3D
const Effets := preload("res://scripts/vue3d/effets_3d.gd")
const Vehicules := preload("res://scripts/vue3d/vehicules_3d.gd")
var effets: Node3D
const Formes := preload("res://scripts/vue3d/formes_3d.gd")
const Traces3D := preload("res://scripts/vue3d/traces_3d.gd")
const Reperes3D := preload("res://scripts/vue3d/reperes_3d.gd")
const Temps := preload("res://scripts/vue3d/temps_3d.gd")
const Galerie := preload("res://scripts/vue3d/galerie_3d.gd")
const Cite3D := preload("res://scripts/vue3d/cite_3d.gd")
const Plans := preload("res://scripts/vue3d/plans_3d.gd")
const Chemins := preload("res://scripts/vue3d/chemins_3d.gd")
const Batis := preload("res://scripts/vue3d/batis_3d.gd")
const ObjetCarteType := preload("res://scripts/objet_carte.gd")


## Deux corps ne se mêlent jamais : bêtes et gens qui se touchent s'écartent, chacun de moitié. Un corps est long comme
## la bête, large comme elle. Au repos, leurs doubles de la carte s'écartent aussi, pour ne pas revenir l'un dans l'autre.
func _ecarter(delta: float) -> void:
	var l: Array = _vifs.filter(func(a): return is_instance_valid(a) and a._rayon > 0.0 and a.visible and a._ici != Vector2.INF and a.position.distance_squared_to(camera.position) < 3600.0)
	var tailles: Array = l.map(func(a): return a._demi + a._rayon)
	for i in l.size():
		var a: Node3D = l[i]
		for j in range(i + 1, l.size()):
			var b: Node3D = l[j]
			var portee: float = (tailles[i] + tailles[j] + 0.7) * U
			if a._ici.distance_squared_to(b._ici) > portee * portee:      # presque toutes les paires s'arrêtent là
				continue
			var la: bool = a is Vehicules and a.lourd
			var lb: bool = b is Vehicules and b.lourd
			if la and lb:                        # les voitures d'un même train se touchent
				continue
			var da: Vector2 = Vector2(sin(a._cap), cos(a._cap)) * a._demi * U
			var db: Vector2 = Vector2(sin(b._cap), cos(b._cap)) * b._demi * U
			var q := Geometry2D.get_closest_points_between_segments(a._ici - da, a._ici + da, b._ici - db, b._ici + db)
			var d := q[0].distance_to(q[1])
			var trop: float = (a._rayon + b._rayon) * U - d
			# deux bêtes d'une harde se laissent de la place, sans hâte ; deux corps qui se touchent s'écartent vite
			var vite := 40.0 if trop > 0.0 else 7.0
			if a._bete and b._bete and a._allure < 0.6 and b._allure < 0.6:
				trop += 0.7 * U
			if trop <= 0.0:
				continue
			var n: Vector2 = (q[0] - q[1]) / d if d > 0.05 else (a._ici - b._ici + Vector2(0.1, 0.07)).normalized()
			var v := n * minf(trop, vite * delta)
			# le personnage du joueur ne se laisse pas pousser : c'est l'autre qui s'écarte
			var pa := 0.0 if a.double == partie.humain else (1.0 if b.double == partie.humain else 0.5)
			if la or lb:                         # un train, un camion ne s'écarte pas : bêtes et gens lui laissent la place
				pa = 0.0 if la else 1.0
			a.pousser(v * pa, delta)
			b.pousser(-v * (1.0 - pa), delta)


func _cadrer(h: Node2D) -> void:
	var c: Dictionary = conf["camera"]
	var dt := _pas_image
	_haute = move_toward(_haute, 1.0 if partie.vue_haute else 0.0, dt / float(c["monte_s"]))
	var part := smoothstep(0.0, 1.0, _haute)
	var dist := clampf(float(c["distance"]) * 2.0 / maxf(partie._zoom, 0.05), float(c["distance_min"]), float(c["distance_max"]))
	dist = lerpf(dist, clampf(float(c["haute_distance"]) / maxf(partie._zoom, 0.05), float(c["haute_min"]), float(c["haute_max"])), part)
	if regarde != null and is_instance_valid(regarde):
		h = regarde
	# la caméra suit de près, avec un peu de douceur : à la course, le personnage reste au milieu
	var la: Vector2 = ici() if partie.vue_haute else h.position if is_nan(partie.regard_trace.x) else partie.regard_trace
	if la == h.position and _acteurs.has(h.get_instance_id()) and _acteurs[h.get_instance_id()]._ici != Vector2.INF:
		la = _acteurs[h.get_instance_id()]._ici           # une bête se suit là où on la voit
	if _suivi.x == INF or _suivi.distance_to(la) > (25.0 if _haute <= 0.0 else 90.0) * U:
		_suivi = la
	if partie.vue_haute and _haute >= 1.0:
		_suivi = la
	elif dt > 0.0:
		# la caméra garde le même retard quelle que soit la durée de l'image : il avançait du même pas, elle non, et le
		# personnage semblait reculer puis repartir à chaque image un peu longue
		var k := float(c["suit_par_s"])
		var retard: Vector2 = (la - _suivi_de) / dt / k if _suivi_de != Vector2.INF and _suivi_de.distance_to(la) < 6.0 * U else Vector2.ZERO
		var d0: Vector2 = la if _suivi_de == Vector2.INF or retard == Vector2.ZERO else _suivi_de
		_suivi = la - retard + (_suivi - d0 + retard) * exp(-k * dt)
	_suivi_de = la
	var vise := vers3(_suivi, lerpf(float(c["vise_m"]), 0.0, part))
	if carte.gen.dedans(_suivi) and part <= 0.0:
		vise.y += carte.gen.haut_piece(_suivi, carte.interieurs.etages.cote(h)) - carte.gen.haut_piece(_suivi)      # au palier, elle le suit à son étage
	elif not carte.gen.dedans(_suivi):
		vise.y = maxf(vise.y, eau(_suivi) - 0.5 + lerpf(float(c["vise_m"]), 0.0, part))      # celui qui nage se suit à la surface, pas au fond
	_haut_vise = vise.y if is_nan(_haut_vise) else lerpf(_haut_vise, vise.y, 1.0 - exp(-7.7 * dt))
	vise.y = _haut_vise
	var pl := lerpf(plongee, plongee_haute, part)
	var arriere := Vector3(sin(lacet) * cos(pl), sin(pl), cos(lacet) * cos(pl))
	var ou := vise + arriere * dist
	var sol := hauteur(Vector2(ou.x, ou.z) * U + origine) + 0.4       # la caméra ne passe jamais sous le sol
	ou.y = maxf(ou.y, sol)
	camera.look_at_from_position(ou, vise)
	recul = dist
	var large := lerpf(1.0, float(c["haute_portee"]), part)
	if absf(large - portee_haute) > 0.05:
		portee_haute = large
		decor.revoir_les_portees()
	vise_vu = vers3(la, 1.0)
	_soleil.directional_shadow_max_distance = lerpf(_ombre_m, maxf(_ombre_m, dist * 2.0), part) if dedans < 0 else dist + 8.0
	RenderingServer.global_shader_parameter_set("oeil_vu", ou)
	RenderingServer.global_shader_parameter_set("heros_vu", ou if partie.vue_haute else vers3(la, 1.0))
	if regard.poser(h, dt):
		vise_vu = camera.position
		recul = 4.0
		_soleil.directional_shadow_max_distance = _ombre_m if dedans < 0 else 20.0


var _haute := 0.0                      # 0 : à hauteur d'homme ; 1 : au-dessus de la cité
var plongee_haute := 0.95
var portee_haute := 1.0                # d'en haut, les arbres gardent leurs feuilles plus loin
var recul := 8.0                       # mètres entre la caméra et ce qu'elle vise
var _ombre_m := 45.0


## De combien glisse le sol sous un doigt qui va de a à b (écran), en unités du monde.
func glisse(a: Vector2, b: Vector2) -> Vector2:
	var sol := Plane(Vector3.UP, _haut_vise)
	var p = sol.intersects_ray(camera.project_ray_origin(a), camera.project_ray_normal(a))
	var q = sol.intersects_ray(camera.project_ray_origin(b), camera.project_ray_normal(b))
	if p == null or q == null:
		return Vector2.ZERO
	return (Vector2(p.x, p.z) - Vector2(q.x, q.z)).limit_length(recul) * U


var _pas_image := 0.0
var horloge := 0.0                      # secondes jouées : jamais l'horloge de la machine, une image lente ferait un bond
var vise_vu := Vector3.ZERO             # le personnage que la caméra regarde, à hauteur de poitrine
var _haut_vise := NAN
var _suivi := Vector2.INF
var _suivi_de := Vector2.INF           # ce qu'elle suivait à l'image d'avant
var regarde: Node2D = null             # ce que la caméra suit à la place du personnage, ou null


## Une main libre (souris, doigt) tourne la caméra autour du personnage.
func tourner_camera(d: Vector2) -> void:
	var c: Dictionary = conf["camera"]
	if regard.regarde_seul():
		regard.tourner(d * deg_to_rad(float(c["degres_par_px"])))
		return
	lacet = wrapf(lacet - d.x * deg_to_rad(float(c["degres_par_px"])), -PI, PI)
	if partie.vue_haute:
		plongee_haute = clampf(plongee_haute + d.y * deg_to_rad(float(c["degres_par_px"])), 0.6, 1.45)
		return
	plongee = clampf(plongee + d.y * deg_to_rad(float(c["degres_par_px"])), deg_to_rad(float(c["plongee_min"])), deg_to_rad(float(c["plongee_max"])))


## L'heure du jeu commence à l'aube ; celle des « moments » à minuit (data/vue3d.json « heures »).
func _heure_du_ciel(h: float) -> float:
	var l: Array = conf["heures"]
	for k in range(1, l.size()):
		if h <= float(l[k][0]):
			return fposmod(remap(h, l[k - 1][0], l[k][0], l[k - 1][1], l[k][1]), 1.0)
	return float(l[0][1])


# ------------------------------------------------------------------ un appareil qui peine
const FICHIER_QUALITE := "user://qualite_3d_2.json"
var _palier := 0
var _plafond := 0                      # le palier au-dessus duquel cet appareil peine
var _peine_s := 0.0
var _aise_s := 0.0
var _moy_ms := 16.0
var _partie_la := false                # la qualité de départ est réglée
var _essai_s := 1000.0                 # depuis quand il est à ce palier


## Le palier d'où partir : celui où l'appareil s'était arrêté, sinon léger sur un téléphone, moyen sur un ordinateur.
func _palier_de_depart() -> int:
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie") or Engine.max_fps > 0 or fige_la_qualite or OS.get_cmdline_args().has("-s"):
		return 0
	var k := -1
	if FileAccess.file_exists(FICHIER_QUALITE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FICHIER_QUALITE))
		if d is Dictionary:
			k = int(d.get("palier", -1))
			_plafond = clampi(int(d.get("plafond", 0)) - 1, 0, 5)       # on lui redonne une chance à chaque partie
	if k < 0:
		k = int(conf["allege"]["depart"]["telephone" if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") else "ordinateur"])
	return clampi(k, 0, conf["allege"]["paliers"].size() - 1)


func _alleger(vrai: float) -> void:
	var c: Dictionary = conf["allege"]
	if vrai > 0.25 or DisplayServer.get_name() == "headless" or OS.has_feature("movie") or Engine.max_fps > 0 or fige_la_qualite:
		return                     # un gel (chargement, onglet caché) ne dit rien de la machine
	_essai_s += vrai
	_moy_ms = lerpf(_moy_ms, vrai * 1000.0, 1.0 - exp(-vrai * 2.0))
	_peine_s = _peine_s + vrai if _moy_ms > float(c["trop_ms"]) else 0.0
	_aise_s = _aise_s + vrai if _moy_ms < 17.6 else 0.0
	if _peine_s > float(c["attend_s"]) and _palier < c["paliers"].size() - 1:
		# c'est le calcul qui prend le temps, pas le dessin : enlever encore du détail n'y changerait presque rien
		if _palier >= 4 and Cadence.calcul() > 14.0:
			_peine_s = 0.0
			Cadence.poser()
			return
		if _essai_s < 30.0:
			_plafond = _palier + 1                     # il vient d'essayer mieux : ce n'est pas pour lui
		_noter_la_qualite(mini(_palier + (2 if _moy_ms > 36.0 else 1), c["paliers"].size() - 1))
	elif _peine_s > float(c["attend_s"]):
		_peine_s = 0.0
		Cadence.poser()
	elif _aise_s > float(c["aise_s"]) and _palier > _plafond:
		_noter_la_qualite(_palier - 1)


func _noter_la_qualite(k: int) -> void:
	_peine_s = 0.0
	_aise_s = 0.0
	_essai_s = 0.0
	_moy_ms = 17.0
	regler_la_qualite(k)
	Cadence.relancer()
	var f := FileAccess.open(FICHIER_QUALITE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"palier": k, "plafond": _plafond}))


var fige_la_qualite := false           # les captures lentes gardent la plus belle image


func regler_la_qualite(k: int) -> void:
	_palier = k
	var p: Dictionary = conf["allege"]["paliers"][k]
	finesse = float(p["finesse"])
	portee_herbe = float(p["herbe"])
	brins = float(p["brins"])
	fond_m = float(p["fond_m"])
	_ombre_m = float(p["ombre_m"])
	_env.glow_enabled = int(p["halo"]) > 0
	_ombre_deux = int(p["ombre_deux"]) > 0
	_regler_coupes()
	RenderingServer.directional_shadow_atlas_set_size(int(p["ombre_px"]), true)
	_tailler_l_image()
	decor.revoir_les_portees()
	matiere("herbe").set_shader_parameter("portee", float(conf["herbe"]["portee_m"]) * portee_herbe)
	matiere("tapis").set_shader_parameter("portee", Tapis.portee(self))
	matiere("tapis").set_shader_parameter("pres", Tapis.pres(self))
	for mi in get_tree().get_nodes_in_group("herbe_3d"):
		etendre_l_herbe(mi)
	for t in _terrains.values():
		if is_instance_valid(t.tapis):
			t.tapis.tout_regler()


## Jusqu'où se voit un carré d'herbe : ses vrais brins de près, une seule pointe chacun plus loin.
func etendre_l_herbe(mi: MultiMeshInstance3D) -> void:
	var pres := float(conf["herbe"]["pres_m"]) * lerpf(1.0, finesse, 0.8)
	if mi.has_meta("loin"):
		mi.visibility_range_begin = pres
		mi.visibility_range_end = float(conf["herbe"]["portee_m"]) * portee_herbe
	else:
		mi.visibility_range_end = pres


## Sur un écran très fin, le paysage se dessine sur moins de points que l'écran n'en a : l'interface, elle, reste au point près.
func _tailler_l_image() -> void:
	var p: Dictionary = conf["allege"]["paliers"][_palier]
	var ecran := get_viewport()
	ecran.mesh_lod_threshold = float(p["ecart_px"])
	var points: Vector2 = Vector2(get_window().size)
	ecran.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(p["msaa"])] if active else Viewport.MSAA_DISABLED
	var part := sqrt(float(p["mpx"]) * 1.0e6 / maxf(1.0, points.x * points.y))
	part = 1.0 if part > 0.94 or fige_la_qualite else maxf(part, 0.35)
	ecran.scaling_3d_scale = part
	_points_dessines = Vector2.ZERO if part == 1.0 else (points * part).floor()
	_lisser()


var brins := 1.0                       # part de l'herbe dessinée
var fond_m := 48.0                     # au-delà, les arbres d'horizon
var portee_herbe := 1.0
var _lissage: CanvasLayer = null


var _points_dessines := Vector2.ZERO    # ceux de l'image 3D quand elle en a moins que l'écran


## Deux passages sur l'image finie, sous l'interface : les bords des feuilles se fondent (lissage.gdshader), puis, si le
## paysage est dessiné sur moins de points que l'écran, il s'agrandit sans carrés (agrandi.gdshader).
func _lisser() -> void:
	if _lissage == null:
		_lissage = _voile("lissage", -100)
		_agrandi = _voile("agrandi", -99)
	_lissage.visible = active and int(conf["allege"]["paliers"][_palier]["lisse"]) > 0
	_agrandi.visible = active and _points_dessines != Vector2.ZERO
	for v in [_lissage, _agrandi]:
		v.get_child(1).material.set_shader_parameter("dessines", _points_dessines)


var _agrandi: CanvasLayer = null


func _voile(nom: String, rang: int) -> CanvasLayer:
	var c := CanvasLayer.new()
	c.layer = rang
	var copie := BackBufferCopy.new()
	copie.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	c.add_child(copie)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = ShaderMaterial.new()
	r.material.shader = load("res://assets/shaders/relief/%s.gdshader" % nom)
	c.add_child(r)
	add_child(c)
	return c


## Sous terre : ni ciel ni soleil. Le noir, la lampe qu'on porte, et la faible clarté à laquelle l'oeil s'habitue.
func _eclairer_sous_terre() -> void:
	var c: Dictionary = conf["grotte"]
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_soleil.visible = false
	_env.ambient_light_color = Color(str(c["ambiance"]))
	_env.ambient_light_energy = float(c["ambiance_force"])
	_env.fog_density = 0.0
	for g in ["ciel_haut", "ciel_bas", "soleil_teinte"]:
		RenderingServer.global_shader_parameter_set(g, Color(str(c["reflet"])))
	RenderingServer.global_shader_parameter_set("nuit", 0.0)
	nuit = _nuit_du_ciel()
	RenderingServer.global_shader_parameter_set("saison", Vector4.ZERO)
	if _oeil == null:
		_oeil = OmniLight3D.new()
		add_child(_oeil)
	var s: Dictionary = carte._lumiere_portee.source() if carte._lumiere_portee != null else {}
	_oeil.visible = not s.has("ressource")
	_oeil.light_color = Color(str(c["oeil"]))
	_oeil.light_energy = float(c["oeil_force"])
	_oeil.omni_range = float(c["oeil_m"])
	_oeil.position = vise_vu + Vector3(0, 1.1, 0.5)


## Chez soi : la pièce autour de lui, le jour qui entre par la porte et les fenêtres, le noir au-delà des murs.
var _piece: Node3D = null
var _porte: SpotLight3D = null
var _vitre: StandardMaterial3D = null

func _suivre_piece() -> void:
	var id := str(carte.gen.interieurs[dedans]["id"]) if dedans >= 0 else ""
	if _piece != null and _piece.get_meta("id") != [dedans, id if dedans < 0 or carte.gen.plan(dedans).is_empty() else str(carte.gen.interieurs[dedans]["plan"])]:
		_piece.queue_free()
		_piece = null
	if dedans >= 0 and not carte.gen.plan(dedans).is_empty():
		_suivre_etage()
		return
	if id == "" or not ResourceLoader.exists("res://assets/modeles/piece_%s.glb" % id):
		return
	var c: Dictionary = conf["interieur"]
	if _piece == null:
		_piece = Node3D.new()
		_piece.set_meta("id", [dedans, id])
		_piece.add_child(scene("piece_" + id))
		_porte = SpotLight3D.new()
		_porte.shadow_enabled = true
		_porte.spot_angle = 52.0
		_porte.spot_range = 13.0
		_porte.spot_attenuation = 0.7
		_porte.shadow_bias = 0.12
		_porte.shadow_normal_bias = 3.0
		_porte.position = Vector3(0.7, 2.9, 2.2)
		_porte.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(12.0), 0)
		_piece.add_child(_porte)
		var g: Dictionary = carte.gen.piece(dedans)
		var plafond := OmniLight3D.new()              # le jour que laisse passer le toit, ou les fenêtres
		plafond.name = "Toit"
		plafond.omni_range = float(g["largeur"]) / U * 0.75 + 2.5
		plafond.omni_attenuation = 0.8
		plafond.position = Vector3(0, 2.9, -float(g["hauteur"]) / U * 0.5)
		_piece.add_child(plafond)
		add_child(_piece)
		_couvrir(id, str(Donnees.interieurs["batiments"].get(id, {}).get("style", "")), {})
	_piece.position = vers3_plat(carte.gen.porte(dedans))
	var n := _nuit_du_ciel()
	nuit = maxf(n, float(c["penombre"]))                 # sous un toit, les lampes et le foyer éclairent aussi le jour
	var de := func(q: String) -> Color: return Color(str(c[q][0])).lerp(Color(str(c[q][1])), n)
	var force := func(q: String) -> float: return lerpf(float(c[q][0]), float(c[q][1]), n)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(str(c["vide"]))
	_env.ambient_light_color = de.call("ambiance")
	_env.ambient_light_energy = force.call("ambiance_force")
	_env.fog_density = 0.0
	_soleil.visible = false
	if _oeil != null:
		_oeil.visible = false
	for g in ["ciel_haut", "ciel_bas", "soleil_teinte"]:
		RenderingServer.global_shader_parameter_set(g, Color(str(c["reflet"])))
	RenderingServer.global_shader_parameter_set("nuit", 0.0)
	RenderingServer.global_shader_parameter_set("saison", Vector4.ZERO)
	_porte.light_color = de.call("porte")
	_porte.light_energy = force.call("porte_force")
	var toit: OmniLight3D = _piece.get_node("Toit")
	toit.light_color = de.call("toit")
	toit.light_energy = force.call("toit_force")
	if _vitre != null:
		_vitre.emission_energy_multiplier = lerpf(1.0, 0.10, n)


## Le plafond et le jour de la porte, pour qui regarde par les yeux du personnage.
const Plafond := preload("res://scripts/vue3d/plafond_3d.gd")

func _couvrir(nom: String, style: String, plan: Dictionary) -> void:
	var t := Plafond.new()
	t.name = "Plafond"
	t.visible = false
	t.set_meta("quoi", [nom, style, plan])        # bâti la première fois qu'on lève les yeux
	_piece.add_child(t)


func _suivre_plafond() -> void:
	var t: Node3D = _piece.get_node_or_null("Plafond") if _piece != null else null
	if t == null or not t.visible and regard.part <= 0.0:
		return
	if t.has_meta("quoi"):
		t.callv("batir", [self] + t.get_meta("quoi"))
		t.remove_meta("quoi")
	t.suivre(self, _nuit_du_ciel())


## Un étage d'un grand bâtiment : ses murs, ses meubles, ses lampes ; sur un toit, c'est le ciel qui éclaire.
const GrandePiece := preload("res://scripts/vue3d/grande_piece_3d.gd")

func _suivre_etage() -> void:
	var nom := str(carte.gen.interieurs[dedans]["plan"])
	var p: Dictionary = carte.gen.plan(dedans)
	var n := _nuit_du_ciel()
	if _piece == null:
		_piece = GrandePiece.new()
		_piece.set_meta("id", [dedans, nom])
		add_child(_piece)
		_piece.batir(self, nom, p)
		if not p.get("plein_air", false):
			_couvrir(nom, "", p)
		_piece.position = vers3_plat(carte.gen.porte(dedans))
		_piece.allumer(vers3_plat(partie.humain.position), n)
		_a_preparer = carte.interieurs.etages.niveaux(dedans).map(func(r): return str(carte.gen.interieurs[r]["plan"]))
		_porte = null
	_piece.position = vers3_plat(carte.gen.porte(dedans))
	if p.get("plein_air", false):
		return
	var c: Dictionary = conf["interieur"]
	var de := func(q: String) -> Color: return Color(str(c[q][0])).lerp(Color(str(c[q][1])), n)
	nuit = maxf(n, float(c["penombre"]))
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(str(c["vide_etage"]))      # et le ciel aussi (ciel.gdshader « vide »)
	_env.ambient_light_color = de.call("ambiance")
	_env.ambient_light_energy = lerpf(float(c["etage_force"][0]), float(c["etage_force"][1]), n)
	_env.fog_density = 0.0
	# une clarté douce tombe d'en haut : sans elle, gens et meubles flotteraient, faute d'ombre
	_soleil.visible = true
	_soleil.rotation = Vector3(deg_to_rad(float(c["clarte_angle"][0])), deg_to_rad(float(c["clarte_angle"][1])), 0)
	_soleil.light_color = de.call("clarte")
	_soleil.light_energy = lerpf(float(c["clarte_force"][0]), float(c["clarte_force"][1]), n)
	_soleil.shadow_opacity = float(c["clarte_ombre"])
	if _oeil != null:
		_oeil.visible = false
	for g in ["ciel_haut", "ciel_bas"]:
		RenderingServer.global_shader_parameter_set(g, Color(str(c["reflet_etage"])))
	RenderingServer.global_shader_parameter_set("soleil_teinte", _soleil.light_color * 0.3)
	RenderingServer.global_shader_parameter_set("soleil_dir", _soleil.basis.z)
	RenderingServer.global_shader_parameter_set("nuit", 0.0)
	RenderingServer.global_shader_parameter_set("saison", Vector4.ZERO)
	if _vitre != null:
		_vitre.emission_energy_multiplier = lerpf(1.0, 0.10, n)


var _a_preparer: Array = []            # les autres étages, à meubler d'avance pendant qu'on se promène


## Il passe d'un étage à l'autre : l'étage d'après est bâti autour de lui là où il en est de sa marche.
func glisser_d_etage(d: Vector2) -> void:
	origine += d
	_suivi += d
	_haut_vise -= signf(d.x) * float(Donnees.plans_interieurs["niveau_m"])
	camera.position.y -= signf(d.x) * float(Donnees.plans_interieurs["niveau_m"])      # déjà posée cette image
	var a = _acteurs.get(partie.humain.get_instance_id())
	if a != null and a._ici != Vector2.INF:
		a._ici += d
		a._avant += d
		a.position.y -= signf(d.x) * float(Donnees.plans_interieurs["niveau_m"])
	for m in _terrains:
		_terrains[m].position = vers3_plat(Vector2(m) * carte.n * carte.case_u)
	dedans = carte.gen.rang_interieur(partie.humain.position)
	_eclairer()


## Ce qu'il fait dehors : 0 le jour, 1 la nuit.
func _nuit_du_ciel() -> float:
	var h := _heure_du_ciel(Etat.heure())
	var l: Array = conf["moments"]
	var k := 1
	while k < l.size() - 1 and h > float(l[k]["h"]):
		k += 1
	return lerpf(float(l[k - 1]["nuit"]), float(l[k]["nuit"]), smoothstep(0.0, 1.0, clampf((h - float(l[k - 1]["h"])) / (float(l[k]["h"]) - float(l[k - 1]["h"])), 0.0, 1.0)))


var nuit := 0.0
var sous_terre := false
var dedans := -1                       # rang de l'habitation où il se tient, ou -1
var _oeil: OmniLight3D = null


var _ombre_deux := true


## Dans un bâtiment, tout est près : une seule carte d'ombres suffit.
func _regler_coupes() -> void:
	var m := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _ombre_deux and dedans < 0 else DirectionalLight3D.SHADOW_ORTHOGONAL
	if _soleil.directional_shadow_mode != m:
		_soleil.directional_shadow_mode = m


func _eclairer() -> void:
	_regler_coupes()
	var toit: bool = dedans >= 0 and carte.gen.plan(dedans).get("plein_air", false)
	temps.visible = not sous_terre and dedans < 0
	_suivre_piece()
	matiere("ciel").set_shader_parameter("vide", Color(str(conf["interieur"]["vide_etage"])) if dedans >= 0 and not toit and not carte.gen.plan(dedans).is_empty() else Color(0, 0, 0, 0))
	if dedans >= 0 and not toit:
		return
	if sous_terre:
		_eclairer_sous_terre()
		return
	_env.background_mode = Environment.BG_SKY
	_soleil.visible = true
	if _oeil != null:
		_oeil.visible = false
	var h := _heure_du_ciel(Etat.heure())
	var l: Array = conf["moments"]
	var k := 1
	while k < l.size() - 1 and h > float(l[k]["h"]):
		k += 1
	var a: Dictionary = l[k - 1]
	var b: Dictionary = l[k]
	var t := smoothstep(0.0, 1.0, clampf((h - float(a["h"])) / (float(b["h"]) - float(a["h"])), 0.0, 1.0))
	var co := func(n: String) -> Color: return Color(str(a[n])).lerp(Color(str(b[n])), t)
	var fl := func(n: String) -> float: return lerpf(float(a[n]), float(b[n]), t)
	_soleil.rotation = Vector3(-deg_to_rad(lerpf(a["soleil"][0], b["soleil"][0], t)), deg_to_rad(lerpf(a["soleil"][1], b["soleil"][1], t)), 0)
	# le temps qu'il fait : les nuages ternissent le ciel et adoucissent le soleil, le brouillard noie les lointains
	nuit = fl.call("nuit")
	var g: float = temps.couvert
	var br: float = temps.brume
	var eclat: float = temps.flash
	var gris := Color(str(conf["temps"]["gris"])) * lerpf(1.0, 0.16, nuit)
	var voile := func(q: Color, part: float) -> Color:
		var lum := q.get_luminance()
		return q.lerp(gris * lerpf(0.75, 1.0, lum), part).lerp(Color(0.86, 0.90, 1.0), eclat * 0.55)
	_soleil.light_color = (co.call("teinte") as Color).lerp(Color(0.86, 0.90, 1.0), g * 0.7)
	_soleil.light_energy = fl.call("force") * (1.0 - 0.80 * g) * (1.0 - 0.5 * br)
	_env.ambient_light_color = (co.call("ambc") as Color).lerp(Color(0.84, 0.90, 1.0), eclat)
	_env.ambient_light_energy = fl.call("amb") * (1.0 + 0.10 * g + 0.25 * br) + eclat * 0.9
	_env.fog_density = minf(1.0, float(conf["camera"]["distance"]) * 1.4 / recul) * fl.call("brume") * (1.0 + 1.6 * g) + br * float(conf["temps"]["brume_dense"])
	_env.fog_light_color = voile.call(co.call("brumec"), maxf(g, br) * 0.85)
	_env.fog_sky_affect = br * 0.9
	RenderingServer.global_shader_parameter_set("ciel_haut", voile.call(co.call("haut"), g * 0.88))
	RenderingServer.global_shader_parameter_set("ciel_bas", voile.call(co.call("bas"), g * 0.80))
	RenderingServer.global_shader_parameter_set("soleil_teinte", (co.call("teinte") as Color) * lerpf(1.0, 0.25, nuit) * (1.0 - 0.72 * g))
	RenderingServer.global_shader_parameter_set("soleil_dir", _soleil.basis.z)
	# près d'un feu, l'ombre de la lune s'annule : le feu est bien plus fort qu'elle (Axel, 29/12)
	var pres := 0.0
	for f in _acteurs.values():
		if f._feu != null and f._feu.visible:
			pres = maxf(pres, 1.0 - smoothstep(9.0, 18.0, f.position.distance_to(vers3(partie.humain.position))))
	_soleil.shadow_opacity = lerpf(1.0, 1.0 - pres, nuit) * (1.0 - 0.80 * g)
	RenderingServer.global_shader_parameter_set("nuit", nuit)
	RenderingServer.global_shader_parameter_set("saison", _saison())


## L'automne, les feuilles tombées, la neige, le sol mouillé : chacun de 0 à 1.
func _saison() -> Vector4:
	var ici := Etat.saison()
	var avant := Etat.saison_precedente()
	var t := smoothstep(0.0, 1.0, clampf(Etat.avancement_saison(), 0.0, 1.0))
	var de := func(s: Dictionary) -> Vector4: return Vector4(float(s.get("id", "") in ["automne", "hiver"]), float(s.get("id", "") == "hiver"), float(s.get("neige", false)), 0.0)
	var v: Vector4 = (de.call(avant) as Vector4).lerp(de.call(ici), t)
	_mouille = move_toward(_mouille, 1.0 if carte.au_grand_air(partie.humain.position) and str(Etat.meteo()["id"]) in ["pluie", "orage"] else 0.0, 0.006)
	v.w = _mouille
	return v


var _mouille := 0.0


## Le chemin que le personnage fera dans la seconde et demie : le paysage se prépare devant lui.
func _elan_du_heros() -> Vector2:
	var a = _acteurs.get(partie.humain.get_instance_id()) if partie.humain != null else null
	return a._glisse * U * 1.5 if a != null else Vector2.ZERO


## La vapeur d'une source, l'embrun d'une chute (data/vue3d.json « vapeurs »), ou null.
func vapeur(id: String) -> Node3D:
	var c: Dictionary = conf["vapeurs"].get(id, {})
	if c.is_empty():
		return null
	var n := Node3D.new()
	for k in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qm.center_offset = Vector3(0, 0.5, 0)
		q.mesh = qm
		var mt: ShaderMaterial = matiere("vapeur").duplicate()
		mt.set_shader_parameter("graine", k * 2.3)
		mt.set_shader_parameter("force", float(c["force"]))
		q.material_override = mt
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3([0.0, 0.35, -0.4][k], float(c["haut"]), float(c.get("avant", 0.0)) + [0.0, 0.2, -0.15][k])
		q.scale = Vector3(float(c["taille"][0]), float(c["taille"][1]), 1.0) * [1.0, 0.75, 0.85][k]
		n.add_child(q)
	return n
