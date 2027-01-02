extends SceneTree
## Filme les gens et les bêtes en 3D pour la cinématique de la version 3D : une planche par personne
## (assets/lisse/figurants/), avec les seuls gestes que ses scènes demandent (data/cinematique.json), et
## data/vue3d_figurants.json qui les déclare. scripts/cinematique.gd les prend à la place des dessins au pixel.
## godot --path . --rendering-driver opengl3 --fixed-fps 60 -s outils/lisse/figurants.gd -- <part> <parts> [figurant,figurant…]

const DOSSIER := "res://assets/lisse/figurants/"
const PLONGEE := 13.0
const GESTES := {"idle": "repos", "marche": "va_125", "course": "va_340", "cueillir": "cueillir", "tailler": "tailler",
	"frapper": "frapper", "boire": "boire", "action": "batir"}
const ANGLES := {"": 76.0, "_face": 8.0, "_dos": 188.0}
## Les gens des autres époques, qui ont leur propre feuille au pixel (« anime ») : corps, époque, coupe, teinture, tête, peau, cheveux.
const AUTRES := {
	"serf_a": ["homme", "moyen_age", "leger", "gris", "chapeau_tresse", "", "brun"], "serf_b": ["homme", "moyen_age", "leger", "fume", "", "doree", "chatain"],
	"serve_a": ["femme", "moyen_age", "leger", "ocre_rouge", "", "", "blond"], "serve_b": ["femme", "moyen_age", "leger", "blanchi", "", "", "chatain"],
	"tisse_h": ["homme", "bronze", "leger", "cuir", "", "", "brun"], "tisse_h2": ["homme", "bronze", "chaud", "fume", "", "doree", "noir"],
	"tisse_f": ["femme", "bronze", "leger", "blanchi", "", "", "chatain"], "tisse_f2": ["femme", "bronze", "leger", "ocre_rouge", "", "doree", "brun"], "tisse_e": ["enfant", "bronze", "leger", "ocre_jaune", "", "", "chatain"],
	"cite_h": ["homme", "classique", "leger", "blanchi", "", "", "brun"], "cite_h2": ["homme", "classique", "chaud", "gris", "", "doree", "noir"],
	"cite_f": ["femme", "classique", "leger", "blanchi", "", "", "roux"], "cite_f2": ["femme", "classique", "leger", "ocre_rouge", "", "brune", "noir"], "cite_e": ["enfant", "classique", "leger", "cuir", "", "", "brun"]}
var _vue: Node3D
var _sv: SubViewport
var _cam: Camera3D
var _pied: Node3D


func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var d := root.get_node("Donnees")
	_vue = load("res://scripts/vue3d/vue_3d.gd").new()
	_vue.conf = d.vue3d
	_studio()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOSSIER))
	var qui := {}                                    # clé -> {"decl": couche, "anims": {nom: true}}
	for s in d.cinematique["scenes"]:
		for c in s["couches"]:
			var ci: GDScript = load("res://scripts/cinematique.gd")
			if not (c.has("humain") or c.has("bete") or c.has("anime") and AUTRES.has(ci.cle_figurant(c))):
				continue
			var cle: String = ci.cle_figurant(c)
			var cote: String = ci.vue_figurant(c)
			if not qui.has(cle):
				qui[cle] = {"decl": c, "anims": {}}
			qui[cle]["anims"][str(c.get("anim", "marche")) + cote] = true
			for e in c.get("etapes", []):
				qui[cle]["anims"][str(e[3]) + cote] = true
	# « Qui es-tu ? » montre le personnage de toutes les vues
	var fiche := {}
	var cles: Array = qui.keys()
	cles.sort()
	for k in cles.size():
		var decl: Dictionary = await _filmer(cles[k], qui[cles[k]], cles[k] in a[2].split(",") if a.size() > 2 else k % int(a[1]) == int(a[0]))
		fiche[cles[k]] = decl
	if int(a[0]) == 0:
		var f := FileAccess.open("res://data/vue3d_figurants.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(fiche, "\t", true) + "\n")
	print(cles.size(), " figurants")
	_vue.free()
	quit()


func _studio() -> void:
	_sv = SubViewport.new()
	_sv.own_world_3d = true
	_sv.transparent_bg = true
	_sv.msaa_3d = Viewport.MSAA_4X
	_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_sv)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4cde2")
	e.ambient_light_energy = 0.62
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.12
	we.environment = e
	_sv.add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color("fff3e0")
	soleil.light_energy = 0.8
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 30.0
	soleil.rotation_degrees = Vector3(-52, -18, 0)
	_sv.add_child(soleil)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 60.0
	_sv.add_child(_cam)
	_cam.make_current()
	_pied = Node3D.new()
	_sv.add_child(_pied)


## La planche d'un figurant (une rangée par geste) et sa déclaration ; pour_de_vrai : l'écrire aussi.
func _filmer(cle: String, q: Dictionary, pour_de_vrai: bool) -> Dictionary:
	var c: Dictionary = q["decl"]
	var bete: bool = c.has("bete")
	var fin := 6 if cle == "heros" else 4                     # le héros se voit de plus près
	var l := 100 if bete else 40                              # la case, en unités du monde (16 par mètre)
	var h := 74 if bete else 40
	var par := 4096 / (l * fin)                                # un téléphone refuse une image plus large que 4096
	var bas := 8 if bete else 5                                # la place des pieds, au-dessus du bord de la case
	var s: Node3D = _vue.scene(str(c["bete"]) if bete else _corps(c), true)
	for x in _pied.get_children():
		x.free()
	_pied.add_child(s)
	if not bete:
		_vue.robes.vetir(s, _tenue(c, cle))
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	_sv.size = Vector2i(l, h) * fin * 2
	_cam.size = h / 16.0
	var p := deg_to_rad(PLONGEE)
	# le sol passe à « bas » unités du bord inférieur de la case
	var vise := Vector3(0, (h / 2.0 - bas) / 16.0 / cos(p), 0)
	_cam.look_at_from_position(vise + Vector3(0, sin(p), cos(p)) * 20.0, vise)
	var modele := str(c["bete"]) if bete else _corps(c)
	var metres: float = root.get_node("Donnees").vue3d_allures.get(modele, {}).get("marche", 1.45)
	if bete and root.get_node("Donnees").vue3d_allures.get(modele, {}).has("foulees"):
		metres = root.get_node("Donnees").vue3d_allures[modele]["foulees"][2]              # « va_02 »
	if not bete:
		metres = root.get_node("Donnees").vue3d_allures[modele]["foulees"][2]              # « va_125 »
	var decl := {"feuille": "figurants/%s.png" % cle, "cadre": [l, h], "pied": bas, "foulee": snappedf(metres * 16.0, 0.01), "animations": {}}
	var rangees: Array = []
	var noms: Array = q["anims"].keys()
	noms.sort()
	var large := 0
	for nom: String in noms:
		var base := nom.trim_suffix("_face").trim_suffix("_dos")
		var vue := nom.trim_prefix(base)
		var geste: String = _geste(ap, base, bete)
		var duree := ap.get_animation(geste).length
		var n := (20 if bete else 24) if base in ["marche", "course"] else clampi(roundi(duree * 14.0), 4, par)
		decl["animations"][nom] = {"ligne": rangees.size(), "par": par, "frames": n, "fps": snappedf(n / duree, 0.01)}
		large = maxi(large, mini(n, par))
		var images: Array = []
		if pour_de_vrai:
			_pied.rotation.y = deg_to_rad(ANGLES[vue])
			ap.play(geste)
			ap.speed_scale = 0.0
			for k in n:
				ap.seek(duree * k / n, true)
				_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				var im := _sv.get_texture().get_image()
				im.convert(Image.FORMAT_RGBA8)
				im.resize(l * fin, h * fin, Image.INTERPOLATE_LANCZOS)
				images.append(im)
		for k in range(0, n, par):
			rangees.append(images.slice(k, k + par))
	if pour_de_vrai:
		var toile := Image.create_empty(large * l * fin, rangees.size() * h * fin, false, Image.FORMAT_RGBA8)
		for y in rangees.size():
			for x in rangees[y].size():
				toile.blit_rect(rangees[y][x], Rect2i(0, 0, l * fin, h * fin), Vector2i(x * l, y * h) * fin)
		var f := FileAccess.open(DOSSIER + cle + ".lisse", FileAccess.WRITE)
		f.store_buffer(toile.save_webp_to_buffer(true, 0.88))
		f.close()
	decl["fin"] = fin
	return decl


func _geste(ap: AnimationPlayer, base: String, bete: bool) -> String:
	if not bete:
		return GESTES[base]
	var l: PackedStringArray = ap.get_animation_list()
	if base == "marche" and "va_02" in l:          # un pas tranquille
		return "va_02"
	return "repos"


func _corps(c: Dictionary) -> String:
	if c.has("anime"):
		return AUTRES[load("res://scripts/cinematique.gd").cle_figurant(c)][0]
	if c["humain"] is String:
		return "homme" if c["humain"] == "heros" else str(c["humain"])
	return "femme" if int(c["humain"]) == 2 else "homme"


## Chacun a ses traits (« traits » de sa couche) ; l'habit change de l'un à l'autre.
func _tenue(c: Dictionary, cle: String) -> Dictionary:
	if AUTRES.has(cle):
		var a: Array = AUTRES[cle]
		var r := {"qui": a[0], "corps": "", "dessus": "", "tete": a[4], "cou": "", "peau": a[5], "cheveux": a[6], "vetement": "cuir"}
		_vue.robes._a_l_epoque(r, a[1], a[2], root.get_node("Donnees").tenues_epoque["teintures"][a[3]], hash(cle))
		return r
	var t: Dictionary = c.get("traits", {})
	var n := absi(hash(cle))
	var heros := cle == "heros"
	return {"qui": _corps(c), "corps": "" if heros else ["vetement_leger", "vetement_chaud", "", "vetement_leger"][n % 4],
		"dessus": "cape_fourrure" if not heros and n % 5 == 0 else "", "tete": "", "cou": "collier" if n % 3 == 0 and not heros else "",
		"peau": str(t.get("peau", "halee")), "cheveux": str(t.get("cheveux", "")), "vetement": str(t.get("vetement", "cuir"))}
